--!optimize 2
-- src/loop/engine.lua
-- The loop engine: the actual "Return by Death" ability.
--
-- This is a client-side, single-participant state machine. It owns:
--   * the rewindable clock        (src/loop/clock)
--   * save points                 (src/loop/checkpoint)
--   * the client world model      (src/loop/world)
--   * trauma + will meters        (src/loop/trauma)
--   * the memory ledger           (src/loop/ledger)
--
-- It never touches server-side state. It cannot revive a real Roblox character
-- or undo anything the server did. What it *can* do - and does - is drive the
-- experience of a loop: the strike of the sting, the world snapping back, the
-- accumulating memory of deaths that nobody else will ever know about.
--
-- States: idle -> dying -> rewinding -> respawned -> idle
local Clock = require("src.loop.clock")
local Ledger = require("src.loop.ledger")
local Trauma = require("src.loop.trauma")
local Checkpoint = require("src.loop.checkpoint")
local World = require("src.loop.world")
local AnchorModule = require("src.loop.anchor")
local AutosaveModule = require("src.loop.autosave")
local Deaths = require("src.config.deaths")
local Defaults = require("src.config.defaults")
local Events = require("src.core.events")
local Signal = require("src.util.signal")
local Util = require("src.core.util")

local M = {}

local Engine = {}
Engine.__index = Engine

M.STATES = { "idle", "dying", "rewinding", "respawned" }

function M.new(opts)
	opts = opts or {}
	local config = Util.copy(Defaults.DEFAULTS)
	if opts.config then Defaults.merge(config, opts.config) end

	local self = setmetatable({
		config = config,
		clock = Clock.new({ start = 0, iteration = 1 }),
		ledger = Ledger.new({ limit = opts.ledgerLimit or 5000 }),
		trauma = Trauma.new({
			config = config.will,
			start = config.will.start,
		}),
		checkpoints = Checkpoint.new(config.checkpoint),
		world = World.new({ place = opts.place or "unknown" }),
		events = Events.new("rbd.engine"),
		state = "idle",
		seq = 0,
		timers = {},
		stats = { deaths = 0, loops = 0, resets = 0 },
		forceDeadline = nil,
	}, Engine)

	-- Signals consumed by the UI layer.
	self.signals = {
		state = Signal.new("idle", { label = "state" }),
		iteration = Signal.new(1, { label = "iteration" }),
		will = Signal.new(self.trauma.will, { label = "will" }),
		trauma = Signal.new(self.trauma.trauma, { label = "trauma" }),
		lastDeath = Signal.new(nil, { label = "lastDeath" }),
		lastCheckpoint = Signal.new(nil, { label = "lastCheckpoint" }),
		place = Signal.new(self.world.place, { label = "place" }),
		mood = Signal.new(1, { label = "mood" }),
	}

	-- Real-character anchor (no-ops off-platform / headless).
	self.anchor = AnchorModule.create({ enabled = config.anchor and config.anchor.enabled })

	-- Autosave: the save point advances on a timer, not by your choice.
	local autoConfig = config.autosave or {}
	self.autosave = AutosaveModule.create({
		enabled = autoConfig.enabled,
		interval = autoConfig.interval,
		maxHistory = autoConfig.maxHistory,
		minMove = autoConfig.minMove,
	})

	-- Death-loop bookkeeping (see Engine:noteRapidDeath).
	self.rapidDeaths = 0
	self.lastRapidDeathAt = nil
	self.loopRollbacks = 0

	if config.checkpoint and config.checkpoint.autoCreate then
		self:createCheckpoint({ label = "First loop" })
	end
	return self
end

-- ----------------------------------------------------------------------
-- State helpers
-- ----------------------------------------------------------------------
function Engine:setState(nextState)
	if self.state == nextState then return end
	local prev = self.state
	self.state = nextState
	self.signals.state:set(nextState)
	self.events:emit("stateChanged", { from = prev, to = nextState, iteration = self.clock.iteration })
end

function Engine:isAlive()
	return self.state == "idle"
end

function Engine:publishMeters()
	self.signals.will:set(self.trauma.will)
	self.signals.trauma:set(self.trauma.trauma)
	self.signals.mood:set(self.trauma:mood())
