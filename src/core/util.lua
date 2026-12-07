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
