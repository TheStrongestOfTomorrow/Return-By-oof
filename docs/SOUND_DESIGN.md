# Sound design: rebuilding "Call of the Witch"

This document exists because the audio is the part of Return-by-Death most likely
to be replaced with something worse. Read it before touching `src/audio/`.

## 1. The source cue

The sound that plays when Subaru's Return by Death triggers is
**"Call of the Witch" (魔女の呼び声, *Majo no Yobigoe*)** by **Kenichiro Suehiro** —
*Re: Life in a Different World from Zero Original Sound Track*, track 15, 2:46.

Director Masaharu Watanabe asked Suehiro for three things, and the first was
specifically about this cue: **use human voices during the Return by Death
sequences.** In interviews both men refer to the hook by its nonsense syllables —
"Weeeefuuuu, weeeefuuuu" — which is why it reads as a wail rather than a melody.

Described consistently across the fandom and soundboards:

| Trait | Description |
| :--- | :--- |
| Register | Very high, piercing, "spectral" female vocal |
| Interval | Two voices a **minor second** apart ("a note that sounds wrong") |
| Processing | Reverse reverb + delay; low end stripped; "cold and metallic" |
| Bed | Heavy low drone under the wail |
| Body | A "wet", compressed **thud** — the sound of a heart being squeezed |
| Dynamics | Near-silence, then everything at once |

## 2. Why it is not sampled

Roblox set all third-party audio longer than **6 seconds** to private on
**2022-03-22**. Any `rbxassetid://` pointing at a rip of the cue will not play in
an experience the uploader does not own. Third-party uploads of this cue have
also been removed for copyright repeatedly.

Therefore: **synthesise it.** Every artefact is generated in-engine, cached to
disk, and served through `getcustomasset` — the exact path `chess-rblx` uses for
its piece images. There is no upload step, no network dependency at runtime, and
nothing to moderate.

This is an *evocation of the structure* of the cue (interval, register,
envelope, processing), not a transcription of the recording or its melody.

## 3. How each part is built

### 3.1 The wail (`VOICE_LO` / `VOICE_HI`)
```lua
D5  = 587.33 Hz
Eb5 = 622.25 Hz   -- a minor second above
```
Both are `saw` oscillators through a **parallel formant bank** tuned to an /i/
vowel (F1 700 Hz Q12, F2 1150 Hz Q14, F3 2900 Hz Q16, F4 3900 Hz Q18). That bank
is what turns a buzz into a voice. Each voice has slight vibrato (5.2 Hz / 4.6 Hz)
and a one-semitone upward glide over the note, which is the "sucking upward"
motion of the original. `drive = 1.6` adds the distortion.

### 3.2 The cold tail
`Synth.reverb(..., { highpass = 500 })` removes everything below 500 Hz from the
*send only* before the Schroeder network (4 combs, 2 allpass). Warmth out,
metallic out — the documented trick.

### 3.3 The reverse swell
`Synth.reverseSwell()` reverbs a clone of the attack, reverses the tail, and
multiplies it by `t^2.2` so it crescendos into the hit. This is the "suck-in"
before the sting. It is placed at sample 0 and the dry event starts after it.

### 3.4 The heart crush (`heartThud`)
Three layers:
1. `sine` 62 Hz → 38 Hz with `tanh` drive — the sub drop,
2. band-limited noise sweeping 900 → 120 Hz — the wet squelch,
3. `triangle` 70 → 48 Hz — chest body.
Layered twice (lub-dub) at 0.60 s and 1.02 s.

## 4. Verification (not vibes)

`test/run.lua` measures the output rather than trusting the code:

- All 13 cues render **finite**, **≤ 1.0 peak**, and **non-silent**.
- The sting has **normalised energy in 500–1300 Hz** (the wail band) — currently
  ~0.34, threshold 0.15.
- `heart_crush` is **mostly sub-bass** (low/high ratio ≈ 0.85, threshold 0.55).
- Synthesis is **deterministic**: the same layer rendered twice must be
  sample-identical (`Synth.Rng` is per-layer and seeded).
- The WAV container is validated byte-for-byte (RIFF magic, channel count,
  sample rate, data-chunk length).

Offline spectral analysis of `sfx/return_by_death.wav`:

```
duration 3.47 s · peak 0.76 · crest factor 5.43
RMS per 50 ms:
 0.00 ×17  (near silence / reverse swell)
 0.33 0.35 0.34 0.33 0.30 0.27 0.22 0.21  (the hit)
 0.38 0.37 0.32 ...                        (the crush)
```

That 0.00 → 0.35 step in a single 50 ms window is the whole point.

## 4b. When the user supplies the real recording

`src/audio/sources.lua` makes the synthesised version the *fallback*, not the
law. Drop `call_of_the_witch.mp3` into `return-by-death/audio/import/` (or set
`config.audio.files.return_by_death` to an absolute path) and that file is served
through `getcustomasset` instead.

This is deliberately per-user: nothing is redistributed, so there is no
copyright question for the repository, and the encoding quality problem
disappears for anyone who owns a copy.

Validation happens before the file is ever used:

1. extension must be a known container,
2. magic bytes must match a real container (`ID3`/frame-sync for mp3, `OggS`,
   `fLaC`, `RIFF…WAVE`, `ftypM4A`),
3. file must exceed `Sources.MIN_BYTES` (truncated downloads are the most common
   silent failure),
4. for WAV, the declared `data` chunk must fit inside the file.

Then at runtime the manager watches `Sound.Loaded`/`TimeLength`; a source that
never loads is invalidated for that cue and the synthesised version plays
instead, with a warning and an `audioFallback` event.

## 5. Listening

```bash
luajit tools/preview_sfx.lua
# sfx/return_by_death.wav, sfx/witch_presence.wav, ...
```

These `.wav` files are build artefacts and are git-ignored.

## 6. If you must change a cue

1. Edit `builders.<id>` in `src/audio/cues.lua`; keep every `noise`/`breath`
   layer seeded.
2. Run `luajit test/run.lua` — determinism and band checks will catch regressions.
3. Run `luajit tools/preview_sfx.lua --only <id>` and listen.
4. Bump `init.lua`'s `VERSION` if the shape of the cache changed (the asset
   cache keys off cue ids, not hashes; use the palette's *Rebuild Generated Sound
   Cache* command after changing a cue).
