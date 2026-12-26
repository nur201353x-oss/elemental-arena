# Aeloria: Fourfold Tides

Open world elemental action game for Android, made with Godot 4.8 (GDScript, GLES3 Compatibility).
One hero, Aelin the Fourfold, four elements, four Wardens, an open region of 1 x 1 km that streams in
64 m chunks with no loading screens.

**Milestone 1 (2026-12-26)**: project setup, debug system, quality switch, FPS overlay, chunk
streaming with flat terrain and the Solmere (town/grass) look, hero controller with a first-pass
Aelin model and spring-bone scarf/coat, third-person camera, and the UI shell (main menu, HUD, pause,
settings with four tabs, minimap, full map with close button, quests/character/inventory first pass).

## Play

- Live web build (quick checks): https://elemental-arena-u2pr2y-preview.freebuff.site/
- Android debug APK: `build/android/aeloria-2026-12-26.apk` (package `com.nur.elementalarena`,
  arm64-v8a, landscape, debug signed; not committed, rebuild with the command in `AGENTS.md`)

## Controls

- Touch: left thumb stick (push to the edge to sprint), drag anywhere else to turn the camera,
  ATK / DODGE / SKILL (cycles the element) / BURST / JUMP (hold in the air to glide), element button,
  tap the minimap to open the full map.
- Keyboard (desktop checks): WASD move, Space jump / hold to glide, Shift sprint, Q dodge, J attack,
  K cycle element, L burst, Tab cycle element, M map, Esc or P pause, F1 fps counter, F2 cycle quality,
  F3 debug overlay.

## Docs

- `AGENTS.md` - engine facts, folder layout, commands, tuning numbers, performance rules, debug system
- `docs/TODO.md` - milestone checklist (M1 ticked, M2 to M6 next)
- `BUGS.md` - bug log and known limits
- `tests/test_m1.gd` - headless bot suite (166 checks)
- `skills/` - third-party skill guides installed for this project

The master script `aeloria-master-script.md` (Books 1 to 7) is the source of truth for content,
names, numbers and milestones.
