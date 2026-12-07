--!optimize 2
-- mods/registry.lua
-- Runtime registry for themes, sound profiles, and death tables, so a mod can
-- add content without editing src/.
local Themes = require("mods.themes")
local Presets = require("mods.presets")

local M = {}

local themeMap, themeOrder = {}, {}
local presetMap, presetOrder = {}, {}
local deathMap, deathOrder = {}, {}
local hookMap = {}

local function registerThemeImpl(theme)
	if type(theme) ~= "table" or type(theme.id) ~= "string" then
		return false, "theme requires a string id"
	end
	if not themeMap[theme.id] then
		themeOrder[#themeOrder + 1] = theme.id
	end
	themeMap[theme.id] = theme
	return true
end

local function registerPresetImpl(preset)
	if type(preset) ~= "table" or type(preset.id) ~= "string" then
		return false, "preset requires a string id"
	end
	if not presetMap[preset.id] then
		presetOrder[#presetOrder + 1] = preset.id
	end
	presetMap[preset.id] = preset
	return true
end

local function registerDeathImpl(death)
	if type(death) ~= "table" or type(death.id) ~= "string" then
		return false, "death requires a string id"
	end
	if not deathMap[death.id] then
		deathOrder[#deathOrder + 1] = death.id
	end
	deathMap[death.id] = death
	return true
end

function M.registerTheme(theme) return registerThemeImpl(theme) end
function M.registerPreset(preset) return registerPresetImpl(preset) end
function M.registerDeath(death) return registerDeathImpl(death) end

function M.on(kind, fn)
	if type(fn) ~= "function" then return end
	hookMap[kind] = hookMap[kind] or {}
	hookMap[kind][#hookMap[kind] + 1] = fn
end

function M.emitHook(kind, payload)
	local list = hookMap[kind]
	if not list then return 0 end
	local ran = 0
	for i = 1, #list do
		if pcall(list[i], payload) then ran = ran + 1 end
	end
	return ran
end

function M.getTheme(id) return themeMap[id] or themeMap[themeOrder[1]] end
function M.getPreset(id) return presetMap[id] or presetMap[presetOrder[1]] end
function M.getDeath(id) return deathMap[id] end

function M.listThemes()
	local out = {}
	for i = 1, #themeOrder do out[i] = themeMap[themeOrder[i]] end
	return out
end

function M.listPresets()
	local out = {}
	for i = 1, #presetOrder do out[i] = presetMap[presetOrder[i]] end
	return out
end

function M.listDeaths()
	local out = {}
	for i = 1, #deathOrder do out[i] = deathMap[deathOrder[i]] end
	return out
end

-- Apply a mod bundle: { themes = {...}, presets = {...}, deaths = {...} }
function M.applyMods(mods)
	if type(mods) ~= "table" then return false, "mods must be a table" end
	local applied = 0
	for _, theme in ipairs(mods.themes or {}) do
		if registerThemeImpl(theme) then applied = applied + 1 end
	end
	for _, preset in ipairs(mods.presets or {}) do
		if registerPresetImpl(preset) then applied = applied + 1 end
	end
	for _, death in ipairs(mods.deaths or {}) do
		if registerDeathImpl(death) then applied = applied + 1 end
	end
	return true, applied
end

-- Built-ins
for _, theme in ipairs(Themes.list()) do
	registerThemeImpl(theme)
end
for _, preset in ipairs(Presets.list()) do
	registerPresetImpl(preset)
end

return M
