--!optimize 2
-- src/audio/cues.lua
-- The Return by Death sound set. Every cue is composed from literal notes and
-- DSP in this file - no samples, no marketplace asset IDs.
--
-- The reference cue is Suehiro Kenichiro's "Call of the Witch" (Majo no
-- Yobigoe, Re:Zero S1 OST #15), the piece that always lands when Subaru's
-- Return by Death triggers. Its anatomy, and how each part is rebuilt here:
--
--   * Piercing, distorted female "eeeee"-wail that slides up a semitone and
--     sits a MINOR SECOND away from a second voice -> two formant-filtered
--     sawtooth voices on D5 + Eb5 (see VOICE_A / VOICE_B), formants tuned to
--     an /i/ vowel (F1 700, F2 1150, F3 2900) with 5.2 Hz vibrato.
--   * "Stripped warmth + cold metallic reverb": the reverb send is high-passed
--     at 500 Hz and run through a Schroeder network with tight comb delays
--     (see synth.reverb, opts.highpass).
--   * Reverse-reverb swell that crescendos INTO the hit (synth.reverseSwell).
--   * Heavy sub "heart squeeze" thud under the wail: a 62 Hz -> 38 Hz tanh
--     saturated glide plus a squelchy band-passed noise drop (HEART).
--   * Extreme dynamic range: near silence, then everything at once.
--
-- All cue builders are pure: same input -> byte-identical output.
local Synth = require("src.audio.synth")

local M = {}

M.SAMPLE_RATE = Synth.SAMPLE_RATE

local function hz(n) return Synth.hz(n) end

-- Tuning constants -----------------------------------------------------------
local VOICE_LO = "D5"     -- 587.3 Hz
local VOICE_HI = "Eb5"    -- 622.3 Hz  (minor second above - the "wrong" note)
local PEDAL = "D2"        -- 73.4 Hz   low pedal for the miasma bed

-- Parallel formant bank approximating the /i/ vowel of the on-screen wail.
local VOWEL_EE = {
	{ f = 700,  q = 12, g = 1.00 },
	{ f = 1150, q = 14, g = 0.62 },
	{ f = 2900, q = 16, g = 0.34 },
	{ f = 3900, q = 18, g = 0.16 },
}
-- /a/ vowel used for the gasp after the crush.
local VOWEL_AH = {
	{ f = 780,  q = 10, g = 1.00 },
	{ f = 1250, q = 12, g = 0.55 },
	{ f = 2600, q = 14, g = 0.22 },
}

--------------------------------------------------------------------------
-- Building blocks
--------------------------------------------------------------------------

-- The two detuned wail voices (the actual "weeefuuuu" hook).
local function wailVoices(t0, dur, opts)
	opts = opts or {}
	local vol = opts.vol or 0.22
	local slide = opts.slide or 1 -- semitones to slide up over the note
	return {
		{
			osc = "saw", note = VOICE_LO, freqTo = hz(Synth.midi(VOICE_LO) + slide),
			t = t0, dur = dur, vol = vol,
			attack = opts.attack or 0.22, release = opts.release or 0.55,
			curve = 0.7, formants = VOWEL_EE,
			vibrato = { hz = 5.2, depth = 0.013 },
			lp = 5200, drive = 1.6, seed = 7,
		},
		{
			-- Second voice a minor second above: the dissonant cluster.
			osc = "saw", note = VOICE_HI, freqTo = hz(Synth.midi(VOICE_HI) + slide),
			t = t0 + 0.03, dur = dur * 0.96, vol = vol * 0.82,
			attack = opts.attack or 0.26, release = opts.release or 0.5,
			curve = 0.75, formants = VOWEL_EE,
			vibrato = { hz = 4.6, depth = 0.016, phase = 1.7 },
			lp = 5000, drive = 1.5, seed = 11,
		},
	}
end

