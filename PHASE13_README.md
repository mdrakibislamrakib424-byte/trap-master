# TRAP MASTER - Phase 13 (Rewards, Achievements, Daily)  -  v0.9.0

Built on top of v0.8 (Phase 12). New code lives in its own folders; the few older files that were
touched are listed at the end.

## What is in it (roadmap 13.1 - 13.8)
| Roadmap | What was built |
|---|---|
| 13.1 XP + coins | Player level 1-30 with rank titles, XP bar, level-up coins. XP for first clear, repeat clears (daily cap), flawless, new record, secret star, world clear |
| 13.2 Cosmetic shop | Costume shop: coins buy costumes only (20 new + the old coin costumes). Nothing changes how the game plays |
| 13.3 Badges, costumes, unlocks | Profile screen, badge collection, level reward ladder. Level 10 and 20 give a costume, level 15 unlocks the secret level |
| 13.4 Achievements | 45 achievements (the 8 of the roadmap + 37 more; 9 of them for the Phase 14 game modes), progress bars, "Achievement Unlocked" pop-up |
| 13.5 Achievement rewards | Every achievement pays coins + XP + a badge; some also a costume |
| 13.6 Daily Challenge | Level + goal chosen per day from your unlocked levels, streak bonus |
| 13.7 Daily login reward | 7-day cycle, pop-up on the main menu |
| 13.8 Weekly / limited time | Weekly Special Level (+ weekly costume) and 3 limited-time events |

Worlds 2-5 do not exist yet, so there is no "new world" reward yet. When they are built, add a
reward with "bonus": "world_2" in data/phase13/progression.json and let GameData ask
Phase13.has_bonus("world_2") (the same way secret_level_open() does it).

## Where things are
| What | Folder / file |
|---|---|
| Rewards, rules, achievements, challenges, costumes (change numbers here) | data/phase13/*.json |
| Code | scripts/phase13/ (p13_core.gd is the autoload "Phase13") |
| 4 screens: achievements, shop, challenges, profile | scenes/phase13/ |
| Costume pictures | assets/art/hero_<character>_p13_*.png (tools/make_phase13_art.py draws them) |
| Bangla texts | data/lang/bn.json (same file as Phase 12) |
| Checks | tools/check_phase13.py, tools/check_lang.py, tools/smoke_phase13.tscn |
| Save file | user://trap_master_phase13.json (+ .bak) and inside every Phase 12 backup |

To add an achievement: add an entry to data/phase13/achievements.json (it must give XP).
To add a costume: add it to skins.json and run `python3 tools/make_phase13_art.py`.

## How it works with Phase 12
* Jumps, dashes, streaks and play time come from the Phase 12 counters. Nothing is counted twice.
* Backup, backup code, safety copy and restore include the Phase 13 state (GameData does it).
* Reset progress is detected automatically and resets Phase 13 too.
* An achievement whose badge is already in the game save is never paid twice.
* Colour-friendly mode, Bangla and the graphics settings are respected by the new screens.
* The Statistics screen shows Player Level and Achievements.

## Older files that were changed
| File | Change |
|---|---|
| project.godot | autoload line `Phase13=...` (without it Phase 13 does not start) |
| scripts/autoload/game_data.gd | backup / restore carry the Phase 13 state; secret_level_open() accepts the Phase 13 reward |
| scripts/autoload/loc.gd | Loc.days() ("1 day" / "5 days") |
| scripts/main_menu.gd | version text; start-up pop-ups open after the Phase 13 top bar |
| scripts/ui/menu_panels.gd | two extra tiles in Statistics |
| tools/smoke.gd | tests that the backup carries the Phase 13 state |
| .github/workflows/build.yml | runs check_phase13.py and the Phase 13 smoke test |
| export_presets.cfg | version 0.9.0 (code 10) |
| data/lang/bn.json | Bangla for the new texts |

## Test on the phone (could not be run here)
1. Main menu: top bar with level, XP bar, coins and SHOP. ACHIEVEMENTS and DAILY CHALLENGE open real screens.
2. First start of a day: "Daily reward" pop-up. CLAIM it, then CHALLENGES > LOGIN.
3. Finish a level: XP and coin pop-up. Keep playing: achievements appear.
4. Settings > Bangla: open all 4 new screens, no empty boxes. Colour-friendly mode: greens turn blue.
5. SHOP: buy a costume (tap twice), equip it, start a level and look at the hero.
6. Settings > Backup: save a backup, reset progress (level goes back to 1), restore: everything returns.

## Game modes and replays (Phase 14 / 15)
* Achievements for the modes: Endless 500 / 2,000 / 5,000 m, Boss Rush 3 and 5 bosses, Speedruns, World Run, custom levels.
  They read the Phase 14 records, so they also work for records made before this update.
* Speedrun, Endless, Boss Rush and Custom levels do not count for the daily / weekly / event goals (those are for Adventure levels).
* Watching a Phase 15 replay never pays anything.

## Known limits
* Daily / login use the phone clock, so they can be cheated offline. A server check comes in Phase 17.
* The code was checked with the offline checkers only; it has not been run in Godot yet.
