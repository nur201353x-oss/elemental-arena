# AGENTS.md — Aeloria: Fourfold Tides

Open world elemental action game for Android (Genshin-style look, one hero, four elements).
Read this file first in every session. It has the engine facts, commands and rules you must not break.
Source of truth: the master script `aeloria-master-script.md` (Books 1 to 7). When two lines disagree, Book 3 names win.

## Current milestone

**M1 is done** (see `docs/TODO.md` for the ticked checklist and M2 to M6 next steps).
The repo and folder are still named `elemental-arena`; the game title is **Aeloria: Fourfold Tides**.

## Engine and renderer

- Engine: **Godot 4.8-stable** (GDScript only, no C#). Pin: `4.8.stable.official.6b1d9928d`.
- Renderer: **GL Compatibility** (GLES3). `rendering/renderer/rendering_method` and
  `rendering_method.mobile` are both `gl_compatibility`. Forward+ and Mobile are NOT allowed.
- Physics: **Jolt Physics** (`physics/3d/physics_engine="Jolt Physics"`), 60 ticks.
- Main scene: `scenes/main.tscn` (root `Node` + `scripts/main.gd`). The whole game is built in code
  at runtime (world, hero, camera, streamer, UI). One imported asset: the font.
- Display: 1280x720 base, stretch `canvas_items` / `expand`, landscape (orientation 0), vsync on.
- 3D scale 1.0. MSAA 2x only in High quality (off in Low/Medium). TAA off. Shadow atlas 1024 Low,
  2048 High. One directional shadow light only.
- Collision layers (named in `project.godot`): 1 world, 2 hero, 3 enemy, 4 hitbox, 5 pickup,
  6 trigger, 7 projectile.

## Folder layout (Book 2 part 23)

```
project.godot            Godot project (GL Compatibility, Jolt, landscape, 1280x720)
export_presets.cfg       Preset 0 = Web (release), Preset 1 = Android debug (com.nur.elementalarena)
scenes/main.tscn         Only scene: Node with scripts/main.gd
scripts/
  main.gd                Flow (title / playing / paused), world + hero + camera + streamer + UI wiring,
                         input keys, autosave, debug hooks, invariant checks
  core/log.gd            Autoload Log: info/warn/error, rotating user://logs/aeloria.log, crash files
  core/save.gd           Autoload Save: user://aeloria_save.json (+ .bak), version check, unknown keys dropped
  core/settings.gd       Autoload Settings: Graphics/Controls/Audio/Game values, quality presets, apply + save
  core/game_state.gd     Autoload GameState: zone, quest stage, Lumen, level, element, HP/stamina/burst, flags
  core/debug_tools.gd    Autoload DebugTools: overlay (F3 / 3 fingers 1 s), text commands, invariants, bug report
  core/input_setup.gd    Runtime InputMap registration (WASD, Space, Shift, Q, J, K, L, Tab, M, Esc/P, F1-F3)
  data/elements.gd       class_name Elements: FIRE 1, WATER 2, ICE 3, LIGHTNING 4 + colours
  data/data_tables.gd    Zones, landmarks, enemies, bosses, quests, quest stages, items, recipes + validate()
  world/world.gd         class_name World: sun, procedural sky, AgX, depth fog, glow, zone palettes (Book 3)
  world/art.gd           class_name Art: shared toon materials, outline pass, ground/tree/rock/grass meshes
  world/chunk_streamer.gd class_name ChunkStreamer: 64 m chunks, 16 x 16, worker threads, LOD, MultiMesh
  hero/hero.gd           class_name Hero: CharacterBody3D controller (walk, sprint, jump, glide, dodge, stamina)
  hero/hero_model.gd     class_name HeroModel: first-pass Aelin model (toon + outline + rim), cloth anchors
  hero/spring_chain.gd   class_name SpringChain: Verlet spring-bone chain (scarf 6, coat tails 4 + 4)
  camera/camera_rig.gd   class_name CameraRig: spring arm 5.5 m, height 2.0, FOV 60, pitch -25..45, orbit (title)
  ui/ui_theme.gd         class_name UiTheme: one style (dark blue rounded panels, cream text, accents, font)
  ui/ui_root.gd          class_name UiRoot: post pass, HUD layer, menu layer, screen flow
  ui/hud.gd              class_name Hud: custom-drawn HUD (bars, minimap, stick, buttons, quest line)
  ui/main_menu.gd        class_name MainMenu: New Adventure, Continue, Settings, Credits, Quit
  ui/pause_menu.gd       class_name PauseMenu: Resume, Map, Quests, Character, Inventory, Settings, Main Menu, Quit
  ui/settings_menu.gd    class_name SettingsMenu: tabs Graphics / Controls / Audio / Game, applies + saves at once
  ui/full_map.gd         class_name FullMap: region map, fog, zones, waypoint, zoom, pan, close button (X)
  ui/info_panel.gd       class_name InfoPanel: Quests, Character, Inventory, Credits panels
shaders/
  toon.gdshader          Two-tone cel shader: sharp edge, cool shadow tint, rim light, flash, ground pattern
  outline.gdshader       Inverted-hull outline (dark line, ~2 px on hero/props)
  grass.gdshader         Grass wind: roots planted, tips bend (vertex colour weight), gusts
  post.gdshader          One screen pass: brightness, saturation, contrast, light vignette, fine grain
assets/fonts/            Varela Round (SIL OFL, see OFL.txt) — the only imported asset
assets/{models,textures,animations,audio,packs,LUT}/   empty in M1; CC0 packs land in M2/M3
tests/test_m1.tscn/.gd   Headless bot suite (166 checks): boot, menus, HUD/map, movement, quality, streaming
                         walk, pause/settings, debug commands, invariants, continue, boot smoke
docs/TODO.md             Milestone checklist (Book 5 part 7). Tick items as they land.
BUGS.md                  Bug log (id, steps, expected, actual, status, fix commit)
skills/                  Third-party skill copies (ignored by Godot via skills/.gdignore; excluded from exports)
build/                   Export output, NOT committed (.gitignore). build/android = dated APKs
```

## Commands

Godot is not on PATH in the cloud VM. Download Godot 4.8-stable and its export templates once:

```bash
G=/tmp/dl/Godot_v4.8-stable_linux.x86_64
# templates live in ~/.local/share/godot/export_templates/4.8.stable/
```

**Import first** (font, class cache) after a fresh clone or restore:

```bash
$G --headless --path . --import
```

**Run the game** (needs a display; the VM is headless, use the web build or a phone):

```bash
$G --path .
```

**Headless bot suite (M1)** — about 1 minute, exit 0 and `TEST: result=PASS` mean success:

```bash
$G --headless --path . --fixed-fps 60 res://tests/test_m1.tscn
```

- Any `ASSERT FAIL` line fails the build. `TEST M1:` lines print frames, checks, worst frame ms.
- `EA_NO_THREADS=1` runs the streamer on the main-thread path (same as the web build).
- The suite asserts: boot (no errors/warnings, settings, names), main menu and all buttons, HUD buttons,
  minimap tap opens the map, map zoom, close button and tap-outside close, stick and keyboard movement,
  walk 5.5 / sprint 8.5 m/s, stamina, jump apex, glide, dodge i-frames and cost, fall guard, quality
  Low/Medium/High (shadow, MSAA, radii, grass, saved to file), 300 m walk across chunk borders with no
  frame over 33 ms, no missing collision, LOD correctness, unload behind, pause (time and hero frozen),
  settings tabs and save, map/quests/character/inventory panels, every debug command, invariant checks,
  crash file, Continue restores position, and 5 random-settings restarts under 8 s.

**Web export** (release, single-threaded; the streamer falls back to main-thread builds on web):

```bash
$G --headless --path . --export-release "Web" build/web/index.html
bash tools/build_site.sh     # build/web -> build/site, index.wasm -> index.wasm.gz (9.5 MB, Sites limit 25 MiB)
```

Deploy with the Sites tool using `freebuff-site.json` (environment `preview`, fresh `requestId`), then
publish the preview environment. Live URL: https://elemental-arena-u2pr2y-preview.freebuff.site/

**Android debug APK** (package `com.nur.elementalarena`, landscape, arm64-v8a, label Aeloria: Fourfold Tides):

```bash
export JAVA_HOME=/tmp/android/jdk17
export PATH=$JAVA_HOME/bin:$PATH
$G --headless --path . --export-debug "Android" build/android/aeloria-$(date +%F).apk
```

Needs outside the project: JDK 17, Android SDK (`platform-tools`, `platforms;android-36`,
`build-tools;36.1.0`), debug keystore. Editor settings keys:
`export/android/java_sdk_path`, `export/android/android_sdk_path`, `export/android/debug_keystore`,
`export/android/debug_keystore_user` (`androiddebugkey`), `export/android/debug_keystore_pass` (`android`),
in `~/.config/godot/editor_settings-4.8.tres`. Verify with
`aapt2 dump badging` and `apksigner verify --print-certs` (build-tools 36.1.0).

## Book 2 part 14 numbers (implemented)

- World 1024 x 1024 m, **64 m chunks, 16 x 16**. Hero spawn at (32, 0, 32), Starwell Fountain at (0, 0).
- Streaming: load radius **3 chunks (192 m)**, keep 4, unload beyond **5**; far LOD from 2 chunks away
  (LOD1 = 1 quad, LOD0 = 4 x 4 quads); grass only on the 3 x 3 nearest chunks.
- Worker threads: `WorkerThreadPool`, max 4 tasks in flight, max 4 starts per frame, 4 ms build budget,
  max 2 chunks finalized per frame, MultiMesh uploaded as one buffer. Web (`OS.has_feature("web")`)
  and `EA_NO_THREADS=1` use the main-thread path with the same 4 ms budget.
- Hero: walk 5.5 m/s (0.12 s to speed), sprint 8.5 m/s (0.20 s), stop 0.15 s, turn 720 deg/s,
  jump 8.0 m/s with variable height, coyote 0.1 s, buffer 0.12 s, apex hang 0.08 s, air control 70 %,
  glide 6 m/s forward and sink 1.5 m/s, dodge 6 m in 0.35 s, i-frames 0.04..0.26 s, cost 22,
  stamina 100, regen 25/s after 1 s, sprint 15/s, glide 8/s, step up 0.3 m, slope limit 45 deg,
  fall guard 3 m below ground -> back to last safe spot.
- Camera: `SpringArm3D` length 5.5, height 2.0, FOV 60, follow speed 8, collision mask layer 1 only,
  yaw/pitch 0.08 s lag, pitch -25..45 deg (default 18), camera starts behind Aelin (yaw 180 deg).
- Quality (Low / Medium / High): shadow off/on/on, shadow atlas 1024/1024/2048, MSAA off/off/2x,
  load radius 2/3/3, grass 0/110/220, trees 2/5/6, rocks 2/4/5, particles 0.5/0.75/1.0,
  resolution scale 0.75/0.90/1.00 (times the Graphics slider 75..100 %).
  Default quality: High on desktop, Medium on mobile, Low on web (override in Settings).
- Settings saved in `user://aeloria_save.json` under `settings/` with dotted keys such as
  `graphics/quality`. Graphics: quality, fps counter, brightness 0.6..1.4, shadows on/off,
  resolution scale 75..100. Controls: stick size, button size, button opacity, left-handed,
  camera sensitivity. Audio: master, music, effects, voice off. Game: damage numbers, minimap,
  language (en), delete save.

## Book 7 debug system (done in M1)

- `DebugTools.enabled = OS.is_debug_build() or OS.has_feature("debug_tools")`. Release builds (Web
  release, release APK) have no overlay, no commands, no debug text.
- Overlay: F3 on desktop or 3 fingers held 1 s in the top-left corner; shows fps, frame ms, worst
  frame in 5 s, draw calls, triangles, particles, chunks loaded, queue, enemies, hero pos/state,
  hp/stamina/element, quest stage, quality, memory, last 6 warn/error lines; text box for commands.
- Commands (`DebugTools.exec`): `god godfall fly tp pos spawn boss element burst stamina lumen level
  weapon quality time weather slow freezeai killall quest flag save load newgame chunk here|stats|reload
  debugdraw on|off reaction report help`. Unbuilt systems answer with a short hint (M4/M5).
- Invariant checks every 0.5 s in debug: hp, stamina, element id, quest stage, save version, hero
  under the world or outside bounds, loaded chunks without collision; errors log `INVARIANT ...` and
  write a crash file.
- `Log`: tags BOOT WORLD STREAM HERO COMBAT ELEM AI BOSS UI SAVE AUDIO VFX PERF DATA DEBUG TEST; line
  format `[time] [frame] [TAG] LEVEL msg`; INFO hidden in release; WARN rate-limited to 1/s; log file
  rotates at 1 MB, keeps 3 files; `Log.error` writes `user://logs/crash_<time>.txt` with the last 150 lines.
- `report` writes `user://bugreports/report_<time>.txt` (version, commit, engine, device, zone,
  position, fps, worst frame, quality, settings, quest stage, last 10 commands, last 60 log lines).
- Data tables are validated at boot (`data_tables.gd: validate()`): bad entries log and are skipped.
- `BUGS.md` holds every bug with id, steps, expected, actual, status and fix.

## Performance rules (top priority, from the spec + skills/)

1. GL Compatibility only. No Forward+, no SDFGI/SSAO/SSIL/volumetric fog/TAA/DOF.
2. Toon shading + outline + rim on everything visible. One shared `ShaderMaterial` per colour/option
   (`Art.toon()` caches by key); never create materials or meshes per frame or per instance.
3. One directional shadow light, only when quality allows it (High/Medium + Graphics shadows on).
4. Low poly + MultiMesh: one MultiMesh per type per chunk (trees 2 surfaces, rocks, grass);
   grass has no shadows; far chunks drop to the 1-quad LOD1 mesh.
5. No per-frame allocations in hot paths: HUD redraws from cached state, `Art` meshes/materials cached,
   MultiMesh buffer built once per chunk, debug stats polled at 4 Hz.
6. Chunk build work runs on worker threads; main thread only creates nodes and at most 2 chunks per frame.
7. Budgets: 60 fps on a mid phone, never under 30; under 150k triangles; under 120 enemies (M4);
   frame budget 16 ms. FPS counter samples every 0.25 s.
8. No loading screens: spawn chunks build at boot/title; chunks stream in around the hero.

## What exists per milestone (M1 truth)

- Done: project settings, skills, debug system + logger, quality switch, FPS overlay/counter, hero
  controller with spring-bone scarf + coat tails, third-person camera, 64 m threaded chunk streaming
  with LOD + MultiMesh decor, one zone look (town/grass palette: toon shader, outline, rim, procedural
  sky, sun, AgX, depth fog, light glow, vignette + grain pass), Starwell Fountain landmark, UI shell
  (main menu, HUD, pause, settings with 4 tabs, minimap, full map with close button, quests /
  character / inventory / credits first pass), save of settings/state, bot suite, APK, live web build.
- Not yet (by design, see `docs/TODO.md`): rigged CC0 hero/enemy models with 22 clips (M2), real
  terrain, water, grass look pass, 4 zone looks, landmarks, camps (M3), combat, reactions, VFX, AI
  (M4), Wardens, puzzles, chests, quests, travel, audio (M5), polish + real-phone FPS (M6).
- Hero, trees, rocks and the fountain are code-built low-poly meshes with toon + outline in M1.
  Book 2 says every visible character has a real rig before it is shown; M2 replaces them.

## Skills (installed and read in M1, Book 1 part 10)

Copied into `skills/` (not loaded by the game; `skills/.gdignore` keeps Godot from scanning them;
`exports exclude `skills/*`). Read a skill's `SKILL.md` before using it.

- `skills/gamedev-agent-skills/` (gamedev-skills/awesome-gamedev-agent-skills): game-visuals,
  create-game-assets, shader-programming, level-design, procedural-gen, game-ui-ux,
  performance-optimization, game-feel, camera-systems, godot-3d-essentials, godot-shaders,
  godot-animation, godot-export, godot-gdscript-headless-testing. (No `godot-preview` skill exists
  in the repo.)
- `skills/laurentvv-godot-skill-quality/`: godot-lighting-environment, godot-vegetation-shaders,
  godot-lights-camera-post, godot-render-performance, godot-ai-code-perf.
- `skills/scenario-labs-godot/` (scenario-labs/skills, Godot set): scenario-godot-rendering-lighting,
  scenario-godot-3d-world, scenario-godot-animation, scenario-godot-shaders, scenario-godot-ui,
  scenario-godot-vfx, scenario-godot-gameplay, scenario-godot-audio, scenario-godot-performance-export,
  scenario-godot-architecture, scenario-godot-expert, scenario-godot-2d, scenario-godot-multiplayer,
  scenario-godot-pipeline-automation.
- `skills/EL4CTEO-godot-skills/`: godot-procedural, godot-navigation-ai, godot-audio, godot-physics,
  godot-shaders-vfx, godot-3d, godot-animation, godot-game-feel, godot-performance.
- `skills/cnqdztp-godot-skills/`: godot-android-export, godot-automatic-qa, godot-capture,
  godot-mobile-web.
- `skills/codepawl-model-characters/`: model-characters (character design, for M2).
- `skills/jnbno1163-LG-token-saver/`: token-saving workflow.
- Skipped: `kuzivakwashetembo8/3d-gen` and `duosheng/threejs-to-3d-model` (browser/three.js tools,
  not needed for a Godot phone build).

Applied from the skills: lighting order (sun -> sky ambient -> AgX -> fog; AO/GI are Forward+ only so
not used), AgX + light adjustments, depth fog into sky low colour and shadowless cold tint, rim +
outline via inverted hull, grass wind by vertex colour weight + MultiMesh without shadows,
shadow atlas / MSAA / grass distance as the quality levers, headless SceneTree test with
`--fixed-fps 60`, per-frame node creation caps, one buffer upload for MultiMesh, web export as
single-threaded build.

## Scope limits (Book 1 part 13, Book 5 part 3)

One hero (Aelin), one open region (Solmere + 4 zones), 4 Wardens. NOT in the game: gacha, battle
pass, shop, co-op/multiplayer, housing, cutscenes, fishing, photo mode, controller support, PC build.
No sound files until M5.
