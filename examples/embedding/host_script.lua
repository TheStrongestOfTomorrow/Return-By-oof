--!optimize 2
-- examples/embedding/host_script.lua
-- Embed Return-by-Death inside another Roblox script / executor session.
--
-- Paste into a LocalScript, or run it from an executor. Everything is client
-- side: the loop only rewinds *this* client's session model.
local rawget, loadstring = rawget, loadstring or load

-- Option 1: from the built bundle (recommended, one HTTP request).
local sdk = loadstring(game:HttpGet(
	"https://raw.githubusercontent.com/TheStrongestOfTomorrow/Return-By-oof/main/dist/return-by-death.lua"
))({
	-- Headless: no window/HUD, just the engine + SDK. Default false.
	headless = false,
	-- Which save point you wake up in.
	place = "Roswaal Manor",
	-- Enable the Witch's grip on taboo speech.
	config = {
		loop = { tabooEnabled = true },
		audio = { masterVolume = 0.6 },
	},
	-- Called once the generated sound cache is on disk.
	onAudioReady = function(audio)
		print("[host] audio ready:", audio.stats().cache.synthesized, "cues synthesised")
	end,
})

-- Option 2: pre-configure through the global context table instead.
--   getgenv().RBD_CONTEXT = { place = "Lugunica", headless = false }

-- ---------------------------------------------------------------------------
-- Drive the ability from your own game code
-- ---------------------------------------------------------------------------

-- A scripted death. `kind` is any id from src/config/deaths.lua.
sdk.Die("the cliff gave way", { kind = "fall" })

-- React to the loop.
sdk.engine.events:on("died", function(payload)
	print(("[host] died: %s (severity %.2f)"):format(payload.death.label, payload.severity))
	if payload.wasHereBefore then
		-- You have died in this exact place before. Use it.
		print("[host] you have been here before.")
	end
end)

sdk.engine.events:on("rewound", function(payload)
	print(("[host] rewound to loop %d at t=%.1fs"):format(payload.iteration, payload.worldTime))
end)

-- The taboo: never let the player say the words.
sdk.engine.events:on("breakdown", function()
	warn("[host] will exhausted - ghost deaths active")
end)

-- Expose a small API to the rest of your script.
getgenv().__RBD = {
	die = function(kind) return sdk.DieBy(kind) end,
	status = function() return sdk.Status() end,
	memories = function(n) return sdk.Memories(n) end,
	stats = function() return sdk.Stats() end,
	reset = function() return sdk.Reset({ clearLedger = false }) end,
}

print("[host] Return by Death ready. Ctrl+K in-game for commands.")
