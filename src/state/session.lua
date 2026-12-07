--!optimize 2
-- src/state/session.lua
-- The session object: one place that owns the engine, the audio manager, the
-- vault and the shared event bus. Everything else (UI, palette, HUD) reads from
-- here, so wiring a new subsystem is a one-line change.
local Engine = require("src.loop.engine")
local Audio = require("src.audio.manager")
local VaultModule = require("src.storage.vault")
local Events = require("src.core.events")
local Defaults = require("src.config.defaults")
local Util = require("src.core.util")
local Taboo = require("src.state.taboo")
local ChatModule = require("src.state.chat")

local M = {}

function M.new(opts)
	opts = opts or {}
	local config = Util.copy(Defaults.DEFAULTS)
	if opts.config then Defaults.merge(config, opts.config) end

	local bus = Events.new("rbd.session")

	local vault = VaultModule.create({
		folder = config.storage.folder,
		settingsFile = config.storage.settingsFile,
		ledgerFile = config.storage.ledgerFile,
		env = opts.env,
		useLuaIO = opts.useLuaIO,
	})

	local engine = Engine.new({
		config = config,
		place = opts.place or "unknown",
	})

	-- Restore the ledger from disk so the memory survives a reload, exactly
	-- like the ability does.
	if opts.restoreLedger ~= false then
		pcall(vault.loadLedger, engine.ledger)
	end

	local audio = Audio.create({
		config = config.audio,
		events = engine.events,
		env = opts.env,
		sync = opts.syncAudio,
	})

	-- The Witch's grip on screen. Lazy: constructing it touches Lighting and
	-- the camera, which may not exist in tests.
	local vfx = nil
	if config.vfx and config.vfx.enabled ~= false then
		local okVfx, VfxModule = pcall(require, "src.ui.vfx")
		if okVfx and VfxModule then
			vfx = VfxModule.create({ config = config.vfx, sync = opts.syncVfx })
		end
	end

	local session = {
		config = config,
		events = bus,
		engine = engine,
		audio = audio,
		vfx = vfx,
		taboo = Taboo,
		chat = nil,
		vault = vault,
		startedAt = Util.now(),
		alive = true,
	}

	-- Mirror engine events onto the shared bus so UI code has one subscription
	-- point and does not need to know the engine exists.
	local forwarded = {
		"stateChanged", "died", "rewound", "respawned", "reset",
		"checkpointCreated", "placeChanged", "breakdown", "willWarning",
	}
	for i = 1, #forwarded do
		local name = forwarded[i]
		engine.events:on(name, function(payload)
			bus:emit(name, payload)
		end)
	end

	audio:bind(engine)

	-- ------------------------------------------------------------------
	-- The Witch's grip follows the loop.
	-- ------------------------------------------------------------------
	if vfx then
		session.events:on("died", function(payload)
			local crush = payload and payload.kind == "taboo"
			if crush then
				vfx:pulse("crush")
				return
			end
			-- Rapid deaths darken the screen toward red, as they should.
			local warn = (engine.rapidDeaths or 0) >= 1
			local tint = warn and Color3 and Color3.fromRGB(255, 100, 100) or nil
			vfx:warp({ tint = tint })
		end)

		session.events:on("deathLoop", function()
			vfx:pulse("crush")
		end)

		session.events:on("rewound", function()
			vfx:calm()
			if vfx.reset then vfx:reset() end
		end)
	end

	-- ------------------------------------------------------------------
	-- The taboo, in chat. One listener; the classification lives in
	-- src/state/taboo.lua so it can be tested without a client.
	-- ------------------------------------------------------------------
	if config.chat and config.chat.enabled ~= false then
		session.chat = ChatModule.create({
			taboo = Taboo,
			cooldown = config.chat.cooldown,
			onForbidden = function(text, confidence, info)
				session.events:emit("tabooHeard", {
					text = text,
					confidence = confidence,
					distance = info and info.distance or nil,
				})
				-- The message is censored either way; only a clear confession
				-- kills you, and only when the loop is idle.
				if confidence == "high" and engine.state == "idle" then
					local reaction = session.ability and session.ability.speak(text) or nil
					engine:die("said the forbidden thing", {
						kind = "taboo",
						cause = info and info.matched and ("\"" .. info.matched .. "\"") or nil,
						hold = Taboo.durationFor(confidence),
					})
					if reaction and reaction.message then
						session.events:emit("tabooDeath", reaction)
					end
				elseif confidence ~= "high" then
					session.events:emit("tabooWarning", {
						confidence = confidence,
						message = "The words catch in your throat.",
					})
				end
			end,
		})
	end

	-- ------------------------------------------------------------------
	-- Live mode: react to the REAL character dying.
	--
	-- This is the part the copy-paste scripts do and a simulation does not:
	-- we listen to Humanoid.Died on your own character, capture the death
	-- position, and run the loop. Entirely client-side.
	-- ------------------------------------------------------------------
	local liveArmed = false
	function session.armLive()
		if liveArmed or not engine.anchor then return false end
		if not engine.anchor.available then return false, "no local character" end
		liveArmed = engine.anchor:watch({
			onDeath = function(cause, health)
				if engine.state ~= "idle" then return end
				local entry = engine.anchor.last
				local where = entry and string.format("%.0f, %.0f, %.0f", entry.x, entry.y, entry.z)
					or "unknown position"
				engine:die("died at " .. where, {
					kind = config.loop.inferDeathKind == false and "unknown" or nil,
					cause = "humanoid died (hp " .. tostring(math.floor(health or 0)) .. ")",
					hold = config.death.holdSeconds,
				})
			end,
			onRespawn = function()
				-- If the engine already rewound, the body is placed; otherwise
				-- leave the game's own respawn alone.
				if engine.state == "respawned" or engine.state == "rewinding" then
					engine.anchor:restore()
				end
			end,
			onHealth = function(health)
				if config.ability.lethalOnDeath and health <= 0 and engine.state == "idle" then
					session.events:emit("nearDeath", { health = health })
				end
			end,
		})
		if liveArmed then
			-- Now that we know there is a real client, listen to chat too.
			if session.chat then
				local okChat = pcall(function() return session.chat:arm() end)
				if okChat then
					session.events:emit("chatArmed", session.chat:stats())
				end
			end
			session.events:emit("liveArmed", { anchor = engine.anchor:describe() })
		end
		return liveArmed
	end

	function session.isLive()
		return liveArmed
	end

	function session.tick(dt)
		if not session.alive then return end
		engine:tick(dt)
		if session.vfx then pcall(function() session.vfx:tick(dt) end) end

		-- Some executors drop the Died signal; poll as a backstop.
		if liveArmed and engine.state == "idle" and engine.anchor and engine.anchor:poll() then
			engine:noteRapidDeath()
			engine:die("humanoid died (polled)", { cause = "polled death detection" })
		end
	end

	function session.die(cause, dieOpts)
		return engine:die(cause, dieOpts)
	end

	function session.status()
		return engine:status()
	end

	function session.persist()
		return vault.persist(engine, config)
	end

	function session.destroy()
		if not session.alive then return end
		session.alive = false
		pcall(vault.saveLedger, engine)
		pcall(function() engine:destroy() end)
		pcall(function() audio:destroy() end)
		pcall(function() if engine.anchor then engine.anchor:destroy() end end)
		pcall(function() if session.chat then session.chat:destroy() end end)
		pcall(function() if session.vfx then session.vfx:destroy() end end)
		bus:clear()
	end

	return session
end

return M
