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
		-- pcall prepends its own status: this is (called, ok, path, meta).
		local called, downloaded, pathOrReason, meta = pcall(Fetch.ensureBundledCue, {
			spec = spec,
			dir = importDirs[1],
			env = env,
			fs = fs,
			sources = Sources,
			force = opts.forceRefresh == true,
		})

		if called and downloaded and pathOrReason then
			bundledState = {
				ok = true,
				source = "http",
				path = pathOrReason,
				existing = meta and meta.existing or false,
				bytes = meta and meta.bytes or nil,
				cue = spec.cue,
			}
			return bundledState
		end

		-- HttpGet is gone: no connection, a filtered host, or an executor that
		-- refuses it. The cue is baked into this bundle as base64, so write it
		-- out instead. This is the whole point of shipping the bytes.
		local httpReason = tostring(pathOrReason)
		local okBaked, Baked = pcall(require, "src.audio.baked")
		if not okBaked or not Baked then
			bundledState = { ok = false, reason = httpReason .. "; baked module unavailable", cue = spec.cue }
			return bundledState
		end

		local bakedPath, bakedInfo = Baked.materialise(spec.cue, {
			env = env,
			dir = importDirs[1],
		})

		if bakedPath then
			-- Contents changed: drop any scan taken before the file existed.
			scanCache = nil
			bundledState = {
				ok = true,
				source = "baked",
				path = bakedPath,
				existing = bakedInfo and bakedInfo.existing or false,
				bytes = bakedInfo and bakedInfo.bytes or nil,
				decoder = bakedInfo and bakedInfo.decoder or nil,
				cue = spec.cue,
				httpReason = httpReason,
			}
		else
			bundledState = {
				ok = false,
				reason = httpReason .. "; baked fallback failed: "
					.. tostring(bakedInfo and bakedInfo.error),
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

		-- The user's own uploaded file always wins.
		local scan = scanUser()
		if scan.map[id] then return scan.map[id] end

		-- Only if nothing of theirs matched, use the baked fallback.
		local state = bundledState
		if state and state.ok and state.source == "baked"
			and state.cue == id and state.path then
			return { path = state.path, valid = true, cue = id, baked = true }
		end
		return nil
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
