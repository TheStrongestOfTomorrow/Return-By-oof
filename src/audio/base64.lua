--!optimize 2
-- src/audio/base64.lua
-- Base64 encode/decode in pure Lua.
--
-- Executors ship base64decode(), but not all of them, and the versions differ
-- (some return a buffer, some choke on whitespace). The baked cue has to decode
-- on every executor, so this module is the fallback and the reference.
--
-- Bitwise work goes through src/core/bit32 because Lua 5.3 syntax (~ << >>) is a
-- parse error in Luau and absent on LuaJIT 2.0. See AGENT.md 3.1.
local Bit = require("src.core.bit32")

local M = {}

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Built once: char -> 0..63. A 256-entry array is far faster than :find().
local DECODE = {}
for i = 1, #ALPHABET do
	DECODE[ALPHABET:sub(i, i)] = i - 1
end

function M.encode(data)
	if type(data) ~= "string" then return nil end
	local out = {}
	local length = #data
	for i = 1, length, 3 do
		local a = data:byte(i) or 0
		local b = data:byte(i + 1)
		local c = data:byte(i + 2)
		local triple = a * 65536 + (b or 0) * 256 + (c or 0)

		local n1 = math.floor(triple / 262144) % 64
		local n2 = math.floor(triple / 4096) % 64
		local n3 = math.floor(triple / 64) % 64
		local n4 = triple % 64

		out[#out + 1] = ALPHABET:sub(n1 + 1, n1 + 1)
		out[#out + 1] = ALPHABET:sub(n2 + 1, n2 + 1)
		out[#out + 1] = b and ALPHABET:sub(n3 + 1, n3 + 1) or "="
		out[#out + 1] = c and ALPHABET:sub(n4 + 1, n4 + 1) or "="
	end
	return table.concat(out)
end

-- Whitespace is skipped rather than rejected: the baked modules are wrapped at
-- 96 columns for readability, and concatenation happens at load, but a stray
-- newline should never be fatal.
function M.decode(text)
	if type(text) ~= "string" then return nil, "not a string" end

	local out = {}
	local buffer, bits = 0, 0
	local bad = nil

	for i = 1, #text do
		local ch = text:sub(i, i)
		if ch == "=" then
			break
		end
		local value = DECODE[ch]
		if value == nil then
			-- Ignore line breaks and spaces; anything else is corruption.
			if ch ~= "\n" and ch ~= "\r" and ch ~= " " and ch ~= "\t" then
				bad = string.format("invalid base64 character %q at %d", ch, i)
				break
			end
		else
			buffer = buffer * 64 + value
			bits = bits + 6
			if bits >= 8 then
				bits = bits - 8
				local shift = 2 ^ bits
				local byte = math.floor(buffer / shift) % 256
				buffer = buffer % shift
				out[#out + 1] = string.char(byte)
			end
		end
	end

	if bad then return nil, bad end
	return table.concat(out)
end

-- Prefer the executor's own decoder when it exists and behaves, but never trust
-- it blindly: a buffer return value or a nil both mean "use ours".
function M.decodePortable(text, env)
	local fn = nil
	if env and type(env.base64decode) == "function" then
		fn = env.base64decode
	else
		local ok, global = pcall(function() return _G.base64decode end)
		if ok and type(global) == "function" then fn = global end
	end

	if fn then
		local ok, result = pcall(fn, text)
		if ok and type(result) == "string" and #result > 0 then
			return result, "executor"
		end
	end

	local decoded, err = M.decode(text)
	if not decoded then return nil, err end
	return decoded, "pure-lua"
end

-- Is the decoded payload actually the container we expect? A truncated decode
-- would otherwise be written to disk and rejected on every later run.
function M.verify(decoded, format)
	if type(decoded) ~= "string" or #decoded < 4 then
		return false, "decoded payload is too short"
	end
	local head = decoded:sub(1, 4)
	if format == "ogg" then
		if head ~= "OggS" then
			return false, "not an Ogg stream (got " .. string.format("%q", head) .. ")"
		end
		return true
	end
	if format == "wav" then
		if decoded:sub(1, 4) ~= "RIFF" then return false, "not a WAV (RIFF)" end
		return true
	end
	return true
end

M.Bit = Bit
return M
