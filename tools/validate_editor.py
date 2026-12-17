#!/usr/bin/env python3
"""Phase 16 check (needs no Godot): can the Level Editor handle every trap and enemy of the data files?

  python3 tools/validate_editor.py

Fails (exit 1) when
  * a trap or enemy has a setting that the editor cannot show (new type of value, unknown name),
  * a trap has no entry for where its "pos" is (TRAP_ANCHOR in editor_catalog.gd),
  * a setting has no readable name in the editor (PARAM_NAMES in level_editor.gd),
  * a script of the editor uses a tab, or a scene / preload path does not exist.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
problems = []


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def const_list(source, name):
    m = re.search(r"const %s\s*:?=\s*\[(.*?)\]\n" % name, source, re.S)
    return set(re.findall(r'"(\w+)"', m.group(1))) if m else set()


catalog = read("scripts/editor/editor_catalog.gd")
editor = read("scripts/editor/level_editor.gd")
anchors = set(re.findall(r'"(\w+)"\s*:\s*"(?:tl|bl|bc|c)"', re.search(r"const TRAP_ANCHOR.*?\n\}", catalog, re.S).group(0)))
vector_keys = const_list(catalog, "VECTOR_KEYS")
rect_keys = const_list(catalog, "RECT_KEYS")
enum_keys = set(re.findall(r'"(\w+)"\s*:\s*\[', re.search(r"const ENUMS.*?\n", catalog).group(0)))
names = set(re.findall(r'"(\w+)"\s*:\s*"[A-Z ]+"', re.search(r"const PARAM_NAMES.*?\n\}", editor, re.S).group(0)))

with open(os.path.join(ROOT, "data/traps.json"), encoding="utf-8") as f:
    traps = json.load(f)["traps"]
with open(os.path.join(ROOT, "data/enemies.json"), encoding="utf-8") as f:
    enemies = json.load(f)["enemies"]


def check_params(kind, entry):
    for key, value in entry.get("defaults", {}).items():
        if key.startswith("sfx_") or key == "variants":
            continue
        if isinstance(value, bool):
            ok = True
        elif isinstance(value, (int, float)):
            ok = True
        elif isinstance(value, str):
            ok = key in enum_keys
        elif isinstance(value, list):
            ok = (key in vector_keys and len(value) == 2) or (key in rect_keys and len(value) == 4) \
                or (key == "dir" and len(value) == 2)
        else:
            ok = False
        if not ok:
            problems.append("%s %s: the editor cannot show the setting '%s' (%r)" % (kind, entry["id"], key, value))
        elif key not in names:
            problems.append("%s %s: setting '%s' has no name in PARAM_NAMES (level_editor.gd)" % (kind, entry["id"], key))


for t in traps:
    check_params("trap", t)
    if t["id"] not in anchors:
        problems.append("trap %s has no entry in TRAP_ANCHOR (editor_catalog.gd)" % t["id"])
for e in enemies:
    check_params("enemy", e)

extra = anchors - {t["id"] for t in traps}
for x in sorted(extra):
    problems.append("TRAP_ANCHOR has '%s' but there is no such trap" % x)

# files
for scene in ("scenes/level_editor.tscn", "scenes/editor_home.tscn"):
    if not os.path.exists(os.path.join(ROOT, scene)):
        problems.append("missing " + scene)
editor_dir = os.path.join(ROOT, "scripts/editor")
for fn in sorted(os.listdir(editor_dir)):
    if not fn.endswith(".gd"):
        continue
    text = read("scripts/editor/" + fn)
    if "\t" in text:
        problems.append("%s uses a tab (the project uses 4 spaces)" % fn)
    for path in re.findall(r'preload\("(res://[^"]+)"\)', text):
        if not os.path.exists(os.path.join(ROOT, path[6:])):
            problems.append("%s preloads a file that does not exist: %s" % (fn, path))

print("%d traps, %d enemies, %d settings names, %d problems" % (len(traps), len(enemies), len(names), len(problems)))
for p in problems:
    print("PROBLEM:", p)
sys.exit(1 if problems else 0)
