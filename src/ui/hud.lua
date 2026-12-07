--!optimize 2
-- src/ui/hud.lua
-- Always-on status HUD: loop counter, will bar, trauma readout, last death.
--
-- The HUD is the emotional core of the feature - it is the only thing that
-- admits how many times this has happened. It also never lies about state.
local Widgets = require("src.ui.widgets")
local Win = require("ui-lib.window")
local Util = require("src.core.util")

local M = {}

local function color(theme, key, fallback)
	local rgb = (theme and theme[key]) or fallback
	return Win.color3(rgb)
end

function M.create(parent, session, opts)
	opts = opts or {}
	local theme = opts.theme or {}
	local hud = {
		parent = parent,
		session = session,
		theme = theme,
		visible = true,
	}

	if not Widgets.supported() then
		-- Headless / test mode: keep the same API, do nothing visual.
		hud.render = function() return session.engine:hud() end
		hud.setVisible = function(v) hud.visible = v ~= false; return hud.visible end
		hud.destroy = function() end
		return hud
	end

	local panel = Widgets.frame(parent, {
		Name = "RBD_HUD",
		Size = UDim2.new(0, 268, 0, 148),
		Position = UDim2.new(1, -288, 0, 24),
		Size = UDim2.new(0, 268, 0, 176),
		BackgroundColor3 = color(theme, "windowBg", { 14, 10, 16 }),
		BackgroundTransparency = 0.12,
	})
	Widgets.make("UIStroke", {
		Color = color(theme, "border", { 58, 34, 44 }),
		Thickness = 1,
	}, panel)
	Widgets.make("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)

	local stamp = Widgets.label(panel, "Loop 1 · 00:00.0", {
		Position = UDim2.new(0, 12, 0, 10),
		Size = UDim2.new(1, -24, 0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = color(theme, "accent", { 196, 32, 58 }),
	})

	local placeLabel = Widgets.label(panel, session.engine.world.place, {
		Position = UDim2.new(0, 12, 0, 26),
		Size = UDim2.new(1, -24, 0, 14),
		TextSize = 11,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})

	Widgets.label(panel, "WILL", {
		Position = UDim2.new(0, 12, 0, 46),
		Size = UDim2.new(0, 40, 0, 12),
		TextSize = 10,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})
	local willText = Widgets.label(panel, "100", {
		Position = UDim2.new(1, -52, 0, 46),
		Size = UDim2.new(0, 40, 0, 12),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = color(theme, "text", { 232, 222, 226 }),
	})
	local _, willFill = Widgets.bar(panel, {
		Name = "WillBar",
		Position = UDim2.new(0, 12, 0, 60),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = color(theme, "panelAlt", { 30, 22, 33 }),
	})
	if willFill then willFill.BackgroundColor3 = color(theme, "danger", { 226, 58, 74 }) end

	Widgets.label(panel, "TRAUMA", {
		Position = UDim2.new(0, 12, 0, 72),
		Size = UDim2.new(0, 60, 0, 12),
		TextSize = 10,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})
	local traumaText = Widgets.label(panel, "0.00", {
		Position = UDim2.new(1, -52, 0, 72),
		Size = UDim2.new(0, 40, 0, 12),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = color(theme, "text", { 232, 222, 226 }),
	})
	local _, traumaFill = Widgets.bar(panel, {
		Name = "TraumaBar",
		Position = UDim2.new(0, 12, 0, 86),
		Size = UDim2.new(1, -24, 0, 6),
		BackgroundColor3 = color(theme, "panelAlt", { 30, 22, 33 }),
	})
	if traumaFill then traumaFill.BackgroundColor3 = color(theme, "accent", { 196, 32, 58 }) end

	local deaths = Widgets.label(panel, "0 deaths remembered", {
		Position = UDim2.new(0, 12, 0, 100),
		Size = UDim2.new(1, -24, 0, 14),
		TextSize = 11,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})

	-- The save point counter. It ticks down on its own, which is the whole
	-- point: you do not control it.
	local savePoint = Widgets.label(panel, "Save 30s · 1/1", {
		Position = UDim2.new(0, 12, 0, 132),
		Size = UDim2.new(1, -24, 0, 14),
		TextSize = 10,
		TextColor3 = color(theme, "textDim", { 158, 140, 150 }),
	})

	local last = Widgets.label(panel, "", {
		Position = UDim2.new(0, 12, 0, 146),
		Size = UDim2.new(1, -24, 0, 22),
		TextSize = 10,
		TextWrapped = true,
		TextColor3 = color(theme, "accent", { 196, 32, 58 }),
	})

	hud.panel = panel
	hud.willFill = willFill
	hud.traumaFill = traumaFill

	function hud.render()
		local status = session.status()
		stamp.Text = session.engine.clock:stamp()
		placeLabel.Text = status.place
		willText.Text = string.format("%.0f", status.will)
		traumaText.Text = string.format("%.2f", status.trauma)
		if willFill then
			willFill.Size = UDim2.new(math.clamp and math.clamp(status.will / 100, 0, 1)
				or math.max(0, math.min(status.will / 100, 1)), 0, 1, 0)
			local warn = status.will <= 25
			willFill.BackgroundColor3 = warn
				and color(theme, "warning", { 214, 158, 62 })
				or color(theme, "danger", { 226, 58, 74 })
		end
		if traumaFill then
			local ratio = math.max(0, math.min(status.trauma / 10, 1))
			traumaFill.Size = UDim2.new(ratio, 0, 1, 0)
		end
		deaths.Text = string.format("%d deaths remembered", status.deaths)
		if savePoint then
			local autosave = session.engine.autosave
			local seconds = autosave and math.max(0, math.floor(autosave.countdown)) or 30
			savePoint.Text = string.format(
				"Save %ds \194\183 %s%s",
				seconds,
				tostring(status.savePoint or "0/0"),
				(status.rapidDeaths or 0) > 0 and ("  \226\154\160 rapid x" .. tostring(status.rapidDeaths)) or ""
			)
			-- Turn red while deaths are coming too fast to survive.
			savePoint.TextColor3 = (status.rapidDeaths or 0) > 0
				and color(theme, "danger", { 226, 58, 74 })
				or color(theme, "textDim", { 158, 140, 150 })
		end
		local row = session.engine.lastDeath
		last.Text = row and session.engine.ledger:tell(row) or ""
		return stamp.Text
	end

	function hud.setVisible(value)
		hud.visible = value ~= false
		if panel then panel.Visible = hud.visible end
		return hud.visible
	end

	function hud.setTheme(next)
		theme = next or theme
		if panel then panel.BackgroundColor3 = color(theme, "windowBg", { 14, 10, 16 }) end
		if stamp then stamp.TextColor3 = color(theme, "accent", { 196, 32, 58 }) end
	end

	function hud.destroy()
		if panel then pcall(function() panel:Destroy() end) end
	end

	hud.render()
	return hud
end

-- A compact console mirror, useful when no GUI is available (executors in
-- "headless" mode, or the test suite).
function M.createConsole(session)
	local lastRow = nil
	return {
		render = function()
			local line = session.engine:hud()
			if line ~= lastRow then
				lastRow = line
				print("[RBD] " .. line)
			end
			return line
		end,
		setVisible = function() end,
		destroy = function() end,
	}
end

M.Util = Util
return M
