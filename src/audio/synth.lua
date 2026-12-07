--!optimize 2
-- src/audio/synth.lua
-- Pure-Luau 16-bit PCM synthesizer. Zero Roblox dependencies and zero external
-- files: every "Return by Death" cue is *generated from code*, so the soundtrack
-- works even when the executor has no internet, and never depends on
-- `rbxassetid://` Creator-Marketplace audio that Roblox has privatised
-- (all third-party audio longer than 6s became private on 2022-03-22).
--
-- Pipeline:
--   Score layers -> oscillators (+parallel formant bank) -> envelopes
--   -> delay / Schroeder reverb / reverse-reverb swell -> soft clip
--   -> 16-bit mono PCM (+ deterministic RIFF/WAV bytes for getcustomasset)
--
-- Determinism: every noise source is a seeded PRNG created *per layer*, so
-- rendering the same score twice yields byte-identical samples.
--
-- PORTABILITY INVARIANT: never use Lua 5.3+ bitwise operators (`&`, `|`, `~`,
-- `<<`, `>>`) - Luau rejects them at parse time and LuaJIT/Lua 5.1 lack them.
-- The PRNG is a Numerical-Recipes LCG: `state * 1664525` stays below 2^53, so
-- the modulo stays exact in doubles on every runtime.
local M = {}

M.SAMPLE_RATE = 22050
M.TAU = math.pi * 2

-- ---------------------------------------------------------------------------
-- Deterministic PRNG (exact in doubles)
-- ---------------------------------------------------------------------------
local Rng = {}
Rng.__index = Rng

local function hashSeed(seed)
	local s = math.floor((seed or 1) * 2654435761 + 0.5) % 4294967296
	if s < 0 then s = -s end
	if s < 2 then s = s + 2463534242 end
	return s
end

function Rng.new(seed)
	local self = setmetatable({}, Rng)
	self.state = hashSeed(seed)
	return self
end

-- Uniform in [0, 1)
function Rng:next()
	self.state = (self.state * 1664525 + 1013904223) % 4294967296
	return self.state / 4294967296
end

-- Uniform in [-1, 1)
function Rng:bipolar()
	return self:next() * 2 - 1
end

M.Rng = Rng

-- ---------------------------------------------------------------------------
-- Music theory helpers
-- ---------------------------------------------------------------------------
local NOTE_BASE = { c = 0, d = 2, e = 4, f = 5, g = 7, a = 9, b = 11 }

-- "A4" -> 69 (MIDI), "C#5" / "Db5" / "A-1" supported.
function M.midi(name)
	if type(name) == "number" then return name end
	local letter, accidental, octave = string.match(name, "^(%a)([#b]?)(-?%d+)$")
	if not letter then
		error("[rbd.audio] bad note name: " .. tostring(name))
	end
	local semi = NOTE_BASE[string.lower(letter)]
	if accidental == "#" then
		semi = semi + 1
	elseif accidental == "b" then
		semi = semi - 1
	end
	return (tonumber(octave) + 1) * 12 + semi
end

function M.hz(midiNote)
	local n = (type(midiNote) == "string") and M.midi(midiNote) or midiNote
	return 440 * 2 ^ ((n - 69) / 12)
end

function M.transpose(name, semitones)
	return M.midi(name) + (semitones or 0)
end

-- Scale degrees above a root note (integer MIDI offset).
function M.scale(root, mode, degree)
	local steps = M.SCALES[mode or "minor"]
	local octave = 0
	local idx = degree
	while idx > #steps do
		idx = idx - #steps
		octave = octave + 1
	end
	while idx < 1 do
		idx = idx + #steps
		octave = octave - 1
	end
	return M.midi(root) + octave * 12 + steps[idx]
end

M.SCALES = {
	major = { 0, 2, 4, 5, 7, 9, 11 },
	minor = { 0, 2, 3, 5, 7, 8, 10 },
	harmonic = { 0, 2, 3, 5, 7, 8, 11 },
	phrygian = { 0, 1, 3, 5, 7, 8, 10 },
	lydian = { 0, 2, 4, 6, 7, 9, 11 },
}

