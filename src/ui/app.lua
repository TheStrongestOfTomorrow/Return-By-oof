--!optimize 2
-- src/ui/app.lua
-- The on-screen workbench: window, HUD, death vignette, Ctrl+K palette, and the
-- tick loop that drives the ability. Mounting is best-effort - if there is no
-- GUI container (headless executor, Studio without a PlayerGui, tests) the app
-- reports that and the SDK keeps running as a console-only client.
local Win = require("ui-lib.window")
local Widgets = require("src.ui.widgets")
local Hud = require("src.ui.hud")
local PaletteUI = require("src.ui.palette")
local Deaths = require("src.config.deaths")
local Cues = require("src.audio.cues")
local Mods = require("mods.registry")
local Util = require("src.core.util")

local M = {}

local function spawn(fn)
	if type(task) == "table" and type(task.spawn) == "function" then
		return task.spawn(fn)
	end
	return fn()
end

local function wait(seconds)
	if type(task) == "table" and type(task.wait) == "function" then
		return task.wait(seconds)
	end
	return seconds
end

function M.mount(session, opts)
	opts = opts or {}
	local theme = Mods.getTheme((session.config.ui and session.config.ui.theme) or "witch_red")
	local app = { session = session, theme = theme }
	local conns = {}
	local function track(conn)
		if conn then conns[#conns + 1] = conn end
		return conn
	end

	-- ---------------------------------------------------------------- window
	local win, err = Win.createWindow({
		title = "Return by Death",
		width = 660,
		height = 470,
		x = session.config.ui.position.x,
		y = session.config.ui.position.y,
		theme = theme,
		name = "RBD_Workbench",
	})
	if not win then
		return nil, err or "GUI unavailable"
	end
	app.window = win

	local UIS = nil
	pcall(function() UIS = game:GetService("UserInputService") end)

	-- ------------------------------------------------------------------- hud
	local hud = Hud.create(win.body, session, { theme = theme })
	app.hud = hud

	-- -------------------------------------------------------------- vignette
	local vignette = nil
	if session.config.ui.deathVignette then
		vignette = Widgets.createVignette(win.body, theme)
	end
	app.vignette = vignette

	-- ------------------------------------------------------------- main body
	local panel = Widgets.frame(win.body, {
		Size = UDim2.new(0, 320, 1, -24),
		Position = UDim2.new(0, 16, 0, 12),
		BackgroundColor3 = Win.color3(theme.panel),
		BackgroundTransparency = 0.25,
	})
	Widgets.make("UICorner", { CornerRadius = UDim.new(0, 6) }, panel)

	Widgets.label(panel, "THE ABILITY", {
		Position = UDim2.new(0, 12, 0, 10),
		Size = UDim2.new(1, -24, 0, 14),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = Win.color3(theme.accent),
	})
	Widgets.label(panel,
		"Die, and return to your last save point.\nNobody else remembers. You cannot say it out loud.",
		{
			Position = UDim2.new(0, 12, 0, 28),
			Size = UDim2.new(1, -24, 0, 34),
			TextSize = 11,
			TextWrapped = true,
			TextColor3 = Win.color3(theme.textDim),
		})

	local dieRow = Widgets.frame(panel, {
		Position = UDim2.new(0, 12, 0, 70),
		Size = UDim2.new(1, -24, 0, 30),
		BackgroundTransparency = 1,
	})

	local dieKinds = { "fall", "blade", "crush", "fire", "beasts", "taboo" }
	local dieButtons = {}
	for i = 1, #dieKinds do
		local kind = dieKinds[i]
		local def = Deaths.get(kind)
		local btn = Widgets.button(dieRow, def.label, {
			Size = UDim2.new(0, 96, 0, 26),
			Position = UDim2.new(0, ((i - 1) % 3) * 100, 0, math.floor((i - 1) / 3) * 30),
			BackgroundColor3 = Win.color3(theme.panelAlt),
			TextSize = 11,
		})
		btn.MouseButton1Click:Connect(function()
			session.die(nil, { kind = kind, cause = "chosen from workbench" })
		end)
		dieButtons[i] = btn
	end
	dieRow.Size = UDim2.new(1, -24, 0, 62)

	local ledgerTitle = Widgets.label(panel, "MEMORY LEDGER", {
		Position = UDim2.new(0, 12, 0, 138),
		Size = UDim2.new(1, -24, 0, 14),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = Win.color3(theme.accent),
	})
	_ = ledgerTitle

	local ledgerList = Widgets.scrollingList(panel, {
		Position = UDim2.new(0, 12, 0, 156),
		Size = UDim2.new(1, -24, 1, -170),
	})
	Widgets.make("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, ledgerList)

	local ledgerRows = {}
	local function refreshLedger()
		for i = 1, #ledgerRows do
			pcall(function() ledgerRows[i]:Destroy() end)
		end
		ledgerRows = {}
		local rows = session.engine.ledger:recent(40)
		for i = #rows, 1, -1 do
			local row = rows[i]
			local label = Widgets.label(ledgerList, session.engine.ledger:tell(row), {
				Size = UDim2.new(1, -8, 0, 16),
				LayoutOrder = (#rows - i) + 1,
				TextSize = 11,
				TextColor3 = Win.color3(row.repeatOf and theme.warning or theme.textDim),
			})
			ledgerRows[#ledgerRows + 1] = label
		end
		ledgerList.CanvasSize = UDim2.new(0, 0, 0, #rows * 18)
	end
	app.refreshLedger = refreshLedger

	-- --------------------------------------------------------------- palette
	local commands = {}
	local function addCommand(cmd) commands[#commands + 1] = cmd end

	local function rebuildCommands()
		commands = {}
		addCommand({
			id = "toggle-ui", label = "Toggle Workbench", category = "View",
			keywords = "window show hide gui",
			run = function() return win.toggle() end,
		})
		addCommand({
			id = "toggle-hud", label = "Toggle HUD", category = "View",
			keywords = "hud overlay status",
			run = function() return hud.setVisible(not hud.visible) end,
		})
		addCommand({
			id = "save-checkpoint", label = "Create Save Point (checkpoint)", category = "Loop",
			keywords = "save checkpoint set",
			run = function()
				local cp = session.engine:createCheckpoint({ label = "Manual save" })
				return cp and cp.label
			end,
		})
		addCommand({
			id = "reset-loop", label = "Reset Everything (clear memory)", category = "Loop",
			keywords = "reset wipe clear new game",
			run = function()
				session.engine:reset({ clearLedger = true })
				refreshLedger()
				return "reset"
			end,
		})
		addCommand({
			id = "speak-taboo", label = "Say \"Return by Death\" (taboo)", category = "Ability",
			keywords = "taboo speak witch heart crush",
			run = function()
				local ability = session.ability
				if not ability then return nil end
				local res = ability.speak("return by death")
				if res.triggered then
					session.die(nil, { kind = "taboo", cause = "spoke the taboo" })
				end
				return res.message
			end,
		})
		addCommand({
			id = "mute-sound", label = "Mute / Unmute Sound", category = "Audio",
			keywords = "mute audio sfx music",
			run = function()
				return session.audio.setMuted(not session.audio.muted)
			end,
		})
		addCommand({
			id = "rebuild-audio", label = "Rebuild Generated Sound Cache", category = "Audio",
			keywords = "audio cache regenerate writefile getcustomasset",
			run = function()
				session.audio.cache.clear()
				session.audio.warm(function() end)
				return "rebuilding"
			end,
		})
		addCommand({
			id = "audio-sources", label = "Show Audio Sources (user file / synth)", category = "Audio",
			keywords = "audio source mp3 ogg import where from which",
			run = function()
				local report = session.audio.sources()
				print("[RBD] audio source report - import folder: " .. tostring(report.importDir))
				for _, row in ipairs(report.rows) do
					print(string.format("  %-16s %-9s %s%s",
						row.cue, row.origin,
						tostring(row.detail or ""),
						row.failed and "  [FAILED -> synth]" or ""))
				end
				if #report.rejected > 0 then
					print("[RBD] rejected files:")
					for _, e in ipairs(report.rejected) do
						print(string.format("  %-28s %s", e.file, tostring(e.reason)))
					end
				end
				if #report.unmatched > 0 then
					print("[RBD] unrecognised filenames (rename to a cue id):")
					for _, e in ipairs(report.unmatched) do
						print("  " .. e.file)
					end
				end
				return report
			end,
		})
		addCommand({
			id = "audio-rescan", label = "Rescan Import Folder for My Audio", category = "Audio",
			keywords = "rescan refresh import reload mp3 my audio",
			run = function()
				local scan = session.audio.refreshSources()
				local count = 0
				for _ in pairs(scan.map) do count = count + 1 end
				session.audio.warm(function() end)
				return string.format("%d user file(s) matched", count)
			end,
		})
		addCommand({
			id = "audio-preflight", label = "Preflight-Play Every Audio Cue", category = "Audio",
			keywords = "preflight verify test audio check load",
			run = function()
				local report = session.audio.sources()
				for _, row in ipairs(report.rows) do
					session.audio.preflight(row.cue)
				end
				return "preflighting " .. #report.rows .. " cues"
			end,
		})
		addCommand({
			id = "audio-open-folder", label = "Show Import Folder Path", category = "Audio",
			keywords = "folder path where put mp3 drop",
			run = function()
				local dir = session.audio.cache.importDir
				print("[RBD] drop audio files in: " .. tostring(dir))
				print("[RBD] recognised names: call_of_the_witch.mp3, return_by_death.ogg,")
				print("[RBD]                   heart_crush.flac, death_sting.mp3, 1.mp3 .. 13.mp3")
				return dir
			end,
		})
		addCommand({
			id = "play-sting", label = "Play Return by Death Sting", category = "Audio",
			keywords = "sound test play cue sting",
			run = function() return session.audio.play("return_by_death") ~= nil end,
		})
		addCommand({
			id = "export-ledger", label = "Export Ledger JSON (writefile)", category = "Data",
			keywords = "export save json ledger",
			run = function()
				return session.vault:saveLedger(session.engine.ledger) and "exported" or "failed"
			end,
		})
		addCommand({
			id = "persist", label = "Save Settings + Ledger (writefile)", category = "Data",
			keywords = "persist save settings vault",
			run = function() return session.persist() end,
		})
		addCommand({
			id = "stats", label = "Show Loop Statistics", category = "Debug",
			keywords = "stats analytics counts",
			run = function()
				local s = session.engine.ledger:stats()
				print(string.format(
					"[RBD] %d deaths over %d loops. worst: %dx in loop %d. %s",
					s.deaths, s.iterations, s.deadliestIterationCount,
					s.deadliestIteration, Util.formatCounts(s.byType, 4)
				))
				return s
			end,
		})
		addCommand({
			id = "bundled-recording", label = "Show Bundled Recording Status", category = "Audio",
			keywords = "recording mp3 fetch bundled download import call of the witch",
			run = function()
				local loader = session.audio and session.audio.cache
				if not loader or not loader.bundled then return "Audio cache unavailable." end
				local info = loader.bundled()
				if info.ok then
					print(string.format(
						"[RBD] recording %s -> %s (%d bytes)%s",
						info.cue, tostring(info.path), info.bytes or 0,
						info.existing and " (already on disk)" or " (downloaded just now)"
					))
				else
					print("[RBD] recording not fetched: " .. tostring(info.reason))
					print("[RBD] drop an mp3 at " .. tostring(session.config.audio.importDirs and
						session.config.audio.importDirs[1] or "return-by-death/audio/import"))
				end
				return info
			end,
		})

		addCommand({
			id = "refetch-recording", label = "Re-download the Bundled Recording", category = "Audio",
			keywords = "fetch redownload recording mp3 refresh",
			run = function()
				local loader = session.audio and session.audio.cache
				if not loader or not loader.refetchBundled then return "Audio cache unavailable." end
				local info = loader.refetchBundled()
				loader.refreshSources()
				print("[RBD] refetch: " .. (info.ok and "ok" or tostring(info.reason)))
				return info
			end,
		})

		addCommand({
			id = "save-points", label = "Show Save Points (autosave history)", category = "Loop",
			keywords = "autosave checkpoint history save position",
			run = function()
				local autosave = session.engine.autosave
				if not autosave then return "Autosave is disabled." end
				local index, total = autosave:info()
				local lines = { "[RBD] " .. autosave:describe() }
				for i = 1, total do
					local pos = autosave.history[i]
					local marker = i == index and " <- current" or ""
					lines[#lines + 1] = string.format(
						"  %d. (%.1f, %.1f, %.1f)%s", i,
						pos.x or 0, pos.y or 0, pos.z or 0, marker
					)
				end
				print(table.concat(lines, "\n"))
				return lines
			end,
		})

		addCommand({
			id = "rollback-save", label = "Step Back One Save Point", category = "Loop",
			keywords = "rollback rewind save point escape death loop",
			run = function()
				local autosave = session.engine.autosave
				if not autosave then return false end
				local ok = autosave:rollback(1)
				if ok then
					print("[RBD] stepped back to save point " .. autosave:label())
				else
					print("[RBD] already at the earliest save point.")
				end
				return ok
			end,
		})

		addCommand({
			id = "witch-grip", label = "Trigger the Witch's Grip (screen effect)", category = "View",
			keywords = "vfx blur effect warp screen witch",
			run = function()
				if not session.vfx then return "VFX is disabled." end
				session.vfx:warp({})
				return session.vfx:describe()
			end,
		})

		addCommand({
			id = "chat-stats", label = "Show Taboo / Chat Statistics", category = "Ability",
			keywords = "taboo chat censor blocked messages",
			run = function()
				local stats = session.chat and session.chat:stats() or nil
				if not stats then return "The chat hook is disabled." end
				print(string.format(
					"[RBD] chat: %d seen, %d blocked, %d skipped, hook %s (%s)",
					stats.seen, stats.blocked, stats.skipped,
					tostring(stats.armed), tostring(stats.mode)
				))
				return stats
			end,
		})

		for _, id in ipairs(Cues.CUES) do
			addCommand({
				id = "play-cue-" .. id, label = "Play cue: " .. id, category = "Audio",
				keywords = "sound cue " .. id,
				run = function() return session.audio.play(id, { force = true }) ~= nil end,
			})
		end
		for _, themeEntry in ipairs(Mods.listThemes()) do
			addCommand({
				id = "theme-" .. themeEntry.id, label = "Theme: " .. themeEntry.name, category = "Theme",
				keywords = "theme colour color " .. themeEntry.id,
				run = function()
					app.setTheme(themeEntry.id)
					return themeEntry.id
				end,
			})
		end
		for _, preset in ipairs(Mods.listPresets()) do
			addCommand({
				id = "preset-" .. preset.id, label = "Preset: " .. preset.name, category = "Preset",
				keywords = "preset difficulty " .. preset.id,
				run = function() return app.setPreset(preset.id) end,
			})
		end
		return commands
	end

	rebuildCommands()

	local palette = PaletteUI.create(win.body, {
		theme = theme,
		getCommands = function() return commands end,
		onRun = function(cmd)
			session.events:emit("commandRun", { id = cmd.id })
			return cmd.run and cmd.run()
		end,
	})
	app.palette = palette

	if UIS then
		track(UIS.InputBegan:Connect(function(input, processed)
			if processed then return end
			local key = input.KeyCode
			if key == Enum.KeyCode.K
				and (UIS.IsKeyDown(Enum.KeyCode.LeftControl) or UIS.IsKeyDown(Enum.KeyCode.RightControl)) then
				palette.toggle()
			elseif key == Enum.KeyCode.Escape and palette.open then
				palette.hide()
			elseif key == Enum.KeyCode.F2 then
				hud.setVisible(not hud.visible)
			end
		end))
	end

	-- -------------------------------------------------------------- reactions
	session.events:on("died", function(payload)
		if vignette then
			vignette.pulse(0.55 + (payload.severity or 0.5) * 0.4)
		end
		refreshLedger()
	end)
	session.events:on("respawned", function()
		if vignette then vignette.setIntensity(0) end
		refreshLedger()
	end)
	session.events:on("breakdown", function()
		if vignette then vignette.pulse(0.9) end
	end)
	session.events:on("reset", function() refreshLedger() end)

	-- ------------------------------------------------------------------ tick
	function app.setTheme(id)
		local nextTheme = Mods.getTheme(id)
		theme = nextTheme
		app.theme = theme
		win.setTheme(theme)
		hud.setTheme(theme)
		session.config.ui.theme = theme.id
		return theme.id
	end

	function app.setPreset(id)
		local preset = Mods.getPreset(id)
		for scope, values in pairs(preset.patch or {}) do
			if session.config[scope] then
				for key, value in pairs(values) do
					session.config[scope][key] = value
				end
			end
		end
		return preset.id
	end

	function app.tick(dt)
		session.tick(dt)
		hud.render()
	end

	app.running = true
	function app.startLoop()
		spawn(function()
			local last = 0
			while app.running do
				local now = Util.now()
				local dt = math.min(now - last, 0.25)
				last = now
				if dt < 0 then dt = 0 end
				pcall(app.tick, dt)
				wait(0.05)
			end
		end)
	end

	function app.unload()
		app.running = false
		for i = 1, #conns do pcall(function() conns[i]:Disconnect() end) end
		conns = {}
		pcall(function() palette.destroy() end)
		pcall(function() hud.destroy() end)
		pcall(function() if vignette then vignette.destroy() end end)
		pcall(function() win.destroy() end)
	end

	refreshLedger()
	app.startLoop()
	return app
end

return M
