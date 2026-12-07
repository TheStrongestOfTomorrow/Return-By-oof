--!optimize 2
-- src/config/deaths.lua
-- The death catalogue. Everything Return-by-Death can recognise, along with
-- how it should feel, sound, and be remembered.
--
-- `id`          stable key used by the ledger and analytics
-- `label`       display name
-- `severity`    0..1, drives trauma + will cost
-- `cue`         audio cue played on trigger
-- `hold`        seconds the death beat lasts
-- `descriptor`  the short flavour line the ledger stores
-- `tags`        free-form grouping for stats ("environmental", "combat", ...)
local M = {}

M.DEATHS = {
	fall = {
		id = "fall", label = "Fatal Fall", severity = 0.6, cue = "death",
		hold = 1.9, descriptor = "there was no ground left", tags = { "environmental" },
	},
	drown = {
		id = "drown", label = "Drowning", severity = 0.75, cue = "death",
		hold = 2.6, descriptor = "the water did not let go", tags = { "environmental" },
	},
	fire = {
		id = "fire", label = "Burned", severity = 0.8, cue = "death",
		hold = 2.0, descriptor = "the heat arrived before the pain", tags = { "environmental", "magic" },
	},
	freeze = {
		id = "freeze", label = "Frozen", severity = 0.7, cue = "death",
		hold = 2.8, descriptor = "everything went quiet and white", tags = { "environmental", "magic" },
	},
	blade = {
		id = "blade", label = "Cut Down", severity = 0.7, cue = "death",
		hold = 1.7, descriptor = "it was over before it registered", tags = { "combat" },
	},
	crush = {
		id = "crush", label = "Crushed", severity = 0.9, cue = "heart_crush",
		hold = 2.2, descriptor = "something closed around everything at once", tags = { "combat", "witch" },
	},
	explosion = {
		id = "explosion", label = "Blown Apart", severity = 0.85, cue = "death",
		hold = 2.1, descriptor = "the world became light and noise", tags = { "combat" },
	},
	poison = {
		id = "poison", label = "Poisoned", severity = 0.5, cue = "death",
		hold = 3.0, descriptor = "slow, and then all at once", tags = { "combat" },
	},
	beasts = {
		id = "beasts", label = "Devoured", severity = 1.0, cue = "heart_crush",
		hold = 3.2, descriptor = "teeth everywhere, and laughter", tags = { "combat", "witch" },
	},
	taboo = {
		id = "taboo", label = "Taboo", severity = 1.0, cue = "heart_crush",
		hold = 2.4, descriptor = "the hand closed around the heart", tags = { "witch", "ability" },
	},
	unknown = {
		id = "unknown", label = "Gone", severity = 0.5, cue = "death",
		hold = 1.6, descriptor = "no explanation, only the reset", tags = { "unknown" },
	},
}

M.ORDER = {
	"fall", "drown", "fire", "freeze", "blade",
	"crush", "explosion", "poison", "beasts", "taboo", "unknown",
}

function M.get(id)
	return M.DEATHS[id] or M.DEATHS.unknown
end

function M.ids()
	local out = {}
	for i = 1, #M.ORDER do out[i] = M.ORDER[i] end
	return out
end

function M.list()
	local out = {}
	for i = 1, #M.ORDER do
		local d = M.DEATHS[M.ORDER[i]]
		if d then out[i] = d end
	end
	return out
end

-- Pick the closest death type from a free-text cause / Roblox Humanoid state.
function M.infer(text)
	local s = string.lower(tostring(text or ""))
	local map = {
		fall = { "fall", "fell", "void", "cliff", "height", "freed" },
		drown = { "drown", "water", "sea", "ocean", "swim", "river" },
		fire = { "fire", "burn", "flame", "heat", "lava" },
		freeze = { "freeze", "froze", "ice", "cold", "frost" },
		blade = { "blade", "slash", "sword", "stab", "cut", "knife", "pierce", "spear" },
		crush = { "crush", "squash", "hand", "grip", "heart", "squeeze" },
		explosion = { "explo", "blast", "bomb", "boom" },
		poison = { "poison", "venom", "toxic", "curse" },
		beasts = { "beast", "bite", "rabbit", "eaten", "devour", "claw", "teeth" },
		taboo = { "taboo", "witch", "envy", "satella", "secret" },
	}
	for id, words in pairs(map) do
		for i = 1, #words do
			if string.find(s, words[i], 1, true) then
				return M.get(id)
			end
		end
	end
	return M.get("unknown")
end

return M
