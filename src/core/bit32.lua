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
