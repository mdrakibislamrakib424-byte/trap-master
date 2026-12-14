#!/usr/bin/env python3
"""Builds data/endless_chunks.json: the sections the Endless mode is made of (Phase 14).

Every section is a flat piece of course. It starts and ends on the floor (y = 600) with at
least MARGIN pixels of safe floor before the first danger and after the last one, so two
sections can be glued together in any order and the checkpoints stay safe.
All traps use the same y positions and parameters as the real levels 6-20, so their
behaviour is already known to be fair.

  tier 1 = easy ... tier 5 = hard. The Endless mode unlocks one more tier every few sections.

Run:   python3 tools/make_endless_chunks.py
Check: python3 tools/validate_modes.py
"""
import json
import os

FLOOR_Y = 600
MARGIN = 240
OUT = os.path.join(os.path.dirname(__file__), "..", "data", "endless_chunks.json")


def floor(width, pits=()):
    """Floor blocks for a section of `width`, with pits [(x0, x1), ...]."""
    blocks, x = [], 0
    for a, b in sorted(pits):
        if a > x:
            blocks.append([x, FLOOR_Y, a - x, 500])
        x = b
    if x < width:
        blocks.append([x, FLOOR_Y, width - x, 500])
    return blocks


def trap(kind, x, y=FLOOR_Y, **params):
    t = {"type": kind, "pos": [x, y]}
    if params:
        t["params"] = params
    return t


def enemy(kind, x, y=FLOOR_Y, **params):
    e = {"type": kind, "pos": [x, y]}
    if params:
        e["params"] = params
    return e


def chunk(cid, family, tier, width, blocks=None, spikes=None, traps=None, enemies=None, pits=(), signs=None):
    return {
        "id": cid, "family": family, "tier": tier, "width": width,
        "blocks": blocks if blocks is not None else floor(width, pits),
        "spikes": spikes or [], "traps": traps or [], "enemies": enemies or [], "signs": signs or [],
    }


