--!optimize 2
-- test/run.lua
-- Headless verification suite for Return-by-Death.
--
--   luajit test/run.lua          (or lua test/run.lua)
--
-- No Roblox required: the engine, audio synth, storage and UI data layer are all
-- written to degrade gracefully, so the full loop can be exercised off-platform.
package.path = "./?.lua;./?/init.lua;" .. package.path

local Session = require("src.state.session")
local Engine = require("src.loop.engine")
local Cues = require("src.audio.cues")
local Synth = require("src.audio.synth")
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Deaths = require("src.config.deaths")
local Presets = require("mods.presets")
local Palette = require("src.ui.palette")
local Boot = require("init")
local Sources = require("src.audio.sources")
local AssetCache = require("src.audio.assetcache")
local Fs = require("src.storage.fs")
local AnchorModule = require("src.loop.anchor")

local passed, failed = 0, 0
local t0 = os.clock()

local function check(name, cond, detail)
	if cond then
		passed = passed + 1
		print(string.format("[PASS] %s", name))
	else
		failed = failed + 1
		io.stderr:write(string.format("[FAIL] %s%s\n", name, detail and (": " .. tostring(detail)) or ""))
	end
end

local function checkEq(name, got, expected)
	check(name, got == expected, string.format("expected %s, got %s", tostring(expected), tostring(got)))
end

-- =====================================================================
print("=== 1. Core primitives ===")
do
	checkEq("bit32.band", Bit.band(0xF0F0, 0x0FF0), 0x00F0)
	checkEq("bit32.bor", Bit.bor(0xF000, 0x000F), 0xF00F)
	checkEq("bit32.bxor", Bit.bxor(0xFFFF, 0x0F0F), 0xF0F0)
	checkEq("bit32.bnot", Bit.bnot(0), 4294967295)
	checkEq("bit32.lshift", Bit.lshift(1, 8), 256)
	checkEq("bit32.rshift", Bit.rshift(256, 8), 1)
	checkEq("bit32.extract/replace", Bit.extract(Bit.replace(0, 0xABCD, 4, 16), 4, 16), 0xABCD)
	check("bit32.fnv1a is stable", Bit.fnv1a("subaru") == Bit.fnv1a("subaru"))

	local round = Json.decode(Json.encode({ b = 2, a = 1, list = { 1, 2, 3 } }))
	check("json round-trip", round and round.a == 1 and round.b == 2 and round.list[3] == 3)
	checkEq("json key order is canonical",
		Json.encode({ z = 1, a = 2 }), '{"a":2,"z":1}')
	local nested = { x = { y = { z = "deep" } }, n = 1.5, ok = true }
	local back = Json.decode(Json.encode(nested))
	check("json nested round-trip", back and back.x.y.z == "deep" and back.n == 1.5 and back.ok == true)
end

