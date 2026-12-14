#!/usr/bin/env python3
"""Checks everything Phase 14 (Game Modes) is made of, without starting Godot.

  1. data/modes.json         - modes, unlock rules, boss ids, reward numbers
  2. data/endless_chunks.json - every Endless section must be beatable and safe:
       - starts and ends on the floor, safe floor before and after every danger
       - the end can be reached from the start with run + single jump
       - only known traps / enemies with known parameters
  3. scenes and scripts      - every file the modes need exists, scenes point to real scripts
  4. scripts/modes/*.gd      - static code check: tabs, brackets, calls to other scripts
       (GameData.x, SceneManager.x, UIKit.x ...) must exist, `super.x()` must exist in the parent

Usage (from the project folder):  python3 tools/validate_modes.py
Exit code 1 when a problem is found.
"""
import glob
import json
import math
import os
import re
import sys
from collections import deque

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
problems = []


def bad(msg):
    problems.append(msg)
    print("  FAIL", msg)


def load(rel):
    path = os.path.join(ROOT, rel)
    try:
        with open(path) as f:
            return json.load(f)
    except Exception as e:  # noqa
        bad("%s: cannot read (%s)" % (rel, e))
        return None


# ---------------------------------------------------------------- movement model (same as validate_levels.py)
RUN, G_UP, G_DOWN = 340.0, 2100.0, 2730.0
H1 = 740.0 ** 2 / (2 * G_UP)
T1 = 740.0 / G_UP
SAFE = 0.85
MAX_RISE = 104.0
LANDING_FLOOR = 150.0            # floor needed after the last pit (the next section adds its own safe margin)


def reach_distance(rise):
    if H1 - rise < 0:
        return -1.0
    return SAFE * RUN * (T1 + math.sqrt(2 * (H1 - rise) / G_DOWN))


def can_reach(a, b):
    gap = max(0.0, b[0] - a[1], a[0] - b[1])
    rise = a[2] - b[2]
    return rise <= MAX_RISE and gap <= reach_distance(rise)


def surfaces(blocks, traps):
    segs = [[x, x + w, y] for x, y, w, h in blocks]
    for t in traps:
        if t["type"] == "disappearing_platform":
            p = t.get("params", {})
            segs.append([t["pos"][0], t["pos"][0] + p.get("w", 128), t["pos"][1]])
    segs.sort(key=lambda s: (s[2], s[0]))
    merged = []
    for s in segs:
        if merged and merged[-1][2] == s[2] and s[0] <= merged[-1][1] + 0.5:
            merged[-1][1] = max(merged[-1][1], s[1])
        else:
            merged.append(list(s))
    return merged


def surface_at(surfs, x, y):
    for i, s in enumerate(surfs):
        if s[0] - 1 <= x <= s[1] + 1 and abs(s[2] - y) <= 2:
            return i
    return -1


def danger_interval(t):
    x = t["pos"][0]
    p = t.get("params", {})
    ty = t["type"]
    if ty == "fake_door": return x - 110, x + 64 + 110
    if ty == "fake_exit": return x - 90, x + 90
    if ty == "fake_checkpoint": return x - 80, x + 80
    if ty == "teleport_trap": return x - 30, x + 30
    if ty == "visit_trap": return x - 30, x + 250
    if ty == "invisible_trap": return x, x + 32 * p.get("count", 4)
    if ty in ("hidden_spike", "sudden_spike"):
        m = p.get("trigger_margin", 40 if ty == "sudden_spike" else 110)
        return x - m, x + 32 * p.get("count", 2 if ty == "sudden_spike" else 3) + m
    if ty == "fake_safe_zone": return x, x + p.get("w", 200)
    if ty == "time_bomb": return x - 170, x + 170
    if ty == "moving_saw": return x - 26, x + max(0, p.get("to", [260, 0])[0]) + 26
    if ty == "moving_wall": return x, x + p.get("to", [320, 0])[0] + p.get("w", 40)
    if ty == "laser_trap": return x - 10, x + 10
    if ty == "electric_trap": return x, x + p.get("length", 240)
    if ty == "crushing_trap": return x, x + p.get("w", 130)
    if ty in ("falling_rock", "falling_trap"): return x - 70, x + 70
    if ty == "falling_ceiling": return x - 20, x + p.get("w", 200) + 20
    if ty in ("monster_trap", "surprise_monster"): return x - 170, x + 44 + 170
    if ty == "moving_spikes": return x, x + p.get("to", [300, 0])[0] + 32 * p.get("count", 4)
    if ty == "flash_saw": return x, x + p.get("w", 72)
    if ty == "sudden_wall": return x - 120, x + p.get("w", 40)
    if ty == "surprise_saw": return x - 446, x + 26
    return None


