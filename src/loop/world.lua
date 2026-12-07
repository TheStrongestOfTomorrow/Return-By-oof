--!optimize 2
-- src/loop/world.lua
-- The client-side world model that gets rewound.
--
-- IMPORTANT SCOPE NOTE: Return by Death runs entirely on the client (LocalScript
-- / executor). It cannot move real characters, damage real Humanoids, or edit
-- server-replicated state - those are server-side powers. So the "world" here is
-- a client-authoritative simulation of your session: player vitals, entities
-- you have registered, the loop timestamp, and free-form flags. Everything is
-- restored verbatim from a checkpoint on rewind.
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Util = require("src.core.util")

local M = {}
local World = {}
World.__index = World

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		vitals = { hp = 100, maxHp = 100, stamina = 100, status = "fine" },
		entities = {},
		flags = {},
		place = opts.place or "unknown",
		lastDeath = nil,
		deathsThisIteration = 0,
		iteration = 1,
	}, World)
end

function World:setPlace(place)
	self.place = tostring(place or "unknown")
end

function World:setFlag(key, value)
	self.flags[key] = value
end

function World:getFlag(key, default)
	local v = self.flags[key]
	if v == nil then return default end
	return v
end

function World:registerEntity(id, data)
	self.entities[id] = Util.copy(data or {})
	return self.entities[id]
end

function World:entity(id)
	return self.entities[id]
end

function World:setVital(key, value)
	self.vitals[key] = value
end

function World:applyDamage(amount)
	self.vitals.hp = math.max(0, (self.vitals.hp or 0) - (amount or 0))
	return self.vitals.hp
end

-- Everything that must survive a rewind, captured verbatim.
function World:snapshot()
	return {
		vitals = {
			hp = self.vitals.hp,
			maxHp = self.vitals.maxHp,
			stamina = self.vitals.stamina,
			status = self.vitals.status,
		},
		entities = Util.copy(self.entities),
		flags = Util.copy(self.flags),
		place = self.place,
		iteration = self.iteration,
	}
end

function World:restore(snapshot)
	if type(snapshot) ~= "table" then return false end
	local snap = Util.copy(snapshot)
	if type(snap.vitals) == "table" then
		self.vitals = {
			hp = snap.vitals.hp or 100,
			maxHp = snap.vitals.maxHp or 100,
			stamina = snap.vitals.stamina or 100,
			status = snap.vitals.status or "fine",
		}
	end
	self.entities = type(snap.entities) == "table" and snap.entities or {}
	self.flags = type(snap.flags) == "table" and snap.flags or {}
	self.place = snap.place or self.place
	self.deathsThisIteration = 0
	return true
end

function World:advanceIteration(n)
	self.iteration = self.iteration + (n or 1)
end

function World:hashWorld()
	return Bit.hex(Bit.fnv1a(Json.encode(self:snapshot())))
end

return M
