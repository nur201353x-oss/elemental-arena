# The Aeloria automation system (Buffy, 2026-12-28 20:22)

Nur: "a full automation and system specifically made for this work, and keep working on GitHub as well."

One loop, written down here so it runs without Nur typing a list.

## 1. The loop
- Every hour at :20, day and night (watcher "Hourly Aeloria worker"): check the game chat, send one ready job if it is free, or do offline work if it is blocked. Quiet 00:00 to 08:00: work, no texts.
- plans/aeloria-queue.md is the single truth of what was done, what is next, what failed and why. Every turn reads and appends to it.
- The prompt pack holds 27 jobs (1-15 and 21-32), each standing alone with its check lines and the links to the assets it needs.
- The retry job is sent whenever the daily limit frees up. It mixes the newest fixes and assets in.
- Watchers: hourly worker, retry at 21:50, web deploy at 22:05, daily 2 h game session, unfinished-chat reminders.

## 2. The asset factory (works while the chat is locked)
Scripts in assets/ make what the builds need, with no downloads:
- assets/tex/gen_textures.mjs: 20 seamless 512 px ground textures, 5 zones x 4 layers.
- assets/tex/gen_clouds.mjs: 2 seamless 512 px cloud layers for the sky.
- assets/billboards/gen_billboards.mjs: 22 transparent cut-out cards for trees, bushes, rocks, grass.
- assets/billboards/gen_monster_cards.mjs: 6 monster cards.
- assets/ui/icons/*.png: 11 white HUD glyphs (elements, sword, jump, dodge, pause, eye, star).
Each result is checked by eye on a sheet, zipped, uploaded, and the link is written into the job that uses it.

## 3. The standard every build is held to
- 10 pillars: first minute, picture, feel, UI, world, sound, speed, trust, optimization, software support, plus the rest of a game.
- Best trick from each AAA game: what we keep, what we refuse, quality tiers, the 10 blockers with fixes.
- skills/think-before-doing.md: five questions before any trick enters a job (who shipped it, for what, where it fails, cheaper safe option, what proves it here). Ask Nur when it touches what he sees up close and is unsure.
- skills/godot-character-animation.md: animation craft, numbers and six motion tests.
- Monster table: HP, damage, aggro, telegraph, XP, drops, boss phases, group rules.

## 4. The rules that gate an APK
- Every mechanic gets a check that can fail, and each new check is seen failing once before it counts.
- The suite stays green. Any red check blocks the APK.
- After the suite is green, the APK is built at once and every past APK stays on the download page.
- After every build the live page is tested by me for looks, movement, errors; bugs go back to the chat even when they were not in the plan.
- Speed numbers come only from the device log, never from the cloud browser (it has no GPU).
- Reports to Nur are problems, fixes, upgrades, in plain words, judged by how it looks and plays.

## 5. GitHub as the second home
- Working repo: nur201353x-oss/elemental-arena.
- Pushed by me with the GitHub app: docs/buffy-automation.md, skills/think-before-doing.md, skills/godot-character-animation.md, docs/monster-table.md, docs/aaa-standard.md.
- Every build job must push the whole project to the repo and report the commit, because the repo is the backup if a chat workspace is ever lost.
- The skills folder in the repo is also read by the code chat, so the craft rules travel with the code.

## 6. Mining GitHub and Pinterest, without being asked
- GitHub: every hourly turn, if no other offline job is ready, run one topic from the next-searches list and log what is real (repo, what it does, whether it fits, what it needs to run).
- Pinterest: pull look references for towns, outfits, UI and lighting into designs/look/ and name what to copy in one line (colours, shapes, mood), never to copy a game's art directly.
- Only proven things enter a job; experiments stay out of the main build.

## 7. What runs right now
- Hourly worker watcher at :20.
- Retry job at 21:50 (limit resets about 21:45), plus the 22:05 deploy check.
- Prompt pack ready for after the build: effects, textures, sky, lights, hero face, own skeleton, animation pass, male swordsman, controls, HUD, menus, optimization, support, deep optimization, baked shadows, audio, rewards, quests, balance, world, movement, difficulty, text/legal, release.
