# Return-By-oof

**Return by Death, for Roblox.** A modular Luau implementation of Subaru Natsuki's
ability from *Re:Zero − Starting Life in Another World* — the loop, the trauma,
the taboo, and the sound — structured like
[`chess-rblx`](https://github.com/TheStrongestOfTomorrow/chess-rblx) with an
automatic deterministic loadstring build.

Everything is **client-side**. There are no server scripts, no RemoteEvents, no
DataStores and no HttpService calls in the shipped code.

---

## Quick load (Roblox / executor)

<!-- LOADSTRING_START -->
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/TheStrongestOfTomorrow/Return-By-oof/main/dist/return-by-death.lua"))()
```
<!-- LOADSTRING_END -->

Press **Ctrl+K** for the command palette, **F2** to hide the HUD.

---

## The ability

| Rule | In the anime | In this build |
| :--- | :--- | :--- |
| **Return** | Death sends Subaru back to the last save point | `engine:die()` → scheduled rewind → checkpoint snapshot + clock restore |
| **Memory** | Only Subaru remembers | `src/loop/ledger.lua` keeps every death the world forgot |
| **Taboo** | Saying it out loud gets his heart crushed | `sdk.Say("return by death")` → `heart_crush` cue + a death |
| **The cost** | It destroys him a little every time | `will` drains per death, `trauma` stacks, breakdown at low will |
| **The body** | He wakes up where he left off | `src/loop/anchor.lua` moves your **real** `HumanoidRootPart` back |
| **The save point** | He never chooses where it is | `src/loop/autosave.lua` advances it on a timer, without asking |
| **The gasp** | The hand closes before the sentence ends | `src/state/chat.lua` censors your own chat, `I died and came back` → `I—` |
| **The grip** | Blur, tilt, the world dims | `src/ui/vfx.lua` — blur + colour correction + camera drift, all client-side |
| **The sound** | "Call of the Witch" | synthesised from code, see below |

A death is a *state machine*, not a `loadstring` refresh:

```
idle ──die()──► dying ──(hold ~2s)──► rewinding ──► respawned ──► idle
                  │                       │
                  │                       └─ restore checkpoint snapshot
                  ├─ ledger row (repeat detection)   clock rewind (iteration++)
                  ├─ will / trauma applied
                  └─ audio: death cue + Return by Death sting
```

---

## The sound (this is the part people get wrong)

In *Re:Zero* the cue that lands on Return by Death is
**"Call of the Witch" (魔女の呼び声, Majo no Yobigoe)** by Kenichiro Suehiro,
S1 OST track 15.

### The real recording ships with this repository

`re-zero-return-by-death (1).mp3` at the repo root is the actual cue
(2.717 s, 44.1 kHz stereo, MPEG-1 Layer III). It is not optional and it is not
a stand-in for the synthesised cue — it takes priority over it.

`getcustomasset` cannot read a URL, so on first run
`src/audio/fetch.lua` streams the file into
`return-by-death/audio/import/call_of_the_witch.mp3` and `sources.lua` picks it
up like any file you dropped in yourself. Resolution is
`override > your file > bundled recording > synth`. After the first run it is
cached and never re-downloaded.

Two things were measured from the file rather than guessed, and both are in
`src/audio/library.lua`:

| Measured | Value | What the code does |
| :--- | :--- | :--- |
| Leading silence | **0.849 s** before the first sample | seeks to `0.83 s` after `Loaded` fires |
| Peak / crest factor | ~0.17 peak, crest ~17 | makeup gain **2.6×** on the cue's bus |
| Content span | 0.850 s → 2.220 s (~1.37 s) | nothing; it is short, so nothing loops |

The fetch is restricted on purpose: **https only**, an allowlist of
`raw.githubusercontent.com` and the other GitHub hosts, audio extensions only,
no path traversal, a size cap, and the body is validated with magic bytes
before it is written. It never overwrites a file you supplied.

The remaining twelve cues — heartbeat, miasma, checkpoint, the UI ticks — are
still generated from code, because there is no recording of them to ship.
Their anatomy, and what this repository rebuilds:

| Element of the real cue | How it is rebuilt here |
| :--- | :--- |
| Piercing, distorted female "eeeee" wail | Two formant-filtered saw voices on **D5 + Eb5** — a **minor second** apart |
| Warmth stripped out, "cold metallic reverb" | Reverb send high-passed at **500 Hz** through a Schroeder network |
| Reverse-reverb crescendo into the hit | `Synth.reverseSwell()` — reversed tail faded in before the attack |
| Heart-squeeze sub thud | 62 Hz → 38 Hz tanh-saturated glide + squelch + chest thump |
| Extreme dynamic range (silence → wall) | Measured crest factor **5.4**, 0.00 RMS for 1.4 s then a 0.35 RMS hit |

**Why not just use a marketplace `rbxassetid`?** Because it does not work.
Roblox made all third-party audio longer than **6 seconds private on 2022-03-22**
([devforum announcement](https://devforum.roblox.com/t/action-needed-upcoming-changes-to-asset-privacy-for-audio/1701697)).
A hardcoded Re:Zero rip silently plays nothing in your experience.

So the soundtrack is **generated from code** and served the way `chess-rblx`
serves its piece PNGs:

```
Cues.build(id)         pure Luau synthesis  -> 16-bit PCM
        ↓
Synth.toWav(buf)       RIFF/WAVE bytes
        ↓
writefile(path, wav)   return-by-death/audio/<cue>.wav
        ↓
getcustomasset(path)   -> SoundId -> SoundService:PlayLocalSound()
```

No internet needed at runtime, nothing to upload, and it works offline. If you
*do* own an audio asset, you can override any cue:

```lua
config.audio.overrides = { return_by_death = "rbxassetid://YOUR_ID" }
```

Listen to the cues without Roblox:

```bash
luajit tools/preview_sfx.lua     # -> sfx/*.wav
```

| Cue | Length | Loop | What it is |
| :--- | ---: | :--- | :--- |
| `return_by_death` | 3.47 s | — | The sting: swell → minor-second wail + heart crush |
| `witch_presence` | 8.25 s | yes | Witch bed while the loop is live |
| `heart_crush` | 0.92 s | — | Taboo / hand on the heart |
| `checkpoint` | 2.20 s | — | Save point established |
| `time_rewind` | 1.30 s | — | Time dragging backwards |
| `death` | 1.85 s | — | Tritone stab + impact + light going out |
| `miasma` | 9.50 s | yes | 32 Hz drone ambience |
| `heartbeat` | 1.45 s | yes | Anxiety pulse |
| `loop_reset` | 1.40 s | — | Loop reset chime |
| `ui_tick` / `ui_confirm` / `ui_deny` | ≤0.24 s | — | Interface ticks |
| `return_sequence` | 3.97 s | — | Death → rewind → sting, as one transition |

---

## Bring your own audio (mp3, ogg, flac, m4a, wav)

Executors ship `getcustomasset()`, which accepts **any file that already exists
in your workspace** — not just WAV. So if you have the actual track, you use the
actual track. Nothing is uploaded and nothing is fetched; the file is read from
your disk.

**Drop it in and name it after the cue:**

```
return-by-death/audio/import/
├── call_of_the_witch.mp3     -> return_by_death
├── heart_crush.flac          -> heart_crush
├── death_sting.mp3           -> death
├── rewind.ogg                -> time_rewind
└── 1.mp3 … 13.mp3            -> cue table order
```

Names are matched case-, space- and punctuation-insensitively, with aliases per
cue (`call_of_the_witch`, `majonoyobigoe`, `rbd`, `return_by_death`, `sting`…).
Supported: **mp3, ogg, wav, flac, m4a, aac, opus, wma, mp4**.

**Or point at an absolute path:**

```lua
config.audio.files = {
    return_by_death = "C:/Users/you/Music/call_of_the_witch.mp3",
}
-- or an asset you own:
config.audio.overrides = { return_by_death = "rbxassetid://YOUR_ID" }
```

In-game: **Ctrl+K** → *Show Audio Sources*, *Rescan Import Folder*, *Preflight-Play
Every Audio Cue*, *Show Import Folder Path*.

### Resolution order

| Priority | Source | Notes |
| ---: | :--- | :--- |
| 1 | `config.audio.overrides[cue]` | an asset *you own*. Third-party ones are private since 2022. |
| 2 | file in `importDirs` / `config.audio.files` | your mp3/ogg/flac — read straight from disk |
| 3 | synthesised cue | always works, no internet, no upload |

### It verifies instead of assuming

A file can exist, sniff as a valid MP3, and still be rejected by Roblox (bad
codec, odd sample rate, truncated download). Extension is never trusted — magic
bytes are checked, sizes are checked, and WAV headers are checked against the
real file length. Then, at play time, the manager watches `Sound.Loaded` /
`TimeLength` and if the source never loads it **logs it, drops that source for
that cue, and replays the synthesised version** — you get our sound, never silence.

`audioFallback` is emitted on the event bus so your own code can react.

---

## Repository structure

```text
Return-By-oof/
├── init.lua                      # Bootstrap + embedding SDK (client-only)
├── src/
│   ├── audio/
│   │   ├── synth.lua             # Pure-Luau synth: oscillators, formants, reverb, WAV
│   │   ├── cues.lua              # The cue definitions (notes + DSP), incl. the sting
│   │   ├── library.lua          # The real recording: url, measured trim, gain
│   │   ├── fetch.lua            # https-only download into the import folder
│   │   ├── sources.lua           # Finds/validates YOUR mp3s (alias + magic bytes)
│   │   ├── assetcache.lua        # user file > override > synth -> SoundId
│   │   └── manager.lua           # SoundService playback, loops, engine bindings
│   ├── config/
│   │   ├── defaults.lua          # Every tunable, documented
│   │   ├── deaths.lua            # Death catalogue + free-text inference
│   │   └── theme.lua             # Colour ramps
│   ├── core/
│   │   ├── bit32.lua             # Portable bit ops (no Lua 5.3 syntax)
│   │   ├── json.lua              # Deterministic JSON (sorted keys)
│   │   ├── events.lua            # Synchronous emitter
│   │   ├── util.lua              # Helpers
│   │   └── class.lua             # Tiny OO
│   ├── loop/
│   │   ├── engine.lua            # The ability: die -> rewind -> respawn
│   │   ├── anchor.lua            # Moves your REAL character (Humanoid.Died)
│   │   ├── autosave.lua          # The save point advances on a timer
│   │   ├── clock.lua             # Rewindable world clock
│   │   ├── checkpoint.lua        # Save points + snapshots
│   │   ├── world.lua             # The client-side model that gets rewound
│   │   ├── trauma.lua            # Will + trauma meters, breakdown
│   │   └── ledger.lua            # Memory ledger, repeat detection, stats
│   ├── net/local.lua             # Same-device shared loop state (writefile)
│   ├── state/
│   │   ├── session.lua           # Owns engine + audio + vault + event bus
│   │   ├── taboo.lua             # Confession classifier + mid-sentence censor
│   │   ├── chat.lua              # TextChatService hook (your messages only)
│   │   └── ability.lua           # The rules: taboo, save point, limits
│   ├── storage/
│   │   ├── fs.lua                # Executor filesystem wrapper (memory fallback)
│   │   └── vault.lua             # settings.json + ledger.json persistence
│   ├── ui/
│   │   ├── app.lua               # Workbench mount + tick loop
│   │   ├── hud.lua               # Loop / will / trauma HUD
│   │   ├── palette.lua           # Ctrl+K fuzzy command palette
│   │   ├── vfx.lua               # Blur, colour correction, camera drift
│   │   └── widgets.lua           # Reusable GUI builders + death vignette
│   └── util/signal.lua           # Observable values for the UI
├── ui-lib/window.lua             # Draggable/resizable ScreenGui window
├── mods/
│   ├── registry.lua              # Runtime themes / presets / deaths
│   ├── themes.lua
│   └── presets.lua               # casual / canon / brutal / ghost
├── tools/
│   ├── bundle.lua                # Deterministic bundler -> dist/
│   ├── lint.lua                  # Luau portability + client-only + dot-call checks
│   └── preview_sfx.lua           # Render all cues to .wav
├── test/run.lua                  # 91-check headless suite
├── examples/
│   ├── embedding/host_script.lua
│   └── embedding/headless_bot.lua
├── docs/SOUND_DESIGN.md
└── dist/
    ├── return-by-death.lua       # Single-file build (loadstring-ready)
    └── return-by-death.manifest.json
```

---

## Build, test, lint

```bash
luajit tools/lint.lua            # portability + client-only rules
luajit test/run.lua              # 251 checks: synth, loop, anchor, taboo, autosave, vfx, bundle
luajit tools/bundle.lua          # -> dist/return-by-death.lua
luajit tools/bundle.lua --check  # verify dist/ is in sync (used by PR CI)
luajit tools/preview_sfx.lua     # listen to the soundtrack
luajit examples/embedding/headless_bot.lua
```

CI (`.github/workflows/build.yml`) lints, tests, bundles, re-tests the bundle and
pushes `dist/` + the README loadstring block on `main`.

---

## Embedding SDK

```lua
local sdk = loadstring(game:HttpGet(".../dist/return-by-death.lua"))({
    headless = false,
    place = "Roswaal Manor",
    config = { loop = { tabooEnabled = true }, audio = { masterVolume = 0.6 } },
})

sdk.Die("the cliff gave way", { kind = "fall" })  -- trigger a loop
sdk.Say("return by death")                        -- trip the taboo
sdk.Status()                                      -- iteration, will, trauma, place
sdk.SavePoint("Before the mansion")               -- new checkpoint
sdk.Memories(10)                                  -- what nobody else remembers
sdk.Stats()                                       -- per-type death counts
sdk.ExportLedger()                                -- canonical JSON
sdk.PlayCue("return_by_death")
sdk.SetTheme("witch_red"); sdk.SetPreset("canon")

-- The real character
sdk.ArmLive()                                     -- watch Humanoid.Died
sdk.CaptureAnchor(); sdk.RestoreAnchor()          -- read / move the body
sdk.SavePointAt(); sdk.SavePoints()               -- autosave positions
sdk.RollbackSave(1)                               -- escape a death loop

-- The taboo
sdk.CheckTaboo("I died and came back")            -- { triggered, confidence, censored }
sdk.ChatStats()                                   -- seen / blocked / armed

-- The grip
sdk.Warp({ blurSize = 24 }); sdk.Calm()

sdk.Unload()
```

Events: `sdk.engine.events:on("died" | "rewound" | "respawned" | "breakdown" |
"checkpointCreated" | "reset" | "autosave" | "deathLoop", fn)`, and on the
session bus: `"tabooHeard" | "tabooWarning" | "tabooDeath" | "chatArmed" |
"liveArmed"`.

---

## What this can and cannot do

**It can:** move your **real character** back to the save point on death
(`src/loop/anchor.lua`, listening to `Humanoid.Died`), advance that save point on
its own, rewind a client-side model (vitals, entities, flags, the clock), track
every death across sessions, detect repeat deaths, rescue you from a death loop
by stepping the save point back, blur and tilt the screen while you are dead,
censor your own chat when you try to explain, drive audio and UI, persist a
ledger, and run with no server at all.

**It cannot:** undo server-replicated state, guarantee the position sticks
(a client cannot outvote the server — most games allow it, some correct it),
affect other players, or hurt anyone. Your chat is censored *in your own client
only*, and only for what **you** type: the curse is yours, and nobody else's
messages are touched. Nothing is ever sent to a server. `sdk.ability.limits()`
says so in-game.

### Compared with the popular "Return By Death" scripts

The well-known free versions (`ScriptBlox`, `Rscripts`) are a single CFrame and
a button: save your position, `LoadCharacter()`, put you back. That is the core
mechanic, and it is the reason this build now does it too — an earlier version
of this project simulated the loop beautifully and moved nothing, which is a
worse failure than a small script that only moves you.

What is added here on top of the teleport: the save point advances by itself,
three rapid deaths step it back so you can escape a loop, the screen warps
while you are dead, the death is remembered across sessions with a will and
trauma model, chat confession is intercepted and cut mid-sentence, and there is
an actual sound. What is *not* claimed: those scripts are battle-tested on live
executors with tens of thousands of users, and this one has only ever run under
a stubbed Roblox environment in CI. Treat the anchoring as the same trick they
use, and the rest as the part they do not attempt.

Audio is generated, not sampled — "Call of the Witch" is a copyrighted work by
Kenichiro Suehiro; this is an *evocation* built from the documented structure of
the cue (minor-second cluster, reverse reverb, sub thud), not a recording.

---

## License

MIT — see [LICENSE](LICENSE).
