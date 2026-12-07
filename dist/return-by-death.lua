--!optimize 2
-- Return-by-Death 0.1.0 -- Re:Zero style loop workbench (client-side)
-- Build: 0.1.0-28e6bca063ff
-- Generated deterministically by tools/bundle.lua. Do not edit by hand.
-- 40 modules, 256357 bytes of source.
--
--   mods.presets                 1693 bytes  82f024084b7b9d28
--   mods.registry                3075 bytes  aa43cd2b4ee00c30
--   mods.themes                   398 bytes  ee53ef98ff24b4d0
--   src.audio.assetcache        11903 bytes  b174bce053383470
--   src.audio.cues              18758 bytes  2c3802186b8da4f8
--   src.audio.fetch              7088 bytes  47946308d6e473d8
--   src.audio.library            2370 bytes  e71aa978c639f670
--   src.audio.manager           10898 bytes  96bf54207f50dcc0
--   src.audio.sources           12125 bytes  d64fd807a69aac80
--   src.audio.synth             17046 bytes  b20dadd05e9346a4
--   src.config.deaths            3884 bytes  9763cfd8cd0110c0
--   src.config.defaults          7733 bytes  11b2c1c8bc9e9e48
--   src.config.theme             2151 bytes  318026981db87d70
--   src.core.bit32               3297 bytes  3a58d038a510d797
--   src.core.class               1460 bytes  34273a7002580fa8
--   src.core.events              2182 bytes  688168f8db75a860
--   src.core.json                6461 bytes  bcab92983c840ce8
--   src.core.util                4716 bytes  621279109f02f8e0
--   src.loop.anchor              9516 bytes  373143a89672b0a0
--   src.loop.autosave            4355 bytes  9ef3f13850e32548
--   src.loop.checkpoint          2627 bytes  003a73f8af8286c0
--   src.loop.clock               1921 bytes  a71367881f3bfa90
--   src.loop.engine             15629 bytes  4827d7909c0aee20
--   src.loop.ledger              6116 bytes  be9604981390aaa0
--   src.loop.trauma              3438 bytes  42beea98c1ba6b88
--   src.loop.world               2720 bytes  0afae3b8fb8bb760
--   src.net.local                2552 bytes  b1d3c758c040cdf8
--   src.state.ability            3463 bytes  7e3977d8a5ff3590
--   src.state.chat               6492 bytes  f9ad2d789ee6f697
--   src.state.session            7604 bytes  46fa8af075f98ad8
--   src.state.taboo              9926 bytes  ea1692ff6962c538
--   src.storage.fs               5844 bytes  cf24e50079aa5f10
--   src.storage.vault            4075 bytes  0110b85f2cd4b878
--   src.ui.app                  16984 bytes  2cc86eaf88027900
--   src.ui.hud                   6594 bytes  9100fe484c89c680
--   src.ui.palette               6952 bytes  c759e068a1681658
--   src.ui.vfx                   8263 bytes  df2e1368d567c667
--   src.ui.widgets               4570 bytes  b53605a05d6d1a97
--   src.util.signal              2381 bytes  aaba78e0fa0e8678
--   ui-lib.window                7097 bytes  b020b928a9dc6768

local __RBD_BUILD = "0.1.0-28e6bca063ff"
local __RBD_MODULES = {}
local __RBD_LOADED = {}
local __RBD_LOADING = {}

local function __RBD_REQUIRE(id)
	local key = id:gsub("/", "."):gsub("%.lua$", "")
	if __RBD_LOADED[key] ~= nil then
		return __RBD_LOADED[key]
	end
	local factory = __RBD_MODULES[key]
	if not factory then
		error("[return-by-death] module not found in bundle: " .. tostring(id))
	end
	if __RBD_LOADING[key] then
		error("[return-by-death] cyclic require detected: " .. tostring(key))
	end
	__RBD_LOADING[key] = true
	local res = factory(__RBD_REQUIRE)
	if res == nil then res = true end
	__RBD_LOADING[key] = nil
	__RBD_LOADED[key] = res
	return res
end

-- ======================================================================
-- mods.presets
-- ======================================================================
__RBD_MODULES["mods.presets"] = function(require)
--!optimize 2
-- mods/presets.lua
-- Difficulty / mood presets. A preset is a patch over the default config, so
-- adding one never requires touching src/config/defaults.lua.
local M = {}

local PRESETS = {
	{
		id = "casual",
		name = "Casual Loop",
		description = "Cheap deaths, kind will meter. Good for exploring the HUD.",
		patch = {
			will = { deathCostBase = 3, deathCostPerIteration = 0.6, start = 100 },
			trauma = { memoryScale = 0.8 },
			death = { holdSeconds = 1.2 },
			loop = { tabooEnabled = true },
		},
	},
	{
		id = "canon",
		name = "Canon (Re:Zero)",
		description = "Deaths hurt, will runs out, and the taboo is always listening.",
		patch = {
			will = { deathCostBase = 6, deathCostPerIteration = 1.4, start = 100 },
			trauma = { memoryScale = 0.65 },
			loop = { tabooEnabled = true },
			audio = { musicVolume = 0.5 },
		},
	},
	{
		id = "brutal",
		name = "Brutal",
		description = "Three deaths and you are broken. Ghost deaths, constant dread.",
		patch = {
			will = { deathCostBase = 12, deathCostPerIteration = 2.6, start = 60, breakdownAt = 20 },
			trauma = { memoryScale = 0.5 },
			death = { holdSeconds = 2.4 },
			audio = { musicVolume = 0.6, sfxVolume = 1.0 },
		},
	},
	{
		id = "ghost",
		name = "Ghost Play",
		description = "Silent dread, no audio, maximum memory. For writing/streaming.",
		patch = {
			audio = { enabled = false },
			ui = { deathVignette = false },
			will = { deathCostBase = 4 },
		},
	},
}

function M.list()
	local out = {}
	for i = 1, #PRESETS do out[i] = PRESETS[i] end
	return out
end

function M.get(id)
	for i = 1, #PRESETS do
		if PRESETS[i].id == id then return PRESETS[i] end
	end
	return PRESETS[1]
end

return M
end

-- ======================================================================
-- mods.registry
-- ======================================================================
__RBD_MODULES["mods.registry"] = function(require)
--!optimize 2
-- mods/registry.lua
-- Runtime registry for themes, sound profiles, and death tables, so a mod can
-- add content without editing src/.
local Themes = require("mods.themes")
local Presets = require("mods.presets")

local M = {}

local themeMap, themeOrder = {}, {}
local presetMap, presetOrder = {}, {}
local deathMap, deathOrder = {}, {}
local hookMap = {}

