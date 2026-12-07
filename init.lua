--!optimize 2
-- init.lua
-- Return-by-Death bootstrap + embedding SDK.
--
-- Runs as:
--   1. dist/return-by-death.lua  (loadstring(game:HttpGet(...))() in an executor)
--   2. a top-level LocalScript
--   3. a plain Lua module in tests: require("init").boot({ headless = true })
--
-- CLIENT-ONLY BY DESIGN. Nothing here talks to the server: there are no remote
-- events, no DataStores, and no HttpService calls. State lives in the executor
-- filesystem via writefile/readfile, and audio is synthesised locally and
-- served through getcustomasset (the same pipeline chess-rblx uses for assets).
local VERSION = "0.1.0"

local loaderRequire = (__RBD_REQUIRE ~= nil) and __RBD_REQUIRE or require
local buildId = (type(__RBD_BUILD) == "string") and __RBD_BUILD or ("dev-" .. VERSION)

local Session = loaderRequire("src.state.session")
local Ability = loaderRequire("src.state.ability")
local Mods = loaderRequire("mods.registry")
local Cues = loaderRequire("src.audio.cues")
local Defaults = loaderRequire("src.config.defaults")

local hostContext = ...

local function getGlobalEnv()
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" then return env end
	end
	return _G
end

local function isRobloxClient()
	if type(game) ~= "userdata" and type(game) ~= "table" then return false end
	local ok, players = pcall(function() return game:GetService("Players") end)
	if not ok or not players then return false end
	return players.LocalPlayer ~= nil or type(gethui) == "function"
end

local function resolveContext(explicit)
	local env = getGlobalEnv()
	local ctx = {}
	local global = rawget(env, "RBD_CONTEXT")
	if type(global) == "table" then
		for k, v in pairs(global) do ctx[k] = v end
	end
	if type(hostContext) == "table" then
		for k, v in pairs(hostContext) do ctx[k] = v end
	end
	if type(explicit) == "table" then
		for k, v in pairs(explicit) do ctx[k] = v end
	end
	return ctx
end

local SLOT = "__ReturnByDeathClient"

