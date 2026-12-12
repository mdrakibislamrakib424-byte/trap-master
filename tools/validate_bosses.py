#!/usr/bin/env python3
"""Checks data/enemies.json and data/bosses.json (Phase 8).
Fails with a clear message when: an id is duplicated, a script path does not exist,
a boss phase has no attacks, an attack id has no matching _attack_<id> method in the
boss script, hp is outside 3 to 6, a gap is below 0.9, or a weak point is missing.
Usage: python3 tools/validate_bosses.py"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []


def res_path(p):
    return os.path.join(ROOT, p.replace("res://", ""))


def load(name, key):
    path = os.path.join(ROOT, "data", name)
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)[key]
    except Exception as e:  # noqa
        errors.append(f"{name}: cannot read ({e})")
        return []


def check_ids_and_scripts(entries, label):
    seen = set()
    for e in entries:
        i = e.get("id", "?")
        if i in seen:
            errors.append(f"{label} '{i}': duplicated id")
        seen.add(i)
        sp = e.get("script", "")
        if not sp or not os.path.isfile(res_path(sp)):
            errors.append(f"{label} '{i}': script not found: {sp}")


enemies = load("enemies.json", "enemies")
bosses = load("bosses.json", "bosses")
check_ids_and_scripts(enemies, "enemy")
check_ids_and_scripts(bosses, "boss")

for b in bosses:
    i = b.get("id", "?")
    d = b.get("defaults", {})
    hp = d.get("hp", 0)
    if not 3 <= hp <= 6:
        errors.append(f"boss '{i}': hp {hp} is outside 3 to 6")
    wp = d.get("weak_point")
    if not wp or wp.get("type") not in ("stomp", "switch"):
        errors.append(f"boss '{i}': weak point missing or has an unknown type")
    elif wp["type"] == "switch" and not (wp.get("switch_pos") and wp.get("drop_pos")):
        errors.append(f"boss '{i}': switch weak point needs switch_pos and drop_pos")
    phases = d.get("phases", [])
    if not phases:
        errors.append(f"boss '{i}': no phases")
    src = ""
    sp = res_path(b.get("script", ""))
    if os.path.isfile(sp):
        src = open(sp, encoding="utf-8").read()
    vuln = set(d.get("vulnerable_after", []))
    used = set()
    for n, ph in enumerate(phases, 1):
        if not ph.get("attacks"):
            errors.append(f"boss '{i}' phase {n}: no attacks")
        if ph.get("gap", 0) < 0.9:
            errors.append(f"boss '{i}' phase {n}: gap {ph.get('gap')} is below 0.9")
        for a in ph.get("attacks", []):
            used.add(a)
            if not re.search(rf"func _attack_{re.escape(a)}\(", src):
                errors.append(f"boss '{i}' phase {n}: no _attack_{a}() method in {b.get('script')}")
    for v in vuln:
        if v not in used:
            errors.append(f"boss '{i}': vulnerable_after '{v}' is never used in a phase")
    if not vuln:
        errors.append(f"boss '{i}': no vulnerable_after attack, the boss could never be hit")

if errors:
    print("PROBLEMS FOUND:")
    for e in errors:
        print("  -", e)
    sys.exit(1)
print(f"OK: {len(enemies)} enemies and {len(bosses)} bosses are valid.")
