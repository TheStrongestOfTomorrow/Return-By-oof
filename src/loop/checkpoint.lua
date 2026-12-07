--!optimize 2
-- src/loop/checkpoint.lua
-- Save points. A checkpoint captures a *verbatim snapshot* of the world model
-- plus the clock stamp, so the rewind restores exactly what Subaru remembers
-- waking up to - same people, same positions, same minute of the morning.
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Util = require("src.core.util")

local M = {}
local Checkpoint = {}
Checkpoint.__index = Checkpoint

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		slots = {},        -- id -> checkpoint
		order = {},        -- insertion order of ids
		activeId = nil,
		maxSlots = opts.maxSlots or 8,
		seq = 0,
		prefix = opts.labelPrefix or "Loop",
	}, Checkpoint)
end

-- snapshot = any JSON-able table describing the world.
function Checkpoint:save(snapshot, opts)
	opts = opts or {}
	self.seq = self.seq + 1
	local encoded = Json.encode(snapshot or {})
	local id = opts.id or string.format("cp-%03d", self.seq)
	local cp = {
		id = id,
		seq = self.seq,
		label = opts.label or (self.prefix .. " " .. tostring(self.seq)),
		createdAt = opts.createdAt or 0,
		worldTime = opts.worldTime or 0,
		iteration = opts.iteration or 1,
		snapshot = snapshot or {},
		hash = Bit.hex(Bit.fnv1a(encoded)),
		bytes = #encoded,
	}
	if not self.slots[id] then
		self.order[#self.order + 1] = id
	end
	self.slots[id] = cp
	self.activeId = id
	-- Evict oldest non-active slots past the cap.
	while #self.order > self.maxSlots do
		local removed = table.remove(self.order, 1)
		self.slots[removed] = nil
	end
	return cp
end

function Checkpoint:get(id)
	return self.slots[id or self.activeId]
end

function Checkpoint:active()
	return self.slots[self.activeId]
end

function Checkpoint:list()
	local out = {}
	for i = 1, #self.order do
		local cp = self.slots[self.order[i]]
		if cp then out[#out + 1] = cp end
	end
	return out
end

function Checkpoint:remove(id)
	if not self.slots[id] then return false end
	self.slots[id] = nil
	for i = #self.order, 1, -1 do
		if self.order[i] == id then table.remove(self.order, i) end
	end
	if self.activeId == id then
		self.activeId = self.order[#self.order]
	end
	return true
end

function Checkpoint:setActive(id)
	if not self.slots[id] then return false end
	self.activeId = id
	return true
end

-- Deep-copy the active snapshot so callers cannot mutate history.
function Checkpoint:restore()
	local cp = self:active()
	if not cp then return nil, "no active checkpoint" end
	return Util.copy(cp.snapshot), cp
end

function Checkpoint:toTable()
	return {
		activeId = self.activeId,
		seq = self.seq,
		slots = self:list(),
	}
end

return M
