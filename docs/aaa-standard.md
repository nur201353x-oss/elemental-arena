# The AAA standard for Aeloria

Nur, 2026-12-28 19:35: "everything that makes a AAA game ... something even Genshin Impact creators think is good, a greater alternative to Genshin Impact for weaker devices."

This is the bar. Every job is judged against it by how the game looks, sounds and feels, not by the number of checks. Written by Buffy.

## What makes a game feel AAA
1. **The first minute.** Cold start under 8 s to the title. Title looks finished: logo, gold name, living background. Loading screen shows art, a tip and a real progress bar. The world fades in on a view worth seeing. The hero moves the moment the player touches the stick. One clear goal is on screen within 10 s.
2. **The picture.** Warm sun with blue shadows, a sky with depth and moving clouds, distance haze, per-zone colour grade, detailed ground under the feet, real trees with wind, water with foam and reflection, readable paths and landmarks. The hero has a real face, cloth sway and a silhouette you know from across the field. Effects pop on every hit and spell.
3. **The feel.** Input to action under 100 ms. Camera smooth with collision that never clips a wall. Every hit has a pause, flash, sound and number. Moves have wind-up, contact and recovery. Footsteps match the ground. Jumps forgive. Stamina and cooldowns read at a glance.
4. **The interface.** Genshin-style HUD. Black and gold menus with motion and sound. Tutorial teaches by doing, not by a wall of text. No dead-end screens. Settings remember. Nothing overflows on a real phone.
5. **The world.** Each zone has its own look, sound and reason to go there. NPCs that move and talk. Chests that reward with a fanfare. Quests that update on screen. A map that fills as you explore. Cooking, smithing, weather, day and night. Small discoveries along every road.
6. **The sound.** Music per zone, a combat track, a boss track and title music. Ambient loops (wind, birds, river). Footsteps, swings, hits, pickups, UI clicks. Three sliders that work.
7. **The speed.** A rock-steady 30 fps on the lowest preset on a Snapdragon 460 phone, no frame over 50 ms while walking or fighting, no hitch on entering town. Faster than Genshin on the same phone.
8. **Trust.** No soft locks. Save and load always work. Nothing floats, sinks, flickers or pops in view. The same icon, font and spacing everywhere. No unfinished placeholders on screen.

## Pillar A: optimization, treated as a feature
AAA games are fast because they measure and budget every millisecond. We do the same and print the numbers on every build.
- Budgets, all on the lowest preset on the Snapdragon 460 phone: 33 ms frame at 30 fps, no walking or fighting frame over 50 ms, draw calls under 120, triangles under 200k, texture memory under 120 MB, RAM under 1.2 GB, zero node creation inside a fight (pooling), GPU-side render scale drops before CPU-side logic does.
- First-run device check: read core count, RAM class, GPU string, refresh rate and screen size. Pick the starting preset from that. Show it once as "Set up for your phone".
- One-tap "Best for my device": a 3 second live test scene picks render scale, shadows, effects density and fps cap that hold 30 fps. Stored in settings.
- Adaptive scaling during play: if average frame time goes over 36 ms for 2 s, step render scale down 10% (to a floor), turn shadows to low, cut effects density; step back up after 5 s of headroom. Never touch gameplay logic or input.
- Frame budget by system: world streaming max 4 ms per frame, AI updates 5 per second staggered by index, physics on layers, no per-frame allocations, no material duplicates, warm-up behind the loading screen.
- Cut and culled by default: hidden faces removed offline, mesh LODs on, billboards past 28 m, visibility ranges, occlusion only where it pays, alpha scissor for leaves.
- Numbers proven every build, not promised: cold start time, worst frame on a fixed route, average fps, draw calls, memory. A build that hides the numbers does not ship.

## Pillar B: software support, the part players feel when something goes wrong
- Device support matrix: Android 9 to 14, arm64, 4 GB RAM up, Adreno and Mali GPUs, 720x1600 to 4:3. If the main renderer fails, fall back to the safer one and say so in the log, never a black screen.
- A log for every run: user://logs/last_run.log holds device, preset, avg and min fps, worst frame, load times, warnings and errors. A "Share log" button copies it.
- Crash safety: a friendly error screen with Restart and Share log. Autosave every 60 s and before risky steps. Saves are written to a temp file and swapped in, with the last good save kept as backup. Versioned saves migrate, never wipe.
- Settings that never lie: saved on change, work across restarts, Reset to defaults per tab, and the chosen preset really applies.
- Updates and honesty: version stamp on the title screen, a short What's new panel, every past APK kept on the download page, and a known issues line when something is still rough.
- Low-end care: a Low RAM mode in settings, a check that frees unused data, warm-up behind loading, and no feature that needs a newer phone without a fallback.
- Accessibility and fit: UI scale, left-handed layout, colour-safe states, contrast, safe areas, text that never overflows.
- Before any release: install and boot check, a scripted route from spawn to save and reload, a 10 minute soak with no memory growth, no errors in the log, and a picture of the real screen.

