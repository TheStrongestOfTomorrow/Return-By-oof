--!optimize 2
-- src/ui/palette.lua
-- Ctrl+K command palette with fuzzy filtering, keyboard navigation and inline
-- text prompts. This is the only "menu" in the app, so every action is a
-- command object: { id, label, category, keywords, run, prompt }.
local Widgets = require("src.ui.widgets")
local Win = require("ui-lib.window")

local M = {}

local function fuzzyScore(query, text)
	if query == "" then return 1 end
	local q = string.lower(query)
	local t = string.lower(text)
	local direct = t:find(q, 1, true)
	if direct then return 1000 - direct end
	local qi, score = 1, 0
	for ti = 1, #t do
		if string.byte(t, ti) == string.byte(q, qi) then
			score = score + 10
			qi = qi + 1
			if qi > #q then return score end
		end
	end
	return nil
end

M.fuzzyScore = fuzzyScore

-- Filter commands by query, matching label, category and keywords.
function M.filter(commands, query)
	local scored = {}
	for i = 1, #commands do
		local cmd = commands[i]
		local best = fuzzyScore(query, cmd.label) or 0
		local cat = fuzzyScore(query, cmd.category or "") or 0
		local kw = fuzzyScore(query, cmd.keywords or "") or 0
		local score = math.max(best, cat * 0.6, kw * 0.7)
		if score > 0 then
			scored[#scored + 1] = { cmd = cmd, score = score, order = i }
		end
	end
	table.sort(scored, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.order < b.order
	end)
	local out = {}
	for i = 1, #scored do out[i] = scored[i].cmd end
	return out
end

function M.create(parent, opts)
	opts = opts or {}
	local theme = opts.theme or {}
	local getCommands = opts.getCommands or function() return {} end
	local onRun = opts.onRun

	local palette = {
		open = false,
		query = "",
		index = 1,
		commands = {},
		filtered = {},
	}

	-- Headless fallback: everything still works, just without pixels.
	if not Widgets.supported() then
		palette.refilter = function()
			palette.commands = getCommands()
			palette.filtered = M.filter(palette.commands, palette.query)
			return palette.filtered
		end
		palette.show = function() palette.open = true; return palette.refilter() end
		palette.hide = function() palette.open = false end
		palette.toggle = function()
			if palette.open then palette.hide() else palette.show() end
			return palette.open
		end
		palette.setQuery = function(q)
			palette.query = q or ""
			return palette.refilter()
		end
		palette.run = function(idOrIndex)
			palette.refilter()
			local cmd
			if type(idOrIndex) == "string" then
				for i = 1, #palette.filtered do
					if palette.filtered[i].id == idOrIndex then cmd = palette.filtered[i] break end
				end
			else
				cmd = palette.filtered[idOrIndex or palette.index]
			end
			if not cmd then return nil, "no matching command" end
			return onRun and onRun(cmd) or cmd.run and cmd.run()
		end
		palette.destroy = function() end
		palette.refilter()
		return palette
	end

	local root = Widgets.frame(parent, {
		Name = "RBD_Palette",
		Size = UDim2.new(0, 460, 0, 330),
		Position = UDim2.new(0.5, -230, 0.5, -165),
		BackgroundColor3 = Win.color3(theme.windowBg or { 14, 10, 16 }),
		BackgroundTransparency = 0.04,
		Visible = false,
		ZIndex = 60,
	})
	Widgets.make("UIStroke", {
		Color = Win.color3(theme.border or { 58, 34, 44 }), Thickness = 1,
	}, root)
	Widgets.make("UICorner", { CornerRadius = UDim.new(0, 8) }, root)

	local input = Widgets.make("TextBox", {
		Name = "Query",
		Size = UDim2.new(1, -24, 0, 34),
		Position = UDim2.new(0, 12, 0, 12),
		BackgroundColor3 = Win.color3(theme.panel or { 22, 16, 24 }),
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		PlaceholderText = "Find a command…  (Esc to close)",
		PlaceholderColor3 = Win.color3(theme.textDim or { 158, 140, 150 }),
		Text = "",
		TextSize = 14,
		TextColor3 = Win.color3(theme.text or { 232, 222, 226 }),
		Font = Enum.Font.Gotham,
	}, root)

	local list = Widgets.scrollingList(root, {
		Position = UDim2.new(0, 12, 0, 56),
		Size = UDim2.new(1, -24, 1, -70),
	})
	Widgets.make("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)

	local rows = {}

	local function render()
		for i = 1, #rows do
			pcall(function() rows[i]:Destroy() end)
		end
		rows = {}
		for i = 1, #palette.filtered do
			local cmd = palette.filtered[i]
			local selected = (i == palette.index)
			local row = Widgets.button(list, "", {
				Size = UDim2.new(1, -6, 0, 30),
				LayoutOrder = i,
				BackgroundColor3 = selected
					and Win.color3(theme.accentAlt or { 128, 22, 84 })
					or Win.color3(theme.panel or { 22, 16, 24 }),
				BackgroundTransparency = selected and 0.25 or 0.55,
				Text = "",
			})
			Widgets.label(row, cmd.label, {
				Position = UDim2.new(0, 10, 0, 0),
				Size = UDim2.new(1, -110, 1, 0),
				TextSize = 13,
				TextColor3 = Win.color3(theme.text or { 232, 222, 226 }),
			})
			Widgets.label(row, cmd.category or "", {
				Position = UDim2.new(1, -100, 0, 0),
				Size = UDim2.new(0, 92, 1, 0),
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Win.color3(theme.textDim or { 158, 140, 150 }),
			})
			row.MouseButton1Click:Connect(function()
				palette.index = i
				palette.run(i)
			end)
			rows[i] = row
		end
		list.CanvasSize = UDim2.new(0, 0, 0, #palette.filtered * 32)
	end

	function palette.refilter()
		palette.commands = getCommands()
		palette.filtered = M.filter(palette.commands, palette.query)
		if palette.index > #palette.filtered then palette.index = math.max(1, #palette.filtered) end
		render()
		return palette.filtered
	end

	function palette.show()
		palette.open = true
		root.Visible = true
		input.Text = ""
		palette.query = ""
		palette.index = 1
		palette.refilter()
		pcall(function() input:CaptureFocus() end)
		return true
	end

	function palette.hide()
		palette.open = false
		root.Visible = false
		pcall(function() input:ReleaseFocus() end)
		return false
	end

	function palette.toggle()
		if palette.open then return palette.hide() end
		return palette.show()
	end

	function palette.move(delta)
		if #palette.filtered == 0 then return end
		palette.index = ((palette.index - 1 + delta) % #palette.filtered) + 1
		render()
	end

	function palette.run(idOrIndex)
		local cmd
		if type(idOrIndex) == "string" then
			for i = 1, #palette.filtered do
				if palette.filtered[i].id == idOrIndex then cmd = palette.filtered[i] break end
			end
		else
			cmd = palette.filtered[idOrIndex or palette.index]
		end
		if not cmd then return nil, "no matching command" end
		palette.hide()
		if onRun then return onRun(cmd) end
		if cmd.run then return cmd.run() end
		return nil
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		palette.query = input.Text
		palette.index = 1
		palette.refilter()
	end)
	input.FocusLost:Connect(function(enter)
		if enter then palette.run() end
	end)

	palette.root = root
	palette.input = input

	function palette.destroy()
		pcall(function() root:Destroy() end)
	end

	return palette
end

return M
