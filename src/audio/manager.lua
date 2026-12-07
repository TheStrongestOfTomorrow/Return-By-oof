--!optimize 2
-- src/audio/manager.lua
-- Plays cues. Every cue is resolved through src/audio/assetcache, which prefers
-- the user's own audio file, then an explicit override, then our synthesised
-- WAV. All playback is client-side (SoundService:PlayLocalSound), so nothing
-- replicates and nothing requires a server.
--
-- VERIFY-AND-FALLBACK: a local file can exist, sniff as a valid MP3, and still
-- be rejected by Roblox (codec, sample rate, truncation). We listen for the
-- Sound to fail to load / never mark TimeLength, and if that happens we drop the
-- user source for that cue and replay the synthesised one - so the experience
-- degrades to "our version" instead of silence.
local AssetCache = require("src.audio.assetcache")
local Cues = require("src.audio.cues")
local Library = require("src.audio.library")

local M = {}

local function getService(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	if ok then return svc end
	return nil
end

local function spawn(fn)
	if type(task) == "table" and type(task.spawn) == "function" then
		return task.spawn(fn)
	end
	return fn()
end

function M.create(opts)
	opts = opts or {}
	local config = opts.config or {}
	local events = opts.events

	local soundService = getService("SoundService")
	local cache = AssetCache.createLoader({
		cacheDir = config.cacheDir or AssetCache.DEFAULT_DIR,
		importDirs = config.importDirs,
		files = config.files,
		overrides = config.overrides,
		sampleRate = config.sampleRate,
		disabled = config.useCustomAssets == false,
		sync = opts.sync,
		env = opts.env,
		fs = opts.fs,
	})

	local sounds = {}          -- cue id -> Sound instance
	local loops = {}           -- cue id -> Sound instance (looping layers)
	local failures = {}        -- cue id -> true when the user source failed
	local masterVolume = config.masterVolume or 0.7
	local sfxVolume = config.sfxVolume or 0.85
	local musicVolume = config.musicVolume or 0.45
	local muted = config.enabled == false
	local verify = config.verifySources ~= false
	local stats = { played = 0, missing = 0, fallbacks = 0 }

	local function applyVolume(sound, cueId)
		local info = Cues.INFO[cueId] or {}
		local bus = info.loop and musicVolume or sfxVolume
		-- A quiet recording needs makeup gain; it describes the moment, not the
		-- file, so the multiplier applies whatever the source turns out to be.
		local gain = Library.adjustFor(cueId).gain or 1
		local v = masterVolume * bus * gain
		if math.clamp then
			sound.Volume = math.clamp(v, 0, 10)
		else
			sound.Volume = math.max(0, math.min(v, 10))
		end
	end

	local function ensureSound(cueId)
		if not soundService then return nil end
		local existing = sounds[cueId]
		if existing then return existing end
		local ok, snd = pcall(function()
			local s = Instance.new("Sound")
			s.Name = "RBD_" .. cueId
			s.Parent = soundService
			return s
		end)
		if not ok or not snd then return nil end
		sounds[cueId] = snd
		return snd
	end

	-- Watch one play attempt. If the source never loads, fall back to synths.
	local function verifyPlayback(sound, cueId, origin)
		if not verify or origin == "synth" then return end
		local settled = false
		local connections = {}

		local function cleanup()
			for i = 1, #connections do
				pcall(function() connections[i]:Disconnect() end)
			end
			connections = {}
		end

		local function markFailed(reason)
			if settled then return end
			settled = true
			cleanup()
			failures[cueId] = true
			stats.fallbacks = stats.fallbacks + 1
			cache.invalidate(cueId)
			if events then
				events:emit("audioFallback", {
					cue = cueId, origin = origin, reason = reason,
				})
			end
			if type(warn) == "function" then
				warn(string.format(
					"[return-by-death] %s failed to play from '%s' (%s); using synthesised audio",
					cueId, tostring(origin), tostring(reason)
				))
			end
			-- Suspend verification so the retry is not immediately re-judged.
			local previous = verify
			verify = false
			pcall(function() sound:Stop() end)
			local uri = cache.uri(cueId)
			if uri then
				sound.SoundId = uri
				pcall(function()
					if soundService and soundService.PlayLocalSound then
						soundService:PlayLocalSound(sound)
					else
						sound:Play()
					end
				end)
			end
			verify = previous
		end

		local function markOk()
			if settled then return end
			settled = true
			cleanup()
		end

		local ok1 = pcall(function()
			connections[#connections + 1] = sound.Loaded:Connect(function()
				markOk()
			end)
		end)
		_ = ok1

		pcall(function()
			connections[#connections + 1] = sound.Ended:Connect(function()
				if (sound.TimeLength or 0) == 0 then
					markFailed("ended immediately with no length")
				end
			end)
		end)

		-- Sound.Loaded stays false when Roblox refuses the asset.
		spawn(function()
			local waited = 0
			while not settled and waited < 1.5 do
				if type(task) == "table" and type(task.wait) == "function" then
					task.wait(0.1)
				end
				waited = waited + 0.1
				if (sound.TimeLength or 0) > 0 then
					markOk()
					return
				end
			end
			if not settled and (sound.TimeLength or 0) == 0 then
				markFailed("no TimeLength after 1.5s")
			end
		end)
	end

	-- Resolve + attach a source to a Sound instance.
	local function attach(sound, cueId, origin, callback)
		local uri = cache.uri(cueId)
		if uri then
			sound.SoundId = uri
			if callback then callback(uri, cache.origin(cueId)) end
			return uri
		end
		cache.load(cueId, function(nextUri, _, resolvedOrigin)
			if nextUri and sound and sound.Parent then
				sound.SoundId = nextUri
				verifyPlayback(sound, cueId, resolvedOrigin or origin)
			end
			if callback then callback(nextUri, resolvedOrigin or origin) end
		end)
		return nil
	end

	local function playSound(sound, cueId)
		if soundService and type(soundService.PlayLocalSound) == "function" then
			pcall(function() soundService:PlayLocalSound(sound) end)
		else
			pcall(function() sound:Play() end)
		end
		_ = cueId
	end

	local manager = {
		cache = cache,
		muted = muted,
		soundService = soundService,
		verify = verify,
	}

	function manager.warm(done)
		return cache.warm(opts.eager or config.eager or Cues.CUES, done)
	end

	-- Fire a one-shot cue.
	function manager.play(cueId, playOpts)
		playOpts = playOpts or {}
		if muted and not playOpts.force then return nil end
		if not Cues.exists(cueId) then
			stats.missing = stats.missing + 1
			return nil
		end
		local sound = ensureSound(cueId)
		if not sound then return nil end
		applyVolume(sound, cueId)
		sound.Looped = false

		pcall(function() sound.TimePosition = 0 end)

		if playOpts.volume then
			local info = Cues.INFO[cueId] or {}
			local bus = info.loop and musicVolume or sfxVolume
			sound.Volume = masterVolume * bus * playOpts.volume
		end
		local origin = cache.origin(cueId)
		attach(sound, cueId, origin or "synth")
		playSound(sound, cueId)
		manager.seekPastSilence(sound, cueId)
		stats.played = stats.played + 1
		if events then
			events:emit("soundPlayed", {
				cue = cueId, origin = cache.origin(cueId), volume = sound.Volume,
			})
		end
		return sound
	end

	-- Recordings can open with silence; the bundled cue has 0.85 s of it. A
	-- seek is only honoured once the Sound has loaded, so this runs after play
	-- and retries on the Loaded signal when one is available.
	function manager.seekPastSilence(sound, cueId)
		local startAt = Library.adjustFor(cueId).startAt
		if not startAt or startAt <= 0 or not sound then return false end

		local function seek()
			local ok = pcall(function()
				if (sound.TimeLength or 0) > startAt then
					sound.TimePosition = startAt
				end
			end)
			return ok
		end

		if seek() then
			-- Also re-apply once Loaded fires: TimeLength is 0 before that, and
			-- some executors report the seek as successful anyway.
			pcall(function()
				local conn = sound.Loaded:Connect(function()
					seek()
					pcall(function() conn:Disconnect() end)
				end)
			end)
			return true
		end
		return false
	end

	-- Start (or reuse) a looping bed.
	function manager.startLoop(cueId)
		if muted then return nil end
		local sound = loops[cueId]
		if not sound then
			sound = ensureSound("loop_" .. cueId)
			if not sound then return nil end
			loops[cueId] = sound
			sound.Looped = true
			applyVolume(sound, cueId)
			attach(sound, cueId, cache.origin(cueId) or "synth")
		end
		playSound(sound, cueId)
		return sound
	end

	function manager.stopLoop(cueId)
		local sound = loops[cueId]
		if sound then pcall(function() sound:Stop() end) end
	end

	function manager.stopAll()
		for _, sound in pairs(sounds) do pcall(function() sound:Stop() end) end
		for _, sound in pairs(loops) do pcall(function() sound:Stop() end) end
	end

	function manager.setMuted(value)
		muted = value == true
		manager.muted = muted
		if muted then manager.stopAll() end
		return muted
	end

	function manager.setVolume(volume)
		masterVolume = math.max(0, math.min(volume or 0, 1))
		for cueId, sound in pairs(sounds) do
			applyVolume(sound, (cueId:gsub("^loop_", "")))
		end
		return masterVolume
	end

	function manager.stats()
		return {
			played = stats.played,
			missing = stats.missing,
			fallbacks = stats.fallbacks,
			cache = cache.stats(),
		}
	end

	-- Report where each cue is coming from (used by the palette + HUD).
	function manager.sources()
		local report = cache.sources()
		for i = 1, #report.rows do
			local row = report.rows[i]
			row.failed = failures[row.cue] == true
		end
		return report
	end

	function manager.refreshSources()
		failures = {}
		return cache.refreshSources()
	end

	-- Ask a Sound to load so we can prove the source works BEFORE a dramatic
	-- moment depends on it. Returns the Sound (or nil).
	function manager.preflight(cueId)
		local sound = ensureSound(cueId)
		if not sound then return nil end
		attach(sound, cueId, cache.origin(cueId) or "synth")
		return sound
	end

	-- High-level reactions to engine events.
	function manager.bind(engine)
		if not engine or not events then return manager end
		events:on("died", function(payload)
			if payload.death and payload.death.cue then
				manager.play(payload.death.cue)
			end
			manager.play("return_by_death")
		end)
		events:on("rewound", function()
			manager.play("time_rewind")
			manager.startLoop("witch_presence")
		end)
		events:on("respawned", function()
			manager.play("loop_reset")
		end)
		events:on("breakdown", function()
			manager.play("heart_crush")
			manager.startLoop("heartbeat")
		end)
		events:on("checkpointCreated", function()
			manager.play("checkpoint")
		end)
		return manager
	end

	function manager.destroy()
		manager.stopAll()
		for _, sound in pairs(sounds) do pcall(function() sound:Destroy() end) end
		for _, sound in pairs(loops) do pcall(function() sound:Destroy() end) end
		sounds, loops = {}, {}
	end

	return manager
end

return M