## Where we stand (planned or built)
| Pillar | Already in motion | Still missing |
|---|---|---|
| First minute | Logo and loading done (APK lPCBR2r3), SKIP_MENU test build | Cold start timing, intro camera reveal, first-10-second goal, tutorial |
| Picture | Ground textures and splatting (tonight), flat cards, clouds texture, effects map, own-skeleton hero and male swordsman with face | Sky layer wiring, zone colour grade, water look, tree wind, reward VFX |
| Feel | Hit pause, input buffer, coyote time, animation skill, touch controls revised in prompt 12 | Camera collision and lock-on, footsteps by ground, hit sound layers, shake settings |
| Interface | Prompt 12 HUD, prompt 13 menus and settings | Tutorial flow, reward popups, save slot screen, loading tips |
| World | 5 zones, 6 monsters with own brains, 5 NPCs, quests/chests/cooking/smithing | Zone identity pass, exploration reward trickle, map reveal |
| Sound | CC0 music tracks, spell pack sounds, UI click plan | Ambience loops, footsteps, hit layers, wired sliders |
| Speed | 31 fps seen on the phone, phone budget block, billboards, LOD and culling rules | Phone perf panel, cold start number, no-hitch test in the suite |
| Trust | MECH checks, screenshot rules, self check on device | Full playthrough test per build, save reliability test, placeholder sweep |
| Optimization | 31 fps seen, phone budget block, billboards, LOD and culling rules | Device check, one-tap preset, adaptive render scale, perf panel, printed numbers per build |
| Software support | Settings saving, versioned saves planned, download page with past APKs | Run log and Share log, crash screen, autosave and save backup, fallback renderer, Low RAM mode, What's new panel, compatibility matrix |

## The rest of what a game needs
1. **Audio design as a system (prompt 21).** Music per zone, combat and boss tracks, ambience loops, footsteps by surface, swing and hit layers, pickup and chest sounds, UI clicks. Mix rules: music ducks 6 dB under dialogue and boss intro, no sound over -3 dB, master, music, effects sliders. Test: each sound has a printed name and a real file, sliders change volume in dB, no missing stream at boot.
2. **Progression and rewards (prompt 22).** XP and levels with a visible bar, loot from monsters and chests, a small inventory with gear and trinkets, healing food, gold or Lumen spending, and a reward fanfare for chest, level up and rare drop. Test: kill gives XP, XP fills bar, bar fills gives level and stat rise, loot lands in inventory, save keeps it.
3. **Quests and guidance (prompt 23).** One starting quest that teaches move, attack, talk; a main chain of 5 steps with a marker in the world, on the map and in the tracker; 6 side quests with real rewards; quest log page; map that fills with discovered places and a marker for the tracked quest. Test: marker points to the target, step completes on action, tracker updates, log shows all, reward given.
4. **Encounter design and balance (prompt 24).** Monster groups that make sense, aggro ranges, attack telegraphs, boss with 2 phases and a clear weak moment; damage and health tuned so a fight lasts 8 to 20 s and the player wins with skill and loses when careless. Run 700 scripted fights: every miss, stuck spot or wrong hit gets fixed. Numbers printed: time to kill per monster, player deaths per 100 fights.
5. **World design and exploration (prompt 25).** One landmark per zone visible from far, 3 points of interest per zone, 10 collectibles hidden by sight and not by grind, paths that lead the eye, secrets that reward a detour, nothing placed on water or on a 45 degree cliff. Map reveal per zone. Test: every point of interest is reachable on foot, landmarks visible from the zone path.
6. **Physics and movement polish (prompt 26).** No stuck spots on roads, stairs, rocks, water edges and doorways. Slope limit, step height, slide on steep ground, water swim and exit, fall distance and landing, camera collision. Test: 20 scripted walk routes with max stuck time under 0.5 s, no route ends inside a collider.
7. **Difficulty, accessibility and input (prompt 27).** Difficulty option (Story, Normal, Hard) that changes enemy damage and health, never the player's controls; controller support and look sensitivity; invert Y; UI scale; colour-safe states; text size; haptics with an off switch; hold or toggle choices. Test: each option changes the printed value it says it changes, and nothing else.
8. **Text, credits and legal (prompt 28).** One voice for all text, consistent names, no typos in any on-screen string, a Credits page with every CC0 source and license, a LICENSES file in the build, a minimum permissions check, nothing collected from the player. Test: CREDITS count matches the asset list, LICENSE in APK, permission list printed.
9. **Release and support (prompt 29).** Version number and What's new, all past APKs on the download page, a README for players, a known issues line, a bug report path (Share log), a 3 build regression record, and a pre-release checklist that fails if any earlier check group is red.

## Level 2 optimization: optimize to the ground
What Clash of Clans really does, checked from Supercell talks: pre-rendered 3D sprites in atlas sheets, a single view on screen, villages rendered to texture impostors with staggered updates, logic running at 5 Hz with smoothing, objects allowed to skip updates, throttled off-screen work, small textures, limited animation frames, about 4.5 s load, low battery drain, automated smoke tests, an engine built for the cheapest old Android phone.

For Aeloria: impostor cards for monsters, NPCs and houses packed into one atlas, one material per atlas, 5 Hz logic with interpolation, sleeping off-screen objects, 15 Hz far bones, blob shadows on the lowest preset, texture memory under 60 MB, title under 4.5 s, under 60 draw calls in the open field and under 100 in town, and a smoke test on the Lowest preset every build. Every step prints a before and after number, and anything that does not win gets removed.
