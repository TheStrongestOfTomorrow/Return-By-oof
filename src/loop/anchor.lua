--!optimize 2
-- src/loop/anchor.lua
-- Ties the loop to the REAL character, not just the simulation.
--
-- This is the part the ScriptBlox / Rscripts "Return By Death" scripts get
-- right and a pure simulation does not: when you die, your actual
-- HumanoidRootPart goes back to where you were. Everything here is client-side
-- and guarded - if there is no Players.LocalPlayer (tests, Studio without a
-- character, headless) every method degrades to a no-op instead of erroring.
--
-- What is achievable from a client, stated plainly:
--   * reading your own character's CFrame / Humanoid      - always
--   * connecting Humanoid.Died to detect death            - always
--   * LoadCharacter() and setting your own root CFrame    - executor-dependent;
--     the server may correct position, and other players may not see the
--     teleport. We do it anyway because it is the best a client can do, and we
--     never claim otherwise.
--
-- Nothing here touches server storage, remotes, or other players.
local M = {}

local Anchor = {}
Anchor.__index = Anchor

local function getService(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

-- Position + orientation in a plain table, so an anchor can be JSON-serialised
-- into a checkpoint and restored after a rejoin.
function M.serialize(cframe)
	if type(cframe) ~= "userdata" and type(cframe) ~= "table" then return nil end
	local ok, pos = pcall(function() return cframe.Position end)
	if not ok or not pos then return nil end
	local look = cframe.LookVector
	return {
		x = pos.X, y = pos.Y, z = pos.Z,
		lx = look and look.X or 0,
		ly = look and look.Y or 0,
		lz = look and look.Z or -1,
	}
end

-- Rebuild a CFrame from a serialised anchor.
function M.toCFrame(data)
	if type(data) ~= "table" then return nil end
	if not (CFrame and CFrame.new and CFrame.lookAt) then return nil end
	local ok, cf = pcall(function()
		local pos = Vector3.new(data.x or 0, data.y or 0, data.z or 0)
		local look = pos + Vector3.new(data.lx or 0, data.ly or 0, data.lz or -1)
		return CFrame.lookAt(pos, look)
	end)
	return ok and cf or nil
end

function M.create(opts)
	opts = opts or {}
	local players = opts.players or getService("Players")
	local localPlayer = nil
	if players then
		local ok, lp = pcall(function() return players.LocalPlayer end)
		if ok then localPlayer = lp end
	end

	local self = setmetatable({
		players = players,
		localPlayer = localPlayer,
		connections = {},
		watchers = {},
		last = nil,          -- last captured serialised anchor
		lastRaw = nil,       -- the CFrame itself, for exact restoration
		history = {},
		enabled = opts.enabled ~= false,
		available = localPlayer ~= nil,
	}, Anchor)

	return self
end

-- ----------------------------------------------------------------------
-- Character access
-- ----------------------------------------------------------------------
function Anchor:character()
	if not self.localPlayer then return nil end
	local ok, char = pcall(function() return self.localPlayer.Character end)
	if ok and char then return char end
	return nil
end

-- Resolve a named child of the character. Prefers the Instance API, but falls
-- back to direct indexing: executor object wrappers and test doubles are plain
-- tables without FindFirstChild, and a nil here silently disables the ability.
function Anchor:find(class)
	local char = self:character()
	if not char then return nil end
	local ok, part = pcall(function() return char:FindFirstChild(class) end)
	if ok and part then return part end
	local okIndex, direct = pcall(function() return char[class] end)
	if okIndex then return direct end
	return nil
end

function Anchor:root()
	return self:find("HumanoidRootPart")
end

function Anchor:humanoid()
	return self:find("Humanoid")
end

function Anchor:isAlive()
	local hum = self:humanoid()
	if not hum then return false end
	local ok, health = pcall(function() return hum.Health end)
	return ok and type(health) == "number" and health > 0
end

function Anchor:health()
	local hum = self:humanoid()
	if not hum then return 0 end
	local ok, health = pcall(function() return hum.Health end)
	return ok and health or 0
end

-- ----------------------------------------------------------------------
-- Capture / restore
-- ----------------------------------------------------------------------
function Anchor:capture()
	if not self.enabled then return nil end
	local root = self:root()
	if not root then return nil end
	local ok, cf = pcall(function() return root.CFrame end)
	if not ok or not cf then return nil end
	self.lastRaw = cf
	self.last = M.serialize(cf)
	self.history[#self.history + 1] = self.last
	if #self.history > 32 then table.remove(self.history, 1) end
	return self.last
end

function Anchor:anchorData()
	return self.last
end

function Anchor:setAnchor(data, raw)
	if data then self.last = data end
	self.lastRaw = raw or (data and M.toCFrame(data)) or nil
	return self.last
end

-- Put the character back at the stored anchor. Returns true if it landed.
function Anchor:restore(anchorData, restoreOpts)
	restoreOpts = restoreOpts or {}
	if not self.enabled then return false end
	local entry = anchorData or self.last
	if not entry then return false end

	local root = self:root()
	if not root then return false end

	local cf = (not anchorData and self.lastRaw) or M.toCFrame(entry)
	if not cf then return false end

	-- Nudge up slightly: restoring exactly into the floor kills you again, which
	-- is the classic bug in the copy-paste versions of this script.
	local offset = restoreOpts.offset
	if offset == nil then offset = 0.5 end
	if offset ~= 0 and CFrame and CFrame.new then
		local ok, shifted = pcall(function() return cf * CFrame.new(0, offset, 0) end)
		if ok and shifted then cf = shifted end
	end

	local ok = pcall(function() root.CFrame = cf end)
	if not ok then return false end

	pcall(function() root.AssemblyLinearVelocity = Vector3.new(0, 0, 0) end)
	pcall(function() root.AssemblyAngularVelocity = Vector3.new(0, 0, 0) end)

	if restoreOpts.refill ~= false then
		local hum = self:humanoid()
		if hum then
			local okMax, maxHealth = pcall(function() return hum.MaxHealth end)
			pcall(function() hum.Health = okMax and maxHealth or 100 end)
		end
	end
	return true
end

-- Ask the client to respawn this character. Executor-dependent; false is fine.
function Anchor:forceRespawn()
	if not self.enabled or not self.localPlayer then return false end
	local ok = pcall(function() self.localPlayer:LoadCharacter() end)
	if not ok then
		local hum = self:humanoid()
		if hum then pcall(function() hum.Health = 0 end) end
		return false
	end
	return true
end

-- ----------------------------------------------------------------------
-- Death / respawn watching
-- ----------------------------------------------------------------------
function Anchor:track(connection)
	if connection then self.connections[#self.connections + 1] = connection end
	return connection
end

-- handlers = { onDeath(cause, health), onRespawn(), onHealth(health) }
function Anchor:watch(handlers)
	handlers = handlers or {}
	if not self.enabled then return false end

	local function bindCharacter(char)
		if not char then return end
		local hum = nil
		local okHum, found = pcall(function() return char:WaitForChild("Humanoid", 10) end)
		if okHum then hum = found end
		if not hum then
			local okIndex, direct = pcall(function() return char.Humanoid end)
			if okIndex then hum = direct end
		end
		if not hum then return end

		self:track(hum.Died:Connect(function(...)
			_ = ...
			-- Capture BEFORE the body is gone, or we anchor to the spawn point.
			self:capture()
			if handlers.onDeath then
				local ok, err = pcall(handlers.onDeath, "humanoid", self:health())
				if not ok and type(warn) == "function" then
					warn("[return-by-death] anchor onDeath failed: " .. tostring(err))
				end
			end
		end))

		if hum.HealthChanged then
			self:track(hum.HealthChanged:Connect(function(health)
				if handlers.onHealth then pcall(handlers.onHealth, health) end
			end))
		end

		if handlers.onRespawn then
			-- Give the new body a frame to exist before we move it.
			if type(task) == "table" and type(task.delay) == "function" then
				task.delay(0.15, function() pcall(handlers.onRespawn) end)
			else
				pcall(handlers.onRespawn)
			end
		end
	end

	local char = self:character()
	if char then bindCharacter(char) end

	if self.localPlayer then
		pcall(function()
			self:track(self.localPlayer.CharacterAdded:Connect(function(nextChar)
				bindCharacter(nextChar)
			end))
		end)
	end

	return true
end

-- Cheap poll for hosts where Died does not fire reliably (some executors).
function Anchor:poll()
	if not self.enabled then return false end
	local hum = self:humanoid()
	if not hum then return false end
	local ok, health = pcall(function() return hum.Health end)
	if ok and type(health) == "number" and health <= 0 then
		return true
	end
	return false
end

function Anchor:describe()
	if not self.available then
		return "no local character (headless or off-platform)"
	end
	local entry = self.last
	if not entry then return "no anchor captured yet" end
	return string.format("anchor at %.1f, %.1f, %.1f", entry.x, entry.y, entry.z)
end

function Anchor:destroy()
	for i = 1, #self.connections do
		pcall(function() self.connections[i]:Disconnect() end)
	end
	self.connections = {}
	self.enabled = false
end

M.Anchor = Anchor
return M
