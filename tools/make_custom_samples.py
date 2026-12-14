#!/usr/bin/env python3
"""Builds the sample levels of the Custom Levels mode (Phase 14.5):
data/custom_levels/sample_01.json ... and data/custom_levels/index.json.

The levels are put together from the sections of tools/make_endless_chunks.py, which are
checked to be beatable and to keep a safe margin around every danger, so the samples are
fair by construction. tools/validate_modes.py checks the finished files again.

Run:   python3 tools/make_custom_samples.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import make_endless_chunks as mk  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "data", "custom_levels")
LEAD_IN = 700          # plain floor before the first section
TAIL = 700             # plain floor after the last section, the exit stands on it
FLOOR_LEFT = -400

HINTS = {
    "spikes": "Spikes never move. Jump early and high.",
    "hidden": "The floor hides spikes. Jump before you reach the spot.",
    "saw": "Watch the saw once, then run through the gap.",
    "gap": "A short run-up is enough for this jump.",
    "block": "Step up, do not run into it.",
    "wall": "A wall can slam shut. Move on or jump over.",
    "laser": "Lasers blink. Wait for the dark phase.",
    "rock": "Rocks fall when you pass under them. Run!",
    "monster": "The monster wakes when you come close.",
    "blink": "The platforms blink. Do not stop on them.",
    "electric": "The spark is timed. Jump when it is gone.",
    "fake": "A safe zone is not always safe. Keep moving.",
    "bomb": "The bomb is slow. Run past it.",
    "crush": "Count the crushers. Go in between.",
    "combo": "Two traps in a row. Land, then jump again.",
    "enemy": "Jump on the enemy's path, not into it.",
}

SAMPLES = [
    ("sample_01", "First Steps", 1, ["spikes_2", "hidden_pair", "hop_gap", "saw_lane", "low_wall", "spikes_3", "monster"]),
    ("sample_02", "Trap Alley", 2, ["sudden_wall", "laser_pair", "falling_rock", "moving_wall", "blink_bridge", "flash_saw", "electric"]),
    ("sample_03", "Pit Parade", 4, ["twin_gap", "blink_bridge", "hop_gap", "moving_spikes", "twin_gap", "saw_lane", "spike_run"]),
    ("sample_04", "Devil's Gauntlet", 5, ["fake_safe", "time_bomb", "crush_pair", "hidden3_saw", "patroller", "falling_ceiling", "twin_saws", "gauntlet_a"]),
]


def merge_floors(blocks):
    """Joins blocks of the same height that touch, so a level has few blocks."""
    blocks = sorted(blocks, key=lambda b: (b[1], b[3], b[0]))
    out = []
    for b in blocks:
        if out and out[-1][1] == b[1] and out[-1][3] == b[3] and out[-1][0] + out[-1][2] == b[0]:
            out[-1][2] += b[2]
        else:
            out.append(list(b))
    return out


def build(stem, name, world, ids, by_id):
    blocks = [[FLOOR_LEFT, mk.FLOOR_Y, LEAD_IN - FLOOR_LEFT, 500]]
    spikes, traps, enemies, signs, checkpoints, hints = [], [], [], [], [], []
    signs.append({"pos": [40, 440], "text": name, "size": 30})
    x = LEAD_IN
    for i, cid in enumerate(ids):
        c = by_id[cid]
        for b in c["blocks"]:
            blocks.append([x + b[0], b[1], b[2], b[3]])
        for sp in c["spikes"]:
            spikes.append([x + sp[0]] + sp[1:])
        for t in c["traps"]:
            nt = {"type": t["type"], "pos": [x + t["pos"][0], t["pos"][1]]}
            if "params" in t:
                nt["params"] = t["params"]
            traps.append(nt)
        for e in c["enemies"]:
            ne = {"type": e["type"], "pos": [x + e["pos"][0], e["pos"][1]]}
            if "params" in e:
                ne["params"] = e["params"]
            enemies.append(ne)
        # like in the real levels: the checkpoints only choose the hint (hint 0 = before the first one)
        if i > 0:
            checkpoints.append([x + 100, mk.FLOOR_Y])
        hints.append(HINTS.get(c["family"], "Watch the trap, then move."))
        x += c["width"]
    blocks.append([x, mk.FLOOR_Y, TAIL, 500])
    exit_x = x + TAIL - 350
    level = {
        "name": name, "author": "TRAP MASTER", "world": world,
        "bounds": [-448, -896, exit_x + 600 + 448, 2048],
        "kill_y": 1000, "spawn": [60, mk.FLOOR_Y], "exit": [exit_x, mk.FLOOR_Y], "max_tier": 1,
        "blocks": merge_floors(blocks), "spikes": spikes, "checkpoints": checkpoints,
        "traps": traps, "enemies": enemies, "signs": signs, "hints": hints,
    }
    return level


if __name__ == "__main__":
    data = mk.build()
    by_id = {c["id"]: c for c in data["chunks"]}
    os.makedirs(OUT, exist_ok=True)
    names = []
    for stem, name, world, ids in SAMPLES:
        level = build(stem, name, world, ids, by_id)
        with open(os.path.join(OUT, stem + ".json"), "w") as f:
            json.dump(level, f, indent=1)
            f.write("\n")
        names.append(stem + ".json")
        print("%s  %-18s %2d sections, exit at x=%d" % (stem, name, len(ids), level["exit"][0]))
    with open(os.path.join(OUT, "index.json"), "w") as f:
        json.dump({"levels": names}, f, indent=1)
        f.write("\n")
