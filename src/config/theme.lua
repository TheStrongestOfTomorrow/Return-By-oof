--!optimize 2
-- src/config/theme.lua
-- Colour ramp for the workbench. The palette is pulled from the show: dry
-- blood crimson, warm bone, and the violet-black of the Witch's shadow.
local M = {}

M.THEMES = {
	witch_red = {
		id = "witch_red",
		name = "Witch Red",
		windowBg = { 14, 10, 16 },
		panel = { 22, 16, 24 },
		panelAlt = { 30, 22, 33 },
		border = { 58, 34, 44 },
		text = { 232, 222, 226 },
		textDim = { 158, 140, 150 },
		accent = { 196, 32, 58 },
		accentAlt = { 128, 22, 84 },
		success = { 96, 186, 132 },
		warning = { 214, 158, 62 },
		danger = { 226, 58, 74 },
		shadow = { 6, 0, 4 },
		vignette = { 8, 0, 2 },
	},
	shadow = {
		id = "shadow",
		name = "Witch's Shadow",
		windowBg = { 8, 8, 12 },
		panel = { 16, 16, 22 },
		panelAlt = { 24, 24, 32 },
		border = { 40, 40, 56 },
		text = { 214, 214, 228 },
		textDim = { 130, 130, 150 },
		accent = { 122, 88, 200 },
		accentAlt = { 48, 34, 92 },
		success = { 96, 176, 168 },
		warning = { 204, 176, 96 },
		danger = { 200, 72, 120 },
		shadow = { 2, 2, 6 },
		vignette = { 4, 0, 8 },
	},
	bone = {
		id = "bone",
		name = "Bone",
		windowBg = { 226, 220, 210 },
		panel = { 240, 235, 226 },
		panelAlt = { 214, 206, 194 },
		border = { 172, 160, 148 },
		text = { 38, 32, 34 },
		textDim = { 104, 96, 96 },
		accent = { 152, 26, 44 },
		accentAlt = { 92, 70, 64 },
		success = { 62, 132, 92 },
		warning = { 176, 130, 44 },
		danger = { 176, 40, 56 },
		shadow = { 150, 142, 132 },
		vignette = { 40, 20, 20 },
	},
	blood_moon = {
		id = "blood_moon",
		name = "Blood Moon",
		windowBg = { 20, 8, 10 },
		panel = { 32, 12, 16 },
		panelAlt = { 44, 18, 22 },
		border = { 82, 30, 36 },
		text = { 244, 226, 220 },
		textDim = { 172, 140, 136 },
		accent = { 232, 76, 48 },
		accentAlt = { 140, 30, 30 },
		success = { 110, 176, 120 },
		warning = { 226, 168, 70 },
		danger = { 255, 70, 60 },
		shadow = { 10, 2, 2 },
		vignette = { 20, 0, 0 },
	},
}

M.DEFAULT = "witch_red"

function M.get(id)
	return M.THEMES[id] or M.THEMES[M.DEFAULT]
end

function M.ids()
	local out = {}
	for id in pairs(M.THEMES) do out[#out + 1] = id end
	table.sort(out)
	return out
end

return M
