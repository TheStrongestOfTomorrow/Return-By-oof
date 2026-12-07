--!optimize 2
-- src/core/class.lua
-- Tiny OO helper (single inheritance + mixins). Keeps subsystems consistent
-- without pulling in MiddleClass or Roblox's object model.
local M = {}

function M.create(def)
	def = def or {}
	local class = {}
	class.__index = class
	class.super = def.super
	class.__name = def.name or "Object"

	for k, v in pairs(def) do
		if k ~= "name" and k ~= "super" then
			class[k] = v
		end
	end

	if def.super then
		setmetatable(class, {
			__index = function(_, key)
				return def.super[key]
			end,
			__call = function(_, ...)
				return class.new(...)
			end,
		})
	else
		setmetatable(class, {
			__call = function(_, ...)
				return class.new(...)
			end,
		})
	end

	function class.new(...)
		local self = setmetatable({}, class)
		if type(self.init) == "function" then
			self:init(...)
		end
		return self
	end

	function class.isA(other)
		local cur = other
		while cur do
			if cur == class then return true end
			cur = cur.super
		end
		return false
	end

	function class.extend(extra)
		local merged = {}
		for k, v in pairs(def) do merged[k] = v end
		merged.super = class
		for k, v in pairs(extra or {}) do merged[k] = v end
		return M.create(merged)
	end

	return class
end

-- Copy methods from `mixin` into `class` (existing methods win unless forced).
function M.mixin(class, mixin, force)
	for k, v in pairs(mixin) do
		if force or class[k] == nil then
			class[k] = v
		end
	end
	return class
end

return M
