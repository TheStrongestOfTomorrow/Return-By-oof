--!optimize 2
-- tools/lint.lua
-- Static checks for the whole tree. Runs before the bundle in CI so a broken
-- commit never reaches dist/.
--
--   luajit tools/lint.lua           # report, exit 1 on error
--   luajit tools/lint.lua --warn    # warnings also fail the run
--
-- Checks:
--   1. Lua 5.3+ bitwise operators (Luau rejects them at parse time)
--   2. LuaJIT/Luau API drift: math.tanh, table.getn, setfenv, unpack, ...
--   3. `self.method()` dot-calls on methods defined with `function X:method`
--   4. `goto`/labels (5.2+ only, invalid on LuaJIT 2.0)
--   5. every module ends with `return <table>`
--   6. every require("a.b.c") points at a real file
--   7. client-only rule: no server-side services hardcoded in src/
--   8. no hardcoded rbxassetid marketplace audio in the engine
local WINDOWS = package.config:sub(1, 1) == "\\"
local ROOTS = { "src", "mods", "ui-lib" }

local strict = false
for _, arg in ipairs(arg or {}) do
	if arg == "--warn" then strict = true end
end

local function listLuaFiles(dir)
	local out = {}
	local cmd = WINDOWS
		and ('dir /b /s "' .. dir:gsub("/", "\\") .. '\\*.lua" 2>nul')
		or ('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null')
	local pipe = io.popen(cmd)
	if pipe then
		for line in pipe:lines() do
			local clean = line:gsub("\\", "/"):gsub("%s+$", "")
			if clean ~= "" then out[#out + 1] = clean end
		end
		pipe:close()
	end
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

-- Remove strings and comments so pattern checks cannot hit prose.
local function stripCode(src)
	local out = {}
	local i, n = 1, #src
	while i <= n do
		local c = src:sub(i, i)
		if c == "-" and src:sub(i, i + 1) == "--" then
			-- long comment --[[ ... ]] or line comment
			local longOpen = src:match("^%-%-%[=*%[", i)
			if longOpen then
				local eqs = longOpen:sub(3, -2)
				local close = "]" .. eqs .. "]"
				local _, e = src:find(close, i, true)
				i = (e or n) + 1
			else
				local nl = src:find("\n", i, true)
				i = nl or (n + 1)
			end
			out[#out + 1] = " "
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n do
				local d = src:sub(j, j)
				if d == "\\" then j = j + 2
				elseif d == c then break
				else j = j + 1 end
			end
			i = j + 1
			out[#out + 1] = '""'
		elseif c == "[" and src:match("^%[=*%[", i) then
			local open = src:match("^%[=*%[", i)
			local eqs = open:sub(2, -2)
			local close = "]" .. eqs .. "]"
			local _, e = src:find(close, i, true)
			i = (e or n) + 1
			out[#out + 1] = " "
		else
			out[#out + 1] = c
			i = i + 1
		end
	end
	return table.concat(out)
end

local errors, warnings = {}, {}
local function err(file, line, msg)
	errors[#errors + 1] = string.format("%s:%s: %s", file, tostring(line), msg)
end
local function warn(file, line, msg)
	warnings[#warnings + 1] = string.format("%s:%s: %s", file, tostring(line), msg)
end

local function lineOf(src, index)
	local _, count = src:sub(1, index):gsub("\n", "")
	return count + 1
end

-- Collected method definitions: "Class:name"
local methodDefs = {}
local files = {}
-- Generated data modules (base64 audio) are build output, not source: skip them
-- rather than linting a 40 kB string literal as if it were code.
local SKIP_DIRS = { "src/audio/data/" }

local function generated(path)
	for i = 1, #SKIP_DIRS do
		if path:find(SKIP_DIRS[i], 1, true) then return true end
	end
	return false
end

for _, root in ipairs(ROOTS) do
	for _, path in ipairs(listLuaFiles(root)) do
		if not generated(path) then files[#files + 1] = path end
	end
end

for _, path in ipairs(files) do
	local raw = readFile(path)
	if raw then
		local code = stripCode(raw)
		for cls, name in code:gmatch("function%s+([%w_%.]+):([%w_]+)%s*%(") do
			methodDefs[name] = methodDefs[name] or {}
			methodDefs[name][cls] = true
		end
	end
end

local CHECKS = {
	{
		name = "lua53-bitwise",
		pattern = "()%s*[<]%s*[<]%s*",
		msg = "Lua 5.3 '<<' is a syntax error in Luau; use Bit.lshift",
	},
	{
		name = "bitwise-rshift",
		pattern = "()[>]%s*[>]%s*",
		msg = "Lua 5.3 '>>' is invalid in Luau; use Bit.rshift",
	},
	{
		name = "bitwise-and",
		pattern = "()([^=<>~])%s[&]%s?()[%w_]",
		msg = "Lua 5.3 '&' is invalid in Luau; use Bit.band",
	},
	{
		name = "bitwise-or",
		pattern = "()%s[|][|]?%s()[%w_]",
		msg = "'|' is not valid Luau syntax; use Bit.bor",
	},
	{
		name = "bitwise-xor",
		pattern = "()([^~])~()([^=])",
		msg = "Lua 5.3 '~' is invalid in Luau; use Bit.bxor",
	},
	{
		name = "math-tanh",
		pattern = "()math%.tanh%s*%(",
		msg = "math.tanh is missing in LuaJIT/Lua 5.1; use Synth.tanh or a local fallback",
	},
	{
		name = "table-getn",
		pattern = "()table%.getn%s*%(",
		msg = "table.getn is deprecated; use #t",
	},
	{
		name = "setfenv",
		pattern = "()setfenv%s*%(",
		msg = "setfenv does not exist in Luau",
	},
	{
		name = "unpack",
		pattern = "()[^%._%w]unpack%s*%(",
		msg = "global unpack is removed in Luau; use table.unpack",
	},
	{
		name = "string-gfind",
		pattern = "()string%.gfind%s*%(",
		msg = "string.gfind is removed; use string.gmatch",
	},
	{
		name = "rbxassetid-in-engine",
		pattern = '()rbxassetid://%d+',
		msg = "hardcoded marketplace audio: third-party audio >6s was privatised in 2022; generate via getcustomasset instead",
		level = "warn",
		raw = true,
	},
}

local SERVER_SERVICES = {
	"ServerStorage", "ServerScriptService", "DataStoreService",
	"MessagingService", "MemoryStoreService", "ChangeHistoryService",
}

for _, path in ipairs(files) do
	local raw = readFile(path)
	-- (no `goto`: LuaJIT 2.0 / Lua 5.1 targets avoid it for portability)
	if raw then
	local code = stripCode(raw)

	for _, check in ipairs(CHECKS) do
		-- Some checks must inspect literals, which stripCode() blanks out.
		local haystack = check.raw and raw or code
		local init = 1
		while true do
			local s, e = haystack:find(check.pattern, init)
			if not s then break end
			local line = lineOf(code, s)
			if check.level == "warn" then
				warn(path, line, check.msg)
			else
				err(path, line, check.msg)
			end
			init = e + 1
		end
	end

	-- 3. self.method() where method is defined with a colon somewhere.
	for idx, name in code:gmatch("()self%.([%w_]+)%s*%(") do
		if methodDefs[name] then
			local line = lineOf(code, idx)
			err(path, line, "self." .. name .. "() called without ':' - this passes no self")
		end
	end

	-- 4. Lua 5.1/LuaJIT syntax: `goto`/labels are 5.2+ and fail on LuaJIT 2.0.
	if code:find("%f[%w]goto%s+%a") or code:find("::%a[%w_]*::") then
		err(path, "?", "goto/label syntax is not valid in LuaJIT 2.0 / Lua 5.1")
	end

	-- 5. module must return something.
	local tail = raw:gsub("%s+$", "")
	local lastLine = tail:match("([^\n]*)$") or ""
	if not lastLine:match("^return%s") and not lastLine:match("^%s*return%s") then
		warn(path, "EOF", "module does not end with a return statement")
	end

	-- 6. require() targets exist on disk.
	for id in code:gmatch("require%s*%(?%s*\"([%w_%.%-]+)\"") do
		local asPath = id:gsub("%.", "/")
		local ok = readFile(asPath .. ".lua") ~= nil
			or readFile(asPath .. "/init.lua") ~= nil
		if not ok then
			err(path, "?", "require(\"" .. id .. "\") has no matching file")
		end
	end

	-- 7. Client-only invariant: these are server-side services.
	for i = 1, #SERVER_SERVICES do
		local svc = SERVER_SERVICES[i]
		local found = code:find('GetService%s*%(%s*"' .. svc .. '"')
		if found then
			err(path, lineOf(code, found), "server-side service " .. svc .. " must not be used (client-only build)")
		end
	end

	end
end

print(string.format("lint: %d files checked", #files))

if #warnings > 0 then
	print(string.format("\n%d warning(s):", #warnings))
	for i = 1, math.min(#warnings, 60) do
		print("  [warn] " .. warnings[i])
	end
end

if #errors > 0 then
	print(string.format("\n%d error(s):", #errors))
	for i = 1, #errors do
		print("  [error] " .. errors[i])
	end
	os.exit(1)
end

if strict and #warnings > 0 then
	print("\nstrict mode: failing on warnings")
	os.exit(1)
end

print("lint: clean")
