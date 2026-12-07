--!optimize 2
-- src/audio/library.lua
-- Where the real recording lives, and how to use it.
--
-- The scene cue in the repository is an mp3 (2.717 s, 44.1 kHz stereo,
-- MPEG-1 Layer III). Measured properties, taken from the file itself rather
-- than guessed:
--
--   * 0.849 s of leading silence before the first sample above 0.005
--   * content from 0.850 s to 2.220 s (about 1.37 s)
--   * peak ~0.17 with a crest factor near 17, so it is quiet and dynamic
--   * spectral centroid ~1.3 kHz, mostly mid-band: a voice, not a boom
--
-- A Sound that starts with 0.85 s of nothing feels broken when it fires at the
-- exact moment you die, so the play path seeks past the silence instead of
-- shipping a second, re-encoded copy of the file.
local M = {}

-- The bundled recording. The URL is the raw file on the main branch; the name
-- is what it is saved as inside the import folder, where sources.lua will
-- find it and map it to the `return_by_death` cue by alias.
M.BUNDLED = {
	cue = "return_by_death",
	-- Saved under an alias name so matching never depends on fuzzy logic.
	name = "call_of_the_witch.mp3",
	url = "https://raw.githubusercontent.com/TheStrongestOfTomorrow/Return-By-oof/main/re-zero-return-by-death%20(1).mp3",
	-- Measured: 0.849 s of silence, so start just inside the onset.
	startAt = 0.83,
	minBytes = 512,
	maxBytes = 4 * 1024 * 1024,
	source = "repository (main branch)",
}

-- Gain for the bundled recording. It peaks near 0.17, which is much quieter
-- than the synthesised cues (peak ~0.76). The manager multiplies this in.
M.GAIN = 2.6

-- Per-cue playback adjustments, keyed by cue id. Any cue not listed plays from
-- 0 with gain 1. A user file that replaces a cue inherits the same adjustment,
-- because the adjustment describes the *moment*, not the recording.
M.ADJUST = {
	return_by_death = {
		startAt = 0.83,   -- skip the measured lead silence
		gain = 2.6,       -- the recording is quiet
		title = "Return by Death (bundled recording)",
	},
}

function M.adjustFor(cueId)
	return M.ADJUST[cueId] or { startAt = 0, gain = 1 }
end

-- Should this cue be streamed from the repository on first run?
function M.isBundled(cueId)
	return M.BUNDLED.cue == cueId
end

function M.describe()
	return string.format(
		"%s: %s, starts at %.2fs, gain %.1fx",
		M.BUNDLED.cue, M.BUNDLED.name, M.BUNDLED.startAt, M.GAIN
	)
end

return M