end

-- ----------------------------------------------------------------------
-- Checkpoints
-- ----------------------------------------------------------------------
function Engine:createCheckpoint(opts)
	opts = opts or {}
	local snapshot = self.world:snapshot()
	-- The anchor is part of what you wake up to.
	if self.anchor then
		local captured = self.anchor:capture()
		if captured then snapshot.anchor = captured end
	end
	local cp = self.checkpoints:save(snapshot, {
		label = opts.label,
		worldTime = self.clock:now(),
		iteration = self.clock.iteration,
	})
	self.signals.lastCheckpoint:set(cp)
	self.events:emit("checkpointCreated", cp)
	return cp
end

function Engine:setPlace(place)
	self.world:setPlace(place)
	self.signals.place:set(self.world.place)
	self.events:emit("placeChanged", { place = self.world.place })
	return self.world.place
end

-- ----------------------------------------------------------------------
-- The ability
-- ----------------------------------------------------------------------

-- Trigger a death. `opts.kind` may be an id from config/deaths, free text, or nil.
-- Returns the ledger row (or nil if nothing happened).
function Engine:die(cause, opts)
	opts = opts or {}
	if self.state ~= "idle" then
		return nil, "already looping"
	end
	if self.config.ability and self.config.ability.enabled == false then
		return nil, "ability disabled"
	end

	local def = type(opts.kind) == "string" and Deaths.DEATHS[string.lower(opts.kind)] or nil
	if not def then
		def = Deaths.infer(opts.kind or cause or opts.cause or "unknown")
	end
	local severity = Util.clamp(opts.severity or def.severity or 0.5, 0, 1)
	local holdSeconds = opts.hold or def.hold or 1.6

	self.seq = self.seq + 1
	local deathId = self.seq
	self:setState("dying")

	local outcome = self.trauma:onDeath(severity, self.clock.iteration)

	-- Capture where the real character actually is. Falling back to the
	-- simulation only when there is no character to read.
	local anchorWhere = self.anchor and self.anchor:capture() or nil

	-- Canon: the save point can advance because you died somewhere new.
	if anchorWhere and self.autosave then
		self.autosave:record(anchorWhere, { reason = "died here" })
	end
	local placeBefore = self.world.place
	local row = self.ledger:append({
		iteration = self.clock.iteration,
		worldTime = self.clock:now(),
		iterationTime = self.clock:iterationTime(),
		deathType = def.id,
		cause = opts.cause or cause or "",
		place = placeBefore,
		severity = severity,
		anchor = anchorWhere,
		trauma = self.trauma.trauma,
		will = self.trauma.will,
		ghost = self.trauma:isGhost(severity) and self.config.ability.ghostDeaths == true,
	})

	self.stats.deaths = self.stats.deaths + 1
	self.lastDeath = row
	self.signals.lastDeath:set(row)
	self:publishMeters()

	local payload = {
		id = deathId,
		death = def,
		row = row,
		severity = severity,
		holdSeconds = holdSeconds,
		willCost = outcome.willCost,
		traumaGain = outcome.traumaGain,
		brokeDown = outcome.brokeDown,
		place = placeBefore,
		anchor = anchorWhere,
		deathPosition = anchorWhere,
		wasHereBefore = self.ledger:wasHereBefore(def.id, placeBefore),
		mood = self.trauma:mood(),
	}
	self.events:emit("died", payload)
	if outcome.brokeDown then
		self.events:emit("breakdown", { will = self.trauma.will })
	end
	if self.trauma:shouldWarn() then
		self.events:emit("willWarning", { will = self.trauma.will })
	end

	-- Schedule the rewind so the caller (UI/audio) can play the death beat.
	if opts.instant then
		self:rewind()
	else
		self:schedule("rewind-" .. deathId, holdSeconds, function()
			self:rewind(deathId)
		end)
	end

	return row
end

-- Manual trigger, for keybinds / the command palette.
function Engine:dieFromKeybind(kind)
	return self:die(nil, { kind = kind or "unknown", cause = "manual trigger" })
end

