--!optimize 2
-- src/audio/manager.lua
-- Plays cues. Resolves a cue -> SoundId through src/audio/assetcache (generated
-- WAVs via getcustomasset), falling back to Roblox service sounds only when the
-- host explicitly supplies one in config.audio.overrides.
--
-- Everything here is client-side: Sound objects parented to SoundService and
-- played with PlayLocalSound, so nothing replicates to the server.
local AssetCache = require("src.audio.assetcache")
local Cues = require("src.audio.cues")

local M = {}

local function getService(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	if ok then return svc end
	return nil
end

function M.create(opts)
	opts = opts or {}
	local config = opts.config or {}
	local events = opts.events

	local soundService = getService("SoundService")
	local cache = AssetCache.createLoader({
		cacheDir = config.cacheDir or AssetCache.DEFAULT_DIR,
		sampleRate = config.sampleRate,
		disabled = config.useCustomAssets == false,
		sync = opts.sync,
		env = opts.env,
	})

	local sounds = {}          -- cue id -> Sound instance
	local loops = {}           -- cue id -> Sound instance (looping layers)
	local overrides = config.overrides or {}
	local masterVolume = config.masterVolume or 0.7
	local sfxVolume = config.sfxVolume or 0.85
	local musicVolume = config.musicVolume or 0.45
	local muted = config.enabled == false
	local stats = { played = 0, missing = 0 }

	local function applyVolume(sound, cueId)
		local info = Cues.INFO[cueId] or {}
		local bus = info.loop and musicVolume or sfxVolume
		sound.Volume = math.clamp and math.clamp(masterVolume * bus, 0, 10)
			or math.max(0, math.min(masterVolume * bus, 10))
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

	-- Resolve an id and attach it to a Sound instance. async unless opts.sync.
	local function attach(sound, cueId, callback)
		if overrides[cueId] then
			sound.SoundId = overrides[cueId]
			if callback then callback(overrides[cueId]) end
			return overrides[cueId]
		end
		local cached = cache.uri(cueId)
		if cached then
			sound.SoundId = cached
			if callback then callback(cached) end
			return cached
		end
		cache.load(cueId, function(uri)
			if uri and sound and sound.Parent then
				sound.SoundId = uri
			end
			if callback then callback(uri) end
		end)
		return nil
	end

	local manager = {
		cache = cache,
		muted = muted,
		soundService = soundService,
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
		sound.TimePosition = 0
		if playOpts.volume then
			local info = Cues.INFO[cueId] or {}
			local bus = info.loop and musicVolume or sfxVolume
			sound.Volume = masterVolume * bus * playOpts.volume
		end
		attach(sound, cueId)
		if type(soundService) == "table" and type(soundService.PlayLocalSound) == "function" then
			pcall(function() soundService:PlayLocalSound(sound) end)
		else
			pcall(function() sound:Play() end)
		end
		stats.played = stats.played + 1
		if events then
			events:emit("soundPlayed", { cue = cueId, volume = sound.Volume })
		end
		return sound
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
			attach(sound, cueId)
		end
		pcall(function()
			if type(soundService) == "table" and type(soundService.PlayLocalSound) == "function" then
				soundService:PlayLocalSound(sound)
			else
				sound:Play()
			end
		end)
		return sound
	end

	function manager.stopLoop(cueId)
		local sound = loops[cueId]
		if sound then
			pcall(function() sound:Stop() end)
		end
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
		for cueId, sound in pairs(sounds) do applyVolume(sound, cueId:gsub("^loop_", "")) end
		return masterVolume
	end

	function manager.stats()
		return {
			played = stats.played,
			missing = stats.missing,
			cache = cache.stats(),
		}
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
