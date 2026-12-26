# TODO — Aeloria: Fourfold Tides (Book 5 part 7 checklist)

Tick each item as it lands. M1 is ticked. M2 to M6 come from Book 1 parts 12 and Book 6 part 6.8.

## M1 — Foundation, debug, streaming, UI shell (DONE 2026-12-26)

- [x] Project set up fresh: Godot 4.8, GLES3 Compatibility, Jolt, 1280x720 canvas_items/expand, landscape,
      MSAA 2x High only, TAA off, shadow atlas 1024/2048, one directional shadow, collision layer names
- [x] Folder layout per Book 2 part 23 (`scenes`, `scripts`, `shaders`, `assets`, `skills`, `tests`,
      `build/android`, `AGENTS.md`, `BUGS.md`, `docs/TODO.md`)
- [x] Skills installed and read: gamedev-agent-skills, laurentvv, scenario-labs (Godot set), EL4CTEO,
      cnqdztp, codepawl model-characters, jnbno1163 (Book 1 part 10)
- [x] Debug system from day 1 (Book 7): Log autoload with tags + rotating file + crash file, boot line,
      rate-limited warnings; debug overlay (F3 / 3-finger corner); text commands (all of 7.4);
      invariant checks every 0.5 s; data validation at boot; bug report file; BUGS.md
- [x] Quality switch Low / Medium / High (shadow, atlas size, MSAA, view distance, grass, particles,
      resolution scale) + Graphics/Controls/Audio/Game settings that apply at once and save
- [x] FPS counter + FPS overlay with fps, frame ms, worst 5 s, draw calls, triangles, chunks, queue,
      hero info, memory, last warn/error lines
- [x] 64 m chunk streaming: 16 x 16 grid, load 3 / keep 4 / unload beyond 5, far LOD from 2 chunks,
      worker threads (sync on web), 4 ms budget, max 2 finalizes per frame, MultiMesh trees/rocks/grass
- [x] One zone look: town/grass palette with toon shader, outline, rim light, procedural sky, sun 2.2,
      AgX, depth fog into sky low colour, light glow, vignette + grain pass
- [x] UI shell: main menu (New Adventure, Continue, Settings, Credits, Quit), HUD (HP, stamina, element,
      minimap, fps, quality, pause, quest line, stick, ATK/DODGE/SKILL/BURST/JUMP/element cycle),
      pause (Resume, Map, Quests, Character, Inventory, Settings, Main Menu, Quit),
      settings with 4 tabs, full map with close button, zoom, pan, fog, zone names, Starwell waypoint
- [x] Hero controller (Aelin): walk 5.5, sprint 8.5, jump with coyote/buffer/apex hang, glide,
      dodge i-frames + stamina, step up, fall guard, turn 720 deg/s, smooth accel/decel
- [x] Spring bones: scarf (6 bones) + 2 coat tails (4 + 4 bones)
- [x] Third-person spring-arm camera: 5.5 m, 2.0 m height, FOV 60, collision layer 1, pitch -25..45
- [x] First-pass Aelin model (toon + outline + rim), Starwell Fountain landmark, trees/rocks/grass
- [x] Headless bot suite `tests/test_m1.tscn` (166 checks) + verify with `EA_NO_THREADS=1`
- [x] Web build published on the live link + Android debug APK in `build/android/aeloria-2026-12-26.apk`
- [ ] Real-phone install + fps check (M1 pass says "APK installs and runs"; no phone in this workspace)
- [ ] APK download link (Sites refuses > 25 MiB; needs a GitHub release asset)
- [ ] Project icon (Android export warns once)

## M2 — Real models and world look (next)

- [ ] Pick CC0 packs: Quaternius / KayKit animated characters (hero base), Quaternius monsters (slime,
      wisp, sentinel, brute, falcon), KayKit/Kenney buildings, Quaternius nature, ambientCG textures
- [ ] Read `skills/codepawl-model-characters/model-characters` + godot-animation + scenario-godot-animation
- [ ] Import step: scale, +Z facing, feet at 0, 22 clips named idle, walk, run, sprint, jump_up, fall,
      land, glide, climb, attack1..4, charged, skill, burst, roll, hit, knockdown, getup, death, swim
- [ ] Hero Aelin rigged model with teal hair, flowing coat, long scarf; spring chains on the rig
- [ ] Enemy models with element colours (Cinderslime, Dewdrop Slime, Rimeslime, Staticslime, wisps,
      Aegis Sentinel, Stonehide Brute, Skyrend Falcon)
- [ ] World look: sky, sun, fog, water shader, grass wind + density, day/night light
- [ ] Screenshot check: toon ramp, outline, rim light visible

## M3 — Terrain, zones, landmarks, streaming polish

- [ ] Heightmap terrain per chunk, simple collision, slopes; 4 zone looks (Cindralis, Mareth Basin,
      Vaelspire, Keraun Steppe) with Book 3 palettes
- [ ] Landmarks: big tree, ruins, towers, waterfall, bridges, camp fires; Solmere town kit
- [ ] Map edges: Titan's Crown mountains (unclimbable) and the Silverreach sea (soft push back)
- [ ] LOD tuning, pooling for props, visibility ranges, day/night cycle, weather per zone

## M4 — Combat, reactions, VFX, AI

- [ ] Hero combat: 4-hit combo 60/60/80/120, charged 180, skill 150 (4 shapes), burst 600 in 6 m,
      hit stop, knockback, element stick 6 s (4 s boss), element icon above enemies
- [ ] Reactions: Melt, Vaporize, Freeze, Overload, Superconduct, Electro-Charged with popup text
- [ ] VFX per Book 2 part 19 (hit spark, 4 skills, 4 bursts, ambient per zone), pooled + quality caps
- [ ] Enemy AI + camps: Slime, Wisp, Aegis Sentinel, Stonehide Brute, Skyrend Falcon; idle/patrol/
      chase at 15 m/attack/return; max 120 enemies
- [ ] Physics: knockback, stagger, knockdown/getup, rigid props, pooled death shell

## M5 — Wardens, content, systems, audio

- [ ] 4 Wardens (Ignara, Marethis, Vaelith, Zephyron): 6000 hp, phases 66 % / 33 %, 0.8 s danger zones,
      weak core at 50 % for 8 s, 3x core hits, movesets from Book 6.1
- [ ] 4 puzzle shrines, 4 chests, Star Shards, Lumen economy, weapon/level upgrades, dishes
- [ ] Quests (6 main, 12 side, 3 daily), NPCs (Mirelle, Old Tobin, Sable, Marisol, Orin), dialogue box
- [ ] Travel points, save/load full state per Book 6.4, death + respawn at waypoint
- [ ] Sound: pooled players, per-zone music + ambience, UI clicks

## M6 — Polish and real-phone pass

- [ ] LOD tuning, fps pass on a real mid phone (60 target, never under 30), colour grade per zone
- [ ] Full walkthrough bot + training lessons (9) + all Book 6.6 bot tests
- [ ] Grow map with more tiles after the 1 x 1 km region is solid
