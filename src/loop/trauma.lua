--!optimize 2
-- src/loop/trauma.lua
-- Psychological accounting.
--
-- Two coupled meters make the ability feel like a curse rather than a rewind
-- button:
--
--   trauma  - cumulative. Deaths stack it, rest barely touches it, and it
--             decays only slowly between loops (memoryScale).
--   will    - the ability to keep going. Deaths drain it; surviving slowly
--             restores it. At zero, breakdown: ghost deaths, warped vision,
--             and the loop still runs whether you want it to or not.
local Util = require("src.core.util")

local M = {}
local Trauma = {}
Trauma.__index = Trauma

function M.new(opts)
	opts = opts or {}
	local cfg = opts.config or {}
	return setmetatable({
		trauma = 0,
		will = cfg.start or 100,
		maxWill = cfg.max or 100,
		cfg = cfg,
		breakdown = false,
		warned = false,
		peakTrauma = 0,
		totalDrained = 0,
	}, Trauma)
end

-- Cost of dying once more at `iteration`, scaled by severity.
function Trauma:deathCost(severity, iteration)
	local base = self.cfg.deathCostBase or 6
	local per = self.cfg.deathCostPerIteration or 1.4
	local depth = math.max(0, (iteration or 1) - 1)
	return (base + per * depth) * (0.6 + (severity or 0.5))
end

-- Apply a death. Returns { willCost, traumaGain, brokeDown }.
function Trauma:onDeath(severity, iteration)
	severity = Util.clamp(severity or 0.5, 0, 1)
	local cost = self:deathCost(severity, iteration)
	local gain = severity * (self.cfg.maxPerIteration or 1.0)

	self.trauma = self.trauma + gain
	if self.trauma > self.peakTrauma then self.peakTrauma = self.trauma end

	local prevWill = self.will
	self.will = Util.clamp(self.will - cost, 0, self.maxWill)
	self.totalDrained = self.totalDrained + (prevWill - self.will)

	local broke = false
	if self.will <= (self.cfg.breakdownAt or 12) and not self.breakdown then
		self.breakdown = true
		broke = true
	end
	return { willCost = prevWill - self.will, traumaGain = gain, brokeDown = broke }
end

-- One loop boundary: partial trauma amnesia, no will change.
function Trauma:onLoop()
	self.trauma = self.trauma * (self.cfg.memoryScale or 0.65)
	self.breakdown = self.will <= (self.cfg.breakdownAt or 12)
	return self.trauma
end

-- Surviving restores will slowly.
function Trauma:recover(seconds)
	local per = self.cfg.recoveryPerSecond or 0.35
	self.will = Util.clamp(self.will + per * (seconds or 0), 0, self.maxWill)
	if self.will > (self.cfg.warnAt or 25) then
		self.warned = false
	end
	if self.will > (self.cfg.breakdownAt or 12) then
		self.breakdown = false
	end
	return self.will
end

function Trauma:willRatio()
	return self.will / math.max(self.maxWill, 1)
end

-- 0..1 mood used by the UI to tint things.
function Trauma:mood()
	local w = self:willRatio()
	local t = Util.clamp(self.trauma / 10, 0, 1)
	return Util.clamp(1 - (0.6 * (1 - w) + 0.4 * t), 0, 1)
end

function Trauma:shouldWarn()
	if self.will <= (self.cfg.warnAt or 25) and not self.warned then
		self.warned = true
		return true
	end
	return false
end

-- Should this death be a "ghost" that the world never sees?
function Trauma:isGhost(severity)
	if not self.breakdown then return false end
	return (severity or 0) < (self.cfg.ghostThreshold or 0.15) + 0.5
end

function Trauma:snapshot()
	return {
		trauma = self.trauma,
		peakTrauma = self.peakTrauma,
		will = self.will,
		maxWill = self.maxWill,
		totalDrained = self.totalDrained,
		breakdown = self.breakdown,
		mood = self:mood(),
	}
end

return M
