--!optimize 2
-- src/ui/widgets.lua
-- Small, reusable Roblox GUI builders. Each returns the Instance (and, where
-- useful, a handle table) and is safe to call off-platform for tests: when
-- there is no `Instance.new` the builder returns a plain data table instead.
local Win = require("ui-lib.window")

local M = {}

local function hasInstances()
	return type(Instance) == "table" or type(Instance) == "userdata"
end

function M.supported()
	return hasInstances() and type(Instance.new) == "function"
end

local function make(className, props, parent)
	if not M.supported() then
		return props or {}
	end
	local ok, inst = pcall(Instance.new, className)
	if not ok or not inst then return props or {} end
	for k, v in pairs(props or {}) do
		pcall(function() inst[k] = v end)
	end
	if parent then pcall(function() inst.Parent = parent end) end
	return inst
end

M.make = make

function M.frame(parent, props)
	local base = {
		BackgroundColor3 = Win.color3({ 22, 16, 24 }),
		BorderSizePixel = 0,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	return make("Frame", base, parent)
end

function M.label(parent, text, props)
	local base = {
		BackgroundTransparency = 1,
		Font = Enum and Enum.Font.Gotham or nil,
		TextSize = 13,
		TextColor3 = Win.color3({ 232, 222, 226 }),
		TextXAlignment = Enum and Enum.TextXAlignment.Left or nil,
		Text = tostring(text or ""),
		Size = UDim2 and UDim2.new(1, 0, 0, 18) or nil,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	return make("TextLabel", base, parent)
end

function M.button(parent, text, props)
	local base = {
		BackgroundColor3 = Win.color3({ 30, 22, 33 }),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum and Enum.Font.GothamBold or nil,
		TextSize = 13,
		TextColor3 = Win.color3({ 232, 222, 226 }),
		Text = tostring(text or ""),
		Size = UDim2 and UDim2.new(0, 120, 0, 28) or nil,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	local btn = make("TextButton", base, parent)
	if btn and M.supported() then
		local corner = make("UICorner", { CornerRadius = UDim.new(0, 5) }, btn)
		_ = corner
	end
	return btn
end

function M.bar(parent, props)
	local base = {
		BackgroundColor3 = Win.color3({ 30, 22, 33 }),
		BorderSizePixel = 0,
		Size = UDim2 and UDim2.new(1, 0, 0, 6) or nil,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	local track = make("Frame", base, parent)
	local fill = make("Frame", {
		BackgroundColor3 = Win.color3({ 196, 32, 58 }),
		BorderSizePixel = 0,
		Size = UDim2 and UDim2.new(1, 0, 1, 0) or nil,
	}, track)
	if track and M.supported() then
		make("UICorner", { CornerRadius = UDim.new(0, 3) }, track)
		make("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
	end
	return track, fill
end

function M.scrollingList(parent, props)
	local base = {
		BackgroundTransparency = 1,
		Size = UDim2 and UDim2.new(1, 0, 1, 0) or nil,
		CanvasSize = UDim2 and UDim2.new(0, 0, 0, 0) or nil,
		ScrollBarThickness = 4,
	}
	for k, v in pairs(props or {}) do base[k] = v end
	return make("ScrollingFrame", base, parent)
end

function M.divider(parent, height)
	return M.frame(parent, {
		BackgroundColor3 = Win.color3({ 58, 34, 44 }),
		Size = UDim2 and UDim2.new(1, 0, 0, height or 1) or nil,
		BackgroundTransparency = 0,
	})
end

-- Full-screen death vignette: radial red-black darkening with a pulse.
function M.createVignette(parent, theme)
	if not M.supported() then return { setIntensity = function() end } end
	local frame = make("Frame", {
		Name = "RBD_Vignette",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Win.color3(theme and theme.vignette or { 8, 0, 2 }),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 50,
	}, parent)
	local grad = make("UIGradient", {
		Transparency = NumberSequence and NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.45, 0.9),
			NumberSequenceKeypoint.new(1, 0.15),
		}) or nil,
		Rotation = 90,
	}, frame)
	_ = grad
	local handle = { frame = frame, intensity = 0 }
	function handle.setIntensity(value)
		handle.intensity = math.max(0, math.min(value or 0, 1))
		if frame then
			frame.BackgroundTransparency = 1 - handle.intensity * 0.92
		end
		return handle.intensity
	end
	function handle.pulse(strength)
		handle.setIntensity(strength or 0.8)
		if type(task) == "table" and type(task.delay) == "function" and frame then
			task.delay(0.35, function()
				handle.setIntensity((strength or 0.8) * 0.25)
			end)
		end
	end
	function handle.destroy()
		if frame then pcall(function() frame:Destroy() end) end
	end
	return handle
end

return M
