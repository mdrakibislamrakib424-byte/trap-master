# Phase 14 - Game Modes: technical notes

## Design rules
- Additive only: every Phase 14 file is new. The only edit to an existing file is the body of
  `_on_game_modes()` in `main_menu.gd` (one line) and one extra step in `build.yml`.
- No autoload, no `project.godot` change. `ModeManager`, `ModeRecords`, `ModeUI`, `EndlessChunks`
  are static scripts used through `preload`.
- The adventure save (`GameData`) is never written by a mode, except one-time rewards through
  `GameData.claim_boss_reward()` (guarded with `has_method`, switchable in `modes.json`).
- Modes reuse the real scenes: `speedrun_level.gd` extends `level_runner.gd`, `endless_run.gd` and
  `boss_rush.gd` extend `level_base.gd`. They only override the virtual hooks
  (`_uses_lives`, `_uses_save`, `_counts_stats`, `_lose_life`, `_quit_scene`, `_world_id`, `_blocks`, ...).

## Files
| File | Job |
|---|---|
| `mode_manager.gd` | mode registry (`data/modes.json`), unlock rules (`GameData.is_unlocked`), scene paths, run state, start functions |
| `mode_records.gd` | own save file with atomic write + backup + sanitising; `export_dict/import_dict/reset_all` for Phase 12 |
| `mode_ui.gd` | time format, stat tiles, result windows |
| `endless_chunks.gd` | section library, deterministic weighted pick, tier ramp |
| `modes_screen.gd` | the Game Modes screen (cards, details, level / world pickers) |
| `speedrun_level.gd` | speedrun rules; clock = all attempts; world run goes scene by scene |
| `endless_run.gd` | streaming course: builds ahead, frees behind, back wall, lives, checkpoints, records |
| `boss_rush.gd` | one boss per scene in the boss-room arena, themed by the boss' world |
| `custom_levels.gd` | finds / checks / saves custom level files (samples + `user://custom_levels`), same playability rules as `tools/validate_levels.py` |
| `custom_level.gd` | plays a custom level: level scene with no lives, no save, no rewards, best time in `ModeRecords` |

## Custom levels
Moving traps keep the exact speed written in the file (the 1.15x boost of real levels >= 4 is not applied): `custom_level.gd` runs
the level scene as level number 3. The sample levels are built from the endless sections by `tools/make_custom_samples.py`.

## Endless sections
`tools/make_endless_chunks.py` writes `data/endless_chunks.json` (34 entries: start, rest, 32 obstacle sections in tiers 1-5).
Every section starts and ends on the floor with >= 240 px safe margin, uses trap types and parameters that exist in the real
levels, and can be crossed with run + single jump. `tools/validate_modes.py` checks all of that. To add a section: add it to
the generator, run it, run the validator.

## Hooks for later phases
- Phase 13 (achievements / daily): `ModeManager.start_endless(seed)` builds the same course for the same seed (daily challenge).
  Result data: `ModeRecords.*` getters. Rewards: edit `rewards` in `modes.json`.
- Phase 16 (editor): the player side is done. The editor only has to build a level Dictionary, call `CustomLevels.problems(data)`
  (list of everything wrong, empty = playable) and `CustomLevels.save_user_level(name, data)`; the level then shows up in
  Custom Levels. "Test my level" = `ModeManager.start_custom("user:<name>")`. Level format = `data/levels/level_NN.json`
  without `map` / `boss`. Custom levels give no coins / XP on purpose (an easy level could be farmed).
- Phase 17 (online): `submit_*` functions in `mode_records.gd` return what changed; upload from there.

## Checks
- `python3 tools/validate_modes.py` (no Godot needed)
- `godot --headless --fixed-fps 60 res://tools/smoke_modes.tscn` (CI step added by `tools/apply_phase14.py`)
