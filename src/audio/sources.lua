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
