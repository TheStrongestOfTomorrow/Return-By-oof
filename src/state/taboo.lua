--!optimize 2
-- src/state/taboo.lua
-- The taboo, as a real text classifier rather than a keyword grep.
--
-- Saying "return by death" is the obvious case. But Subaru's punishment is for
-- *trying to tell someone what happened* - and the words people actually use
-- are "I died and came back", "I keep dying", "we went back in time", "I can't
-- die". A substring match on three keywords catches almost none of that.
--
-- So this module scores a message two ways:
--
--   1. Vocabulary overlap: does it contain a death term AND a revival term?
--   2. Proximity: how many words apart are they? "I died and came back" is
--      intimate and certain; "death... anyway, restart the round" is a thread
--      of a thought, and the Witch hesitates.
--
-- The result is a confidence tier (high / medium / low) that the caller turns
-- into a reaction duration, exactly how the ability escalates in canon.
--
-- Pure Lua, no Roblox APIs: fully testable outside the game.
local M = {}

-- Death vocabulary. Roots, not inflections, because the proximity scorer is
-- looking for *words*, and one root covers a whole family.
M.DEATH_TERMS = {
	"death", "dead", "die", "died", "dies", "dying",
	"kill", "killed", "kills", "killing",
	"murder", "murdered", "murders", "slain", "slew", "slay",
	"perish", "perished", "perishes",
	"corpse", "corpses", "fatal", "fatality", "fatalities",
	"demise", "deceased", "lifeless", "breathless",
	"funeral", "grave", "graves", "tomb", "cemetery",
	"executed", "execution", "massacre", "slaughter", "slaughtered",
	"annihilated", "annihilation", "obliterated",
	"sacrificed", "sacrifice", "suicide", "tragedy", "tragic",
}

-- Metaphors for dying that people actually type.
M.DEATH_PHRASES = {
	"passed away", "pass away", "passes away", "passing away",
	"lost my life", "lose my life", "losing my life",
	"lost his life", "lost her life", "lost their life",
	"took my life", "take my life", "taking my life",
	"met my end", "meet my end", "meeting my end",
	"final breath", "last breath", "stopped breathing",
	"heart stopped", "heart stops", "no longer alive", "not alive anymore",
	"end up dead", "ended up dead", "wound up dead",
	"breathed my last", "breathe my last",
}

-- Revival vocabulary.
M.REVIVAL_TERMS = {
	"return", "returned", "returns", "returning",
	"revive", "revived", "revives", "revival", "reviving",
	"resurrect", "resurrected", "resurrection",
	"respawn", "respawned", "respawns", "respawning",
	"reborn", "rebirth", "reincarnated", "reincarnation",
	"rewind", "rewound", "rewinding", "rewinds",
	"reset", "resets", "resetting", "restart", "restarted", "restarting",
	"restore", "restored", "restoring", "regenerate", "regenerated",
	"revive", "undying", "immortal", "immortality", "unkillable",
	"relive", "relives", "reliving", "redo", "redo", "retry", "retried",
	"awaken", "awakened", "awakening", "resurrect",
}

-- Phrases that confess repetition on their own: dying "again", dying "keeps
-- happening". The repetition is the forbidden part, not the vocabulary.
M.REPEAT_PHRASES = {
	"keep dying", "keeps dying", "kept dying", "keeps dying", "dying again",
	"died again", "die again", "dies again", "already died", "already dead",
	"died before", "died already", "die over and over", "over and over",
	"again and again", "same thing again", "every time i die",
	"every time you die", "died so many times", "how many times",
	"each time i die", "every death", "another death",
}

M.REVIVAL_PHRASES = {
	"came back", "come back", "comes back", "coming back",
	"went back", "go back", "goes back", "going back",
	"woke up", "wake up", "wakes up", "waking up",
	"start over", "starts over", "started over", "starting over",
	"start again", "starts again", "started again",
	"do over", "does over", "did over", "try again", "tries again",
	"back to life", "brought back", "bring back", "brings back",
	"cheat death", "cheated death", "defy death", "defied death",
	"beat death", "beaten death", "defeat death", "defeated death",
	"escape death", "escaped death", "survive death", "survived death",
	"never die", "never dies", "never died", "cannot die", "can't die",
	"cant die", "won't die", "wont die", "not going to die",
	"second chance", "second life", "another life", "another chance",
	"extra life", "one more life", "still alive", "keep living",
	"live again", "alive again", "back again",
}

-- Explicit names of the ability. Always high confidence, no proximity needed.
M.KNOWN_PHRASES = {
	"return by death", "returned by death", "returns by death",
	"returning by death", "return by deth", "return by dead",
	"rbd",
}

M.MIN_LENGTH = 6
-- Words of separation that still count as "the same sentence".
M.HIGH_DISTANCE = 6
M.MEDIUM_DISTANCE = 12

local function normalize(text)
	local s = string.lower(tostring(text or ""))
	s = s:gsub("[^%a%d%s']", " ")
	s = s:gsub("'", "")
	s = s:gsub("%s+", " ")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

-- Whole-word membership test over the normalised string.
local function hasTerm(words, term)
	for i = 1, #words do
		if words[i] == term then return i end
	end
	return nil
end

