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

	local session = {
		config = config,
		events = bus,
		engine = engine,
		audio = audio,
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

	function session.tick(dt)
		if not session.alive then return end
		engine:tick(dt)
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
		bus:clear()
	end

	return session
end

return M
