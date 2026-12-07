# AGENT.md — Return-By-oof handoff & engineering guide

Architecture, invariants, and build/test procedure for **Return-by-Death**, a
client-side Luau implementation of Subaru Natsuki's ability from *Re:Zero*. Kept
in the same shape as `chess-rblx/AGENT.md` so an incoming agent needs no
guesswork.

> CI ignores `README.md`, `LICENSE`, `AGENT.md` for rebuild triggers; doc edits
> never cause bundle churn.

---

## 1. What this is

A modular Luau project that implements a **loop** ability: on death, the client
returns to the last save point, keeps the memory of everything that happened,
and pays for it. It is *not* a chess engine and has no server component.

Three things are unusual and must be preserved:

1. **Twelve of the thirteen cues are synthesised** (`src/audio/synth.lua` +
   `src/audio/cues.lua`). Named audio *asset IDs* for Re:Zero were privatised by
   Roblox on 2022-03-22 (all third-party audio > 6 s), which is why nothing here
   references an `rbxassetid://` for music. The build generates PCM, writes a
   WAV, and resolves it through `getcustomasset` — the same pipeline
   `chess-rblx` uses for piece PNGs. The thirteenth cue is the real recording;
   see rule 2.
2. **The Return by Death cue is the real recording, and it takes priority.**
   `re-zero-return-by-death (1).mp3` is committed at the repo root.
   `getcustomasset` cannot read a URL, so `src/audio/fetch.lua` streams it into
   `<workspace>/return-by-death/audio/import/call_of_the_witch.mp3` on first
   run and `sources.lua` resolves it as a user file. Resolution order is
   `override > user file > bundled recording > synth`. Do not "simplify" this by
   dropping the recording in favour of the synthesised cue, and do not loosen
   the fetch policy (https only, host allowlist, audio extensions only, no
   traversal, size cap, magic-byte check before write, never overwrite a file
   the user supplied).

3. **The soundtrack can be the user's own file.** `src/audio/sources.lua` scans
   the workspace import folder and validates real audio (magic bytes, size, WAV
   header) before `getcustomasset` is pointed at it. Resolution order is
   `override > user file > synth`, and playback is verified at runtime with an
   automatic fall back to the synthesised cue. Do not remove the fallback: it is
   the only thing guaranteed to work with no internet and no upload.
4. **The loop is a state machine with a rewindable clock**
   (`src/loop/engine.lua`), not a reload. A checkpoint is a verbatim snapshot of
   the client world model.
5. **The loop moves the real character.** `src/loop/anchor.lua` listens to
   `Humanoid.Died`, captures `HumanoidRootPart.CFrame` at the moment of death,
   and restores it on rewind with a +0.5 stud nudge and a health refill. This is
   the one thing the popular free scripts get right and a pure simulation does
   not: an ability that never moves you is not the ability. It is client-side
   and best-effort (a server can correct the position); say so, never claim
   otherwise.
6. **The save point advances on its own.** `src/loop/autosave.lua` appends a
   position every interval, refuses to save when you have not moved (`minMove`),
   and caps history. Canon: Subaru does not choose his save point. Three rapid
   deaths roll it back one slot (`Engine:noteRapidDeath`) — that is the escape
   from a death loop, and it must keep working.
7. **The taboo is a classifier, not a keyword grep.** `src/state/taboo.lua`
   scores death vocabulary + revival vocabulary + word distance, plus repeat
   phrasing ("I keep dying") and the ability's name. Confidence tiers drive the
   reaction duration. `src/state/chat.lua` hooks
   `TextChatService.OnIncomingMessage` and censors **your own** messages only —
   never other players', never on the server. `censor()` must return innocent
   text byte-for-byte; there is a test for it.
8. **Client-only.** No `RemoteEvent`, no DataStore, no server script. The one
   outbound HTTP call is `game:HttpGet` for the bundled recording in rule 2, run
   by the client and restricted to an https allowlist; the game's `HttpService`
   is never touched, nothing about the player is sent anywhere, and there is no
   telemetry. State is
   the executor filesystem or memory.

