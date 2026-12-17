# Phase 16 - Custom Level Editor (v0.15)

The player can now build, test, publish and share their own levels on the phone.
Open it from **Game Modes > Custom Levels > LEVEL EDITOR**.

## What is new
| Roadmap | What was built |
|---|---|
| 16.1 Editor screen + grid | Full screen editor. Grid (10 / 20 / 40 / 80), snap on/off, grid lines on/off. One finger works with the tool, **two fingers always move and zoom** (also `-` `+` `FIT`). Undo / redo (80 steps; one drag = one step). The level is saved by itself every 20 seconds, when the game goes to the background and when you leave. |
| 16.2 Place | Tools: SELECT, MOVE VIEW, ERASE, BLOCK (drag a box), SPIKES (drag to make the row longer), **all 33 traps**, **all 10 enemies**, START, EXIT, FLAG (checkpoint), STAR (secret), SIGN. Things that stand on the floor snap onto the block under the finger. Copy, delete, drag to move. The list of traps and enemies is read from `data/traps.json` and `data/enemies.json`, so a new trap shows up by itself. |
| 16.3 Trap timing / settings | Select a trap or enemy: every setting of its data file is on the right (timing, speed, size, range, direction, deadly on/off ...) with `-` `+` buttons (hold to repeat). Yellow dots on the level change length, size, track, zone and trigger area by dragging. `RESET SETTINGS` goes back to the defaults. Only changed settings are written to the level file. |
| 16.4 Test your level | `TEST` plays the level as it is now (not saved as a custom level). The pause menu, restart and the result screen lead back to the editor with everything as it was (view, undo history). Nothing is recorded. |
| 16.5 Save | Drafts in `user://level_editor/drafts/`. `MY LEVELS`: new level (name, world), edit, copy, rename, delete. Level settings: name, author, world, falling limit, double jump. Hints (shown after a death, one per section between flags). |
| 16.6 Playability check | `CHECK` runs the same checker the game uses for custom levels (`CustomLevels.problems`): reachable exit, floating spikes, overlaps, checkpoint order ... Problems are listed, drawn as red rings on the level, and a tap goes to the place. **A level with problems cannot be tested or published.** Extra rule: **you must finish your own level once** before you can publish it. Any change that matters for gameplay (not the name, signs or hints) takes the "finished" mark away. |
| 16.7 Share (offline) | `PUBLISH` puts the level in Game Modes > Custom Levels. `COPY SHARE CODE` makes a text code (`TMLVL1:...`) to send in any chat. `IMPORT CODE` checks the code (size, format, playable) and adds the level. Only known parts of a level are taken from a code. |
| 16.8 Report (offline) | `LEVEL LIBRARY`: every custom level on the phone. `REPORT` (5 reasons) saves the report and hides the level. `SHOW AGAIN` undoes it. Imported levels can be deleted. `EDIT A COPY` makes an editable draft of any level (also the samples). |

## Extra tools (second review)
* **Minimap** (bottom left, button `MAP`): the whole level at a glance, tap or drag it to jump anywhere. Long levels are easy to cross.
* **Jump guide** (button `JUMP`): select a block, flag, start or exit and see how far the player can jump from there (green = one jump, blue = double jump if the level allows it). Uses the same physics numbers as the playability check, so you can design gaps by eye.
* **Block magnet**: blocks and block corners snap to the edges of other blocks, so ground pieces fit exactly side by side.
* **Ruler** along the top, **zoom in %**, nicer drawing: traps shown as spikes, saws with teeth, enemies with eyes, doors with a knob, gold corner brackets and big handles for the selection.
* **TEST FROM HERE** (select a flag): plays the level from that flag, to test the end of a long level. It does not count as finishing the level.
* **Level pictures** in My Levels and the Level Library.
* **First time** the editor opens a short help window. Desktop shortcuts: Ctrl+Z / Ctrl+Y undo and redo, Ctrl+S save, Delete removes the selection, Esc deselects.
* **Bug fixed in review (2):** after publishing, a change of only the name, author, signs or hints did not show "CHANGED", so the published file could stay old. The status now looks at the whole level file; the "finished" mark still depends only on gameplay.
* **Bug fixed in review:** if a window opened while a finger was down, the editor could keep a "stuck" finger and later think two fingers were on the screen (endless zoom mode). The canvas now forgets all fingers when a window opens, the game loses focus or the screen is hidden.

## Honest limits
* **Online share and the server side of reports are Phase 17.** Today a report only hides the level on this phone. There is no list of levels from other players yet; levels travel as codes.
* "Finished once" is checked on the phone only. It stops mistakes, not a determined cheater (that needs the online score check of Phase 17).
* The editor draws traps as simple shapes (colour = type, lines and areas show tracks, zones and triggers). The real look is seen with `TEST`.
* A phone has no Godot: this code was written and checked by script, not run on a device. See the checklist below.

## Files
New: `scripts/editor/` - `editor_thumb.gd` (level pictures), `editor_catalog.gd` (what the editor knows about traps and enemies), `editor_model.gd` (the level, undo, handles, export, hash), `editor_canvas.gd` (drawing + fingers), `level_editor.gd` (screen), `editor_home.gd` (My Levels, import, library), `editor_store.gd` (drafts, publish), `editor_session.gd`, `editor_share.gd`, `editor_reports.gd`; `scenes/level_editor.tscn`, `scenes/editor_home.tscn`; `tools/validate_editor.py`, `tools/smoke_editor.gd/.tscn`.
Changed: `mode_manager.gd` (`prepare_editor_test`, `start_editor_test`, `is_editor_test`), `custom_level.gd` (test run), `custom_levels.gd` (`visible_levels`, hidden levels skipped by `next_key`), `modes_screen.gd` (LEVEL EDITOR button, hidden levels), `data/lang/bn.json` (+217 texts), `.github/workflows/build.yml` (2 new steps), `export_presets.cfg` (version 0.15, code 20).

## Checked by the GitHub build
`validate_editor.py` (every trap and enemy setting can be shown, names exist) and `smoke_editor.tscn`: loads all editor scripts, adds every trap and enemy to a level, edits every setting and handle, undo/redo, drives the canvas with fingers (tap, drag, erase, two-finger zoom), drafts / publish / unpublish / share code / import / reports, builds both screens and the settings panel of every trap, enemy and object, and plays a test run to the exit (verifies the level, records nothing). It removes everything it made.

## Please test on the phone (cannot be tested here)
1. Game Modes > Custom Levels > LEVEL EDITOR > NEW LEVEL. Draw ground with BLOCK, put a TRAP, tap SELECT and move it.
2. Two-finger zoom and move feel good? Buttons big enough? (tell me what to change)
3. Drag a yellow dot of a moving saw (track) and of a block (corner).
4. CHECK with the exit removed far away: problem list + red ring + tap goes there.
5. TEST, finish the level, back in the editor: PUBLISH, then play it from Custom Levels.
6. COPY SHARE CODE, paste in a chat, IMPORT CODE (a second phone is best).
7. Close the app while editing, open again: the draft is there.
