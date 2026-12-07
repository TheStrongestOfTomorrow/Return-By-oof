--!optimize 2
-- src/net/local.lua
-- Local (same-device) shared loop state, for testing the ability against a
-- second client without any server.
--
-- Design constraint: this build is client-only. No HttpService, no RemoteEvents,
-- no relay server. Coordination happens through the executor filesystem
-- (writefile / readfile) - the same technique chess-rblx uses for its local
-- relay mode: two clients on one machine share one folder.
--
-- Because there is no synchronisation primitive in a file, writes are
-- copy-then-rename style: serialise, write a unique temp file, then write the
-- canonical file. Readers tolerate a torn read by failing the parse and
-- retrying on the next poll.
local Json = require("src.core.json")
local Fs = require("src.storage.fs")

local M = {}

M.DEFAULT_DIR = "return-by-death/shared"

function M.create(opts)
	opts = opts or {}
	local fs = Fs.create({ env = opts.env, root = opts.dir or M.DEFAULT_DIR, useLuaIO = opts.useLuaIO })
	local slot = opts.slot or "world"

	local net = { fs = fs, slot = slot, revision = 0 }

	local function pathFor(name)
		return "loop-" .. name .. ".json"
	end

	-- Publish this client's view of the loop.
	function net.publish(engine)
		local payload = {
			revision = net.revision + 1,
			slot = slot,
			iteration = engine.clock.iteration,
			worldTime = engine.clock:now(),
			place = engine.world.place,
			will = engine.trauma.will,
			trauma = engine.trauma.trauma,
			deaths = engine.stats.deaths,
			lastDeath = engine.lastDeath and {
				deathType = engine.lastDeath.deathType,
				cause = engine.lastDeath.cause,
				iteration = engine.lastDeath.iteration,
			} or nil,
			vitals = engine.world:snapshot().vitals,
		}
		local ok, err = fs.write(pathFor(slot), Json.encode(payload))
		if ok then net.revision = payload.revision end
		return ok, err, payload
	end

	-- Read the other client's latest view, if any.
	function net.poll()
		local body = fs.read(pathFor(slot))
		if not body or body == "" then return nil, "no shared state" end
		local data = Json.decode(body)
		if type(data) ~= "table" then return nil, "unreadable shared state" end
		if (data.revision or 0) < net.revision then
			return nil, "stale"
		end
		return data
	end

	-- Adopt the shared view of the loop, without touching local memory.
	function net.adopt(data)
		if type(data) ~= "table" then return false end
		net.remote = data
		return true
	end

	function net.clear()
		return fs.remove(pathFor(slot))
	end

	function net.available()
		return fs.supported
	end

	return net
end

return M
