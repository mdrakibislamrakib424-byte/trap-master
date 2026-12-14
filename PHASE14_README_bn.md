# TRAP MASTER – Phase 14 (Game Modes)  -  v0.10.0

> Ei Phase 14 ekhon puro project e merge kora (install step lagbe na). GAME MODES button, backup/restore, reset, Bangla, Statistics shob jora hoyeche. Niche "Install" ongsho shudhu shurur dokumentation.

Ei zip e Phase 14 er sob code ache. Kono purono feature bad jay ni, sob kichu notun file.

## Ki ki ache

| Mode | Ki kore |
|---|---|
| ADVENTURE | Ager main game. Continue / Select Level eikhan theke kholbe |
| SPEEDRUN | Ekta level ba pura world ghori dhore. Mara gele timer thame na |
| ENDLESS | Cholte cholte notun trap section toiri hoy, joto dur jao toto kothin. Score = meter |
| BOSS RUSH | 5 ta boss porpor, 5 life, prottek boss er por 1 life heal |
| CUSTOM LEVELS | Sample level + player er toiri level khela jay. Unlimited retry, best time save hoy, coin/XP nai (coin farm kora jabe na) |

Unlock rule: Speedrun ar Custom Levels = Level 1 shesh. Endless = Level 5 shesh. Boss Rush = Root Golem (Level 20) hurano.

### Custom Levels kivabe kaj kore
- 4 ta sample level sathe ache (`data/custom_levels/`): First Steps, Trap Alley, Pit Parade, Devil's Gauntlet.
- Player er level `user://custom_levels/` folder e `.json` file hisebe thake. Level Editor (Phase 16) ekhane save korbe: `CustomLevels.save_user_level(name, data)`.
- Prottek file khelar age check hoy (exit e pouchano jay kina, spawn e trap nai, trap er nam/setting thik kina, size limit). Bhanga file list e kharap karon soho dekhay, kintu game crash kore na.
- Level Editor e "publish hobe na jodi impossible" er jonno ekei check: `CustomLevels.problems(data)` (shob problem er list dey).

## Install (3 ta step, ekta ekta kore)

1. Zip er sob folder (`data`, `scenes`, `scripts`, `tools`) tomar project e copy koro. Kono file replace hobe na, sob notun.
2. Main menu er GAME MODES button jora lagbe. Ekta line bodlate hobe:
   - Terminal / Codespaces e: `python3 tools/apply_phase14.py` (eta main_menu.gd er ek line ar build.yml e smoke step jure dey)
   - Ba hat diye: `scripts/main_menu.gd` e `_on_game_modes()` er vitor e ei line likho:
     `SceneManager.change_scene("res://scenes/modes.tscn")`
   - Ba `optional_full_files/main_menu.gd` use koro (Phase 12/13 er kaj merge howar age hole)
3. GitHub e push koro. Build + smoke test cholbe. Fail hole log ta amake pathao.

## Notun file

- `data/modes.json`, `data/endless_chunks.json`
- `data/custom_levels/` (4 sample level + index.json)
- `scripts/modes/` (mode_manager, mode_records, mode_ui, endless_chunks, modes_screen, speedrun_level, endless_run, boss_rush, custom_levels, custom_level)
- `scenes/modes.tscn`, `speedrun_level.tscn`, `endless.tscn`, `boss_rush.tscn`, `custom_level.tscn`
- `tools/validate_modes.py`, `make_endless_chunks.py`, `make_custom_samples.py`, `smoke_modes.gd/.tscn`, `apply_phase14.py`

## Phase 12 / 13 er jon er jonno

- Phase 14 `game_data.gd` e hat dey ni. Mode record alada file e save hoy (`user://trap_master_modes.json`).
- `main_menu.gd` e shudhu `_on_game_modes()` bodlay. Oi function e onno keu hat dio na.
- Phase 12 Save Backup/Restore e mode record dhorte: `ModeRecords.export_dict()` / `ModeRecords.import_dict(d)`.
- Reset Progress e mode record muchte: `ModeRecords.reset_all()`.
- Statistics screen e dekhate: `ModeRecords.speedrun_level(n)`, `speedrun_world(w)`, `endless_stats()`, `boss_rush_stats()`.
- Reward (coins/XP) `modes.json` e `rewards_enabled` diye on/off. Phase 13 er sathe mele na hole `false` koro.

## Phone e test checklist

1. Menu > GAME MODES kholo. 5 ta card dekha jabe, locked gulo te "LOCKED" ar kivabe unlock hobe lekha thakbe.
2. Speedrun > SINGLE LEVEL: ekta level khelo, mara jao, timer cholte thakbe. Shesh e record dekhabe.
3. Speedrun > WORLD RUN: level por level jabe, prottek level er por split dekhabe.
4. Endless: 2-3 minute khelo. Checkpoint e +1 life. Game over e distance + best dekhabe.
5. Boss Rush: boss mere NEXT BOSS chapo. Boss er world onujayi background/music bodlabe.
6. Custom Levels > PLAY CUSTOM LEVELS: 4 ta sample dekha jabe, ekta khelo, shesh e NEXT LEVEL / PLAY AGAIN.
7. Menu te fire jao, Continue level ager moto-i ache kina dekho (Speedrun/Endless/Rush Continue bodlay na).

## Sotorkota

Ami ei environment e Godot chalate pari ni, tai game ta ekbar o run kore dekhte pari ni. Ja korechi:
`validate_modes.py` diye data + code check (API name, super call, type inference). Tomar ager sob validator (levels, rooms, bosses, audio) o pass kore. Ar CI te `smoke_modes` bose geche, ota asol Godot diye sob mode chalabe.
Prothom build e kono error ashle log ta pathao, ami thik kore dibo.
