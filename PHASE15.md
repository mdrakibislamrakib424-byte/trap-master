# Phase 15 - Replay & Ghost (v0.11.0)

## What is new
| Roadmap | What was built |
|---|---|
| 15.1 Run record system | Every attempt of a real level (start -> death or exit) is recorded 30 times a second: position, animation, facing, reversed gravity. Compact (about 6 bytes per sample, compressed). A run is limited to 10 minutes. |
| 15.2 Ghosts | The BEST run (gold) and the LAST attempt (blue) play next to you as see-through copies of the character that ran. They have no collision. A ghost that reaches the end cheers (exit) or falls apart (death). Pause menu button `GHOSTS: OFF / BEST / LAST / BOTH`, also in Settings. |
| 15.3 Replay | `WATCH THIS RUN` / `WATCH BEST RUN` on the result screen, and the `REPLAYS` list (Level Select button, Settings, Statistics). The real level opens and the recording moves the real player, so traps, enemies and doors react. Controls: pause/play, restart, speed 0.5x/1x/2x, slider to jump to any second, EXIT. A run that ended in a death plays the normal death at the end. Nothing is saved while you watch. |
| 15.4 Death location tracking | Every death is counted on a per level death map (squares of 80 px). Skulls are drawn where you died, bigger and with `xN` where it happened often; a ring shows a new death. Switch: pause menu `SKULLS: ON/OFF`, Settings. The result screen shows all-time deaths in the level and the deadliest trap. |
| 15.5 Personal record comparison | **During the level:** a label under the timer shows `BEST -1.2s` (green, you are ahead of your best run) or `BEST +0.4s` (red, behind). It compares where the best run was at the place you are now with your own time, so it works on any route; it is dimmed when you are away from the best route. Switch: Settings > `Show time difference to your best run`. **Result screen:** best run time, difference (+/- seconds), deaths of the best run, a "NEW BEST RUN" note, all-time deaths and deadliest trap. |

## Rules used
* **Best run** = the fastest finished run recorded by the replay system (the official time of the result screen). It does not depend on the old best time in the save, so players who already have times also get a ghost after their next finish.
* **Last attempt** = the attempt that ended last (death or exit). A level restarted with RESTART LEVEL does not count.
* Attempts shorter than 0.5 seconds are not kept.
* A ghost, replay or death map belongs to one version of a level. If a level file is changed in an update the old ones are ignored automatically (hash of the level file).

## Files (all in `user://replays/`, apart from the main save)
`level_005_best.tmg`, `level_005_last.tmg` (ghosts), `deaths_005.json` (death map), `index.json` (list for the screens; rebuilt automatically if lost).
Ghost files are written to a temporary file, read back and checked before they replace the old one. A damaged file is refused and never crashes the game.
`RESET PROGRESS` deletes all of them. `REPLAYS AND RECORDS` has a DELETE ALL REPLAYS button and shows the space used (about 5-15 KB per run).

## New code
`scripts/replay/`: `replay_data.gd` (samples, interpolation), `replay_store.gd` (files, index, death map), `replay_director.gd` (records + ghosts + skulls in a level), `ghost_actor.gd`, `death_marks.gd`, `replay_player.gd` (replay screen), `replay_panel.gd` (list of runs).
Changed: `player.gd` (replay_* functions), `level_base.gd` (director, pause buttons), `level_runner.gd` (replay mode, result screen), `game_data.gd` (ghost_mode, death_marks), `menu_panels.gd`, `level_select.gd`, `main_menu.gd`, `bn.json`, `smoke.gd`, `export_presets.cfg` (version 0.9.0).

## Known limits
* In a replay the traps go off because the body touches them, as in the real run. A trap with random behaviour can act a little different the second time. Jumping with the slider does not replay the traps that went off before that second.
* Test rooms and the tutorial do not record. The maze levels (1-5) have no timer on screen, so they show no live difference (the result screen still compares).
* Ghost, replay and death data are only on this phone. They are not part of the backup code (the backup code is for progress).

## Test on the phone (not possible to run here)
1. Play level 1 and die: a blue LAST ghost repeats your last attempt, a skull with a ring appears where you died.
2. Finish the level: result screen shows the comparison block and the two WATCH buttons. Finish again faster: "NEW BEST RUN".
3. Start the level again: a gold BEST ghost runs with you and `BEST +0.0s` shows under the timer (levels 6 and up). Run faster than the ghost: the label turns green. Pause: GHOSTS button cycles, SKULLS button switches the skulls.
4. WATCH BEST RUN: the run plays, pause / speed / slider / restart work, EXIT returns to Level Select.
5. Level Select > REPLAYS, Settings > REPLAYS AND RECORDS: list with BEST RUN / LAST ATTEMPT per level.
6. Settings > Bangla: new texts are readable.

## Merged with Phase 12, 13 and 14 (v0.11.0)
* Built together with the Phase 12 files; merged by hand into the Phase 13 + 14 project. Nothing of Phase 13 or 14 was removed.
* `game_data.gd`: "Reset progress" clears the Phase 14 mode records AND the replay files.
* Phase 13: a replay (`_replay_mode`) never pays XP, coins, achievements or daily / weekly / event progress.
* Phase 14: `speedrun_level.gd` and `custom_level.gd` return `_replay_level() = 0`, so they do not record ghosts, replays or
  death marks of the Adventure level they are built from. Endless and Boss Rush never recorded (they do not override it).
* Version text `v0.11  -  Phase 15`, export version 0.11.0 (code 12).
