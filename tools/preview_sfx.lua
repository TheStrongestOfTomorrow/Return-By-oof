--!optimize 2
-- tools/preview_sfx.lua
-- Render every Return-by-Death cue to .wav on disk so you can listen to the
-- soundtrack without Roblox.
--
--   luajit tools/preview_sfx.lua            # -> sfx/*.wav
--   luajit tools/preview_sfx.lua --dir out  # custom output folder
--   luajit tools/preview_sfx.lua --only return_by_death,witch_presence
--
-- These files are the exact bytes the client ships to getcustomasset(); they
-- are build artefacts and are intentionally not committed (see .gitignore).
package.path = "./?.lua;./?/init.lua;" .. package.path

local Cues = require("src.audio.cues")
local Synth = require("src.audio.synth")

local outDir = "sfx"
local only = nil
for i, opt in ipairs(arg or {}) do
	if opt == "--dir" then
		outDir = arg[i + 1] or outDir
	elseif opt == "--only" then
		only = {}
		for name in (arg[i + 1] or ""):gmatch("[^,]+") do
			only[#only + 1] = name
		end
	end
end

local WINDOWS = package.config:sub(1, 1) == "\\"
os.execute(WINDOWS and ("if not exist " .. outDir .. " mkdir " .. outDir)
	or ("mkdir -p '" .. outDir .. "'"))

local list = only or Cues.list()
local totalBytes, count = 0, 0
local t0 = os.clock()

for i = 1, #list do
	local id = list[i]
	if not Cues.exists(id) then
		io.stderr:write("unknown cue: " .. tostring(id) .. "\n")
	else
		local start = os.clock()
		local buf, info = Cues.build(id)
		local wav = Synth.toWav(buf, Synth.SAMPLE_RATE)
		local path = outDir .. "/" .. id .. ".wav"
		local fh = assert(io.open(path, "wb"))
		fh:write(wav)
		fh:close()
		totalBytes = totalBytes + #wav
		count = count + 1
		print(string.format(
			"%-16s %5.2fs  %7d bytes  %s%s",
			id, #buf / Synth.SAMPLE_RATE, #wav,
			info and info.loop and "loop  " or "one-shot",
			string.format("  (built in %.2fs)", os.clock() - start)
		))
	end
end

print(string.format(
	"\n%d cue(s), %.1f KB total, rendered in %.2fs -> %s/",
	count, totalBytes / 1024, os.clock() - t0, outDir
))
print("Note: generated audio, not committed to the repository.")
