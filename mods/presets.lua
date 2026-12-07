--!optimize 2
-- mods/presets.lua
-- Difficulty / mood presets. A preset is a patch over the default config, so
-- adding one never requires touching src/config/defaults.lua.
local M = {}

local PRESETS = {
	{
		id = "casual",
		name = "Casual Loop",
		description = "Cheap deaths, kind will meter. Good for exploring the HUD.",
		patch = {
			will = { deathCostBase = 3, deathCostPerIteration = 0.6, start = 100 },
			trauma = { memoryScale = 0.8 },
			death = { holdSeconds = 1.2 },
			loop = { tabooEnabled = true },
		},
	},
	{
		id = "canon",
		name = "Canon (Re:Zero)",
		description = "Deaths hurt, will runs out, and the taboo is always listening.",
		patch = {
			will = { deathCostBase = 6, deathCostPerIteration = 1.4, start = 100 },
			trauma = { memoryScale = 0.65 },
			loop = { tabooEnabled = true },
			audio = { musicVolume = 0.5 },
		},
	},
	{
		id = "brutal",
		name = "Brutal",
		description = "Three deaths and you are broken. Ghost deaths, constant dread.",
		patch = {
			will = { deathCostBase = 12, deathCostPerIteration = 2.6, start = 60, breakdownAt = 20 },
			trauma = { memoryScale = 0.5 },
			death = { holdSeconds = 2.4 },
			audio = { musicVolume = 0.6, sfxVolume = 1.0 },
		},
	},
	{
		id = "ghost",
		name = "Ghost Play",
		description = "Silent dread, no audio, maximum memory. For writing/streaming.",
		patch = {
			audio = { enabled = false },
			ui = { deathVignette = false },
			will = { deathCostBase = 4 },
		},
	},
}

function M.list()
	local out = {}
	for i = 1, #PRESETS do out[i] = PRESETS[i] end
	return out
end

function M.get(id)
	for i = 1, #PRESETS do
		if PRESETS[i].id == id then return PRESETS[i] end
	end
	return PRESETS[1]
end

return M
