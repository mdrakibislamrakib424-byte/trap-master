# Phase 12 - Save, Stats & Settings (v0.8.0)

## What is new
| Roadmap | What was built |
|---|---|
| 12.1 / 12.2 Save | Safe saving: temp file, checked, then replaces the old save (old save kept as `.bak`). Check sum in the first line. A damaged save is repaired from `.bak` automatically and kept as `.corrupt`. Old (v1) saves still load. Counters are auto-saved every 20 s, when the app goes to the background and on pause. |
| 12.3 Statistics | Play time, completed levels, total deaths, jumps, dashes, trap escapes, best/current streak, flawless levels, fastest level, stars, coins, XP, world progress and a best time for every level. Scrollable. |
| 12.4 Settings | Music/sound volume + ON/OFF, vibration, Bangla / English. |
| 12.5 Accessibility | Reduce screen shake, reduce screen flashes, colour-friendly mode (orange = danger, blue = good, white rim on spikes). |
| 12.6 Controls / Fullscreen / Graphics | Graphics quality LOW / MEDIUM / HIGH, fullscreen (PC only, phones are always full screen), customize controls button. |
| 12.7 Tutorial | Practice course (run, jump, spikes, steps, double jump, wall jump, dash, exit). Offered on the first Play, available in Settings. |
| 12.8 Backup / Restore | Backup on this phone, backup code (copy / paste, to move to another phone), automatic safety copy before reset and restore. |

## Definitions used
* **Streak** = levels in a row finished without a death. Any death resets it.
* **Trap escape** = a trap that went off during the run in which the player reached the exit.
* **Play time** = time inside real levels (menus, pause and test rooms are not counted).

## Bangla
`data/lang/bn.json` (English text -> Bangla). Covered: menus, settings, statistics, backup, tutorial,
pause / complete / game over screens, worlds, difficulty names, all funny death messages.
Not translated yet: level signs and level hints (shown in English). Run `python3 tools/check_lang.py`
to see what is missing. The built-in font has no Bengali letters, so the UI uses the phone's
Bengali font (Noto Sans Bengali, on every Android phone). To be independent of the phone, put a
font at `assets/fonts/bangla.ttf` (for example Noto Sans Bengali) and it is used automatically.

## Test on the phone (not possible to run here)
1. Install, open Settings, switch to Bangla: all letters must be readable (no boxes).
2. Play a level, jump and die, open Statistics: jumps, deaths, play time must grow.
3. Settings > Backup > SAVE BACKUP NOW, reset progress, restore the backup.
4. Copy backup code, restore from code.
5. Colour-friendly mode: spikes orange with white rim, ON buttons blue.
6. Press Play on a fresh install: tutorial offer appears; finish the tutorial.
