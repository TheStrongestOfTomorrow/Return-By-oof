--!optimize 2
-- src/audio/assetcache.lua
-- Renders cues to WAV on disk and hands back getcustomasset() URIs.
--
-- WHY THIS EXISTS (read this before "improving" it):
--
--   1. Roblox made all third-party audio longer than 6 seconds private on
--      2022-03-22. A hardcoded rbxassetid:// pointing at somebody's Re:Zero rip
--      simply does not play in your experience, and silently returns nothing.
--   2. Return by Death must work with no server and no upload step, so the
--      sound has to be produced locally. src/audio/synth + src/audio/cues do
--      that; this module is the bridge to the client.
--
-- The pipeline is the one chess-rblx uses for piece images:
--
--   makefolder(cacheDir)
--     -> isfile(path) ? getcustomasset(path) : (HttpGet wav | synth wav)
--        -> writefile(path, bytes)
--        -> getcustomasset(path) -> SoundId
--
-- Each cue gets its own file plus a small .json sidecar so a warm cache never
-- re-synthesises anything. Rendering happens off the main thread where possible.
local Synth = require("src.audio.synth")

local M = {}

M.DEFAULT_DIR = "return-by-death/audio"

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

	local uris = {}
	local meta = {}
	local pending = {}
	local folderReady = false
	local stats = { synthesized = 0, cached = 0, failed = 0, bytes = 0 }

	local function ensureDirs()
		if folderReady or not supported then return end
		local acc = {}
		for part in cacheDir:gmatch("[^/]+") do
			acc[#acc + 1] = part
			local path = table.concat(acc, "/")
			local exists = false
			if type(isfolder) == "function" then
				local ok, res = pcall(isfolder, path)
				exists = ok and res == true
			end
			if not exists then pcall(makefolder, path) end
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

	-- Build one cue from code and persist it. Returns uri or nil.
	local function synthesize(id, info)
		local Cues = require("src.audio.cues")
		if not Cues.exists(id) then return nil, "unknown cue" end
		ensureDirs()
		local buf = Cues.build(id)
		if not buf then return nil, "render failed" end
		local wav = Synth.toWav(buf, opts.sampleRate or Synth.SAMPLE_RATE)
		local ok, writeErr = pcall(writefile, cuePath(id), wav)
		if not ok then
			return nil, "writefile failed: " .. tostring(writeErr)
		end
		stats.synthesized = stats.synthesized + 1
		stats.bytes = stats.bytes + #wav
		-- Sidecar metadata: duration + loop flag, so a warm cache is instant.
		local sidecar = Synth and string.format(
			'{"cue":"%s","sampleRate":%d,"samples":%d,"loop":%s}',
			id, opts.sampleRate or Synth.SAMPLE_RATE, #buf, tostring((info and info.loop) == true)
		) or nil
		if sidecar then pcall(writefile, metaPath(id), sidecar) end
		return uriFor(cuePath(id))
	end

	local loader = {
		supported = supported,
		cacheDir = cacheDir,
		uris = uris,
	}

	function loader.stats() return stats end
	function loader.isReady(id) return uris[id] ~= nil end

	-- Load a cue, using the disk cache when possible. Non-blocking by default.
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
			local path = cuePath(id)
			local uri
			if not forceRefresh and fileExists(path) then
				uri = uriFor(path)
				if uri then stats.cached = stats.cached + 1 end
			end
			if not uri then
				local Cues = require("src.audio.cues")
				local info = Cues.INFO[id]
				uri = synthesize(id, info)
			end
			pending[id] = nil
			if uri then
				uris[id] = uri
			else
				stats.failed = stats.failed + 1
			end
			if callback then pcall(callback, uri, id) end
			return uri
		end

		if opts.sync then
			return run()
		end
		spawn(run)
		return nil
	end

	-- Preload the eager set; `done` fires once the whole batch has resolved.
	function loader.warm(ids, done)
		ids = ids or {}
		local remaining = #ids
		if remaining == 0 then
			if done then pcall(done, uris) end
			return true
		end
		for i = 1, #ids do
			loader.load(ids[i], function(uri, id)
				remaining = remaining - 1
				if remaining <= 0 and done then
					pcall(done, uris, stats)
				end
				_ = uri
				_ = id
			end)
		end
		return true
	end

	function loader.uri(id)
		return uris[id]
	end

	-- Wipe the generated cache (useful when the cue definitions change).
	function loader.clear()
		for id in pairs(uris) do
			uris[id] = nil
		end
		for _, id in ipairs(opts.known or {}) do
			pcall(writefile, cuePath(id), "")
		end
	end

	return loader
end

return M
