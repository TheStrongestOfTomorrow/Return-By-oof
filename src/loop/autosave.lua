--!optimize 2
-- src/loop/autosave.lua
-- Save points that advance on their own.
--
-- This is canon: Subaru does not choose where the save point is. It moves
-- forward when the story moves forward, and he only finds out later. So the
-- loop keeps a rolling history of positions, and every interval it appends the
-- current one - but only if you actually moved, otherwise standing still in a
-- corner would silently overwrite the save point you need.
--
-- A small idea with one genuinely important consequence: after a rapid death
-- spiralling into the same spot, the *previous* save point is still there, and
-- rolling back one slot is how you escape. That is the "death loop" rescue.
--
-- Pure Lua; the caller supplies a sampler. Fully testable.
local M = {}

local Autosave = {}
Autosave.__index = Autosave

function M.create(opts)
	opts = opts or {}
	local history = opts.history or {}

	local self = setmetatable({
		interval = opts.interval or 30,
		maxHistory = opts.maxHistory or 10,
		minMove = opts.minMove or 5,
		history = history,
		index = opts.index or #history,
		countdown = opts.interval or 30,
		enabled = opts.enabled ~= false,
		paused = false,
		saves = 0,
		lastReason = nil,
	}, Autosave)

	return self
end

local function distance(a, b)
	if not (a and b) then return nil end
	if a.x and b.x then
		local dx, dy, dz = a.x - b.x, (a.y or 0) - (b.y or 0), (a.z or 0) - (b.z or 0)
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end
	return nil
end

-- Store a position. Returns true if it was actually recorded.
function Autosave:record(pos, opts)
	opts = opts or {}
	if not self.enabled then return false end
	if not pos then return false end

	local current = self.history[self.index]
	if current and self.minMove and not opts.force then
		local d = distance(pos, current)
		-- Unknown geometry (no x/y/z): fall back to always accepting.
		if d and d < self.minMove then
			self.lastReason = "too close to the previous save point"
			return false
		end
	end

	-- Appending past the end trims the oldest, so the history stays bounded.
	self.index = self.index + 1
	self.history[self.index] = pos

	while #self.history > self.maxHistory do
		table.remove(self.history, 1)
		self.index = self.index - 1
	end

	if self.index < 1 then self.index = 1 end

	self.saves = self.saves + 1
	self.countdown = self.interval
	self.lastReason = opts.reason or "autosave"
	return true
end

function Autosave:current()
	return self.history[self.index]
end

function Autosave:previous(n)
	local idx = self.index - (n or 1)
	if idx < 1 then return nil end
	return self.history[idx]
end

-- Step back one save point. This is the escape hatch from a death loop.
function Autosave:rollback(amount)
	if #self.history == 0 then return false end
	local target = math.max(1, self.index - (amount or 1))
	if target == self.index then return false end
	self.index = target
	self.lastReason = "rolled back to an earlier save point"
	return true
end

function Autosave:info()
	return self.index, #self.history
end

function Autosave:label()
	return string.format("%d/%d", self.index, #self.history)
end

-- Advance the clock. Returns true on the tick that a save happened.
-- sampler() must return a position table or nil.
function Autosave:tick(dt, sampler)
	if not self.enabled or self.paused then return false end
	self.countdown = self.countdown - (dt or 0)
	if self.countdown > 0 then return false end

	self.countdown = self.interval

	local pos = sampler and sampler() or nil
	if not pos then
		self.lastReason = "no position to sample"
		return false
	end

	return self:record(pos, { reason = "interval" })
end

function Autosave:reset()
	self.history = {}
	self.index = 0
	self.countdown = self.interval
	self.saves = 0
	self.lastReason = nil
	return true
end

function Autosave:setEnabled(value)
	self.enabled = value ~= false
	return self.enabled
end

function Autosave:setInterval(seconds)
	self.interval = math.max(1, tonumber(seconds) or self.interval)
	return self.interval
end

function Autosave:pause() self.paused = true; return true end
function Autosave:resume() self.paused = false; return true end

function Autosave:describe()
	local i, total = self:info()
	if total == 0 then return "no save points yet" end
	return string.format("save point %d of %d (%ds interval)", i, total, self.interval)
end

M.Autosave = Autosave
return M