---

## 2. Repository map

| Path | Role |
| :--- | :--- |
| `init.lua` | Bootstrap + embedding SDK. Must declare `local VERSION = "..."`. Auto-boots under the bundle / Roblox, returns a table otherwise. |
| `src/core/bit32.lua` | 32-bit ops. Prefers native `bit32`, falls back to float math. **The only sanctioned way to do bitwise work.** |
| `src/core/json.lua` | Deterministic JSON (sorted keys) so hashing a checkpoint is stable. |
| `src/core/events.lua` | Synchronous emitter; handlers are `pcall`ed. |
| `src/core/util.lua` | `clamp`, `copy`, `formatDuration`, `serialize`, `throttle`. |
| `src/core/class.lua` | Tiny OO (single inheritance, mixins). |
| `src/audio/synth.lua` | PCM synth: polyBLEP oscillators, parallel formant biquads, one-pole LP, envelope, delay, Schroeder reverb, reverse swell, soft clip, 16-bit PCM + WAV, `loopify`, `chunk`. |
| `src/audio/cues.lua` | The cue definitions. `return_by_death` is the signature sting. Every layer is notes + DSP. |
| `src/audio/library.lua` | The real cue: URL, measured `startAt` (0.83 s), makeup gain (2.6×). |
| `src/audio/fetch.lua` | Streams the recording into the import folder. https only, host allowlist, magic-byte check, never overwrites a user file. |
| `src/audio/sources.lua` | Finds user-supplied audio: alias matching, container sniffing (mp3/ogg/wav/flac/m4a), truncation + WAV header validation, numbered fallbacks. |
| `src/audio/assetcache.lua` | Resolution chain `override > user file > synth`; writes synthesised WAVs, points `getcustomasset` at user files verbatim. |
| `src/audio/manager.lua` | `SoundService` playback (`PlayLocalSound`), loop beds, engine event bindings, mute/volume. |
| `src/loop/engine.lua` | The ability: `die` → hold → `rewind` → `respawned`. Owns clock, ledger, trauma, checkpoints, world, signals, timers. |
| `src/loop/anchor.lua` | Real-character tie-in: `Humanoid.Died` → capture CFrame → restore on rewind. |
| `src/loop/autosave.lua` | The self-advancing save point: interval, `minMove` guard, bounded history, `rollback`. |
| `src/loop/clock.lua` | Rewindable world clock; `rewind()` snaps time back and bumps the iteration. |
| `src/loop/checkpoint.lua` | Save-point slots with JSON snapshots + FNV hash, capped at `maxSlots`. |
| `src/loop/world.lua` | Client model that is restored: vitals, entities, flags, place. |
| `src/loop/trauma.lua` | `will` + `trauma`, per-death cost scaling with iteration depth, breakdown, ghost deaths, recovery. |
| `src/loop/ledger.lua` | Append-only death memory, repeat-death signatures, stats, JSON round-trip. |
| `src/config/defaults.lua` | Every tunable number. |
| `src/config/deaths.lua` | Death catalogue + `infer(text)` from free text/state. |
| `src/config/theme.lua` | Colour ramps. |
| `src/state/session.lua` | Owns engine + audio + vault + shared bus; forwards engine events. |
| `src/state/taboo.lua` | Confession classifier (death + revival + distance + repetition) and mid-sentence `censor`. |
| `src/state/chat.lua` | `TextChatService.OnIncomingMessage` hook; censors your own messages only. |
| `src/state/ability.lua` | The *rules*: taboo detection, save point, limits. |
| `src/storage/fs.lua` | Executor FS wrapper, memory fallback, `lua_io` for tests. |
| `src/storage/vault.lua` | `settings.json` + XOR-obfuscated `ledger.json`. Accepts engine *or* ledger. |
| `src/net/local.lua` | Same-device shared loop state over `writefile` (no server). |
| `src/util/signal.lua` | Observable values + `computed`. |
| `src/ui/app.lua` | Mounts window/HUD/vignette/palette, owns the tick loop. |
| `src/ui/hud.lua` | Loop / will / trauma HUD + console mirror. |
| `src/ui/palette.lua` | Ctrl+K fuzzy palette (works headless too). |
| `src/ui/vfx.lua` | The Witch's grip: BlurEffect + ColorCorrectionEffect + camera drift, all restored on `calm`/`reset`. |
| `src/ui/widgets.lua` | GUI builders; return plain tables when `Instance` is absent. |
| `ui-lib/window.lua` | Draggable/resizable ScreenGui window. |
| `mods/*` | Runtime registry: themes, presets (`casual`, `canon`, `brutal`, `ghost`). |
| `tools/bundle.lua` | Deterministic bundler → `dist/return-by-death.lua` + manifest. |
| `tools/lint.lua` | Portability + client-only + dot-call checks. Must stay exit-code honest. |
| `tools/preview_sfx.lua` | Renders every cue to `sfx/*.wav` for listening. |
| `test/run.lua` | 91 checks: primitives, synth determinism, WAV header, banalysis, engine, trauma, persistence, palette, SDK, bundle. |

