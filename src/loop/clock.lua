--!optimize 2
-- src/loop/clock.lua
-- A monotonic, *rewindable* world clock.
--
-- Return by Death is a rewind, not a reset: when the loop restarts the clock
-- snaps back to the checkpoint timestamp and keeps ticking from there. The
-- clock also counts iterations so every log line can be stamped
-- "Loop 4 · 00:12.4".
local M = {}
local Clock = {}
Clock.__index = Clock

function M.new(opts)
	opts = opts or {}
	return setmetatable({
		base = opts.start or 0,     -- world seconds at iteration start
		elapsed = 0,                -- seconds since this iteration began
		iteration = opts.iteration or 1,
		speed = opts.speed or 1,
		paused = false,
		rewinds = 0,
		history = {},
	}, Clock)
end

function Clock:now()
	return self.base + self.elapsed * self.speed
end

-- Seconds since the current iteration started (real-ish, speed-scaled).
function Clock:iterationTime()
	return self.elapsed * self.speed
end

function Clock:tick(dt)
	if self.paused or not dt or dt <= 0 then return self:now() end
	self.elapsed = self.elapsed + dt
	return self:now()
end

-- Snap the clock back to a checkpoint timestamp. This is the core rewind.
function Clock:rewind(toWorldSeconds)
	local prev = self:now()
	self.base = toWorldSeconds or self.base
	self.elapsed = 0
	self.iteration = self.iteration + 1
	self.rewinds = self.rewinds + 1
	self.history[#self.history + 1] = { from = prev, to = self.base, iteration = self.iteration }
	return self:now()
end

function Clock:stamp()
	local t = self:iterationTime()
	return string.format("Loop %d · %02d:%04.1f", self.iteration, math.floor(t / 60), t % 60)
end

function Clock:pause() self.paused = true end
function Clock:resume() self.paused = false end
function Clock:setSpeed(speed) self.speed = math.max(0, speed or 1) end

function Clock:snapshot()
	return {
		base = self.base,
		elapsed = self.elapsed,
		iteration = self.iteration,
		rewinds = self.rewinds,
	}
end

return M
