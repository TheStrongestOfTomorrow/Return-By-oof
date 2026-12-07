--!optimize 2
-- src/storage/vault.lua
-- Persistence for settings and the memory ledger.
--
-- Files written (inside the executor working directory):
--   RETURN_BY_DEATH/settings.json   preferences
--   RETURN_BY_DEATH/ledger.json     deaths across sessions
--
-- Storage is optional: without an executor filesystem everything lives in
-- memory for the session. Nothing here is server-side; no DataStores.
local Json = require("src.core.json")
local Bit = require("src.core.bit32")
local Util = require("src.core.util")

local M = {}

-- Deliberately weak obfuscation, not security: it stops casual editing of the
-- ledger, and the XOR stream is fully deterministic so it round-trips.
local function xorStream(data, key)
	local klen = #key
	local out = {}
	for i = 1, #data do
		local k = string.byte(key, ((i - 1) % klen) + 1)
		out[i] = string.char(Bit.bxor(string.byte(data, i), k))
	end
	return table.concat(out)
end

function M.create(opts)
	opts = opts or {}
	local Fs = require("src.storage.fs")
	local fs = opts.fs or Fs.create({ env = opts.env, root = opts.folder, useLuaIO = opts.useLuaIO })
	local settingsFile = opts.settingsFile or "settings.json"
	local ledgerFile = opts.ledgerFile or "ledger.json"
	local key = opts.secret or "return-by-death-v1"
	local settings = {}
	local loaded = false

	local vault = {
		fs = fs,
		backend = fs.backend,
	}

	function vault.load()
		local body = fs.read(settingsFile)
		if body and body ~= "" then
			local data = Json.decode(body)
			if type(data) == "table" then
				settings = data
			end
		end
		loaded = true
		return settings
	end

	function vault.save()
		local ok, err = fs.write(settingsFile, Json.encode(settings))
		return ok, err
	end

	function vault.getSetting(name, default)
		if not loaded then vault.load() end
		local v = settings[name]
		if v == nil then return default end
		return v
	end

	function vault.setSetting(name, value)
		settings[name] = value
		return vault.save()
	end

	function vault.all()
		return settings
	end

	function vault.replace(next)
		settings = next or {}
		return vault.save()
	end

	-- Ledger persistence -----------------------------------------------------
	-- Accepts an engine (uses .ledger) or a ledger directly.
	local function asLedger(target)
		if type(target) ~= "table" then return nil end
		-- An engine exposes .ledger; a ledger has .entries + :toJSON.
		if type(target.ledger) == "table" and type(target.ledger.entries) == "table" then
			return target.ledger
		end
		if type(target.entries) == "table" and type(target.toJSON) == "function" then
			return target
		end
		return nil
	end

	-- Callable either way: vault.saveLedger(engine) or vault:saveLedger(engine).
	-- With a colon call the first param is the vault, so shift one slot.
	function vault.saveLedger(target, arg2)
		local obfuscate = arg2
		if target == vault then
			target = arg2
			obfuscate = nil
		end
		local ledger = asLedger(target)
		if not ledger then return false, "saveLedger expects an engine or a ledger" end
		local body = ledger:toJSON()
		if obfuscate ~= false then
			body = "RBD1:" .. xorStream(body, key)
		end
		return fs.write(ledgerFile, body)
	end

	function vault.loadLedger(target, arg2)
		if target == vault then target = arg2 end
		local ledger = asLedger(target)
		if not ledger then return false, "loadLedger expects a ledger" end
		local body = fs.read(ledgerFile)
		if not body or body == "" then return false, "no ledger file" end
		if body:sub(1, 5) == "RBD1:" then
			body = xorStream(body:sub(6), key)
		end
		ledger:fromJSON(body)
		return true
	end

	function vault.deleteLedger()
		return fs.remove(ledgerFile)
	end

	function vault.paths()
		return {
			folder = opts.folder or "",
			settings = settingsFile,
			ledger = ledgerFile,
			backend = fs.backend,
		}
	end

	-- Convenience: persist a whole engine session (settings + ledger).
	function vault.persist(engine, config)
		local ok1 = vault.save()
		local ok2 = engine and vault.saveLedger(engine.ledger) or false
		_ = config
		return ok1, ok2
	end

	vault.load()
	return vault
end

return M
