--!optimize 2
-- src/audio/baked.lua
-- The cue that cannot fail to load.
--
-- Executors can only hand a SoundId a file that exists on disk. Every route to
-- that file has a failure mode:
--
--   * game:HttpGet  -> no connection, a filtered host, a CDN hiccup, or an
--                      executor that returns HTML instead of the media file
--   * user drops it -> they have not, or they named it something we miss
--   * rbxassetid    -> third-party audio was privatised in 2022
--
-- So the bytes ship inside the bundle itself, base64-encoded, and are written
-- out with base64decode + writefile on first run. The script that is already
-- running cannot fail to download itself.
--
-- Cost: ~43 kB of Lua source. That is a deliberate trade - a cue that always
-- plays is worth more than a small file.
--
-- Ordering rule: a user's own file still wins. This is what plays when nothing
-- else is available, not a replacement for the user's choice.
local Base64 = require("src.audio.base64")

local M = {}

local MODULES = {
	return_by_death = "src.audio.data.cue_return_by_death",
}

local loaded = {}

-- Returns the baked payload table for a cue, or nil if there is none.
function M.payload(cueId)
	if loaded[cueId] ~= nil then
		return loaded[cueId] or nil
	end
	local moduleName = MODULES[cueId]
	if not moduleName then
		loaded[cueId] = false
		return nil
	end
	local ok, data = pcall(require, moduleName)
	if not ok or type(data) ~= "table" or type(data.data) ~= "string" then
		loaded[cueId] = false
		return nil
	end
	loaded[cueId] = data
	return data
end

function M.has(cueId)
	return M.payload(cueId) ~= nil
end

function M.list()
	local out = {}
	for cueId in pairs(MODULES) do out[#out + 1] = cueId end
	table.sort(out)
	return out
end

-- Decode a baked cue. Returns bytes, info.
function M.decode(cueId, env)
	local payload = M.payload(cueId)
	if not payload then return nil, { error = "no baked payload for " .. tostring(cueId) } end

	local bytes, how = Base64.decodePortable(payload.data, env)
	if not bytes then
		return nil, { error = "base64 decode failed: " .. tostring(how) }
	end

	local ok, verifyErr = Base64.verify(bytes, payload.format)
	if not ok then
		return nil, { error = verifyErr }
	end

	-- The generated module records the payload size; a mismatch means the base64
	-- was truncated in transit (a copy-paste, a bad merge) and should not be
	-- written to disk as if it were fine.
	if payload.bytes and #bytes ~= payload.bytes then
		return nil, {
			error = string.format("payload size %d != expected %d", #bytes, payload.bytes),
		}
	end

	return bytes, {
		format = payload.format,
		sampleRate = payload.sampleRate,
		duration = payload.duration,
		bytes = #bytes,
		decoder = how,
		sha256 = payload.sha256,
	}
end

-- Write the baked cue to disk, once. Returns path, info.
-- The file is only written when it is missing or the wrong size, so a valid
-- copy is never rewritten on every launch.
function M.materialise(cueId, opts)
	opts = opts or {}
	local env = opts.env
	local dir = (opts.dir or "return-by-death/audio/import"):gsub("/+$", "")
	local payload = M.payload(cueId)
	if not payload then return nil, { error = "no baked payload for " .. tostring(cueId) } end

	local function global(name)
		if env and type(env[name]) == "function" then return env[name] end
		local ok, value = pcall(function() return _G[name] end)
		if ok and type(value) == "function" then return value end
		return nil
	end

	local writefile = global("writefile")
	local isfile = global("isfile")
	local makepath = global("makefolder")
	local readfile = global("readfile")

	if type(writefile) ~= "function" then
		return nil, { error = "no writefile (executor function unavailable)" }
	end

	-- Create the import folder tree before writing into it.
	if type(makepath) == "function" then
		local acc = {}
		for part in dir:gmatch("[^/]+") do
			acc[#acc + 1] = part
			pcall(makepath, table.concat(acc, "/"))
		end
	end

	local bytes, info = M.decode(cueId, env)
	if not bytes then return nil, info end

	-- Deliberately not a cue name: it must not match an alias, or it would show
	-- up in the import scan and could outrank a file the user supplied.
	local name = (opts.name or "rbd_fallback_audio") .. "." .. (payload.format or "ogg")
	local path = dir .. "/" .. name

	-- Already there and the right size: do not touch the disk.
	if type(isfile) == "function" then
		local okExists, exists = pcall(isfile, path)
		if okExists and exists == true and not opts.force then
			if type(readfile) == "function" then
				local okRead, existing = pcall(readfile, path)
				if okRead and existing == bytes then
					info.existing = true
					info.path = path
					return path, info
				end
			end
		end
	end

	local okWrite, writeErr = pcall(writefile, path, bytes)
	if not okWrite then
		return nil, { error = "writefile failed: " .. tostring(writeErr) }
	end

	info.existing = false
	info.path = path
	return path, info
end

function M.describe(cueId)
	local payload = M.payload(cueId)
	if not payload then return "no baked audio for " .. tostring(cueId) end
	return string.format(
		"baked %s: %.3fs at %d Hz, %d bytes, sha256 %s",
		payload.format or "?", payload.duration or 0,
		payload.sampleRate or 0, payload.bytes or 0,
		tostring(payload.sha256 or "?"):sub(1, 12)
	)
end

return M