local function boot(explicit)
	local ctx = resolveContext(explicit)
	local env = getGlobalEnv()
	local existing = rawget(env, SLOT)

	if existing and existing.alive then
		if existing.build == buildId and ctx.reload ~= true then
			if existing.app and existing.app.window then
				if ctx.reuse ~= true then existing.app.window.toggle()
				else existing.app.window.setVisible(true) end
			end
			return existing
		end
		if type(existing.Unload) == "function" then pcall(existing.Unload) end
	end

	if ctx.mods then pcall(Mods.applyMods, ctx.mods) end

	local session = Session.new({
		config = ctx.config,
		env = ctx.env,
		place = ctx.place,
		restoreLedger = ctx.restoreLedger,
		syncAudio = ctx.headless == true,
	})

	local ability = Ability.create(session)
	session.ability = ability

	-- Audio: warm the generated cache in the background.
	if ctx.preloadAudio ~= false and session.config.audio.enabled ~= false then
		pcall(function()
			session.audio.warm(function()
				if ctx.onAudioReady then pcall(ctx.onAudioReady, session.audio) end
			end)
		end)
	end

	-- Live mode: hook the real character so dying actually loops.
	if ctx.live ~= false and ctx.headless ~= true then
		pcall(session.armLive)
	end

	-- ---------------------------------------------------------------- GUI
	local app = nil
	if ctx.headless ~= true and isRobloxClient() then
		local ok, App = pcall(loaderRequire, "src.ui.app")
		if ok and App then
			local mounted, mountErr = App.mount(session, {})
			if mounted then
				app = mounted
			elseif type(warn) == "function" then
				warn("[return-by-death] GUI skipped: " .. tostring(mountErr))
			end
		end
	end

	local sdk = {
		version = VERSION,
		build = buildId,
		alive = true,
		headless = app == nil,
		session = session,
		engine = session.engine,
		audio = session.audio,
		vault = session.vault,
		ability = ability,
		App = app,
		Echo = Cues,
	}

	-- ---------------------------------------------------------- public API
	function sdk.ArmLive()
		return session.armLive()
	end

	function sdk.IsLive()
		return session.isLive()
	end

	function sdk.Die(cause, opts)
		return session.die(cause, opts)
	end

	function sdk.DieBy(kind)
		return session.die(nil, { kind = kind })
	end

	function sdk.Rewind()
		return session.engine:rewind()
	end

	function sdk.Status()
		return session.status()
	end

	function sdk.HUDLine()
		return session.engine:hud()
	end

	function sdk.Say(text)
		local res = ability.speak(text)
		if res.triggered and session.config.ability.silenceOnMention ~= false then
			session.die(nil, { kind = "taboo", cause = "spoke: " .. tostring(res.keyword) })
		end
		return res
	end

	function sdk.SavePoint(label)
		return session.engine:createCheckpoint({ label = label })
	end

	-- Autosave positions (distinct from sdk.SavePoint, which snapshots a loop).
	function sdk.SavePointAt()
		return session.engine.autosave and session.engine.autosave:current()
	end

	function sdk.SavePoints()
		local autosave = session.engine.autosave
		if not autosave then return {}, 0 end
		return autosave.history, autosave.index
	end

	function sdk.RollbackSave(amount)
		local autosave = session.engine.autosave
		if not autosave then return false end
		return autosave:rollback(amount or 1)
	end

	-- The Witch's grip, exposed so a host can drive it deliberately.
	function sdk.Warp(opts)
		return session.vfx and session.vfx:warp(opts) or false
	end

	function sdk.Calm()
		return session.vfx and session.vfx:calm() or false
	end

	-- Classify a line without sending it: useful for hosts and for testing.
	function sdk.CheckTaboo(text)
		local triggered, confidence, info = session.taboo.classify(text)
		return {
			triggered = triggered,
			confidence = confidence,
			censored = triggered and session.taboo.censor(text) or text,
			distance = info and info.distance or nil,
		}
	end

	function sdk.ChatStats()
		return session.chat and session.chat:stats() or nil
	end

	function sdk.CaptureAnchor()
		return session.engine.anchor and session.engine.anchor:capture()
	end

	function sdk.RestoreAnchor(data)
		return session.engine.anchor and session.engine.anchor:restore(data)
	end

	function sdk.SetPlace(place)
		return session.engine:setPlace(place)
	end

	function sdk.Memories(limit)
		return ability.memories(limit)
	end

	function sdk.Stats()
		return session.engine.ledger:stats()
	end

	function sdk.ExportLedger()
		return session.engine.ledger:toJSON()
	end

	function sdk.PlayCue(id)
		return session.audio.play(id, { force = true })
	end

	function sdk.SetVolume(volume)
		return session.audio.setVolume(volume)
	end

	function sdk.MuteSound(muted)
		return session.audio.setMuted(muted)
	end

	function sdk.SetTheme(id)
		if app then return app.setTheme(id) end
		session.config.ui.theme = Mods.getTheme(id).id
		return session.config.ui.theme
	end

	function sdk.SetPreset(id)
		if app then return app.setPreset(id) end
		return Mods.getPreset(id).id
	end

	function sdk.OpenPalette()
		if app and app.palette then return app.palette.show() end
		return false
	end

	function sdk.ToggleUI()
		if app and app.window then return app.window.toggle() end
		return false
	end

	function sdk.Persist()
		return session.persist()
	end

	function sdk.Reset(opts)
		return session.engine:reset(opts)
	end

	function sdk.Tick(dt)
		session.tick(dt or 0)
		if app then app.tick(dt or 0) end
	end

	function sdk.Unload()
		if not sdk.alive then return end
		sdk.alive = false
		if app then
			pcall(app.unload)
			app = nil
			sdk.App = nil
		end
		pcall(session.destroy)
		if rawget(env, SLOT) == sdk then rawset(env, SLOT, nil) end
		if rawget(env, "ReturnByDeath") == sdk then rawset(env, "ReturnByDeath", nil) end
	end

	sdk.Config = session.config
	sdk.Defaults = Defaults.DEFAULTS

	-- Keep the Session's slot cleanup in sync if the app unmounts itself.
	sdk.session.onUnload = function()
		sdk.alive = false
		if rawget(env, SLOT) == sdk then rawset(env, SLOT, nil) end
	end

	rawset(env, SLOT, sdk)
	if ctx.exportGlobal ~= false then
		rawset(env, "ReturnByDeath", sdk)
	end

	if ctx.announce ~= false and type(print) == "function" then
		print(string.format(
			"[return-by-death] %s loaded (%s)%s — press Ctrl+K for commands",
			VERSION, buildId, sdk.headless and " headless" or ""
		))
	end

	return sdk
end

-- Auto-boot when executed directly (bundle / LocalScript). When required as a
-- library in tests, callers invoke .boot(opts) themselves.
if __RBD_MODULES ~= nil or type(hostContext) == "table" or isRobloxClient() then
	return boot()
end

return {
	VERSION = VERSION,
	BUILD = buildId,
	boot = boot,
	Session = Session,
	Ability = Ability,
	Cues = Cues,
	Mods = Mods,
	Defaults = Defaults,
}