def build():
    c = []
    # ------------------------------------------------------------ tier 1
    c.append(chunk("spikes_2", "spikes", 1, 900, spikes=[[440, FLOOR_Y, 2]]))
    c.append(chunk("hidden_pair", "hidden", 1, 960, traps=[trap("hidden_spike", 470, count=2)]))
    c.append(chunk("saw_lane", "saw", 1, 1100, traps=[trap("moving_saw", 380, 574, to=[300, 0], speed=220)]))
    c.append(chunk("hop_gap", "gap", 1, 1000, pits=[(430, 570)]))
    c.append(chunk("low_wall", "block", 1, 1000, blocks=floor(1000) + [[450, 536, 100, 64]]))
    c.append(chunk("spikes_3", "spikes", 1, 1000, spikes=[[420, FLOOR_Y, 3]]))
    # ------------------------------------------------------------ tier 2
    c.append(chunk("sudden_wall", "wall", 2, 1000, traps=[trap("sudden_wall", 500)]))
    c.append(chunk("laser_pair", "laser", 2, 1200, traps=[
        trap("laser_trap", 480, 350, dir="down", length=250, phase=0.0),
        trap("laser_trap", 780, 350, dir="down", length=250, phase=1.4)]))
    c.append(chunk("falling_rock", "rock", 2, 1000, traps=[trap("falling_rock", 500, 150)]))
    c.append(chunk("moving_wall", "wall", 2, 1200, traps=[trap("moving_wall", 440, 504, to=[300, 0], speed=140)]))
    c.append(chunk("monster", "monster", 2, 1100, traps=[trap("monster_trap", 560)]))
    c.append(chunk("blink_bridge", "blink", 2, 1700, pits=[(800, 1520)], traps=[
        trap("disappearing_platform", 840, phase=0.0), trap("disappearing_platform", 1010, phase=1.0),
        trap("disappearing_platform", 1180, phase=2.0), trap("disappearing_platform", 1350, phase=0.0)]))
    c.append(chunk("twin_gap", "gap", 2, 1300, pits=[(360, 520), (700, 860)]))
    # ------------------------------------------------------------ tier 3
    c.append(chunk("moving_spikes", "spikes", 3, 1200, traps=[trap("moving_spikes", 440, count=4, to=[300, 0], speed=170)]))
    c.append(chunk("flash_saw", "saw", 3, 1000, traps=[trap("flash_saw", 500)]))
    c.append(chunk("electric", "electric", 3, 1100, traps=[trap("electric_trap", 420, 578)]))
    c.append(chunk("surprise_saw", "saw", 3, 1300, traps=[trap("surprise_saw", 800, 574)]))
    c.append(chunk("fake_safe", "fake", 3, 1100, traps=[trap("fake_safe_zone", 450, w=200)]))
    c.append(chunk("time_bomb", "bomb", 3, 1100, traps=[trap("time_bomb", 550)]))
    c.append(chunk("crush_pair", "crush", 3, 1300, traps=[trap("crushing_trap", 450, 220), trap("crushing_trap", 750, 220, phase=1.5)]))
    c.append(chunk("hidden3_saw", "combo", 3, 1300, traps=[
        trap("hidden_spike", 400, count=3), trap("moving_saw", 800, 574, to=[160, 0], speed=200)]))
    # ------------------------------------------------------------ tier 4
    c.append(chunk("patroller", "enemy", 4, 1300, enemies=[enemy("patroller", 650)]))
    c.append(chunk("hopper", "enemy", 4, 1300, enemies=[enemy("hopper", 650)]))
    c.append(chunk("flyer", "enemy", 4, 1300, enemies=[enemy("flyer", 650)]))
    c.append(chunk("mimic", "enemy", 4, 1100, enemies=[enemy("mimic_stump", 600)]))
    c.append(chunk("spike_run", "spikes", 4, 1300, spikes=[[420, FLOOR_Y, 2], [760, FLOOR_Y, 3]]))
    c.append(chunk("falling_ceiling", "rock", 4, 1100, traps=[trap("falling_ceiling", 450, 280, w=200, h=40, fall=260)]))
    c.append(chunk("twin_saws", "saw", 4, 1500, traps=[
        trap("moving_saw", 400, 574, to=[300, 0], speed=240), trap("moving_saw", 900, 574, to=[300, 0], speed=240)]))
    # ------------------------------------------------------------ tier 5
    c.append(chunk("gauntlet_a", "combo", 5, 1900, traps=[
        trap("flash_saw", 450), trap("sudden_wall", 850), trap("hidden_spike", 1250, count=2)]))
    c.append(chunk("gauntlet_b", "combo", 5, 1800, traps=[
        trap("time_bomb", 450), trap("falling_rock", 900, 150), trap("hidden_spike", 1250, count=3)]))
    c.append(chunk("mimic_spikes", "combo", 5, 1600, spikes=[[400, FLOOR_Y, 2]], enemies=[enemy("mimic_stump", 900)]))
    c.append(chunk("saw_wall", "combo", 5, 1700, traps=[
        trap("moving_wall", 440, 504, to=[300, 0], speed=150), trap("moving_saw", 950, 574, to=[300, 0], speed=240)]))

    start = chunk("start", "start", 0, 900, signs=[
        [90, 420, "ENDLESS MODE", 30],
        [90, 462, "Run right. A checkpoint comes every few sections.", 20]])
    rest = chunk("rest", "rest", 0, 720, signs=[[250, 440, "CHECKPOINT   +1 LIFE", 22]])
    rest["checkpoint"] = [360, FLOOR_Y]
    return {"version": 1, "margin": MARGIN, "start": start, "rest": rest, "chunks": c}


if __name__ == "__main__":
    data = build()
    with open(OUT, "w") as f:
        json.dump(data, f, indent=1)
        f.write("\n")
    print("wrote %d sections to %s" % (len(data["chunks"]), os.path.normpath(OUT)))
