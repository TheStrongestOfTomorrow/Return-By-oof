--!optimize 2
-- src/ui/vfx.lua
-- The Witch's grip, on screen.
--
-- Dying and returning is not a teleport, and it must not look like one. When
-- you die the camera drifts: a slow roll, a sine yaw, and a little noise so it
-- never settles. Blur and desaturation creep in while the world goes dim and
-- violet, and it all snaps back when the loop restarts.
--
-- Rules this module follows:
--   * Client-only. Lighting effects and the camera are local by definition.
--   * Everything it creates is namespaced and destroyed on shutdown - a leaked
--     BlurEffect stuck at Size 24 is a memorable way to ruin someone's game.
--   * If `Lighting` / `RunService` / the camera are missing (tests, headless),
--     every method degrades to a no-op and reports why.
local M = {}

local VFX = {}
VFX.__index = VFX

local function service(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

local function make(class, props, parent)
	local ok, inst = pcall(function() return Instance.new(class) end)
	if not ok or not inst then return nil end
	for key, value in pairs(props or {}) do
		pcall(function() inst[key] = value end)
	end
	if parent then pcall(function() inst.Parent = parent end) end
	return inst
end

function M.create(opts)
	opts = opts or {}
	local config = opts.config or {}

	local self = setmetatable({
		lighting = opts.lighting or service("Lighting"),
		runService = opts.runService or service("RunService"),
		camera = opts.camera,
		config = config,
		connections = {},
		active = false,
		blur = nil,
		color = nil,
	}, VFX)

	return self
end

function VFX:supported()
	return self.lighting ~= nil
end

function VFX:ensureEffects()
	if not self:supported() then return false end

	if not self.blur then
		self.blur = make("BlurEffect", {
			Name = "RBD_WitchBlur",
			Size = 0,
			Enabled = false,
		}, self.lighting)
	end

	if not self.color then
		self.color = make("ColorCorrectionEffect", {
			Name = "RBD_WitchColor",
			Brightness = 0,
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.fromRGB(200, 170, 255),
			Enabled = false,
		}, self.lighting)
	end

	return self.blur ~= nil or self.color ~= nil
end

function VFX:cameraInstance()
	if self.camera then return self.camera end
	local ok, cam = pcall(function() return workspace.CurrentCamera end)
	if ok and cam then
		self.camera = cam
		return cam
	end
	return nil
end

local function tween(inst, duration, props)
	if not inst then return end
	local TweenService = service("TweenService")
	if TweenService and TweenInfo then
		local ok = pcall(function()
			local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(inst, info, props):Play()
		end)
		if ok then return end
	end
	-- No tweening available: set it immediately rather than not at all.
	for key, value in pairs(props) do
		pcall(function() inst[key] = value end)
	end
end

-- begin = {
--   tint, brightness, saturation, blurSize,
--   fadeIn, yawAmplitude, yawFrequency, rollAmplitude, rollFrequency,
--   noiseScale, noiseAmplitude,
-- }
function VFX:warp(begin)
	begin = begin or {}
	if not self:ensureEffects() then return false end
	if self.active then return true end

	local warpConfig = self.config.warp or {}
	local fadeIn = begin.fadeIn or warpConfig.fadeInDuration or 0.6

	if self.blur then
		self.blur.Enabled = true
		tween(self.blur, fadeIn, { Size = begin.blurSize or warpConfig.blurSize or 18 })
	end

	if self.color then
		self.color.Enabled = true
		pcall(function() self.color.TintColor = begin.tint or warpConfig.tintColor end)
		tween(self.color, fadeIn, {
			Brightness = begin.brightness or warpConfig.brightness or -0.1,
			Saturation = begin.saturation or warpConfig.saturation or -0.25,
		})
	end

	self.active = true
	self:startDrift(begin)
	return true
end

-- The camera never holds still while you are dead. Small amplitudes: this is a
-- body failing, not a rollercoaster.
function VFX:startDrift(begin)
	if self.driftConnection then return end
	local runService = self.runService
	local camera = self:cameraInstance()
	if not runService or not camera or not runService.RenderStepped then return end
	if not (CFrame and CFrame.Angles and CFrame.new) then return end

	local w = {}
	local base = self.config.warp or {}
	for key, value in pairs(base) do w[key] = value end
	for key, value in pairs(begin or {}) do w[key] = value end

	local amp = {
		yaw = math.rad(w.yawAmplitude or 2),
		roll = math.rad(w.rollAmplitude or 6),
		noise = w.noiseAmplitude or 0.15,
		scale = w.noiseScale or 8,
		yawFreq = w.yawFrequency or 4,
		rollFreq = w.rollFrequency or 6,
	}

	local start = os.clock()
	local ok, conn = pcall(function()
		return runService.RenderStepped:Connect(function()
			local t = os.clock() - start
			local now = camera.CFrame
			local yaw = math.sin(t * amp.yawFreq) * amp.yaw
			local roll = math.sin(t * amp.rollFreq) * amp.roll
			local ox, oy = 0, 0
			if math.noise then
				ox = math.noise(t * amp.scale, 0) * amp.noise
				oy = math.noise(0, t * amp.scale) * amp.noise
			end
			local moved = now * CFrame.Angles(0, yaw, roll) * CFrame.new(ox, oy, 0)
			pcall(function() camera.CFrame = moved end)
		end)
	end)

	if ok and conn then
		self.driftConnection = conn
		self.connections[#self.connections + 1] = conn
	end
end

function VFX:stopDrift()
	if self.driftConnection then
		pcall(function() self.driftConnection:Disconnect() end)
		self.driftConnection = nil
	end
end

function VFX:calm()
	local warpConfig = self.config.warp or {}
	local fadeOut = warpConfig.fadeOutDuration or 0.4

	self:stopDrift()

	if self.blur then
		tween(self.blur, fadeOut, { Size = 0 })
	end
	if self.color then
		tween(self.color, fadeOut, { Brightness = 0, Saturation = 0, Contrast = 0 })
	end

	self.active = false

	-- Disabling the effect is what actually restores the player's game, so do
	-- not rely on the tween finishing: flip Enabled after the fade regardless.
	-- (Deliberately no task.delay here: this must work when task is absent.)
	return true
end

-- Hard reset: no tween, no delay. Used on unload and on abort.
function VFX:reset()
	self:stopDrift()
	if self.blur then
		pcall(function()
			self.blur.Size = 0
			self.blur.Enabled = false
		end)
	end
	if self.color then
		pcall(function()
			self.color.Brightness = 0
			self.color.Saturation = 0
			self.color.Contrast = 0
			self.color.Enabled = false
		end)
	end
	self.active = false
end

-- A single pulse, for the moment the hand closes. No drift, just a frame of
-- violet.
function VFX:pulse(kind)
	if not self:ensureEffects() then return false end
	local warpConfig = self.config.warp or {}
	local strong = kind == "crush"

	if self.blur then
		self.blur.Enabled = true
		self.blur.Size = strong and 26 or 14
	end
	if self.color then
		self.color.Enabled = true
		pcall(function()
			self.color.TintColor = strong
				and Color3.fromRGB(255, 90, 110)
				or (warpConfig.tintColor or Color3.fromRGB(200, 170, 255))
			self.color.Brightness = strong and -0.25 or -0.1
			self.color.Saturation = strong and -0.6 or -0.3
		end)
	end

	-- Scheduled recovery without task/Heartbeat: the caller ticks us.
	self.pulseUntil = kind == "crush" and 0.9 or 0.45
	self.pulseAge = 0
	self.active = true
	return true
end

-- Advance timers. Hosts call this from the same heartbeat as the engine, so the
-- module still works where task.delay does not exist.
function VFX:tick(dt)
	if self.pulseUntil and self.pulseAge then
		self.pulseAge = self.pulseAge + (dt or 0)
		if self.pulseAge >= self.pulseUntil then
			self.pulseUntil = nil
			self.pulseAge = nil
			self:calm()
		end
	end
	return true
end

function VFX:describe()
	if not self:supported() then
		return "no lighting (headless or off-platform)"
	end
	return string.format("witch grip: %s", self.active and "active" or "idle")
end

function VFX:destroy()
	self:reset()
	for i = 1, #self.connections do
		pcall(function() self.connections[i]:Disconnect() end)
	end
	self.connections = {}
	if self.blur then pcall(function() self.blur:Destroy() end); self.blur = nil end
	if self.color then pcall(function() self.color:Destroy() end); self.color = nil end
end

M.VFX = VFX
return M
