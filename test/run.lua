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
print("\n=== 9. Bundled dist/return-by-death.lua ===")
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