-- The rewind itself: restore the checkpoint, snap the clock back, bump trauma.
function Engine:rewind(deathId)
	if self.state ~= "dying" and self.state ~= "idle" then
		return nil, "cannot rewind from " .. tostring(self.state)
	end
	local snapshot, cp = self.checkpoints:restore()
	if not snapshot then
		-- No checkpoint yet: make one from "now" so the loop has somewhere to go.
		cp = self:createCheckpoint({ label = "Emergency save" })
		snapshot = Util.copy(cp.snapshot)
	end

	self:setState("rewinding")
	self.world:restore(snapshot)
	self.world:advanceIteration(1)

	-- Put the real character back at the anchor. This is the mechanic the
	-- ScriptBlox/Rscripts versions implement, and it is why the loop is felt.
	local anchorRestored = false
	-- Where the body should go: the save point the autosave has advanced to
	-- takes precedence over the checkpoint's original anchor, because that is
	-- what a save point advancing means.
	local targetAnchor = (self.autosave and self.autosave:current())
		or snapshot.anchor
		or (cp.snapshot and cp.snapshot.anchor)
	if self.anchor and self.config.anchor and self.config.anchor.enabled ~= false then
		anchorRestored = self.anchor:restore(targetAnchor, {
			offset = self.config.anchor.offset,
			refill = self.config.anchor.refill,
		})
		if self.config.anchor.forceRespawn then
			self.anchor:forceRespawn()
		end
	end
	-- clock:rewind snaps world time back and bumps the iteration counter.
	local worldTime = self.clock:rewind(cp.worldTime)
	self.trauma:onLoop()
	self.stats.loops = self.stats.loops + 1
	self:publishMeters()

	self.signals.iteration:set(self.clock.iteration)
	self.signals.lastDeath:set(self.lastDeath)

	local payload = {
		iteration = self.clock.iteration,
		checkpoint = cp,
		worldTime = worldTime,
		death = self.lastDeath,
		trauma = self.trauma.trauma,
		will = self.trauma.will,
		mood = self.trauma:mood(),
		anchorRestored = anchorRestored,
	}
	self.events:emit("rewound", payload)
	self:setState("respawned")
	-- respawned fires immediately; only the state hand-back is deferred, so the
	-- event stream is deterministic and does not depend on frame timing.
	self.events:emit("respawned", payload)
	self:schedule("respawn-" .. tostring(deathId or self.seq), 0.25, function()
		self:setState("idle")
	end)
	return payload
end

-- Full reset back to the first save point (fresh file, no memory).
function Engine:reset(opts)
	opts = opts or {}
	self:clearTimers()
	local first = self.checkpoints:list()[1]
	if first then
		self.checkpoints:setActive(first.id)
		self.world:restore(first.snapshot)
		self.clock = Clock.new({ start = first.worldTime, iteration = 1 })
	else
		self.world = World.new({ place = self.world.place })
		self.clock = Clock.new({ start = 0, iteration = 1 })
	end
	self.trauma = Trauma.new({ config = self.config.will, start = self.config.will.start })
	if opts.clearLedger ~= false then
		self.ledger:clear()
	else
		self.ledger.signatures = {}
	end
	self.stats = { deaths = 0, loops = 0, resets = self.stats.resets + 1 }
	self.lastDeath = nil
	self.signals.iteration:set(1)
	self.signals.lastDeath:set(nil)
	self:publishMeters()
	self:setState("idle")
	self.events:emit("reset", { clearedLedger = opts.clearLedger ~= false })
	return true
end

-- ----------------------------------------------------------------------
-- Timers (client-side; use task.wait when available, os.clock otherwise)
-- ----------------------------------------------------------------------
function Engine:schedule(name, delay, fn)
	self.timers[name] = { at = Util.now() + delay, fn = fn }
	return name
end

function Engine:clearTimers()
	self.timers = {}
end

