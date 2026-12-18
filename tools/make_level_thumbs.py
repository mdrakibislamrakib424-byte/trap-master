#!/usr/bin/env python3
"""Makes the level card pictures (assets/thumbs/level_NN.jpg).

Every picture is a screenshot-like render of the first screen of the level, made from the
real game art (sky, scenery, rock, spikes, exit door, hero) and the real map of the level.
Hidden things (hidden spikes, fake floors, secret rooms) are drawn like plain rock / air,
exactly like in the game, so a picture never gives a secret away.

Run:  python3 tools/make_level_thumbs.py
"""
import glob
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "assets", "art")
MAZE = os.path.join(ART, "maze")
OUT = os.path.join(ROOT, "assets", "thumbs")

C = 48                      # cell size of a map
VIEW_W, VIEW_H = 1280, 720
PAD_SIDE, PAD_TOP, PAD_BOTTOM = 3, 3, 11
THUMB = (512, 288)

EDGES = ["#8fd64b", "#ffd98a", "#e8f6ff", "#ff8a2a", "#9c92d8", "#b9a04a", "#35e0ff", "#c9a6ff", "#7fe0c4", "#ffe27a",
         "#f2a62a", "#e8b874", "#35e0b0", "#f2c230", "#c8c8e0", "#a8e03a", "#b8b070", "#ff9ac4", "#ffffff", "#8affd0",
         "#9be04a", "#5cc080", "#b898f0", "#9adc6a", "#f0fcff", "#f4a868", "#f0c060", "#e8b830", "#b07a44", "#e8b830",
         "#d8a838", "#4aa850", "#f2c230", "#6a8a34", "#ffd0c8", "#c84030", "#d8f0f0", "#a8f070", "#ffe070", "#e8c040",
         "#ff7a2a", "#b070ff", "#ff9a3a", "#f4f070", "#ff8a2a", "#ff5a4a", "#c8bcb8", "#ff8a4a", "#8a90b0", "#ffe070",
         "#e8dcb0", "#f2a040", "#e8783a", "#ff6a8a", "#c8a060", "#d8a030", "#4ad8b0", "#e8a070", "#ffc888", "#ff3a4a"]

_cache = {}


def tex(theme, part):
    key = (theme, part)
    if key not in _cache:
        p = os.path.join(MAZE, "%d_%s.png" % (theme, part))
        _cache[key] = Image.open(p).convert("RGBA") if os.path.exists(p) else None
    return _cache[key]


def art(name):
    key = ("art", name)
    if key not in _cache:
        _cache[key] = Image.open(os.path.join(ART, name + ".png")).convert("RGBA")
    return _cache[key]


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def tinted(img, k):
    """Multiply the colour of an RGBA image by k (0..1), keep alpha."""
    r, g, b, a = img.split()
    f = lambda ch: ch.point(lambda v: int(v * k))
    return Image.merge("RGBA", (f(r), f(g), f(b), a))


def faded(img, alpha):
    r, g, b, a = img.split()
    return Image.merge("RGBA", (r, g, b, a.point(lambda v: int(v * alpha))))


def paste(canvas, img, xy):
    """alpha-composite img on canvas at xy, also when it is partly outside"""
    x, y = int(round(xy[0])), int(round(xy[1]))
    if x >= canvas.width or y >= canvas.height or x + img.width <= 0 or y + img.height <= 0:
        return
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.paste(img, (x, y))
    canvas.alpha_composite(layer)


def fill_rect(canvas, x, y, w, h, rgba):
    x0, y0 = max(0, int(x)), max(0, int(y))
    x1, y1 = min(canvas.width, int(x + w)), min(canvas.height, int(y + h))
    if x1 <= x0 or y1 <= y0:
        return
    layer = Image.new("RGBA", (x1 - x0, y1 - y0), rgba)
    canvas.alpha_composite(layer, (x0, y0))


class Level:
    def __init__(self, data):
        self.d = data
        self.map = data["map"]
        self.rows = len(self.map)
        self.cols = len(self.map[0])
        self.theme = int(data.get("theme", 1))
        self.balls = [int(b["cell"][0]) for b in data.get("balls", []) if isinstance(b, dict) and "cell" in b]
        self.spawn = None
        self.exit = None
        for r, row in enumerate(self.map):
            for c, ch in enumerate(row):
                if ch == "P":
                    self.spawn = (c * C + 24, r * C + C)
                elif ch == "D":
                    self.exit = (c * C + 24, r * C + C)

    def ch(self, c, r):
        if r < 0 or r >= self.rows or c < 0 or c >= self.cols:
            return "#"
        return self.map[r][c]

    def solid(self, c, r):
        return self.ch(c, r) in "#fs"


