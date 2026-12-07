--!optimize 2
-- examples/embedding/headless_bot.lua
-- Run Return-by-Death with no GUI at all: useful for CI, for a server-side
-- simulator harness (LuaJIT on your own machine, NOT Roblox server scripts),
-- or for fuzzing the loop state machine.
--
--   luajit examples/embedding/headless_bot.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local Boot = require("init")
local Deaths = require("src.config.deaths")

local sdk = Boot.boot({
	headless = true,
	announce = false,
	place = "Sanctuary",
	config = { audio = { enabled = false } },
})

local engine = sdk.engine
print("Deterministic loop simulation ----------------------------------------")

-- A tiny scripted run: die a few times, then survive long enough to recover.
local script_ = {
	{ kind = "fall", cause = "tripped on the stairs" },
	{ kind = "blade", cause = "the Bowel Hunter" },
	{ kind = "beasts", cause = "the Great Rabbit" },
	{ kind = "taboo", cause = "almost said it" },
}

for i, step in ipairs(script_) do
	engine:die(step.cause, { kind = step.kind })
	-- Resolve the pending rewind immediately (no wall-clock waiting here).
	engine:rewind()
	engine:clearTimers()
	engine:setState("idle")
	print(string.format(
		"  %d. %-8s will=%5.1f trauma=%.2f ledger=%d",
		i, step.kind, engine.trauma.will, engine.trauma.trauma, engine.ledger:size()
	))
end

print("\nMemory ledger -------------------------------------------------------")
for _, row in ipairs(engine.ledger:all()) do
	print("  " .. engine.ledger:tell(row))
end

local stats = engine.ledger:stats()
print(string.format(
	"\nDeaths: %d over %d loops · worst loop %d (%d deaths) · ghost: %d · repeats: %d",
	stats.deaths, stats.iterations, stats.deadliestIteration,
	stats.deadliestIterationCount, stats.ghostDeaths, stats.repeatedDeaths
))

print("\nCue table -----------------------------------------------------------")
for _, id in ipairs(sdk.Echo.list()) do
	local info = sdk.Echo.INFO[id] or {}
	print(string.format("  %-16s %-10s %s", id, info.loop and "loop" or "one-shot", info.desc or ""))
end

print("\nHUD: " .. sdk.HUDLine())
sdk.Unload()
print("done.")