---

## 3. Invariants (do not break)

### 3.1 Portability — this is the one that bites
- **Never** use Lua 5.3+ operators `&`, `|`, `~`, `<<`, `>>` — Luau rejects them
  at parse time, LuaJIT/Lua 5.1 have no syntax for them. Use `src/core/bit32`.
- **Never** use `goto`/`::labels::` — invalid on LuaJIT 2.0 (CI's runtime).
- **Never** assume `math.tanh`, `table.unpack`, `table.getn`, `unpack`,
  `setfenv` exist. `synth.lua` ships a `tanh` fallback for exactly this reason.
- `stripCode`/`goto` checks in `tools/lint.lua` enforce the first two.

### 3.2 Method calls
Every method is `function X:name(...)` and **must be called with a colon**
(`self:name()`). A dot call silently passes nothing as `self` and produces an
"attempt to index a nil value" hundreds of lines later. `tools/lint.lua` flags
any `self.foo()` where `foo` is defined anywhere as a method. The vault's
`saveLedger`/`loadLedger` additionally tolerate being called either way — prefer
the colon form.

### 3.3 Audio
- **Resolution order is fixed:** `config.audio.overrides[cue]` →
  user file (`importDirs` scan, then `config.audio.files` hints) → synthesised
  cue. `AssetCache.resolve()` is the single place that decides.
- **Never delete the user's import folder.** `loader.clear()` wipes generated
  `.wav`/`.json` only.
- **Never trust a file extension.** `Sources.sniff()` checks magic bytes;
  `Sources.validate()` also rejects truncated files and WAVs whose header
  overruns the real length. All of these fail at play time in Roblox with no
  error, which is why validation is upstream.
- **Playback is verified.** `manager.play()` watches `Sound.Loaded`/`TimeLength`
  and calls `cache.invalidate(cue)` + replays the synthesised source, emitting
  `audioFallback`. Keep that path working; it is why a bad mp3 degrades instead
  of silencing the sting.
- **No `rbxassetid://` literals** in the engine. `tools/lint.lua` warns on them.
  Overrides live in `config.audio.overrides` (empty by default).
- Rendering must stay **deterministic**: every noise source uses a per-layer
  seeded PRNG (`Synth.Rng`, LCG `state*1664525+1013904223 mod 2^32`), never the
  global RNG. `test/run.lua` asserts byte-identical re-renders.
- Cues must be **finite, in [-1, 1], and non-silent**. The test suite checks all
  of them; a cue that renders silence is a failure, not a warning.
- The sting must retain the two measured properties: energy in **500–1300 Hz**
  (the minor-second wail) and mostly sub-bass in `heart_crush` (low/high ratio
  > 0.55).
- Asset resolution order is **cache → synth → (override)**. Never re-synthesise a
  warm cache; `forceRefresh` exists for deliberate rebuilds.

### 3.4 Loop determinism
- `rewound` and `respawned` fire **immediately** on rewind; only the state
  hand-back (`respawned → idle`) is deferred via `Engine:schedule`. Do not move
  event emission into timers — the test suite asserts ordering.
- `Engine:rewind()` requires state `dying` or `idle`. Timers are named
  (`rewind-<n>`, `respawn-<n>`) so they can be cleared.
- A checkpoint is a **copy**, never a reference. `Checkpoint:restore()` deep
  copies `Util.copy`.

### 3.5 Adding a module

Bundle IDs are explicit in `tools/bundle.lua` under `REQUIRED_MODULES` (sorted).
A module that is not listed there is not in `dist/`, and the build will still
pass — so add it in the same commit. `test/run.lua` sections 10–13 show the
pattern for testing Roblox-touching code: build a tiny fake client (signals,
`CFrame`/`Vector3` with arithmetic metamethods, `Instance.new`) inside the test
block and clear the globals afterwards.

### 3.6 Client-only
- Forbidden service names in `src/`: `ServerStorage`, `ServerScriptService`,
  `DataStoreService`, `MessagingService`, `MemoryStoreService`,
  `ChangeHistoryService`. `tools/lint.lua` fails the build on any of them.
- Any `game:GetService` call must be inside `pcall`, and every UI module must
  load with no Roblox globals present (that is how the tests run).

---

## 4. Build & test

```bash
luajit tools/lint.lua            # must print "lint: clean"
luajit test/run.lua             # must print "0 failed"
luajit tools/bundle.lua         # writes dist/
luajit tools/bundle.lua --check # CI gate for PRs
```

`tools/bundle.lua` refuses to build if a `REQUIRED_MODULES` id is missing, if
any source fails to parse, or if the assembled bundle fails to compile. Output is
sorted by module id and contains no timestamps — two runs on two machines are
byte-identical.

**Adding a module:** drop it under `src/`, `mods/` or `ui-lib/`, use
`require("src.thing")`, end with `return M`, and add it to `REQUIRED_MODULES` in
`tools/bundle.lua`. Then rebuild.

---

## 5. Extending

**A new death type** — add to `src/config/deaths.lua` (`id`, `label`,
`severity`, `cue`, `hold`, `descriptor`, `tags`). `infer()` picks it up if you
add keywords. A mod can do this at runtime with
`Mods.registerDeath({...})`.

**A new sound** — add a builder to `builders` in `src/audio/cues.lua`, add it to
`M.CUES` and `M.INFO`, then `luajit tools/preview_sfx.lua --only your_id` to
listen. Keep layers deterministic (pass a `seed`). If users should be able to
supply their own file for it, add aliases in `src/audio/sources.lua`'s
`M.ALIASES` — the file is then matched by name automatically.

**A new theme / preset** — `mods/themes.lua`, `mods/presets.lua`. The palette
lists them automatically.

**A new command** — `addCommand` in `src/ui/app.lua`'s `rebuildCommands`. Give it
`id`, `label`, `category`, `keywords`, `run`.

---

## 6. Known limits (by design, stated in-game via `ability.limits()`)

- Cannot undo server-replicated state. It *can* move your own character, but the
  server may correct it; `LoadCharacter()` is executor-dependent, so it is off
  by default (`config.anchor.forceRespawn`).
- Cannot affect other players; `src/net/local.lua` only shares state on one device.
- Chat censorship is presentation only, and only in your own client. It never
  alters what the server receives.
- The audio is an evocation of Suehiro's cue, not a recording.

---

## 7. Git / branch policy

Work on the single Arena branch. `dist/` is committed (it is the deliverable the
loadstring fetches); `sfx/*.wav`, `*.cache`, and `tmp/` are ignored.
