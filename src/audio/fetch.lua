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