# ---------------------------------------------------------------- 1. modes.json
def check_modes():
    print("data/modes.json")
    d = load("data/modes.json")
    if d is None:
        return
    bosses = load("data/bosses.json") or {"bosses": []}
    boss_ids = [b["id"] for b in bosses["bosses"]]
    ids = [m.get("id") for m in d.get("modes", [])]
    for need in ("adventure", "speedrun", "endless", "boss_rush", "custom"):
        if need not in ids:
            bad("modes.json: mode '%s' is missing" % need)
    if len(set(ids)) != len(ids):
        bad("modes.json: duplicate mode id")
    for m in d.get("modes", []):
        for key in ("id", "name", "tagline", "description", "color", "unlock", "available"):
            if key not in m:
                bad("modes.json: mode %s has no '%s'" % (m.get("id"), key))
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", str(m.get("color", ""))):
            bad("modes.json: mode %s has a bad colour" % m.get("id"))
        rule = m.get("unlock", {})
        if rule.get("type") not in ("free", "level", "boss", "stars", "coins"):
            bad("modes.json: mode %s has an unknown unlock type" % m.get("id"))
        if rule.get("type") != "free" and "locked_text" not in m:
            bad("modes.json: mode %s is lockable but has no locked_text" % m.get("id"))
        if rule.get("type") == "boss":
            badges = {b["defaults"]["reward"]["badge"] for b in bosses["bosses"]}
            if rule.get("value") not in badges:
                bad("modes.json: mode %s needs an unknown badge %s" % (m.get("id"), rule.get("value")))
    br = d.get("boss_rush", {})
    for b in br.get("order", []):
        if b not in boss_ids:
            bad("modes.json: boss_rush uses an unknown boss '%s'" % b)
        if b not in br.get("hints", {}):
            bad("modes.json: boss_rush has no hint for '%s'" % b)
    if not br.get("order"):
        bad("modes.json: boss_rush has no bosses")
    en = d.get("endless", {})
    if not (1 <= en.get("start_lives", 0) <= en.get("max_lives", 0) <= 5):
        bad("modes.json: endless lives must satisfy 1 <= start <= max <= 5 (the HUD shows 5 hearts)")
    if not (1 <= br.get("start_lives", 0) <= br.get("max_lives", 0) <= 5):
        bad("modes.json: boss_rush lives must satisfy 1 <= start <= max <= 5")
    last = 0
    for r in en.get("rewards", []):
        if r["meters"] <= last:
            bad("modes.json: endless rewards must be sorted by meters")
        last = r["meters"]
    if en.get("px_per_meter", 0) <= 0 or en.get("ahead_px", 0) < 2000 or en.get("behind_px", 0) < 1500:
        bad("modes.json: endless ahead_px must be >= 2000 and behind_px >= 1500")


