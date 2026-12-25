# Elemental Arena

A small 3D action game made with Godot 4 (GDScript only, GL Compatibility renderer) that runs in a
phone browser and on Android. One hero, one arena, waves of enemies, then a three-phase boss.

## Play now

**https://elemental-arena-u2pr2y-preview.freebuff.site/**

Open the link on any phone or computer, wait a moment for the engine to load, then tap the screen
to start.

## Controls

| Action | Touch | Keyboard |
|---|---|---|
| Move / sprint (push the stick fully) | left thumb stick | WASD / Shift |
| Attack (4-hit combo) | ATK button | J |
| Dodge roll (brief invincibility) | DODGE button | K |
| Elemental skill (cycles Fire, Water, Ice, Lightning; 4 s cooldown) | SKILL button | L |
| Elemental burst (when the ring is full) | BURST button | U |
| Pause | top-right button | P or Esc |
| Restart | R or the button on the end screen | R |
| FPS counter | FPS button | F1 |
| Quality (High / Low) | QUALITY button | Q |

Element icons above enemies show which element is stuck on them. Hit an enemy with a second
element to trigger a reaction: Melt, Vaporize, Freeze, Overload, Superconduct or Shock.

## Project docs

See [AGENTS.md](AGENTS.md) for the engine version, folder layout, test command, export commands and
performance rules.

## Android APK

A debug APK can be built with the command in AGENTS.md (`build/android/elemental-arena-debug.apk`,
package `com.nur.elementalarena`, landscape, arm64-v8a). Build output is not committed.