-- "Heart squeeze" thud: sub glide + squelch + body.
local function heartThud(t0, scale)
	scale = scale or 1
	return {
		{
			osc = "sine", freq = hz(Synth.midi("B1")) * 1.0,
			freqTo = hz(Synth.midi("D1")),
			t = t0, dur = 0.55 * scale, vol = 0.95,
			attack = 0.004, release = 0.42 * scale, curve = 1.6,
			drive = 2.2, seed = 3,
		},
		{
			-- squelch: band of noise swept down, "wet" and close
			osc = "noise", freq = 900, freqTo = 120,
			t = t0, dur = 0.3 * scale, vol = 0.30,
			attack = 0.002, release = 0.26 * scale,
			lp = 1400, lpTo = 300, seed = 5,
		},
		{
			-- chest thump body
			osc = "triangle", freq = hz(70), freqTo = hz(48),
			t = t0 + 0.01, dur = 0.34 * scale, vol = 0.55,
			attack = 0.005, release = 0.3 * scale, drive = 1.4, seed = 9,
		},
	}
end

-- Church-bell / save-point toll (inharmonic bell partials).
local function bell(t0, note, vol, dur)
	vol = vol or 0.18
	dur = dur or 2.6
	local f0 = hz(Synth.midi(note or "D5"))
	local partials = {
		{ r = 1.00, a = 1.00, d = 1.00 },
		{ r = 2.76, a = 0.55, d = 0.55 },
		{ r = 5.40, a = 0.30, d = 0.32 },
		{ r = 8.93, a = 0.16, d = 0.20 },
	}
	local out = {}
	for i = 1, #partials do
		local p = partials[i]
		out[#out + 1] = {
			osc = "sine", freq = f0 * p.r,
			t = t0, dur = dur * p.d, vol = vol * p.a,
			attack = 0.003, release = dur * p.d * 0.95,
			curve = 2.4, seed = 13 + i,
		}
	end
	return out
end

--------------------------------------------------------------------------
-- Cue builders
-- Each returns { buf, opts } via M.build(id)
--------------------------------------------------------------------------

local builders = {}