# ---------------------------------------------------------------- 2. endless chunks
def check_chunks():
    print("data/endless_chunks.json")
    d = load("data/endless_chunks.json")
    traps_def = {t["id"]: t for t in (load("data/traps.json") or {"traps": []})["traps"]}
    enemy_def = {e["id"]: e for e in (load("data/enemies.json") or {"enemies": []})["enemies"]}
    if d is None:
        return
    margin = d.get("margin", 240)
    chunks = d.get("chunks", [])
    seen = set()
    tiers = set()
    for c in chunks + [d["start"], d["rest"]]:
        cid = c.get("id")
        tag = "chunk '%s'" % cid
        if cid in seen:
            bad("%s: duplicate id" % tag)
        seen.add(cid)
        w = c["width"]
        tiers.add(c["tier"])
        blocks = c["blocks"]
        traps = c.get("traps", [])
        surfs = surfaces(blocks, traps)
        # blocks inside the section, no overlap
        for i, b in enumerate(blocks):
            if b[0] < 0 or b[0] + b[2] > w:
                bad("%s: block %s leaves the section" % (tag, b))
            for j in range(i + 1, len(blocks)):
                o = blocks[j]
                if b[0] < o[0] + o[2] and o[0] < b[0] + b[2] and b[1] < o[1] + o[3] and o[1] < b[1] + b[3]:
                    bad("%s: blocks overlap: %s and %s" % (tag, b, o))
        # starts and ends on the floor
        s_i, e_i = surface_at(surfs, 1, 600), surface_at(surfs, w - 1, 600)
        if s_i < 0 or e_i < 0:
            bad("%s: must start and end on the floor (y=600)" % tag)
        else:
            reach = {s_i}
            q = deque([s_i])
            while q:
                i = q.popleft()
                for j in range(len(surfs)):
                    if j not in reach and can_reach(surfs[i], surfs[j]):
                        reach.add(j)
                        q.append(j)
            if e_i not in reach:
                bad("%s: the end cannot be reached with run + single jump" % tag)
        # pits: clear floor before and after
        floors = sorted([s for s in surfs if s[2] == 600], key=lambda s: s[0])
        for a, b in zip(floors, floors[1:]):
            gap = b[0] - a[1]
            if gap > 0 and (a[1] < margin or b[0] > w - LANDING_FLOOR):
                bad("%s: pit at %d-%d leaves too little floor before or after it" % (tag, a[1], b[0]))
            if gap > reach_distance(0.0) - 15 and not any(t["type"] == "disappearing_platform" for t in traps):
                bad("%s: pit of %d px is too wide for a plain jump" % (tag, gap))
        # dangers inside the safe margin
        zones = []
        for t in traps:
            ty = t["type"]
            if ty not in traps_def:
                bad("%s: unknown trap '%s'" % (tag, ty))
                continue
            allowed = set(traps_def[ty].get("defaults", {}).keys())
            for k in t.get("params", {}):
                if k not in allowed:
                    bad("%s: trap %s has an unknown parameter '%s'" % (tag, ty, k))
            iv = danger_interval(t)
            if iv:
                zones.append((iv[0], iv[1], ty))
            elif ty != "disappearing_platform":
                bad("%s: trap %s has no known danger area, add it to danger_interval()" % (tag, ty))
            if ty in ("hidden_spike", "sudden_spike", "fake_safe_zone", "time_bomb", "monster_trap", "moving_spikes", "flash_saw"):
                if surface_at(surfs, t["pos"][0] + 8, t["pos"][1]) < 0:
                    bad("%s: trap %s at %s is not on the floor" % (tag, ty, t["pos"]))
        for sp in c.get("spikes", []):
            zones.append((sp[0], sp[0] + 32 * sp[2], "spikes"))
            if surface_at(surfs, sp[0] + 16, sp[1]) < 0:
                bad("%s: spikes %s are floating" % (tag, sp))
        for e in c.get("enemies", []):
            if e["type"] not in enemy_def:
                bad("%s: unknown enemy '%s'" % (tag, e["type"]))
            for k in e.get("params", {}):
                if k not in enemy_def.get(e["type"], {}).get("defaults", {}):
                    bad("%s: enemy %s has an unknown parameter '%s'" % (tag, e["type"], k))
            zones.append((e["pos"][0] - 160, e["pos"][0] + 160, e["type"]))
        for lo, hi, ty in zones:
            if lo < margin or hi > w - margin:
                bad("%s: %s danger area %d..%d is inside the %d px safe margin (width %d)" % (tag, ty, lo, hi, margin, w))
        # signs and checkpoint
        cp = c.get("checkpoint")
        if cp and surface_at(surfs, cp[0], cp[1]) < 0:
            bad("%s: checkpoint %s is not on the floor" % (tag, cp))
        if c["id"] not in ("start", "rest") and not (zones or [s for s in surfs if s[2] != 600] or len(floors) > 1):
            bad("%s: has no obstacle at all" % tag)
    for t in (1, 2, 3, 4, 5):
        if t not in tiers:
            bad("endless_chunks.json: no section of tier %d" % t)
    print("  %d sections checked" % (len(chunks) + 2))


