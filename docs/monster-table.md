# Monster and boss numbers (for monster_data.gd)

Buffy, 2026-12-28 20:20, fixed 20:47 so the six HP values match the build job exactly (job wins). Design numbers, tune after the 700 fights. Player at level 1 has 100 HP, 10 damage per light hit, 22 per heavy, 1.5 s dodge cooldown.

## The six field monsters

| Monster | Role | Model scale | HP | Damage (light / heavy) | Speed m/s | Aggro m | Attack range | Telegraph ms | Attack rhythm | XP | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Mushnub | Small pest, fast, weak | 0.7 | 40 | 4 / 8 | 3.2 | 9 | 1.4 | 450 | quick poke, poke, hop back | 12 | spore cap (food) |
| Orc | Front tank, slow, hits hard | 1.1 | 180 | 9 / 20 | 2.2 | 10 | 2.0 | 900 | walk in, wide swing, 0.9 s recover | 45 | orc tooth, iron scrap |
| Ninja-2 | Fast flanker, dodges | 1.0 | 90 | 7 / 14 | 4.6 | 14 | 1.6 | 500 | dash in, double cut, retreat | 35 | cloth scrap |
| Yeti-2 | Heavy bruiser, area slam | 1.4 | 260 | 12 / 26 | 1.8 | 8 | 2.4 | 1200 | slow approach, ground slam with 2.4 m radius, 1.4 s recover | 70 | thick fur, frost shard |
| Glub | Ranged spitter, keeps distance | 0.8 | 60 | 6 / 0 | 2.6 | 18 | 9 to 3 (spits at 9, runs at 3) | 700 | spit at range, flee if closer than 3 m | 30 | slime core |
| Mushroom-king | Mini boss of Solmere woods | 1.6 | 420 | 14 / 24 | 2.0 | 11 | 2.6 | 1100 | summon 2 Mushnubs at 66% and 33%, poison cloud under the player | 120 | king cap, rare trinket |

## Boss: Stonehide Brute (Keraun Steppe)

| Phase | HP | Damage light / heavy | Speed | New move | Weak moment |
|---|---|---|---|---|---|
| 1 (100 to 50%) | 1800 total | 16 / 34 | 1.9 | charge 8 m, swing | after slam, 1.2 s |
| 2 (below 50%) | same bar | 20 / 40 | 2.4 | rock throw (ranged), double slam | after double slam, 1.5 s, chest glows |

- No instant kill. A careless player dies in about 4 heavy hits.
- 1 vs 1 with good dodging wins in 35 to 60 s for the boss, 8 to 20 s for field monsters.
- Every heavy attack has a visible wind-up: crouch or arm raise, body colour flashes 8% brighter, 1100 ms or more. Light attacks 450 to 700 ms.

## Group rules
- A camp is 2 to 4 awake monsters, mixed: one tanky front, one fast flanker, one ranged behind if the group has three.
- Never 5 identical in one spot. Distance between spawn points 4 to 8 m so the fight has space.
- Awake limit near the player: 4. Others sleep until the player comes within their aggro range.
- Ranged monsters keep 3 to 9 m, never stand inside the player.

## Loot and economy
- Field monster XP as above, boss 400. Level 2 at 150 XP, then 300, 500, 750, 1050, 1400, 1800, 2250, 2800 (level 10).
- Level up: +12 max HP, +1 attack, heal 30% of max.
- Gold drops 3 to 8 per field monster, 40 for the mini boss, 150 for the boss. Lumen from chests and quests only.

## Checks the build must print
- BALANCE monster=<name> ttk_s=<n> hits_to_die=<n> aggro_m=<n> telegraph_ms=<n>
- FIGHTS total=700 misses=0 stuck=0 wrong_hits=0
- Every monster's values here must match monster_data.gd, or the build fails.
