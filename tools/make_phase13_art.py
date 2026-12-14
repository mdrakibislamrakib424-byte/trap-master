#!/usr/bin/env python3
"""Draws the pixel-art sprite sheets of the Phase 13 costumes (data/phase13/skins.json) with the
same code that drew the Phase 10 heroes, so they look like the other costumes.
Usage (from the project folder):  python3 tools/make_phase13_art.py [output folder]
Needs Pillow. The PNGs are committed, so the game build does not need it."""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_art as m

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
out = sys.argv[1] if len(sys.argv) > 1 else m.OUT
os.makedirs(out, exist_ok=True)
m.OUT = out
skins = json.load(open(os.path.join(root, 'data', 'phase13', 'skins.json')))['skins']
for s in skins:
    skin = {'id': s['id'], 'body': s['body'], 'accent': s['accent'], 'accessory': s['accessory']}
    m.save(m.sheet([m.hero(skin, a, i) for a, n in m.FRAMES for i in range(n)]), 'hero_%s_%s' % (s['character'], s['id']))
print('%d costume sheets written to %s' % (len(skins), out))
