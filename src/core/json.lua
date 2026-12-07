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
