--!optimize 2
-- src/core/events.lua
-- Minimal synchronous event emitter. No Roblox dependencies.
--
-- Handlers are stored in insertion order and invoked with pcall, so a broken
-- listener can never take down a loop transition. `emit` returns the number of
-- handlers that ran without error.
local M = {}
M.__index = M

function M.new(name)
	return setmetatable({ name = name or "events", handlers = {}, seq = 0 }, M)
end

function M:on(event, fn)
	if type(fn) ~= "function" then
		return function() end
	end
	self.seq = self.seq + 1
	local list = self.handlers[event]
	if not list then
		list = {}
		self.handlers[event] = list
	end
	local token = { id = self.seq, fn = fn, event = event }
	list[#list + 1] = token
	return function()
		self:off(token)
	end
end

function M:once(event, fn)
	local conn
	conn = self:on(event, function(...)
		if conn then conn() end
		conn = nil
		return fn(...)
	end)
	return conn
end

-- off(token) removes a subscription by token; off(event, fn) by function.
function M:off(token, fn)
	if type(token) == "table" and token.event then
		local list = self.handlers[token.event]
		if not list then return false end
		for i = #list, 1, -1 do
			if list[i] == token then
				table.remove(list, i)
				return true
			end
		end
		return false
	end
	local list = self.handlers[token]
	if not list or type(fn) ~= "function" then return false end
	for i = #list, 1, -1 do
		if list[i].fn == fn then
			table.remove(list, i)
			return true
		end
	end
	return false
end

function M:emit(event, payload)
	local list = self.handlers[event]
	local ran = 0
	if not list then return ran end
	-- Iterate a snapshot so handlers may unsubscribe during dispatch.
	local snapshot = {}
	for i = 1, #list do snapshot[i] = list[i] end
	for i = 1, #snapshot do
		local token = snapshot[i]
		local ok, err = pcall(token.fn, payload)
		if ok then
			ran = ran + 1
		elseif type(warn) == "function" then
			warn("[rbd.events] handler failed on '" .. tostring(event) .. "': " .. tostring(err))
		end
	end
	return ran
end

function M:listenerCount(event)
	local list = self.handlers[event]
	return list and #list or 0
end

function M:clear()
	self.handlers = {}
end

return M
