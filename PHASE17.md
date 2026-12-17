# Phase 17 - Online features

Server: **Supabase** (Postgres + login). The game talks to it with plain HTTPS (Godot `HTTPRequest`).
Everything is optional: without `data/online_config.json` filled in, the game works offline exactly as before.

| Roadmap | What | Where |
|---|---|---|
| 17.1 | Backend (Supabase) | `supabase/schema.sql`, `supabase/level_limits.sql`, `supabase/SETUP_bn.md` |
| 17.2 | Account: sign up / in / out, password reset, profile, delete account | `scripts/online/online_core.gd`, `account_screen.gd` |
| 17.3 | Cloud save (auto upload, auto download, conflict window) | `online_core.gd` (`_auto_sync_r`), `online_ui.gd` |
| 17.4 | Global + friends leaderboard (friend code, follow) | `leaderboard_screen.gd`, SQL `leaderboard`, `add_friend` |
| 17.5 | Daily challenge ranking | board `daily:<day>` |
| 17.6 | Anti-cheat (server checks the run) | SQL `submit_run`, `level_limits`, `run_log` |
| 17.7 | Weekly ranking, overall ranking, fastest / fewest deaths per level | boards `week:`, `overall`, `time:`, `deaths:` |
| 16.7/16.8 (online) | Share levels, browse, like, report (3 reports hide) | `online_levels_screen.gd`, SQL `share_level` ... |

## How it fits in
* Autoload `Online` (`online_core.gd`). It watches the game like Phase 13: when a level exit is reached it queues the score; when the main menu opens it checks the cloud save.
* Scores wait in `user://trap_master_online.json` when there is no internet and go out later. After the first sign in the best runs already on the phone are sent too.
* The game only calls server functions (`/rest/v1/rpc/<name>`). All tables are locked by Row Level Security; the functions check who is calling.
* Only the public `anon` key is in the game. `tools/validate_online.py` fails the build if a `service_role` key shows up.

## Score check (17.6)
The game sends time, deaths and a short summary of the recording of the run (samples, length, end position, biggest jump). The server refuses: not signed in, impossible time (below half of the solver time of the level), a recording longer than the time, more than one score per 2 s or 600 a day. It *flags* (keeps, hides until approved): no recording, wrong number of samples, a jump of more than 900 px, an end more than 450 px from the exit. This stops casual cheating; a determined cheater who rebuilds the protocol cannot be stopped without running the game on the server.

## Tests
* `python3 tools/validate_online.py` - config, SQL functions vs. calls, error texts, scenes, level limits.
* `tools/smoke_online.tscn` - scripts, helpers, screens, an unreachable server, the queue.
* The SQL was run and tested on a real PostgreSQL 16 with a stub of Supabase's `auth` schema (users, profiles, runs, flagged runs, boards, friends, levels, likes, reports, account delete, roles anon / authenticated).