-- Call every frame/tick. Returns the number of timers fired.
-- Rapid-death detection. Three deaths inside the threshold is not bad luck, it
-- is a loop: the save point is somewhere you cannot survive. Stepping the
-- save point back is the only way out, and it is a real mechanic in canon -
-- Subaru has to go further back to find the branch that lives.
function Engine:noteRapidDeath(now)
	if not (self.config.deathLoop and self.config.deathLoop.enabled) then return false end
	local cfg = self.config.deathLoop
	now = now or self.clock:now()

	if self.lastRapidDeathAt and (now - self.lastRapidDeathAt) > cfg.resetCooldown then
		self.rapidDeaths = 0
	end

	local since = self.lastDeathAt and (now - self.lastDeathAt) or nil
	self.lastDeathAt = now

	if since and since <= cfg.rapidDeathThreshold then
		self.rapidDeaths = self.rapidDeaths + 1
		self.lastRapidDeathAt = now

		if self.rapidDeaths >= cfg.rapidDeathsToTrigger then
			local rolled = self.autosave and self.autosave:rollback(cfg.rollbackAmount)
			if rolled then
				self.loopRollbacks = self.loopRollbacks + 1
				self.events:emit("deathLoop", {
					rapidDeaths = self.rapidDeaths,
					savePoint = self.autosave:label(),
					rollbacks = self.loopRollbacks,
				})
				-- Do not re-trigger immediately after a rescue.
				self.rapidDeaths = math.floor(cfg.rapidDeathsToTrigger / 2)
				return true
			end
			self.rapidDeaths = 0
		end
	else
		self.rapidDeaths = math.max(0, self.rapidDeaths - 1)
	end

	return false
end

function Engine:tick(dt)
	dt = dt or 0
	self.clock:tick(dt)

	-- The save point advances by itself, sampling the real body. Captured
	-- once per tick: sampling inside the callback would take two snapshots.
	-- Off-platform there is no body, so fall back to the simulated position,
	-- which keeps the mechanic exercisable (and testable) headlessly.
	if self.autosave and self.state == "idle" then
		local sampled = self.anchor and self.anchor:capture() or nil
		if not sampled then
			local flags = self.world.flags or {}
			sampled = { x = flags.px or 0, y = flags.py or 0, z = flags.pz or 0 }
		end
		local saved = self.autosave:tick(dt, function() return sampled end)
		if saved then
			self.events:emit("autosave", {
				savePoint = self.autosave:label(),
				position = sampled,
			})
		end
	end
	if self.state == "idle" then
		self.trauma:recover(dt)
		self:publishMeters()
	end
	local now = Util.now()
	local fired = 0
	local due = {}
	for name, timer in pairs(self.timers) do
		if now >= timer.at then
			due[#due + 1] = name
		end
	end
	for i = 1, #due do
		local timer = self.timers[due[i]]
		self.timers[due[i]] = nil
		if timer then
			fired = fired + 1
			pcall(timer.fn)
		end
	end
	return fired
end

-- ----------------------------------------------------------------------
-- Queries
-- ----------------------------------------------------------------------
function Engine:status()
	return {
		state = self.state,
		iteration = self.clock.iteration,
		loopTime = self.clock:iterationTime(),
		worldTime = self.clock:now(),
		place = self.world.place,
		will = self.trauma.will,
		trauma = self.trauma.trauma,
		mood = self.trauma:mood(),
		deaths = self.stats.deaths,
		loops = self.stats.loops,
		breakdown = self.trauma.breakdown,
		checkpoint = self.checkpoints:active() and self.checkpoints:active().id or nil,
		anchor = self.anchor and self.anchor:describe() or nil,
		autosave = self.autosave and self.autosave:describe() or nil,
		savePoint = self.autosave and self.autosave:label() or nil,
		rapidDeaths = self.rapidDeaths or 0,
		loopRollbacks = self.loopRollbacks or 0,
		anchorAvailable = self.anchor and self.anchor.available or false,
	}
end

Engine.hud = function(self)
	return string.format(
		"[%s] Loop %d · will %.0f · trauma %.2f · %d deaths",
		self.clock:stamp(), self.clock.iteration, self.trauma.will,
		self.trauma.trauma, self.stats.deaths
	)
end

function Engine:destroy()
	self:clearTimers()
	if self.anchor then pcall(function() self.anchor:destroy() end) end
	self.events:clear()
	for _, sig in pairs(self.signals) do
		if type(sig.clear) == "function" then sig:clear() end
	end
end

M.Engine = Engine
return M
