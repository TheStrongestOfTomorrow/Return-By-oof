--!optimize 2
-- src/util/signal.lua
-- Value container with change tracking, dirtiness, and binding helpers.
-- Distinct from core/events (which is a plain emitter): a Signal owns a value
-- and is the unit the UI subscribes to.
local M = {}
local Signal = {}
Signal.__index = Signal

function M.new(initial, opts)
	opts = opts or {}
	return setmetatable({
		value = initial,
		initial = initial,
		label = opts.label or "signal",
		compare = opts.compare or function(a, b) return a == b end,
		handlers = {},
		seq = 0,
		dirty = true,
	}, Signal)
end

function Signal:get()
	return self.value
end

function Signal:set(next, meta)
	if self.compare(self.value, next) then
		self.dirty = false
		return false, self.value
	end
	local prev = self.value
	self.value = next
	self.dirty = true
	for i = 1, #self.handlers do
		local h = self.handlers[i]
		if h then
			pcall(h.fn, next, prev, meta)
		end
	end
	return true, prev
end

function Signal:update(fn, meta)
	return self:set(fn(self.value), meta)
end

function Signal:on(fn)
	if type(fn) ~= "function" then return function() end end
	self.seq = self.seq + 1
	local token = { id = self.seq, fn = fn }
	self.handlers[#self.handlers + 1] = token
	pcall(fn, self.value, self.value, { initial = true })
	return function()
		for i = #self.handlers, 1, -1 do
			if self.handlers[i] == token then
				table.remove(self.handlers, i)
				return true
			end
		end
		return false
	end
end

function Signal:peekDirty()
	return self.dirty
end

function Signal:reset()
	return self:set(self.initial, { reset = true })
end

function Signal:bindTo(target, mapper)
	return self:on(function(v, _, meta)
		target(mapper and mapper(v) or v, meta)
	end)
end

-- A derived read-only signal: recomputed lazily, invalidated by dependencies.
function M.computed(deps, compute)
	local out = M.new(nil, { label = "computed" })
	local dirty = true
	local unsubs = {}
	for i = 1, #deps do
		unsubs[i] = deps[i]:on(function()
			dirty = true
			out.dirty = true
		end)
	end
	return setmetatable({
		get = function()
			if dirty then
				out.value = compute()
				dirty = false
			end
			return out.value
		end,
		on = function(fn)
			return out:on(function()
				dirty = true
				fn(out.get())
			end)
		end,
		dispose = function()
			for i = 1, #unsubs do pcall(unsubs[i]) end
		end,
		_signal = out,
	}, { __index = Signal })
end

M.Signal = Signal
return M
