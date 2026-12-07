--!optimize 2
-- tools/bundle.lua
-- Deterministic single-file Luau bundler for Return-by-Death.
--
--   src/ + mods/ + ui-lib/ + init.lua  ->  dist/return-by-death.lua
--                                          dist/return-by-death.manifest.json
--
-- Usage:
--   luajit tools/bundle.lua            # write dist/
--   luajit tools/bundle.lua --check    # verify dist/ matches the sources
--
-- Guarantees:
--   * module ids sorted lexicographically -> byte-identical output on any host
--   * zero timestamps; content hash only
--   * output is syntax-checked before it is written
--   * every module is reachable through the injected `require`
local WINDOWS = package.config:sub(1, 1) == "\\"
local loadChunk = loadstring or load

local ROOTS = { "src", "mods", "ui-lib" }
local OUT_BUNDLE = "dist/return-by-death.lua"
local OUT_MANIFEST = "dist/return-by-death.manifest.json"

local REQUIRED_MODULES = {
	"mods.registry",
	"mods.themes",
	"mods.presets",
	"src.audio.assetcache",
	"src.audio.baked",
	"src.audio.base64",
	"src.audio.cues",
	"src.audio.data.cue_return_by_death",
	"src.audio.fetch",
	"src.audio.library",
	"src.audio.manager",
	"src.audio.sources",
	"src.audio.synth",
	"src.config.deaths",
	"src.config.defaults",
	"src.config.theme",
	"src.core.bit32",
	"src.core.class",
	"src.core.events",
	"src.core.json",
	"src.core.util",
	"src.loop.anchor",
	"src.loop.autosave",
	"src.loop.checkpoint",
	"src.loop.clock",
	"src.loop.engine",
	"src.loop.ledger",
	"src.loop.trauma",
	"src.loop.world",
	"src.net.local",
	"src.state.ability",
	"src.state.chat",
	"src.state.session",
	"src.state.taboo",
	"src.storage.fs",
	"src.storage.vault",
	"src.ui.app",
	"src.ui.hud",
	"src.ui.palette",
	"src.ui.vfx",
	"src.ui.widgets",
	"src.util.signal",
	"ui-lib.window",
}

local checkOnly = false
for _, opt in ipairs(arg or {}) do
	if opt == "--check" then
		checkOnly = true
	else
		io.stderr:write("Unknown option: " .. tostring(opt) .. "\n")
		os.exit(1)
	end
end

