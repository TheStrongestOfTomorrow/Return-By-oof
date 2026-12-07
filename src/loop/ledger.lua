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
