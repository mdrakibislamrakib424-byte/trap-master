# v0.12: Level 1-10 (maze)

- Levels 1-10 are longer mazes: 48 cells wide (1-5) and 64 cells wide (6-10). The camera follows.
- Spike rows: some show from the start, most are hidden and shoot up when you come near.
- Sudden saw (`flash_saw`): now a visible blade, 1000 px/s, coming from ahead. Same plate, can be jumped.
  This also applies to levels 11-20, endless and custom levels.
- Levels 6-10 keep their old tricks (lying door, portal, blinking platforms, rocks, monsters,
  fake flag and safe zone, crushers, arcs).
- Build the maps: `python3 tools/make_rooms.py`, check they can be beaten: `python3 tools/solve_rooms.py`.
  The check does not simulate falling rocks and time bombs, and it does not replace playing on a phone.