-- ---------------------------------------------------------------------------
-- Small DSP helpers
-- ---------------------------------------------------------------------------
local function clamp(x, lo, hi)
	if x < lo then return x end
	if x > hi then return x end
	return x
end
M.clamp = clamp

-- math.tanh exists in Luau and Lua 5.3+, but not in LuaJIT / Lua 5.1, which is
-- what CI runs. Provide a stable fallback that never overflows.
local tanh = math.tanh
if type(tanh) ~= "function" then
	tanh = function(x)
		if x > 20 then return 1 end
		if x < -20 then return -1 end
			local e = math.exp(2 * x)
		return (e - 1) / (e + 1)
	end
end
M.tanh = tanh

-- Attack / hold / release envelope evaluated at absolute time t.
function M.rampEnv(t, dur, attack, release, curve)
	attack = math.max(attack or 0.005, 0.0001)
	release = math.max(release or 0.05, 0.0001)
	curve = curve or 1
	if t < 0 or t > dur then return 0 end
	local a
	if t < attack then
		a = t / attack
	else
		local relStart = math.max(dur - release, attack)
		if t < relStart then
			a = 1
		else
			a = 1 - (t - relStart) / release
			if a < 0 then a = 0 end
		end
	end
	return a ^ curve
end

function M.lfo(t, hz, phase)
	return math.sin(M.TAU * (hz or 1) * t + (phase or 0))
end

-- Biquad band-pass (constant 0 dB peak gain) coefficients.
function M.bandpass(freq, q, sampleRate)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local w0 = M.TAU * clamp(freq, 10, sampleRate * 0.45) / sampleRate
	local alpha = math.sin(w0) / (2 * math.max(q or 1, 0.1))
	local cosw0 = math.cos(w0)
	local a0 = 1 + alpha
	return {
		b0 = alpha / a0,
		b1 = 0,
		b2 = -alpha / a0,
		a1 = (-2 * cosw0) / a0,
		a2 = (1 - alpha) / a0,
	}
end

-- One-pole low-pass.
function M.lowpassAlpha(cutoffHz, sampleRate)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local rc = 1 / (M.TAU * math.max(cutoffHz, 1))
	local dt = 1 / sampleRate
	return dt / (rc + dt)
end

-- ---------------------------------------------------------------------------
-- Band-limited oscillators
-- ---------------------------------------------------------------------------
local function polyBlep(t, dt)
	if dt <= 0 then return 0 end
	if t < dt then
		local x = t / dt
		return x + x - x * x - 1
	elseif t > 1 - dt then
		local x = (t - 1) / dt
		return x * x + x + x + 1
	end
	return 0
end

M.OSC = {
	sine = function(ph) return math.sin(M.TAU * ph) end,
	triangle = function(ph) return 4 * math.abs(ph - 0.5) - 1 end,
	saw = function(ph, dt)
		return (2 * ph - 1) - polyBlep(ph, dt)
	end,
	square = function(ph, dt)
		local s = (ph < 0.5) and 1 or -1
		return s + polyBlep(ph, dt) - polyBlep((ph + 0.5) % 1, dt)
	end,
	pulse25 = function(ph, dt)
		local s = (ph < 0.25) and 1 or -1
		return s + polyBlep(ph, dt) - polyBlep((ph + 0.75) % 1, dt)
	end,
	noise = function(_, _, rng) return rng:bipolar() end,
	-- Coloured noise: smoothed white noise, good for breath / miasma beds.
	breath = function(_, _, rng)
		local r = rng
		r.__lp = (r.__lp or 0) * 0.72 + r:bipolar() * 0.28
		return r.__lp
	end,
}

