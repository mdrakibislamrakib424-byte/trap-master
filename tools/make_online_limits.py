#!/usr/bin/env python3
"""Writes supabase/level_limits.sql: for every official level the fastest time the server accepts
(half of the time the computer solver needs) and where the start and the exit are.
Run again when a level changes or when new levels (41-100) are added:
    python3 tools/make_online_limits.py
For new levels add the solver time (from `python3 tools/solve_rooms.py N`) to SOLVER_SECONDS."""
import glob, json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CELL = 48
FACTOR = 0.5            # a human cannot beat the solver by more than half
MIN_FLOOR_MS = 1500

# seconds of the best run found by tools/solve_rooms.py
SOLVER_SECONDS = {
    1: 9.5, 2: 11.1, 3: 12.0, 4: 11.9, 5: 12.6, 6: 15.9, 7: 16.1, 8: 18.1, 9: 16.9, 10: 17.5,
    11: 18.5, 12: 17.1, 13: 16.4, 14: 20.6, 15: 21.6, 16: 12.8, 17: 16.6, 18: 17.6, 19: 19.7, 20: 38.5,
    21: 20.5, 22: 24.5, 23: 22.2, 24: 8.3, 25: 38.6, 26: 23.9, 27: 29.9, 28: 27.8, 29: 29.7, 30: 28.9,
    31: 12.0, 32: 14.0, 33: 15.5, 34: 13.6, 35: 13.2, 36: 11.0, 37: 13.4, 38: 13.9, 39: 16.4, 40: 25.1,
    41: 28.8, 42: 25.9, 43: 29.3, 44: 28.8, 45: 25.8,
    46: 31.4, 47: 28.1, 48: 32.5, 49: 29.9, 50: 31.4,
    51: 18.4, 52: 32.7, 53: 31.8, 54: 30.7, 55: 28.9,
    56: 34.0, 57: 29.1, 58: 39.9, 59: 30.8, 60: 38.1,
    61: 32.4, 62: 30.8, 63: 37.2, 64: 34.1, 65: 33.8,
    66: 32.7, 67: 34.1, 68: 35.5, 69: 34.5, 70: 39.3,
    71: 43.5, 72: 42.9, 73: 40.9, 74: 45.2, 75: 39.3,
    76: 43.9, 77: 40.4, 78: 52.9, 79: 46.2, 80: 48.1,
    81: 37.4, 82: 44.8, 83: 42.2, 84: 44.5, 85: 47.8,
    86: 45.6, 87: 44.0, 88: 49.9, 89: 58.7, 90: 61.4,
    91: 52.2, 92: 56.4, 93: 55.5, 94: 46.3, 95: 61.8,
    96: 60.5, 97: 48.6, 98: 57.4, 99: 71.1, 100: 59.1,
    101: 67.6, 102: 78.4, 103: 75.2, 104: 70.4, 105: 61.4, 106: 83.3, 107: 69.9, 108: 87.2, 109: 78.4, 110: 85.5,
}

rows = []
for path in sorted(glob.glob(os.path.join(ROOT, "data/levels/level_*.json"))):
    num = int(re.search(r"level_(\d+)\.json", path).group(1))
    if num > 110:
        continue
    data = json.load(open(path, encoding="utf-8"))
    spawn = exit_ = None
    for r, line in enumerate(data.get("map", [])):
        for c, ch in enumerate(line):
            if ch == "P" and spawn is None:
                spawn = (c * CELL + 24, r * CELL + CELL)
            elif ch == "D" and exit_ is None:
                exit_ = (c * CELL + 24, r * CELL + CELL)
    if "spawn" in data:
        spawn = tuple(data["spawn"])
    if "exit" in data:
        exit_ = tuple(data["exit"])
    secs = SOLVER_SECONDS.get(num)
    if secs is None:
        print("no solver time for level", num, "- skipped (the server uses a general limit)")
        continue
    min_ms = max(MIN_FLOOR_MS, int(secs * 1000 * FACTOR))
    ex, ey = exit_ if exit_ else (None, None)
    sx, sy = spawn if spawn else (None, None)
    f = lambda v: "null" if v is None else str(int(v))
    rows.append("  (%d, %d, %s, %s, %s, %s)" % (num, min_ms, f(sx), f(sy), f(ex), f(ey)))

sql = ("-- Made by tools/make_online_limits.py - do not edit by hand.\n"
       "-- level, fastest accepted time (ms), start x/y, exit x/y\n"
       "insert into public.level_limits (level, min_ms, start_x, start_y, exit_x, exit_y) values\n"
       + ",\n".join(rows) +
       "\non conflict (level) do update set min_ms = excluded.min_ms, start_x = excluded.start_x,\n"
       "  start_y = excluded.start_y, exit_x = excluded.exit_x, exit_y = excluded.exit_y;\n")
open(os.path.join(ROOT, "supabase/level_limits.sql"), "w").write(sql)
print("wrote supabase/level_limits.sql with", len(rows), "levels")