# ---------------------------------------------------------------- 2b. sample custom levels
STANDING = ("hidden_spike", "sudden_spike", "invisible_trap", "fake_door", "fake_exit", "fake_checkpoint", "fake_safe_zone",
            "time_bomb", "monster_trap", "teleport_trap", "moving_spikes", "flash_saw")


def reach_distance_tier(rise, tier):
    h1 = 740.0 ** 2 / (2 * G_UP)
    h, t_up = h1, 740.0 / G_UP
    if tier >= 2:
        h, t_up = h1 + 680.0 ** 2 / (2 * G_UP), t_up + 680.0 / G_UP
    if h - rise < 0:
        return -1.0
    return SAFE * RUN * (t_up + math.sqrt(2 * (h - rise) / G_DOWN))


def can_reach_tier(a, b, tier):
    gap = max(0.0, b[0] - a[1], a[0] - b[1])
    rise = a[2] - b[2]
    return rise <= (104.0 if tier == 1 else 200.0) and gap <= reach_distance_tier(rise, tier)


def check_custom_level(path):
    """The rules of tools/validate_levels.py, applied to a custom level file."""
    tag = os.path.basename(path)
    traps_def = {t["id"]: t for t in (load("data/traps.json") or {"traps": []})["traps"]}
    enemy_def = {e["id"]: e for e in (load("data/enemies.json") or {"enemies": []})["enemies"]}
    L = json.load(open(path))
    if not L.get("name") or len(L["name"]) > 40:
        bad("%s: needs a name of 1-40 letters" % tag)
    if "map" in L or "boss" in L:
        bad("%s: custom levels cannot have a map or a boss" % tag)
    surfs = surfaces(L["blocks"], L.get("traps", []))
    spawn, ex = L["spawn"], L["exit"]
    tier = int(L.get("max_tier", 1))
    bl = L["blocks"]
    for i in range(len(bl)):
        for j in range(i + 1, len(bl)):
            a, b = bl[i], bl[j]
            if a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]:
                bad("%s: blocks overlap %s %s" % (tag, a, b))
    s_i, e_i = surface_at(surfs, spawn[0], spawn[1]), surface_at(surfs, ex[0], ex[1])
    if s_i < 0: bad("%s: spawn is not on a block" % tag)
    if e_i < 0: bad("%s: exit is not on a block" % tag)
    xs = [c[0] for c in L.get("checkpoints", [])]
    if xs != sorted(xs) or (xs and xs[-1] >= ex[0]):
        bad("%s: checkpoints must go left to right and stay before the exit" % tag)
    for c in L.get("checkpoints", []):
        if surface_at(surfs, c[0], c[1]) < 0: bad("%s: checkpoint %s is not on a block" % (tag, c))
    safe = [spawn[0]] + xs
    for t in L.get("traps", []):
        if t["type"] not in traps_def:
            bad("%s: unknown trap %s" % (tag, t["type"])); continue
        for k in t.get("params", {}):
            if k not in traps_def[t["type"]].get("defaults", {}):
                bad("%s: trap %s has unknown setting %s" % (tag, t["type"], k))
        if t["type"] in STANDING and surface_at(surfs, t["pos"][0] + 8, t["pos"][1]) < 0:
            bad("%s: trap %s at %s is not on a block" % (tag, t["type"], t["pos"]))
        iv = danger_interval(t)
        if iv:
            for px in safe:
                if iv[0] - 70 < px < iv[1] + 70:
                    bad("%s: %s at x=%d is too close to a respawn point at x=%d" % (tag, t["type"], t["pos"][0], px))
    for sp in L.get("spikes", []):
        if len(sp) < 4 and surface_at(surfs, sp[0] + 16, sp[1]) < 0:
            bad("%s: spikes %s are floating" % (tag, sp))
        for px in safe:
            if sp[0] - 90 < px < sp[0] + 32 * sp[2] + 90:
                bad("%s: spikes at x=%d are too close to a respawn point" % (tag, sp[0]))
    for e in L.get("enemies", []):
        if e["type"] not in enemy_def:
            bad("%s: unknown enemy %s" % (tag, e["type"]))
        for px in safe:
            if abs(e["pos"][0] - px) < 300:
                bad("%s: enemy at x=%d is too close to a respawn point" % (tag, e["pos"][0]))
    if s_i >= 0 and e_i >= 0:
        def reach(t):
            seen, q = {s_i}, deque([s_i])
            while q:
                i = q.popleft()
                for j in range(len(surfs)):
                    if j not in seen and can_reach_tier(surfs[i], surfs[j], t):
                        seen.add(j); q.append(j)
            return seen
        r1, r2 = reach(1), reach(2)
        need = 1 if e_i in r1 else (2 if e_i in r2 else 0)
        if need == 0: bad("%s: the exit cannot be reached" % tag)
        elif need > tier: bad("%s: the exit needs tier %d but max_tier is %d" % (tag, need, tier))
    hints = L.get("hints", [])
    if hints and len(hints) != len(L.get("checkpoints", [])) + 1:
        bad("%s: expects one hint more than checkpoints (hint 0 is before the first checkpoint)" % tag)