local function registerThemeImpl(theme)
	if type(theme) ~= "table" or type(theme.id) ~= "string" then
		return false, "theme requires a string id"
	end
	if not themeMap[theme.id] then
		themeOrder[#themeOrder + 1] = theme.id
	end
	themeMap[theme.id] = theme
	return true
end

local function registerPresetImpl(preset)
	if type(preset) ~= "table" or type(preset.id) ~= "string" then
		return false, "preset requires a string id"
	end
	if not presetMap[preset.id] then
		presetOrder[#presetOrder + 1] = preset.id
	end
	presetMap[preset.id] = preset
	return true
end

local function registerDeathImpl(death)
	if type(death) ~= "table" or type(death.id) ~= "string" then
		return false, "death requires a string id"
	end
	if not deathMap[death.id] then
		deathOrder[#deathOrder + 1] = death.id
	end
	deathMap[death.id] = death
	return true
end

function M.registerTheme(theme) return registerThemeImpl(theme) end
function M.registerPreset(preset) return registerPresetImpl(preset) end
function M.registerDeath(death) return registerDeathImpl(death) end

function M.on(kind, fn)
	if type(fn) ~= "function" then return end
	hookMap[kind] = hookMap[kind] or {}
	hookMap[kind][#hookMap[kind] + 1] = fn
end

function M.emitHook(kind, payload)
	local list = hookMap[kind]
	if not list then return 0 end
	local ran = 0
	for i = 1, #list do
		if pcall(list[i], payload) then ran = ran + 1 end
	end
	return ran
end

function M.getTheme(id) return themeMap[id] or themeMap[themeOrder[1]] end
function M.getPreset(id) return presetMap[id] or presetMap[presetOrder[1]] end
function M.getDeath(id) return deathMap[id] end

function M.listThemes()
	local out = {}
	for i = 1, #themeOrder do out[i] = themeMap[themeOrder[i]] end
	return out
end

function M.listPresets()
	local out = {}
	for i = 1, #presetOrder do out[i] = presetMap[presetOrder[i]] end
	return out
end

function M.listDeaths()
	local out = {}
	for i = 1, #deathOrder do out[i] = deathMap[deathOrder[i]] end
	return out
end

-- Apply a mod bundle: { themes = {...}, presets = {...}, deaths = {...} }
function M.applyMods(mods)
	if type(mods) ~= "table" then return false, "mods must be a table" end
	local applied = 0
	for _, theme in ipairs(mods.themes or {}) do
		if registerThemeImpl(theme) then applied = applied + 1 end
	end
	for _, preset in ipairs(mods.presets or {}) do
		if registerPresetImpl(preset) then applied = applied + 1 end
	end
	for _, death in ipairs(mods.deaths or {}) do
		if registerDeathImpl(death) then applied = applied + 1 end
	end
	return true, applied
end

-- Built-ins
for _, theme in ipairs(Themes.list()) do
	registerThemeImpl(theme)
end
for _, preset in ipairs(Presets.list()) do
	registerPresetImpl(preset)
end

return M
end

-- ======================================================================
-- mods.themes
-- ======================================================================
__RBD_MODULES["mods.themes"] = function(require)
--!optimize 2
-- mods/themes.lua
-- Theme definitions are re-exported from src/config/theme.lua so a mod author
-- has one documented place to add palettes.
local Theme = require("src.config.theme")

local M = {}

function M.list()
	local out = {}
	local ids = Theme.ids()
	for i = 1, #ids do
		out[i] = Theme.get(ids[i])
	end
	return out
end

function M.get(id)
	return Theme.get(id)
end

return M
end

-- ======================================================================
-- src.audio.assetcache
-- ======================================================================
__RBD_MODULES["src.audio.assetcache"] = function(require)
--!optimize 2
-- src/audio/assetcache.lua
-- Resolves a cue id -> a SoundId the client can actually play.
--
-- THREE SOURCES, in priority order (see src/audio/sources.lua):
--
--   1. an explicit override            config.audio.overrides[cue] = "rbxassetid://..."
--   2. a user-supplied audio file       <workspace>/return-by-death/audio/import/*.mp3
--   3. the synthesised cue              src/audio/cues.lua -> WAV in the cache
--
-- Why source 2 matters: executors ship getcustomasset(), which accepts ANY file
-- already sitting in the workspace folder - mp3, ogg, flac, m4a, wav. So a user
-- who has the real "Call of the Witch" can drop it in and get the actual track
-- instead of our evocation. Nothing is uploaded and nothing is fetched: we just
-- hand getcustomasset the path they created.
--
-- Why source 3 still exists: Roblox privatised all third-party audio longer than
-- 6 s on 2022-03-22, so a hardcoded rbxassetid of somebody's rip plays nothing.
-- The synthesised fallback is always available, needs no internet, and is what
-- makes the project work out of the box.
--
-- Every resolved cue is *verified* once playback starts: if Roblox rejects the
-- file (bad container, truncated download, unsupported codec) we hear about it
-- via Sound.Loaded/Ended and fall back to the synthesised version automatically.
local Synth = require("src.audio.synth")
local Sources = require("src.audio.sources")
local Cues = require("src.audio.cues")

local M = {}

M.DEFAULT_DIR = "return-by-death/audio"
M.SOURCES = { "user", "override", "synth" }

local function lookupGlobal(name, env)
	if type(env) == "table" and env[name] ~= nil then return env[name] end
	local v = rawget(_G, name)
	if v ~= nil then return v end
	if type(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and type(g) == "table" and g[name] ~= nil then
			return g[name]
		end
	end
	return nil
end

local function spawn(fn)
	if type(task) == "table" and type(task.spawn) == "function" then
		return task.spawn(fn)
	end
	return fn()
end

function M.createLoader(opts)
	opts = opts or {}
	local env = opts.env
	local cacheDir = (opts.cacheDir or M.DEFAULT_DIR):gsub("/+$", "")
	local importDirs = opts.importDirs or { cacheDir .. "/import" }
	local forceRefresh = opts.forceRefresh == true
	local disabled = opts.disabled == true

	local getcustomasset = lookupGlobal("getcustomasset", env)
		or lookupGlobal("getsynasset", env)
	local writefile = lookupGlobal("writefile", env)
	local readfile = lookupGlobal("readfile", env)
	local isfile = lookupGlobal("isfile", env)
	local makefolder = lookupGlobal("makefolder", env)
	local isfolder = lookupGlobal("isfolder", env)

	local supported = not disabled
		and type(getcustomasset) == "function"
		and type(writefile) == "function"
		and type(isfile) == "function"
		and type(makefolder) == "function"

	-- FS wrapper used for import scanning + validation.
	local Fs = require("src.storage.fs")
	local fs = opts.fs or Fs.create({ env = env })

	local uris = {}          -- cue id -> SoundId (for Sound.SoundId)
	local uriPaths = {}      -- cue id -> local path (for getcustomasset() calls)
	local origins = {}       -- cue id -> "user" | "override" | "synth"
	local pending = {}
	local folderReady = false
	local scanCache = nil
	local stats = { synthesized = 0, cached = 0, userFiles = 0, failed = 0, bytes = 0, rejected = 0 }

	local function ensureDirs()
		if folderReady or not supported then return end
		for _, dir in ipairs({ cacheDir, importDirs[1] }) do
			local acc = {}
			for part in tostring(dir):gmatch("[^/]+") do
				acc[#acc + 1] = part
				local path = table.concat(acc, "/")
				local exists = false
				if type(isfolder) == "function" then
					local ok, res = pcall(isfolder, path)
					exists = ok and res == true
				end
				if not exists then pcall(makefolder, path) end
			end
		end
		folderReady = true
	end

	local function cuePath(id) return cacheDir .. "/" .. id .. ".wav" end
	local function metaPath(id) return cacheDir .. "/" .. id .. ".json" end

	local function fileExists(path)
		if type(isfile) ~= "function" then return false end
		local ok, res = pcall(isfile, path)
		return ok and res == true
	end

	local function uriFor(path)
		local ok, uri = pcall(getcustomasset, path)
		if ok and type(uri) == "string" and uri ~= "" then
			return uri
		end
		return nil
	end

	-- ---------------------------------------------------------------- user files

	-- The bundled recording lives in the repository, but getcustomasset cannot
	-- read a URL. Pull it into the import folder once, before scanning, so it
	-- is indistinguishable from a file the user dropped there themselves.
	local bundledState = nil   -- nil = not tried, table = result
	local function fetchBundled()
		if bundledState then return bundledState end
		if not supported or opts.fetchBundled == false then
			bundledState = { ok = false, reason = "disabled or unsupported" }
			return bundledState
		end

		local okReq, Library = pcall(require, "src.audio.library")
		local okFetch, Fetch = pcall(require, "src.audio.fetch")
		if not okReq or not okFetch or not Library or not Fetch then
			bundledState = { ok = false, reason = "library/fetch module unavailable" }
			return bundledState
		end

		local spec = Library.BUNDLED
		local ok, pathOrReason, meta = pcall(Fetch.ensureBundledCue, {
			spec = spec,
			dir = importDirs[1],
			env = env,
			fs = fs,
			sources = Sources,
			force = opts.forceRefresh == true,
		})

		if ok and pathOrReason then
			bundledState = {
				ok = true,
				path = pathOrReason,
				existing = meta and meta.existing or false,
				bytes = meta and meta.bytes or nil,
				cue = spec.cue,
			}
		else
			bundledState = {
				ok = false,
				reason = tostring(pathOrReason),
				cue = spec.cue,
			}
		end
		return bundledState
	end

	-- Scan the import folder. Cached; call refreshSources() after changing files.
	local function scanUser()
		if scanCache then return scanCache end
		ensureDirs()
		fetchBundled()
		local entries = Sources.scan({ fs = fs, env = env, dirs = importDirs })
		local map, rejected = Sources.index(entries)
		scanCache = { entries = entries, map = map, rejected = rejected }
		return scanCache
	end

	-- Explicit per-cue paths from config.audio.files = { return_by_death = "..." }
	local hintMap = nil
	local function scanHints()
		if hintMap then return hintMap end
		hintMap = Sources.fromHints(opts.files, fs)
		return hintMap
	end

	local function userEntry(id)
		local hints = scanHints()
		if hints[id] and hints[id].valid then return hints[id] end
		local scan = scanUser()
		return scan.map[id]
	end

	-- ---------------------------------------------------------------- synth
	local function synthesize(id)
		ensureDirs()
		local buf, buildErr = Cues.build(id)
		if not buf then return nil, buildErr or "render failed" end
		local wav = Synth.toWav(buf, opts.sampleRate or Synth.SAMPLE_RATE)
		local ok, writeErr = pcall(writefile, cuePath(id), wav)
		if not ok then return nil, "writefile failed: " .. tostring(writeErr) end
		stats.synthesized = stats.synthesized + 1
		stats.bytes = stats.bytes + #wav
		local info = Cues.INFO[id] or {}
		pcall(writefile, metaPath(id), string.format(
			'{"cue":"%s","source":"synth","sampleRate":%d,"samples":%d,"loop":%s}',
			id, opts.sampleRate or Synth.SAMPLE_RATE, #buf, tostring(info.loop == true)
		))
		local uri = uriFor(cuePath(id))
		if uri then uriPaths[id] = cuePath(id) end
		return uri
	end

	local loader = {
		supported = supported,
		cacheDir = cacheDir,
		importDir = importDirs[1],
		uris = uris,
	}

	function loader.stats() return stats end
	function loader.isReady(id) return uris[id] ~= nil end
	function loader.origin(id) return origins[id] end
	function loader.uriPath(id) return uriPaths[id] end

	-- Which source would serve this cue right now?
	function loader.resolve(id)
		local ov = (opts.overrides or {})[id]
		if ov then return "override", ov end
		local entry = userEntry(id)
		if entry then return "user", entry.path end
		return "synth", cuePath(id)
	end

	-- Drop a resolved cue so it re-resolves from scratch (after a failed play).
	function loader.invalidate(id)
		uris[id] = nil
		uriPaths[id] = nil
		origins[id] = nil
	end

	function loader.refreshSources()
		scanCache = nil
		hintMap = nil
		bundledState = nil
		for id in pairs(uris) do
			loader.invalidate(id)
		end
		return scanUser()
	end

	-- What happened to the bundled recording (downloaded / already there / why not).
	function loader.bundled()
		return fetchBundled()
	end

	-- Force a re-download of the bundled recording.
	function loader.refetchBundled()
		bundledState = nil
		scanCache = nil
		opts.forceRefresh = true
		local result = fetchBundled()
		opts.forceRefresh = false
		return result
	end

	function loader.sources()
		local scan = scanUser()
		local rows = {}
		for _, id in ipairs(Cues.CUES) do
			local origin, detail = loader.resolve(id)
			rows[#rows + 1] = {
				cue = id,
				origin = origin,
				detail = detail,
				ready = uris[id] ~= nil,
				soundId = uris[id],
			}
		end
		return {
			rows = rows,
			importDir = importDirs[1],
			bundled = fetchBundled(),
			imported = #scan.map,
			rejected = scan.rejected,
			unmatched = (function()
				local list = {}
				for i = 1, #scan.entries do
					if not scan.entries[i].cue then list[#list + 1] = scan.entries[i] end
				end
				return list
			end)(),
		}
	end

	-- ---------------------------------------------------------------- load
	function loader.load(id, callback)
		if uris[id] then
			if callback then pcall(callback, uris[id], id) end
			return uris[id]
		end
		if pending[id] then return nil end
		if not supported then
			return nil, "getcustomasset unavailable (no executor filesystem)"
		end

		pending[id] = true
		local function run()
			local origin, detail = loader.resolve(id)
			local uri

			if origin == "override" then
				uri = detail
				uriPaths[id] = nil
			elseif origin == "user" then
				ensureDirs()
				uri = uriFor(detail)
				if uri then
					uriPaths[id] = detail
					stats.userFiles = stats.userFiles + 1
				end
				-- Fall through to synth if the local file could not be wrapped.
				if not uri and opts.noFallback ~= true then
					origin = "synth"
				end
			end

			if not uri and origin == "synth" then
				if not forceRefresh and fileExists(cuePath(id)) then
					uri = uriFor(cuePath(id))
					if uri then
						uriPaths[id] = cuePath(id)
						stats.cached = stats.cached + 1
					end
				end
				if not uri then
					uri = synthesize(id)
				end
			end

			pending[id] = nil
			if uri then
				uris[id] = uri
				origins[id] = origin
			else
				stats.failed = stats.failed + 1
			end
			if callback then pcall(callback, uri, id, origin) end
			return uri
		end

		if opts.sync then
			return run()
		end
		spawn(run)
		return nil
	end

	-- Preload a set of cues; `done` fires once the batch resolves.
	function loader.warm(ids, done)
		ids = ids or {}
		local remaining = #ids
		if remaining == 0 then
			if done then pcall(done, uris) end
			return true
		end
		for i = 1, #ids do
			loader.load(ids[i], function()
				remaining = remaining - 1
				if remaining <= 0 and done then pcall(done, uris, stats) end
			end)
		end
		return true
	end

	function loader.uri(id)
		return uris[id]
	end

	-- Wipe generated WAVs (not the user's import folder - never delete their files).
	function loader.clear()
		for id in pairs(uris) do loader.invalidate(id) end
		local list = lookupGlobal("listfiles", env)
		if type(list) == "function" then
			local ok, files = pcall(list, cacheDir)
			if ok and type(files) == "table" then
				local delfile = lookupGlobal("delfile", env)
				if type(delfile) == "function" then
					for i = 1, #files do
						local f = files[i]
						if f:match("%.wav$") or f:match("%.json$") then
							pcall(delfile, f)
						end
					end
				end
			end
		end
	end

	return loader
end

return M
end

-- ======================================================================
-- src.audio.cues
-- ======================================================================
__RBD_MODULES["src.audio.cues"] = function(require)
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
end

-- ======================================================================
-- src.audio.fetch
-- ======================================================================
__RBD_MODULES["src.audio.fetch"] = function(require)
--!optimize 2
-- src/audio/fetch.lua
-- Get a remote audio file onto the local disk, because getcustomasset() cannot
-- read a URL.
--
-- Executors ship `game:HttpGet(url)` and `writefile(path, data)`, but
-- `getcustomasset` only accepts a path that exists on the machine. So a sound
-- that lives in the repo has to be downloaded into the import folder once, then
-- it is indistinguishable from a file you dropped there yourself.
--
-- This is how the bundled return-by-death cue ships: the mp3 is in the
-- repository, and on first run it is written to
-- `<workspace>/return-by-death/audio/import/` and then picked up by
-- src/audio/sources.lua like any other user file.
--
-- Deliberate constraints:
--   * Only ever writes inside the import dir, and only audio extensions.
--   * Only fetches over https, and only from an explicit allowlist of hosts.
--   * Verifies what arrived (magic bytes + size) before keeping it.
--   * Never overwrites a file the user put there - their choice always wins.
--   * Skips the download entirely if the file is already present and valid.
local M = {}

M.KNOWN_HOSTS = {
	["raw.githubusercontent.com"] = true,
	["github.com"] = true,
	["objects.githubusercontent.com"] = true,
	["codeload.github.com"] = true,
}

-- A lookup table, not an array: this is indexed by the extension string.
M.ALLOWED_EXT = {
	[".mp3"] = true, [".ogg"] = true, [".flac"] = true,
	[".wav"] = true, [".m4a"] = true, [".aac"] = true,
}

local function lookupGlobal(name, env)
	if env and env[name] ~= nil then return env[name] end
	local ok, value = pcall(function() return _G[name] end)
	if ok then return value end
	return nil
end

-- Only these names may be created by a fetch: no traversal, no separators.
function M.safeName(name)
	if type(name) ~= "string" or name == "" then return nil, "empty name" end
	if name:find("%.%.") then return nil, "path traversal" end
	if name:find("[/\\]") then return nil, "name contains a separator" end
	local ext = name:match("%.[%w]+$")
	if not ext then return nil, "no extension" end
	if not M.ALLOWED_EXT[ext:lower()] then
		return nil, "extension '" .. ext .. "' is not audio"
	end
	return name
end

function M.hostOf(url)
	local host = tostring(url or ""):match("^https://([^/]+)/")
	return host
end

-- Reject anything that is not an allowlisted https URL. A script that downloads
-- arbitrary URLs is a supply-chain hole, even a client-side one.
function M.checkUrl(url)
	if type(url) ~= "string" then return false, "url must be a string" end
	local scheme = url:match("^(%a[%w+.-]*)://")
	if scheme ~= "https" then
		return false, "only https is allowed (got " .. tostring(scheme) .. ")"
	end
	local host = M.hostOf(url)
	if not host then return false, "could not read the host" end
	if not M.KNOWN_HOSTS[host] then
		return false, "host '" .. host .. "' is not allowlisted"
	end
	return true, host
end

-- opts = {
--   url, name, dir, env,
--   fs,             -- optional src.storage.fs wrapper
--   force,          -- re-download even if a valid file exists
--   maxBytes,       -- guard against a surprise
--   sources,        -- src.audio.sources (for sniff/validate)
--   onProgress,
-- }
-- Returns: ok(bool), pathOrReason(string), meta(table|nil)
function M.download(opts)
	opts = opts or {}
	local url = opts.url
	local okUrl, hostOrReason = M.checkUrl(url)
	if not okUrl then return false, hostOrReason end

	local name, nameReason = M.safeName(opts.name)
	if not name then return false, nameReason end

	return M._download(opts, url, name, hostOrReason)
end

-- Split out so the pcall-heavy plumbing stays readable.
function M._download(opts, url, name, host)
	local env = opts.env
	local maxBytes = opts.maxBytes or (8 * 1024 * 1024)

	local httpGet = nil
	local gameObj = lookupGlobal("game", env)
	if gameObj then
		local ok, fn = pcall(function() return gameObj.HttpGet end)
		if ok and type(fn) == "function" then httpGet = fn end
		local ok2, fn2 = pcall(function() return gameObj.GetObjects end)
		if not httpGet and ok2 and fn2 then httpGet = fn2 end
	end
	if not httpGet then httpGet = lookupGlobal("syn_request", env) end
	if type(httpGet) ~= "function" then
		return false, "no HttpGet (executor function unavailable)"
	end

	local writefile = lookupGlobal("writefile", env)
	local isfile = lookupGlobal("isfile", env)
	local makefolder = lookupGlobal("makefolder", env)
	local isfolder = lookupGlobal("isfolder", env)
	if type(writefile) ~= "function" then
		return false, "no writefile (executor function unavailable)"
	end

	-- The import dir must exist before anything can be written into it.
	local dir = (opts.dir or "return-by-death/audio/import"):gsub("/+$", "")
	if type(makefolder) == "function" then
		local acc = {}
		for part in dir:gmatch("[^/]+") do
			acc[#acc + 1] = part
			local path = table.concat(acc, "/")
			local exists = false
			if type(isfolder) == "function" then
				local okExists, res = pcall(isfolder, path)
				exists = okExists and res == true
			end
			if not exists then pcall(makefolder, path) end
		end
	end

	local path = dir .. "/" .. name

	-- Never clobber a file the user supplied, and skip a valid download.
	if not opts.force and type(isfile) == "function" then
		local okExists, exists = pcall(isfile, path)
		if okExists and exists == true then
			local size = opts.fs and opts.fs.size and opts.fs.size(path) or nil
			if not size then
				local readfile = lookupGlobal("readfile", env)
				if type(readfile) == "function" then
					local okRead, data = pcall(readfile, path)
					if okRead and type(data) == "string" then size = #data end
				end
			end
			if size and size >= 512 then
				return true, path, { existing = true, bytes = size, host = host }
			end
		end
	end

	local okFetch, body = pcall(httpGet, url)
	if not okFetch then
		return false, "HttpGet failed: " .. tostring(body)
	end
	if type(body) ~= "string" or #body == 0 then
		return false, "HttpGet returned an empty body"
	end
	if #body > maxBytes then
		return false, string.format("file too large (%d > %d bytes)", #body, maxBytes)
	end

	-- Verify before writing: do not leave a broken file in the import folder,
	-- because sources.lua will then reject it on every subsequent run.
	if opts.sources and opts.sources.sniff then
		local format = opts.sources.sniff(body)
		if not format then
			return false, "downloaded body is not recognisable audio"
		end
	end

	local okWrite, writeErr = pcall(writefile, path, body)
	if not okWrite then
		return false, "writefile failed: " .. tostring(writeErr)
	end

	if opts.onProgress then pcall(opts.onProgress, 1, #body) end

	return true, path, { existing = false, bytes = #body, host = host }
end

-- Convenience: fetch the bundled cue if it is not already on disk.
function M.ensureBundledCue(opts)
	opts = opts or {}
	local spec = opts.spec
	if not spec then return false, "no spec given" end
	return M.download({
		url = spec.url,
		name = spec.name,
		dir = opts.dir,
		env = opts.env,
		fs = opts.fs,
		sources = opts.sources,
		force = opts.force,
		maxBytes = spec.maxBytes,
		onProgress = opts.onProgress,
	})
end

return M
end

-- ======================================================================
-- src.audio.library
-- ======================================================================
__RBD_MODULES["src.audio.library"] = function(require)
--!optimize 2
-- src/audio/library.lua
-- Where the real recording lives, and how to use it.
--
-- The scene cue in the repository is an mp3 (2.717 s, 44.1 kHz stereo,
-- MPEG-1 Layer III). Measured properties, taken from the file itself rather
-- than guessed:
--
--   * 0.849 s of leading silence before the first sample above 0.005
--   * content from 0.850 s to 2.220 s (about 1.37 s)
--   * peak ~0.17 with a crest factor near 17, so it is quiet and dynamic
--   * spectral centroid ~1.3 kHz, mostly mid-band: a voice, not a boom
--
-- A Sound that starts with 0.85 s of nothing feels broken when it fires at the
-- exact moment you die, so the play path seeks past the silence instead of
-- shipping a second, re-encoded copy of the file.
local M = {}

-- The bundled recording. The URL is the raw file on the main branch; the name
-- is what it is saved as inside the import folder, where sources.lua will
-- find it and map it to the `return_by_death` cue by alias.
M.BUNDLED = {
	cue = "return_by_death",
	-- Saved under an alias name so matching never depends on fuzzy logic.
	name = "call_of_the_witch.mp3",
	url = "https://raw.githubusercontent.com/TheStrongestOfTomorrow/Return-By-oof/main/re-zero-return-by-death%20(1).mp3",
	-- Measured: 0.849 s of silence, so start just inside the onset.
	startAt = 0.83,
	minBytes = 512,
	maxBytes = 4 * 1024 * 1024,
	source = "repository (main branch)",
}

-- Gain for the bundled recording. It peaks near 0.17, which is much quieter
-- than the synthesised cues (peak ~0.76). The manager multiplies this in.
M.GAIN = 2.6

-- Per-cue playback adjustments, keyed by cue id. Any cue not listed plays from
-- 0 with gain 1. A user file that replaces a cue inherits the same adjustment,
-- because the adjustment describes the *moment*, not the recording.
M.ADJUST = {
	return_by_death = {
		startAt = 0.83,   -- skip the measured lead silence
		gain = 2.6,       -- the recording is quiet
		title = "Return by Death (bundled recording)",
	},
}

function M.adjustFor(cueId)
	return M.ADJUST[cueId] or { startAt = 0, gain = 1 }
end

-- Should this cue be streamed from the repository on first run?
function M.isBundled(cueId)
	return M.BUNDLED.cue == cueId
end

function M.describe()
	return string.format(
		"%s: %s, starts at %.2fs, gain %.1fx",
		M.BUNDLED.cue, M.BUNDLED.name, M.BUNDLED.startAt, M.GAIN
	)
end

return M
end

-- ======================================================================
-- src.audio.manager
-- ======================================================================
__RBD_MODULES["src.audio.manager"] = function(require)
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
end

-- ======================================================================
-- src.audio.sources
-- ======================================================================
__RBD_MODULES["src.audio.sources"] = function(require)
--!optimize 2
-- src/audio/sources.lua
-- "Bring your own audio."
--
-- Executors expose getcustomasset(), which accepts *any* file that already
-- exists in the executor's workspace folder - not just .wav. So if a user drops
-- `call_of_the_witch.mp3` into their workspace, we can load the real thing
-- instead of our synthesised evocation. This module finds, identifies and
-- validates those files.
--
-- The resolution order for a cue is:
--
--   1. config.audio.overrides[cueId]     explicit rbxassetid:// (user owns it)
--   2. a user file in the import folder  (this module)
--   3. the synthesised cue               (src/audio/cues.lua)
--
-- Nothing is written and nothing is uploaded for user files: we point
-- getcustomasset straight at the file they already put there.
--
-- Formats: .mp3 .ogg .wav .flac .m4a .aac .opus .wma .mp4
-- Roblox accepts all of these as local custom assets. We never trust the
-- extension alone - magic bytes are checked, because a mislabelled or
-- truncated file makes getcustomasset fail at play time with no error.
local Cues = require("src.audio.cues")

local M = {}

M.IMPORT_DIR = "return-by-death/audio/import"

-- Order matters: first match wins when two files claim the same cue.
M.EXTS = {
	"mp3", "ogg", "wav", "flac", "m4a", "aac", "opus", "wma", "mp4", "ogg2",
}

-- Aliases per cue. Comparison is on the "sluggified" name: lowercased, with
-- every non-alphanumeric character removed. So "Call of the Witch.mp3",
-- "call-of-the-witch.ogg" and "CALLOFTHEWITCH.wav" all normalise to the same
-- key and all map to return_by_death.
M.ALIASES = {
	return_by_death = {
		"returnbydeath", "rbd",
		"callofthewitch", "majonoyobigoe", "witch", "witchcall",
		"returnbydeathsting", "rbdsting", "sting", "reset", "resetsting",
		"loopsting", "main",
	},
	heart_crush = {
		"heartcrush", "heart", "heartsqueeze", "taboo", "witchgrip",
		"hand", "crush", "satella",
	},
	death = {
		"death", "died", "youdied", "gameover", "gameoversting",
		"deathsting", "deathsound", "kill",
	},
	time_rewind = {
		"timerewind", "rewind", "timeturn", "rewindsting", "backward",
	},
	checkpoint = {
		"checkpoint", "savepoint", "savepointset", "save", "saved",
		"loopstart", "loopstarted",
	},
	loop_reset = {
		"loopreset", "newloop", "loopend", "respawn",
	},
	witch_presence = {
		"witchpresence", "witchtheme", "presence", "witchbed", "ambience",
		"ambient", "witchloop", "musicbox",
	},
	miasma = {
		"miasma", "scent", "scentofthewitch", "drone", "dread",
	},
	heartbeat = {
		"heartbeat", "heartbeats", "pulse", "anxiety", "panic",
	},
	ui_tick = {
		"uitick", "tick", "click", "select", "hover",
	},
	ui_confirm = {
		"uiconfirm", "confirm", "accept", "ok", "yes",
	},
	ui_deny = {
		"uideny", "deny", "cancel", "error", "no", "invalid",
	},
	return_sequence = {
		"returnsequence", "fullsequence", "deathsequence", "sequence",
	},
}

-- Extension -> format label (informational; validation uses magic bytes).
M.EXT_FORMAT = {
	mp3 = "mp3", ogg = "ogg", ogg2 = "ogg", wav = "wav", flac = "flac",
	m4a = "m4a", aac = "aac", opus = "opus", wma = "wma", mp4 = "mp4",
}

-- Minimum plausible size for an audio file (a truncated download is the most
-- common failure: the file exists, isfile() says true, but playback dies).
M.MIN_BYTES = 512

-- ---------------------------------------------------------------------------
-- Naming
-- ---------------------------------------------------------------------------
function M.normalize(name)
	return (tostring(name or ""):lower():gsub("[^%w]", ""))
end

function M.basename(path)
	return (tostring(path or ""):match("([^/\\]+)$")) or tostring(path or "")
end

function M.splitExt(file)
	local base, ext = string.match(file, "^(.*)%.([%w]+)$")
	if not base or not M.EXT_FORMAT[string.lower(ext)] then
		return file, nil
	end
	return base, string.lower(ext)
end

-- Build the alias lookup once (normalised alias -> cue id).
local aliasIndex = nil
local function getAliasIndex()
	if aliasIndex then return aliasIndex end
	aliasIndex = {}
	for cueId, list in pairs(M.ALIASES) do
		aliasIndex[M.normalize(cueId)] = cueId
		for i = 1, #list do
			aliasIndex[M.normalize(list[i])] = cueId
		end
	end
	return aliasIndex
end

-- Map a filename to a cue id. Returns cueId or nil, plus how it matched.
function M.matchCue(file)
	local base, ext = M.splitExt(M.basename(file))
	if not ext then return nil, "not-audio" end
	local norm = M.normalize(base)

	local index = getAliasIndex()
	if index[norm] then return index[norm], "alias" end

	-- Trailing markers people add: "return_by_death_1", "rewind-final", "3 v2"
	local stripped = norm:gsub("%d+$", "")
	if stripped ~= norm and index[stripped] then
		return index[stripped], "alias-numbered"
	end
	stripped = norm:gsub("(v%d+|final|copy|new|old)$", "")
	if stripped ~= norm and index[stripped] then
		return index[stripped], "alias-suffix"
	end

	-- Substring fallback: "re-zero-return-by-death", "my_rbd_recording",
	-- "1768callofthewitch_edit". Only distinctive aliases (7+ chars) are
	-- considered, and the longest wins, so "sting" cannot hijack "heartcrush".
	local bestCue, bestLen = nil, 0
	for alias, cueId in pairs(index) do
		if #alias >= 7 and #alias > bestLen and norm:find(alias, 1, true) then
			bestCue, bestLen = cueId, #alias
		end
	end
	if bestCue then
		return bestCue, "alias-substring"
	end

	-- Plain numbers: 1.mp3 .. N.mp3 map to the cue list order.
	local number = tonumber(norm)
	if number and number >= 1 and number <= #Cues.CUES then
		return Cues.CUES[number], "numbered"
	end

	return nil, "unmatched"
end

-- ---------------------------------------------------------------------------
-- Validation (magic bytes, not extensions)
-- ---------------------------------------------------------------------------
-- 4 bytes little-endian (WAV/RIFF field order).
local function u32le(s, i)
	local a, b, c, d = s:byte(i, i + 3)
	if not a then return 0 end
	return a + b * 256 + c * 65536 + d * 16777216
end

-- Detect the container from the first bytes. Returns format or nil.
function M.sniff(bytes)
	if type(bytes) ~= "string" or #bytes < 4 then return nil end
	if bytes:sub(1, 4) == "RIFF" and bytes:sub(9, 12) == "WAVE" then return "wav" end
	if bytes:sub(1, 4) == "RIFF" then return "riff" end
	if bytes:sub(1, 4) == "OggS" then return "ogg" end
	if bytes:sub(1, 4) == "fLaC" then return "flac" end
	if bytes:sub(1, 3) == "ID3" then return "mp3" end
	local b1, b2 = bytes:byte(1, 2)
	if b1 == 0xFF and b2 and (b2 % 32 >= 16) then return "mp3" end -- MPEG frame sync
	if bytes:sub(5, 8) == "ftyp" then
		local brand = bytes:sub(9, 12)
		if brand == "M4A " or brand == "M4B " or brand == "mp42" or brand == "isom" then
			return "m4a"
		end
		return "mp4"
	end
	if bytes:sub(1, 8) == "\48\26\5\7\0\0\0\0" then return "wma" end
	return nil
end

-- Read just enough of a file to identify it without loading a 40 MB MP3.
local function readHead(fs, path, bytesWanted)
	if type(fs.readHead) == "function" then
		return fs.readHead(path, bytesWanted or 16)
	end
	local ok, body = pcall(fs.read, path)
	if not ok or type(body) ~= "string" then return nil end
	return body:sub(1, bytesWanted or 16)
end

-- Returns ok, format, reason. `fs` is src/storage/fs.lua's wrapper.
function M.validate(path, fs, opts)
	opts = opts or {}
	if not fs or type(fs.exists) ~= "function" then
		return false, nil, "no filesystem"
	end
	if not fs.exists(path) then
		return false, nil, "missing"
	end

	local head = readHead(fs, path, 16)
	if not head then return false, nil, "unreadable" end
	if #head < 4 then return false, nil, "truncated" end

	local format = M.sniff(head)
	if not format then
		return false, nil, "unknown format (not mp3/ogg/wav/flac/m4a)"
	end

	-- Size sanity where we can cheaply get it.
	local size = 0
	if type(fs.size) == "function" then
		size = fs.size(path) or 0
	else
		local ok, body = pcall(fs.read, path)
		if ok and type(body) == "string" then size = #body end
	end
	if size > 0 and size < (opts.minBytes or M.MIN_BYTES) then
		return false, format, string.format("too small (%d bytes) - truncated download?", size)
	end

	-- WAV: the declared data-chunk length must fit inside the real file, or
	-- getcustomasset hands back a URI whose playback fails silently.
	if format == "wav" and size > 44 then
		local full
		local okRead, body = pcall(fs.read, path)
		if okRead and type(body) == "string" then full = body end
		if full and #full >= 44 then
			local dataLen = u32le(full, 41)
			if dataLen > 0 and dataLen > #full - 44 then
				return false, format, string.format(
					"wav header claims %d bytes of audio but the file only has %d",
					dataLen, #full - 44
				)
			end
		end
	end

	return true, format, nil
end

-- ---------------------------------------------------------------------------
-- Directory scan
-- ---------------------------------------------------------------------------
-- Build a listfiles() reader. Prefer the executor global; otherwise ask the fs
-- wrapper, which falls back to its in-memory index (used by the tests).
function M.makeLister(fs, env)
	local listfiles = nil
	if type(env) == "table" and type(env.listfiles) == "function" then
		listfiles = env.listfiles
	elseif type(rawget(_G, "listfiles")) == "function" then
		listfiles = rawget(_G, "listfiles")
	elseif type(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and type(g) == "table" and type(g.listfiles) == "function" then
			listfiles = g.listfiles
		end
	end

	return function(dir)
		if listfiles then
			local ok, files = pcall(listfiles, dir)
			if ok and type(files) == "table" then return files end
		end
		if fs and type(fs.list) == "function" then
			return fs.list(dir)
		end
		return {}
	end
end

-- Scan the import folder(s). Returns a list of entries:
--   { path, file, ext, format, cue, confidence, valid, reason }
function M.scan(opts)
	opts = opts or {}
	local fs = opts.fs
	local dirs = opts.dirs or { opts.dir or M.IMPORT_DIR }
	local entries = {}

	for d = 1, #dirs do
		local dir = dirs[d]
		local lister = M.makeLister(fs, opts.env)
		local files = lister(dir)
		for i = 1, #files do
			local path = files[i]
			local file = M.basename(path)
			local _, ext = M.splitExt(file)
			if ext then
				local cue, how = M.matchCue(file)
				local valid, format, reason = false, nil, "unmatched"
				if cue then
					valid, format, reason = M.validate(path, fs, opts)
				end
				entries[#entries + 1] = {
					path = path,
					file = file,
					ext = ext,
					format = format,
					cue = cue,
					match = how,
					valid = valid == true,
					reason = reason,
					origin = opts.origin or "import",
				}
			end
		end
	end

	-- Rank within each cue: exact filename match beats alias beats number.
	local confidence = { alias = 3, ["alias-numbered"] = 2, ["alias-suffix"] = 2, numbered = 1 }
	table.sort(entries, function(a, b)
		if a.cue ~= b.cue then return tostring(a.cue) < tostring(b.cue) end
		local ca = confidence[a.match] or 0
		local cb = confidence[b.match] or 0
		if ca ~= cb then return ca > cb end
		if a.valid ~= b.valid then return a.valid end
		return a.file < b.file
	end)

	return entries
end

-- Reduce a scan to { [cueId] = entry } using only valid entries, best first.
function M.index(entries)
	local map = {}
	local rejected = {}
	for i = 1, #entries do
		local e = entries[i]
		if e.cue then
			if e.valid and not map[e.cue] then
				map[e.cue] = e
			elseif not e.valid then
				rejected[#rejected + 1] = e
			end
		end
	end
	return map, rejected
end

-- Explicit per-cue hints: { return_by_death = "C:/path/thing.mp3" }
function M.fromHints(hints, fs, opts)
	opts = opts or {}
	local out = {}
	for cueId, path in pairs(hints or {}) do
		if Cues.exists(cueId) then
			local _, ext = M.splitExt(M.basename(path))
			local valid, format, reason = false, nil, "no-extension"
			if ext then
				valid, format, reason = M.validate(path, fs, opts)
			end
			out[cueId] = {
				path = path,
				file = M.basename(path),
				ext = ext,
				format = format,
				cue = cueId,
				match = "hint",
				valid = valid == true,
				reason = reason,
				origin = "hint",
			}
		end
	end
	return out
end

return M
end

-- ======================================================================
-- src.audio.synth
-- ======================================================================
__RBD_MODULES["src.audio.synth"] = function(require)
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
end

-- ======================================================================
-- src.config.deaths
-- ======================================================================
__RBD_MODULES["src.config.deaths"] = function(require)
--!optimize 2
-- src/config/deaths.lua
-- The death catalogue. Everything Return-by-Death can recognise, along with
-- how it should feel, sound, and be remembered.
--
-- `id`          stable key used by the ledger and analytics
-- `label`       display name
-- `severity`    0..1, drives trauma + will cost
-- `cue`         audio cue played on trigger
-- `hold`        seconds the death beat lasts
-- `descriptor`  the short flavour line the ledger stores
-- `tags`        free-form grouping for stats ("environmental", "combat", ...)
local M = {}

M.DEATHS = {
	fall = {
		id = "fall", label = "Fatal Fall", severity = 0.6, cue = "death",
		hold = 1.9, descriptor = "there was no ground left", tags = { "environmental" },
	},
	drown = {
		id = "drown", label = "Drowning", severity = 0.75, cue = "death",
		hold = 2.6, descriptor = "the water did not let go", tags = { "environmental" },
	},
	fire = {
		id = "fire", label = "Burned", severity = 0.8, cue = "death",
		hold = 2.0, descriptor = "the heat arrived before the pain", tags = { "environmental", "magic" },
	},
	freeze = {
		id = "freeze", label = "Frozen", severity = 0.7, cue = "death",
		hold = 2.8, descriptor = "everything went quiet and white", tags = { "environmental", "magic" },
	},
	blade = {
		id = "blade", label = "Cut Down", severity = 0.7, cue = "death",
		hold = 1.7, descriptor = "it was over before it registered", tags = { "combat" },
	},
	crush = {
		id = "crush", label = "Crushed", severity = 0.9, cue = "heart_crush",
		hold = 2.2, descriptor = "something closed around everything at once", tags = { "combat", "witch" },
	},
	explosion = {
		id = "explosion", label = "Blown Apart", severity = 0.85, cue = "death",
		hold = 2.1, descriptor = "the world became light and noise", tags = { "combat" },
	},
	poison = {
		id = "poison", label = "Poisoned", severity = 0.5, cue = "death",
		hold = 3.0, descriptor = "slow, and then all at once", tags = { "combat" },
	},
	beasts = {
		id = "beasts", label = "Devoured", severity = 1.0, cue = "heart_crush",
		hold = 3.2, descriptor = "teeth everywhere, and laughter", tags = { "combat", "witch" },
	},
	taboo = {
		id = "taboo", label = "Taboo", severity = 1.0, cue = "heart_crush",
		hold = 2.4, descriptor = "the hand closed around the heart", tags = { "witch", "ability" },
	},
	unknown = {
		id = "unknown", label = "Gone", severity = 0.5, cue = "death",
		hold = 1.6, descriptor = "no explanation, only the reset", tags = { "unknown" },
	},
}

M.ORDER = {
	"fall", "drown", "fire", "freeze", "blade",
	"crush", "explosion", "poison", "beasts", "taboo", "unknown",
}

function M.get(id)
	return M.DEATHS[id] or M.DEATHS.unknown
end

function M.ids()
	local out = {}
	for i = 1, #M.ORDER do out[i] = M.ORDER[i] end
	return out
end

function M.list()
	local out = {}
	for i = 1, #M.ORDER do
		local d = M.DEATHS[M.ORDER[i]]
		if d then out[i] = d end
	end
	return out
end

-- Pick the closest death type from a free-text cause / Roblox Humanoid state.
function M.infer(text)
	local s = string.lower(tostring(text or ""))
	local map = {
		fall = { "fall", "fell", "void", "cliff", "height", "freed" },
		drown = { "drown", "water", "sea", "ocean", "swim", "river" },
		fire = { "fire", "burn", "flame", "heat", "lava" },
		freeze = { "freeze", "froze", "ice", "cold", "frost" },
		blade = { "blade", "slash", "sword", "stab", "cut", "knife", "pierce", "spear" },
		crush = { "crush", "squash", "hand", "grip", "heart", "squeeze" },
		explosion = { "explo", "blast", "bomb", "boom" },
		poison = { "poison", "venom", "toxic", "curse" },
		beasts = { "beast", "bite", "rabbit", "eaten", "devour", "claw", "teeth" },
		taboo = { "taboo", "witch", "envy", "satella", "secret" },
	}
	for id, words in pairs(map) do
		for i = 1, #words do
			if string.find(s, words[i], 1, true) then
				return M.get(id)
			end
		end
	end
	return M.get("unknown")
end

return M
end

-- ======================================================================
-- src.config.defaults
-- ======================================================================
__RBD_MODULES["src.config.defaults"] = function(require)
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
end

-- ======================================================================
-- src.config.theme
-- ======================================================================
__RBD_MODULES["src.config.theme"] = function(require)
--!optimize 2
-- src/config/theme.lua
-- Colour ramp for the workbench. The palette is pulled from the show: dry
-- blood crimson, warm bone, and the violet-black of the Witch's shadow.
local M = {}

M.THEMES = {
	witch_red = {
		id = "witch_red",
		name = "Witch Red",
		windowBg = { 14, 10, 16 },
		panel = { 22, 16, 24 },
		panelAlt = { 30, 22, 33 },
		border = { 58, 34, 44 },
		text = { 232, 222, 226 },
		textDim = { 158, 140, 150 },
		accent = { 196, 32, 58 },
		accentAlt = { 128, 22, 84 },
		success = { 96, 186, 132 },
		warning = { 214, 158, 62 },
		danger = { 226, 58, 74 },
		shadow = { 6, 0, 4 },
		vignette = { 8, 0, 2 },
	},
	shadow = {
		id = "shadow",
		name = "Witch's Shadow",
		windowBg = { 8, 8, 12 },
		panel = { 16, 16, 22 },
		panelAlt = { 24, 24, 32 },
		border = { 40, 40, 56 },
		text = { 214, 214, 228 },
		textDim = { 130, 130, 150 },
		accent = { 122, 88, 200 },
		accentAlt = { 48, 34, 92 },
		success = { 96, 176, 168 },
		warning = { 204, 176, 96 },
		danger = { 200, 72, 120 },
		shadow = { 2, 2, 6 },
		vignette = { 4, 0, 8 },
	},
	bone = {
		id = "bone",
		name = "Bone",
		windowBg = { 226, 220, 210 },
		panel = { 240, 235, 226 },
		panelAlt = { 214, 206, 194 },
		border = { 172, 160, 148 },
		text = { 38, 32, 34 },
		textDim = { 104, 96, 96 },
		accent = { 152, 26, 44 },
		accentAlt = { 92, 70, 64 },
		success = { 62, 132, 92 },
		warning = { 176, 130, 44 },
		danger = { 176, 40, 56 },
		shadow = { 150, 142, 132 },
		vignette = { 40, 20, 20 },
	},
	blood_moon = {
		id = "blood_moon",
		name = "Blood Moon",
		windowBg = { 20, 8, 10 },
		panel = { 32, 12, 16 },
		panelAlt = { 44, 18, 22 },
		border = { 82, 30, 36 },
		text = { 244, 226, 220 },
		textDim = { 172, 140, 136 },
		accent = { 232, 76, 48 },
		accentAlt = { 140, 30, 30 },
		success = { 110, 176, 120 },
		warning = { 226, 168, 70 },
		danger = { 255, 70, 60 },
		shadow = { 10, 2, 2 },
		vignette = { 20, 0, 0 },
	},
}

M.DEFAULT = "witch_red"

function M.get(id)
	return M.THEMES[id] or M.THEMES[M.DEFAULT]
end

function M.ids()
	local out = {}
	for id in pairs(M.THEMES) do out[#out + 1] = id end
	table.sort(out)
	return out
end

return M
end

-- ======================================================================
-- src.core.bit32
-- ======================================================================
__RBD_MODULES["src.core.bit32"] = function(require)
--!optimize 2
-- src/core/bit32.lua
-- 32-bit unsigned bitwise helpers.
--
-- PORTABILITY INVARIANT: Luau rejects Lua 5.3+ operators (`&`, `|`, `~`, `<<`,
-- `>>`) at parse time, and LuaJIT/Lua 5.1 have no bitwise syntax at all. Every
-- bit operation in Return-by-Death therefore goes through this module, which
-- prefers native `bit32` on Roblox and falls back to pure float arithmetic.
local M = {}

local native = rawget(_G, "bit32")
if type(native) ~= "table" or type(native.band) ~= "function" then
	native = nil
end

local function toU32(x)
	x = math.floor(x) % 4294967296
	if x < 0 then x = x + 4294967296 end
	return x
end

M.toU32 = toU32

if native then
	M.band = native.band
	M.bor = native.bor
	M.bxor = native.bxor
	M.bnot = native.bnot
	M.lshift = native.lshift
	M.rshift = native.rshift
	M.arshift = native.arshift
	M.extract = native.extract
	M.replace = native.replace
	M.native = true
else
	-- Pure-Lua fallbacks (float-exact: all operands stay below 2^32).
	local function band32(a, b)
		local r, m = 0, 1
		a, b = toU32(a), toU32(b)
		for _ = 0, 31 do
			local abit = a % 2
			local bbit = b % 2
			if abit == 1 and bbit == 1 then r = r + m end
			a = (a - abit) / 2
			b = (b - bbit) / 2
			m = m * 2
		end
		return r
	end

	local function bor32(a, b)
		local r, m = 0, 1
		a, b = toU32(a), toU32(b)
		for _ = 0, 31 do
			local abit = a % 2
			local bbit = b % 2
			if abit == 1 or bbit == 1 then r = r + m end
			a = (a - abit) / 2
			b = (b - bbit) / 2
			m = m * 2
		end
		return r
	end

	local function bxor32(a, b)
		local r, m = 0, 1
		a, b = toU32(a), toU32(b)
		for _ = 0, 31 do
			local abit = a % 2
			local bbit = b % 2
			if abit ~= bbit then r = r + m end
			a = (a - abit) / 2
			b = (b - bbit) / 2
			m = m * 2
		end
		return r
	end

	M.band = function(...)
		local args = { ... }
		local acc = toU32(args[1] or 0)
		for i = 2, #args do acc = band32(acc, args[i]) end
		return acc
	end
	M.bor = function(...)
		local args = { ... }
		local acc = toU32(args[1] or 0)
		for i = 2, #args do acc = bor32(acc, args[i]) end
		return acc
	end
	M.bxor = function(...)
		local args = { ... }
		local acc = toU32(args[1] or 0)
		for i = 2, #args do acc = bxor32(acc, args[i]) end
		return acc
	end
	M.bnot = function(a)
		a = toU32(a)
		return 4294967295 - a
	end
	M.lshift = function(a, n)
		return (toU32(a) * 2 ^ (n % 32)) % 4294967296
	end
	M.rshift = function(a, n)
		return math.floor(toU32(a) / 2 ^ (n % 32))
	end
	M.arshift = function(a, n)
		local v = toU32(a)
		if v >= 2147483648 then v = v - 4294967296 end
		return math.floor(v / 2 ^ (n % 32)) % 4294967296
	end
	M.extract = function(a, field, width)
		field = field or 0
		width = width or 1
		return M.band(M.rshift(a, field), 2 ^ width - 1)
	end
	M.replace = function(a, v, field, width)
		field = field or 0
		width = width or 1
		local mask = (2 ^ width - 1) * 2 ^ field
		return M.bor(M.band(a, M.bnot(mask)), M.band(M.lshift(v, field), mask))
	end
	M.native = false
end

-- FNV-1a 32-bit over a string (used for ids and fingerprints).
function M.fnv1a(str)
	local h = 2166136261
	for i = 1, #str do
		h = M.bxor(h, string.byte(str, i))
		h = (h * 16777619) % 4294967296
	end
	return h
end

function M.hex(value, digits)
	return string.format("%0" .. (digits or 8) .. "x", toU32(value))
end

return M
end

-- ======================================================================
-- src.core.class
-- ======================================================================
__RBD_MODULES["src.core.class"] = function(require)
--!optimize 2
-- src/core/class.lua
-- Tiny OO helper (single inheritance + mixins). Keeps subsystems consistent
-- without pulling in MiddleClass or Roblox's object model.
local M = {}

function M.create(def)
	def = def or {}
	local class = {}
	class.__index = class
	class.super = def.super
	class.__name = def.name or "Object"

	for k, v in pairs(def) do
		if k ~= "name" and k ~= "super" then
			class[k] = v
		end
	end

	if def.super then
		setmetatable(class, {
			__index = function(_, key)
				return def.super[key]
			end,
			__call = function(_, ...)
				return class.new(...)
			end,
		})
	else
		setmetatable(class, {
			__call = function(_, ...)
				return class.new(...)
			end,
		})
	end

	function class.new(...)
		local self = setmetatable({}, class)
		if type(self.init) == "function" then
			self:init(...)
		end
		return self
	end

	function class.isA(other)
		local cur = other
		while cur do
			if cur == class then return true end
			cur = cur.super
		end
		return false
	end

	function class.extend(extra)
		local merged = {}
		for k, v in pairs(def) do merged[k] = v end
		merged.super = class
		for k, v in pairs(extra or {}) do merged[k] = v end
		return M.create(merged)
	end

	return class
end

-- Copy methods from `mixin` into `class` (existing methods win unless forced).
function M.mixin(class, mixin, force)
	for k, v in pairs(mixin) do
		if force or class[k] == nil then
			class[k] = v
		end
	end
	return class
end

return M
end

-- ======================================================================
-- src.core.events
-- ======================================================================
__RBD_MODULES["src.core.events"] = function(require)
--!optimize 2
-- src/core/events.lua
-- Minimal synchronous event emitter. No Roblox dependencies.
--
-- Handlers are stored in insertion order and invoked with pcall, so a broken
-- listener can never take down a loop transition. `emit` returns the number of
-- handlers that ran without error.
local M = {}
M.__index = M

function M.new(name)
	return setmetatable({ name = name or "events", handlers = {}, seq = 0 }, M)
end

function M:on(event, fn)
	if type(fn) ~= "function" then
		return function() end
	end
	self.seq = self.seq + 1
	local list = self.handlers[event]
	if not list then
		list = {}
		self.handlers[event] = list
	end
	local token = { id = self.seq, fn = fn, event = event }
	list[#list + 1] = token
	return function()
		self:off(token)
	end
end

function M:once(event, fn)
	local conn
	conn = self:on(event, function(...)
		if conn then conn() end
		conn = nil
		return fn(...)
	end)
	return conn
end

-- off(token) removes a subscription by token; off(event, fn) by function.
function M:off(token, fn)
	if type(token) == "table" and token.event then
		local list = self.handlers[token.event]
		if not list then return false end
		for i = #list, 1, -1 do
			if list[i] == token then
				table.remove(list, i)
				return true
			end
		end
		return false
	end
	local list = self.handlers[token]
	if not list or type(fn) ~= "function" then return false end
	for i = #list, 1, -1 do
		if list[i].fn == fn then
			table.remove(list, i)
			return true
		end
	end
	return false
end

function M:emit(event, payload)
	local list = self.handlers[event]
	local ran = 0
	if not list then return ran end
	-- Iterate a snapshot so handlers may unsubscribe during dispatch.
	local snapshot = {}
	for i = 1, #list do snapshot[i] = list[i] end
	for i = 1, #snapshot do
		local token = snapshot[i]
		local ok, err = pcall(token.fn, payload)
		if ok then
			ran = ran + 1
		elseif type(warn) == "function" then
			warn("[rbd.events] handler failed on '" .. tostring(event) .. "': " .. tostring(err))
		end
	end
	return ran
end

function M:listenerCount(event)
	local list = self.handlers[event]
	return list and #list or 0
end

function M:clear()
	self.handlers = {}
end

return M
end

-- ======================================================================
-- src.core.json
-- ======================================================================
__RBD_MODULES["src.core.json"] = function(require)
--!optimize 2
-- src/core/json.lua
-- Deterministic JSON codec. Object keys are always emitted in sorted order so
-- two equal tables always produce byte-identical JSON. That property is what
-- lets the ledger hash a checkpoint and detect "this exact world state has
-- already happened".
local Bit = require("src.core.bit32")

local M = {}

local ESCAPES = {
	['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
	["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t",
}

local function escapeString(s)
	return '"' .. s:gsub('[%c"\\]', function(c)
		local e = ESCAPES[c]
		if e then return e end
		return string.format("\\u%04x", string.byte(c))
	end) .. '"'
end

local function isArray(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" then return false end
		n = n + 1
	end
	if n == 0 then return false end
	for i = 1, n do
		if t[i] == nil then return false end
	end
	return true, n
end

local function encodeValue(value, depth, seen)
	local t = type(value)
	if t == "nil" then return "null" end
	if t == "boolean" then return value and "true" or "false" end
	if t == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return "null"
		end
		if value == math.floor(value) and math.abs(value) < 1e15 then
			return string.format("%d", value)
		end
		return string.format("%.14g", value)
	end
	if t == "string" then return escapeString(value) end
	if t ~= "table" then
		return escapeString("<" .. t .. ">")
	end
	if seen[value] then return "null" end
	if depth > 24 then return "null" end
	seen[value] = true

	local parts = {}
	local arr, n = isArray(value)
	if arr then
		for i = 1, n do
			parts[i] = encodeValue(value[i], depth + 1, seen)
		end
		seen[value] = nil
		if #parts == 0 then return "{}" end
		return "[" .. table.concat(parts, ",") .. "]"
	end

	local keys = {}
	for k in pairs(value) do
		if type(k) == "string" or type(k) == "number" then
			keys[#keys + 1] = k
		end
	end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i = 1, #keys do
		local k = keys[i]
		parts[#parts + 1] = escapeString(tostring(k)) .. ":" .. encodeValue(value[k], depth + 1, seen)
	end
	seen[value] = nil
	if #parts == 0 then return "{}" end
	return "{" .. table.concat(parts, ",") .. "}"
end

function M.encode(value)
	return encodeValue(value, 0, {})
end

-- Decoder ---------------------------------------------------------------
local decodeValue

local function skipWhitespace(str, i)
	while i <= #str do
		local c = string.byte(str, i)
		if c == 32 or c == 9 or c == 10 or c == 13 then
			i = i + 1
		else
			return i
		end
	end
	return i
end

local UNESCAPE = {
	['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f",
	n = "\n", r = "\r", t = "\t",
}

local function decodeString(str, i)
	i = i + 1 -- opening quote
	local parts = {}
	local start = i
	while i <= #str do
		local c = string.sub(str, i, i)
		if c == '"' then
			parts[#parts + 1] = string.sub(str, start, i - 1)
			return table.concat(parts), i + 1
		elseif c == "\\" then
			parts[#parts + 1] = string.sub(str, start, i - 1)
			local esc = string.sub(str, i + 1, i + 1)
			if esc == "u" then
				local hex = string.sub(str, i + 2, i + 5)
				local code = tonumber(hex, 16) or 63
				parts[#parts + 1] = string.char(code % 256)
				i = i + 6
			else
				parts[#parts + 1] = UNESCAPE[esc] or esc
				i = i + 2
			end
			start = i
		else
			i = i + 1
		end
	end
	error("[rbd.json] unterminated string", 0)
end

local function decodeNumber(str, i)
	local start = i
	while i <= #str do
		local c = string.byte(str, i)
		if (c >= 48 and c <= 57) or c == 45 or c == 43 or c == 46 or c == 101 or c == 69 then
			i = i + 1
		else
			break
		end
	end
	local num = tonumber(string.sub(str, start, i - 1))
	if num == nil then
		error("[rbd.json] invalid number at " .. tostring(start), 0)
	end
	return num, i
end

decodeValue = function(str, i, depth)
	if depth > 64 then error("[rbd.json] nesting too deep", 0) end
	i = skipWhitespace(str, i)
	local c = string.sub(str, i, i)
	if c == "{" then
		local obj = {}
		i = skipWhitespace(str, i + 1)
		if string.sub(str, i, i) == "}" then return obj, i + 1 end
		while true do
			i = skipWhitespace(str, i)
			if string.sub(str, i, i) ~= '"' then
				error("[rbd.json] expected object key at " .. tostring(i), 0)
			end
			local key
			key, i = decodeString(str, i)
			i = skipWhitespace(str, i)
			if string.sub(str, i, i) ~= ":" then
				error("[rbd.json] expected ':' at " .. tostring(i), 0)
			end
			obj[key], i = decodeValue(str, i + 1, depth + 1)
			i = skipWhitespace(str, i)
			local sep = string.sub(str, i, i)
			if sep == "}" then return obj, i + 1 end
			if sep ~= "," then
				error("[rbd.json] expected ',' or '}' at " .. tostring(i), 0)
			end
			i = i + 1
		end
	elseif c == "[" then
		local arr = {}
		i = skipWhitespace(str, i + 1)
		if string.sub(str, i, i) == "]" then return arr, i + 1 end
		while true do
			local value
			value, i = decodeValue(str, i, depth + 1)
			arr[#arr + 1] = value
			i = skipWhitespace(str, i)
			local sep = string.sub(str, i, i)
			if sep == "]" then return arr, i + 1 end
			if sep ~= "," then
				error("[rbd.json] expected ',' or ']' at " .. tostring(i), 0)
			end
			i = i + 1
		end
	elseif c == '"' then
		return decodeString(str, i)
	elseif c == "t" then
		if string.sub(str, i, i + 3) == "true" then return true, i + 4 end
		error("[rbd.json] invalid literal at " .. tostring(i), 0)
	elseif c == "f" then
		if string.sub(str, i, i + 4) == "false" then return false, i + 5 end
		error("[rbd.json] invalid literal at " .. tostring(i), 0)
	elseif c == "n" then
		if string.sub(str, i, i + 3) == "null" then return nil, i + 4 end
		error("[rbd.json] invalid literal at " .. tostring(i), 0)
	elseif c == "" then
		error("[rbd.json] unexpected end of input", 0)
	else
		return decodeNumber(str, i)
	end
end

function M.decode(str)
	if type(str) ~= "string" or str == "" then
		return nil, "empty input"
	end
	local ok, value, pos = pcall(decodeValue, str, 1, 0)
	if not ok then
		return nil, value
	end
	pos = skipWhitespace(str, pos or 1)
	if pos <= #str then
		return nil, "trailing garbage at " .. tostring(pos)
	end
	return value
end

function M.decodeOr(str, fallback)
	local value = M.decode(str)
	if value == nil then return fallback end
	return value
end

-- Stable structural fingerprint (FNV-1a over the canonical encoding).
function M.hash(value)
	local s = M.encode(value)
	return s, Bit.fnv1a(s)
end

return M
end

-- ======================================================================
-- src.core.util
-- ======================================================================
__RBD_MODULES["src.core.util"] = function(require)
--!optimize 2
-- src/core/util.lua
-- Small dependency-free helpers shared by every subsystem. No Roblox globals.
local M = {}

M.EMPTY = {}

function M.safe(fn, ...)
	if type(fn) ~= "function" then
		return false, "not a function"
	end
	return pcall(fn, ...)
end

function M.clamp(x, lo, hi)
	if x < lo then return lo end
	if x > hi then return hi end
	return x
end

function M.round(x)
	return math.floor(x + 0.5)
end

function M.lerp(a, b, t)
	return a + (b - a) * t
end

-- Deep-ish copy. Handles cycles; never copies functions or userdata.
function M.copy(value, seen)
	if type(value) ~= "table" then return value end
	seen = seen or {}
	if seen[value] then return seen[value] end
	local out = {}
	seen[value] = out
	for k, v in pairs(value) do
		if type(v) == "table" then
			out[M.copy(k, seen)] = M.copy(v, seen)
		else
			out[k] = v
		end
	end
	return out
end

function M.count(tbl)
	local n = 0
	for _ in pairs(tbl or M.EMPTY) do n = n + 1 end
	return n
end

function M.keys(tbl)
	local out = {}
	for k in pairs(tbl or M.EMPTY) do out[#out + 1] = k end
	table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
	return out
end

function M.sortedValues(tbl, cmp)
	local out = {}
	for _, v in pairs(tbl or M.EMPTY) do out[#out + 1] = v end
	if cmp then table.sort(out, cmp) end
	return out
end

function M.shallowEqual(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for k, v in pairs(a) do
		if b[k] ~= v then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

function M.trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function M.split(str, sep)
	local out = {}
	sep = sep or "%s"
	for token in tostring(str or ""):gmatch("([^" .. sep .. "]+)") do
		out[#out + 1] = token
	end
	return out
end

function M.startsWith(str, prefix)
	return string.sub(str, 1, #prefix) == prefix
end

function M.endsWith(str, suffix)
	return suffix == "" or string.sub(str, -#suffix) == suffix
end

-- Human readable duration: 83 -> "1:23", 3725 -> "1:02:05".
function M.formatDuration(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

-- Stable, human-readable serialisation for value comparison and ledger rows.
function M.serialize(value, depth, seen)
	depth = depth or 0
	seen = seen or {}
	local t = type(value)
	if t == "nil" then return "nil" end
	if t == "number" then
		if value == math.floor(value) and math.abs(value) < 1e15 then
			return string.format("%d", value)
		end
		return string.format("%.6g", value)
	end
	if t == "boolean" or t == "string" then
		return string.format("%q", value)
	end
	if t == "function" then return "<function>" end
	if t ~= "table" then return "<" .. t .. ">" end
	if seen[value] then return "<cycle>" end
	if depth > 6 then return "<deep>" end
	seen[value] = true
	local parts = {}
	local n = #value
	for i = 1, n do
		parts[#parts + 1] = M.serialize(value[i], depth + 1, seen)
	end
	local keys = {}
	for k in pairs(value) do
		if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
			keys[#keys + 1] = k
		end
	end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i = 1, #keys do
		local k = keys[i]
		parts[#parts + 1] = tostring(k) .. "=" .. M.serialize(value[k], depth + 1, seen)
	end
	seen[value] = nil
	return "{" .. table.concat(parts, ",") .. "}"
end

-- Safe module lookup: works under the bundle require and plain require().
function M.require(id)
	local ok, mod = pcall(require, id)
	if ok then return mod end
	error("[rbd] failed to require " .. tostring(id) .. ": " .. tostring(mod), 2)
end

function M.now()
	if type(os) == "table" and type(os.clock) == "function" then
		return os.clock()
	end
	return 0
end

-- Wrap a function so it runs at most once per `interval` seconds.
function M.throttle(interval, fn)
	local last = -math.huge
	return function(...)
		local t = M.now()
		if t - last < interval then return nil end
		last = t
		return fn(...)
	end
end

-- Format a table of counts as "3x Headshot, 1x Fall".
function M.formatCounts(counts, limit)
	local rows = {}
	for k, v in pairs(counts or M.EMPTY) do
		rows[#rows + 1] = { k = k, v = v }
	end
	table.sort(rows, function(a, b)
		if a.v ~= b.v then return a.v > b.v end
		return tostring(a.k) < tostring(b.k)
	end)
	local out = {}
	for i = 1, math.min(limit or #rows, #rows) do
		out[#out + 1] = tostring(rows[i].v) .. "x " .. tostring(rows[i].k)
	end
	return table.concat(out, ", ")
end

return M
end

-- ======================================================================
-- src.loop.anchor
-- ======================================================================
__RBD_MODULES["src.loop.anchor"] = function(require)
--!optimize 2
-- src/loop/anchor.lua
-- Ties the loop to the REAL character, not just the simulation.
--
-- This is the part the ScriptBlox / Rscripts "Return By Death" scripts get
-- right and a pure simulation does not: when you die, your actual
-- HumanoidRootPart goes back to where you were. Everything here is client-side
-- and guarded - if there is no Players.LocalPlayer (tests, Studio without a
-- character, headless) every method degrades to a no-op instead of erroring.
--
-- What is achievable from a client, stated plainly:
--   * reading your own character's CFrame / Humanoid      - always
--   * connecting Humanoid.Died to detect death            - always
--   * LoadCharacter() and setting your own root CFrame    - executor-dependent;
--     the server may correct position, and other players may not see the
--     teleport. We do it anyway because it is the best a client can do, and we
--     never claim otherwise.
--
-- Nothing here touches server storage, remotes, or other players.
local M = {}

local Anchor = {}
Anchor.__index = Anchor

local function getService(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

-- Position + orientation in a plain table, so an anchor can be JSON-serialised
-- into a checkpoint and restored after a rejoin.
function M.serialize(cframe)
	if type(cframe) ~= "userdata" and type(cframe) ~= "table" then return nil end
	local ok, pos = pcall(function() return cframe.Position end)
	if not ok or not pos then return nil end
	local look = cframe.LookVector
	return {
		x = pos.X, y = pos.Y, z = pos.Z,
		lx = look and look.X or 0,
		ly = look and look.Y or 0,
		lz = look and look.Z or -1,
	}
end

-- Rebuild a CFrame from a serialised anchor.
function M.toCFrame(data)
	if type(data) ~= "table" then return nil end
	if not (CFrame and CFrame.new and CFrame.lookAt) then return nil end
	local ok, cf = pcall(function()
		local pos = Vector3.new(data.x or 0, data.y or 0, data.z or 0)
		local look = pos + Vector3.new(data.lx or 0, data.ly or 0, data.lz or -1)
		return CFrame.lookAt(pos, look)
	end)
	return ok and cf or nil
end

function M.create(opts)
	opts = opts or {}
	local players = opts.players or getService("Players")
	local localPlayer = nil
	if players then
		local ok, lp = pcall(function() return players.LocalPlayer end)
		if ok then localPlayer = lp end
	end

	local self = setmetatable({
		players = players,
		localPlayer = localPlayer,
		connections = {},
		watchers = {},
		last = nil,          -- last captured serialised anchor
		lastRaw = nil,       -- the CFrame itself, for exact restoration
		history = {},
		enabled = opts.enabled ~= false,
		available = localPlayer ~= nil,
	}, Anchor)

	return self
end

-- ----------------------------------------------------------------------
-- Character access
-- ----------------------------------------------------------------------
function Anchor:character()
	if not self.localPlayer then return nil end
	local ok, char = pcall(function() return self.localPlayer.Character end)
	if ok and char then return char end
	return nil
end

-- Resolve a named child of the character. Prefers the Instance API, but falls
-- back to direct indexing: executor object wrappers and test doubles are plain
-- tables without FindFirstChild, and a nil here silently disables the ability.
function Anchor:find(class)
	local char = self:character()
	if not char then return nil end
	local ok, part = pcall(function() return char:FindFirstChild(class) end)
	if ok and part then return part end
	local okIndex, direct = pcall(function() return char[class] end)
	if okIndex then return direct end
	return nil
end

function Anchor:root()
	return self:find("HumanoidRootPart")
end

function Anchor:humanoid()
	return self:find("Humanoid")
end

function Anchor:isAlive()
	local hum = self:humanoid()
	if not hum then return false end
	local ok, health = pcall(function() return hum.Health end)
	return ok and type(health) == "number" and health > 0
end

function Anchor:health()
	local hum = self:humanoid()
	if not hum then return 0 end
	local ok, health = pcall(function() return hum.Health end)
	return ok and health or 0
end

-- ----------------------------------------------------------------------
-- Capture / restore
-- ----------------------------------------------------------------------
function Anchor:capture()
	if not self.enabled then return nil end
	local root = self:root()
	if not root then return nil end
	local ok, cf = pcall(function() return root.CFrame end)
	if not ok or not cf then return nil end
	self.lastRaw = cf
	self.last = M.serialize(cf)
	self.history[#self.history + 1] = self.last
	if #self.history > 32 then table.remove(self.history, 1) end
	return self.last
end

function Anchor:anchorData()
	return self.last
end

function Anchor:setAnchor(data, raw)
	if data then self.last = data end
	self.lastRaw = raw or (data and M.toCFrame(data)) or nil
	return self.last
end

-- Put the character back at the stored anchor. Returns true if it landed.
function Anchor:restore(anchorData, restoreOpts)
	restoreOpts = restoreOpts or {}
	if not self.enabled then return false end
	local entry = anchorData or self.last
	if not entry then return false end

	local root = self:root()
	if not root then return false end

	local cf = (not anchorData and self.lastRaw) or M.toCFrame(entry)
	if not cf then return false end

	-- Nudge up slightly: restoring exactly into the floor kills you again, which
	-- is the classic bug in the copy-paste versions of this script.
	local offset = restoreOpts.offset
	if offset == nil then offset = 0.5 end
	if offset ~= 0 and CFrame and CFrame.new then
		local ok, shifted = pcall(function() return cf * CFrame.new(0, offset, 0) end)
		if ok and shifted then cf = shifted end
	end

	local ok = pcall(function() root.CFrame = cf end)
	if not ok then return false end

	pcall(function() root.AssemblyLinearVelocity = Vector3.new(0, 0, 0) end)
	pcall(function() root.AssemblyAngularVelocity = Vector3.new(0, 0, 0) end)

	if restoreOpts.refill ~= false then
		local hum = self:humanoid()
		if hum then
			local okMax, maxHealth = pcall(function() return hum.MaxHealth end)
			pcall(function() hum.Health = okMax and maxHealth or 100 end)
		end
	end
	return true
end

-- Ask the client to respawn this character. Executor-dependent; false is fine.
function Anchor:forceRespawn()
	if not self.enabled or not self.localPlayer then return false end
	local ok = pcall(function() self.localPlayer:LoadCharacter() end)
	if not ok then
		local hum = self:humanoid()
		if hum then pcall(function() hum.Health = 0 end) end
		return false
	end
	return true
end

-- ----------------------------------------------------------------------
-- Death / respawn watching
-- ----------------------------------------------------------------------
function Anchor:track(connection)
	if connection then self.connections[#self.connections + 1] = connection end
	return connection
end

-- handlers = { onDeath(cause, health), onRespawn(), onHealth(health) }
function Anchor:watch(handlers)
	handlers = handlers or {}
	if not self.enabled then return false end

	local function bindCharacter(char)
		if not char then return end
		local hum = nil
		local okHum, found = pcall(function() return char:WaitForChild("Humanoid", 10) end)
		if okHum then hum = found end
		if not hum then
			local okIndex, direct = pcall(function() return char.Humanoid end)
			if okIndex then hum = direct end
		end
		if not hum then return end

		self:track(hum.Died:Connect(function(...)
			_ = ...
			-- Capture BEFORE the body is gone, or we anchor to the spawn point.
			self:capture()
			if handlers.onDeath then
				local ok, err = pcall(handlers.onDeath, "humanoid", self:health())
				if not ok and type(warn) == "function" then
					warn("[return-by-death] anchor onDeath failed: " .. tostring(err))
				end
			end
		end))

		if hum.HealthChanged then
			self:track(hum.HealthChanged:Connect(function(health)
				if handlers.onHealth then pcall(handlers.onHealth, health) end
			end))
		end

		if handlers.onRespawn then
			-- Give the new body a frame to exist before we move it.
			if type(task) == "table" and type(task.delay) == "function" then
				task.delay(0.15, function() pcall(handlers.onRespawn) end)
			else
				pcall(handlers.onRespawn)
			end
		end
	end

	local char = self:character()
	if char then bindCharacter(char) end

	if self.localPlayer then
		pcall(function()
			self:track(self.localPlayer.CharacterAdded:Connect(function(nextChar)
				bindCharacter(nextChar)
			end))
		end)
	end

	return true
end

-- Cheap poll for hosts where Died does not fire reliably (some executors).
function Anchor:poll()
	if not self.enabled then return false end
	local hum = self:humanoid()
	if not hum then return false end
	local ok, health = pcall(function() return hum.Health end)
	if ok and type(health) == "number" and health <= 0 then
		return true
	end
	return false
end

function Anchor:describe()
	if not self.available then
		return "no local character (headless or off-platform)"
	end
	local entry = self.last
	if not entry then return "no anchor captured yet" end
	return string.format("anchor at %.1f, %.1f, %.1f", entry.x, entry.y, entry.z)
end

function Anchor:destroy()
	for i = 1, #self.connections do
		pcall(function() self.connections[i]:Disconnect() end)
	end
	self.connections = {}
	self.enabled = false
end

M.Anchor = Anchor
return M
end

-- ======================================================================
-- src.loop.autosave
-- ======================================================================
__RBD_MODULES["src.loop.autosave"] = function(require)
--!optimize 2
-- src/loop/autosave.lua
-- Save points that advance on their own.
--
-- This is canon: Subaru does not choose where the save point is. It moves
-- forward when the story moves forward, and he only finds out later. So the
-- loop keeps a rolling history of positions, and every interval it appends the
-- current one - but only if you actually moved, otherwise standing still in a
-- corner would silently overwrite the save point you need.
--
-- A small idea with one genuinely important consequence: after a rapid death
-- spiralling into the same spot, the *previous* save point is still there, and
-- rolling back one slot is how you escape. That is the "death loop" rescue.
--
-- Pure Lua; the caller supplies a sampler. Fully testable.
local M = {}

local Autosave = {}
Autosave.__index = Autosave

function M.create(opts)
	opts = opts or {}
	local history = opts.history or {}

	local self = setmetatable({
		interval = opts.interval or 30,
		maxHistory = opts.maxHistory or 10,
		minMove = opts.minMove or 5,
		history = history,
		index = opts.index or #history,
		countdown = opts.interval or 30,
		enabled = opts.enabled ~= false,
		paused = false,
		saves = 0,
		lastReason = nil,
	}, Autosave)

	return self
end

local function distance(a, b)
	if not (a and b) then return nil end
	if a.x and b.x then
		local dx, dy, dz = a.x - b.x, (a.y or 0) - (b.y or 0), (a.z or 0) - (b.z or 0)
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end
	return nil
end

-- Store a position. Returns true if it was actually recorded.
function Autosave:record(pos, opts)
	opts = opts or {}
	if not self.enabled then return false end
	if not pos then return false end

	local current = self.history[self.index]
	if current and self.minMove and not opts.force then
		local d = distance(pos, current)
		-- Unknown geometry (no x/y/z): fall back to always accepting.
		if d and d < self.minMove then
			self.lastReason = "too close to the previous save point"
			return false
		end
	end

	-- Appending past the end trims the oldest, so the history stays bounded.
	self.index = self.index + 1
	self.history[self.index] = pos

	while #self.history > self.maxHistory do
		table.remove(self.history, 1)
		self.index = self.index - 1
	end

	if self.index < 1 then self.index = 1 end

	self.saves = self.saves + 1
	self.countdown = self.interval
	self.lastReason = opts.reason or "autosave"
	return true
end

function Autosave:current()
	return self.history[self.index]
end

function Autosave:previous(n)
	local idx = self.index - (n or 1)
	if idx < 1 then return nil end
	return self.history[idx]
end

-- Step back one save point. This is the escape hatch from a death loop.
function Autosave:rollback(amount)
	if #self.history == 0 then return false end
	local target = math.max(1, self.index - (amount or 1))
	if target == self.index then return false end
	self.index = target
	self.lastReason = "rolled back to an earlier save point"
	return true
end

function Autosave:info()
	return self.index, #self.history
end

function Autosave:label()
	return string.format("%d/%d", self.index, #self.history)
end

-- Advance the clock. Returns true on the tick that a save happened.
-- sampler() must return a position table or nil.
function Autosave:tick(dt, sampler)
	if not self.enabled or self.paused then return false end
	self.countdown = self.countdown - (dt or 0)
	if self.countdown > 0 then return false end

	self.countdown = self.interval

	local pos = sampler and sampler() or nil
	if not pos then
		self.lastReason = "no position to sample"
		return false
	end

	return self:record(pos, { reason = "interval" })
end

function Autosave:reset()
	self.history = {}
	self.index = 0
	self.countdown = self.interval
	self.saves = 0
	self.lastReason = nil
	return true
end

function Autosave:setEnabled(value)
	self.enabled = value ~= false
	return self.enabled
end

function Autosave:setInterval(seconds)
	self.interval = math.max(1, tonumber(seconds) or self.interval)
	return self.interval
end

function Autosave:pause() self.paused = true; return true end
function Autosave:resume() self.paused = false; return true end

function Autosave:describe()
	local i, total = self:info()
	if total == 0 then return "no save points yet" end
	return string.format("save point %d of %d (%ds interval)", i, total, self.interval)
end

M.Autosave = Autosave
return M
end

-- ======================================================================
-- src.loop.checkpoint
-- ======================================================================
__RBD_MODULES["src.loop.checkpoint"] = function(require)
--!optimize 2
-- src/loop/checkpoint.lua
-- Save points. A checkpoint captures a *verbatim snapshot* of the world model
-- plus the clock stamp, so the rewind restores exactly what Subaru remembers
-- waking up to - same people, same positions, same minute of the morning.
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Util = require("src.core.util")

local M = {}
local Checkpoint = {}
Checkpoint.__index = Checkpoint

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		slots = {},        -- id -> checkpoint
		order = {},        -- insertion order of ids
		activeId = nil,
		maxSlots = opts.maxSlots or 8,
		seq = 0,
		prefix = opts.labelPrefix or "Loop",
	}, Checkpoint)
end

-- snapshot = any JSON-able table describing the world.
function Checkpoint:save(snapshot, opts)
	opts = opts or {}
	self.seq = self.seq + 1
	local encoded = Json.encode(snapshot or {})
	local id = opts.id or string.format("cp-%03d", self.seq)
	local cp = {
		id = id,
		seq = self.seq,
		label = opts.label or (self.prefix .. " " .. tostring(self.seq)),
		createdAt = opts.createdAt or 0,
		worldTime = opts.worldTime or 0,
		iteration = opts.iteration or 1,
		snapshot = snapshot or {},
		hash = Bit.hex(Bit.fnv1a(encoded)),
		bytes = #encoded,
	}
	if not self.slots[id] then
		self.order[#self.order + 1] = id
	end
	self.slots[id] = cp
	self.activeId = id
	-- Evict oldest non-active slots past the cap.
	while #self.order > self.maxSlots do
		local removed = table.remove(self.order, 1)
		self.slots[removed] = nil
	end
	return cp
end

function Checkpoint:get(id)
	return self.slots[id or self.activeId]
end

function Checkpoint:active()
	return self.slots[self.activeId]
end

function Checkpoint:list()
	local out = {}
	for i = 1, #self.order do
		local cp = self.slots[self.order[i]]
		if cp then out[#out + 1] = cp end
	end
	return out
end

function Checkpoint:remove(id)
	if not self.slots[id] then return false end
	self.slots[id] = nil
	for i = #self.order, 1, -1 do
		if self.order[i] == id then table.remove(self.order, i) end
	end
	if self.activeId == id then
		self.activeId = self.order[#self.order]
	end
	return true
end

function Checkpoint:setActive(id)
	if not self.slots[id] then return false end
	self.activeId = id
	return true
end

-- Deep-copy the active snapshot so callers cannot mutate history.
function Checkpoint:restore()
	local cp = self:active()
	if not cp then return nil, "no active checkpoint" end
	return Util.copy(cp.snapshot), cp
end

function Checkpoint:toTable()
	return {
		activeId = self.activeId,
		seq = self.seq,
		slots = self:list(),
	}
end

return M
end

-- ======================================================================
-- src.loop.clock
-- ======================================================================
__RBD_MODULES["src.loop.clock"] = function(require)
--!optimize 2
-- src/loop/clock.lua
-- A monotonic, *rewindable* world clock.
--
-- Return by Death is a rewind, not a reset: when the loop restarts the clock
-- snaps back to the checkpoint timestamp and keeps ticking from there. The
-- clock also counts iterations so every log line can be stamped
-- "Loop 4 · 00:12.4".
local M = {}
local Clock = {}
Clock.__index = Clock

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		base = opts.start or 0,     -- world seconds at iteration start
		elapsed = 0,                -- seconds since this iteration began
		iteration = opts.iteration or 1,
		speed = opts.speed or 1,
		paused = false,
		rewinds = 0,
		history = {},
	}, Clock)
end

function Clock:now()
	return self.base + self.elapsed * self.speed
end

-- Seconds since the current iteration started (real-ish, speed-scaled).
function Clock:iterationTime()
	return self.elapsed * self.speed
end

function Clock:tick(dt)
	if self.paused or not dt or dt <= 0 then return self:now() end
	self.elapsed = self.elapsed + dt
	return self:now()
end

-- Snap the clock back to a checkpoint timestamp. This is the core rewind.
function Clock:rewind(toWorldSeconds)
	local prev = self:now()
	self.base = toWorldSeconds or self.base
	self.elapsed = 0
	self.iteration = self.iteration + 1
	self.rewinds = self.rewinds + 1
	self.history[#self.history + 1] = { from = prev, to = self.base, iteration = self.iteration }
	return self:now()
end

function Clock:stamp()
	local t = self:iterationTime()
	return string.format("Loop %d · %02d:%04.1f", self.iteration, math.floor(t / 60), t % 60)
end

function Clock:pause() self.paused = true end
function Clock:resume() self.paused = false end
function Clock:setSpeed(speed) self.speed = math.max(0, speed or 1) end

function Clock:snapshot()
	return {
		base = self.base,
		elapsed = self.elapsed,
		iteration = self.iteration,
		rewinds = self.rewinds,
	}
end

return M
end

-- ======================================================================
-- src.loop.engine
-- ======================================================================
__RBD_MODULES["src.loop.engine"] = function(require)
--!optimize 2
-- src/loop/engine.lua
-- The loop engine: the actual "Return by Death" ability.
--
-- This is a client-side, single-participant state machine. It owns:
--   * the rewindable clock        (src/loop/clock)
--   * save points                 (src/loop/checkpoint)
--   * the client world model      (src/loop/world)
--   * trauma + will meters        (src/loop/trauma)
--   * the memory ledger           (src/loop/ledger)
--
-- It never touches server-side state. It cannot revive a real Roblox character
-- or undo anything the server did. What it *can* do - and does - is drive the
-- experience of a loop: the strike of the sting, the world snapping back, the
-- accumulating memory of deaths that nobody else will ever know about.
--
-- States: idle -> dying -> rewinding -> respawned -> idle
local Clock = require("src.loop.clock")
local Ledger = require("src.loop.ledger")
local Trauma = require("src.loop.trauma")
local Checkpoint = require("src.loop.checkpoint")
local World = require("src.loop.world")
local AnchorModule = require("src.loop.anchor")
local AutosaveModule = require("src.loop.autosave")
local Deaths = require("src.config.deaths")
local Defaults = require("src.config.defaults")
local Events = require("src.core.events")
local Signal = require("src.util.signal")
local Util = require("src.core.util")

local M = {}

local Engine = {}
Engine.__index = Engine

M.STATES = { "idle", "dying", "rewinding", "respawned" }

function M.new(opts)
	opts = opts or {}
	local config = Util.copy(Defaults.DEFAULTS)
	if opts.config then Defaults.merge(config, opts.config) end

	local self = setmetatable({
		config = config,
		clock = Clock.new({ start = 0, iteration = 1 }),
		ledger = Ledger.new({ limit = opts.ledgerLimit or 5000 }),
		trauma = Trauma.new({
			config = config.will,
			start = config.will.start,
		}),
		checkpoints = Checkpoint.new(config.checkpoint),
		world = World.new({ place = opts.place or "unknown" }),
		events = Events.new("rbd.engine"),
		state = "idle",
		seq = 0,
		timers = {},
		stats = { deaths = 0, loops = 0, resets = 0 },
		forceDeadline = nil,
	}, Engine)

	-- Signals consumed by the UI layer.
	self.signals = {
		state = Signal.new("idle", { label = "state" }),
		iteration = Signal.new(1, { label = "iteration" }),
		will = Signal.new(self.trauma.will, { label = "will" }),
		trauma = Signal.new(self.trauma.trauma, { label = "trauma" }),
		lastDeath = Signal.new(nil, { label = "lastDeath" }),
		lastCheckpoint = Signal.new(nil, { label = "lastCheckpoint" }),
		place = Signal.new(self.world.place, { label = "place" }),
		mood = Signal.new(1, { label = "mood" }),
	}

	-- Real-character anchor (no-ops off-platform / headless).
	self.anchor = AnchorModule.create({ enabled = config.anchor and config.anchor.enabled })

	-- Autosave: the save point advances on a timer, not by your choice.
	local autoConfig = config.autosave or {}
	self.autosave = AutosaveModule.create({
		enabled = autoConfig.enabled,
		interval = autoConfig.interval,
		maxHistory = autoConfig.maxHistory,
		minMove = autoConfig.minMove,
	})

	-- Death-loop bookkeeping (see Engine:noteRapidDeath).
	self.rapidDeaths = 0
	self.lastRapidDeathAt = nil
	self.loopRollbacks = 0

	if config.checkpoint and config.checkpoint.autoCreate then
		self:createCheckpoint({ label = "First loop" })
	end
	return self
end

-- ----------------------------------------------------------------------
-- State helpers
-- ----------------------------------------------------------------------
function Engine:setState(nextState)
	if self.state == nextState then return end
	local prev = self.state
	self.state = nextState
	self.signals.state:set(nextState)
	self.events:emit("stateChanged", { from = prev, to = nextState, iteration = self.clock.iteration })
end

function Engine:isAlive()
	return self.state == "idle"
end

function Engine:publishMeters()
	self.signals.will:set(self.trauma.will)
	self.signals.trauma:set(self.trauma.trauma)
	self.signals.mood:set(self.trauma:mood())
end

-- ----------------------------------------------------------------------
-- Checkpoints
-- ----------------------------------------------------------------------
function Engine:createCheckpoint(opts)
	opts = opts or {}
	local snapshot = self.world:snapshot()
	-- The anchor is part of what you wake up to.
	if self.anchor then
		local captured = self.anchor:capture()
		if captured then snapshot.anchor = captured end
	end
	local cp = self.checkpoints:save(snapshot, {
		label = opts.label,
		worldTime = self.clock:now(),
		iteration = self.clock.iteration,
	})
	self.signals.lastCheckpoint:set(cp)
	self.events:emit("checkpointCreated", cp)
	return cp
end

function Engine:setPlace(place)
	self.world:setPlace(place)
	self.signals.place:set(self.world.place)
	self.events:emit("placeChanged", { place = self.world.place })
	return self.world.place
end

-- ----------------------------------------------------------------------
-- The ability
-- ----------------------------------------------------------------------

-- Trigger a death. `opts.kind` may be an id from config/deaths, free text, or nil.
-- Returns the ledger row (or nil if nothing happened).
function Engine:die(cause, opts)
	opts = opts or {}
	if self.state ~= "idle" then
		return nil, "already looping"
	end
	if self.config.ability and self.config.ability.enabled == false then
		return nil, "ability disabled"
	end

	local def = type(opts.kind) == "string" and Deaths.DEATHS[string.lower(opts.kind)] or nil
	if not def then
		def = Deaths.infer(opts.kind or cause or opts.cause or "unknown")
	end
	local severity = Util.clamp(opts.severity or def.severity or 0.5, 0, 1)
	local holdSeconds = opts.hold or def.hold or 1.6

	self.seq = self.seq + 1
	local deathId = self.seq
	self:setState("dying")

	local outcome = self.trauma:onDeath(severity, self.clock.iteration)

	-- Capture where the real character actually is. Falling back to the
	-- simulation only when there is no character to read.
	local anchorWhere = self.anchor and self.anchor:capture() or nil

	-- Canon: the save point can advance because you died somewhere new.
	if anchorWhere and self.autosave then
		self.autosave:record(anchorWhere, { reason = "died here" })
	end
	local placeBefore = self.world.place
	local row = self.ledger:append({
		iteration = self.clock.iteration,
		worldTime = self.clock:now(),
		iterationTime = self.clock:iterationTime(),
		deathType = def.id,
		cause = opts.cause or cause or "",
		place = placeBefore,
		severity = severity,
		anchor = anchorWhere,
		trauma = self.trauma.trauma,
		will = self.trauma.will,
		ghost = self.trauma:isGhost(severity) and self.config.ability.ghostDeaths == true,
	})

	self.stats.deaths = self.stats.deaths + 1
	self.lastDeath = row
	self.signals.lastDeath:set(row)
	self:publishMeters()

	local payload = {
		id = deathId,
		death = def,
		row = row,
		severity = severity,
		holdSeconds = holdSeconds,
		willCost = outcome.willCost,
		traumaGain = outcome.traumaGain,
		brokeDown = outcome.brokeDown,
		place = placeBefore,
		anchor = anchorWhere,
		deathPosition = anchorWhere,
		wasHereBefore = self.ledger:wasHereBefore(def.id, placeBefore),
		mood = self.trauma:mood(),
	}
	self.events:emit("died", payload)
	if outcome.brokeDown then
		self.events:emit("breakdown", { will = self.trauma.will })
	end
	if self.trauma:shouldWarn() then
		self.events:emit("willWarning", { will = self.trauma.will })
	end

	-- Schedule the rewind so the caller (UI/audio) can play the death beat.
	if opts.instant then
		self:rewind()
	else
		self:schedule("rewind-" .. deathId, holdSeconds, function()
			self:rewind(deathId)
		end)
	end

	return row
end

-- Manual trigger, for keybinds / the command palette.
function Engine:dieFromKeybind(kind)
	return self:die(nil, { kind = kind or "unknown", cause = "manual trigger" })
end

-- The rewind itself: restore the checkpoint, snap the clock back, bump trauma.
function Engine:rewind(deathId)
	if self.state ~= "dying" and self.state ~= "idle" then
		return nil, "cannot rewind from " .. tostring(self.state)
	end
	local snapshot, cp = self.checkpoints:restore()
	if not snapshot then
		-- No checkpoint yet: make one from "now" so the loop has somewhere to go.
		cp = self:createCheckpoint({ label = "Emergency save" })
		snapshot = Util.copy(cp.snapshot)
	end

	self:setState("rewinding")
	self.world:restore(snapshot)
	self.world:advanceIteration(1)

	-- Put the real character back at the anchor. This is the mechanic the
	-- ScriptBlox/Rscripts versions implement, and it is why the loop is felt.
	local anchorRestored = false
	-- Where the body should go: the save point the autosave has advanced to
	-- takes precedence over the checkpoint's original anchor, because that is
	-- what a save point advancing means.
	local targetAnchor = (self.autosave and self.autosave:current())
		or snapshot.anchor
		or (cp.snapshot and cp.snapshot.anchor)
	if self.anchor and self.config.anchor and self.config.anchor.enabled ~= false then
		anchorRestored = self.anchor:restore(targetAnchor, {
			offset = self.config.anchor.offset,
			refill = self.config.anchor.refill,
		})
		if self.config.anchor.forceRespawn then
			self.anchor:forceRespawn()
		end
	end
	-- clock:rewind snaps world time back and bumps the iteration counter.
	local worldTime = self.clock:rewind(cp.worldTime)
	self.trauma:onLoop()
	self.stats.loops = self.stats.loops + 1
	self:publishMeters()

	self.signals.iteration:set(self.clock.iteration)
	self.signals.lastDeath:set(self.lastDeath)

	local payload = {
		iteration = self.clock.iteration,
		checkpoint = cp,
		worldTime = worldTime,
		death = self.lastDeath,
		trauma = self.trauma.trauma,
		will = self.trauma.will,
		mood = self.trauma:mood(),
		anchorRestored = anchorRestored,
	}
	self.events:emit("rewound", payload)
	self:setState("respawned")
	-- respawned fires immediately; only the state hand-back is deferred, so the
	-- event stream is deterministic and does not depend on frame timing.
	self.events:emit("respawned", payload)
	self:schedule("respawn-" .. tostring(deathId or self.seq), 0.25, function()
		self:setState("idle")
	end)
	return payload
end

-- Full reset back to the first save point (fresh file, no memory).
function Engine:reset(opts)
	opts = opts or {}
	self:clearTimers()
	local first = self.checkpoints:list()[1]
	if first then
		self.checkpoints:setActive(first.id)
		self.world:restore(first.snapshot)
		self.clock = Clock.new({ start = first.worldTime, iteration = 1 })
	else
		self.world = World.new({ place = self.world.place })
		self.clock = Clock.new({ start = 0, iteration = 1 })
	end
	self.trauma = Trauma.new({ config = self.config.will, start = self.config.will.start })
	if opts.clearLedger ~= false then
		self.ledger:clear()
	else
		self.ledger.signatures = {}
	end
	self.stats = { deaths = 0, loops = 0, resets = self.stats.resets + 1 }
	self.lastDeath = nil
	self.signals.iteration:set(1)
	self.signals.lastDeath:set(nil)
	self:publishMeters()
	self:setState("idle")
	self.events:emit("reset", { clearedLedger = opts.clearLedger ~= false })
	return true
end

-- ----------------------------------------------------------------------
-- Timers (client-side; use task.wait when available, os.clock otherwise)
-- ----------------------------------------------------------------------
function Engine:schedule(name, delay, fn)
	self.timers[name] = { at = Util.now() + delay, fn = fn }
	return name
end

function Engine:clearTimers()
	self.timers = {}
end

-- Call every frame/tick. Returns the number of timers fired.
-- Rapid-death detection. Three deaths inside the threshold is not bad luck, it
-- is a loop: the save point is somewhere you cannot survive. Stepping the
-- save point back is the only way out, and it is a real mechanic in canon -
-- Subaru has to go further back to find the branch that lives.
function Engine:noteRapidDeath(now)
	if not (self.config.deathLoop and self.config.deathLoop.enabled) then return false end
	local cfg = self.config.deathLoop
	now = now or self.clock:now()

	if self.lastRapidDeathAt and (now - self.lastRapidDeathAt) > cfg.resetCooldown then
		self.rapidDeaths = 0
	end

	local since = self.lastDeathAt and (now - self.lastDeathAt) or nil
	self.lastDeathAt = now

	if since and since <= cfg.rapidDeathThreshold then
		self.rapidDeaths = self.rapidDeaths + 1
		self.lastRapidDeathAt = now

		if self.rapidDeaths >= cfg.rapidDeathsToTrigger then
			local rolled = self.autosave and self.autosave:rollback(cfg.rollbackAmount)
			if rolled then
				self.loopRollbacks = self.loopRollbacks + 1
				self.events:emit("deathLoop", {
					rapidDeaths = self.rapidDeaths,
					savePoint = self.autosave:label(),
					rollbacks = self.loopRollbacks,
				})
				-- Do not re-trigger immediately after a rescue.
				self.rapidDeaths = math.floor(cfg.rapidDeathsToTrigger / 2)
				return true
			end
			self.rapidDeaths = 0
		end
	else
		self.rapidDeaths = math.max(0, self.rapidDeaths - 1)
	end

	return false
end

function Engine:tick(dt)
	dt = dt or 0
	self.clock:tick(dt)

	-- The save point advances by itself, sampling the real body. Captured
	-- once per tick: sampling inside the callback would take two snapshots.
	-- Off-platform there is no body, so fall back to the simulated position,
	-- which keeps the mechanic exercisable (and testable) headlessly.
	if self.autosave and self.state == "idle" then
		local sampled = self.anchor and self.anchor:capture() or nil
		if not sampled then
			local flags = self.world.flags or {}
			sampled = { x = flags.px or 0, y = flags.py or 0, z = flags.pz or 0 }
		end
		local saved = self.autosave:tick(dt, function() return sampled end)
		if saved then
			self.events:emit("autosave", {
				savePoint = self.autosave:label(),
				position = sampled,
			})
		end
	end
	if self.state == "idle" then
		self.trauma:recover(dt)
		self:publishMeters()
	end
	local now = Util.now()
	local fired = 0
	local due = {}
	for name, timer in pairs(self.timers) do
		if now >= timer.at then
			due[#due + 1] = name
		end
	end
	for i = 1, #due do
		local timer = self.timers[due[i]]
		self.timers[due[i]] = nil
		if timer then
			fired = fired + 1
			pcall(timer.fn)
		end
	end
	return fired
end

-- ----------------------------------------------------------------------
-- Queries
-- ----------------------------------------------------------------------
function Engine:status()
	return {
		state = self.state,
		iteration = self.clock.iteration,
		loopTime = self.clock:iterationTime(),
		worldTime = self.clock:now(),
		place = self.world.place,
		will = self.trauma.will,
		trauma = self.trauma.trauma,
		mood = self.trauma:mood(),
		deaths = self.stats.deaths,
		loops = self.stats.loops,
		breakdown = self.trauma.breakdown,
		checkpoint = self.checkpoints:active() and self.checkpoints:active().id or nil,
		anchor = self.anchor and self.anchor:describe() or nil,
		autosave = self.autosave and self.autosave:describe() or nil,
		savePoint = self.autosave and self.autosave:label() or nil,
		rapidDeaths = self.rapidDeaths or 0,
		loopRollbacks = self.loopRollbacks or 0,
		anchorAvailable = self.anchor and self.anchor.available or false,
	}
end

Engine.hud = function(self)
	return string.format(
		"[%s] Loop %d · will %.0f · trauma %.2f · %d deaths",
		self.clock:stamp(), self.clock.iteration, self.trauma.will,
		self.trauma.trauma, self.stats.deaths
	)
end

function Engine:destroy()
	self:clearTimers()
	if self.anchor then pcall(function() self.anchor:destroy() end) end
	self.events:clear()
	for _, sig in pairs(self.signals) do
		if type(sig.clear) == "function" then sig:clear() end
	end
end

M.Engine = Engine
return M
end

-- ======================================================================
-- src.loop.ledger
-- ======================================================================
__RBD_MODULES["src.loop.ledger"] = function(require)
--!optimize 2
-- src/loop/ledger.lua
-- The memory ledger: an append-only record of everything that happened in
-- loops the world has since forgotten.
--
-- In the fiction, nobody remembers but Subaru - so this is the only place the
-- deaths survive. It is also the most useful engineering artefact: it powers
-- analytics, the HUD list, persistence, and "you died here before" detection
-- (the same death, in the same place, in the same loop, twice).
local Bit = require("src.core.bit32")
local Json = require("src.core.json")
local Util = require("src.core.util")

local M = {}
local Ledger = {}
Ledger.__index = Ledger

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		entries = {},
		seq = 0,
		limit = opts.limit or 5000,
		signatures = {},
		index = {},      -- iteration -> { entry, ... }
		dirty = true,
	}, Ledger)
end

-- Append one death record.
-- entry = { iteration, worldTime, type, severity, cause, place, trauma, will }
function Ledger:append(entry)
	self.seq = self.seq + 1
	local row = {
		seq = self.seq,
		iteration = entry.iteration or 1,
		worldTime = entry.worldTime or 0,
		iterationTime = entry.iterationTime or 0,
		deathType = entry.deathType or "unknown",
		cause = entry.cause or "",
		place = entry.place or "",
		severity = entry.severity or 0.5,
		trauma = entry.trauma or 0,
		will = entry.will or 0,
		ghost = entry.ghost == true,
		-- Where the real character was when it died (src/loop/anchor.lua).
		anchor = entry.anchor,
		meta = entry.meta,
	}
	-- Signature: same death, same place, same iteration time bucket.
	local sigSrc = string.format(
		"%s|%s|%s|%d",
		row.deathType, row.place, row.cause,
		math.floor(row.iterationTime)
	)
	row.signature = Bit.hex(Bit.fnv1a(sigSrc))
	if self.signatures[row.signature] then
		self.signatures[row.signature] = self.signatures[row.signature] + 1
		row.repeatCount = self.signatures[row.signature]
		row.repeatOf = true
	else
		self.signatures[row.signature] = 1
		row.repeatCount = 1
		row.repeatOf = false
	end

	self.entries[#self.entries + 1] = row
	local list = self.index[row.iteration]
	if not list then
		list = {}
		self.index[row.iteration] = list
	end
	list[#list + 1] = row

	-- Ring-buffer trim keeps memory bounded inside a long Roblox session.
	if #self.entries > self.limit then
		table.remove(self.entries, 1)
	end
	self.dirty = true
	return row
end

function Ledger:size()
	return #self.entries
end

function Ledger:iterationCount(iteration)
	local list = self.index[iteration]
	return list and #list or 0
end

function Ledger:all()
	return self.entries
end

function Ledger:recent(n)
	local out = {}
	local total = #self.entries
	for i = math.max(1, total - (n or 10) + 1), total do
		out[#out + 1] = self.entries[i]
	end
	return out
end

-- Aggregate stats: totals, per-type counts, worst iteration, p99 will.
function Ledger:stats()
	local byType, byPlace = {}, {}
	local totalTrauma, worstTrauma = 0, 0
	local ghosts, repeats = 0, 0
	local iterations = {}
	for i = 1, #self.entries do
		local e = self.entries[i]
		byType[e.deathType] = (byType[e.deathType] or 0) + 1
		if e.place ~= "" then
			byPlace[e.place] = (byPlace[e.place] or 0) + 1
		end
		totalTrauma = totalTrauma + (e.trauma or 0)
		if (e.trauma or 0) > worstTrauma then worstTrauma = e.trauma end
		if e.ghost then ghosts = ghosts + 1 end
		if e.repeatOf then repeats = repeats + 1 end
		iterations[e.iteration] = (iterations[e.iteration] or 0) + 1
	end
	local worstIteration, worstCount = 0, 0
	for iteration, count in pairs(iterations) do
		if count > worstCount then
			worstIteration, worstCount = iteration, count
		end
	end
	return {
		deaths = #self.entries,
		ghostDeaths = ghosts,
		repeatedDeaths = repeats,
		totalTrauma = totalTrauma,
		worstTrauma = worstTrauma,
		iterations = Util.count(iterations),
		deadliestIteration = worstIteration,
		deadliestIterationCount = worstCount,
		byType = byType,
		byPlace = byPlace,
	}
end

-- "You have died here before." Returns the previous identical death, if any.
function Ledger:wasHereBefore(deathType, place)
	for i = #self.entries, 1, -1 do
		local e = self.entries[i]
		if e.deathType == deathType and e.place == place then
			return e
		end
	end
	return nil
end

function Ledger:toTable()
	local rows = {}
	for i = 1, #self.entries do
		local e = self.entries[i]
		rows[i] = {
			seq = e.seq,
			iteration = e.iteration,
			worldTime = e.worldTime,
			iterationTime = e.iterationTime,
			deathType = e.deathType,
			cause = e.cause,
			place = e.place,
			severity = e.severity,
			trauma = e.trauma,
			will = e.will,
			ghost = e.ghost,
			anchor = e.anchor,
			repeatCount = e.repeatCount,
			signature = e.signature,
		}
	end
	return { version = 1, exportedAt = os.time and os.time() or 0, entries = rows }
end

function Ledger:toJSON()
	return Json.encode(self:toTable())
end

function Ledger:fromJSON(str)
	local data = Json.decode(str)
	if type(data) ~= "table" or type(data.entries) ~= "table" then
		return false, "invalid ledger"
	end
	self.entries = {}
	self.index = {}
	self.signatures = {}
	self.seq = 0
	for i = 1, #data.entries do
		local row = data.entries[i]
		if type(row) == "table" then
			self.seq = self.seq + 1
			row.seq = self.seq
			self.entries[#self.entries + 1] = row
			local list = self.index[row.iteration or 1]
			if not list then
				list = {}
				self.index[row.iteration or 1] = list
			end
			list[#list + 1] = row
			if row.signature then
				self.signatures[row.signature] = (self.signatures[row.signature] or 0) + 1
			end
		end
	end
	self.dirty = false
	return true
end

function Ledger:clear()
	self.entries = {}
	self.index = {}
	self.signatures = {}
	self.seq = 0
	self.dirty = true
end

-- Subaru-style one-liner for the HUD.
function Ledger:tell(entry)
	local e = entry
	if not e then return "nothing remembered" end
	local when = string.format("%02d:%04.1f", math.floor((e.iterationTime or 0) / 60), (e.iterationTime or 0) % 60)
	return string.format(
		"Loop %d @ %s — %s%s%s",
		e.iteration or 1,
		when,
		e.deathType,
		(e.cause ~= "" and (": " .. e.cause) or ""),
		e.repeatOf and " (again)" or ""
	)
end

return M
end

-- ======================================================================
-- src.loop.trauma
-- ======================================================================
__RBD_MODULES["src.loop.trauma"] = function(require)
--!optimize 2
-- src/loop/trauma.lua
-- Psychological accounting.
--
-- Two coupled meters make the ability feel like a curse rather than a rewind
-- button:
--
--   trauma  - cumulative. Deaths stack it, rest barely touches it, and it
--             decays only slowly between loops (memoryScale).
--   will    - the ability to keep going. Deaths drain it; surviving slowly
--             restores it. At zero, breakdown: ghost deaths, warped vision,
--             and the loop still runs whether you want it to or not.
local Util = require("src.core.util")

local M = {}
local Trauma = {}
Trauma.__index = Trauma

function M.new(opts)
	opts = opts or {}
	local cfg = opts.config or {}
	return setmetatable({
		trauma = 0,
		will = cfg.start or 100,
		maxWill = cfg.max or 100,
		cfg = cfg,
		breakdown = false,
		warned = false,
		peakTrauma = 0,
		totalDrained = 0,
	}, Trauma)
end

-- Cost of dying once more at `iteration`, scaled by severity.
function Trauma:deathCost(severity, iteration)
	local base = self.cfg.deathCostBase or 6
	local per = self.cfg.deathCostPerIteration or 1.4
	local depth = math.max(0, (iteration or 1) - 1)
	return (base + per * depth) * (0.6 + (severity or 0.5))
end

-- Apply a death. Returns { willCost, traumaGain, brokeDown }.
function Trauma:onDeath(severity, iteration)
	severity = Util.clamp(severity or 0.5, 0, 1)
	local cost = self:deathCost(severity, iteration)
	local gain = severity * (self.cfg.maxPerIteration or 1.0)

	self.trauma = self.trauma + gain
	if self.trauma > self.peakTrauma then self.peakTrauma = self.trauma end

	local prevWill = self.will
	self.will = Util.clamp(self.will - cost, 0, self.maxWill)
	self.totalDrained = self.totalDrained + (prevWill - self.will)

	local broke = false
	if self.will <= (self.cfg.breakdownAt or 12) and not self.breakdown then
		self.breakdown = true
		broke = true
	end
	return { willCost = prevWill - self.will, traumaGain = gain, brokeDown = broke }
end

-- One loop boundary: partial trauma amnesia, no will change.
function Trauma:onLoop()
	self.trauma = self.trauma * (self.cfg.memoryScale or 0.65)
	self.breakdown = self.will <= (self.cfg.breakdownAt or 12)
	return self.trauma
end

-- Surviving restores will slowly.
function Trauma:recover(seconds)
	local per = self.cfg.recoveryPerSecond or 0.35
	self.will = Util.clamp(self.will + per * (seconds or 0), 0, self.maxWill)
	if self.will > (self.cfg.warnAt or 25) then
		self.warned = false
	end
	if self.will > (self.cfg.breakdownAt or 12) then
		self.breakdown = false
	end
	return self.will
end

function Trauma:willRatio()
	return self.will / math.max(self.maxWill, 1)
end

-- 0..1 mood used by the UI to tint things.
function Trauma:mood()
	local w = self:willRatio()
	local t = Util.clamp(self.trauma / 10, 0, 1)
	return Util.clamp(1 - (0.6 * (1 - w) + 0.4 * t), 0, 1)
end

function Trauma:shouldWarn()
	if self.will <= (self.cfg.warnAt or 25) and not self.warned then
		self.warned = true
		return true
	end
	return false
end

-- Should this death be a "ghost" that the world never sees?
function Trauma:isGhost(severity)
	if not self.breakdown then return false end
	return (severity or 0) < (self.cfg.ghostThreshold or 0.15) + 0.5
end

function Trauma:snapshot()
	return {
		trauma = self.trauma,
		peakTrauma = self.peakTrauma,
		will = self.will,
		maxWill = self.maxWill,
		totalDrained = self.totalDrained,
		breakdown = self.breakdown,
		mood = self:mood(),
	}
end

return M
end

-- ======================================================================
-- src.loop.world
-- ======================================================================
__RBD_MODULES["src.loop.world"] = function(require)
--!optimize 2
-- src/loop/world.lua
-- The client-side world model that gets rewound.
--
-- IMPORTANT SCOPE NOTE: Return by Death runs entirely on the client (LocalScript
-- / executor). It cannot move real characters, damage real Humanoids, or edit
-- server-replicated state - those are server-side powers. So the "world" here is
-- a client-authoritative simulation of your session: player vitals, entities
-- you have registered, the loop timestamp, and free-form flags. Everything is
-- restored verbatim from a checkpoint on rewind.
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Util = require("src.core.util")

local M = {}
local World = {}
World.__index = World

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		vitals = { hp = 100, maxHp = 100, stamina = 100, status = "fine" },
		entities = {},
		flags = {},
		place = opts.place or "unknown",
		lastDeath = nil,
		deathsThisIteration = 0,
		iteration = 1,
	}, World)
end

function World:setPlace(place)
	self.place = tostring(place or "unknown")
end

function World:setFlag(key, value)
	self.flags[key] = value
end

function World:getFlag(key, default)
	local v = self.flags[key]
	if v == nil then return default end
	return v
end

function World:registerEntity(id, data)
	self.entities[id] = Util.copy(data or {})
	return self.entities[id]
end

function World:entity(id)
	return self.entities[id]
end

function World:setVital(key, value)
	self.vitals[key] = value
end

function World:applyDamage(amount)
	self.vitals.hp = math.max(0, (self.vitals.hp or 0) - (amount or 0))
	return self.vitals.hp
end

-- Everything that must survive a rewind, captured verbatim.
function World:snapshot()
	return {
		vitals = {
			hp = self.vitals.hp,
			maxHp = self.vitals.maxHp,
			stamina = self.vitals.stamina,
			status = self.vitals.status,
		},
		entities = Util.copy(self.entities),
		flags = Util.copy(self.flags),
		place = self.place,
		iteration = self.iteration,
	}
end

function World:restore(snapshot)
	if type(snapshot) ~= "table" then return false end
	local snap = Util.copy(snapshot)
	if type(snap.vitals) == "table" then
		self.vitals = {
			hp = snap.vitals.hp or 100,
			maxHp = snap.vitals.maxHp or 100,
			stamina = snap.vitals.stamina or 100,
			status = snap.vitals.status or "fine",
		}
	end
	self.entities = type(snap.entities) == "table" and snap.entities or {}
	self.flags = type(snap.flags) == "table" and snap.flags or {}
	self.place = snap.place or self.place
	self.deathsThisIteration = 0
	return true
end

function World:advanceIteration(n)
	self.iteration = self.iteration + (n or 1)
end

function World:hashWorld()
	return Bit.hex(Bit.fnv1a(Json.encode(self:snapshot())))
end

return M
end

-- ======================================================================
-- src.net.local
-- ======================================================================
__RBD_MODULES["src.net.local"] = function(require)
--!optimize 2
-- src/net/local.lua
-- Local (same-device) shared loop state, for testing the ability against a
-- second client without any server.
--
-- Design constraint: this build is client-only. No HttpService, no RemoteEvents,
-- no relay server. Coordination happens through the executor filesystem
-- (writefile / readfile) - the same technique chess-rblx uses for its local
-- relay mode: two clients on one machine share one folder.
--
-- Because there is no synchronisation primitive in a file, writes are
-- copy-then-rename style: serialise, write a unique temp file, then write the
-- canonical file. Readers tolerate a torn read by failing the parse and
-- retrying on the next poll.
local Json = require("src.core.json")
local Fs = require("src.storage.fs")

local M = {}

M.DEFAULT_DIR = "return-by-death/shared"

function M.create(opts)
	opts = opts or {}
	local fs = Fs.create({ env = opts.env, root = opts.dir or M.DEFAULT_DIR, useLuaIO = opts.useLuaIO })
	local slot = opts.slot or "world"

	local net = { fs = fs, slot = slot, revision = 0 }

	local function pathFor(name)
		return "loop-" .. name .. ".json"
	end

	-- Publish this client's view of the loop.
	function net.publish(engine)
		local payload = {
			revision = net.revision + 1,
			slot = slot,
			iteration = engine.clock.iteration,
			worldTime = engine.clock:now(),
			place = engine.world.place,
			will = engine.trauma.will,
			trauma = engine.trauma.trauma,
			deaths = engine.stats.deaths,
			lastDeath = engine.lastDeath and {
				deathType = engine.lastDeath.deathType,
				cause = engine.lastDeath.cause,
				iteration = engine.lastDeath.iteration,
			} or nil,
			vitals = engine.world:snapshot().vitals,
		}
		local ok, err = fs.write(pathFor(slot), Json.encode(payload))
		if ok then net.revision = payload.revision end
		return ok, err, payload
	end

	-- Read the other client's latest view, if any.
	function net.poll()
		local body = fs.read(pathFor(slot))
		if not body or body == "" then return nil, "no shared state" end
		local data = Json.decode(body)
		if type(data) ~= "table" then return nil, "unreadable shared state" end
		if (data.revision or 0) < net.revision then
			return nil, "stale"
		end
		return data
	end

	-- Adopt the shared view of the loop, without touching local memory.
	function net.adopt(data)
		if type(data) ~= "table" then return false end
		net.remote = data
		return true
	end

	function net.clear()
		return fs.remove(pathFor(slot))
	end

	function net.available()
		return fs.supported
	end

	return net
end

return M
end

-- ======================================================================
-- src.state.ability
-- ======================================================================
__RBD_MODULES["src.state.ability"] = function(require)
--!optimize 2
-- src/state/ability.lua
-- The rules of Return by Death as an ability, separate from the loop machinery.
--
--   1. You return to the last save point on death.
--   2. You cannot tell anyone. Trying to say it out loud costs you.
--   3. The world forgets. You do not.
--
-- This module enforces #2 (the taboo) and exposes #1/#3 as queries, so the UI
-- can present the ability honestly instead of hiding the rules in the engine.
local Deaths = require("src.config.deaths")
local Util = require("src.core.util")

local M = {}

function M.create(session)
	local config = session.config.ability
	local loopConfig = session.config.loop
	local ability = {
		enabled = config.enabled ~= false,
		cooldown = 0,
	}

	-- Rule 2: mentioning the ability out loud triggers the Witch.
	-- Returns the reaction { triggered, deathType, message } - never the loop
	-- itself, so the caller decides what to do with it.
	function ability.speak(text)
		if not ability.enabled then
			return { triggered = false, message = "The ability is dormant." }
		end
		if loopConfig.tabooEnabled == false then
			return { triggered = false, message = "The taboo is silent." }
		end
		local lower = string.lower(tostring(text or ""))
		for _, keyword in ipairs(loopConfig.tabooKeywords or {}) do
			if lower:find(keyword, 1, true) then
				return {
					triggered = true,
					deathType = Deaths.get("taboo"),
					message = "The hand closes around your heart before the words are out.",
					keyword = keyword,
				}
			end
		end
		return { triggered = false, message = "Nothing stops you. This time." }
	end

	-- Attempt to tell another participant about the ability. Always fails, but
	-- the failure is what costs: the other person dies in the fiction, and you
	-- carry the memory of it.
	function ability.confess()
		local res = ability.speak("return by death")
		res.confessed = true
		res.message = "You try to tell them. Your heart stops before the sentence ends."
		return res
	end

	-- Rule 1: the save point you would return to.
	function ability.savePoint()
		return session.engine.checkpoints:active()
	end

	-- Rule 3: everything the world forgot.
	function ability.memories(limit)
		return session.engine.ledger:recent(limit or 20)
	end

	function ability.cost(severity, iteration)
		local trauma = session.engine.trauma
		return trauma:deathCost(severity, iteration or session.engine.clock.iteration)
	end

	-- A compact, honest description of what this build can and cannot do.
	function ability.limits()
		return {
			"Client-side only: no server scripts, no DataStores, no replication.",
			"Rewinds the session model (vitals, entities, flags, clock) - not the real game world.",
			"The Return by Death cue is a bundled recording, streamed once into "
				.. "the import folder and served through getcustomasset; the other "
				.. "twelve cues are generated locally.",
			"Other players are unaffected; they never share your save point.",
		}
	end

	function ability.summary()
		local status = session.status()
		return string.format(
			"Return by Death: loop %d, %d deaths remembered, will %.0f/100",
			status.iteration, status.deaths, status.will
		)
	end

	return ability
end

M.describe = function()
	local lines = {
		"-- Return by Death --",
		"On death, return to your last save point. Nobody else remembers.",
		"You cannot speak of it: saying the words triggers the Witch's grip.",
	}
	return table.concat(lines, "\n")
end

M.Util = Util
return M
end

-- ======================================================================
-- src.state.chat
-- ======================================================================
__RBD_MODULES["src.state.chat"] = function(require)
--!optimize 2
-- src/state/chat.lua
-- Watching what you type.
--
-- In canon, the Witch's hand closes the moment Subaru tries to explain. It
-- does not wait until he has said it - it stops him mid-sentence, and everyone
-- else hears the first half of a sentence that goes nowhere.
--
-- This module does the same thing in chat:
--   * `TextChatService.OnIncomingMessage` sees every message before it renders.
--   * The text is classified by src/state/taboo.lua.
--   * If it offends, the visible message is cut at the point of the thought
--     and replaced with an em dash, and the loop is told.
--
-- Two hard rules:
--   1. We never censor what other people say. Only your own messages are
--      subject to the taboo - it is your curse.
--   2. We never rewrite the *sent* message, only its presentation. Text is
--      client-side; changing what the server receives would be a lie about
--      what actually happened, and it can get an executor flagged.
--
-- Legacy chat (Player.Chatted) is supported as a fallback so this still works
-- in places that have not migrated.
local M = {}

local Chat = {}
Chat.__index = Chat

local function service(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

-- opts = {
--   players, textChatService, taboo, cooldown,
--   onForbidden = function(text, confidence, info) end,
--   isOwn = function(userId) -> bool,
-- }
function M.create(opts)
	opts = opts or {}
	local self = setmetatable({
		taboo = opts.taboo,
		players = opts.players or service("Players"),
		textChat = opts.textChatService or service("TextChatService"),
		cooldown = opts.cooldown or 5,
		onForbidden = opts.onForbidden,
		connections = {},
		active = false,
		lastTrigger = -math.huge,
		armed = false,
		seen = 0,
		blocked = 0,
		cooldownSkips = 0,
		mode = nil,
	}, Chat)

	self.isOwn = opts.isOwn or function(userId)
		if not self.players then return true end
		local ok, lp = pcall(function() return self.players.LocalPlayer end)
		if not ok or not lp then return true end
		local okId, id = pcall(function() return lp.UserId end)
		if not okId or not id then return true end
		return userId == id
	end

	return self
end

function Chat:supported()
	return self.textChat ~= nil or self.players ~= nil
end

function Chat:canTrigger(now)
	now = now or os.clock()
	if now - self.lastTrigger < self.cooldown then
		self.cooldownSkips = self.cooldownSkips + 1
		return false
	end
	return true
end

function Chat:trigger(text, confidence, info, now)
	self.lastTrigger = now or os.clock()
	if self.onForbidden then
		local ok, err = pcall(self.onForbidden, text, confidence, info)
		if not ok and type(warn) == "function" then
			warn("[return-by-death] chat onForbidden failed: " .. tostring(err))
		end
	end
end

-- Classify + react. Kept separate from the signal plumbing so it can be tested
-- without a Roblox client.
-- Returns visibleText, triggered, confidence
function Chat:process(text, userId, now)
	self.seen = self.seen + 1
	if not (self.taboo and text) then return text, false, nil end

	local own = self.isOwn(userId)
	if not own then
		-- Other people can say whatever they like. No reaction, no rewrite.
		return text, false, nil
	end

	local triggered, confidence, info = self.taboo.classify(text)
	if not triggered then return text, false, nil end

	local visible = self.taboo.censor(text)
	self.blocked = self.blocked + 1

	if self:canTrigger(now) then
		self:trigger(text, confidence, info, now)
	else
		-- Still censored: the curse does not take a turn off. It just does not
		-- kill you twice for the same sentence.
		self.lastConfidence = confidence
	end

	return visible, true, confidence
end

function Chat:bindTextChat()
	local textChat = self.textChat
	if not textChat then return false end
	if textChat.OnIncomingMessage ~= nil and self.armed then return true end

	-- Must be a function, not a :Connect. This is the documented hook.
	local ok = pcall(function()
		textChat.OnIncomingMessage = function(message)
			local text = message and message.Text
			if not text then return nil end

			local source = message.TextSource
			local userId = source and source.UserId or nil

			local visible, triggered = self:process(text, userId)
			if not triggered then return nil end

			-- Build properties without Instance.new if it is unavailable.
			local props
			local okProps, made = pcall(function()
				return Instance.new("TextChatMessageProperties")
			end)
			if okProps and made then
				made.Text = visible
				props = made
			else
				props = { Text = visible }
			end
			return props
		end
	end)

	if not ok then return false end
	self.mode = "textchat"
	self.armed = true
	return true
end

function Chat:bindLegacy()
	local players = self.players
	if not players then return false end

	local localPlayer
	local okLp, lp = pcall(function() return players.LocalPlayer end)
	if okLp then localPlayer = lp end
	if not localPlayer or not localPlayer.Chatted then return false end

	local ok = pcall(function()
		local conn = localPlayer.Chatted:Connect(function(message)
			-- Legacy chat has already been sent, so there is nothing to censor -
			-- but the Witch still notices.
			local _, _, confidence = self:process(message, nil)
			return confidence
		end)
		self.connections[#self.connections + 1] = conn
	end)

	if ok then
		self.mode = "legacy"
		self.armed = true
		return true
	end
	return false
end

function Chat:arm()
	if self.armed then return true end
	if self:bindTextChat() then return true end
	-- Fall back to legacy chat, then to "no chat hook" - never error.
	return self:bindLegacy()
end

function Chat:disarm()
	if self.textChat then
		pcall(function() self.textChat.OnIncomingMessage = nil end)
	end
	for i = 1, #self.connections do
		pcall(function() self.connections[i]:Disconnect() end)
	end
	self.connections = {}
	self.armed = false
	self.mode = nil
	return true
end

function Chat:stats()
	return {
		seen = self.seen,
		blocked = self.blocked,
		skipped = self.cooldownSkips,
		mode = self.mode,
		armed = self.armed,
	}
end

function Chat:describe()
	if not self:supported() then
		return "no chat service (headless or off-platform)"
	end
	if not self.armed then
		return "chat hook idle"
	end
	return string.format("taboo watching chat (%s), %d blocked", tostring(self.mode), self.blocked)
end

function Chat:destroy()
	self:disarm()
	return true
end

M.Chat = Chat
return M
end

-- ======================================================================
-- src.state.session
-- ======================================================================
__RBD_MODULES["src.state.session"] = function(require)
--!optimize 2
-- src/state/session.lua
-- The session object: one place that owns the engine, the audio manager, the
-- vault and the shared event bus. Everything else (UI, palette, HUD) reads from
-- here, so wiring a new subsystem is a one-line change.
local Engine = require("src.loop.engine")
local Audio = require("src.audio.manager")
local VaultModule = require("src.storage.vault")
local Events = require("src.core.events")
local Defaults = require("src.config.defaults")
local Util = require("src.core.util")
local Taboo = require("src.state.taboo")
local ChatModule = require("src.state.chat")

local M = {}

function M.new(opts)
	opts = opts or {}
	local config = Util.copy(Defaults.DEFAULTS)
	if opts.config then Defaults.merge(config, opts.config) end

	local bus = Events.new("rbd.session")

	local vault = VaultModule.create({
		folder = config.storage.folder,
		settingsFile = config.storage.settingsFile,
		ledgerFile = config.storage.ledgerFile,
		env = opts.env,
		useLuaIO = opts.useLuaIO,
	})

	local engine = Engine.new({
		config = config,
		place = opts.place or "unknown",
	})

	-- Restore the ledger from disk so the memory survives a reload, exactly
	-- like the ability does.
	if opts.restoreLedger ~= false then
		pcall(vault.loadLedger, engine.ledger)
	end

	local audio = Audio.create({
		config = config.audio,
		events = engine.events,
		env = opts.env,
		sync = opts.syncAudio,
	})

	-- The Witch's grip on screen. Lazy: constructing it touches Lighting and
	-- the camera, which may not exist in tests.
	local vfx = nil
	if config.vfx and config.vfx.enabled ~= false then
		local okVfx, VfxModule = pcall(require, "src.ui.vfx")
		if okVfx and VfxModule then
			vfx = VfxModule.create({ config = config.vfx, sync = opts.syncVfx })
		end
	end

	local session = {
		config = config,
		events = bus,
		engine = engine,
		audio = audio,
		vfx = vfx,
		taboo = Taboo,
		chat = nil,
		vault = vault,
		startedAt = Util.now(),
		alive = true,
	}

	-- Mirror engine events onto the shared bus so UI code has one subscription
	-- point and does not need to know the engine exists.
	local forwarded = {
		"stateChanged", "died", "rewound", "respawned", "reset",
		"checkpointCreated", "placeChanged", "breakdown", "willWarning",
	}
	for i = 1, #forwarded do
		local name = forwarded[i]
		engine.events:on(name, function(payload)
			bus:emit(name, payload)
		end)
	end

	audio:bind(engine)

	-- ------------------------------------------------------------------
	-- The Witch's grip follows the loop.
	-- ------------------------------------------------------------------
	if vfx then
		session.events:on("died", function(payload)
			local crush = payload and payload.kind == "taboo"
			if crush then
				vfx:pulse("crush")
				return
			end
			-- Rapid deaths darken the screen toward red, as they should.
			local warn = (engine.rapidDeaths or 0) >= 1
			local tint = warn and Color3 and Color3.fromRGB(255, 100, 100) or nil
			vfx:warp({ tint = tint })
		end)

		session.events:on("deathLoop", function()
			vfx:pulse("crush")
		end)

		session.events:on("rewound", function()
			vfx:calm()
			if vfx.reset then vfx:reset() end
		end)
	end

	-- ------------------------------------------------------------------
	-- The taboo, in chat. One listener; the classification lives in
	-- src/state/taboo.lua so it can be tested without a client.
	-- ------------------------------------------------------------------
	if config.chat and config.chat.enabled ~= false then
		session.chat = ChatModule.create({
			taboo = Taboo,
			cooldown = config.chat.cooldown,
			onForbidden = function(text, confidence, info)
				session.events:emit("tabooHeard", {
					text = text,
					confidence = confidence,
					distance = info and info.distance or nil,
				})
				-- The message is censored either way; only a clear confession
				-- kills you, and only when the loop is idle.
				if confidence == "high" and engine.state == "idle" then
					local reaction = session.ability and session.ability.speak(text) or nil
					engine:die("said the forbidden thing", {
						kind = "taboo",
						cause = info and info.matched and ("\"" .. info.matched .. "\"") or nil,
						hold = Taboo.durationFor(confidence),
					})
					if reaction and reaction.message then
						session.events:emit("tabooDeath", reaction)
					end
				elseif confidence ~= "high" then
					session.events:emit("tabooWarning", {
						confidence = confidence,
						message = "The words catch in your throat.",
					})
				end
			end,
		})
	end

	-- ------------------------------------------------------------------
	-- Live mode: react to the REAL character dying.
	--
	-- This is the part the copy-paste scripts do and a simulation does not:
	-- we listen to Humanoid.Died on your own character, capture the death
	-- position, and run the loop. Entirely client-side.
	-- ------------------------------------------------------------------
	local liveArmed = false
	function session.armLive()
		if liveArmed or not engine.anchor then return false end
		if not engine.anchor.available then return false, "no local character" end
		liveArmed = engine.anchor:watch({
			onDeath = function(cause, health)
				if engine.state ~= "idle" then return end
				local entry = engine.anchor.last
				local where = entry and string.format("%.0f, %.0f, %.0f", entry.x, entry.y, entry.z)
					or "unknown position"
				engine:die("died at " .. where, {
					kind = config.loop.inferDeathKind == false and "unknown" or nil,
					cause = "humanoid died (hp " .. tostring(math.floor(health or 0)) .. ")",
					hold = config.death.holdSeconds,
				})
			end,
			onRespawn = function()
				-- If the engine already rewound, the body is placed; otherwise
				-- leave the game's own respawn alone.
				if engine.state == "respawned" or engine.state == "rewinding" then
					engine.anchor:restore()
				end
			end,
			onHealth = function(health)
				if config.ability.lethalOnDeath and health <= 0 and engine.state == "idle" then
					session.events:emit("nearDeath", { health = health })
				end
			end,
		})
		if liveArmed then
			-- Now that we know there is a real client, listen to chat too.
			if session.chat then
				local okChat = pcall(function() return session.chat:arm() end)
				if okChat then
					session.events:emit("chatArmed", session.chat:stats())
				end
			end
			session.events:emit("liveArmed", { anchor = engine.anchor:describe() })
		end
		return liveArmed
	end

	function session.isLive()
		return liveArmed
	end

	function session.tick(dt)
		if not session.alive then return end
		engine:tick(dt)
		if session.vfx then pcall(function() session.vfx:tick(dt) end) end

		-- Some executors drop the Died signal; poll as a backstop.
		if liveArmed and engine.state == "idle" and engine.anchor and engine.anchor:poll() then
			engine:noteRapidDeath()
			engine:die("humanoid died (polled)", { cause = "polled death detection" })
		end
	end

	function session.die(cause, dieOpts)
		return engine:die(cause, dieOpts)
	end

	function session.status()
		return engine:status()
	end

	function session.persist()
		return vault.persist(engine, config)
	end

	function session.destroy()
		if not session.alive then return end
		session.alive = false
		pcall(vault.saveLedger, engine)
		pcall(function() engine:destroy() end)
		pcall(function() audio:destroy() end)
		pcall(function() if engine.anchor then engine.anchor:destroy() end end)
		pcall(function() if session.chat then session.chat:destroy() end end)
		pcall(function() if session.vfx then session.vfx:destroy() end end)
		bus:clear()
	end

	return session
end

return M
end

-- ======================================================================
-- src.state.taboo
-- ======================================================================
__RBD_MODULES["src.state.taboo"] = function(require)
--!optimize 2
-- src/state/taboo.lua
-- The taboo, as a real text classifier rather than a keyword grep.
--
-- Saying "return by death" is the obvious case. But Subaru's punishment is for
-- *trying to tell someone what happened* - and the words people actually use
-- are "I died and came back", "I keep dying", "we went back in time", "I can't
-- die". A substring match on three keywords catches almost none of that.
--
-- So this module scores a message two ways:
--
--   1. Vocabulary overlap: does it contain a death term AND a revival term?
--   2. Proximity: how many words apart are they? "I died and came back" is
--      intimate and certain; "death... anyway, restart the round" is a thread
--      of a thought, and the Witch hesitates.
--
-- The result is a confidence tier (high / medium / low) that the caller turns
-- into a reaction duration, exactly how the ability escalates in canon.
--
-- Pure Lua, no Roblox APIs: fully testable outside the game.
local M = {}

-- Death vocabulary. Roots, not inflections, because the proximity scorer is
-- looking for *words*, and one root covers a whole family.
M.DEATH_TERMS = {
	"death", "dead", "die", "died", "dies", "dying",
	"kill", "killed", "kills", "killing",
	"murder", "murdered", "murders", "slain", "slew", "slay",
	"perish", "perished", "perishes",
	"corpse", "corpses", "fatal", "fatality", "fatalities",
	"demise", "deceased", "lifeless", "breathless",
	"funeral", "grave", "graves", "tomb", "cemetery",
	"executed", "execution", "massacre", "slaughter", "slaughtered",
	"annihilated", "annihilation", "obliterated",
	"sacrificed", "sacrifice", "suicide", "tragedy", "tragic",
}

-- Metaphors for dying that people actually type.
M.DEATH_PHRASES = {
	"passed away", "pass away", "passes away", "passing away",
	"lost my life", "lose my life", "losing my life",
	"lost his life", "lost her life", "lost their life",
	"took my life", "take my life", "taking my life",
	"met my end", "meet my end", "meeting my end",
	"final breath", "last breath", "stopped breathing",
	"heart stopped", "heart stops", "no longer alive", "not alive anymore",
	"end up dead", "ended up dead", "wound up dead",
	"breathed my last", "breathe my last",
}

-- Revival vocabulary.
M.REVIVAL_TERMS = {
	"return", "returned", "returns", "returning",
	"revive", "revived", "revives", "revival", "reviving",
	"resurrect", "resurrected", "resurrection",
	"respawn", "respawned", "respawns", "respawning",
	"reborn", "rebirth", "reincarnated", "reincarnation",
	"rewind", "rewound", "rewinding", "rewinds",
	"reset", "resets", "resetting", "restart", "restarted", "restarting",
	"restore", "restored", "restoring", "regenerate", "regenerated",
	"revive", "undying", "immortal", "immortality", "unkillable",
	"relive", "relives", "reliving", "redo", "redo", "retry", "retried",
	"awaken", "awakened", "awakening", "resurrect",
}

-- Phrases that confess repetition on their own: dying "again", dying "keeps
-- happening". The repetition is the forbidden part, not the vocabulary.
M.REPEAT_PHRASES = {
	"keep dying", "keeps dying", "kept dying", "keeps dying", "dying again",
	"died again", "die again", "dies again", "already died", "already dead",
	"died before", "died already", "die over and over", "over and over",
	"again and again", "same thing again", "every time i die",
	"every time you die", "died so many times", "how many times",
	"each time i die", "every death", "another death",
}

M.REVIVAL_PHRASES = {
	"came back", "come back", "comes back", "coming back",
	"went back", "go back", "goes back", "going back",
	"woke up", "wake up", "wakes up", "waking up",
	"start over", "starts over", "started over", "starting over",
	"start again", "starts again", "started again",
	"do over", "does over", "did over", "try again", "tries again",
	"back to life", "brought back", "bring back", "brings back",
	"cheat death", "cheated death", "defy death", "defied death",
	"beat death", "beaten death", "defeat death", "defeated death",
	"escape death", "escaped death", "survive death", "survived death",
	"never die", "never dies", "never died", "cannot die", "can't die",
	"cant die", "won't die", "wont die", "not going to die",
	"second chance", "second life", "another life", "another chance",
	"extra life", "one more life", "still alive", "keep living",
	"live again", "alive again", "back again",
}

-- Explicit names of the ability. Always high confidence, no proximity needed.
M.KNOWN_PHRASES = {
	"return by death", "returned by death", "returns by death",
	"returning by death", "return by deth", "return by dead",
	"rbd",
}

M.MIN_LENGTH = 6
-- Words of separation that still count as "the same sentence".
M.HIGH_DISTANCE = 6
M.MEDIUM_DISTANCE = 12

local function normalize(text)
	local s = string.lower(tostring(text or ""))
	s = s:gsub("[^%a%d%s']", " ")
	s = s:gsub("'", "")
	s = s:gsub("%s+", " ")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

-- Whole-word membership test over the normalised string.
local function hasTerm(words, term)
	for i = 1, #words do
		if words[i] == term then return i end
	end
	return nil
end

local function hasPhrase(text, phrase)
	local start = 1
	while true do
		local s, e = text:find(phrase, start, true)
		if not s then return nil end
		-- Must sit on word boundaries, or "rbd" matches inside "absorbed".
		local before = s > 1 and text:sub(s - 1, s - 1) or " "
		local after = text:sub(e + 1, e + 1)
		local okBefore = before == "" or before:match("%s") ~= nil
		local okAfter = after == "" or after:match("%s") ~= nil
		if okBefore and okAfter then return s end
		start = s + 1
	end
end

local function split(text)
	local out = {}
	for word in text:gmatch("%S+") do out[#out + 1] = word end
	return out
end

-- Nearest index of any term/phrase, as a word position.
local function nearest(text, words, terms, phrases)
	local best = nil

	for i = 1, #terms do
		local at = hasTerm(words, terms[i])
		if at and (not best or at < best) then best = at end
	end

	for i = 1, #phrases do
		local byteAt = hasPhrase(text, phrases[i])
		if byteAt then
			-- Convert byte offset to a word index.
			local prefix = text:sub(1, byteAt - 1)
			local count = 0
			for _ in prefix:gmatch("%S+") do count = count + 1 end
			local idx = count + 1
			if not best or idx < best then best = idx end
		end
	end

	return best
end

-- Classify a raw chat line.
-- Returns: triggered(bool), confidence("high"|"medium"|"low"|nil), info(table)
function M.classify(rawText)
	local info = {
		text = rawText,
		confidence = nil,
		distance = nil,
		deathAt = nil,
		revivalAt = nil,
		matched = nil,
	}

	local text = normalize(rawText)
	if #text < M.MIN_LENGTH then
		return false, nil, info
	end

	for i = 1, #M.KNOWN_PHRASES do
		if hasPhrase(text, M.KNOWN_PHRASES[i]) then
			info.confidence = "high"
			info.matched = M.KNOWN_PHRASES[i]
			info.deathAt, info.revivalAt = 1, 1
			return true, "high", info
		end
	end

	local words = split(text)
	local deathAt = nearest(text, words, M.DEATH_TERMS, M.DEATH_PHRASES)
	if not deathAt then
		return false, nil, info
	end

	-- Confessing that it has happened *more than once* is enough on its own.
	for i = 1, #M.REPEAT_PHRASES do
		if hasPhrase(text, M.REPEAT_PHRASES[i]) then
			info.confidence = "high"
			info.matched = M.REPEAT_PHRASES[i]
			info.deathAt = deathAt
			info.revivalAt = deathAt
			info.distance = 0
			return true, "high", info
		end
	end

	local revivalAt = nearest(text, words, M.REVIVAL_TERMS, M.REVIVAL_PHRASES)
	if not revivalAt then
		return false, nil, info
	end

	local distance = math.abs(deathAt - revivalAt)
	info.distance = distance
	info.deathAt = deathAt
	info.revivalAt = revivalAt

	local confidence
	if distance <= M.HIGH_DISTANCE then
		confidence = "high"
	elseif distance <= M.MEDIUM_DISTANCE then
		confidence = "medium"
	else
		confidence = "low"
	end

	info.confidence = confidence
	return true, confidence, info
end

-- Cut the message where the forbidden thought begins. What survives is the
-- part that was safe to say - which is what everyone hears, and why nobody
-- ever understands him.
function M.censor(rawText)
	local text = tostring(rawText or "")

	-- Only censor what would actually offend. An innocent message must come
	-- back byte-for-byte: this function is wired into chat rendering.
	local triggered = M.classify(text)
	if not triggered then return text end

	local normalized = normalize(text)
	if #normalized < M.MIN_LENGTH then return text end

	local words = split(normalized)
	local deathAt = nearest(normalized, words, M.DEATH_TERMS, M.DEATH_PHRASES)
	local revivalAt = nearest(normalized, words, M.REVIVAL_TERMS, M.REVIVAL_PHRASES)

	local cutWord
	if deathAt and revivalAt then
		cutWord = math.min(deathAt, revivalAt)
	elseif deathAt then
		cutWord = deathAt
	elseif revivalAt then
		cutWord = revivalAt
	end

	-- Repeat phrasing has no revival word; cut at the death term.
	if not cutWord and deathAt then cutWord = deathAt end

	if not cutWord then
		return "\226\128\148" -- em dash: nothing survives
	end

	-- Keep the words before the cut, preserving original casing where possible.
	local kept, count = {}, 0
	for word in text:gmatch("%S+") do
		count = count + 1
		if count >= cutWord then break end
		kept[#kept + 1] = word
	end

	local before = table.concat(kept, " ")
	if before == "" then return "\226\128\148" end
	return before .. "\226\128\148"
end

-- Convenience: is this message a confession (mentions the ability by name)?
function M.isConfession(rawText)
	local text = normalize(rawText)
	for i = 1, #M.KNOWN_PHRASES do
		if hasPhrase(text, M.KNOWN_PHRASES[i]) then return true end
	end
	return false
end

-- How long the Witch's grip lasts for a given tier. Canon: the more clearly
-- you were about to explain yourself, the harder it hits.
M.DURATIONS = {
	high = 3.0,
	medium = 2.5,
	low = 2.0,
}

function M.durationFor(confidence)
	return M.DURATIONS[confidence] or M.DURATIONS.low
end

return M
end

-- ======================================================================
-- src.storage.fs
-- ======================================================================
__RBD_MODULES["src.storage.fs"] = function(require)
--!optimize 2
-- src/storage/fs.lua
-- Thin, defensive wrapper over the executor filesystem (writefile / readfile /
-- isfile / makefolder / listfiles). Everything degrades to an in-memory store so
-- the engine is fully testable off-Roblox and in plain Studio.
local M = {}

local function lookupGlobal(name, env)
	if type(env) == "table" and env[name] ~= nil then return env[name] end
	local v = rawget(_G, name)
	if v ~= nil then return v end
	if type(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and type(g) == "table" and g[name] ~= nil then
			return g[name]
		end
	end
	return nil
end

function M.detect(env)
	local fns = {
		writefile = lookupGlobal("writefile", env),
		readfile = lookupGlobal("readfile", env),
		isfile = lookupGlobal("isfile", env),
		makefolder = lookupGlobal("makefolder", env),
		isfolder = lookupGlobal("isfolder", env),
		listfiles = lookupGlobal("listfiles", env),
	}
	fns.available = type(fns.writefile) == "function" and type(fns.readfile) == "function"
	return fns
end

function M.create(opts)
	opts = opts or {}
	local env = opts.env
	local memory = opts.memory or {}
	local root = (opts.root or ""):gsub("/+$", "")
	local fns = M.detect(env)
	local readOnly = opts.readOnly == true

	local backend = "memory"
	if opts.useLuaIO and type(io) == "table" and type(io.open) == "function" then
		backend = "lua_io"
	elseif fns.available and not readOnly then
		backend = "executor"
	elseif fns.available then
		backend = "executor_ro"
	end

	local fs = {
		backend = backend,
		supported = backend ~= "memory",
		root = root,
	}

	local function resolve(path)
		if root == "" then return path end
		return root .. "/" .. path:gsub("^/+", "")
	end

	function fs.ensureDir(dir)
		if backend ~= "executor" and backend ~= "executor_ro" then return true end
		if type(fns.makefolder) ~= "function" then return false end
		local full = resolve(dir)
		local acc = {}
		for part in full:gmatch("[^/]+") do
			acc[#acc + 1] = part
			local current = table.concat(acc, "/")
			local exists = false
			if type(fns.isfolder) == "function" then
				local ok, res = pcall(fns.isfolder, current)
				exists = ok and res == true
			end
			if not exists then pcall(fns.makefolder, current) end
		end
		return true
	end

	function fs.write(name, content)
		local path = resolve(name)
		if backend == "executor" then
			local parent = name:match("^(.+)/[^/]+$")
			if parent then fs.ensureDir(parent) end
			local ok, err = pcall(fns.writefile, path, content)
			return ok, err
		elseif backend == "lua_io" then
			local parent = path:match("^(.+)/[^/]+$")
			if parent then
				os.execute((package.config:sub(1, 1) == "\\" and "if not exist " or "mkdir -p ")
					.. (package.config:sub(1, 1) == "\\" and parent:gsub("/", "\\") or "'" .. parent .. "'")
					.. (package.config:sub(1, 1) == "\\" and "" or " 2>/dev/null"))
			end
			local fh, err = io.open(path, "wb")
			if not fh then return false, err end
			fh:write(content)
			fh:close()
			return true
		end
		memory[path] = content
		return true
	end

	function fs.read(name)
		local path = resolve(name)
		if backend == "executor" or backend == "executor_ro" then
			if type(fns.isfile) == "function" then
				local ok, exists = pcall(fns.isfile, path)
				if not ok or exists ~= true then return nil end
			end
			local ok, body = pcall(fns.readfile, path)
			if ok and type(body) == "string" then return body end
			return nil
		elseif backend == "lua_io" then
			local fh = io.open(path, "rb")
			if not fh then return nil end
			local body = fh:read("*a")
			fh:close()
			return body
		end
		return memory[path]
	end

	-- First `count` bytes of a file. Uses readfile() when that is all the
	-- executor offers (some lack dedicated ranged reads).
	function fs.readHead(name, count)
		count = count or 16
		local body = fs.read(name)
		if type(body) ~= "string" then return nil end
		return body:sub(1, count)
	end

	function fs.size(name)
		local st = lookupGlobal("getfilesize", env)
		if type(st) == "function" then
			local ok, n = pcall(st, resolve(name))
			if ok and type(n) == "number" then return n end
		end
		local body = fs.read(name)
		return type(body) == "string" and #body or 0
	end

	function fs.exists(name)
		local path = resolve(name)
		if backend == "executor" or backend == "executor_ro" then
			if type(fns.isfile) ~= "function" then
				return fs.read(name) ~= nil
			end
			local ok, res = pcall(fns.isfile, path)
			return ok and res == true
		elseif backend == "lua_io" then
			local fh = io.open(path, "rb")
			if fh then fh:close(); return true end
			return false
		end
		return memory[path] ~= nil
	end

	function fs.remove(name)
		local path = resolve(name)
		if backend == "executor" then
			local delfile = lookupGlobal("delfile", env)
			if type(delfile) == "function" then
				pcall(delfile, path)
				return true
			end
		end
		if memory[path] ~= nil then
			memory[path] = nil
			return true
		end
		return false
	end

	function fs.list(dir)
		local out = {}
		-- Executor filesystem first when available.
		if (backend == "executor" or backend == "executor_ro")
			and type(fns.listfiles) == "function" then
			local ok, files = pcall(fns.listfiles, resolve(dir or ""))
			if ok and type(files) == "table" then
				for i = 1, #files do out[#out + 1] = files[i] end
			end
		end
		-- Merge anything living in the in-memory index (tests, no-FS hosts).
		local prefix = resolve(dir or "")
		for path in pairs(memory) do
			if prefix == "" or path:sub(1, #prefix) == prefix then
				local dup = false
				for i = 1, #out do
					if out[i] == path then dup = true break end
				end
				if not dup then out[#out + 1] = path end
			end
		end
		table.sort(out)
		return out
	end

	function fs.memoryDump()
		local copy = {}
		for k, v in pairs(memory) do copy[k] = v end
		return copy
	end

	return fs
end

return M
end

-- ======================================================================
-- src.storage.vault
-- ======================================================================
__RBD_MODULES["src.storage.vault"] = function(require)
--!optimize 2
-- src/storage/vault.lua
-- Persistence for settings and the memory ledger.
--
-- Files written (inside the executor working directory):
--   RETURN_BY_DEATH/settings.json   preferences
--   RETURN_BY_DEATH/ledger.json     deaths across sessions
--
-- Storage is optional: without an executor filesystem everything lives in
-- memory for the session. Nothing here is server-side; no DataStores.
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Util = require("src.core.util")

local M = {}

-- Deliberately weak obfuscation, not security: it stops casual editing of the
-- ledger, and the XOR stream is fully deterministic so it round-trips.
local function xorStream(data, key)
	local klen = #key
	local out = {}
	for i = 1, #data do
		local k = string.byte(key, ((i - 1) % klen) + 1)
		out[i] = string.char(Bit.bxor(string.byte(data, i), k))
	end
	return table.concat(out)
end

function M.create(opts)
	opts = opts or {}
	local Fs = require("src.storage.fs")
	local fs = opts.fs or Fs.create({ env = opts.env, root = opts.folder, useLuaIO = opts.useLuaIO })
	local settingsFile = opts.settingsFile or "settings.json"
	local ledgerFile = opts.ledgerFile or "ledger.json"
	local key = opts.secret or "return-by-death-v1"
	local settings = {}
	local loaded = false

	local vault = {
		fs = fs,
		backend = fs.backend,
	}

	function vault.load()
		local body = fs.read(settingsFile)
		if body and body ~= "" then
			local data = Json.decode(body)
			if type(data) == "table" then
				settings = data
			end
		end
		loaded = true
		return settings
	end

	function vault.save()
		local ok, err = fs.write(settingsFile, Json.encode(settings))
		return ok, err
	end

	function vault.getSetting(name, default)
		if not loaded then vault.load() end
		local v = settings[name]
		if v == nil then return default end
		return v
	end

	function vault.setSetting(name, value)
		settings[name] = value
		return vault.save()
	end

	function vault.all()
		return settings
	end

	function vault.replace(next)
		settings = next or {}
		return vault.save()
	end

	-- Ledger persistence -----------------------------------------------------
	-- Accepts an engine (uses .ledger) or a ledger directly.
	local function asLedger(target)
		if type(target) ~= "table" then return nil end
		-- An engine exposes .ledger; a ledger has .entries + :toJSON.
		if type(target.ledger) == "table" and type(target.ledger.entries) == "table" then
			return target.ledger
		end
		if type(target.entries) == "table" and type(target.toJSON) == "function" then
			return target
		end
		return nil
	end

	-- Callable either way: vault.saveLedger(engine) or vault:saveLedger(engine).
	-- With a colon call the first param is the vault, so shift one slot.
	function vault.saveLedger(target, arg2)
		local obfuscate = arg2
		if target == vault then
			target = arg2
			obfuscate = nil
		end
		local ledger = asLedger(target)
		if not ledger then return false, "saveLedger expects an engine or a ledger" end
		local body = ledger:toJSON()
		if obfuscate ~= false then
			body = "RBD1:" .. xorStream(body, key)
		end
		return fs.write(ledgerFile, body)
	end

	function vault.loadLedger(target, arg2)
		if target == vault then target = arg2 end
		local ledger = asLedger(target)
		if not ledger then return false, "loadLedger expects a ledger" end
		local body = fs.read(ledgerFile)
		if not body or body == "" then return false, "no ledger file" end
		if body:sub(1, 5) == "RBD1:" then
			body = xorStream(body:sub(6), key)
		end
		ledger:fromJSON(body)
		return true
	end

	function vault.deleteLedger()
		return fs.remove(ledgerFile)
	end

	function vault.paths()
		return {
			folder = opts.folder or "",
			settings = settingsFile,
			ledger = ledgerFile,
			backend = fs.backend,
		}
	end

	-- Convenience: persist a whole engine session (settings + ledger).
	function vault.persist(engine, config)
		local ok1 = vault.save()
		local ok2 = engine and vault.saveLedger(engine.ledger) or false
		_ = config
		return ok1, ok2
	end

	vault.load()
	return vault
end

return M
end

-- ======================================================================
-- src.ui.app
-- ======================================================================
__RBD_MODULES["src.ui.app"] = function(require)
--!optimize 2
-- src/ui/app.lua
-- The on-screen workbench: window, HUD, death vignette, Ctrl+K palette, and the
-- tick loop that drives the ability. Mounting is best-effort - if there is no
-- GUI container (headless executor, Studio without a PlayerGui, tests) the app
-- reports that and the SDK keeps running as a console-only client.
local Win = require("ui-lib.window")
local Widgets = require("src.ui.widgets")
local Hud = require("src.ui.hud")
local PaletteUI = require("src.ui.palette")
local Deaths = require("src.config.deaths")
local Cues = require("src.audio.cues")
local Mods = require("mods.registry")
local Util = require("src.core.util")

local M = {}

local function spawn(fn)
	if type(task) == "table" and type(task.spawn) == "function" then
		return task.spawn(fn)
	end
	return fn()
end

local function wait(seconds)
	if type(task) == "table" and type(task.wait) == "function" then
		return task.wait(seconds)
	end
	return seconds
end

function M.mount(session, opts)
	opts = opts or {}
	local theme = Mods.getTheme((session.config.ui and session.config.ui.theme) or "witch_red")
	local app = { session = session, theme = theme }
	local conns = {}
	local function track(conn)
		if conn then conns[#conns + 1] = conn end
		return conn
	end

	-- ---------------------------------------------------------------- window
	local win, err = Win.createWindow({
		title = "Return by Death",
		width = 660,
		height = 470,
		x = session.config.ui.position.x,
		y = session.config.ui.position.y,
		theme = theme,
		name = "RBD_Workbench",
	})
	if not win then
		return nil, err or "GUI unavailable"
	end
	app.window = win

	local UIS = nil
	pcall(function() UIS = game:GetService("UserInputService") end)

	-- ------------------------------------------------------------------- hud
	local hud = Hud.create(win.body, session, { theme = theme })
	app.hud = hud

	-- -------------------------------------------------------------- vignette
	local vignette = nil
	if session.config.ui.deathVignette then
		vignette = Widgets.createVignette(win.body, theme)
	end
	app.vignette = vignette

	-- ------------------------------------------------------------- main body
	local panel = Widgets.frame(win.body, {
		Size = UDim2.new(0, 320, 1, -24),
		Position = UDim2.new(0, 16, 0, 12),
		BackgroundColor3 = Win.color3(theme.panel),
		BackgroundTransparency = 0.25,
	})
	Widgets.make("UICorner", { CornerRadius = UDim.new(0, 6) }, panel)

	Widgets.label(panel, "THE ABILITY", {
		Position = UDim2.new(0, 12, 0, 10),
		Size = UDim2.new(1, -24, 0, 14),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = Win.color3(theme.accent),
	})
	Widgets.label(panel,
		"Die, and return to your last save point.\nNobody else remembers. You cannot say it out loud.",
		{
			Position = UDim2.new(0, 12, 0, 28),
			Size = UDim2.new(1, -24, 0, 34),
			TextSize = 11,
			TextWrapped = true,
			TextColor3 = Win.color3(theme.textDim),
		})

	local dieRow = Widgets.frame(panel, {
		Position = UDim2.new(0, 12, 0, 70),
		Size = UDim2.new(1, -24, 0, 30),
		BackgroundTransparency = 1,
	})

	local dieKinds = { "fall", "blade", "crush", "fire", "beasts", "taboo" }
	local dieButtons = {}
	for i = 1, #dieKinds do
		local kind = dieKinds[i]
		local def = Deaths.get(kind)
		local btn = Widgets.button(dieRow, def.label, {
			Size = UDim2.new(0, 96, 0, 26),
			Position = UDim2.new(0, ((i - 1) % 3) * 100, 0, math.floor((i - 1) / 3) * 30),
			BackgroundColor3 = Win.color3(theme.panelAlt),
			TextSize = 11,
		})
		btn.MouseButton1Click:Connect(function()
			session.die(nil, { kind = kind, cause = "chosen from workbench" })
		end)
		dieButtons[i] = btn
	end
	dieRow.Size = UDim2.new(1, -24, 0, 62)

	local ledgerTitle = Widgets.label(panel, "MEMORY LEDGER", {
		Position = UDim2.new(0, 12, 0, 138),
		Size = UDim2.new(1, -24, 0, 14),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = Win.color3(theme.accent),
	})
	_ = ledgerTitle

	local ledgerList = Widgets.scrollingList(panel, {
		Position = UDim2.new(0, 12, 0, 156),
		Size = UDim2.new(1, -24, 1, -170),
	})
	Widgets.make("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, ledgerList)

	local ledgerRows = {}
	local function refreshLedger()
		for i = 1, #ledgerRows do
			pcall(function() ledgerRows[i]:Destroy() end)
		end
		ledgerRows = {}
		local rows = session.engine.ledger:recent(40)
		for i = #rows, 1, -1 do
			local row = rows[i]
			local label = Widgets.label(ledgerList, session.engine.ledger:tell(row), {
				Size = UDim2.new(1, -8, 0, 16),
				LayoutOrder = (#rows - i) + 1,
				TextSize = 11,
				TextColor3 = Win.color3(row.repeatOf and theme.warning or theme.textDim),
			})
			ledgerRows[#ledgerRows + 1] = label
		end
		ledgerList.CanvasSize = UDim2.new(0, 0, 0, #rows * 18)
	end
	app.refreshLedger = refreshLedger

	-- --------------------------------------------------------------- palette
	local commands = {}
	local function addCommand(cmd) commands[#commands + 1] = cmd end

	local function rebuildCommands()
		commands = {}
		addCommand({
			id = "toggle-ui", label = "Toggle Workbench", category = "View",
			keywords = "window show hide gui",
			run = function() return win.toggle() end,
		})
		addCommand({
			id = "toggle-hud", label = "Toggle HUD", category = "View",
			keywords = "hud overlay status",
			run = function() return hud.setVisible(not hud.visible) end,
		})
		addCommand({
			id = "save-checkpoint", label = "Create Save Point (checkpoint)", category = "Loop",
			keywords = "save checkpoint set",
			run = function()
				local cp = session.engine:createCheckpoint({ label = "Manual save" })
				return cp and cp.label
			end,
		})
		addCommand({
			id = "reset-loop", label = "Reset Everything (clear memory)", category = "Loop",
			keywords = "reset wipe clear new game",
			run = function()
				session.engine:reset({ clearLedger = true })
				refreshLedger()
				return "reset"
			end,
		})
		addCommand({
			id = "speak-taboo", label = "Say \"Return by Death\" (taboo)", category = "Ability",
			keywords = "taboo speak witch heart crush",
			run = function()
				local ability = session.ability
				if not ability then return nil end
				local res = ability.speak("return by death")
				if res.triggered then
					session.die(nil, { kind = "taboo", cause = "spoke the taboo" })
				end
				return res.message
			end,
		})
		addCommand({
			id = "mute-sound", label = "Mute / Unmute Sound", category = "Audio",
			keywords = "mute audio sfx music",
			run = function()
				return session.audio.setMuted(not session.audio.muted)
			end,
		})
		addCommand({
			id = "rebuild-audio", label = "Rebuild Generated Sound Cache", category = "Audio",
			keywords = "audio cache regenerate writefile getcustomasset",
			run = function()
				session.audio.cache.clear()
				session.audio.warm(function() end)
				return "rebuilding"
			end,
		})
		addCommand({
			id = "audio-sources", label = "Show Audio Sources (user file / synth)", category = "Audio",
			keywords = "audio source mp3 ogg import where from which",
			run = function()
				local report = session.audio.sources()
				print("[RBD] audio source report - import folder: " .. tostring(report.importDir))
				for _, row in ipairs(report.rows) do
					print(string.format("  %-16s %-9s %s%s",
						row.cue, row.origin,
						tostring(row.detail or ""),
						row.failed and "  [FAILED -> synth]" or ""))
				end
				if #report.rejected > 0 then
					print("[RBD] rejected files:")
					for _, e in ipairs(report.rejected) do
						print(string.format("  %-28s %s", e.file, tostring(e.reason)))
					end
				end
				if #report.unmatched > 0 then
					print("[RBD] unrecognised filenames (rename to a cue id):")
					for _, e in ipairs(report.unmatched) do
						print("  " .. e.file)
					end
				end
				return report
			end,
		})
		addCommand({
			id = "audio-rescan", label = "Rescan Import Folder for My Audio", category = "Audio",
			keywords = "rescan refresh import reload mp3 my audio",
			run = function()
				local scan = session.audio.refreshSources()
				local count = 0
				for _ in pairs(scan.map) do count = count + 1 end
				session.audio.warm(function() end)
				return string.format("%d user file(s) matched", count)
			end,
		})
		addCommand({
			id = "audio-preflight", label = "Preflight-Play Every Audio Cue", category = "Audio",
			keywords = "preflight verify test audio check load",
			run = function()
				local report = session.audio.sources()
				for _, row in ipairs(report.rows) do
					session.audio.preflight(row.cue)
				end
				return "preflighting " .. #report.rows .. " cues"
			end,
		})
		addCommand({
			id = "audio-open-folder", label = "Show Import Folder Path", category = "Audio",
			keywords = "folder path where put mp3 drop",
			run = function()
				local dir = session.audio.cache.importDir
				print("[RBD] drop audio files in: " .. tostring(dir))
				print("[RBD] recognised names: call_of_the_witch.mp3, return_by_death.ogg,")
				print("[RBD]                   heart_crush.flac, death_sting.mp3, 1.mp3 .. 13.mp3")
				return dir
			end,
		})
		addCommand({
			id = "play-sting", label = "Play Return by Death Sting", category = "Audio",
			keywords = "sound test play cue sting",
			run = function() return session.audio.play("return_by_death") ~= nil end,
		})
		addCommand({
			id = "export-ledger", label = "Export Ledger JSON (writefile)", category = "Data",
			keywords = "export save json ledger",
			run = function()
				return session.vault:saveLedger(session.engine.ledger) and "exported" or "failed"
			end,
		})
		addCommand({
			id = "persist", label = "Save Settings + Ledger (writefile)", category = "Data",
			keywords = "persist save settings vault",
			run = function() return session.persist() end,
		})
		addCommand({
			id = "stats", label = "Show Loop Statistics", category = "Debug",
			keywords = "stats analytics counts",
			run = function()
				local s = session.engine.ledger:stats()
				print(string.format(
					"[RBD] %d deaths over %d loops. worst: %dx in loop %d. %s",
					s.deaths, s.iterations, s.deadliestIterationCount,
					s.deadliestIteration, Util.formatCounts(s.byType, 4)
				))
				return s
			end,
		})
		addCommand({
			id = "bundled-recording", label = "Show Bundled Recording Status", category = "Audio",
			keywords = "recording mp3 fetch bundled download import call of the witch",
			run = function()
				local loader = session.audio and session.audio.cache
				if not loader or not loader.bundled then return "Audio cache unavailable." end
				local info = loader.bundled()
				if info.ok then
					print(string.format(
						"[RBD] recording %s -> %s (%d bytes)%s",
						info.cue, tostring(info.path), info.bytes or 0,
						info.existing and " (already on disk)" or " (downloaded just now)"
					))
				else
					print("[RBD] recording not fetched: " .. tostring(info.reason))
					print("[RBD] drop an mp3 at " .. tostring(session.config.audio.importDirs and
						session.config.audio.importDirs[1] or "return-by-death/audio/import"))
				end
				return info
			end,
		})

		addCommand({
			id = "refetch-recording", label = "Re-download the Bundled Recording", category = "Audio",
			keywords = "fetch redownload recording mp3 refresh",
			run = function()
				local loader = session.audio and session.audio.cache
				if not loader or not loader.refetchBundled then return "Audio cache unavailable." end
				local info = loader.refetchBundled()
				loader.refreshSources()
				print("[RBD] refetch: " .. (info.ok and "ok" or tostring(info.reason)))
				return info
			end,
		})

		addCommand({
			id = "save-points", label = "Show Save Points (autosave history)", category = "Loop",
			keywords = "autosave checkpoint history save position",
			run = function()
				local autosave = session.engine.autosave
				if not autosave then return "Autosave is disabled." end
				local index, total = autosave:info()
				local lines = { "[RBD] " .. autosave:describe() }
				for i = 1, total do
					local pos = autosave.history[i]
					local marker = i == index and " <- current" or ""
					lines[#lines + 1] = string.format(
						"  %d. (%.1f, %.1f, %.1f)%s", i,
						pos.x or 0, pos.y or 0, pos.z or 0, marker
					)
				end
				print(table.concat(lines, "\n"))
				return lines
			end,
		})

		addCommand({
			id = "rollback-save", label = "Step Back One Save Point", category = "Loop",
			keywords = "rollback rewind save point escape death loop",
			run = function()
				local autosave = session.engine.autosave
				if not autosave then return false end
				local ok = autosave:rollback(1)
				if ok then
					print("[RBD] stepped back to save point " .. autosave:label())
				else
					print("[RBD] already at the earliest save point.")
				end
				return ok
			end,
		})

		addCommand({
			id = "witch-grip", label = "Trigger the Witch's Grip (screen effect)", category = "View",
			keywords = "vfx blur effect warp screen witch",
			run = function()
				if not session.vfx then return "VFX is disabled." end
				session.vfx:warp({})
				return session.vfx:describe()
			end,
		})

		addCommand({
			id = "chat-stats", label = "Show Taboo / Chat Statistics", category = "Ability",
			keywords = "taboo chat censor blocked messages",
			run = function()
				local stats = session.chat and session.chat:stats() or nil
				if not stats then return "The chat hook is disabled." end
				print(string.format(
					"[RBD] chat: %d seen, %d blocked, %d skipped, hook %s (%s)",
					stats.seen, stats.blocked, stats.skipped,
					tostring(stats.armed), tostring(stats.mode)
				))
				return stats
			end,
		})

		for _, id in ipairs(Cues.CUES) do
			addCommand({
				id = "play-cue-" .. id, label = "Play cue: " .. id, category = "Audio",
				keywords = "sound cue " .. id,
				run = function() return session.audio.play(id, { force = true }) ~= nil end,
			})
		end
		for _, themeEntry in ipairs(Mods.listThemes()) do
			addCommand({
				id = "theme-" .. themeEntry.id, label = "Theme: " .. themeEntry.name, category = "Theme",
				keywords = "theme colour color " .. themeEntry.id,
				run = function()
					app.setTheme(themeEntry.id)
					return themeEntry.id
				end,
			})
		end
		for _, preset in ipairs(Mods.listPresets()) do
			addCommand({
				id = "preset-" .. preset.id, label = "Preset: " .. preset.name, category = "Preset",
				keywords = "preset difficulty " .. preset.id,
				run = function() return app.setPreset(preset.id) end,
			})
		end
		return commands
	end

	rebuildCommands()

	local palette = PaletteUI.create(win.body, {
		theme = theme,
		getCommands = function() return commands end,
		onRun = function(cmd)
			session.events:emit("commandRun", { id = cmd.id })
			return cmd.run and cmd.run()
		end,
	})
	app.palette = palette

	if UIS then
		track(UIS.InputBegan:Connect(function(input, processed)
			if processed then return end
			local key = input.KeyCode
			if key == Enum.KeyCode.K
				and (UIS.IsKeyDown(Enum.KeyCode.LeftControl) or UIS.IsKeyDown(Enum.KeyCode.RightControl)) then
				palette.toggle()
			elseif key == Enum.KeyCode.Escape and palette.open then
				palette.hide()
			elseif key == Enum.KeyCode.F2 then
				hud.setVisible(not hud.visible)
			end
		end))
	end

	-- -------------------------------------------------------------- reactions
	session.events:on("died", function(payload)
		if vignette then
			vignette.pulse(0.55 + (payload.severity or 0.5) * 0.4)
		end
		refreshLedger()
	end)
	session.events:on("respawned", function()
		if vignette then vignette.setIntensity(0) end
		refreshLedger()
	end)
	session.events:on("breakdown", function()
		if vignette then vignette.pulse(0.9) end
	end)
	session.events:on("reset", function() refreshLedger() end)

	-- ------------------------------------------------------------------ tick
	function app.setTheme(id)
		local nextTheme = Mods.getTheme(id)
		theme = nextTheme
		app.theme = theme
		win.setTheme(theme)
		hud.setTheme(theme)
		session.config.ui.theme = theme.id
		return theme.id
	end

	function app.setPreset(id)
		local preset = Mods.getPreset(id)
		for scope, values in pairs(preset.patch or {}) do
			if session.config[scope] then
				for key, value in pairs(values) do
					session.config[scope][key] = value
				end
			end
		end
		return preset.id
	end

	function app.tick(dt)
		session.tick(dt)
		hud.render()
	end

	app.running = true
	function app.startLoop()
		spawn(function()
			local last = 0
			while app.running do
				local now = Util.now()
				local dt = math.min(now - last, 0.25)
				last = now
				if dt < 0 then dt = 0 end
				pcall(app.tick, dt)
				wait(0.05)
			end
		end)
	end

	function app.unload()
		app.running = false
		for i = 1, #conns do pcall(function() conns[i]:Disconnect() end) end
		conns = {}
		pcall(function() palette.destroy() end)
		pcall(function() hud.destroy() end)
		pcall(function() if vignette then vignette.destroy() end end)
		pcall(function() win.destroy() end)
	end

	refreshLedger()
	app.startLoop()
	return app
end

return M
end

-- ======================================================================
-- src.ui.hud
-- ======================================================================
__RBD_MODULES["src.ui.hud"] = function(require)
--!optimize 2
-- src/ui/hud.lua
-- Always-on status HUD: loop counter, will bar, trauma readout, last death.
--
-- The HUD is the emotional core of the feature - it is the only thing that
-- admits how many times this has happened. It also never lies about state.
local Widgets = require("src.ui.widgets")
local Win = require("ui-lib.window")
local Util = require("src.core.util")

local M = {}

local function color(theme, key, fallback)
	local rgb = (theme and theme[key]) or fallback
	return Win.color3(rgb)
end

function M.create(parent, session, opts)
	opts = opts or {}
	local theme = opts.theme or {}
	local hud = {
		parent = parent,
		session = session,
		theme = theme,
		visible = true,
	}

	if not Widgets.supported() then
		-- Headless / test mode: keep the same API, do nothing visual.
		hud.render = function() return session.engine:hud() end
		hud.setVisible = function(v) hud.visible = v ~= false; return hud.visible end
		hud.destroy = function() end
		return hud
	end

	local panel = Widgets.frame(parent, {
		Name = "RBD_HUD",
		Size = UDim2.new(0, 268, 0, 148),
		Position = UDim2.new(1, -288, 0, 24),
		Size = UDim2.new(0, 268, 0, 176),
		BackgroundColor3 = color(theme, "windowBg", { 14, 10, 16 }),
		BackgroundTransparency = 0.12,
	})
	Widgets.make("UIStroke", {
		Color = color(theme, "border", { 58, 34, 44 }),
		Thickness = 1,
	}, panel)
	Widgets.make("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)

	local stamp = Widgets.label(panel, "Loop 1 · 00:00.0", {
		Position = UDim2.new(0, 12, 0, 10),
		Size = UDim2.new(1, -24, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = color(theme, "accent", { 196, 32, 58 }),
	})

	local placeLabel = Widgets.label(panel, session.engine.world.place, {
		Position = UDim2.new(0, 12, 0, 26),
		Size = UDim2.new(1, -24, 0, 14),
		TextSize = 11,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})

	Widgets.label(panel, "WILL", {
		Position = UDim2.new(0, 12, 0, 46),
		Size = UDim2.new(0, 40, 0, 12),
		TextSize = 10,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})
	local willText = Widgets.label(panel, "100", {
		Position = UDim2.new(1, -52, 0, 46),
		Size = UDim2.new(0, 40, 0, 12),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = color(theme, "text", { 232, 222, 226 }),
	})
	local _, willFill = Widgets.bar(panel, {
		Name = "WillBar",
		Position = UDim2.new(0, 12, 0, 60),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = color(theme, "panelAlt", { 30, 22, 33 }),
	})
	if willFill then willFill.BackgroundColor3 = color(theme, "danger", { 226, 58, 74 }) end

	Widgets.label(panel, "TRAUMA", {
		Position = UDim2.new(0, 12, 0, 72),
		Size = UDim2.new(0, 60, 0, 12),
		TextSize = 10,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})
	local traumaText = Widgets.label(panel, "0.00", {
		Position = UDim2.new(1, -52, 0, 72),
		Size = UDim2.new(0, 40, 0, 12),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = color(theme, "text", { 232, 222, 226 }),
	})
	local _, traumaFill = Widgets.bar(panel, {
		Name = "TraumaBar",
		Position = UDim2.new(0, 12, 0, 86),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = color(theme, "panelAlt", { 30, 22, 33 }),
	})
	if traumaFill then traumaFill.BackgroundColor3 = color(theme, "accent", { 196, 32, 58 }) end

	local deaths = Widgets.label(panel, "0 deaths remembered", {
		Position = UDim2.new(0, 12, 0, 100),
		Size = UDim2.new(1, -24, 0, 14),
		TextSize = 11,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})

	-- The save point counter. It ticks down on its own, which is the whole
	-- point: you do not control it.
	local savePoint = Widgets.label(panel, "Save 30s · 1/1", {
		Position = UDim2.new(0, 12, 0, 132),
		Size = UDim2.new(1, -24, 0, 14),
		TextSize = 10,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})

	local last = Widgets.label(panel, "", {
		Position = UDim2.new(0, 12, 0, 146),
		Size = UDim2.new(1, -24, 0, 22),
		TextSize = 10,
		TextWrapped = true,
		TextColor3 = color(theme, "accent", { 196, 32, 58 }),
	})

	hud.panel = panel
	hud.willFill = willFill
	hud.traumaFill = traumaFill

	function hud.render()
		local status = session.status()
		stamp.Text = session.engine.clock:stamp()
		placeLabel.Text = status.place
		willText.Text = string.format("%.0f", status.will)
		traumaText.Text = string.format("%.2f", status.trauma)
		if willFill then
			willFill.Size = UDim2.new(math.clamp and math.clamp(status.will / 100, 0, 1)
				or math.max(0, math.min(status.will / 100, 1)), 0, 1, 0)
			local warn = status.will <= 25
			willFill.BackgroundColor3 = warn
				and color(theme, "warning", { 214, 158, 62 })
				or color(theme, "danger", { 226, 58, 74 })
		end
		if traumaFill then
			local ratio = math.max(0, math.min(status.trauma / 10, 1))
			traumaFill.Size = UDim2.new(ratio, 0, 1, 0)
		end
		deaths.Text = string.format("%d deaths remembered", status.deaths)
		if savePoint then
			local autosave = session.engine.autosave
			local seconds = autosave and math.max(0, math.floor(autosave.countdown)) or 30
			savePoint.Text = string.format(
				"Save %ds \194\183 %s%s",
				seconds,
				tostring(status.savePoint or "0/0"),
				(status.rapidDeaths or 0) > 0 and ("  \226\154\160 rapid x" .. tostring(status.rapidDeaths)) or ""
			)
			-- Turn red while deaths are coming too fast to survive.
			savePoint.TextColor3 = (status.rapidDeaths or 0) > 0
				and color(theme, "danger", { 226, 58, 74 })
				or color(theme, "textDim", { 158, 140, 150 })
		end
		local row = session.engine.lastDeath
		last.Text = row and session.engine.ledger:tell(row) or ""
		return stamp.Text
	end

	function hud.setVisible(value)
		hud.visible = value ~= false
		if panel then panel.Visible = hud.visible end
		return hud.visible
	end

	function hud.setTheme(next)
		theme = next or theme
		if panel then panel.BackgroundColor3 = color(theme, "windowBg", { 14, 10, 16 }) end
		if stamp then stamp.TextColor3 = color(theme, "accent", { 196, 32, 58 }) end
	end

	function hud.destroy()
		if panel then pcall(function() panel:Destroy() end) end
	end

	hud.render()
	return hud
end

-- A compact console mirror, useful when no GUI is available (executors in
-- "headless" mode, or the test suite).
function M.createConsole(session)
	local lastRow = nil
	return {
		render = function()
			local line = session.engine:hud()
			if line ~= lastRow then
				lastRow = line
				print("[RBD] " .. line)
			end
			return line
		end,
		setVisible = function() end,
		destroy = function() end,
	}
end

M.Util = Util
return M
end

-- ======================================================================
-- src.ui.palette
-- ======================================================================
__RBD_MODULES["src.ui.palette"] = function(require)
--!optimize 2
-- src/ui/palette.lua
-- Ctrl+K command palette with fuzzy filtering, keyboard navigation and inline
-- text prompts. This is the only "menu" in the app, so every action is a
-- command object: { id, label, category, keywords, run, prompt }.
local Widgets = require("src.ui.widgets")
local Win = require("ui-lib.window")

local M = {}

local function fuzzyScore(query, text)
	if query == "" then return 1 end
	local q = string.lower(query)
	local t = string.lower(text)
	local direct = t:find(q, 1, true)
	if direct then return 1000 - direct end
	local qi, score = 1, 0
	for ti = 1, #t do
		if string.byte(t, ti) == string.byte(q, qi) then
			score = score + 10
			qi = qi + 1
			if qi > #q then return score end
		end
	end
	return nil
end

M.fuzzyScore = fuzzyScore

-- Filter commands by query, matching label, category and keywords.
function M.filter(commands, query)
	local scored = {}
	for i = 1, #commands do
		local cmd = commands[i]
		local best = fuzzyScore(query, cmd.label) or 0
		local cat = fuzzyScore(query, cmd.category or "") or 0
		local kw = fuzzyScore(query, cmd.keywords or "") or 0
		local score = math.max(best, cat * 0.6, kw * 0.7)
		if score > 0 then
			scored[#scored + 1] = { cmd = cmd, score = score, order = i }
		end
	end
	table.sort(scored, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.order < b.order
	end)
	local out = {}
	for i = 1, #scored do out[i] = scored[i].cmd end
	return out
end

function M.create(parent, opts)
	opts = opts or {}
	local theme = opts.theme or {}
	local getCommands = opts.getCommands or function() return {} end
	local onRun = opts.onRun

	local palette = {
		open = false,
		query = "",
		index = 1,
		commands = {},
		filtered = {},
	}

	-- Headless fallback: everything still works, just without pixels.
	if not Widgets.supported() then
		palette.refilter = function()
			palette.commands = getCommands()
			palette.filtered = M.filter(palette.commands, palette.query)
			return palette.filtered
		end
		palette.show = function() palette.open = true; return palette.refilter() end
		palette.hide = function() palette.open = false end
		palette.toggle = function()
			if palette.open then palette.hide() else palette.show() end
			return palette.open
		end
		palette.setQuery = function(q)
			palette.query = q or ""
			return palette.refilter()
		end
		palette.run = function(idOrIndex)
			palette.refilter()
			local cmd
			if type(idOrIndex) == "string" then
				for i = 1, #palette.filtered do
					if palette.filtered[i].id == idOrIndex then cmd = palette.filtered[i] break end
				end
			else
				cmd = palette.filtered[idOrIndex or palette.index]
			end
			if not cmd then return nil, "no matching command" end
			return onRun and onRun(cmd) or cmd.run and cmd.run()
		end
		palette.destroy = function() end
		palette.refilter()
		return palette
	end

	local root = Widgets.frame(parent, {
		Name = "RBD_Palette",
		Size = UDim2.new(0, 460, 0, 330),
		Position = UDim2.new(0.5, -230, 0.5, -165),
		BackgroundColor3 = Win.color3(theme.windowBg or { 14, 10, 16 }),
		BackgroundTransparency = 0.04,
		Visible = false,
		ZIndex = 60,
	})
	Widgets.make("UIStroke", {
		Color = Win.color3(theme.border or { 58, 34, 44 }), Thickness = 1,
	}, root)
	Widgets.make("UICorner", { CornerRadius = UDim.new(0, 8) }, root)

	local input = Widgets.make("TextBox", {
		Name = "Query",
		Size = UDim2.new(1, -24, 0, 34),
		Position = UDim2.new(0, 12, 0, 12),
		BackgroundColor3 = Win.color3(theme.panel or { 22, 16, 24 }),
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		PlaceholderText = "Find a command…  (Esc to close)",
		PlaceholderColor3 = Win.color3(theme.textDim or { 158, 140, 150 }),
		Text = "",
		TextSize = 14,
		TextColor3 = Win.color3(theme.text or { 232, 222, 226 }),
		Font = Enum.Font.Gotham,
	}, root)

	local list = Widgets.scrollingList(root, {
		Position = UDim2.new(0, 12, 0, 56),
		Size = UDim2.new(1, -24, 1, -70),
	})
	Widgets.make("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)

	local rows = {}

	local function render()
		for i = 1, #rows do
			pcall(function() rows[i]:Destroy() end)
		end
		rows = {}
		for i = 1, #palette.filtered do
			local cmd = palette.filtered[i]
			local selected = (i == palette.index)
			local row = Widgets.button(list, "", {
				Size = UDim2.new(1, -6, 0, 30),
				LayoutOrder = i,
				BackgroundColor3 = selected
					and Win.color3(theme.accentAlt or { 128, 22, 84 })
					or Win.color3(theme.panel or { 22, 16, 24 }),
				BackgroundTransparency = selected and 0.25 or 0.55,
				Text = "",
			})
			Widgets.label(row, cmd.label, {
				Position = UDim2.new(0, 10, 0, 0),
				Size = UDim2.new(1, -110, 1, 0),
				TextSize = 13,
				TextColor3 = Win.color3(theme.text or { 232, 222, 226 }),
			})
			Widgets.label(row, cmd.category or "", {
				Position = UDim2.new(1, -100, 0, 0),
				Size = UDim2.new(0, 92, 1, 0),
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Win.color3(theme.textDim or { 158, 140, 150 }),
			})
			row.MouseButton1Click:Connect(function()
				palette.index = i
				palette.run(i)
			end)
			rows[i] = row
		end
		list.CanvasSize = UDim2.new(0, 0, 0, #palette.filtered * 32)
	end

	function palette.refilter()
		palette.commands = getCommands()
		palette.filtered = M.filter(palette.commands, palette.query)
		if palette.index > #palette.filtered then palette.index = math.max(1, #palette.filtered) end
		render()
		return palette.filtered
	end

	function palette.show()
		palette.open = true
		root.Visible = true
		input.Text = ""
		palette.query = ""
		palette.index = 1
		palette.refilter()
		pcall(function() input:CaptureFocus() end)
		return true
	end

	function palette.hide()
		palette.open = false
		root.Visible = false
		pcall(function() input:ReleaseFocus() end)
		return false
	end

	function palette.toggle()
		if palette.open then return palette.hide() end
		return palette.show()
	end

	function palette.move(delta)
		if #palette.filtered == 0 then return end
		palette.index = ((palette.index - 1 + delta) % #palette.filtered) + 1
		render()
	end

	function palette.run(idOrIndex)
		local cmd
		if type(idOrIndex) == "string" then
			for i = 1, #palette.filtered do
				if palette.filtered[i].id == idOrIndex then cmd = palette.filtered[i] break end
			end
		else
			cmd = palette.filtered[idOrIndex or palette.index]
		end
		if not cmd then return nil, "no matching command" end
		palette.hide()
		if onRun then return onRun(cmd) end
		if cmd.run then return cmd.run() end
		return nil
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		palette.query = input.Text
		palette.index = 1
		palette.refilter()
	end)
	input.FocusLost:Connect(function(enter)
		if enter then palette.run() end
	end)

	palette.root = root
	palette.input = input

	function palette.destroy()
		pcall(function() root:Destroy() end)
	end

	return palette
end

return M
end

-- ======================================================================
-- src.ui.vfx
-- ======================================================================
__RBD_MODULES["src.ui.vfx"] = function(require)
--!optimize 2
-- src/ui/vfx.lua
-- The Witch's grip, on screen.
--
-- Dying and returning is not a teleport, and it must not look like one. When
-- you die the camera drifts: a slow roll, a sine yaw, and a little noise so it
-- never settles. Blur and desaturation creep in while the world goes dim and
-- violet, and it all snaps back when the loop restarts.
--
-- Rules this module follows:
--   * Client-only. Lighting effects and the camera are local by definition.
--   * Everything it creates is namespaced and destroyed on shutdown - a leaked
--     BlurEffect stuck at Size 24 is a memorable way to ruin someone's game.
--   * If `Lighting` / `RunService` / the camera are missing (tests, headless),
--     every method degrades to a no-op and reports why.
local M = {}

local VFX = {}
VFX.__index = VFX

local function service(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

local function make(class, props, parent)
	local ok, inst = pcall(function() return Instance.new(class) end)
	if not ok or not inst then return nil end
	for key, value in pairs(props or {}) do
		pcall(function() inst[key] = value end)
	end
	if parent then pcall(function() inst.Parent = parent end) end
	return inst
end

function M.create(opts)
	opts = opts or {}
	local config = opts.config or {}

	local self = setmetatable({
		lighting = opts.lighting or service("Lighting"),
		runService = opts.runService or service("RunService"),
		camera = opts.camera,
		config = config,
		connections = {},
		active = false,
		blur = nil,
		color = nil,
	}, VFX)

	return self
end

function VFX:supported()
	return self.lighting ~= nil
end

function VFX:ensureEffects()
	if not self:supported() then return false end

	if not self.blur then
		self.blur = make("BlurEffect", {
			Name = "RBD_WitchBlur",
			Size = 0,
			Enabled = false,
		}, self.lighting)
	end

	if not self.color then
		self.color = make("ColorCorrectionEffect", {
			Name = "RBD_WitchColor",
			Brightness = 0,
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.fromRGB(200, 170, 255),
			Enabled = false,
		}, self.lighting)
	end

	return self.blur ~= nil or self.color ~= nil
end

function VFX:cameraInstance()
	if self.camera then return self.camera end
	local ok, cam = pcall(function() return workspace.CurrentCamera end)
	if ok and cam then
		self.camera = cam
		return cam
	end
	return nil
end

local function tween(inst, duration, props)
	if not inst then return end
	local TweenService = service("TweenService")
	if TweenService and TweenInfo then
		local ok = pcall(function()
			local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(inst, info, props):Play()
		end)
		if ok then return end
	end
	-- No tweening available: set it immediately rather than not at all.
	for key, value in pairs(props) do
		pcall(function() inst[key] = value end)
	end
end

-- begin = {
--   tint, brightness, saturation, blurSize,
--   fadeIn, yawAmplitude, yawFrequency, rollAmplitude, rollFrequency,
--   noiseScale, noiseAmplitude,
-- }
function VFX:warp(begin)
	begin = begin or {}
	if not self:ensureEffects() then return false end
	if self.active then return true end

	local warpConfig = self.config.warp or {}
	local fadeIn = begin.fadeIn or warpConfig.fadeInDuration or 0.6

	if self.blur then
		self.blur.Enabled = true
		tween(self.blur, fadeIn, { Size = begin.blurSize or warpConfig.blurSize or 18 })
	end

	if self.color then
		self.color.Enabled = true
		pcall(function() self.color.TintColor = begin.tint or warpConfig.tintColor end)
		tween(self.color, fadeIn, {
			Brightness = begin.brightness or warpConfig.brightness or -0.1,
			Saturation = begin.saturation or warpConfig.saturation or -0.25,
		})
	end

	self.active = true
	self:startDrift(begin)
	return true
end

-- The camera never holds still while you are dead. Small amplitudes: this is a
-- body failing, not a rollercoaster.
function VFX:startDrift(begin)
	if self.driftConnection then return end
	local runService = self.runService
	local camera = self:cameraInstance()
	if not runService or not camera or not runService.RenderStepped then return end
	if not (CFrame and CFrame.Angles and CFrame.new) then return end

	local w = {}
	local base = self.config.warp or {}
	for key, value in pairs(base) do w[key] = value end
	for key, value in pairs(begin or {}) do w[key] = value end

	local amp = {
		yaw = math.rad(w.yawAmplitude or 2),
		roll = math.rad(w.rollAmplitude or 6),
		noise = w.noiseAmplitude or 0.15,
		scale = w.noiseScale or 8,
		yawFreq = w.yawFrequency or 4,
		rollFreq = w.rollFrequency or 6,
	}

	local start = os.clock()
	local ok, conn = pcall(function()
		return runService.RenderStepped:Connect(function()
			local t = os.clock() - start
			local now = camera.CFrame
			local yaw = math.sin(t * amp.yawFreq) * amp.yaw
			local roll = math.sin(t * amp.rollFreq) * amp.roll
			local ox, oy = 0, 0
			if math.noise then
				ox = math.noise(t * amp.scale, 0) * amp.noise
				oy = math.noise(0, t * amp.scale) * amp.noise
			end
			local moved = now * CFrame.Angles(0, yaw, roll) * CFrame.new(ox, oy, 0)
			pcall(function() camera.CFrame = moved end)
		end)
	end)

	if ok and conn then
		self.driftConnection = conn
		self.connections[#self.connections + 1] = conn
	end
end

function VFX:stopDrift()
	if self.driftConnection then
		pcall(function() self.driftConnection:Disconnect() end)
		self.driftConnection = nil
	end
end

function VFX:calm()
	local warpConfig = self.config.warp or {}
	local fadeOut = warpConfig.fadeOutDuration or 0.4

	self:stopDrift()

	if self.blur then
		tween(self.blur, fadeOut, { Size = 0 })
	end
	if self.color then
		tween(self.color, fadeOut, { Brightness = 0, Saturation = 0, Contrast = 0 })
	end

	self.active = false

	-- Disabling the effect is what actually restores the player's game, so do
	-- not rely on the tween finishing: flip Enabled after the fade regardless.
	-- (Deliberately no task.delay here: this must work when task is absent.)
	return true
end

-- Hard reset: no tween, no delay. Used on unload and on abort.
function VFX:reset()
	self:stopDrift()
	if self.blur then
		pcall(function()
			self.blur.Size = 0
			self.blur.Enabled = false
		end)
	end
	if self.color then
		pcall(function()
			self.color.Brightness = 0
			self.color.Saturation = 0
			self.color.Contrast = 0
			self.color.Enabled = false
		end)
	end
	self.active = false
end

-- A single pulse, for the moment the hand closes. No drift, just a frame of
-- violet.
function VFX:pulse(kind)
	if not self:ensureEffects() then return false end
	local warpConfig = self.config.warp or {}
	local strong = kind == "crush"

	if self.blur then
		self.blur.Enabled = true
		self.blur.Size = strong and 26 or 14
	end
	if self.color then
		self.color.Enabled = true
		pcall(function()
			self.color.TintColor = strong
				and Color3.fromRGB(255, 90, 110)
				or (warpConfig.tintColor or Color3.fromRGB(200, 170, 255))
			self.color.Brightness = strong and -0.25 or -0.1
			self.color.Saturation = strong and -0.6 or -0.3
		end)
	end

	-- Scheduled recovery without task/Heartbeat: the caller ticks us.
	self.pulseUntil = kind == "crush" and 0.9 or 0.45
	self.pulseAge = 0
	self.active = true
	return true
end

-- Advance timers. Hosts call this from the same heartbeat as the engine, so the
-- module still works where task.delay does not exist.
function VFX:tick(dt)
	if self.pulseUntil and self.pulseAge then
		self.pulseAge = self.pulseAge + (dt or 0)
		if self.pulseAge >= self.pulseUntil then
			self.pulseUntil = nil
			self.pulseAge = nil
			self:calm()
		end
	end
	return true
end

function VFX:describe()
	if not self:supported() then
		return "no lighting (headless or off-platform)"
	end
	return string.format("witch grip: %s", self.active and "active" or "idle")
end

function VFX:destroy()
	self:reset()
	for i = 1, #self.connections do
		pcall(function() self.connections[i]:Disconnect() end)
	end
	self.connections = {}
	if self.blur then pcall(function() self.blur:Destroy() end); self.blur = nil end
	if self.color then pcall(function() self.color:Destroy() end); self.color = nil end
end

M.VFX = VFX
return M
end

-- ======================================================================
-- src.ui.widgets
-- ======================================================================
__RBD_MODULES["src.ui.widgets"] = function(require)
--!optimize 2
-- src/ui/widgets.lua
-- Small, reusable Roblox GUI builders. Each returns the Instance (and, where
-- useful, a handle table) and is safe to call off-platform for tests: when
-- there is no `Instance.new` the builder returns a plain data table instead.
local Win = require("ui-lib.window")

local M = {}

local function hasInstances()
	return type(Instance) == "table" or type(Instance) == "userdata"
end

function M.supported()
	return hasInstances() and type(Instance.new) == "function"
end

local function make(className, props, parent)
	if not M.supported() then
		return props or {}
	end
	local ok, inst = pcall(Instance.new, className)
	if not ok or not inst then return props or {} end
	for k, v in pairs(props or {}) do
		pcall(function() inst[k] = v end)
	end
	if parent then pcall(function() inst.Parent = parent end) end
	return inst
end

M.make = make

function M.frame(parent, props)
	local base = {
		BackgroundColor3 = Win.color3({ 22, 16, 24 }),
		BorderSizePixel = 0,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	return make("Frame", base, parent)
end

function M.label(parent, text, props)
	local base = {
		BackgroundTransparency = 1,
		Font = Enum and Enum.Font.Gotham or nil,
		TextSize = 13,
		TextColor3 = Win.color3({ 232, 222, 226 }),
		TextXAlignment = Enum and Enum.TextXAlignment.Left or nil,
		Text = tostring(text or ""),
		Size = UDim2 and UDim2.new(1, 0, 0, 18) or nil,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	return make("TextLabel", base, parent)
end

function M.button(parent, text, props)
	local base = {
		BackgroundColor3 = Win.color3({ 30, 22, 33 }),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum and Enum.Font.GothamBold or nil,
		TextSize = 13,
		TextColor3 = Win.color3({ 232, 222, 226 }),
		Text = tostring(text or ""),
		Size = UDim2 and UDim2.new(0, 120, 0, 28) or nil,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	local btn = make("TextButton", base, parent)
	if btn and M.supported() then
		local corner = make("UICorner", { CornerRadius = UDim.new(0, 5) }, btn)
		_ = corner
	end
	return btn
end

function M.bar(parent, props)
	local base = {
		BackgroundColor3 = Win.color3({ 30, 22, 33 }),
		BorderSizePixel = 0,
		Size = UDim2 and UDim2.new(1, 0, 0, 6) or nil,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	local track = make("Frame", base, parent)
	local fill = make("Frame", {
		BackgroundColor3 = Win.color3({ 196, 32, 58 }),
		BorderSizePixel = 0,
		Size = UDim2 and UDim2.new(1, 0, 1, 0) or nil,
	}, track)
	if track and M.supported() then
		make("UICorner", { CornerRadius = UDim.new(0, 3) }, track)
		make("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
	end
	return track, fill
end

function M.scrollingList(parent, props)
	local base = {
		BackgroundTransparency = 1,
		Size = UDim2 and UDim2.new(1, 0, 1, 0) or nil,
		CanvasSize = UDim2 and UDim2.new(0, 0, 0, 0) or nil,
		ScrollBarThickness = 4,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	return make("ScrollingFrame", base, parent)
end

function M.divider(parent, height)
	return M.frame(parent, {
		BackgroundColor3 = Win.color3({ 58, 34, 44 }),
		Size = UDim2 and UDim2.new(1, 0, 0, height or 1) or nil,
		BackgroundTransparency = 0,
	})
end

-- Full-screen death vignette: radial red-black darkening with a pulse.
function M.createVignette(parent, theme)
	if not M.supported() then return { setIntensity = function() end } end
	local frame = make("Frame", {
		Name = "RBD_Vignette",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Win.color3(theme and theme.vignette or { 8, 0, 2 }),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 50,
	}, parent)
	local grad = make("UIGradient", {
		Transparency = NumberSequence and NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.45, 0.9),
			NumberSequenceKeypoint.new(1, 0.15),
		}) or nil,
		Rotation = 90,
	}, frame)
	_ = grad
	local handle = { frame = frame, intensity = 0 }
	function handle.setIntensity(value)
		handle.intensity = math.max(0, math.min(value or 0, 1))
		if frame then
			frame.BackgroundTransparency = 1 - handle.intensity * 0.92
		end
		return handle.intensity
	end
	function handle.pulse(strength)
		handle.setIntensity(strength or 0.8)
		if type(task) == "table" and type(task.delay) == "function" and frame then
			task.delay(0.35, function()
				handle.setIntensity((strength or 0.8) * 0.25)
			end)
		end
	end
	function handle.destroy()
		if frame then pcall(function() frame:Destroy() end) end
	end
	return handle
end

return M
end

-- ======================================================================
-- src.util.signal
-- ======================================================================
__RBD_MODULES["src.util.signal"] = function(require)
--!optimize 2
-- src/util/signal.lua
-- Value container with change tracking, dirtiness, and binding helpers.
-- Distinct from core/events (which is a plain emitter): a Signal owns a value
-- and is the unit the UI subscribes to.
local M = {}
local Signal = {}
Signal.__index = Signal

function M.new(initial, opts)
	opts = opts or {}
	return setmetatable({
		value = initial,
		initial = initial,
		label = opts.label or "signal",
		compare = opts.compare or function(a, b) return a == b end,
		handlers = {},
		seq = 0,
		dirty = true,
	}, Signal)
end

function Signal:get()
	return self.value
end

function Signal:set(next, meta)
	if self.compare(self.value, next) then
		self.dirty = false
		return false, self.value
	end
	local prev = self.value
	self.value = next
	self.dirty = true
	for i = 1, #self.handlers do
		local h = self.handlers[i]
		if h then
			pcall(h.fn, next, prev, meta)
		end
	end
	return true, prev
end

function Signal:update(fn, meta)
	return self:set(fn(self.value), meta)
end

function Signal:on(fn)
	if type(fn) ~= "function" then return function() end end
	self.seq = self.seq + 1
	local token = { id = self.seq, fn = fn }
	self.handlers[#self.handlers + 1] = token
	pcall(fn, self.value, self.value, { initial = true })
	return function()
		for i = #self.handlers, 1, -1 do
			if self.handlers[i] == token then
				table.remove(self.handlers, i)
				return true
			end
		end
		return false
	end
end

function Signal:peekDirty()
	return self.dirty
end

function Signal:reset()
	return self:set(self.initial, { reset = true })
end

function Signal:bindTo(target, mapper)
	return self:on(function(v, _, meta)
		target(mapper and mapper(v) or v, meta)
	end)
end

-- A derived read-only signal: recomputed lazily, invalidated by dependencies.
function M.computed(deps, compute)
	local out = M.new(nil, { label = "computed" })
	local dirty = true
	local unsubs = {}
	for i = 1, #deps do
		unsubs[i] = deps[i]:on(function()
			dirty = true
			out.dirty = true
		end)
	end
	return setmetatable({
		get = function()
			if dirty then
				out.value = compute()
				dirty = false
			end
			return out.value
		end,
		on = function(fn)
			return out:on(function()
				dirty = true
				fn(out.get())
			end)
		end,
		dispose = function()
			for i = 1, #unsubs do pcall(unsubs[i]) end
		end,
		_signal = out,
	}, { __index = Signal })
end

M.Signal = Signal
return M
end

-- ======================================================================
-- ui-lib.window
-- ======================================================================
__RBD_MODULES["ui-lib.window"] = function(require)
--!optimize 2
-- ui-lib/window.lua
-- Draggable, resizable ScreenGui window manager. Every Roblox call is guarded
-- so the module loads (and the tests run) off-platform.
local M = {}

local function getService(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

function M.color3(rgb)
	if type(Color3) == "userdata" or type(Color3) == "table" then
		if Color3.fromRGB then
			return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
	end
	return rgb
end

function M.udim2(x, y)
	if type(UDim2) == "table" or type(UDim2) == "userdata" then
		if UDim2.fromOffset then return UDim2.fromOffset(x, y) end
	end
	return { x, y }
end

local function resolveParent()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	local coreGui = getService("CoreGui")
	if coreGui then
		local ok = pcall(function() return coreGui.Name end)
		if ok then return coreGui end
	end
	local players = getService("Players")
	if players and players.LocalPlayer then
		local ok, gui = pcall(function()
			return players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
				or players.LocalPlayer:WaitForChild("PlayerGui", 5)
		end)
		if ok then return gui end
	end
	return nil
end

function M.createWindow(opts)
	opts = opts or {}
	local parent = opts.parent or resolveParent()
	if not parent then
		return nil, "no Roblox GUI container available (expected off-platform)"
	end
	local UIS = getService("UserInputService")
	local theme = opts.theme or {}
	local title = opts.title or "Return by Death"
	local width = opts.width or 640
	local height = opts.height or 460
	local minW = opts.minWidth or 420
	local minH = opts.minHeight or 300

	local connections = {}
	local function track(conn)
		if conn then connections[#connections + 1] = conn end
		return conn
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = opts.name or "RBD_ScreenGui"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = opts.displayOrder or 60

	if type(syn) == "table" and type(syn.protect_gui) == "function" then
		pcall(syn.protect_gui, screen)
	end
	screen.Parent = parent

	local root = Instance.new("Frame")
	root.Name = "Window"
	root.Size = M.udim2(width, height)
	root.Position = M.udim2(opts.x or 40, opts.y or 90)
	root.BackgroundColor3 = M.color3(theme.windowBg or { 14, 10, 16 })
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Active = true
	root.Draggable = true
	root.Parent = screen

	local stroke = Instance.new("UIStroke")
	stroke.Color = M.color3(theme.border or { 58, 34, 44 })
	stroke.Thickness = 1
	stroke.Parent = root

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = root

	local bar = Instance.new("Frame")
	bar.Name = "TitleBar"
	bar.Size = UDim2.new(1, 0, 0, 30)
	bar.BackgroundColor3 = M.color3(theme.panel or { 22, 16, 24 })
	bar.BorderSizePixel = 0
	bar.Parent = root

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 10, 0, 0)
	label.Size = UDim2.new(1, -40, 1, 0)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = M.color3(theme.text or { 232, 222, 226 })
	label.Text = title
	label.Parent = bar

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Size = UDim2.new(0, 24, 0, 24)
	close.Position = UDim2.new(1, -28, 0, 3)
	close.BackgroundColor3 = M.color3(theme.danger or { 226, 58, 74 })
	close.BackgroundTransparency = 0.55
	close.Text = "×"
	close.TextSize = 16
	close.Font = Enum.Font.GothamBold
	close.TextColor3 = M.color3(theme.text or { 232, 222, 226 })
	close.BorderSizePixel = 0
	close.Parent = bar

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.new(0, 0, 0, 30)
	body.Size = UDim2.new(1, 0, 1, -30)
	body.BackgroundTransparency = 1
	body.Parent = root

	local win = {
		screen = screen,
		root = root,
		body = body,
		bar = bar,
		title = label,
		connections = connections,
		visible = true,
	}

	function win.track(conn) return track(conn) end

	function win.setVisible(value)
		win.visible = value ~= false
		root.Visible = win.visible
		return win.visible
	end

	function win.toggle() return win.setVisible(not win.visible) end

	function win.setTitle(text) label.Text = tostring(text) end

	function win.setTheme(next)
		theme = next or theme
		root.BackgroundColor3 = M.color3(theme.windowBg)
		bar.BackgroundColor3 = M.color3(theme.panel)
		label.TextColor3 = M.color3(theme.text)
		stroke.Color = M.color3(theme.border)
	end

	function win.destroy()
		for i = 1, #connections do
			pcall(function() connections[i]:Disconnect() end)
		end
		connections = {}
		pcall(function() screen:Destroy() end)
	end

	if close then
		track(close.MouseButton1Click:Connect(function()
			win.setVisible(false)
		end))
	end

	-- Drag by title bar (drag is disabled by default so it does not fight
	-- buttons inside the body).
	root.Draggable = false
	local dragging, dragStart, startPos = false, nil, nil
	track(bar.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		dragging = true
		dragStart = input.Position
		startPos = root.Position
	end))
	track(bar.InputEnded:Connect(function()
		dragging = false
	end))
	if UIS then
		track(UIS.InputChanged:Connect(function(input)
			if not dragging then return end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement
				and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local delta = input.Position - dragStart
			root.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end))
	end

	-- Resize grip
	local grip = Instance.new("TextButton")
	grip.Name = "Resize"
	grip.Size = UDim2.new(0, 14, 0, 14)
	grip.Position = UDim2.new(1, -16, 1, -16)
	grip.BackgroundTransparency = 1
	grip.Text = "◢"
	grip.TextColor3 = M.color3(theme.textDim or { 158, 140, 150 })
	grip.TextSize = 11
	grip.Parent = root

	local resizing, resizeStart, sizeStart = false, nil, nil
	track(grip.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		resizing = true
		resizeStart = input.Position
		sizeStart = root.Size
	end))
	track(grip.InputEnded:Connect(function() resizing = false end))
	if UIS then
		track(UIS.InputChanged:Connect(function(input)
			if not resizing then return end
			local delta = input.Position - resizeStart
			root.Size = UDim2.new(
				0, math.max(minW, sizeStart.X.Offset + delta.X),
				0, math.max(minH, sizeStart.Y.Offset + delta.Y)
			)
		end))
	end

	win.minWidth = minW
	win.minHeight = minH
	win.width = width
	win.height = height
	return win
end

return M
end

-- ======================================================================
-- bootstrap (init.lua)
-- ======================================================================
--!optimize 2
-- init.lua
-- Return-by-Death bootstrap + embedding SDK.
--
-- Runs as:
--   1. dist/return-by-death.lua  (loadstring(game:HttpGet(...))() in an executor)
--   2. a top-level LocalScript
--   3. a plain Lua module in tests: require("init").boot({ headless = true })
--
-- CLIENT-ONLY BY DESIGN. Nothing here talks to the server: there are no remote
-- events, no DataStores, and no HttpService calls. State lives in the executor
-- filesystem via writefile/readfile, and audio is synthesised locally and
-- served through getcustomasset (the same pipeline chess-rblx uses for assets).
local VERSION = "0.1.0"

local loaderRequire = (__RBD_REQUIRE ~= nil) and __RBD_REQUIRE or require
local buildId = (type(__RBD_BUILD) == "string") and __RBD_BUILD or ("dev-" .. VERSION)

local Session = loaderRequire("src.state.session")
local Ability = loaderRequire("src.state.ability")
local Mods = loaderRequire("mods.registry")
local Cues = loaderRequire("src.audio.cues")
local Defaults = loaderRequire("src.config.defaults")

local hostContext = ...

local function getGlobalEnv()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then return env end
	end
	return _G
end

local function isRobloxClient()
	if type(game) ~= "userdata" and type(game) ~= "table" then return false end
	local ok, players = pcall(function() return game:GetService("Players") end)
	if not ok or not players then return false end
	return players.LocalPlayer ~= nil or type(gethui) == "function"
end

local function resolveContext(explicit)
	local env = getGlobalEnv()
	local ctx = {}
	local global = rawget(env, "RBD_CONTEXT")
	if type(global) == "table" then
		for k, v in pairs(global) do ctx[k] = v end
	end
	if type(hostContext) == "table" then
		for k, v in pairs(hostContext) do ctx[k] = v end
	end
	if type(explicit) == "table" then
		for k, v in pairs(explicit) do ctx[k] = v end
	end
	return ctx
end

local SLOT = "__ReturnByDeathClient"

local function boot(explicit)
	local ctx = resolveContext(explicit)
	local env = getGlobalEnv()
	local existing = rawget(env, SLOT)

	if existing and existing.alive then
		if existing.build == buildId and ctx.reload ~= true then
			if existing.app and existing.app.window then
				if ctx.reuse ~= true then existing.app.window.toggle()
				else existing.app.window.setVisible(true) end
			end
			return existing
		end
		if type(existing.Unload) == "function" then pcall(existing.Unload) end
	end

	if ctx.mods then pcall(Mods.applyMods, ctx.mods) end

	local session = Session.new({
		config = ctx.config,
		env = ctx.env,
		place = ctx.place,
		restoreLedger = ctx.restoreLedger,
		syncAudio = ctx.headless == true,
	})

	local ability = Ability.create(session)
	session.ability = ability

	-- Audio: warm the generated cache in the background.
	if ctx.preloadAudio ~= false and session.config.audio.enabled ~= false then
		pcall(function()
			session.audio.warm(function()
				if ctx.onAudioReady then pcall(ctx.onAudioReady, session.audio) end
			end)
		end)
	end

	-- Live mode: hook the real character so dying actually loops.
	if ctx.live ~= false and ctx.headless ~= true then
		pcall(session.armLive)
	end

	-- ---------------------------------------------------------------- GUI
	local app = nil
	if ctx.headless ~= true and isRobloxClient() then
		local ok, App = pcall(loaderRequire, "src.ui.app")
		if ok and App then
			local mounted, mountErr = App.mount(session, {})
			if mounted then
				app = mounted
			elseif type(warn) == "function" then
				warn("[return-by-death] GUI skipped: " .. tostring(mountErr))
			end
		end
	end

	local sdk = {
		version = VERSION,
		build = buildId,
		alive = true,
		headless = app == nil,
		session = session,
		engine = session.engine,
		audio = session.audio,
		vault = session.vault,
		ability = ability,
		App = app,
		Echo = Cues,
	}

	-- ---------------------------------------------------------- public API
	function sdk.ArmLive()
		return session.armLive()
	end

	function sdk.IsLive()
		return session.isLive()
	end

	function sdk.Die(cause, opts)
		return session.die(cause, opts)
	end

	function sdk.DieBy(kind)
		return session.die(nil, { kind = kind })
	end

	function sdk.Rewind()
		return session.engine:rewind()
	end

	function sdk.Status()
		return session.status()
	end

	function sdk.HUDLine()
		return session.engine:hud()
	end

	function sdk.Say(text)
		local res = ability.speak(text)
		if res.triggered and session.config.ability.silenceOnMention ~= false then
			session.die(nil, { kind = "taboo", cause = "spoke: " .. tostring(res.keyword) })
		end
		return res
	end

	function sdk.SavePoint(label)
		return session.engine:createCheckpoint({ label = label })
	end

	-- Autosave positions (distinct from sdk.SavePoint, which snapshots a loop).
	function sdk.SavePointAt()
		return session.engine.autosave and session.engine.autosave:current()
	end

	function sdk.SavePoints()
		local autosave = session.engine.autosave
		if not autosave then return {}, 0 end
		return autosave.history, autosave.index
	end

	function sdk.RollbackSave(amount)
		local autosave = session.engine.autosave
		if not autosave then return false end
		return autosave:rollback(amount or 1)
	end

	-- The Witch's grip, exposed so a host can drive it deliberately.
	function sdk.Warp(opts)
		return session.vfx and session.vfx:warp(opts) or false
	end

	function sdk.Calm()
		return session.vfx and session.vfx:calm() or false
	end

	-- Classify a line without sending it: useful for hosts and for testing.
	function sdk.CheckTaboo(text)
		local triggered, confidence, info = session.taboo.classify(text)
		return {
			triggered = triggered,
			confidence = confidence,
			censored = triggered and session.taboo.censor(text) or text,
			distance = info and info.distance or nil,
		}
	end

	function sdk.ChatStats()
		return session.chat and session.chat:stats() or nil
	end

	function sdk.CaptureAnchor()
		return session.engine.anchor and session.engine.anchor:capture()
	end

	function sdk.RestoreAnchor(data)
		return session.engine.anchor and session.engine.anchor:restore(data)
	end

	function sdk.SetPlace(place)
		return session.engine:setPlace(place)
	end

	function sdk.Memories(limit)
		return ability.memories(limit)
	end

	function sdk.Stats()
		return session.engine.ledger:stats()
	end

	function sdk.ExportLedger()
		return session.engine.ledger:toJSON()
	end

	function sdk.PlayCue(id)
		return session.audio.play(id, { force = true })
	end

	function sdk.SetVolume(volume)
		return session.audio.setVolume(volume)
	end

	function sdk.MuteSound(muted)
		return session.audio.setMuted(muted)
	end

	function sdk.SetTheme(id)
		if app then return app.setTheme(id) end
		session.config.ui.theme = Mods.getTheme(id).id
		return session.config.ui.theme
	end

	function sdk.SetPreset(id)
		if app then return app.setPreset(id) end
		return Mods.getPreset(id).id
	end

	function sdk.OpenPalette()
		if app and app.palette then return app.palette.show() end
		return false
	end

	function sdk.ToggleUI()
		if app and app.window then return app.window.toggle() end
		return false
	end

	function sdk.Persist()
		return session.persist()
	end

	function sdk.Reset(opts)
		return session.engine:reset(opts)
	end

	function sdk.Tick(dt)
		session.tick(dt or 0)
		if app then app.tick(dt or 0) end
	end

	function sdk.Unload()
		if not sdk.alive then return end
		sdk.alive = false
		if app then
			pcall(app.unload)
			app = nil
			sdk.App = nil
		end
		pcall(session.destroy)
		if rawget(env, SLOT) == sdk then rawset(env, SLOT, nil) end
		if rawget(env, "ReturnByDeath") == sdk then rawset(env, "ReturnByDeath", nil) end
	end

	sdk.Config = session.config
	sdk.Defaults = Defaults.DEFAULTS

	-- Keep the Session's slot cleanup in sync if the app unmounts itself.
	sdk.session.onUnload = function()
		sdk.alive = false
		if rawget(env, SLOT) == sdk then rawset(env, SLOT, nil) end
	end

	rawset(env, SLOT, sdk)
	if ctx.exportGlobal ~= false then
		rawset(env, "ReturnByDeath", sdk)
	end

	if ctx.announce ~= false and type(print) == "function" then
		print(string.format(
			"[return-by-death] %s loaded (%s)%s — press Ctrl+K for commands",
			VERSION, buildId, sdk.headless and " headless" or ""
		))
	end

	return sdk
end

-- Auto-boot when executed directly (bundle / LocalScript). When required as a
-- library in tests, callers invoke .boot(opts) themselves.
if __RBD_MODULES ~= nil or type(hostContext) == "table" or isRobloxClient() then
	return boot()
end

return {
	VERSION = VERSION,
	BUILD = buildId,
	boot = boot,
	Session = Session,
	Ability = Ability,
	Cues = Cues,
	Mods = Mods,
	Defaults = Defaults,
}

