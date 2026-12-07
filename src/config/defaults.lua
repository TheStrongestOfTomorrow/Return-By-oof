--!optimize 2
-- src/config/defaults.lua
-- Every tunable number in Return-by-Death, in one place. The palette exposes
-- these as live commands and the vault persists whatever you change.
--
-- Nothing in this file may reference a server-side API: this is a
-- client-authoritative prototype driven only by LocalScripts / executors.
local M = {}

M.VERSION = "0.1.0"

M.DEFAULTS = {
	-- Core loop mechanics ---------------------------------------------------
	checkpoint = {
		autoCreate = true,       -- create a save point on first load
		labelPrefix = "Loop",
		maxSlots = 8,
	},

	death = {
		-- How long the "you died" beat lasts before the rewind starts.
		holdSeconds = 1.6,
		-- Per-death type flavour (duration multiplier + extra trauma).
		types = {
			fall = { trauma = 0.55, hold = 1.9 },
			drown = { trauma = 0.7,  hold = 2.6 },
			fire = { trauma = 0.75, hold = 2.0 },
			blade = { trauma = 0.7,  hold = 1.7 },
			crush = { trauma = 0.9,  hold = 2.2 },
			freeze = { trauma = 0.6, hold = 2.8 },
			poison = { trauma = 0.5, hold = 3.0 },
			explosion = { trauma = 0.85, hold = 2.1 },
			unknown = { trauma = 0.5, hold = 1.6 },
		},
	},

	loop = {
		maxIterations = 1000,
		-- Traumas below this are treated as "ghost" (Subaru internalises them).
		ghostThreshold = 0.15,
		-- The taboo: saying the ability out loud triggers a crush.
		tabooEnabled = true,
		tabooKeywords = { "return by death", "return by deth", "rbd" },
	},

	-- Real-character anchoring (what the popular scripts actually do) -------
	anchor = {
		-- Put the real HumanoidRootPart back at the death spot on rewind.
		enabled = true,
		-- Vertical nudge (studs) so you do not respawn inside the floor.
		offset = 0.5,
		-- Refill health after restoring position.
		refill = true,
		-- Force LoadCharacter() on rewind (executor-dependent, may be ignored).
		forceRespawn = false,
		-- Also record every death position so you can review them.
		keepHistory = true,
	},

	-- Autosave: the save point moves forward without asking you -------------
	autosave = {
		enabled = true,
		interval = 30,     -- seconds between automatic save points
		maxHistory = 10,   -- how many old save points to keep
		minMove = 5,       -- studs you must move before it is worth saving
	},

	-- The Witch's grip, on screen -------------------------------------------
	vfx = {
		enabled = true,
		warp = {
			blurSize = 18,
			fadeInDuration = 0.6,
			fadeOutDuration = 0.4,
			tintColor = nil, -- set from the theme at boot when nil
			brightness = -0.1,
			saturation = -0.25,
			yawAmplitude = 2,
			yawFrequency = 4,
			rollAmplitude = 6,
			rollFrequency = 6,
			noiseScale = 8,
			noiseAmplitude = 0.15,
		},
	},

	-- Chat: the taboo listens, and cuts you off mid-sentence ----------------
	chat = {
		enabled = true,
		cooldown = 5,
		censor = true,
		-- The reaction duration per confidence tier (canon: certain = harder).
		durations = { high = 3.0, medium = 2.5, low = 2.0 },
	},

	-- Death-loop rescue ------------------------------------------------------
	deathLoop = {
		enabled = true,
		rapidDeathThreshold = 8,   -- dying faster than this counts as rapid
		rapidDeathsToTrigger = 3,  -- this many rapid deaths = a loop
		rollbackAmount = 1,        -- save points to step back
		resetCooldown = 30,        -- seconds before the counter relaxes
	},

	-- The ability itself ----------------------------------------------------
	ability = {
		enabled = true,
		-- Death is lethal for the client for this long before the rewind: it is
		-- what makes the loop feel like dying rather than teleporting.
		lethalOnDeath = true,
		-- Who can trigger the loop back.
		trigger = "death", -- "death" | "deathAndManual" | "manual"
		-- A ghost death does nothing to the world.
		ghostDeaths = true,
		-- Return-by-death cannot be told to anyone.
		silenceOnMention = true,
	},

	-- Subaru "will" meter: every loop costs something.
	will = {
		enabled = true,
		start = 100,
		max = 100,
		-- Cost formulas live in src/loop/trauma.lua; these are the weights.
		deathCostBase = 6,
		deathCostPerIteration = 1.4,
		recoveryPerSecond = 0.35,
		breakdownAt = 12,
		-- At zero will, the loop still runs but everything desaturates.
		warnAt = 25,
	},

	-- Trauma ledger ---------------------------------------------------------
	trauma = {
		enabled = true,
		decayPerLoop = 0.06,
		maxPerIteration = 1.0,
		memoryScale = 0.65, -- how much of a memory is kept next loop
	},

	-- Time / simulation -----------------------------------------------------
	time = {
		enabled = true,
		-- Clock the world advances while looping, in seconds per loop.
		secondsPerLoop = 60,
		-- Checkpoint timestamps are replayed verbatim.
		replayFirstSeconds = 2.0,
	},

	-- Audio -----------------------------------------------------------------
	audio = {
		enabled = true,
		masterVolume = 0.7,
		-- Asset pipeline: getcustomasset + writefile (NO marketplace IDs).
		useCustomAssets = true,
		cacheDir = "return-by-death/audio",
		sampleRate = 22050,
		-- Cues that must exist; the rest are built lazily.
		eager = {
			"return_by_death", "heart_crush", "death", "checkpoint",
			"time_rewind", "ui_tick", "ui_confirm", "ui_deny",
		},
		musicVolume = 0.45,
		sfxVolume = 0.85,
		-- Ambient layers while inside a loop.
		ambience = { "miasma" },
		-- Optional override: map cue id -> your own rbxassetid string (that you
		-- own). Left empty on purpose: Roblox privatised third-party audio in
		-- 2022, so hardcoded IDs of someone else's rip play nothing.
		overrides = {},

		-- Bring your own audio. Executors' getcustomasset() accepts ANY local
		-- file, not just WAV - so an mp3/ogg/flac/m4a in the workspace folder
		-- is used in place of the synthesised cue. Nothing is uploaded.
		--
		-- Drop files named after the cue (or one of its aliases) into:
		importDirs = { "return-by-death/audio/import" },
		-- On first run, stream the bundled recording from the repository into
		-- the import folder. getcustomasset cannot read a URL, so the file has
		-- to exist locally first; after that it is just another user file.
		fetchBundled = true,
		--
		-- Recognised names (case/spaces/punctuation ignored):
		--   call_of_the_witch.mp3   return_by_death.ogg   rbd.wav
		--   heart_crush.flac        death_sting.mp3       checkpoint.m4a
		-- Plain numbers also work: 1.mp3 .. 13.mp3 map to the cue table order.
		--
		-- Or point at absolute paths explicitly:
		files = {},
		--   files = { return_by_death = "C:/Users/me/Music/cotw.mp3" },
		--
		-- Verify the file actually plays; if Roblox rejects it, fall back to
		-- the synthesised version instead of going silent.
		verifySources = true,
	},

	-- UI --------------------------------------------------------------------
	ui = {
		theme = "witch_red",
		scale = 1,
		showHud = true,
		showLedger = true,
		position = { x = 24, y = 90 },
		-- The screen-space overlay that sells a death.
		deathVignette = true,
		vignette_color = { 8, 0, 2 },
		-- Subaru vision: chromatic, desaturated, pulsing on loop.
		visionWarp = true,
		heartsOnHud = true,
	},

	-- Debug ----------------------------------------------------------------
	debug = {
		enabled = false,
		verbose = false,
		-- Draw loop iteration + will in the console HUD.
		console = true,
	},

	-- Where things persist (executor filesystem only, never server-side).
	storage = {
		folder = "RETURN_BY_DEATH",
		ledgerFile = "ledger.json",
		settingsFile = "settings.json",
	},
}

-- Deep merge, used when loading persisted settings over the defaults.
local function merge(base, over)
	for k, v in pairs(over or {}) do
		if type(v) == "table" and type(base[k]) == "table" then
			merge(base[k], v)
		else
			base[k] = v
		end
	end
	return base
end

M.merge = merge

return M