-- ---------------------------------------------------------------------------
-- Layer renderer
-- ---------------------------------------------------------------------------
-- Layer fields (all optional unless noted):
--   osc      "sine"|"saw"|"square"|"pulse25"|"triangle"|"noise"|"breath"
--   note     note name or MIDI number            dur    seconds (required)
--   freq / freqTo   explicit Hz + exponential glide target
--   detune   semitones         vol    peak amplitude        t   start seconds
--   attack / release / curve / decay(exp seconds)
--   drive    tanh saturation   noiseAmt  whiten the tone 0..1
--   vibrato  { hz = 5.2, depth = 0.01 }
--   formants { { f = 700, q = 10, g = 1.0 }, ... } parallel band-pass bank
--   lp / lpTo   one-pole low-pass cutoff (+ sweep target)
--   seed     PRNG seed
function M.renderLayer(layer, buf, sampleRate)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local t0 = layer.t or 0
	local dur = layer.dur or 0.1
	local n0 = math.floor(t0 * sampleRate)
	local count = math.max(1, math.floor(dur * sampleRate))
	local oscFn = M.OSC[layer.osc or "sine"] or M.OSC.sine
	local rng = Rng.new(layer.seed or 1)

	local freq = layer.freq or M.hz(layer.note or 69)
	if layer.detune then freq = freq * 2 ^ (layer.detune / 12) end
	local freqTo = layer.freqTo
	local vol = layer.vol or 0.25
	local attack = layer.attack or 0.005
	local release = layer.release or 0.08
	local curve = layer.curve or 1
	local decay = layer.decay
	local drive = layer.drive
	local vibrato = layer.vibrato
	local noiseAmt = layer.noiseAmt or 0
	local phase = layer.phase or 0

	-- Low-pass state
	local lpAlpha = nil
	local lpState = 0
	local lpCut, lpTo = layer.lp, layer.lpTo
	if lpCut then
		lpAlpha = M.lowpassAlpha(lpCut, sampleRate)
	end

	-- Parallel formant bank state
	local banks = nil
	if layer.formants then
		banks = {}
		for i = 1, #layer.formants do
			local fdef = layer.formants[i]
			local c = M.bandpass(fdef.f, fdef.q, sampleRate)
			banks[i] = {
				c = c, g = fdef.g or 1,
				x1 = 0, x2 = 0, y1 = 0, y2 = 0,
			}
		end
	end

	local i = 0
	while i < count do
		local t = i / sampleRate
		local u = (count <= 1) and 0 or (i / (count - 1))

		local f = freqTo and (freq * (freqTo / freq) ^ u) or freq
		if vibrato then
			f = f * (1 + (vibrato.depth or 0.01) * M.lfo(t, vibrato.hz or 5.2, vibrato.phase))
		end

		local dt = f / sampleRate
		phase = phase + dt
		if phase >= 1 then phase = phase - math.floor(phase) end

		local s = oscFn(phase, dt, rng)
		if noiseAmt > 0 then
			s = s * (1 - noiseAmt) + rng:bipolar() * noiseAmt
		end

		if banks then
			local sum = 0
			for b = 1, #banks do
				local bank = banks[b]
				local c = bank.c
				local y = c.b0 * s + c.b1 * bank.x1 + c.b2 * bank.x2
					- c.a1 * bank.y1 - c.a2 * bank.y2
				bank.x2, bank.x1 = bank.x1, s
				bank.y2, bank.y1 = bank.y1, y
				sum = sum + y * bank.g
			end
			s = sum
		end

		if lpAlpha then
			local alpha = lpAlpha
			if lpTo then
				local cut = lpCut * (lpTo / lpCut) ^ u
				alpha = M.lowpassAlpha(cut, sampleRate)
			end
			lpState = lpState + alpha * (s - lpState)
			s = lpState
		end

		local env = M.rampEnv(t, dur, attack, release, curve)
		if decay then env = env * math.exp(-t / decay) end
		s = s * env * vol

		if drive then
			s = tanh(s * drive) / tanh(drive)
		end

		local idx = n0 + i + 1
		if idx >= 1 then
			buf[idx] = (buf[idx] or 0) + s
		end
		i = i + 1
	end
	return buf
end

-- Render a layer list (or a single layer) into a fresh buffer.
function M.render(layers, opts)
	opts = opts or {}
	local sampleRate = opts.sampleRate or M.SAMPLE_RATE
	if layers.dur then layers = { layers } end
	local length = opts.length or 0
	for i = 1, #layers do
		local l = layers[i]
		local endT = (l.t or 0) + (l.dur or 0)
		if endT > length then length = endT end
	end
	local n = math.max(1, math.ceil(length * sampleRate))
	local buf = {}
	for i = 1, n do buf[i] = 0 end
	for i = 1, #layers do
		M.renderLayer(layers[i], buf, sampleRate)
	end
	return buf, sampleRate
