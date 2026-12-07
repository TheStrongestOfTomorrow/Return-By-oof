--!optimize 2
-- mods/themes.lua
-- Theme definitions are re-exported from src/config/theme.lua so a mod author
-- has one documented place to add palettes.
local Theme = require("src.config.theme")

local M = {}

function M.list()
	local out = {}
	local ids = Theme.ids()
	for i = 1, #ids do
		out[i] = Theme.get(ids[i])
	end
	return out
end

function M.get(id)
	return Theme.get(id)
end

return M