def check_custom_levels():
    print("data/custom_levels")
    index = load("data/custom_levels/index.json")
    if index is None:
        return
    files = sorted(glob.glob(os.path.join(ROOT, "data", "custom_levels", "*.json")))
    files = [f for f in files if os.path.basename(f) != "index.json"]
    listed = index.get("levels", [])
    if sorted(listed) != sorted(os.path.basename(f) for f in files):
        bad("custom_levels/index.json does not list exactly the level files")
    if len(files) < 3:
        bad("custom_levels: expected at least 3 sample levels")
    for f in files:
        check_custom_level(f)
    print("  %d sample levels checked" % len(files))


# ---------------------------------------------------------------- 3. files
NEEDED = [
    "scenes/custom_level.tscn", "scripts/modes/custom_levels.gd", "scripts/modes/custom_level.gd",
    "data/custom_levels/index.json",
    "scenes/modes.tscn", "scenes/speedrun_level.tscn", "scenes/endless.tscn", "scenes/boss_rush.tscn",
    "scripts/modes/mode_manager.gd", "scripts/modes/mode_records.gd", "scripts/modes/mode_ui.gd",
    "scripts/modes/endless_chunks.gd", "scripts/modes/modes_screen.gd", "scripts/modes/speedrun_level.gd",
    "scripts/modes/endless_run.gd", "scripts/modes/boss_rush.gd",
    "data/modes.json", "data/endless_chunks.json",
]


def check_files():
    print("files")
    for rel in NEEDED:
        if not os.path.exists(os.path.join(ROOT, rel)):
            bad("missing file %s" % rel)
    for scene in glob.glob(os.path.join(ROOT, "scenes", "*.tscn")):
        text = open(scene).read()
        for m in re.finditer(r'path="res://([^"]+)"', text):
            if not os.path.exists(os.path.join(ROOT, m.group(1))):
                bad("%s points to a missing file: %s" % (os.path.basename(scene), m.group(1)))


# ---------------------------------------------------------------- 4. static GDScript check
BUILTINS = set("""
abs absf absi acos asin atan atan2 bytes_to_var ceil ceilf ceili clamp clampf clampi cos cosh deg_to_rad ease error_string
exp floor floorf floori fmod fposmod hash instance_from_id inverse_lerp is_equal_approx is_instance_valid is_zero_approx
lerp lerp_angle lerpf linear_to_db log max maxf maxi min minf mini move_toward nearest_po2 pingpong posmod pow print
print_rich printerr printraw prints printt push_error push_warning rad_to_deg rand_from_seed randf randf_range randfn
randi randi_range randomize round roundf roundi seed sign signf signi sin sinh smoothstep snapped snappedf snappedi sqrt
step_decimals str tan tanh type_string typeof var_to_bytes var_to_str wrap wrapf wrapi load preload range len assert
int float bool char ord await super call connect emit bind callv call_deferred is_connected disconnect
""".split())
ENGINE_VIRTUALS = set("_ready _process _physics_process _exit_tree _enter_tree _notification _input _unhandled_input _draw".split())
NODE_METHODS = set("""
add_child remove_child queue_free get_tree get_parent get_node get_children get_child get_child_count add_to_group
remove_from_group is_in_group has_method set_process set_physics_process is_inside_tree get_viewport reparent move_child
create_tween queue_redraw set_anchors_and_offsets_preset set_deferred call_group is_connected emit_signal
add_theme_color_override add_theme_font_size_override add_theme_constant_override add_theme_stylebox_override
get_global_mouse_position to_global to_local get_first_node_in_group get_nodes_in_group set_process_input
""".split())
KEYWORDS = set("if elif else for while match func return var const signal class extends static not and or in is as await "
               "pass break continue enum true false null self".split())