local function listLuaFiles(dir)
	local out = {}
	local cmd = WINDOWS
		and ('dir /b /s "' .. dir:gsub("/", "\\") .. '\\*.lua" 2>nul')
		or ('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null')
	local pipe = io.popen(cmd)
	if not pipe then return out end
	for line in pipe:lines() do
		local clean = line:gsub("\\", "/"):gsub("%s+$", "")
		if clean ~= "" then out[#out + 1] = clean end
	end
	pipe:close()
	table.sort(out)
	return out
end

local function readFile(path)
	local fh = io.open(path, "rb")
	if not fh then return nil end
	local body = fh:read("*a")
	fh:close()
	return body
end

local function writeFile(path, body)
	local fh = io.open(path, "wb")
	if not fh then return false, "cannot open " .. path end
	fh:write(body)
	fh:close()
	return true
end

-- FNV-1a 32-bit over a string, as 8 hex digits (no bit library needed).
local function hash32(text)
	local h = 2166136261
	for i = 1, #text do
		-- xor byte into the lowest 8 bits, then multiply mod 2^32
		local b = string.byte(text, i)
		local low = h % 256
		local hatal = h - low
		local x = 0
		for bit = 0, 7 do
			local a1 = math.floor(low / 2 ^ bit) % 2
			local b1 = math.floor(b / 2 ^ bit) % 2
			if a1 ~= b1 then x = x + 2 ^ bit end
		end
		h = ((hatal + x) * 16777619) % 4294967296
	end
	return string.format("%08x", h)
end

local function dualHash(text)
	return hash32(text) .. hash32("rbd:" .. text)
end

local modules = {}
local found = {}
for _, root in ipairs(ROOTS) do
	for _, path in ipairs(listLuaFiles(root)) do
		local normalized = path:gsub("^%./", "")
		local id = normalized:gsub("%.lua$", ""):gsub("/", ".")
		local source = readFile(normalized)
		if not source then
			io.stderr:write("Failed to read " .. normalized .. "\n")
			os.exit(1)
		end
		source = source:gsub("\r\n", "\n"):gsub("%s+$", "")
		if loadChunk then
			local fn, chunkErr = loadChunk(source, "@" .. normalized)
			if not fn then
				io.stderr:write("Syntax error in " .. normalized .. ": " .. tostring(chunkErr) .. "\n")
				os.exit(1)
			end
		end
		modules[#modules + 1] = {
			id = id, path = normalized, source = source,
			bytes = #source, hash = dualHash(source),
		}
		found[id] = true
	end
end

table.sort(modules, function(a, b) return a.id < b.id end)

if #modules == 0 then
	io.stderr:write("No Lua modules found under src/, mods/ or ui-lib/\n")
	os.exit(1)
end

for _, reqId in ipairs(REQUIRED_MODULES) do
	if not found[reqId] then
		io.stderr:write("Bundle refused: missing required module " .. reqId .. "\n")
		os.exit(1)
	end
end

local bootSource = readFile("init.lua")
if not bootSource then
	io.stderr:write("init.lua is missing\n")
	os.exit(1)
end
bootSource = bootSource:gsub("\r\n", "\n"):gsub("%s+$", "")
if loadChunk then
	local fn, chunkErr = loadChunk(bootSource, "@init.lua")
	if not fn then
		io.stderr:write("Syntax error in init.lua: " .. tostring(chunkErr) .. "\n")
		os.exit(1)
	end
end

local version = bootSource:match('local VERSION = "([^"]+)"')
if not version then
	io.stderr:write('init.lua must declare local VERSION = "<version>"\n')
	os.exit(1)
end

local fingerprint = { version, dualHash(bootSource) }
local totalBytes = 0
for _, m in ipairs(modules) do
	totalBytes = totalBytes + m.bytes
	fingerprint[#fingerprint + 1] = m.id .. ":" .. m.hash
end
local buildId = version .. "-" .. dualHash(table.concat(fingerprint, "\n")):sub(1, 12)

local out = {}
local nextLine = 1
local function emit(text)
	out[#out + 1] = text
	local startLine = nextLine
	local _, breaks = text:gsub("\n", "")
	nextLine = nextLine + breaks + 1
	return startLine, nextLine - 1
end

emit("--!optimize 2")
emit("-- Return-by-Death " .. version .. " -- Re:Zero style loop workbench (client-side)")
emit("-- Build: " .. buildId)
emit("-- Generated deterministically by tools/bundle.lua. Do not edit by hand.")
emit(string.format("-- %d modules, %d bytes of source.", #modules, totalBytes))
emit("--")
for _, m in ipairs(modules) do
	emit(string.format("--   %-26s %6d bytes  %s", m.id, m.bytes, m.hash))
end
emit("")
emit(string.format("local __RBD_BUILD = %q", buildId))
emit("local __RBD_MODULES = {}")
emit("local __RBD_LOADED = {}")
emit("local __RBD_LOADING = {}")
emit("")
emit([[local function __RBD_REQUIRE(id)
	local key = id:gsub("/", "."):gsub("%.lua$", "")
	if __RBD_LOADED[key] ~= nil then
		return __RBD_LOADED[key]
	end
	local factory = __RBD_MODULES[key]
	if not factory then
		error("[return-by-death] module not found in bundle: " .. tostring(id))
	end
	if __RBD_LOADING[key] then
		error("[return-by-death] cyclic require detected: " .. tostring(key))
	end
	__RBD_LOADING[key] = true
	local res = factory(__RBD_REQUIRE)
	if res == nil then res = true end
	__RBD_LOADING[key] = nil
	__RBD_LOADED[key] = res
	return res
end]])
emit("")

for _, m in ipairs(modules) do
	emit("-- " .. string.rep("=", 70))
	emit("-- " .. m.id)
	emit("-- " .. string.rep("=", 70))
	emit(string.format('__RBD_MODULES[%q] = function(require)', m.id))
	m.sourceStartLine, m.sourceEndLine = emit(m.source)
	emit("end")
	emit("")
end

emit("-- " .. string.rep("=", 70))
emit("-- bootstrap (init.lua)")
emit("-- " .. string.rep("=", 70))
local bootStart, bootEnd = emit(bootSource)
emit("")

local bundle = table.concat(out, "\n") .. "\n"

if loadChunk then
	local fn, chunkErr = loadChunk(bundle, "@" .. OUT_BUNDLE)
	if not fn then
		io.stderr:write("Bundled output failed syntax verification: " .. tostring(chunkErr) .. "\n")
		os.exit(1)
	end
end

local manifestParts = {
	'{"format":"return-by-death-build","version":1,"hashAlgorithm":"fnv1a32",\n',
	string.format('"buildId":%q,"bootstrapHash":%q,\n', buildId, dualHash(bootSource)),
	string.format('"bootstrap":{"sourceStartLine":%d,"sourceEndLine":%d},"modules":[\n', bootStart, bootEnd),
}
for i, m in ipairs(modules) do
	manifestParts[#manifestParts + 1] = (i > 1 and ",\n" or "") .. string.format(
		'{"id":%q,"path":%q,"bytes":%d,"hash":%q,"sourceStartLine":%d,"sourceEndLine":%d}',
		m.id, m.path, m.bytes, m.hash, m.sourceStartLine, m.sourceEndLine
	)
end
manifestParts[#manifestParts + 1] = "\n]}\n"
local manifest = table.concat(manifestParts)

if checkOnly then
	local curBundle = readFile(OUT_BUNDLE)
	local curManifest = readFile(OUT_MANIFEST)
	local normalized = curBundle and curBundle:gsub("\r\n", "\n")
	if not normalized or normalized ~= bundle
		or not curManifest or curManifest:gsub("\r\n", "\n") ~= manifest then
		io.stderr:write("dist/ is out of date; run tools/bundle.lua\n")
		os.exit(1)
	end
	print("dist/ is up to date (" .. buildId .. ")")
	return
end

os.execute(WINDOWS and "if not exist dist mkdir dist" or "mkdir -p dist")
local ok1, writeErr = writeFile(OUT_BUNDLE, bundle)
if not ok1 then
	io.stderr:write(tostring(writeErr) .. "\n")
	os.exit(1)
end
local ok2 = writeFile(OUT_MANIFEST, manifest)
if not ok2 then
	io.stderr:write("failed to write manifest\n")
	os.exit(1)
end

print(string.format("Built %s (%s): %d modules, %d bytes", OUT_BUNDLE, buildId, #modules, #bundle))