local function hasPhrase(text, phrase)
	local start = 1
	while true do
		local s, e = text:find(phrase, start, true)
		if not s then return nil end
		-- Must sit on word boundaries, or "rbd" matches inside "absorbed".
		local before = s > 1 and text:sub(s - 1, s - 1) or " "
		local after = text:sub(e + 1, e + 1)
		local okBefore = before == "" or before:match("%s") ~= nil
		local okAfter = after == "" or after:match("%s") ~= nil
		if okBefore and okAfter then return s end
		start = s + 1
	end
end

local function split(text)
	local out = {}
	for word in text:gmatch("%S+") do out[#out + 1] = word end
	return out
end

-- Nearest index of any term/phrase, as a word position.
local function nearest(text, words, terms, phrases)
	local best = nil

	for i = 1, #terms do
		local at = hasTerm(words, terms[i])
		if at and (not best or at < best) then best = at end
	end

	for i = 1, #phrases do
		local byteAt = hasPhrase(text, phrases[i])
		if byteAt then
			-- Convert byte offset to a word index.
			local prefix = text:sub(1, byteAt - 1)
			local count = 0
			for _ in prefix:gmatch("%S+") do count = count + 1 end
			local idx = count + 1
			if not best or idx < best then best = idx end
		end
	end

	return best
end

-- Classify a raw chat line.
-- Returns: triggered(bool), confidence("high"|"medium"|"low"|nil), info(table)
function M.classify(rawText)
	local info = {
		text = rawText,
		confidence = nil,
		distance = nil,
		deathAt = nil,
		revivalAt = nil,
		matched = nil,
	}

	local text = normalize(rawText)
	if #text < M.MIN_LENGTH then
		return false, nil, info
	end

	for i = 1, #M.KNOWN_PHRASES do
		if hasPhrase(text, M.KNOWN_PHRASES[i]) then
			info.confidence = "high"
			info.matched = M.KNOWN_PHRASES[i]
			info.deathAt, info.revivalAt = 1, 1
			return true, "high", info
		end
	end

	local words = split(text)
	local deathAt = nearest(text, words, M.DEATH_TERMS, M.DEATH_PHRASES)
	if not deathAt then
		return false, nil, info
	end

	-- Confessing that it has happened *more than once* is enough on its own.
	for i = 1, #M.REPEAT_PHRASES do
		if hasPhrase(text, M.REPEAT_PHRASES[i]) then
			info.confidence = "high"
			info.matched = M.REPEAT_PHRASES[i]
			info.deathAt = deathAt
			info.revivalAt = deathAt
			info.distance = 0
			return true, "high", info
		end
	end

	local revivalAt = nearest(text, words, M.REVIVAL_TERMS, M.REVIVAL_PHRASES)
	if not revivalAt then
		return false, nil, info
	end

	local distance = math.abs(deathAt - revivalAt)
	info.distance = distance
	info.deathAt = deathAt
	info.revivalAt = revivalAt

	local confidence
	if distance <= M.HIGH_DISTANCE then
		confidence = "high"
	elseif distance <= M.MEDIUM_DISTANCE then
		confidence = "medium"
	else
		confidence = "low"
	end

	info.confidence = confidence
	return true, confidence, info
end

-- Cut the message where the forbidden thought begins. What survives is the
-- part that was safe to say - which is what everyone hears, and why nobody
-- ever understands him.
function M.censor(rawText)
	local text = tostring(rawText or "")

	-- Only censor what would actually offend. An innocent message must come
	-- back byte-for-byte: this function is wired into chat rendering.
	local triggered = M.classify(text)
	if not triggered then return text end

	local normalized = normalize(text)
	if #normalized < M.MIN_LENGTH then return text end

	local words = split(normalized)
	local deathAt = nearest(normalized, words, M.DEATH_TERMS, M.DEATH_PHRASES)
	local revivalAt = nearest(normalized, words, M.REVIVAL_TERMS, M.REVIVAL_PHRASES)

	local cutWord
	if deathAt and revivalAt then
		cutWord = math.min(deathAt, revivalAt)
	elseif deathAt then
		cutWord = deathAt
	elseif revivalAt then
		cutWord = revivalAt
	end

	-- Repeat phrasing has no revival word; cut at the death term.
	if not cutWord and deathAt then cutWord = deathAt end

	if not cutWord then
		return "\226\128\148" -- em dash: nothing survives
	end

	-- Keep the words before the cut, preserving original casing where possible.
	local kept, count = {}, 0
	for word in text:gmatch("%S+") do
		count = count + 1
		if count >= cutWord then break end
		kept[#kept + 1] = word
	end

	local before = table.concat(kept, " ")
	if before == "" then return "\226\128\148" end
	return before .. "\226\128\148"
end

-- Convenience: is this message a confession (mentions the ability by name)?
function M.isConfession(rawText)
	local text = normalize(rawText)
	for i = 1, #M.KNOWN_PHRASES do
		if hasPhrase(text, M.KNOWN_PHRASES[i]) then return true end
	end
	return false
end

-- How long the Witch's grip lasts for a given tier. Canon: the more clearly
-- you were about to explain yourself, the harder it hits.
M.DURATIONS = {
	high = 3.0,
	medium = 2.5,
	low = 2.0,
}

function M.durationFor(confidence)
	return M.DURATIONS[confidence] or M.DURATIONS.low
end

return M