end

function M.copy(buf)
	local out = {}
	for i = 1, #buf do out[i] = buf[i] end
	return out
end

function M.mixInto(dst, src, gain, offsetSamples)
	gain = gain or 1
	offsetSamples = offsetSamples or 0
	for i = 1, #src do
		local idx = i + offsetSamples
		if idx >= 1 then
			local v = dst[idx]
			if v == nil then v = 0 end
			dst[idx] = v + src[i] * gain
		end
	end
	return dst
end

function M.reverse(buf)
	local out = {}
	local n = #buf
	for i = 1, n do out[i] = buf[n - i + 1] or 0 end
	return out
end

-- ---------------------------------------------------------------------------
-- Effects
-- ---------------------------------------------------------------------------
-- Feedback echo (delay line). `time` seconds, `feedback` 0..1, `mix` 0..1.
function M.delay(buf, sampleRate, time, feedback, mix)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local d = math.max(1, math.floor(time * sampleRate))
	local n = #buf
	local out = M.copy(buf)
	local i = d + 1
	while i <= n do
		out[i] = out[i] + out[i - d] * (feedback or 0.35) * (mix or 0.5)
		i = i + 1
	end
	return out
end

-- Schroeder reverb: 4 parallel combs -> 2 all-pass diffusers.
function M.reverb(buf, sampleRate, opts)
	sampleRate = sampleRate or M.SAMPLE_RATE
	opts = opts or {}
	local mix = opts.mix or 0.25
	local decay = opts.decay or 0.5
	local combTimes = opts.combs or { 0.0297, 0.0371, 0.0411, 0.0437 }
	local apTimes = opts.allpass or { 0.005, 0.0017 }
	local n = #buf
	local wet = {}

	-- A cold, metallic tail: the "warmth" band is removed before diffusion,
	-- exactly the trick used on the real Re:Zero witch vocal.
	local shaped = M.copy(buf)
	if opts.highpass then
		local alpha = M.lowpassAlpha(opts.highpass, sampleRate)
		local lp = 0
		for i = 1, n do
			lp = lp + alpha * (shaped[i] - lp)
			shaped[i] = shaped[i] - lp -- high-pass = signal - low-pass
		end
	end

	for c = 1, #combTimes do
		local d = math.max(1, math.floor(combTimes[c] * sampleRate))
		local line = {}
		for i = 1, d do line[i] = 0 end
		local idx = 1
		local i = 1
		while i <= n do
			local y = line[idx]
			wet[i] = (wet[i] or 0) + y
			line[idx] = shaped[i] + y * decay
			idx = idx + 1
			if idx > d then idx = 1 end
			i = i + 1
		end
	end

	local res = {}
	for i = 1, n do res[i] = (wet[i] or 0) / #combTimes end

	for a = 1, #apTimes do
		local d = math.max(1, math.floor(apTimes[a] * sampleRate))
		local line = {}
		for i = 1, d do line[i] = 0 end
		local idx = 1
		local g = 0.5
		local i = 1
		while i <= n do
			local delayed = line[idx]
			local y = -g * res[i] + delayed
			line[idx] = res[i] + g * y
			res[i] = y
			idx = idx + 1
			if idx > d then idx = 1 end
			i = i + 1
		end
	end

	for i = 1, n do
		buf[i] = buf[i] * (1 - mix) + res[i] * mix
	end
	return buf
end

-- The signature "reverse reverb" suck-in: take `src`, build a long cold
-- reverb of it, reverse that tail and fade it in so it crescendos *into* the
-- dry attack. Returns a prefix buffer to place at (start - preLength).
function M.reverseSwell(src, sampleRate, opts)
	sampleRate = sampleRate or M.SAMPLE_RATE
	opts = opts or {}
	local pre = opts.pre or 0.85
	local decay = opts.decay or 0.72
	local mix = opts.mix or 0.85
	local wet = M.reverb(M.copy(src), sampleRate, {
		mix = 1, decay = decay, highpass = opts.highpass or 500,
	})
	local reversed = M.reverse(wet)
	local n = math.max(1, math.floor(pre * sampleRate))
	local out = {}
	for i = 1, n do
		local t = i / n
		out[i] = (reversed[i] or 0) * (t ^ 2.2) * mix
	end
	return out
