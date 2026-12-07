--!optimize 2
-- src/state/chat.lua
-- Watching what you type.
--
-- In canon, the Witch's hand closes the moment Subaru tries to explain. It
-- does not wait until he has said it - it stops him mid-sentence, and everyone
-- else hears the first half of a sentence that goes nowhere.
--
-- This module does the same thing in chat:
--   * `TextChatService.OnIncomingMessage` sees every message before it renders.
--   * The text is classified by src/state/taboo.lua.
--   * If it offends, the visible message is cut at the point of the thought
--     and replaced with an em dash, and the loop is told.
--
-- Two hard rules:
--   1. We never censor what other people say. Only your own messages are
--      subject to the taboo - it is your curse.
--   2. We never rewrite the *sent* message, only its presentation. Text is
--      client-side; changing what the server receives would be a lie about
--      what actually happened, and it can get an executor flagged.
--
-- Legacy chat (Player.Chatted) is supported as a fallback so this still works
-- in places that have not migrated.
local M = {}

local Chat = {}
Chat.__index = Chat

local function service(name)
	if type(game) ~= "userdata" and type(game) ~= "table" then return nil end
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

-- opts = {
--   players, textChatService, taboo, cooldown,
--   onForbidden = function(text, confidence, info) end,
--   isOwn = function(userId) -> bool,
-- }
function M.create(opts)
	opts = opts or {}
	local self = setmetatable({
		taboo = opts.taboo,
		players = opts.players or service("Players"),
		textChat = opts.textChatService or service("TextChatService"),
		cooldown = opts.cooldown or 5,
		onForbidden = opts.onForbidden,
		connections = {},
		active = false,
		lastTrigger = -math.huge,
		armed = false,
		seen = 0,
		blocked = 0,
		cooldownSkips = 0,
		mode = nil,
	}, Chat)

	self.isOwn = opts.isOwn or function(userId)
		if not self.players then return true end
		local ok, lp = pcall(function() return self.players.LocalPlayer end)
		if not ok or not lp then return true end
		local okId, id = pcall(function() return lp.UserId end)
		if not okId or not id then return true end
		return userId == id
	end

	return self
end

function Chat:supported()
	return self.textChat ~= nil or self.players ~= nil
end

function Chat:canTrigger(now)
	now = now or os.clock()
	if now - self.lastTrigger < self.cooldown then
		self.cooldownSkips = self.cooldownSkips + 1
		return false
	end
	return true
end

function Chat:trigger(text, confidence, info, now)
	self.lastTrigger = now or os.clock()
	if self.onForbidden then
		local ok, err = pcall(self.onForbidden, text, confidence, info)
		if not ok and type(warn) == "function" then
			warn("[return-by-death] chat onForbidden failed: " .. tostring(err))
		end
	end
end

-- Classify + react. Kept separate from the signal plumbing so it can be tested
-- without a Roblox client.
-- Returns visibleText, triggered, confidence
function Chat:process(text, userId, now)
	self.seen = self.seen + 1
	if not (self.taboo and text) then return text, false, nil end

	local own = self.isOwn(userId)
	if not own then
		-- Other people can say whatever they like. No reaction, no rewrite.
		return text, false, nil
	end

	local triggered, confidence, info = self.taboo.classify(text)
	if not triggered then return text, false, nil end

	local visible = self.taboo.censor(text)
	self.blocked = self.blocked + 1

	if self:canTrigger(now) then
		self:trigger(text, confidence, info, now)
	else
		-- Still censored: the curse does not take a turn off. It just does not
		-- kill you twice for the same sentence.
		self.lastConfidence = confidence
	end

	return visible, true, confidence
end

function Chat:bindTextChat()
	local textChat = self.textChat
	if not textChat then return false end
	if textChat.OnIncomingMessage ~= nil and self.armed then return true end

	-- Must be a function, not a :Connect. This is the documented hook.
	local ok = pcall(function()
		textChat.OnIncomingMessage = function(message)
			local text = message and message.Text
			if not text then return nil end

			local source = message.TextSource
			local userId = source and source.UserId or nil

			local visible, triggered = self:process(text, userId)
			if not triggered then return nil end

			-- Build properties without Instance.new if it is unavailable.
			local props
			local okProps, made = pcall(function()
				return Instance.new("TextChatMessageProperties")
			end)
			if okProps and made then
				made.Text = visible
				props = made
			else
				props = { Text = visible }
			end
			return props
		end
	end)

	if not ok then return false end
	self.mode = "textchat"
	self.armed = true
	return true
end

function Chat:bindLegacy()
	local players = self.players
	if not players then return false end

	local localPlayer
	local okLp, lp = pcall(function() return players.LocalPlayer end)
	if okLp then localPlayer = lp end
	if not localPlayer or not localPlayer.Chatted then return false end

	local ok = pcall(function()
		local conn = localPlayer.Chatted:Connect(function(message)
			-- Legacy chat has already been sent, so there is nothing to censor -
			-- but the Witch still notices.
			local _, _, confidence = self:process(message, nil)
			return confidence
		end)
		self.connections[#self.connections + 1] = conn
	end)

	if ok then
		self.mode = "legacy"
		self.armed = true
		return true
	end
	return false
end

function Chat:arm()
	if self.armed then return true end
	if self:bindTextChat() then return true end
	-- Fall back to legacy chat, then to "no chat hook" - never error.
	return self:bindLegacy()
end

function Chat:disarm()
	if self.textChat then
		pcall(function() self.textChat.OnIncomingMessage = nil end)
	end
	for i = 1, #self.connections do
		pcall(function() self.connections[i]:Disconnect() end)
	end
	self.connections = {}
	self.armed = false
	self.mode = nil
	return true
end

function Chat:stats()
	return {
		seen = self.seen,
		blocked = self.blocked,
		skipped = self.cooldownSkips,
		mode = self.mode,
		armed = self.armed,
	}
end

function Chat:describe()
	if not self:supported() then
		return "no chat service (headless or off-platform)"
	end
	if not self.armed then
		return "chat hook idle"
	end
	return string.format("taboo watching chat (%s), %d blocked", tostring(self.mode), self.blocked)
end

function Chat:destroy()
	self:disarm()
	return true
end

M.Chat = Chat
return M