def strip_code(text):
    """Removes comments and the inside of string literals, keeps line numbers."""
    out = []
    for line in text.split("\n"):
        res, i, q = [], 0, None
        while i < len(line):
            ch = line[i]
            if q:
                if ch == "\\":
                    i += 2
                    continue
                if ch == q:
                    q = None
                    res.append(ch)
                i += 1
                continue
            if ch in "\"'":
                q = ch
                res.append(ch)
            elif ch == "#":
                break
            else:
                res.append(ch)
            i += 1
        out.append("".join(res))
    return out


def strip_comments(text):
    """Removes comments, keeps strings (needed to read extends / preload paths)."""
    out = []
    for line in text.split("\n"):
        res, i, q = [], 0, None
        while i < len(line):
            ch = line[i]
            if q:
                res.append(ch)
                if ch == "\\" and i + 1 < len(line):
                    res.append(line[i + 1])
                    i += 2
                    continue
                if ch == q:
                    q = None
            elif ch in "\"'":
                q = ch
                res.append(ch)
            elif ch == "#":
                break
            else:
                res.append(ch)
            i += 1
        out.append("".join(res))
    return out


def members(path):
    """Names declared at the top level of a script, plus the parent script (if any)."""
    names, parent = set(), None
    if not os.path.exists(path):
        return names, parent
    for line in strip_comments(open(path).read()):
        m = re.match(r'extends\s+"res://([^"]+)"', line)
        if m:
            parent = m.group(1)
        m = re.match(r"\s*(?:static\s+)?(?:func|var|const|signal)\s+(\w+)", line)
        if m:
            names.add(m.group(1))
        m = re.match(r"\s*enum\s+(\w+)", line)
        if m:
            names.add(m.group(1))
        m = re.match(r"\s*enum\s*\w*\s*\{([^}]*)\}", line)
        if m:
            for item in m.group(1).split(","):
                names.add(item.strip().split("=")[0].strip())
    return names, parent


def all_members(rel_path, cache={}):
    if rel_path in cache:
        return cache[rel_path]
    names, parent = members(os.path.join(ROOT, rel_path))
    total = set(names)
    cache[rel_path] = total
    if parent:
        total |= all_members(parent)
        cache[rel_path] = total
    return total


AUTOLOADS = {
    "GameData": "scripts/autoload/game_data.gd",
    "SceneManager": "scripts/autoload/scene_manager.gd",
    "AudioManager": "scripts/autoload/audio_manager.gd",
}
NODE_MEMBERS = set("""
add_child add_to_group queue_free get_tree get_parent get_children get_node name position global_position visible
modulate scale rotation size has_method call create_tween create_timer set_deferred is_inside_tree reparent
add_theme_color_override add_theme_font_size_override add_theme_constant_override add_theme_stylebox_override
set_anchors_and_offsets_preset move_child remove_child queue_redraw is_in_group get_viewport theme custom_minimum_size
text disabled pressed toggled connect emit size_flags_horizontal size_flags_vertical mouse_filter scene_file_path
process_mode paused quit change_scene_to_file physics_frame process_frame timeout finished tween_property tween_callback new
tween_interval set_loops kill is_valid is_ancestor_of get_first_node_in_group get_nodes_in_group call_group
""".split())


def outer_get(expr):
    """True when the whole expression is one `something.get(...)` call (its type is Variant)."""
    m = re.match(r"\s*[\w.\[\]\"]+\.get\(", expr)
    if not m:
        return False
    depth = 0
    for i in range(m.end() - 1, len(expr)):
        if expr[i] == "(":
            depth += 1
        elif expr[i] == ")":
            depth -= 1
            if depth == 0:
                return expr[i + 1:].strip() == ""
    return False


