# BUGS.md — Aeloria: Fourfold Tides

One line per bug: id, steps, expected, actual, status, fix. A bug is not fixed until a test fails without
the fix and passes with it (Book 7.1). Open blockers: none.

| ID | Steps | Expected | Actual | Status | Fix |
|---|---|---|---|---|---|
| B-001 | Launch M1 build | Autoloads load | Parse errors in `log.gd` (type inference) and `debug_tools.gd` (`_input` name clash), `world.gd` called missing `_build_env()` | Fixed | Renamed logger var, `_cmd_input`, removed the call. Test: boot in `test_m1.gd` |
| B-002 | Open Settings from title | Back returns to title | Credits panel stayed open | Fixed | `open_credits()` records its origin; test `menu: Credits closes back to title` |
| B-003 | Change quality in Settings | Value saved in save file | `Save.set_value` split dotted keys on every `/` and dropped them | Fixed | Split on the first `/` only; tests `quality: Low saved to the save file`, `settings: change saved to file` |
| B-004 | Turn Graphics shadows off | Sun shadow turns off at once | Shadow stayed on | Fixed | `main._on_setting_changed` re-applies world quality; test `quality: shadow toggle off works` |
| B-005 | Pause the game and press a move key | Hero stays still | Hero kept moving because it inherited `ALWAYS` from Main | Fixed | World, hero, camera and streamer are `PAUSABLE`; test `pause: hero does not move while paused` |
| B-006 | Drag outside the minimap | Map does not open | - | Works as designed | Taps only on the minimap open the map; test `map: tap away from minimap does not open the map` |
| B-007 | Free map layout at boot | No engine warning | `FullMap._layout` ran before its buttons existed and set `size` on a full-rect control | Fixed | Null guard + no size write; boot log check `boot: no warnings printed at boot` |
| B-008 | Walk 300 m in a straight line | Hero arrives at 300 m | In the web (no-thread) streamer path chunks were never finalized, so the world was empty | Fixed | Sync path marks the build in flight before collecting; tested with `EA_NO_THREADS=1` and on the live web build |
| B-009 | Walk with stick or keyboard | Hero moves where the camera looks | Hero drifted sideways: camera yaw in degrees was used as radians | Fixed | `Hero._cam_yaw()` converts with `deg_to_rad`; tests `move: moved forward with keyboard`, `streaming: walked 300 m` |
| B-010 | Look at the ground near the horizon | Even meadow colour | Bright band and stripes: world-space ground pattern aliased at grazing angles | Fixed | Variation moved into chunk vertex colours (LOD0/LOD1 match), shader pattern lowered in contrast; checked in `qa/m1_play_high.png` |
| B-011 | Play camera start | Camera behind Aelin | Camera started in front (Aelin faces +Z) | Fixed | Play starts at camera yaw 180 deg; screenshot `qa/m1_play_low.png` |
| B-012 | HUD top right | FPS text clear of buttons | FPS number overlapped the FPS button | Fixed | FPS text sits left of the FPS button; screenshot `qa/m1_play_low.png` |
| B-013 | Title screen | Soft edge on the dark veil | Hard vertical edge at 660 px | Fixed | Veil is a left-to-right gradient texture; screenshot `qa/m1_title.png` |
| B-014 | Title screen hero | Hero visible beside the menu | Camera orbited an empty point, hero was tiny and hidden | Fixed | Orbit follows the hero with a side offset; screenshot `qa/m1_title.png` |
| B-015 | Long walk frame time | No frame over 33 ms | Two frames over 33 ms (up to 38 ms): per-instance MultiMesh uploads and bursts of chunk finalize | Fixed | Single MultiMesh buffer upload, at most 2 finalizes per frame; walk worst frame 3.2 ms, 0 frames over 33 ms |
| B-016 | Godot import scan | Only project resources | `skills/` had a `.gdextension` example that failed to load; `qa/` screenshots were imported | Fixed | `skills/.gdignore`, `qa/.gdignore`, `build/`, `docs/`, `tools/`, `tests/` |

## Known limits (not bugs, listed so they are not forgotten)

- L-001: The APK is 27.7 MB and the Sites host refuses files over 25 MiB; there is no public download
  link for it yet (Book 6.7 fallback: GitHub release asset).
- L-002: The cloud browser uses software rendering, so its fps (3 to 5) says nothing about a phone.
  A real-phone fps number does not exist yet (M6 pass).
- L-003: Hero, trees, rocks and the fountain are code-built low-poly meshes in M1; rigged CC0 models
  replace them in M2.
- L-004: The Android export prints one warning: "No project icon specified".
