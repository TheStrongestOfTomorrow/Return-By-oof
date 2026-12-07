--!optimize 2
-- src/state/ability.lua
-- The rules of Return by Death as an ability, separate from the loop machinery.
--
--   1. You return to the last save point on death.
--   2. You cannot tell anyone. Trying to say it out loud costs you.
--   3. The world forgets. You do not.
--
-- This module enforces #2 (the taboo) and exposes #1/#3 as queries, so the UI
-- can present the ability honestly instead of hiding the rules in the engine.
local Deaths = require("src.config.deaths")
local Util = require("src.core.util")

local M = {}

function M.create(session)
	local config = session.config.ability
	local loopConfig = session.config.loop
	local ability = {
		enabled = config.enabled ~= false,
		cooldown = 0,
	}

	-- Rule 2: mentioning the ability out loud triggers the Witch.
	-- Returns the reaction { triggered, deathType, message } - never the loop
	-- itself, so the caller decides what to do with it.
	function ability.speak(text)
		if not ability.enabled then
			return { triggered = false, message = "The ability is dormant." }
		end
		if loopConfig.tabooEnabled == false then
			return { triggered = false, message = "The taboo is silent." }
		end
		local lower = string.lower(tostring(text or ""))
		for _, keyword in ipairs(loopConfig.tabooKeywords or {}) do
			if lower:find(keyword, 1, true) then
				return {
					triggered = true,
					deathType = Deaths.get("taboo"),
					message = "The hand closes around your heart before the words are out.",
					keyword = keyword,
				}
			end
		end
		return { triggered = false, message = "Nothing stops you. This time." }
	end

	-- Attempt to tell another participant about the ability. Always fails, but
	-- the failure is what costs: the other person dies in the fiction, and you
	-- carry the memory of it.
	function ability.confess()
		local res = ability.speak("return by death")
		res.confessed = true
		res.message = "You try to tell them. Your heart stops before the sentence ends."
		return res
	end

	-- Rule 1: the save point you would return to.
	function ability.savePoint()
		return session.engine.checkpoints:active()
	end

	-- Rule 3: everything the world forgot.
	function ability.memories(limit)
		return session.engine.ledger:recent(limit or 20)
	end

	function ability.cost(severity, iteration)
		local trauma = session.engine.trauma
		return trauma:deathCost(severity, iteration or session.engine.clock.iteration)
	end

	-- A compact, honest description of what this build can and cannot do.
	function ability.limits()
		return {
			"Client-side only: no server scripts, no DataStores, no replication.",
			"Rewinds the session model (vitals, entities, flags, clock) - not the real game world.",
			"The Return by Death cue is a bundled recording, streamed once into "
				.. "the import folder and served through getcustomasset; the other "
				.. "twelve cues are generated locally.",
			"Other players are unaffected; they never share your save point.",
		}
	end

	function ability.summary()
		local status = session.status()
		return string.format(
			"Return by Death: loop %d, %d deaths remembered, will %.0f/100",
			status.iteration, status.deaths, status.will
		)
	end

	return ability
end

M.describe = function()
	local lines = {
		"-- Return by Death --",
		"On death, return to your last save point. Nobody else remembers.",
		"You cannot speak of it: saying the words triggers the Witch's grip.",
	}
	return table.concat(lines, "\n")
end

M.Util = Util
return M
