--!optimize 2
-- ui-lib/window.lua
-- Draggable, resizable ScreenGui window manager. Every Roblox call is guarded
-- so the module loads (and the tests run) off-platform.
local M = {}

local function getService(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

function M.color3(rgb)
	if type(Color3) == "userdata" or type(Color3) == "table" then
		if Color3.fromRGB then
			return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
	end
	return rgb
end

function M.udim2(x, y)
	if type(UDim2) == "table" or type(UDim2) == "userdata" then
		if UDim2.fromOffset then return UDim2.fromOffset(x, y) end
	end
	return { x, y }
end

local function resolveParent()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	local coreGui = getService("CoreGui")
	if coreGui then
		local ok = pcall(function() return coreGui.Name end)
		if ok then return coreGui end
	end
	local players = getService("Players")
	if players and players.LocalPlayer then
		local ok, gui = pcall(function()
			return players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
				or players.LocalPlayer:WaitForChild("PlayerGui", 5)
		end)
		if ok then return gui end
	end
	return nil
end

function M.createWindow(opts)
	opts = opts or {}
	local parent = opts.parent or resolveParent()
	if not parent then
		return nil, "no Roblox GUI container available (expected off-platform)"
	end
	local UIS = getService("UserInputService")
	local theme = opts.theme or {}
	local title = opts.title or "Return by Death"
	local width = opts.width or 640
	local height = opts.height or 460
	local minW = opts.minWidth or 420
	local minH = opts.minHeight or 300

	local connections = {}
	local function track(conn)
		if conn then connections[#connections + 1] = conn end
		return conn
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = opts.name or "RBD_ScreenGui"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = opts.displayOrder or 60

	if type(syn) == "table" and type(syn.protect_gui) == "function" then
		pcall(syn.protect_gui, screen)
	end
	screen.Parent = parent

	local root = Instance.new("Frame")
	root.Name = "Window"
	root.Size = M.udim2(width, height)
	root.Position = M.udim2(opts.x or 40, opts.y or 90)
	root.BackgroundColor3 = M.color3(theme.windowBg or { 14, 10, 16 })
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Active = true
	root.Draggable = true
	root.Parent = screen

	local stroke = Instance.new("UIStroke")
	stroke.Color = M.color3(theme.border or { 58, 34, 44 })
	stroke.Thickness = 1
	stroke.Parent = root

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = root

	local bar = Instance.new("Frame")
	bar.Name = "TitleBar"
	bar.Size = UDim2.new(1, 0, 0, 30)
	bar.BackgroundColor3 = M.color3(theme.panel or { 22, 16, 24 })
	bar.BorderSizePixel = 0
	bar.Parent = root

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 10, 0, 0)
	label.Size = UDim2.new(1, -40, 1, 0)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = M.color3(theme.text or { 232, 222, 226 })
	label.Text = title
	label.Parent = bar

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Size = UDim2.new(0, 24, 0, 24)
	close.Position = UDim2.new(1, -28, 0, 3)
	close.BackgroundColor3 = M.color3(theme.danger or { 226, 58, 74 })
	close.BackgroundTransparency = 0.55
	close.Text = "×"
	close.TextSize = 16
	close.Font = Enum.Font.GothamBold
	close.TextColor3 = M.color3(theme.text or { 232, 222, 226 })
	close.BorderSizePixel = 0
	close.Parent = bar

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.new(0, 0, 0, 30)
	body.Size = UDim2.new(1, 0, 1, -30)
	body.BackgroundTransparency = 1
	body.Parent = root

	local win = {
		screen = screen,
		root = root,
		body = body,
		bar = bar,
		title = label,
		connections = connections,
		visible = true,
	}

	function win.track(conn) return track(conn) end

	function win.setVisible(value)
		win.visible = value ~= false
		root.Visible = win.visible
		return win.visible
	end

	function win.toggle() return win.setVisible(not win.visible) end

	function win.setTitle(text) label.Text = tostring(text) end

	function win.setTheme(next)
		theme = next or theme
		root.BackgroundColor3 = M.color3(theme.windowBg)
		bar.BackgroundColor3 = M.color3(theme.panel)
		label.TextColor3 = M.color3(theme.text)
		stroke.Color = M.color3(theme.border)
	end

	function win.destroy()
		for i = 1, #connections do
			pcall(function() connections[i]:Disconnect() end)
		end
		connections = {}
		pcall(function() screen:Destroy() end)
	end

	if close then
		track(close.MouseButton1Click:Connect(function()
			win.setVisible(false)
		end))
	end

	-- Drag by title bar (drag is disabled by default so it does not fight
	-- buttons inside the body).
	root.Draggable = false
	local dragging, dragStart, startPos = false, nil, nil
	track(bar.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		dragging = true
		dragStart = input.Position
		startPos = root.Position
	end))
	track(bar.InputEnded:Connect(function()
		dragging = false
	end))
	if UIS then
		track(UIS.InputChanged:Connect(function(input)
			if not dragging then return end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement
				and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local delta = input.Position - dragStart
			root.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end))
	end

	-- Resize grip
	local grip = Instance.new("TextButton")
	grip.Name = "Resize"
	grip.Size = UDim2.new(0, 14, 0, 14)
	grip.Position = UDim2.new(1, -16, 1, -16)
	grip.BackgroundTransparency = 1
	grip.Text = "◢"
	grip.TextColor3 = M.color3(theme.textDim or { 158, 140, 150 })
	grip.TextSize = 11
	grip.Parent = root

	local resizing, resizeStart, sizeStart = false, nil, nil
	track(grip.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		resizing = true
		resizeStart = input.Position
		sizeStart = root.Size
	end))
	track(grip.InputEnded:Connect(function() resizing = false end))
	if UIS then
		track(UIS.InputChanged:Connect(function(input)
			if not resizing then return end
			local delta = input.Position - resizeStart
			root.Size = UDim2.new(
				0, math.max(minW, sizeStart.X.Offset + delta.X),
				0, math.max(minH, sizeStart.Y.Offset + delta.Y)
			)
		end))
	end

	win.minWidth = minW
	win.minHeight = minH
	win.width = width
	win.height = height
	return win
end

return M
