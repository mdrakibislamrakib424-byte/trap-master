#!/usr/bin/env python3
"""Checks the look of the game (run by the GitHub build, not part of the APK):
  - every built level has its card picture (assets/thumbs/level_NN.jpg, 512x288)
  - every picture named in scripts/ui/animated_background.gd exists in assets/backgrounds
  - the card and lock scripts exist and the level select uses them
  - the Bangla texts of the cards exist
Run:  python3 tools/validate_look.py"""
import glob, json, os, re, sys
try:
    from PIL import Image
except ImportError:      # the build machine may not have Pillow: then only the files are checked
    Image = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
problems = 0


def bad(text):
    global problems
    problems += 1
    print("PROBLEM:", text)


levels = sorted(glob.glob(os.path.join(ROOT, "data", "levels", "level_*.json")))
for f in levels:
    n = int(os.path.basename(f)[6:-5])
    p = os.path.join(ROOT, "assets", "thumbs", "level_%02d.jpg" % n)
    if not os.path.exists(p):
        bad("no card picture for level %d (run tools/make_level_thumbs.py)" % n)
        continue
    if Image is not None and Image.open(p).size != (512, 288):
        bad("card picture of level %d has the wrong size" % n)

src = open(os.path.join(ROOT, "scripts", "ui", "animated_background.gd"), encoding="utf-8").read()
names = set(re.findall(r'"([a-z]+)"', src[src.index("const PAGE_PICTURES"):src.index("const SPECKS")]))
names -= {"main_menu", "level_select", "modes_screen", "characters_screen", "shop_screen", "achievements_screen",
          "profile_screen", "challenges_screen", "leaderboard_screen", "account_screen", "online_levels_screen", "game_placeholder"}
names.add("forest")
for name in sorted(names):
    p = os.path.join(ROOT, "assets", "backgrounds", "bg_%s.jpg" % name)
    if not os.path.exists(p):
        bad("background picture missing: bg_%s.jpg" % name)
    elif Image is not None and Image.open(p).size != (1280, 720):
        bad("background picture has the wrong size: bg_%s.jpg" % name)

for rel in ("scripts/ui/level_card.gd", "scripts/ui/lock_icon.gd"):
    if not os.path.exists(os.path.join(ROOT, rel)):
        bad("missing " + rel)
ls = open(os.path.join(ROOT, "scripts", "level_select.gd"), encoding="utf-8").read()
if "LevelCard" not in ls or "THUMB_PATH" not in ls:
    bad("level_select.gd does not use the level cards")

bn = json.load(open(os.path.join(ROOT, "data", "lang", "bn.json"), encoding="utf-8"))
for text in ("PLAY", "DONE", "SECRET", "LOCKED", "COMING SOON", "Level"):
    if text not in bn:
        bad("no Bangla for card text: " + text)

print("look check: %d level pictures, %d backgrounds, %d problems" % (len(levels), len(names), problems))
sys.exit(1 if problems else 0)
