--!optimize 2
-- src/storage/fs.lua
-- Thin, defensive wrapper over the executor filesystem (writefile / readfile /
-- isfile / makefolder / listfiles). Everything degrades to an in-memory store so
-- the engine is fully testable off-Roblox and in plain Studio.
local M = {}

local function lookupGlobal(name, env)
	if type(env) == "table" and env[name] ~= nil then return env[name] end
	local v = rawget(_G, name)
	if v ~= nil then return v end
	if type(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and type(g) == "table" and g[name] ~= nil then
			return g[name]
		end
	end
	return nil
end

function M.detect(env)
	local fns = {
		writefile = lookupGlobal("writefile", env),
		readfile = lookupGlobal("readfile", env),
		isfile = lookupGlobal("isfile", env),
		makefolder = lookupGlobal("makefolder", env),
		isfolder = lookupGlobal("isfolder", env),
		listfiles = lookupGlobal("listfiles", env),
	}
	fns.available = type(fns.writefile) == "function" and type(fns.readfile) == "function"
	return fns
end

function M.create(opts)
	opts = opts or {}
	local env = opts.env
	local memory = opts.memory or {}
	local root = (opts.root or ""):gsub("/+$", "")
	local fns = M.detect(env)
	local readOnly = opts.readOnly == true

	local backend = "memory"
	if opts.useLuaIO and type(io) == "table" and type(io.open) == "function" then
		backend = "lua_io"
	elseif fns.available and not readOnly then
		backend = "executor"
	elseif fns.available then
		backend = "executor_ro"
	end

	local fs = {
		backend = backend,
		supported = backend ~= "memory",
		root = root,
	}

	local function resolve(path)
		if root == "" then return path end
		return root .. "/" .. path:gsub("^/+", "")
	end

	function fs.ensureDir(dir)
		if backend ~= "executor" and backend ~= "executor_ro" then return true end
		if type(fns.makefolder) ~= "function" then return false end
		local full = resolve(dir)
		local acc = {}
		for part in full:gmatch("[^/]+") do
			acc[#acc + 1] = part
			local current = table.concat(acc, "/")
			local exists = false
			if type(fns.isfolder) == "function" then
				local ok, res = pcall(fns.isfolder, current)
				exists = ok and res == true
			end
			if not exists then pcall(fns.makefolder, current) end
		end
		return true
	end

	function fs.write(name, content)
		local path = resolve(name)
		if backend == "executor" then
			local parent = name:match("^(.+)/[^/]+$")
			if parent then fs.ensureDir(parent) end
			local ok, err = pcall(fns.writefile, path, content)
			return ok, err
		elseif backend == "lua_io" then
			local parent = path:match("^(.+)/[^/]+$")
			if parent then
				os.execute((package.config:sub(1, 1) == "\\" and "if not exist " or "mkdir -p ")
					.. (package.config:sub(1, 1) == "\\" and parent:gsub("/", "\\") or "'" .. parent .. "'")
					.. (package.config:sub(1, 1) == "\\" and "" or " 2>/dev/null"))
			end
			local fh, err = io.open(path, "wb")
			if not fh then return false, err end
			fh:write(content)
			fh:close()
			return true
		end
		memory[path] = content
		return true
	end

	function fs.read(name)
		local path = resolve(name)
		if backend == "executor" or backend == "executor_ro" then
			if type(fns.isfile) == "function" then
				local ok, exists = pcall(fns.isfile, path)
				if not ok or exists ~= true then return nil end
			end
			local ok, body = pcall(fns.readfile, path)
			if ok and type(body) == "string" then return body end
			return nil
		elseif backend == "lua_io" then
			local fh = io.open(path, "rb")
			if not fh then return nil end
			local body = fh:read("*a")
			fh:close()
			return body
		end
		return memory[path]
	end

	function fs.exists(name)
		local path = resolve(name)
		if backend == "executor" or backend == "executor_ro" then
			if type(fns.isfile) ~= "function" then
				return fs.read(name) ~= nil
			end
			local ok, res = pcall(fns.isfile, path)
			return ok and res == true
		elseif backend == "lua_io" then
			local fh = io.open(path, "rb")
			if fh then fh:close(); return true end
			return false
		end
		return memory[path] ~= nil
	end

	function fs.remove(name)
		local path = resolve(name)
		if backend == "executor" then
			local delfile = lookupGlobal("delfile", env)
			if type(delfile) == "function" then
				pcall(delfile, path)
				return true
			end
		end
		if memory[path] ~= nil then
			memory[path] = nil
			return true
		end
		return false
	end

	function fs.list(dir)
		local out = {}
		if backend == "executor" ~= true and type(fns.listfiles) ~= "function" then
			local prefix = resolve(dir or "")
			for path in pairs(memory) do
				if prefix == "" or path:sub(1, #prefix) == prefix then
					out[#out + 1] = path
				end
			end
			return out
		end
		if type(fns.listfiles) == "function" then
			local ok, files = pcall(fns.listfiles, resolve(dir or ""))
			if ok and type(files) == "table" then
				for i = 1, #files do out[#out + 1] = files[i] end
			end
		end
		return out
	end

	function fs.memoryDump()
		local copy = {}
		for k, v in pairs(memory) do copy[k] = v end
		return copy
	end

	return fs
end

return M