def render(level, cam_x):
    """RGBA picture of the view (VIEW_W x VIEW_H) with the left edge at world x = cam_x."""
    t = level.theme
    canvas = Image.new("RGBA", (VIEW_W, VIEW_H), (0, 0, 0, 255))
    sky = tex(t, "sky")
    k = max(VIEW_W / sky.width, VIEW_H / sky.height)
    sky_s = sky.resize((round(sky.width * k), round(sky.height * k)), Image.LANCZOS)
    canvas.alpha_composite(sky_s, (0, 0), ((sky_s.width - VIEW_W) // 2, (sky_s.height - VIEW_H) // 2,
                                           (sky_s.width - VIEW_W) // 2 + VIEW_W, (sky_s.height - VIEW_H) // 2 + VIEW_H))
    for part, f in (("far", 0.12), ("near", 0.3)):
        band = tex(t, part)
        if band is None:
            continue
        width = round(band.width * VIEW_H / band.height)
        b = band.resize((width, VIEW_H), Image.LANCZOS)
        x = -((cam_x * f) % width)
        while x < VIEW_W:
            paste(canvas, b, (x, 0))
            x += width

    world = Image.new("RGBA", (VIEW_W + 2 * C, VIEW_H + 2 * C), (0, 0, 0, 0))   # drawn in world space, then cropped
    ox = -cam_x + C                                                          # world x -> world-image x
    oy = C

    def at(c, r):
        return (c * C + ox, r * C + oy)

    first = int(cam_x // C) - 2
    last = int((cam_x + VIEW_W) // C) + 3
    cols = range(max(first, -PAD_SIDE), min(last, level.cols + PAD_SIDE))
    rows = range(-PAD_TOP, level.rows + PAD_BOTTOM)

    # shade next to rock
    for r in range(level.rows):
        for c in cols:
            if c < 0 or c >= level.cols or level.solid(c, r):
                continue
            x, y = at(c, r)
            if level.solid(c, r - 1):
                for i, a in enumerate((0.27, 0.19, 0.11, 0.05)):
                    fill_rect(world, x, y + i * 4, C, 4, (0, 0, 0, int(a * 255)))
            if level.solid(c - 1, r):
                fill_rect(world, x, y, 8, C, (0, 0, 0, int(0.14 * 255)))
            if level.solid(c + 1, r):
                fill_rect(world, x + C - 8, y, 8, C, (0, 0, 0, int(0.14 * 255)))

    # ornaments
    decor, hang = tex(t, "decor"), tex(t, "hang")
    for r in range(level.rows):
        for c in cols:
            if c < 0 or c >= level.cols or level.ch(c, r) not in ".h":
                continue
            x, y = at(c, r)
            if decor is not None and level.solid(c, r + 1) and (c * 73 + r * 151) % 9 == 0:
                w = decor.width // 4
                src = decor.crop((((c * 7 + r * 3) % 4) * w, 0, ((c * 7 + r * 3) % 4) * w + w, decor.height))
                paste(world, tinted(src.resize((C, C), Image.LANCZOS), 0.88), (x, y))
            if hang is not None and level.solid(c, r - 1) and not level.solid(c, r + 1) and (c * 41 + r * 97) % 13 == 0:
                if any(abs(c - b) <= 4 for b in level.balls):
                    continue
                paste(world, faded(hang.resize((C, C * 2), Image.LANCZOS), 0.66), (x, y))

    # rock
    wall = tex(t, "wall")
    tile = wall.width // 4
    cells = [[wall.crop((i * tile, j * tile, i * tile + tile, j * tile + tile)).resize((C, C), Image.LANCZOS)
              for i in range(4)] for j in range(4)]
    dark = [[tinted(cells[j][i], 0.66) for i in range(4)] for j in range(4)]
    for r in rows:
        for c in cols:
            if level.ch(c, r) != "#":
                continue
            buried = all(level.solid(c + i, r + j) for j in (-1, 0, 1) for i in (-1, 0, 1))
            src = (dark if buried else cells)[r % 4][c % 4]
            x, y = at(c, r)
            world.paste(src, (int(x), int(y)))
    rim = hex_rgb(EDGES[min(max(t - 1, 0), 59)])
    rim_a = (rim[0], rim[1], rim[2], int(0.6 * 255))
    for r in range(level.rows):
        for c in cols:
            if level.ch(c, r) != "#":
                continue
            x, y = at(c, r)
            if not level.solid(c - 1, r):
                fill_rect(world, x, y, 4, C, rim_a)
                fill_rect(world, x, y, 1, C, (0, 0, 0, 153))
            if not level.solid(c + 1, r):
                fill_rect(world, x + C - 4, y, 4, C, rim_a)
                fill_rect(world, x + C - 1, y, 1, C, (0, 0, 0, 153))
    under, cap = tex(t, "under"), tex(t, "cap")
    for r in range(level.rows):
        for c in cols:
            if level.ch(c, r) != "#":
                continue
            x, y = at(c, r)
            if not level.solid(c, r + 1) and under is not None:
                uw = under.width // 4
                u = under.crop(((c % 4) * uw, 0, (c % 4) * uw + uw, under.height)).resize((C, 16), Image.LANCZOS)
                paste(world, u, (x, y + C))
            if not level.solid(c, r - 1) and cap is not None:
                w = cap.width // 4
                p = cap.crop(((c % 4) * w, 0, (c % 4) * w + w, cap.height)).resize((C, 32), Image.LANCZOS)
                paste(world, p, (x, y - 8))

    # spikes
    parts = {"^": "spike_u", "v": "spike_d", "<": "spike_l", ">": "spike_r"}
    for r in range(level.rows):
        for c in cols:
            ch = level.ch(c, r)
            if ch in parts and tex(t, parts[ch]) is not None:
                x, y = at(c, r)
                paste(world, tex(t, parts[ch]).resize((C, C), Image.LANCZOS), (x, y))

    # exit door with its glow
    if level.exit is not None:
        ex, ey = level.exit[0] + ox, level.exit[1] + oy
        glow = art("glow")
        for i in range(4):
            rad = 90 - i * 16
            g = glow.resize((rad * 2, rad * 2), Image.LANCZOS)
            paste(world, tinted(faded(g, 0.5 + 0.12 * i), 1.0), (ex - rad, ey - 52 - rad))
        paste(world, art("door"), (ex - 32, ey - 108))

    # hero (red classic, first frame of the sheet)
    if level.spawn is not None:
        sheet = art("hero_red_classic")
        fw = sheet.width // 21
        frame = sheet.crop((0, 0, fw, sheet.height))
        sx, sy = level.spawn[0] + ox, level.spawn[1] + oy
        paste(world, frame, (sx - 32, sy - 78))

    canvas.alpha_composite(world.crop((C, C, C + VIEW_W, C + VIEW_H)))
    return canvas.convert("RGB")


def render_plain(data):
    """Old style levels (no map), e.g. the secret level: blocks, spikes, door, hero on the forest art."""
    canvas = Image.new("RGBA", (VIEW_W, VIEW_H), (7, 20, 13, 255))
    far = art("bg_far_0").resize((VIEW_W, VIEW_H), Image.LANCZOS)
    canvas.alpha_composite(far)
    near = art("bg_near_0").resize((VIEW_W, VIEW_H), Image.LANCZOS)
    canvas.alpha_composite(near)
    sp = data.get("spawn", [100, 600])
    cam = max(0, min(sp[0] - 300, 200))
    top, fill = art("tile_top_0"), art("tile_fill_0")
    for b in data.get("blocks", []):
        x, y, w, h = b if len(b) == 4 else (b[0], b[1], b[2], b[3])
        x0, y0 = x - cam, y - 0
        if x0 > VIEW_W or x0 + w < 0:
            continue
        tile = fill.resize((64, 64))
        for yy in range(int(y0), int(y0 + h), 64):
            for xx in range(int(x0), int(x0 + w), 64):
                if xx < VIEW_W and yy < VIEW_H and xx + 64 > 0 and yy + 64 > 0:
                    paste(canvas, tile, (xx, yy))
        capt = top.resize((64, 24))
        for xx in range(int(x0), int(x0 + w), 64):
            paste(canvas, capt, (xx, y0 - 4))
    ex = data.get("exit")
    if ex:
        paste(canvas, art("door"), (ex[0] - cam - 32, ex[1] - 108))
    sheet = art("hero_red_classic")
    fw = sheet.width // 21
    paste(canvas, sheet.crop((0, 0, fw, sheet.height)), (sp[0] - cam - 32, sp[1] - 78))
    return canvas.convert("RGB")


def main():
    os.makedirs(OUT, exist_ok=True)
    only = [int(a) for a in sys.argv[1:]]
    made = 0
    for f in sorted(glob.glob(os.path.join(ROOT, "data", "levels", "level_*.json"))):
        n = int(os.path.basename(f)[6:-5])
        if only and n not in only:
            continue
        data = json.load(open(f))
        global VIEW_W, VIEW_H
        VIEW_W, VIEW_H = 1280, 720
        if "map" in data and data.get("theme"):
            lv = Level(data)
            VIEW_H = lv.rows * C                       # taller maps (4 floors) show the whole height
            VIEW_W = round(VIEW_H * 16 / 9)
            cam = 0
            if lv.rows > 15:                           # tall maps: show the stretch with the most open space
                wcols = VIEW_W // C
                openc = [sum(1 for r in range(lv.rows) if not lv.solid(c, r)) for c in range(lv.cols)]
                best = max(range(0, max(1, lv.cols - wcols + 1)), key=lambda a: sum(openc[a:a + wcols]))
                cam = best * C
            img = render(lv, cam)
        else:
            img = render_plain(data)
        img.resize(THUMB, Image.LANCZOS).save(os.path.join(OUT, "level_%02d.jpg" % n), quality=88, optimize=True)
        made += 1
    print("thumbnails made:", made)


if __name__ == "__main__":
    main()