def check_gd():
    print("scripts/modes/*.gd")
    files = sorted(glob.glob(os.path.join(ROOT, "scripts", "modes", "*.gd")))
    # everything that is a function anywhere in the project (for bare calls)
    project_funcs = set()
    for p in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True):
        project_funcs |= members(p)[0]
    for path in files:
        rel = os.path.relpath(path, ROOT)
        raw = open(path).read()
        lines = strip_code(raw)
        base = os.path.basename(path)
        if "\t" in raw:
            bad("%s: contains a tab character (the project uses 4 spaces)" % base)
        for n, line in enumerate(raw.split("\n"), 1):
            if line.rstrip() != line:
                bad("%s:%d: trailing whitespace" % (base, n))
            stripped = line.lstrip(" ")
            if stripped and (len(line) - len(stripped)) % 4 != 0 and not stripped.startswith("#"):
                # continuation lines inside brackets may use other indentation: only warn when the previous line is not open
                prev = lines[n - 2] if n >= 2 else ""
                if not re.search(r"[\[\(\{,\\]\s*$", prev) and not re.search(r"^\s*[\]\)\}]", lines[n - 1]):
                    bad("%s:%d: indentation is not a multiple of 4" % (base, n))
        code = "\n".join(lines)
        code_with_strings = "\n".join(strip_comments(raw))
        for a, b in (("(", ")"), ("[", "]"), ("{", "}")):
            if code.count(a) != code.count(b):
                bad("%s: unbalanced %s%s (%d vs %d)" % (base, a, b, code.count(a), code.count(b)))
        # consts that preload other scripts: NAME -> script path
        aliases = dict(AUTOLOADS)
        for m in re.finditer(r'^\s*const\s+(\w+)\s*=\s*preload\("res://([^"]+)"\)', code_with_strings, re.M):
            aliases[m.group(1)] = m.group(2)
        # members of this file + parents
        own = all_members(rel)
        _, parent = members(path)
        # 4a. Alias.member must exist
        for n, line in enumerate(lines, 1):
            for m in re.finditer(r"\b([A-Z]\w+)\.(\w+)", line):
                alias, member = m.group(1), m.group(2)
                if alias in aliases:
                    target = aliases[alias]
                    if not target.endswith(".gd"):
                        continue
                    if member not in all_members(target) and member not in NODE_MEMBERS and member not in NODE_METHODS:
                        bad("%s:%d: %s.%s does not exist in %s" % (base, n, alias, member, target))
            # 4b. super.method() must exist in the parent
            for m in re.finditer(r"\bsuper\.(\w+)\(", line):
                if m.group(1) in ENGINE_VIRTUALS:
                    continue
                if parent is None or m.group(1) not in all_members(parent):
                    bad("%s:%d: super.%s() does not exist in the parent script" % (base, n, m.group(1)))
            # 4c. bare function calls must be known
            for m in re.finditer(r"(?<![\w.\"'@])([a-z_]\w*)\(", line):
                name = m.group(1)
                if name in KEYWORDS or name in BUILTINS or name in NODE_METHODS or name in own or name in project_funcs:
                    continue
                if re.match(r"\s*(?:static\s+)?func\s+" + name, line):
                    continue
                bad("%s:%d: call to unknown function %s()" % (base, n, name))
        # 4d. `:=` with a Variant on the right side cannot be typed by Godot
        for n, line in enumerate(lines, 1):
            m = re.search(r":=\s*(.*)$", line)
            if m and outer_get(m.group(1)):
                bad("%s:%d: ':=' with a Dictionary.get() value cannot be typed, use an explicit type" % (base, n))
        # 4e. callables connected / bound by name must exist
        for n, line in enumerate(lines, 1):
            for m in re.finditer(r"\.(?:connect|bind_to)\(\s*([a-z_]\w*)\s*[.),]", line):
                fn = m.group(1)
                if fn not in own and fn not in project_funcs and fn not in BUILTINS:
                    bad("%s:%d: connect() uses unknown method %s" % (base, n, fn))
            for m in re.finditer(r"\.pressed\.connect\(\s*([a-z_]\w*)", line):
                fn = m.group(1)
                if fn not in own:
                    bad("%s:%d: pressed.connect() uses unknown method %s" % (base, n, fn))


def main():
    check_modes()
    check_chunks()
    check_custom_levels()
    check_files()
    check_gd()
    print("\nproblems:", len(problems))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
