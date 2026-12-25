# AGENTS.md — Elemental Arena

Small 3D action game for phones. One hero, one arena, waves of 3 enemy types, then one boss with 3 phases.
Read this file first in every session. It has the engine facts, commands and rules you must not break.

## Engine and renderer

- Engine: **Godot 4.8-stable** (GDScript only, no C#).
- Renderer: **GL Compatibility** (GLES3 / WebGL2). `rendering/renderer/rendering_method` and
  `rendering_method.mobile` are both `gl_compatibility`. Forward+ is OFF on purpose.
- Main scene: `scenes/main.tscn` (root `Node3D` + `scripts/game.gd`). The whole game is built in code
  at runtime: meshes, materials, lights, enemies, boss and the HUD are created by scripts.
  There are no imported art, model, texture or sound files.
- Input actions (`move_up/down/left/right`, `attack`, `dodge`, `skill`, `burst`, `sprint`, `pause`,
  `restart`, `toggle_fps`, `toggle_quality`) are registered at runtime by `scripts/input_setup.gd`.
  Do not add an `[input]` section to `project.godot`.
- Display: 1280x720 base, stretch `canvas_items` / `expand`, landscape (handheld orientation 0),
  touch emulation from mouse OFF. Touch and mouse both work on the HUD buttons and the left stick.

## Folder layout

```
project.godot            Godot project (GL Compatibility, landscape, 1280x720)
export_presets.cfg       Preset 0 = Web (release), Preset 1 = Android debug (com.nur.elementalarena)
scenes/main.tscn         Only scene: Node3D with scripts/game.gd attached
scripts/
  game.gd                Main loop, state machine (TITLE/PLAYING/PAUSED/WIN/LOSE), waves, combat
                         resolution (hits, elemental reactions, splash, chain lightning), camera,
                         quality switch, stats, win/lose. RNG_SEED = 20261225 (deterministic test).
  hero.gd                Hero state machine (IDLE/ATTACK/DODGE/SKILL/BURST/DEAD), 4-hit combo,
                         dodge roll with i-frames, stamina, skill cooldown, burst charge.
  enemy.gd               3 enemy kinds (SLIME/WISP/IMP) with SPAWN/CHASE/TELEGRAPH/ATTACK/RECOVER.
  boss.gd                Boss: 3 phases, shield + weak core, close and ranged moves, move queue.
  fx.gd                  FxPool: pooled telegraph circles/rects, pulses, projectiles, damage numbers.
  hud.gd                 One custom-drawn Control: HP, stamina, skill cd, burst meter, wave counter,
                         boss bar, damage numbers host, touch stick + 4 buttons, pause/restart menus,
                         FPS counter toggle, quality switch.
  arena_art.gd           Shared toon materials (one per element), shared meshes, pixel element icons,
                         arena geometry, builder helpers.
  elements.gd            Element ids (1 FIRE, 2 WATER, 3 ICE, 4 LIGHTNING) and reaction ids.
  input_setup.gd         Runtime InputMap registration + key labels.
shaders/
  toon.gdshader          Cel shader for all objects (base_color + per-instance `flash` uniform)
  danger_circle.gdshader, danger_rect.gdshader, pulse.gdshader   Ground telegraph / pulse FX
site/worker.mjs          Static asset worker for the published web build (serves build/site)
freebuff-site.json       Sites deploy manifest (entrypoint `worker`, assetsDirectory build/site)
tools/build_site.sh      Copies build/web -> build/site with index.wasm gzipped (Sites 25 MiB limit)
tests/test_full_run.gd   Automated full-run bot test (normal controls, waves + boss, restart, pause)
skills/                  Copied third-party skill guides (see "Skills" below)
build/                   Export output, NOT committed (.gitignore)
```

## Commands

Godot is not on PATH in the cloud VM. Download Godot 4.8-stable and its export templates, then:

```bash
G=/path/to/Godot_v4.8-stable_linux.x86_64      # in the Freebuff VM: /tmp/dl/Godot_v4.8-stable_linux.x86_64
```

**Run the game** (needs a display; the VM is headless, use the web build or a desktop machine):

```bash
$G --path .
```

**Automated full-run test** (headless, deterministic, about 2 minutes):

```bash
$G --headless --path . --fixed-fps 60 --script tests/test_full_run.gd
```

- Exit code 0 and the line `TEST: result=PASS` mean success. Any `ASSERT FAIL` line is a failure.
- `EA_LOW=1` runs the same test through the LOW quality path (shadows off, cap 10, smaller waves).
- `EA_DEBUG=1` prints `DBG` lines for combat details.
- The test drives the real input actions (`Input.action_press/release`) and asserts: title, start,
  movement, sprint stamina, dodge i-frames + cost, skill cast/cooldown/cycle, 4-hit combo, all 6
  reactions, freeze stun, burst, enemy types, telegraphs, waves, boss shield/core/3 phases, enemy
  cap, hero survives, rank, restart (R), pause/resume with frozen timer, win.
- It never makes the game easier: it only presses the normal controls with a simple bot.

**Web export** (release, single-threaded, no COOP/COEP headers needed):

```bash
$G --headless --path . --export-release "Web" build/web/index.html
```

**Publish the web build to Freebuff Sites** (site "Elemental Arena", assets must be <= 25 MiB):

```bash
bash tools/build_site.sh        # build/web -> build/site, index.wasm -> index.wasm.gz (9.5 MB)
```

then deploy with the Sites tool using `freebuff-site.json` (environment `preview`) and publish that
environment. `site/worker.mjs` answers `/index.wasm` by streaming `index.wasm.gz` through
`DecompressionStream` with `Content-Type: application/wasm`. Live URL:
https://elemental-arena-u2pr2y-preview.freebuff.site/

**Android debug APK** (package `com.nur.elementalarena`, landscape, arm64-v8a, no Gradle build):

```bash
$G --headless --path . --export-debug "Android" build/android/elemental-arena-debug.apk
```

It needs, outside the project:

1. JDK 17 (`export/android/java_sdk_path` in Godot editor settings, or `JAVA_HOME`).
2. Android SDK (`export/android/android_sdk_path`, or `ANDROID_HOME`) with
   `platform-tools`, `platforms;android-36`, `build-tools;36.1.0` (Godot 4.8 checks for 36.1.0).
   Get the SDK from `https://dl.google.com/android/repository/commandlinetools-linux-*_latest.zip`.
3. A debug keystore: `keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android
   -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999
   -deststoretype pkcs12`, then set `export/android/debug_keystore`,
   `.../debug_keystore_user` (`androiddebugkey`) and `.../debug_keystore_pass` (`android`).

Editor settings live in `~/.config/godot/editor_settings-4.8.tres`. Verify the APK with
`apksigner verify --print-certs` and `aapt2 dump badging` (expect `package: name='com.nur.elementalarena'`,
`native-code: 'arm64-v8a'`, `screenOrientation=0`).

## Gameplay tuning (keep these consistent with tests and HUD)

Elements: `1 FIRE, 2 WATER, 3 ICE, 4 LIGHTNING`. Reactions (ids 1..6): `MELT, VAPORIZE, FREEZE,
OVERLOAD, SUPERCONDUCT, SHOCK`.

| Reaction | Trigger | Effect |
|---|---|---|
| Melt | Fire on Ice = 2.0x, Ice on Fire = 1.5x | damage multiplier |
| Vaporize | Water on Fire = 2.0x, Fire on Water = 1.5x | damage multiplier |
| Freeze | Ice on Water, or Water on Ice | 1.0x + stun 2.6 s (boss 1.4 s) |
| Overload | Fire on Lightning, or Lightning on Fire | 2.5x + small AoE |
| Superconduct | Ice on Lightning, or Lightning on Ice | 1.5x + defence down 1.3x for 5 s + small AoE |
| Shock | Water on Lightning, or Lightning on Water | 1.2x + chain to 2 enemies at 0.6x |

- The hero's skill cycles Fire -> Water -> Ice -> Lightning on every use; the burst uses the current
  skill element. Skill cooldown 4.0 s; burst charges by landing hits; dodge costs 22 stamina.
- Enemies have an innate element that is always applied: water slime (WATER), ice wisp (ICE),
  lightning imp (LIGHTNING). The boss has no innate element.
- Hero: MAX_HP 120, combo damage [11, 11, 15, 28], skill 24, burst 56 in radius 8, dodge 22 stamina.
- Boss: MAX_HP 1400, phases at 66% and 33%, shield up except while EXPOSED after 2 attacks, core
  open for 5.2 s in phase 2 / 4.2 s in phase 3. Freeze interrupts a cast via `_after_attack(0.6)`.
- Quality HIGH: shadows on, enemy cap 30, wave counts [6, 9, 12]. LOW: shadows off, cap 10, waves
  [4, 6, 8]. Default is HIGH, except on `OS.has_feature("mobile")` (LOW).
- Hitstop: `Engine.time_scale = 0.05` counted with unscaled dt; keep it test-friendly.

## Performance rules (top priority, from the spec + skills/)

1. GL Compatibility only. No Forward+, no SSAO/SSR/glow/DOF, no post-processing, no MSAA.
2. One shared material per element (4 `elem_mats` in `arena_art.gd`) and a small set of shared toon
   materials for everything else. Never create materials per instance or per frame.
3. One directional shadow light at most, and only in HIGH quality. LOW turns `shadow_enabled` off.
4. Low polygon counts: shared primitive meshes (`SphereMesh`, `CapsuleMesh`, `BoxMesh`, `CylinderMesh`,
   `SphereMesh` with radial_segments = 4 for the diamond icon holder). No `OctahedronMesh` (it does
   not exist).
5. Hard cap 30 enemies alive at once in HIGH, 10 in LOW. Waves queue spawns behind the cap.
6. No per-frame allocations in `_process`: reuse pooled FX (`fx.gd`), keep arrays preallocated in
   `_ready`, use cached `Color`/`Vector3` constants.
7. Tile the world with few draw calls: arena pieces share `ground_mat`, `ground_ring_mat`, `pillar_mat`.
8. FPS counter is toggled by F1 / the FPS button and samples once per 0.25 s (no per-frame string
   building). Target 60 fps on a mid phone, never below 30.

## Skills

Third-party guides copied into `skills/` (kept in the project folder so later sessions can read
them; they are not loaded by the game and are excluded from exports):

- `skills/laurentvv-godot-skill-quality/`: godot-render-performance, godot-lighting-environment,
  godot-ai-code-perf, godot-lights-camera-post
- `skills/EL4CTEO-godot-skills/`: godot-3d, godot-game-feel, godot-animation, godot-performance,
  godot-shaders-vfx
- `skills/cnqdztp-godot-skills/`: godot-automatic-qa, godot-android-export, godot-mobile-web
- `skills/jnbno1163-LG-token-saver/`

Sources: github.com/laurentvv/godot-skill-quality, github.com/EL4CTEO/godot-skills,
github.com/cnqdztp/godot-skills, github.com/jnbno1163/LG-token-saver.

## Scope limits

One arena (radius 18), one hero, one boss (3 waves + boss). No open world, party swapping, gacha,
story, co-op, save system, or sound files. Do not add these unless the owner asks.