end

-- Soft clip + peak normalise.
function M.master(buf, target, gain)
	target = target or 0.89
	gain = gain or 1.1
	local peak = 0
	for i = 1, #buf do
		local a = math.abs(buf[i])
		if a > peak then peak = a end
	end
	if peak > 0 then
		local g = target / peak
		for i = 1, #buf do
			buf[i] = tanh(buf[i] * g * gain)
		end
	end
	return buf
end

-- Fade the buffer edges so looping / one-shots never click.
function M.declick(buf, sampleRate, fadeIn, fadeOut)
	sampleRate = sampleRate or M.SAMPLE_RATE
	fadeIn = fadeIn or 0.002
	fadeOut = fadeOut or 0.01
	local n = #buf
	local fi = math.min(n, math.max(1, math.floor(fadeIn * sampleRate)))
	local fo = math.min(n, math.max(1, math.floor(fadeOut * sampleRate)))
	for i = 1, fi do buf[i] = buf[i] * (i / fi) end
	for i = 0, fo - 1 do
		local idx = n - i
		if idx >= 1 then buf[idx] = buf[idx] * (i / fo) end
	end
	return buf
end

-- Seamless loop helper: crossfade the tail into the head (equal power).
function M.loopify(buf, sampleRate, crossfade)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local fade = math.floor((crossfade or 0.4) * sampleRate)
	local n = #buf
	if fade <= 0 or fade * 2 >= n then return buf end
	local outLen = n - fade
	local out = {}
	for i = 1, outLen do out[i] = buf[i] end
	for i = 1, fade do
		local a = (i - 1) / fade
		local wIn = math.sin(a * math.pi / 2)
		local wOut = math.cos(a * math.pi / 2)
		out[i] = out[i] * wIn + (buf[outLen + i] or 0) * wOut
	end
	return out
end

-- ---------------------------------------------------------------------------
-- Encoding: 16-bit PCM + RIFF/WAV (for getcustomasset / writefile)
-- ---------------------------------------------------------------------------
local function i16le(v)
	local x = math.floor(clamp(v, -1, 1) * 32767 + 0.5)
	if x < 0 then x = x + 65536 end
	return string.char(x % 256, (x - x % 256) / 256)
end

function M.toPCM16(buf)
	local parts = {}
	for i = 1, #buf do parts[i] = i16le(buf[i]) end
	return table.concat(parts)
end

local function u32le(v)
	local x = math.floor(v) % 4294967296
	return string.char(
		x % 256,
		math.floor(x / 256) % 256,
		math.floor(x / 65536) % 256,
		math.floor(x / 16777216) % 256
	)
end

local function u16le(v)
	local x = math.floor(v) % 65536
	return string.char(x % 256, (x - x % 256) / 256)
end

-- Complete mono 16-bit WAV file bytes.
function M.toWav(buf, sampleRate)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local pcm = M.toPCM16(buf)
	local dataLen = #pcm
	return table.concat({
		"RIFF", u32le(36 + dataLen), "WAVE",
		"fmt ", u32le(16), u16le(1), u16le(1),
		u32le(sampleRate), u32le(sampleRate * 2), u16le(2), u16le(16),
		"data", u32le(dataLen), pcm,
	})
end

-- Split a long buffer into <=`maxSeconds` chunks (getcustomasset size safety).
function M.chunk(buf, sampleRate, maxSeconds)
	sampleRate = sampleRate or M.SAMPLE_RATE
	local size = math.max(1, math.floor(maxSeconds * sampleRate))
	local chunks = {}
	local i = 1
	while i <= #buf do
		local slice = {}
		local j = 0
		while j < size and i + j <= #buf do
			slice[j + 1] = buf[i + j]
			j = j + 1
		end
		chunks[#chunks + 1] = slice
		i = i + size
	end
	return chunks
end

return M