-- 1. The Return by Death sting (the iconic one).
--    Near-silence -> reverse swell -> wail on the minor second + heart crush.
builders.return_by_death = function()
	local SR = M.SAMPLE_RATE
	local layers = {}

	-- Dry attack
	for _, l in ipairs(wailVoices(0.62, 1.55, { vol = 0.24, slide = 1 })) do
		layers[#layers + 1] = l
	end
	for _, l in ipairs(heartThud(0.60, 1.15)) do
		layers[#layers + 1] = l
	end
	-- Second, weaker pulse (the heartbeat "lub-dub")
	for _, l in ipairs(heartThud(1.02, 0.8)) do
		layers[#layers + 1] = l
	end
	-- Cold high shimmer that hangs after the hit
	layers[#layers + 1] = {
		osc = "sine", freq = hz(Synth.midi("A6")), t = 0.70, dur = 1.9,
		vol = 0.055, attack = 0.5, release = 1.3, curve = 1.2,
		vibrato = { hz = 3.1, depth = 0.004 }, seed = 21,
	}
	layers[#layers + 1] = {
		osc = "sine", freq = hz(Synth.midi("Bb6")), t = 0.74, dur = 1.8,
		vol = 0.045, attack = 0.55, release = 1.2, curve = 1.2, seed = 23,
	}
	-- Miasma bed under everything
	layers[#layers + 1] = {
		osc = "saw", note = PEDAL, t = 0.0, dur = 2.55, vol = 0.16,
		attack = 0.5, release = 1.4, curve = 0.8, lp = 220, lpTo = 120, seed = 2,
	}
	layers[#layers + 1] = {
		osc = "breath", t = 0.0, dur = 2.55, vol = 0.05,
		attack = 0.6, release = 1.2, lp = 3200, seed = 4,
	}

	local buf = Synth.render(layers, { length = 2.62 })
	buf = Synth.delay(buf, SR, 0.31, 0.34, 0.45)
	buf = Synth.reverb(buf, SR, { mix = 0.38, decay = 0.72, highpass = 500 })

	-- Reverse-reverb suck-in from a separate clone of the attack
	local dry = Synth.render(wailVoices(0, 1.2, { vol = 0.2 }), { length = 1.2 })
	local swell = Synth.reverseSwell(dry, SR, { pre = 0.85, decay = 0.78, mix = 0.95 })
	local out = {}
	Synth.mixInto(out, swell, 0.85, 0)
	Synth.mixInto(out, buf, 1.0, #swell)

	out = Synth.master(out, 0.9)
	out = Synth.declick(out, SR, 0.004, 0.06)
	return out, { loop = false, gain = 1.0, name = "return_by_death" }
end

-- 2. Loopable "witch presence" bed for as long as you are inside a loop.
builders.witch_presence = function()
	local SR = M.SAMPLE_RATE
	local dur = 8.0
	local layers = {}

	layers[#layers + 1] = {
		osc = "saw", note = PEDAL, t = 0, dur = dur, vol = 0.18,
		attack = 0.9, release = 0.9, curve = 0.9, lp = 180, seed = 31,
	}
	layers[#layers + 1] = {
		osc = "sine", freq = hz(Synth.midi("A1")), t = 0, dur = dur, vol = 0.14,
		attack = 1.2, release = 1.2, seed = 33,
	}
	-- Slow minor-second cluster, breathing in and out
	layers[#layers + 1] = {
		osc = "saw", note = "D5", t = 0, dur = dur, vol = 0.075,
		attack = 2.4, release = 2.4, curve = 0.6, formants = VOWEL_EE,
		lp = 3800, vibrato = { hz = 4.7, depth = 0.010 }, seed = 35,
	}
	layers[#layers + 1] = {
		osc = "saw", note = "Eb5", t = 0, dur = dur, vol = 0.06,
		attack = 2.8, release = 2.2, curve = 0.6, formants = VOWEL_EE,
		lp = 3600, vibrato = { hz = 5.4, depth = 0.012, phase = 2.1 }, seed = 37,
	}
	-- Distant, irregular bell hits
	local hits = { 0.4, 2.9, 5.6 }
	for i = 1, #hits do
		local b = bell(hits[i], (i % 2 == 0) and "D5" or "Bb4", 0.05, 3.0)
		for _, l in ipairs(b) do layers[#layers + 1] = l end
	end
	layers[#layers + 1] = {
		osc = "breath", t = 0, dur = dur, vol = 0.035,
		attack = 1.5, release = 1.5, lp = 2600, seed = 39,
	}

	local buf = Synth.render(layers, { length = dur })
	buf = Synth.reverb(buf, SR, { mix = 0.4, decay = 0.8, highpass = 420 })
	buf = Synth.master(buf, 0.72, 1.0)
	buf = Synth.loopify(buf, SR, 0.35)
	return buf, { loop = true, gain = 1.0, name = "witch_presence" }
end

-- 3. Short crush used when the taboo is spoken / the hand grips the heart.
builders.heart_crush = function()
	local SR = M.SAMPLE_RATE
	local layers = {}
	for _, l in ipairs(heartThud(0.02, 1.0)) do layers[#layers + 1] = l end
	-- strangled gasp after the squeeze
	layers[#layers + 1] = {
		osc = "saw", note = "A4", freqTo = hz(Synth.midi("F4")),
		t = 0.34, dur = 0.5, vol = 0.14,
		attack = 0.05, release = 0.4, formants = VOWEL_AH,
		lp = 3000, vibrato = { hz = 7.5, depth = 0.02 }, seed = 43,
	}
	layers[#layers + 1] = {
		osc = "breath", t = 0.30, dur = 0.55, vol = 0.09,
		attack = 0.06, release = 0.45, lp = 4200, seed = 45,
	}
	local buf = Synth.render(layers, { length = 0.92 })
	buf = Synth.reverb(buf, SR, { mix = 0.28, decay = 0.6, highpass = 500 })
	buf = Synth.master(buf, 0.88)
	buf = Synth.declick(buf, SR, 0.002, 0.05)
	return buf, { loop = false, gain = 1.0, name = "heart_crush" }
end

-- 4. Save point / checkpoint established.
builders.checkpoint = function()
	local SR = M.SAMPLE_RATE
	local layers = {}
	for _, l in ipairs(bell(0.0, "D6", 0.26, 2.2)) do layers[#layers + 1] = l end
	for _, l in ipairs(bell(0.14, "A5", 0.16, 2.0)) do layers[#layers + 1] = l end
	layers[#layers + 1] = {
		osc = "sine", note = "D4", t = 0, dur = 1.6, vol = 0.10,
		attack = 0.05, release = 1.4, curve = 1.5, seed = 51,
	}
	local buf = Synth.render(layers, { length = 2.2 })
	buf = Synth.reverb(buf, SR, { mix = 0.42, decay = 0.7 })
	buf = Synth.master(buf, 0.8)
	buf = Synth.declick(buf, SR, 0.002, 0.1)
	return buf, { loop = false, gain = 0.9, name = "checkpoint" }
end

-- 5. The rewind itself: time dragging backwards into the save point.
builders.time_rewind = function()
	local SR = M.SAMPLE_RATE
	local layers = {}
	-- descending filter sweep of noise = air being pulled back
	layers[#layers + 1] = {
		osc = "noise", freq = 4000, freqTo = 300, t = 0, dur = 1.15,
		vol = 0.24, attack = 0.02, release = 0.9, lp = 6000, lpTo = 400, seed = 61,
	}
	-- rising then collapsing tone
	layers[#layers + 1] = {
		osc = "triangle", note = "D3", freqTo = hz(Synth.midi("D5")),
		t = 0, dur = 0.95, vol = 0.16, attack = 0.05, release = 0.5,
		vibrato = { hz = 9, depth = 0.03 }, seed = 63,
	}
	-- tape-stop sub
	layers[#layers + 1] = {
		osc = "sine", freq = hz(Synth.midi("A2")), freqTo = hz(Synth.midi("A0")),
		t = 0.0, dur = 1.2, vol = 0.22, attack = 0.02, release = 0.8, seed = 65,
	}
	-- glitch ticks
	for i = 1, 9 do
		layers[#layers + 1] = {
			osc = "square", freq = 1800 + i * 260, t = 0.06 * i, dur = 0.022,
			vol = 0.05, attack = 0.001, release = 0.02, lp = 7000, seed = 100 + i,
		}
	end
	local buf = Synth.render(layers, { length = 1.3 })
	buf = Synth.reverb(buf, SR, { mix = 0.3, decay = 0.65, highpass = 400 })
	buf = Synth.master(buf, 0.85)
	buf = Synth.declick(buf, SR, 0.002, 0.06)
	return buf, { loop = false, gain = 1.0, name = "time_rewind" }
end

-- 6. Death itself.
builders.death = function()
	local SR = M.SAMPLE_RATE
	local layers = {}
	-- dissonant stab (tritone + minor second)
	local stab = { "D4", "Ab4", "Eb5" }
	for i = 1, #stab do
		layers[#layers + 1] = {
			osc = "saw", note = stab[i], t = 0, dur = 0.7, vol = 0.16,
			attack = 0.004, release = 0.6, curve = 2.0, lp = 3400, lpTo = 700,
			drive = 1.6, seed = 70 + i,
		}
	end
	-- body impact
	for _, l in ipairs(heartThud(0.0, 1.3)) do layers[#layers + 1] = l end
	-- the light going out
	layers[#layers + 1] = {
		osc = "sine", freq = hz(Synth.midi("D6")), freqTo = hz(Synth.midi("D3")),
		t = 0.35, dur = 1.5, vol = 0.09, attack = 0.3, release = 1.1, seed = 75,
	}
	layers[#layers + 1] = {
		osc = "breath", t = 0.0, dur = 1.75, vol = 0.06,
		attack = 0.02, release = 1.5, lp = 2400, lpTo = 500, seed = 77,
	}
	local buf = Synth.render(layers, { length = 1.85 })
	buf = Synth.reverb(buf, SR, { mix = 0.34, decay = 0.75, highpass = 450 })
	buf = Synth.master(buf, 0.9)
	buf = Synth.declick(buf, SR, 0.002, 0.09)
	return buf, { loop = false, gain = 1.0, name = "death" }
end

-- 7. Miasma drone (the "scent of the witch" ambience while a loop is unstable).
builders.miasma = function()
	local SR = M.SAMPLE_RATE
	local dur = 10.0
	local layers = {
		{ osc = "saw", note = "A1", t = 0, dur = dur, vol = 0.20,
		  attack = 1.5, release = 1.5, curve = 0.8, lp = 140, seed = 81 },
		{ osc = "saw", note = "Bb1", t = 0, dur = dur, vol = 0.12,
		  attack = 1.8, release = 1.4, curve = 0.8, lp = 130, seed = 83 },
		{ osc = "sine", freq = 32, t = 0, dur = dur, vol = 0.16,
		  attack = 2.0, release = 2.0, seed = 85 },
		{ osc = "breath", t = 0, dur = dur, vol = 0.05,
		  attack = 2.0, release = 2.0, lp = 1800, seed = 87 },
	}
	local buf = Synth.render(layers, { length = dur })
	buf = Synth.reverb(buf, SR, { mix = 0.35, decay = 0.85, highpass = 350 })
	buf = Synth.master(buf, 0.7, 1.0)
	buf = Synth.loopify(buf, SR, 0.5)
	return buf, { loop = true, gain = 1.0, name = "miasma" }
end

-- 8. Heartbeat loop (anxiety underlayer; also the "taboo" pulse).
builders.heartbeat = function()
	local SR = M.SAMPLE_RATE
	local layers = {}
	for _, l in ipairs(heartThud(0.0, 0.75)) do layers[#layers + 1] = l end
	for _, l in ipairs(heartThud(0.26, 0.55)) do layers[#layers + 1] = l end
	local buf = Synth.render(layers, { length = 1.6 })
	buf = Synth.reverb(buf, SR, { mix = 0.18, decay = 0.5, highpass = 300 })
	buf = Synth.master(buf, 0.8)
	buf = Synth.loopify(buf, SR, 0.15)
	return buf, { loop = true, gain = 1.0, name = "heartbeat" }
end

-- 9-12. Tiny UI ticks, kept short to stay snappy in-game.
builders.ui_tick = function()
	local SR = M.SAMPLE_RATE
	local buf = Synth.render({
		{ osc = "sine", note = "A5", t = 0, dur = 0.06, vol = 0.30,
		  attack = 0.001, release = 0.05, curve = 2 },
	}, { length = 0.07 })
	buf = Synth.master(buf, 0.7)
	return Synth.declick(buf, SR, 0.001, 0.01), { loop = false, gain = 0.7, name = "ui_tick" }
end

builders.ui_confirm = function()
	local SR = M.SAMPLE_RATE
	local buf = Synth.render({
		{ osc = "sine", note = "D5", t = 0, dur = 0.10, vol = 0.24, attack = 0.002, release = 0.08 },
		{ osc = "sine", note = "A5", t = 0.06, dur = 0.16, vol = 0.20, attack = 0.002, release = 0.13 },
	}, { length = 0.24 })
	buf = Synth.reverb(buf, SR, { mix = 0.2, decay = 0.4 })
	buf = Synth.master(buf, 0.75)
	return Synth.declick(buf, SR, 0.001, 0.02), { loop = false, gain = 0.8, name = "ui_confirm" }
end

builders.ui_deny = function()
	local SR = M.SAMPLE_RATE
	local buf = Synth.render({
		{ osc = "square", note = "A3", t = 0, dur = 0.09, vol = 0.16, attack = 0.002, release = 0.07, lp = 1800 },
		{ osc = "square", note = "Eb3", t = 0.07, dur = 0.14, vol = 0.14, attack = 0.002, release = 0.11, lp = 1400 },
	}, { length = 0.22 })
	buf = Synth.master(buf, 0.75)
	return Synth.declick(buf, SR, 0.001, 0.02), { loop = false, gain = 0.8, name = "ui_deny" }
end

builders.loop_reset = function()
	local SR = M.SAMPLE_RATE
	local layers = {}
	for _, l in ipairs(bell(0.0, "D5", 0.22, 1.4)) do layers[#layers + 1] = l end
	layers[#layers + 1] = {
		osc = "noise", freq = 3000, freqTo = 600, t = 0, dur = 0.5,
		vol = 0.14, attack = 0.01, release = 0.4, lp = 5000, seed = 91,
	}
	local buf = Synth.render(layers, { length = 1.4 })
	buf = Synth.reverb(buf, SR, { mix = 0.35, decay = 0.7, highpass = 500 })
	buf = Synth.master(buf, 0.82)
	return Synth.declick(buf, SR, 0.002, 0.08), { loop = false, gain = 0.9, name = "loop_reset" }
end

-- 13. Full "you died and came back" sequence, for the loop transition.
builders.return_sequence = function()
	local SR = M.SAMPLE_RATE
	local rewind = builders.time_rewind()
	local death = builders.death()
	local sting = builders.return_by_death()

	local out = {}
	Synth.mixInto(out, death, 0.9, 0)
	Synth.mixInto(out, rewind, 0.85, math.floor(0.55 * SR))
	local stingStart = #out
	Synth.mixInto(out, sting, 1.0, math.floor(0.5 * SR))
	out = Synth.master(out, 0.9)
	out = Synth.declick(out, SR, 0.004, 0.12)
	return out, { loop = false, gain = 1.0, name = "return_sequence" }
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------
M.BUILDERS = builders

M.CUES = {
	"return_by_death", "witch_presence", "heart_crush", "checkpoint",
	"time_rewind", "death", "miasma", "heartbeat",
	"ui_tick", "ui_confirm", "ui_deny", "loop_reset", "return_sequence",
}

-- Metadata used by the loader + docs (loop flag, priority, description).
M.INFO = {
	return_by_death = { loop = false, priority = 10, desc = "The Return by Death sting: minor-second wail + heart crush" },
	witch_presence  = { loop = true,  priority = 3,  desc = "Looping Witch presence bed" },
	heart_crush     = { loop = false, priority = 9,  desc = "Taboo / hand gripping the heart" },
	checkpoint      = { loop = false, priority = 6,  desc = "Save point established" },
	time_rewind     = { loop = false, priority = 8,  desc = "Time dragging backwards" },
	death           = { loop = false, priority = 8,  desc = "Death sting" },
	miasma          = { loop = true,  priority = 2,  desc = "Miasma drone ambience" },
	heartbeat       = { loop = true,  priority = 4,  desc = "Anxiety heartbeat pulse" },
	ui_tick         = { loop = false, priority = 1,  desc = "UI tick" },
	ui_confirm      = { loop = false, priority = 2,  desc = "UI confirm" },
	ui_deny         = { loop = false, priority = 2,  desc = "UI deny" },
	loop_reset      = { loop = false, priority = 7,  desc = "Loop reset chime" },
	return_sequence = { loop = false, priority = 11, desc = "Death -> rewind -> Return by Death (full transition)" },
}

function M.list()
	local out = {}
	for i = 1, #M.CUES do out[i] = M.CUES[i] end
	return out
end

function M.exists(id)
	return builders[id] ~= nil
end

-- Render one cue. Returns buf, info.
function M.build(id)
	local fn = builders[id]
	if not fn then
		return nil, "unknown cue: " .. tostring(id)
	end
	return fn()
end

-- Render every cue into { [id] = { buf = ..., info = ... } }.
-- `only` is an optional list of cue ids (defaults to all of M.CUES).
function M.buildAll(only)
	local out = {}
	local list = only or M.CUES
	for i = 1, #list do
		local id = list[i]
		if builders[id] then
			local buf, info = builders[id]()
			out[id] = { buf = buf, info = info or {} }
		end
	end
	return out
end

-- WAV bytes for one cue (what the asset cache writes to disk).
function M.wav(id, sampleRate)
	local buf, err = M.build(id)
	if not buf then return nil, err end
	return Synth.toWav(buf, sampleRate or M.SAMPLE_RATE)
end

return M