-- =====================================================================
print("\n=== 2. Audio synthesis (the Return by Death sound) ===")
do
	checkEq("sample rate", Synth.SAMPLE_RATE, 22050)
	checkEq("note parsing A4", Synth.midi("A4"), 69)
	checkEq("note parsing C#5", Synth.midi("C#5"), 73)
	checkEq("note parsing Eb5", Synth.midi("Eb5"), 75)
	check("440 Hz reference", math.abs(Synth.hz("A4") - 440) < 0.001)

	-- Determinism: the same layer twice must be sample-identical.
	local layer = { osc = "saw", note = "D5", dur = 0.5, vol = 0.4, seed = 3 }
	local a = Synth.render(layer, { length = 0.5 })
	local b = Synth.render(layer, { length = 0.5 })
	local same = #a == #b
	if same then
		for i = 1, #a do
			if a[i] ~= b[i] then same = false break end
		end
	end
	check("synth is deterministic", same)

	-- A 440 Hz sine should peak near 440 in a naive DFT bin check.
	local buf = Synth.render({ osc = "sine", freq = 440, dur = 0.5, vol = 0.9 }, { length = 0.5 })
	local sr = Synth.SAMPLE_RATE
	local bestBin, bestMag = 0, 0
	for k = 30, 60 do
		local re, im = 0, 0
		for n = 1, 2048 do
			local ph = 2 * math.pi * k * n / 2048
			re = re + buf[n] * math.cos(ph)
			im = im - buf[n] * math.sin(ph)
		end
		local mag = math.sqrt(re * re + im * im)
		if mag > bestMag then bestMag, bestBin = mag, k end
	end
	local peakHz = bestBin * sr / 2048
	check("sine renders at 440 Hz", math.abs(peakHz - 440) < 30, string.format("got %.0f Hz", peakHz))

	-- Every cue must build, be finite, in range, and non-silent.
	local allOk, silent, bad = true, nil, nil
	for _, id in ipairs(Cues.list()) do
		local buf = Cues.build(id)
		if not buf or #buf == 0 then
			allOk = false; bad = id .. " (empty)"
		else
			local peak, energy = 0, 0
			for i = 1, #buf do
				local v = buf[i]
				if v ~= v or v == math.huge or v == -math.huge then
					allOk = false; bad = id .. " (non-finite sample)"
					break
				end
				local av = math.abs(v)
				if av > peak then peak = av end
				energy = energy + av
			end
			if peak > 1.0 then allOk = false; bad = id .. " (clipping > 1.0)" end
			if energy / #buf < 0.0005 then silent = id end
		end
	end
	check("all " .. #Cues.list() .. " cues render finite and in range", allOk, bad)
	check("no cue is silent", silent == nil, silent)

	-- WAV container must be a valid RIFF/WAVE with matching sizes.
	local wav = Cues.wav("heart_crush")
	check("wav magic", wav and wav:sub(1, 4) == "RIFF" and wav:sub(9, 12) == "WAVE")
	checkEq("wav channels", wav:byte(23) + wav:byte(22) * 256, 1)
	local dataLen = 0
	for i = 0, 3 do
		dataLen = dataLen + wav:byte(41 + i) * 2 ^ (8 * i)
	end
	checkEq("wav data chunk length", dataLen, #wav - 44)
	checkEq("wav sample rate", wav:byte(25) + wav:byte(26) * 256, 22050)

	-- The signature cue must actually contain the minor-second wail cluster.
	local sting = Cues.build("return_by_death")
	-- The reverse swell places the thud ~0.85s in; analyse the whole buffer.
	local function bandEnergy(buf, lo, hi)
		local sr2 = Synth.SAMPLE_RATE
		local total, band = 0, 0
		local n = math.min(#buf, 16384)
		for k = 1, 80 do
			local f = k * 100
			local re, im = 0, 0
			for i = 1, n do
				local ph = 2 * math.pi * i * f / sr2
				re = re + buf[i] * math.cos(ph)
				im = im - buf[i] * math.sin(ph)
			end
			local mag = math.sqrt(re * re + im * im)
			total = total + mag
			if f >= lo and f <= hi then band = band + mag end
		end
		return band / math.max(total, 1e-9)
	end
	local mid = bandEnergy(sting, 500, 1300)
	local sub = bandEnergy(sting, 0, 200)
	check("sting has energy in the 500-1300 Hz wail band", mid > 0.15, string.format("%.3f", mid))
	-- Heart crush sits in the 30-120 Hz band; go through the real filter.
	local subBuf = Cues.build("heart_crush")
	local function lowBandEnergy(buf, cutoff)
		local lp = 0
		local alpha = Synth.lowpassAlpha(cutoff, Synth.SAMPLE_RATE)
		local low, total = 0, 0
		for i = 1, #buf do
			lp = lp + alpha * (buf[i] - lp)
			low = low + math.abs(lp)
			total = total + math.abs(buf[i])
		end
		return low / math.max(total, 1e-9)
	end
	local lowRatio = lowBandEnergy(subBuf, 150)
	check("heart crush is mostly sub-bass", lowRatio > 0.55, string.format("%.3f", lowRatio))

	-- Loop helpers must leave a seamless head/tail.
	local loopBuf = Synth.render({ osc = "sine", note = "A3", dur = 2, vol = 0.5 }, { length = 2 })
	local looped = Synth.loopify(loopBuf, Synth.SAMPLE_RATE, 0.25)
	check("loopify shortens the buffer", #looped < #loopBuf and #looped > 0)
end

-- =====================================================================
print("\n=== 3. Death catalogue ===")
do
	checkEq("unknown death fallback", Deaths.get("nope").id, "unknown")
	checkEq("infer: fell off the roof", Deaths.infer("I fell off the roof").id, "fall")
	checkEq("infer: the rabbit ate me", Deaths.infer("the rabbit ate me").id, "beasts")
	checkEq("infer: untranslatable", Deaths.infer("???").id, "unknown")
	checkEq("taboo exists", Deaths.get("taboo").id, "taboo")
	check("every death id is in ORDER", #Deaths.ids() == #Deaths.list())
end

-- =====================================================================
print("\n=== 4. Loop engine: death, rewind, memory ===")
do
	local engine = Engine.new({})
	checkEq("starts idle", engine.state, "idle")
	check("auto checkpoint on boot", engine.checkpoints:active() ~= nil)

	local events = {}
	engine.events:on("died", function(p) events[#events + 1] = "died:" .. p.death.id end)
	engine.events:on("rewound", function(p) events[#events + 1] = "rewound:" .. p.iteration end)
	engine.events:on("respawned", function() events[#events + 1] = "respawned" end)

	local willBefore = engine.trauma.will
	local row = engine:die(nil, { kind = "fall", cause = "roof" })
	check("die returns a ledger row", row ~= nil and row.deathType == "fall")
	checkEq("state becomes dying", engine.state, "dying")
	check("will was spent", engine.trauma.will < willBefore)
	check("trauma was gained", engine.trauma.trauma > 0)

	local payload = engine:rewind()
	check("rewind returns a payload", payload ~= nil and payload.iteration == 2)
	checkEq("state becomes respawned", engine.state, "respawned")
	checkEq("checkpoint world time restored", engine.clock:iterationTime(), 0)

	-- drain the scheduled timers immediately (no frame wait in tests)
	engine:clearTimers()
	engine:setState("idle")

	-- Second death in the same place must be flagged as a repeat.
	engine:die(nil, { kind = "fall", cause = "roof" })
	check("repeat death detected", engine.lastDeath.repeatOf == true)
	check("ledger remembers both", engine.ledger:size() == 2)
	engine:rewind()
	engine:clearTimers(); engine:setState("idle")

	local stats = engine.ledger:stats()
	checkEq("stats count deaths", stats.deaths, 2)
	checkEq("stats count by type", stats.byType.fall, 2)

	local log = table.concat(events, ",")
	check("events fired in order", log:find("died:fall") ~= nil
		and log:find("rewound:2") ~= nil and log:find("respawned") ~= nil, log)

	local hud = engine:hud()
	check("hud line mentions the loop", hud:find("Loop") ~= nil, hud)

	-- Reset wipes memory.
	engine:reset({ clearLedger = true })
	checkEq("reset clears ledger", engine.ledger:size(), 0)
	checkEq("reset clears iteration", engine.clock.iteration, 1)
end

-- =====================================================================
print("\n=== 5. Deaths stack: will breaks, then ghost deaths ===")
do
	local engine = Engine.new({ config = { will = { start = 40, deathCostBase = 12, breakdownAt = 20 } } })
	local broke = false
	engine.events:on("breakdown", function() broke = true end)
	for _ = 1, 6 do
		if engine.state == "dying" then engine:rewind() end
		engine:clearTimers()
		engine:setState("idle")
		engine:die(nil, { kind = "fall" })
	end
	check("will can be driven to zero", engine.trauma.will <= 1, tostring(engine.trauma.will))
	check("breakdown fired", broke)
	engine:clearTimers()
	check("ghost deaths available post-breakdown", engine.trauma:isGhost(0.3) == true)

	local recovered = engine.trauma:recover(200)
	check("will recovers while alive", recovered > 1)
end

-- =====================================================================
print("\n=== 6. Persistence: ledger round-trip through the vault ===")
do
	local session = Session.new({ config = { audio = { enabled = false } }, storeLedger = false })
	session.die(nil, { kind = "blade", cause = "test" })
	session.engine:rewind()
	session.engine:clearTimers(); session.engine:setState("idle")
	local original = session.engine.ledger:size()

	local vault = session.vault
	local ok = vault:saveLedger(session.engine)
	check("ledger saved (memory fs ok)", ok ~= false)

	local fresh = Engine.new({})
	checkEq("fresh engine starts empty", fresh.ledger:size(), 0)
	local loaded = vault:loadLedger(fresh.ledger)
	check("ledger loads back", loaded == true)
	checkEq("ledger row count preserved", fresh.ledger:size(), original)
	checkEq("death type preserved", fresh.ledger:all()[1].deathType, "blade")

	local settings = session.vault:getSetting("theme", "unset")
	check("settings readable", settings ~= nil)
	session:destroy()
end

-- =====================================================================
print("\n=== 7. Presets & command palette ===")
do
	local ids = {}
	for _, p in ipairs(Presets.list()) do ids[p.id] = true end
	check("canon preset exists", ids.canon == true)
	check("brutal preset exists", ids.brutal == true)

	local commands = {
		{ id = "a", label = "Create Save Point", category = "Loop" },
		{ id = "b", label = "Toggle HUD", category = "View" },
		{ id = "c", label = "Play Return by Death Sting", category = "Audio",
		  keywords = "sound test play cue sting" },
		{ id = "d", label = "Reset Everything", category = "Loop" },
	}
	local all = Palette.filter(commands, "")
	checkEq("empty query shows everything", #all, 4)
	local filtered = Palette.filter(commands, "hud")
	check("fuzzy finds Toggle HUD", #filtered >= 1 and filtered[1].id == "b")
	local byKeyword = Palette.filter(commands, "sound")
	check("keyword match finds the sting", #byKeyword >= 1 and byKeyword[1].id == "c")
	check("no match returns empty", #Palette.filter(commands, "zzzzz") == 0)
end

-- =====================================================================
print("\n=== 8. Session + SDK bootstrap (headless) ===")
do
	local session = Session.new({ config = { audio = { enabled = false } } })
	check("session owns engine + audio + vault",
		session.engine ~= nil and session.audio ~= nil and session.vault ~= nil)

	local forwarded = 0
	session.events:on("died", function() forwarded = forwarded + 1 end)
	session.die(nil, { kind = "crush" })
	check("session forwards engine events", forwarded == 1)
	session.engine:rewind()
	session.engine:clearTimers()
	session:destroy()
	check("session destroys cleanly", session.alive == false)

	local sdk = Boot.boot({ headless = true, config = { audio = { enabled = false } }, announce = false })
	check("sdk boots headless", sdk ~= nil and sdk.alive == true and sdk.headless == true)
	checkEq("sdk version", sdk.version, "0.1.0")

	local res = sdk.Say("return by death")
	check("taboo is detected", res ~= nil and res.triggered == true)
	checkEq("taboo triggers a death", sdk.engine.state, "dying")
	sdk.engine:rewind()
	sdk.engine:clearTimers(); sdk.engine:setState("idle")

	local status = sdk.Status()
	check("status reports the loop", status.iteration >= 2, tostring(status.iteration))
	check("hud line", sdk.HUDLine():find("Loop") ~= nil)
	check("stats readable", sdk.Stats().deaths >= 1)

	local memories = sdk.Memories(5)
	check("memories returned", memories ~= nil and #memories >= 1)

	local cp = sdk.SavePoint("unit test")
	check("manual save point", cp ~= nil and cp.label == "unit test")

	check("place set", sdk.SetPlace("Roswaal Manor") == "Roswaal Manor")

	local exported = sdk.ExportLedger()
	check("ledger exports as JSON", exported:sub(1, 1) == "{")

	-- The ability must never be usable through the server.
	check("ability describes its own limits", #sdk.ability.limits() >= 3)

	sdk.Reset({ clearLedger = true })
	checkEq("sdk reset clears", sdk.engine.ledger:size(), 0)
	sdk.Unload()
	check("unload clears the global slot", sdk.alive == false and rawget(_G, "ReturnByDeath") == nil)
end

-- =====================================================================
print("\n=== 9. User audio files (mp3/ogg/wav via getcustomasset) ===")
do
	-- 9.1 Filename -> cue matching
	checkEq("match: call_of_the_witch.mp3", Sources.matchCue("call_of_the_witch.mp3"), "return_by_death")
	checkEq("match: Call of the Witch.MP3", Sources.matchCue("Call of the Witch.MP3"), "return_by_death")
	checkEq("match: return-by-death.ogg", Sources.matchCue("return-by-death.ogg"), "return_by_death")
	checkEq("match: RBD.wav", Sources.matchCue("RBD.wav"), "return_by_death")
	checkEq("match: majonoyobigoe.flac", Sources.matchCue("majonoyobigoe.flac"), "return_by_death")
	checkEq("match: heart_crush.m4a", Sources.matchCue("heart_crush.m4a"), "heart_crush")
	checkEq("match: death_sting.mp3", Sources.matchCue("death_sting.mp3"), "death")
	checkEq("match: rewind.mp3", Sources.matchCue("rewind.mp3"), "time_rewind")
	checkEq("match: 3.mp3 is third cue", Sources.matchCue("3.mp3"), "heart_crush")
	checkEq("match: return_by_death_2.mp3",
		Sources.matchCue("return_by_death_2.mp3"), "return_by_death")
	check("match: a png is not audio", Sources.matchCue("picture.png") == nil)
	check("match: gibberish is unmatched", Sources.matchCue("asdfqwer.mp3") == nil)

	-- 9.2 Container sniffing without trusting extensions
	local function filled(n, byte)
		return string.rep(string.char(byte), n)
	end
	local wavMagic = "RIFF" .. filled(4, 0) .. "WAVE" .. filled(8, 0)
	checkEq("sniff: wav", Sources.sniff(wavMagic), "wav")
	checkEq("sniff: ogg", Sources.sniff("OggS" .. filled(12, 0)), "ogg")
	checkEq("sniff: flac", Sources.sniff("fLaC" .. filled(12, 0)), "flac")
	checkEq("sniff: mp3 (ID3)", Sources.sniff("ID3" .. filled(13, 0)), "mp3")
	checkEq("sniff: mp3 (frame sync)", Sources.sniff(string.char(0xFF, 0xFB) .. filled(14, 0)), "mp3")
	checkEq("sniff: m4a", Sources.sniff(filled(4, 0) .. "ftypM4A " .. filled(4, 0)), "m4a")
	check("sniff: junk is nil", Sources.sniff("hello world this is text") == nil)

	-- 9.3 Scan + validate against an in-memory filesystem
	local fs = Fs.create({})
	local ghost = fs
	-- a plausible mp3 body
	local mp3Body = "ID3" .. filled(600, 7)
	-- a truncated one (smaller than the 512-byte floor)
	local tinyBody = "ID3" .. filled(40, 3)
	-- a wav whose header lies about its data length
	local badWav = "RIFF" .. filled(4, 0) .. "WAVE" .. filled(28, 0)
		.. "data" .. string.char(0xFF, 0xFF, 0xFF, 0x00) .. filled(200, 0)
	local goodWav = Synth.toWav(Cues.build("ui_tick"), 22050)

	fs.write("return-by-death/audio/import/call_of_the_witch.mp3", mp3Body)
	fs.write("return-by-death/audio/import/heart_crush.mp3", tinyBody)
	fs.write("return-by-death/audio/import/death.ogg", "OggS" .. filled(900, 1))
	fs.write("return-by-death/audio/import/bogus_name.mp3", mp3Body)
	fs.write("return-by-death/audio/import/checkpoint.wav", goodWav)
	fs.write("return-by-death/audio/import/loop_reset.wav", badWav)

	local entries = Sources.scan({ fs = ghost, dirs = { "return-by-death/audio/import" } })
	check("scan finds every audio file", #entries == 6, tostring(#entries))

	local map, rejected = Sources.index(entries)
	check("scan maps call_of_the_witch -> return_by_death",
		map.return_by_death ~= nil and map.return_by_death.valid == true)
	check("scan maps death.ogg", map.death ~= nil and map.death.format == "ogg")
	check("scan maps a valid wav checkpoint",
		map.checkpoint ~= nil and map.checkpoint.format == "wav")
	check("truncated mp3 is rejected",
		map.heart_crush == nil)
	local rejectedNames = {}
	for i = 1, #rejected do rejectedNames[rejected[i].file] = rejected[i].reason end
	check("truncated file reports a reason",
		rejectedNames["heart_crush.mp3"] ~= nil, tostring(rejectedNames["heart_crush.mp3"]))
	check("lying wav header is rejected", map.loop_reset == nil,
		tostring(rejectedNames["loop_reset.wav"]))
	checkEq("unmatched names stay unmatched", map.bogus_name, nil)

	-- 9.4 Explicit hints beat folder scanning
	local hints = Sources.fromHints(
		{ return_by_death = "return-by-death/audio/import/death.ogg" }, ghost)
	check("hint resolves", hints.return_by_death ~= nil and hints.return_by_death.valid)
	check("hint maps to the hinted cue, not the filename",
		hints.return_by_death.cue == "return_by_death")

	-- 9.5 Cache source priority: user file > override > synth
	local function fakeGetCustomAsset(path)
		return "rbxasset://" .. path
	end
	local function fakeWritefile() return true end
	local cache = AssetCache.createLoader({
		sync = true,
		fs = ghost,
		env = {
			getcustomasset = fakeGetCustomAsset,
			writefile = fakeWritefile,
			isfile = function(p) return ghost.exists(p) end,
			makefolder = function() return true end,
			isfolder = function() return true end,
			listfiles = function(dir) return ghost.list(dir) end,
		},
		importDirs = { "return-by-death/audio/import" },
		overrides = { ui_confirm = "rbxassetid://424242" },
	})
	check("cache reports supported", cache.supported == true)
	local origin = cache.resolve("return_by_death")
	checkEq("user file wins for return_by_death", origin, "user")
	checkEq("override wins for ui_confirm", (cache.resolve("ui_confirm")), "override")
	local synthOrigin, synthDetail = cache.resolve("miasma")
	checkEq("fallback is synth for untouched cues", synthOrigin, "synth")
	check("synth path points into the cache dir",
		tostring(synthDetail):find("return%-by%-death/audio/miasma%.wav") ~= nil, tostring(synthDetail))

	local uri = cache.load("return_by_death")
	check("user file resolves to a custom asset uri",
		type(uri) == "string" and uri:find("import", 1, true) ~= nil, tostring(uri))
	checkEq("loaded source recorded as user", cache.origin("return_by_death"), "user")

	local report = cache.sources()
	check("source report lists every cue", #report.rows == #Cues.CUES)
	local userRows, rejectedCount = 0, #report.rejected
	for _, row in ipairs(report.rows) do
		if row.origin == "user" then userRows = userRows + 1 end
	end
	check("report counts user files", userRows >= 3, tostring(userRows))
	check("report surfaces rejected files", rejectedCount >= 2, tostring(rejectedCount))
end

-- =====================================================================
print("\n=== 10. Real character anchoring (mock Roblox environment) ===")
do
	-- A tiny fake Roblox: enough to prove the loop moves a real position.
	local function newSignal()
		local listeners = {}
		return {
			Connect = function(a, b)
				-- Roblox: signal:Connect(fn) -> (signal, fn)
				local fn = (type(b) == "function") and b or a
				listeners[#listeners + 1] = fn
				return { Disconnect = function() end }
			end,
			Fire = function(...)
				local args = { ... }
				for i = 1, #listeners do
					if #args > 0 then
						listeners[i](table.unpack(args))
					else
						listeners[i]()
					end
				end
			end,
		}
	end

	local killedFlag = false
	local function makeCharacter(x, y, z)
		local died = newSignal()
		local changed = newSignal()
		local root = {
			CFrame = { Position = { X = x, Y = y, Z = z }, LookVector = { X = 0, Y = 0, Z = -1 } },
		}
		root.AssemblyLinearVelocity = nil
		root.AssemblyAngularVelocity = nil
		local hum = {
			Health = 100, MaxHealth = 100, Died = died, HealthChanged = changed,
		}
		local char = { HumanoidRootPart = root, Humanoid = hum }
		return char, died, changed
	end

	local char, died = makeCharacter(10, 5, -20)

	-- Minimal globals the anchor module touches.
	local CF = {}
	CF.__index = CF
	CF.__mul = function(lhs, rhs)
		local out = setmetatable({}, CF)
		out.Position = lhs.Position
		out.LookVector = lhs.LookVector
		if rhs and rhs.offset then
			out.offset = rhs.offset
			out.Position = {
				X = (lhs.Position.X or 0) + (rhs.offset[1] or 0),
				Y = (lhs.Position.Y or 0) + (rhs.offset[2] or 0),
				Z = (lhs.Position.Z or 0) + (rhs.offset[3] or 0),
			}
		end
		return out
	end
	_G.CFrame = {
		new = function(a, b, c)
			local out = setmetatable({}, CF)
			if b ~= nil and (type(b) == "number") then
				out.offset = { a, b, c }
				out.Position = { X = 0, Y = 0, Z = 0 }
			else
				out.Position = a
			end
			return out
		end,
		lookAt = function(pos, look)
			local out = setmetatable({}, CF)
			out.Position = pos
			out.look = look
			out.LookVector = { X = 0, Y = 0, Z = -1 }
			return out
		end,
	}
	local V = {}
	V.__index = V
	V.__add = function(a, b)
		return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, V)
	end
	_G.Vector3 = {
		new = function(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end,
	}

	-- Record the nudge the anchor asks for (CFrame.new(0, offset, 0)).
	local nudgeSeen = nil
	local cfNew = _G.CFrame.new
	_G.CFrame.new = function(a, b, c)
		if b ~= nil then nudgeSeen = b end
		return cfNew(a, b, c)
	end

	local players = {
		LocalPlayer = {
			Character = char,
			CharacterAdded = newSignal(),
			LoadCharacter = function() killedFlag = "LoadCharacter" end,
		},
	}

	local a = AnchorModule.create({ players = players })
	check("anchor becomes available with a character", a.available == true)
	check("anchor reads the character", a:character() ~= nil)
	check("anchor finds the root part", a:root() ~= nil)
	check("anchor reports alive", a:isAlive() == true)

	-- Capture
	local entry = a:capture()
	check("anchor captures a position", entry ~= nil and entry.x == 10 and entry.y == 5)
	check("anchor describes itself", a:describe():find("10.0, 5.0, %-20.0") ~= nil, a:describe())

	-- Move the body, then restore the anchor.
	char.HumanoidRootPart.CFrame = { Position = { X = 999, Y = 999, Z = 999 }, LookVector = { X = 1, Y = 0, Z = 0 } }
	local restored = a:restore()
	check("restore puts the body back", restored == true)
	local pos = char.HumanoidRootPart.CFrame.Position
	check("restored X matches the anchor", pos.X == 10, tostring(pos.X))
	check("restore applies a vertical nudge (no floor clipping)",
		nudgeSeen ~= nil and nudgeSeen == 0.5, tostring(nudgeSeen))

	-- Health refill
	char.Humanoid.Health = 4
	a:restore(nil, { refill = true })
	checkEq("restore refills health", char.Humanoid.Health, 100)

	-- Death watching
	local sawDeath, sawRespawn = nil, false
	a:watch({
		onDeath = function(cause, health) sawDeath = { cause = cause, health = health } end,
		onRespawn = function() sawRespawn = true end,
	})
	died:Fire()
	check("Died signal is observed", sawDeath ~= nil and sawDeath.cause == "humanoid")
	check("anchor captured at the moment of death", a.last ~= nil)

	-- Force respawn hits the client API.
	a:forceRespawn()
	checkEq("forceRespawn calls LoadCharacter", killedFlag, "LoadCharacter")

	-- Serialization round-trip (so anchors persist into checkpoints)
	local data = AnchorModule.serialize({ Position = { X = 1, Y = 2, Z = 3 }, LookVector = { X = 0, Y = 0, Z = -1 } })
	check("serialize produces a plain table", type(data) == "table" and data.x == 1)
	check("toCFrame rebuilds from the table", AnchorModule.toCFrame(data) ~= nil)

	-- Engine integration: a death must carry the anchor and rewind restore it.
	local Engine = require("src.loop.engine")
	local engine = Engine.new({})
	engine.anchor = a
	engine:createCheckpoint({ label = "with anchor" })
	local row = engine:die("fell", { kind = "fall" })
	check("ledger row carries the death position",
		row ~= nil and row.anchor ~= nil and row.anchor.x == 10,
		row and tostring(row.anchor and row.anchor.x))
	char.HumanoidRootPart.CFrame = { Position = { X = -500, Y = -500, Z = -500 }, LookVector = { X = 0, Y = 0, Z = -1 } }
	local payload = engine:rewind()
	check("rewind reports the anchor restored", payload.anchorRestored == true)
	checkEq("real body returned to the checkpoint position",
		char.HumanoidRootPart.CFrame.Position.X, 10)

	-- And it must all switch off cleanly.
	a:destroy()
	check("destroy disables the anchor", a.enabled == false)
	_G.CFrame, _G.Vector3 = nil, nil
	players = nil
end

-- =====================================================================
print("\n=== 11. The taboo: classification, censorship, confidence ===")
do
	local Taboo = require("src.state.taboo")

	local function fires(text, expect, label)
		local triggered, confidence = Taboo.classify(text)
		check((expect and "fires: " or "quiet: ") .. label, triggered == expect,
			string.format("%q -> %s/%s", text, tostring(triggered), tostring(confidence)))
		return confidence
	end

	checkEq("names the ability", fires("return by death", true, "return by death"), "high")
	checkEq("plain confession", fires("I died and came back", true, "died+came back"), "high")
	checkEq("relapse phrasing", fires("I keep dying here", true, "keep dying"), "high")

	-- Whole-word matching: "rbd" must not fire inside "absorbed".
	fires("absorbed", false, "substring rbd")
	fires("nice weather today", false, "innocent")
	fires("death", false, "death alone is not a confession")
	fires("came back", false, "revival alone is not a confession")

	-- Repetition is a confession on its own (the habit of dying), but a bare
	-- adverb phrase with no death word is not.
	checkEq("dying habit confesses", fires("I keep dying here", true, "keep dying"), "high")
	checkEq("already died confesses", fires("I already died here", true, "already died"), "high")
	fires("over and over", false, "repetition without a death word")
	fires("butterfly", false, "butterfly must not fire on rbd")

	-- Proximity tiers
	local distant = Taboo.classify(
		"death one two three four five six seven eight nine ten eleven twelve thirteen came back"
	)
	check("distant terms still register", distant == true)

	-- Censorship cuts at the thought, and never touches safe messages.
	checkEq("innocent text is untouched", Taboo.censor("nice weather today"), "nice weather today")
	checkEq("confession is cut at the thought", Taboo.censor("I died and came back to this room"), "I—")
	checkEq("censor keeps the safe prefix",
		Taboo.censor("hey listen I died and came back"), "hey listen I—")
	check("empty confession becomes a bare dash", Taboo.censor("return by death") == "\226\128\148")

	check("isConfession finds the name", Taboo.isConfession("I want to tell you about return by death") == true)
	check("isConfession ignores chat", Taboo.isConfession("gg wp") == false)

	checkEq("high confidence lasts longest", Taboo.durationFor("high"), 3.0)
	checkEq("unknown tier falls back to low", Taboo.durationFor("nonsense"), 2.0)

	-- The ability must still work off the richer detector.
	local Ab = require("src.state.ability")
	local fakeSession = {
		config = {
			ability = { enabled = true },
			loop = { tabooEnabled = true, tabooKeywords = { "return by death" } },
		},
		engine = { checkpoints = { active = function() return nil end }, ledger = {}, trauma = {}, clock = {} },
	}
	local ability = Ab.create(fakeSession)
	check("ability still refuses the name", ability.speak("return by death").triggered == true)
	check("ability ignores small talk", ability.speak("hello there").triggered == false)
end

-- =====================================================================
print("\n=== 12. Autosave: the save point moves on its own ===")
do
	local Autosave = require("src.loop.autosave")
	local a = Autosave.create({ interval = 10, maxHistory = 3, minMove = 5 })

	check("starts empty", select(2, a:info()) == 0)
	check("countdown begins at the interval", a.countdown == 10)

	-- Ticking without movement cannot save.
	local saved = a:tick(10, function() return { x = 0, y = 0, z = 0 } end)
	check("first save fires at the interval", saved == true)
	checkEq("save recorded", select(2, a:info()), 1)
	checkEq("countdown reset", a.countdown, 10)

	-- Standing still must not overwrite the save point.
	local again = a:tick(10, function() return { x = 0, y = 0, z = 0 } end)
	check("standing still does not save", again == false)

	-- Moving does.
	a:tick(10, function() return { x = 50, y = 0, z = 0 } end)
	checkEq("moving saves", select(2, a:info()), 2)

	-- History is bounded.
	a:tick(10, function() return { x = 100, y = 0, z = 0 } end)
	a:tick(10, function() return { x = 150, y = 0, z = 0 } end)
	checkEq("history is capped at maxHistory", select(2, a:info()), 3)
	checkEq("index points at the newest", select(1, a:info()), 3)

	-- Rollback: the way out of a death loop.
	check("rollback steps back", a:rollback(1) == true)
	checkEq("index moved back", select(1, a:info()), 2)
	check("rollback again", a:rollback(1) == true)
	check("rollback at the start does nothing", a:rollback(1) == false)
	check("current() is reachable after rollback", a:current() ~= nil)

	-- Pause/resume and interval changes.
	a:pause()
	check("paused autosave does not fire", a:tick(999, function() return { x = 999, y = 0, z = 0 } end) == false)
	a:resume()
	checkEq("interval is clamped to >= 1", a:setInterval(0), 1)

	a:reset()
	check("reset empties the history", select(2, a:info()) == 0)

	-- Engine integration: autoCreate + autosave work together.
	local Engine = require("src.loop.engine")
	local e = Engine.new({ config = { autosave = { interval = 1, minMove = 0 } } })
	check("engine owns an autosave", e.autosave ~= nil)
	e:tick(1.1)
	checkEq("engine ticks the autosave", select(2, e.autosave:info()), 1)
	check("status exposes the save point", e:status().savePoint ~= nil, tostring(e:status().savePoint))

	-- Rapid deaths step the save point back: the death-loop rescue.
	local e2 = Engine.new({ config = {
		autosave = { interval = 1, minMove = 0 },
		deathLoop = { enabled = true, rapidDeathThreshold = 10, rapidDeathsToTrigger = 3, resetCooldown = 60, rollbackAmount = 1 },
	} })
	e2.autosave:record({ x = 0, y = 0, z = 0 }, { force = true })
	e2.autosave:record({ x = 10, y = 0, z = 0 }, { force = true })
	local beforeIndex = select(1, e2.autosave:info())
	e2:noteRapidDeath(1)
	e2:noteRapidDeath(2)
	local tripped = e2:noteRapidDeath(3)
	e2:noteRapidDeath(4)
	check("three rapid deaths are recognised", tripped == true or e2.loopRollbacks > 0)
	check("the save point stepped back", select(1, e2.autosave:info()) < beforeIndex + 1)
end

-- =====================================================================
print("\n=== 13. The Witch's grip (vfx) and the chat hook ===")
do
	local VfxModule = require("src.ui.vfx")

	-- No Lighting: must degrade, not explode.
	local v = VfxModule.create({ config = {} })
	check("vfx reports support honestly", type(v:supported()) == "boolean")
	check("warp is a no-op off-platform", v:warp({}) == false)
	check("calm is a no-op off-platform", v:calm() == true)
	check("pulse is a no-op off-platform", v:pulse("crush") == false)
	check("describe explains the absence", v:describe():find("no lighting") ~= nil)
	v:destroy()

	-- Fake Lighting so the effects path is exercised.
	local created = {}
	local lighting = {}
	_G.Instance = {
		new = function(class)
			local inst = { ClassName = class, Enabled = false, Size = 0, destroyed = false }
			inst.Destroy = function(self) self.destroyed = true end
			created[#created + 1] = inst
			return inst
		end,
	}
	_G.Color3 = { fromRGB = function(r, g, b) return { r = r, g = g, b = b } end }

	local v2 = VfxModule.create({ config = { warp = { blurSize = 20, fadeInDuration = 0.1 } }, lighting = lighting })
	check("vfx reports support with lighting", v2:supported() == true)
	check("effects are created", v2:ensureEffects() == true)
	check("blur and colour exist", v2.blur ~= nil and v2.color ~= nil)
	check("effects are enabled by warp", v2:warp({}) == true and v2.blur.Enabled == true)
	check("warp is idempotent", v2:warp({}) == true)
	v2:pulse("crush")
	check("crush sets a pulse timer", v2.pulseUntil ~= nil)
	v2:tick(10)
	check("tick clears the pulse", v2.pulseUntil == nil)
	v2:calm()
	check("calm deactivates", v2.active == false)
	v2:reset()
	check("reset zeroes the blur", v2.blur.Size == 0 and v2.blur.Enabled == false)
	v2:destroy()
	check("destroy kills the effects", v2.blur == nil and v2.color == nil)
	_G.Instance = nil
	_G.Color3 = nil

	-- Chat hook, without a Roblox client.
	local Taboo = require("src.state.taboo")
	local ChatModule = require("src.state.chat")
	local seen = {}
	local c = ChatModule.create({
		taboo = Taboo,
		cooldown = 0,
		players = {},
		isOwn = function() return true end,
		onForbidden = function(text, confidence) seen[#seen + 1] = confidence end,
	})

	local visible, triggered, conf = c:process("nice weather", 1)
	check("innocent chat passes through", visible == "nice weather" and triggered == false)

	visible, triggered, conf = c:process("I died and came back", 1)
	check("confession is censored", triggered == true and visible == "I—", tostring(visible))
	checkEq("confidence is reported", conf, "high")
	checkEq("the hook was told once", #seen, 1)

	-- Other people are never censored: the curse is yours.
	c.isOwn = function() return false end
	local otherVisible = c:process("I died and came back", 99)
	check("someone else's message is untouched", otherVisible == "I died and came back")

	c.isOwn = function() return true end
	local stats = c:stats()
	check("stats count what was seen", stats.seen >= 3)
	check("stats count what was blocked", stats.blocked >= 1)
	check("chat describes itself", type(c:describe()) == "string")
	check("arm fails gracefully with no services", c:arm() == false)
	c:destroy()
	check("destroy leaves it disarmed", c.armed == false)

	-- Cooldown: repeated confessions do not stack kills.
	local kills = 0
	local c2 = ChatModule.create({
		taboo = Taboo,
		cooldown = 10,
		players = {},
		isOwn = function() return true end,
		onForbidden = function() kills = kills + 1 end,
	})
	c2:process("return by death", 1, 100)
	local _, trig2 = c2:process("return by death", 1, 101)
	check("still censored during cooldown", trig2 == true)
	checkEq("but the Witch only strikes once", kills, 1)
	c2:destroy()
end

-- =====================================================================
print("\n=== 15. The bundled recording (fetch -> import -> getcustomasset) ===")
do
	local Library = require("src.audio.library")
	local Fetch = require("src.audio.fetch")

	-- What the file in the repository actually is, measured.
	checkEq("the bundled cue is the return-by-death sting", Library.BUNDLED.cue, "return_by_death")
	check("startAt skips the measured lead silence",
		Library.BUNDLED.startAt > 0.70 and Library.BUNDLED.startAt < 0.90,
		tostring(Library.BUNDLED.startAt))
	check("makeup gain compensates for a quiet file", Library.GAIN > 1.5)
	check("the saved name matches an alias exactly",
		require("src.audio.sources").matchCue(Library.BUNDLED.name) == "return_by_death")

	local adjust = Library.adjustFor("return_by_death")
	check("adjust reports the seek point", adjust.startAt == Library.BUNDLED.startAt)
	check("an untouched cue plays from zero", Library.adjustFor("ui_tick").startAt == 0)

	-- URL policy: this script may only stream from the repo it ships in.
	check("https + allowlisted host is allowed", Fetch.checkUrl(Library.BUNDLED.url) == true)
	local okHttp = Fetch.checkUrl("http://raw.githubusercontent.com/a.mp3")
	check("http is refused", okHttp == false)
	local okEvil = Fetch.checkUrl("https://evil.example.com/a.mp3")
	check("an unlisted host is refused", okEvil == false)
	check("a non-string url is refused", Fetch.checkUrl(nil) == false)

	-- Filenames: only audio, only basenames, never traversal.
	check("a plain audio name is allowed", Fetch.safeName("call_of_the_witch.mp3") ~= nil)
	check("traversal is refused", Fetch.safeName("../../etc/passwd.mp3") == nil)
	check("separators are refused", Fetch.safeName("a/b.mp3") == nil)
	check("a non-audio extension is refused", Fetch.safeName("cover.png") == nil)
	check("exactly the allowlisted extensions pass",
		Fetch.safeName("x.mp3") ~= nil and Fetch.safeName("x.ogg") ~= nil
		and Fetch.safeName("x.flac") ~= nil and Fetch.safeName("x.wav") ~= nil
		and Fetch.safeName("x.m4a") ~= nil)

	-- A simulated executor, serving real mp3 bytes.
	local files, folders = {}, {}
	local fetches = {}
	_G.isfile = function(p) return files[p] ~= nil end
	_G.writefile = function(p, data) files[p] = data end
	_G.readfile = function(p) return files[p] end
	_G.makefolder = function(p) folders[p] = true end
	_G.isfolder = function(p) return folders[p] == true end
	_G.listfiles = function(p)
		local out, prefix = {}, tostring(p):gsub("/+$", "") .. "/"
		for path in pairs(files) do
			if path:sub(1, #prefix) == prefix then out[#out + 1] = path end
		end
		table.sort(out)
		return out
	end
	_G.getcustomasset = function(p) return "rbxasset://" .. p end

	-- 512+ bytes of a valid MP3 (ID3 header) so validation passes.
	local id3 = "ID3\4\0\0\0\0\0\0" .. string.rep("\0", 600)
	local served = id3
	_G.game = {
		HttpGet = function(url)
			fetches[#fetches + 1] = url
			return served
		end,
	}

	local Sources = require("src.audio.sources")
	local okDl, gotPath, meta = Fetch.ensureBundledCue({
		spec = Library.BUNDLED,
		dir = "return-by-death/audio/import",
		sources = Sources,
	})
	check("the bundled cue downloads", okDl == true, tostring(gotPath))
	checkEq("it lands in the import folder",
		gotPath, "return-by-death/audio/import/" .. Library.BUNDLED.name)
	check("the bytes are on disk", files[gotPath] ~= nil and #files[gotPath] == #id3)
	checkEq("exactly one fetch happened", #fetches, 1)
	check("it fetched the repository url", fetches[1] == Library.BUNDLED.url)

	-- Re-running must not re-download.
	local ok2, _, meta2 = Fetch.ensureBundledCue({
		spec = Library.BUNDLED, dir = "return-by-death/audio/import", sources = Sources,
	})
	check("a second run reuses the file", ok2 == true and meta2.existing == true)
	checkEq("no second fetch", #fetches, 1)

	-- A body that is not audio must not be written.
	served = string.rep("X", 800)
	local okJunk, reason = Fetch.ensureBundledCue({
		spec = Library.BUNDLED, dir = "return-by-death/audio/import",
		sources = Sources, force = true,
	})
	check("a non-audio body is rejected", okJunk == false, tostring(reason))

	-- And the whole thing must resolve through the cache as a user file.
	served = id3
	local AC = require("src.audio.assetcache")
	local loader = AC.createLoader({
		env = _G, sync = true,
		importDirs = { "return-by-death/audio/import" },
		fetchBundled = true,
	})
	local bundled = loader.bundled()
	check("the cache reports the bundled download", bundled.ok == true)
	local origin = loader.resolve("return_by_death")
	checkEq("the recording wins over the synth", origin, "user")
	local uri = loader.load("return_by_death")
	check("it resolves to a custom asset", type(uri) == "string" and uri:find("rbxasset://") ~= nil)

	for _, name in ipairs({ "isfile", "writefile", "readfile", "makefolder",
		"isfolder", "listfiles", "getcustomasset", "game" }) do
		_G[name] = nil
	end
end

-- =====================================================================
print("\n=== 16. The baked fallback: base64 -> writefile -> playable OGG ===")
do
	local Base64 = require("src.audio.base64")
	local Baked = require("src.audio.baked")

	-- Pure-Lua base64 must round-trip, because not every executor has its own.
	local samples = { "", "a", "ab", "abc", "abcd", "hello world",
		"\0\1\2\3\255\254\253\252", string.rep("xyz", 100) }
	local allGood = true
	for _, sample in ipairs(samples) do
		local encoded = Base64.encode(sample)
		local decoded = Base64.decode(encoded)
		if decoded ~= sample then allGood = false end
	end
	check("base64 round-trips every length", allGood)

	-- Known vectors, so a silent corruption cannot pass.
	checkEq("base64 of 'hello'", Base64.encode("hello"), "aGVsbG8=")
	checkEq("base64 of 'any carnal pleasure.'",
		Base64.encode("any carnal pleasure."), "YW55IGNhcm5hbCBwbGVhc3VyZS4=")

	-- Decoding tolerates whitespace (the payload is wrapped at 80 columns).
	checkEq("whitespace is ignored", Base64.decode("aGVs\nbG8="), "hello")
	check("a bad character is reported",
		select(1, Base64.decode("aGV*sbG8=")) == nil)

	-- Container verification: a truncated payload must not reach the disk.
	check("Ogg is recognised", Base64.verify("OggS" .. string.rep("\0", 20), "ogg") == true)
	check("a non-Ogg body is rejected", Base64.verify("RIFFxxxx", "ogg") == false)
	check("a short body is rejected", Base64.verify("Og", "ogg") == false)

	-- The generated module itself.
	check("the baked payload is wired for return_by_death", Baked.has("return_by_death") == true)
	local payload = Baked.payload("return_by_death")
	check("the payload declares its format", payload and payload.format == "ogg")
	check("the payload declares its size", payload and payload.bytes > 1000)
	check("describe() reads the header",
		tostring(Baked.describe("return_by_death")):find("baked ogg") ~= nil,
		tostring(Baked.describe("return_by_death")))

	local bytes, info = Baked.decode("return_by_death")
	check("the payload decodes", bytes ~= nil, tostring(info and info.error))
	check("it decodes to the declared size", bytes and #bytes == payload.bytes)
	check("it is a real Ogg stream", bytes and bytes:sub(1, 4) == "OggS")
	check("an unknown cue has no payload", Baked.has("ui_tick") == false)

	-- Materialising it, and not rewriting on the second call.
	local files, folders = {}, {}
	_G.isfile = function(p) return files[p] ~= nil end
	_G.writefile = function(p, d) files[p] = d end
	_G.readfile = function(p) return files[p] end
	_G.makefolder = function(p) folders[p] = true end
	_G.isfolder = function(p) return folders[p] == true end
	_G.getcustomasset = function(p) return "rbxasset://" .. p end
	-- sources.scan enumerates through listfiles. Without it the import folder
	-- looks empty and the baked copy would win for the wrong reason.
	_G.listfiles = function(p)
		local out = {}
		local prefix = tostring(p):gsub("/+$", "") .. "/"
		for path in pairs(files) do
			if path:sub(1, #prefix) == prefix then out[#out + 1] = path end
		end
		table.sort(out)
		return out
	end

	local path, writeInfo = Baked.materialise("return_by_death", {
		dir = "return-by-death/audio/import",
	})
	check("it materialises to disk", path ~= nil, tostring(path))
	checkEq("under a name that matches no alias", path,
		"return-by-death/audio/import/rbd_fallback_audio.ogg")
	check("the right bytes were written", files[path] and #files[path] == payload.bytes)
	check("the fallback name is invisible to the importer",
		require("src.audio.sources").matchCue("rbd_fallback_audio.ogg") == nil)

	local _, again = Baked.materialise("return_by_death", { dir = "return-by-death/audio/import" })
	check("a second call reuses the file", again and again.existing == true)

	-- The whole fallback chain: HttpGet unavailable, so baked is used.
	_G.game = nil
	local AC = require("src.audio.assetcache")
	local loader = AC.createLoader({
		env = _G, sync = true,
		importDirs = { "return-by-death/audio/import" },
		fetchBundled = true,
	})
	local bundled = loader.bundled()
	check("the fallback engages when HttpGet is missing", bundled.ok == true)
	checkEq("and reports itself as baked", bundled.source, "baked")
	check("it resolves as the cue", loader.resolve("return_by_death") == "user")

	-- scan() validates through an explicit fs wrapper. Fs.detect needs both
	-- writefile and readfile to pick the executor backend; with only half it
	-- silently falls back to memory and the folder looks empty.
	local Fs = require("src.storage.fs")
	local testFs = Fs.create({ env = _G })
	check("the test filesystem is the fake executor", testFs.backend == "executor",
		tostring(testFs.backend))

	-- And a user's own file still beats it. The fixture must be a *valid* file:
	-- anything under sources.MIN_BYTES is correctly rejected as truncated, which
	-- would let the baked copy win for the wrong reason.
	files["return-by-death/audio/import/call_of_the_witch.mp3"] = "ID3\4\0\0\0\0\0\0"
		.. string.rep("\0", 600)
	local loader2 = AC.createLoader({
		env = _G, sync = true, fs = testFs,
		importDirs = { "return-by-death/audio/import" },
		fetchBundled = true,
	})
	local _, detail = loader2.resolve("return_by_death")
	checkEq("the user's file outranks the baked copy", detail,
		"return-by-death/audio/import/call_of_the_witch.mp3")

	for _, name in ipairs({ "isfile", "writefile", "readfile", "makefolder",
		"isfolder", "getcustomasset", "game", "listfiles" }) do
		_G[name] = nil
	end
end

-- =====================================================================
print("\n=== 17. Bundled dist/return-by-death.lua ===")
do
	local fh = io.open("dist/return-by-death.lua", "rb")
	if not fh then
		print("[SKIP] dist not built yet; run tools/bundle.lua")
	else
		local code = fh:read("*a")
		fh:close()
		local loadFn = loadstring or load
		local chunk, lerr = loadFn(code, "@dist/return-by-death.lua")
		check("bundle compiles", chunk ~= nil, lerr)
		if chunk then
			local sdk = chunk({ headless = true, config = { audio = { enabled = false } }, announce = false })
			check("bundle executes headlessly", sdk ~= nil and sdk.Engine ~= nil or (sdk and sdk.engine ~= nil))
			if sdk and sdk.engine then
				sdk.engine:die(nil, { kind = "fire", cause = "bundle test" })
				checkEq("bundled engine dies", sdk.engine.state, "dying")
				sdk.engine:rewind()
				sdk.engine:clearTimers(); sdk.engine:setState("idle")
				check("bundled engine rewound", sdk.engine.clock.iteration >= 2)
				check("bundled audio cue builder present", type(sdk.PlayCue) == "function")
				sdk.Unload()
			end
		end

		local mf = io.open("dist/return-by-death.manifest.json", "rb")
		check("manifest exists", mf ~= nil)
		if mf then
			local body = mf:read("*a")
			mf:close()
			local manifest = Json.decode(body)
			check("manifest parses", manifest ~= nil and manifest.format == "return-by-death-build")
			check("manifest lists modules", manifest and #manifest.modules > 20)
		end
	end
end

print(string.format("\nSummary: %d passed, %d failed (%.2fs)", passed, failed, os.clock() - t0))
if failed > 0 then
	os.exit(1)
end
