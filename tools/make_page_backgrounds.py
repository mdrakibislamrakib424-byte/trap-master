#!/usr/bin/env python3
"""Makes the nature pictures behind the menus and screens (assets/backgrounds/bg_*.jpg, 1280x720).
They are put together from the sky and scenery art of the maze worlds (assets/art/maze).
Run:  python3 tools/make_page_backgrounds.py"""
import os
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAZE = os.path.join(ROOT, "assets", "art", "maze")
OUT = os.path.join(ROOT, "assets", "backgrounds")
W, H = 1280, 720

# name -> maze world whose sky + far + near scenery is used
PICTURES = {
    "forest": 1,      # jungle, morning
    "home": 1,        # the home page (only the main menu uses it; replace it with your own picture)
    "desert": 2,      # dunes and pyramids at sunset
    "snow": 3,        # snow mountains with northern lights
    "lava": 4,        # volcanoes
    "castle": 5,      # night castle with a red moon
    "meadow": 21,     # green hills and a windmill
    "cliff": 22,      # sea and lighthouse
    "cherry": 18,     # cherry blossom
    "lavender": 23,   # lavender fields at night
    "aurora": 29,     # pines under northern lights
    "peaks": 39,      # mountains and pines
    "void": 101,      # world 6 (impossible levels)
}


def load(world, part):
    return Image.open(os.path.join(MAZE, "%d_%s.png" % (world, part))).convert("RGBA").resize((W, H), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, world in PICTURES.items():
        img = load(world, "sky")
        far = load(world, "far").filter(ImageFilter.GaussianBlur(0.6))
        img.alpha_composite(far)
        img.alpha_composite(load(world, "near"))
        img.convert("RGB").save(os.path.join(OUT, "bg_%s.jpg" % name), quality=90, optimize=True)
    print("backgrounds made:", len(PICTURES))


if __name__ == "__main__":
    main()
