#!/usr/bin/env python3
"""Art of the maze levels 61-100: twenty frozen worlds (art 61-80) and twenty castle worlds (art 81-100).
Every world mixes its own wall, its own far/near scene (built from named pieces), its own colours, floor, spikes,
decoration and hanging things. usage: python3 tools/make_maze_art5.py [61-100 ...]   (no number = all)"""
import math
import os
import random
import sys

import make_maze_art as M
import make_maze_art2 as A
import make_maze_art4 as F
from make_maze_art import Canvas, W, H, SS, col, mix, gradient, stars, cloud, stones, bricks
from make_maze_art4 import haze, sky, ridge_layer, pillar, arch_window, crystal, house, flame, embers, stone_canvas, lit_cracks


# ------------------------------------------------------------------ walls (colours, size of stones, a finishing touch)
def finish(c, rng, kind, p):
    if kind == "glint":                    # ice: little bright lines
        for _ in range(16):
            x, y = rng.uniform(10, 374), rng.uniform(10, 374)
            c.line([(x, y), (x + rng.uniform(10, 26), y - rng.uniform(10, 26))], col(p, 150), 2)
    elif kind == "frost":                  # white frost along the stone edges
        for _ in range(46):
            x, y = rng.uniform(0, 384), rng.uniform(0, 384)
            c.ell(x, y, rng.uniform(5, 15), rng.uniform(2, 5), col(p, 70))
    elif kind == "cracks":
        for _ in range(7):
            x, y = rng.uniform(20, 364), rng.uniform(20, 364)
            pts = [(x, y)]
            for _ in range(5):
                x, y = x + rng.uniform(-22, 22), y + rng.uniform(6, 24)
                pts.append((x, y))
            c.line(pts, col(p, 190), 2.2)
    elif kind == "runes":
        for _ in range(9):
            x, y = rng.uniform(30, 354), rng.uniform(30, 354)
            c.glow(x, y, 20, p, 90)
            c.line([(x - 7, y + 8), (x, y - 9), (x + 7, y + 8)], col(p, 230), 2.4)
            c.line([(x - 5, y + 1), (x + 5, y + 1)], col(p, 230), 2.4)
    elif kind == "rivets":
        for yy in range(32, 384, 64):
            for xx in range(32, 384, 64):
                c.ell(xx, yy, 4, 4, col(p, 200))
    elif kind == "veins":
        for _ in range(6):
            x, y = rng.uniform(0, 384), rng.uniform(0, 384)
            pts = [(x, y)]
            for _ in range(7):
                x, y = x + rng.uniform(-18, 30), y + rng.uniform(-18, 18)
                pts.append((x, y))
            c.line(pts, col(p, 150), 3)


def wall_of(colors, mortar, n, gap, touch, tone, bevel=24, facet=True):
    def make(rng):
        c = stone_canvas(rng, colors, mortar, n=n, gap=gap, bevel=bevel, facet=facet)
        finish(c, rng, touch, tone)
        return c.done()
    return make


def wall_planks(colors, edge, tone):
    def make(rng):
        c = Canvas(384, 384, True, True)
        c.rect(-10, -10, 394, 394, col(edge))
        for i in range(6):
            base = rng.choice(colors)
            y0 = i * 64
            c.rect(0, y0 + 3, 384, y0 + 61, col(base), r=4)
            for _ in range(5):
                x = rng.uniform(0, 384)
                c.line([(x, y0 + 8), (x + rng.uniform(-14, 14), y0 + 56)], col(mix(base, "#000000", 0.25), 110), 2)
            c.rect(0, y0 + 3, 384, y0 + 9, col(mix(base, "#ffffff", 0.16)), r=2)
            for x in (40, 200, 330):
                c.ell(x + rng.uniform(-6, 6), y0 + 32, 3, 3, col(tone, 200))
        return c.done()
    return make


def wall_bricks(colors, mortar, tone, bw=96, bh=48):
    def make(rng):
        c = bricks(rng, colors, mortar, bw, bh)
        finish(c, rng, "frost" if tone else "cracks", tone or "#000000")
        return c.done()
    return make


# ------------------------------------------------------------------ frozen pieces
def snow_pine(c, x, base, h, color, snow="#f4faff"):
    c.rect(x - 4, base - h * 0.16, x + 4, base, col("#3a2a20"))
    for k in range(4):
        t = k / 4.0
        wd = h * (0.34 - t * 0.07)
        y1 = base - h * (0.12 + t * 0.22)
        y0 = base - h * (0.36 + t * 0.22)
        c.poly([(x - wd, y1), (x, y0 - h * 0.06), (x + wd, y1)], col(color))
        c.poly([(x - wd * 0.62, y1 - h * 0.05), (x, y0 - h * 0.06), (x + wd * 0.62, y1 - h * 0.05), (x, y1 - h * 0.1)], col(snow, 235))


def snowfall(c, rng, n, y0, y1, color="#ffffff", rmax=3.0):
    for _ in range(n):
        x, y = rng.uniform(0, W), rng.uniform(y0, y1)
        r = rng.uniform(0.9, rmax)
        c.glow(x, y, r * 4, color, 70)
        c.ell(x, y, r, r, col(color))


def spire(c, x, base, h, w, body, light):
    crystal(c, x, base, h, w, body, light)


def aurora(c, rng, y, colors):
    for i, k in enumerate(colors):
        pts_top, pts_bot = [], []
        ph = rng.uniform(0, 6.28)
        for x in range(-20, W + 40, 40):
            yy = y + i * 34 + math.sin(x * 0.006 + ph) * 46
            pts_top.append((x, yy))
            pts_bot.append((x + 60 * math.sin(i + x * 0.01), yy + 190 - i * 26))
        c.poly(pts_top + pts_bot[::-1], col(k, 46))
        c.line(pts_top, col(k, 130), 3)
        for x, yy in pts_top[::2]:
            c.glow(x, yy + 20, 70, k, 50)


def ice_arch(c, x, y, w, h, frame, lit):
    arch_window(c, x, y, w, h, frame, lit)


def icicles(c, rng, n, y, color, hmax=90):
    for _ in range(n):
        x = rng.uniform(0, W)
        h = rng.uniform(26, hmax)
        c.poly([(x - 9, y), (x, y + h), (x + 9, y)], col(color))


def lake(c, rng, y, top, deep, glint):
    c.rect(-10, y, W + 10, H + 10, col(deep))
    c.rect(-10, y, W + 10, y + 26, col(top))
    for _ in range(26):
        x = rng.uniform(0, W)
        c.line([(x, y + rng.uniform(4, 60)), (x + rng.uniform(40, 150), y + rng.uniform(4, 60))], col(glint, 120), 2)


def castle_tower(c, x, base, w, h, body, lit, roof=None, windows=3):
    c.rect(x - w / 2, base - h, x + w / 2, base, col(body))
    c.rect(x - w / 2, base - h, x - w / 2 + w * 0.2, base, col(mix(body, lit, 0.1)))
    c.rect(x + w / 2 - w * 0.22, base - h, x + w / 2, base, col(mix(body, "#000000", 0.3)))
    if roof:
        c.poly([(x - w * 0.66, base - h), (x, base - h - w * 1.1), (x + w * 0.66, base - h)], col(roof))
    else:
        n = max(3, int(w // 22))
        step = (w + 8) / n
        for i in range(n):
            if i % 2 == 0:
                c.rect(x - w / 2 - 4 + i * step, base - h - 18, x - w / 2 - 4 + (i + 1) * step, base - h + 2, col(body))
    for k in range(windows):
        y = base - h * (0.2 + 0.7 * (k + 0.5) / windows)
        c.glow(x, y, 30, lit, 150)
        c.rect(x - 5, y - 11, x + 5, y + 11, col(lit))


def banner(c, x, top, h, color, trim):
    c.rect(x - 3, top - 8, x + 3, top + 4, col("#2a2020"))
    c.poly([(x - 16, top), (x + 16, top), (x + 16, top + h), (x, top + h - 14), (x - 16, top + h)], col(color))
    c.line([(x - 16, top + 3), (x + 16, top + 3)], col(trim), 3)
    c.poly([(x, top + 16), (x + 7, top + 28), (x, top + 40), (x - 7, top + 28)], col(trim, 220))


def moon(c, x, y, r, color, glowc):
    c.glow(x, y, r * 3.6, glowc, 120)
    c.ell(x, y, r, r, col(color))
    c.ell(x + r * 0.3, y - r * 0.1, r * 0.92, r * 0.92, col(mix(color, "#000000", 0.06)))
    for dx, dy, rr in ((-0.3, -0.2, 0.2), (0.15, 0.3, 0.14), (-0.1, 0.45, 0.1)):
        c.ell(x + dx * r, y + dy * r, rr * r, rr * r, col(mix(color, "#000000", 0.16), 120))


def chains_hang(c, rng, n, color):
    for _ in range(n):
        x = rng.uniform(0, W)
        L = rng.uniform(120, 330)
        c.line([(x, 0), (x + rng.uniform(-6, 6), L)], col(color), 4)
        for k in range(int(L // 22)):
            c.ell(x, 8 + k * 22, 5, 8, col(color))


def gargoyle(c, x, y, s, color):
    c.poly([(x - 16 * s, y), (x - 12 * s, y - 20 * s), (x, y - 26 * s), (x + 12 * s, y - 20 * s), (x + 16 * s, y)], col(color))
    c.poly([(x - 14 * s, y - 14 * s), (x - 44 * s, y - 38 * s), (x - 24 * s, y - 4 * s)], col(color))
    c.poly([(x + 14 * s, y - 14 * s), (x + 44 * s, y - 38 * s), (x + 24 * s, y - 4 * s)], col(color))
    c.poly([(x - 9 * s, y - 24 * s), (x - 5 * s, y - 38 * s), (x - 2 * s, y - 25 * s)], col(color))
    c.poly([(x + 9 * s, y - 24 * s), (x + 5 * s, y - 38 * s), (x + 2 * s, y - 25 * s)], col(color))
    for dx in (-5, 5):
        c.glow(x + dx * s, y - 16 * s, 8 * s, "#ff3030", 170)


# ------------------------------------------------------------------ scenes from named pieces
def scene(rng, p):
    """p: sky=(stops, glows, stars, star_y), far=[tokens], near=[tokens], pal = colours."""
    pal = p["pal"]
    s = sky(p["sky"], p.get("glow", ()), p.get("stars", 0), rng, p.get("star_y", 300))
    far = Canvas(W, H, wrap_x=True)
    near = Canvas(W, H, wrap_x=True)
    for tok in p["far"]:
        name, _, arg = tok.partition(":")
        if name == "ridge":
            parts = arg.split(",")
            ridge_layer(far, rng, float(parts[0]), float(parts[1]), int(parts[2]), pal[parts[3]], float(parts[4]), pal.get("rim"))
        elif name == "aurora":
            aurora(far, rng, 140, pal["aur"])
        elif name == "spires":
            for x in range(60, W, rng.choice((150, 190, 230))):
                spire(far, x + rng.uniform(-30, 30), 560, rng.uniform(190, 330), rng.uniform(34, 60), pal["spire"], pal["spire_l"])
        elif name == "village":
            for x in range(90, W, 200):
                house(far, x + rng.uniform(-30, 30), 560, rng.uniform(60, 96), rng.uniform(50, 80), pal["wall"], pal["roof"])
        elif name == "palace":
            for x in range(0, W, 213):
                pillar(far, x + 30, 120, 620, 48, pal["pil"], pal["lit"])
                ice_arch(far, x + 138, 200, 80, 250, pal["pil"], pal["lit"])
        elif name == "arches":
            for x in range(0, W, 256):
                pillar(far, x + 20, 90, 640, 52, pal["pil"], pal["lit"])
                ice_arch(far, x + 140, 170, 96, 300, pal["pil"], pal["win"])
        elif name == "moon":
            moon(far, float(arg.split(",")[0]), float(arg.split(",")[1]), float(arg.split(",")[2]), pal["moon"], pal["moon_g"])
        elif name == "towers":
            xs = list(range(70, W, rng.choice((150, 170, 200))))
            for x in xs:
                castle_tower(far, x + rng.uniform(-25, 25), 600, rng.uniform(56, 96), rng.uniform(200, 400), pal["tower"], pal["win"],
                             pal.get("roof") if rng.random() < 0.55 else None)
            far.rect(-10, 560, W + 10, 640, col(pal["tower"]))
        elif name == "wall":
            far.rect(-10, 470, W + 10, 640, col(pal["tower"]))
            for x in range(0, W, 44):
                far.rect(x, 448, x + 26, 474, col(pal["tower"]))
            for x in range(60, W, 190):
                far.rect(x - 5, 520, x + 5, 560, col(pal["win"]))
        elif name == "gargoyles":
            for x in range(110, W, 260):
                gargoyle(far, x, 300 + rng.uniform(-30, 80), rng.uniform(1.4, 2.0), pal["tower"])
        elif name == "chains":
            chains_hang(far, rng, 9, pal["chain"])
        elif name == "icicles":
            icicles(far, rng, 40, 0, pal["ice"], 150)
        elif name == "lava":
            far.rect(-10, 560, W + 10, 650, col(pal["lava"]))
            far.glow(W / 2, 560, 600, pal["lava"], 110)
            for _ in range(30):
                x = rng.uniform(0, W)
                far.ell(x, rng.uniform(566, 640), rng.uniform(20, 80), 3, col(pal["lava_hot"], 210))
        elif name == "banners":
            for x in range(90, W, 250):
                banner(far, x, 90, 220, pal["flag"], pal["trim"])
        elif name == "haze":
            haze(far, 360, 640, pal["haze"], 0.0, 0.34)
    for tok in p["near"]:
        name, _, arg = tok.partition(":")
        if name == "pines":
            for x in range(40, W, int(arg or 150)):
                snow_pine(near, x + rng.uniform(-25, 25), 640, rng.uniform(150, 260), pal["pine"], pal.get("snow", "#f4faff"))
        elif name == "drift":
            ridge_layer(near, rng, 630, 36, 5, pal["ground"], 4, pal.get("rim"))
        elif name == "floor":
            near.rect(-10, 612, W + 10, H, col(pal["ground"]))
        elif name == "lake":
            lake(near, rng, 620, pal["lake_top"], pal["lake"], pal["glint"])
        elif name == "snow":
            snowfall(near, rng, int(arg or 90), 60, 640, pal.get("flake", "#ffffff"))
        elif name == "crystals":
            for x in range(80, W, 190):
                crystal(near, x + rng.uniform(-30, 30), 640, rng.uniform(60, 130), rng.uniform(18, 34), pal["crys"], pal["crys_l"])
        elif name == "torches":
            for x in range(140, W, int(arg or 330)):
                near.rect(x - 3, 540, x + 3, 618, col("#2a1c18"))
                near.ell(x, 534, 14, 7, col("#3a2a24"))
                flame(near, x, 530, 48, 12, pal["fire"], "#ffb040", "#fff0a0")
                near.glow(x, 520, 90, pal["fire"], 120)
        elif name == "banners":
            for x in range(160, W, 400):
                banner(near, x, 80, 200, pal["flag"], pal["trim"])
        elif name == "fog":
            haze(near, 430, 640, pal["fogc"], 0.0, 0.4)
        elif name == "embers":
            embers(near, rng, int(arg or 40), 80, 630, pal["emb"], 2.4)
        elif name == "chains":
            chains_hang(near, rng, 5, pal["chain"])
        elif name == "icicles":
            icicles(near, rng, 22, 0, pal["ice"], 110)
    return s, far, near


def S(sky_stops, glows, stars_n, far, near, **pal):
    return lambda rng: scene(rng, dict(sky=sky_stops, glow=glows, stars=stars_n, far=far, near=near, pal=pal))


def flat(base, light, dark, accent=None, kind="plain"):
    return lambda r: A.cap_flat(r, base, light, dark, accent, kind)


def snowcap(dark, mid, light):
    return lambda r: A.cap_grass(r, dark, mid, light, ("#ffffff", "#cfeaff"), 60)


# ------------------------------------------------------------------ ornaments
def o_icecrystal(c, rng, x, b, p):
    crystal(c, x, b, 44, 14, p[0], p[1])
    crystal(c, x + 18, b, 28, 10, p[0], p[1])


def o_snowman(c, rng, x, b, p):
    c.ell(x, b - 12, 15, 13, col("#f4faff"))
    c.ell(x, b - 32, 11, 10, col("#f4faff"))
    c.ell(x - 4, b - 34, 1.8, 1.8, col("#201818"))
    c.ell(x + 4, b - 34, 1.8, 1.8, col("#201818"))
    c.poly([(x, b - 31), (x + 10, b - 29), (x, b - 28)], col(p[0]))
    c.line([(x - 10, b - 23), (x + 10, b - 23)], col(p[1]), 4)


def o_snowpine(c, rng, x, b, p):
    snow_pine(c, x, b, 70, p[0], p[1])


def o_snowmound(c, rng, x, b, p):
    c.poly([(x - 34, b), (x - 18, b - 14), (x, b - 20), (x + 20, b - 12), (x + 36, b)], col(p[0]))
    c.line([(x - 24, b - 10), (x, b - 19), (x + 22, b - 11)], col(p[1], 220), 2)


def o_banner(c, rng, x, b, p):
    c.rect(x - 2, b - 54, x + 2, b, col(p[0]))
    banner(c, x, b - 52, 36, p[1], p[2])


def o_armor(c, rng, x, b, p):
    c.rect(x - 10, b - 30, x + 10, b - 8, col(p[0]), r=4)
    c.ell(x, b - 38, 8, 9, col(p[0]))
    c.rect(x - 4, b - 40, x + 4, b - 37, col("#0a0608"))
    c.rect(x - 13, b - 8, x + 13, b, col(mix(p[0], "#000000", 0.25)))
    c.line([(x + 15, b - 36), (x + 15, b)], col(p[1]), 3)


def o_cauldron(c, rng, x, b, p):
    c.ell(x, b - 12, 17, 13, col(p[0]))
    c.rect(x - 17, b - 22, x + 17, b - 17, col(mix(p[0], "#ffffff", 0.12)), r=2)
    c.glow(x, b - 24, 24, p[1], 150)
    c.ell(x, b - 22, 13, 3, col(p[1]))


def o_throne(c, rng, x, b, p):
    c.rect(x - 14, b - 48, x + 14, b, col(p[0]), r=3)
    c.poly([(x - 14, b - 48), (x, b - 64), (x + 14, b - 48)], col(p[1]))
    c.rect(x - 9, b - 24, x + 9, b - 4, col(mix(p[0], "#ffffff", 0.1)), r=2)


# ------------------------------------------------------------------ the forty worlds
FROST = dict(
    ice=dict(c=["#7fb4d8", "#8cc0e0", "#70a8cc", "#9ccce8"], m="#20405c"),
    snow=dict(c=["#c8d8e8", "#d4e2f0", "#bccedf", "#dce8f4"], m="#6a829c"),
    deep=dict(c=["#2a4a72", "#305280", "#264268", "#365a8a"], m="#0c1a30"),
)


def world(name, wall, scn, cap, under, spike, decor, hang, fade=(0.12, 0.12)):
    return dict(name=name, wall=wall, scene=scn, fade=fade, cap=cap, under=under, spike=spike, decor=decor, hang=hang)


WORLDS61 = [
    world("frostgate", wall_of(["#8ab8dc", "#98c4e4", "#7aa8cc", "#a4cce8"], "#2a4868", 5, 8, "glint", "#ffffff"),
          S([(0, "#0c1a38"), (0.55, "#2a4c80"), (1, "#a8d4f0")], [(900, 360, 520, "#cfe8ff", 110)], 90,
            ["ridge:470,120,3,r1,5", "ridge:540,70,4,r2,7", "haze"], ["pines:140", "drift", "snow:90"],
            r1="#4a6c98", r2="#2c4a74", rim="#e8f6ff", pine="#12304a", ground="#e8f2fc", haze="#cfe8ff"),
          snowcap("#9ab8d4", "#d4e6f6", "#ffffff"), ("#3a5a7c", False), ("#16283c", "#4a6a8e", "#e8f6ff", "#9ad4ff"),
          [(o_snowpine, ("#14405a", "#f4faff")), (o_snowmound, ("#e4f0fa", "#ffffff")), (o_icecrystal, ("#7ac8f0", "#e8fbff")), (A.o_rock, ("#6a86a6", "#aac4e0"))],
          ("icicle", "#bfe2ff", "#ffffff")),
    world("icecave", wall_of(["#4a88b8", "#5898c8", "#3c78a8", "#68a8d8"], "#0e2a48", 4, 7, "cracks", "#d8f4ff"),
          S([(0, "#04101e"), (0.6, "#0e2c52"), (1, "#1e5888")], [(640, 300, 560, "#5ac8ff", 90)], 0,
            ["icicles", "spires", "haze"], ["crystals", "floor", "snow:50"],
            ice="#8cd0f4", spire="#2a6a9a", spire_l="#aef0ff", haze="#4ab8ff", ground="#0e2848", crys="#3a98d0", crys_l="#c8f4ff"),
          flat("#2a5a8a", "#a8e0ff", "#06182c", "#e8fbff", "plain"), ("#0a2038", True), ("#06182c", "#3a78aa", "#d8f8ff", "#6ae0ff"),
          [(o_icecrystal, ("#4ab0e8", "#e8fbff")), (A.o_rock, ("#2a5a88", "#6aa8d8")), (o_icecrystal, ("#7ad0ff", "#ffffff")), (o_snowmound, ("#7ab0d8", "#d8f4ff"))],
          ("icicle", "#8ad4ff", "#e8fbff")),
    world("snowvillage", wall_planks(["#7a5a3e", "#8a6848", "#6a4c34", "#966e4a"], "#2a1c12", "#d8c8b0"),
          S([(0, "#14203c"), (0.5, "#3a4c7c"), (1, "#c8b8c8")], [(300, 400, 460, "#ffd8a0", 80)], 70,
            ["ridge:480,80,3,r1,4", "village", "haze"], ["pines:210", "drift", "snow:110"],
            r1="#566a94", wall="#6a4c3a", roof="#f0f6ff", pine="#1a3a3e", ground="#f2f6fc", rim="#ffffff", haze="#e8d8e0"),
          snowcap("#a8b8cc", "#dce8f4", "#ffffff"), ("#4a3424", False), ("#1c1410", "#6a4c34", "#f4ead8", "#ffd890"),
          [(A.o_crate, ("#7a5a3a", "#a88660")), (o_snowman, ("#e8782a", "#c82a2a")), (A.o_barrel, ("#6a4a2a", "#a07a48")), (A.o_post_lamp, ("#3a2a20", "#ffc060"))],
          ("lamp", "#3a2a20", "#ffc060")),
    world("aurorapeak", wall_of(["#6a7ab0", "#7a8cc4", "#5a6aa0", "#8a9cd4"], "#1c2448", 5, 8, "frost", "#e0f0ff"),
          S([(0, "#040a1c"), (0.6, "#0c2040"), (1, "#1a4a70")], [(640, 200, 600, "#5affc0", 70)], 160,
            ["aurora", "ridge:500,120,3,r1,6", "ridge:560,60,5,r2,8"], ["pines:170", "drift", "snow:70"],
            aur=["#4affb0", "#58a8ff", "#c070ff"], r1="#16305a", r2="#0c1e3c", rim="#8affd8", pine="#0c2438", ground="#d8e8f6"),
          snowcap("#7a96b8", "#c0d4ea", "#f4fbff"), ("#1c2a4a", False), ("#0c1428", "#3a4a7a", "#d0e8ff", "#6affc8"),
          [(o_snowpine, ("#0e3040", "#e8f6ff")), (o_icecrystal, ("#58d8c0", "#e0fff8")), (o_snowmound, ("#c8dcf0", "#ffffff")), (A.o_rock, ("#44587c", "#7a92b8"))],
          ("icicle", "#8affd8", "#ffffff")),
    world("crystalspires", wall_of(["#7a68c0", "#8a78d0", "#6a58b0", "#9a88e0"], "#1c1444", 4, 7, "veins", "#e0d0ff"),
          S([(0, "#0c0828"), (0.6, "#2a1c60"), (1, "#6a58b8")], [(640, 340, 520, "#b898ff", 90)], 110,
            ["spires", "haze"], ["crystals", "floor", "snow:60"],
            spire="#4a3a98", spire_l="#d0c0ff", haze="#a888ff", ground="#1c1440", crys="#7a68e0", crys_l="#f0e8ff"),
          flat("#3a2c78", "#c0a8ff", "#0c0828", "#f0e8ff", "sparkle"), ("#1c1444", True), ("#0c0828", "#5a48a8", "#e8e0ff", "#b898ff"),
          [(o_icecrystal, ("#8a70f0", "#f0e8ff")), (A.o_vase, ("#4a3a98", "#c0a8ff")), (o_icecrystal, ("#b898ff", "#ffffff")), (A.o_rock, ("#3a2c78", "#7a68c0"))],
          ("orb", "#4a3a98", "#c8b0ff")),
    world("frozenlake", wall_of(["#9ad0e8", "#a8dcf2", "#88c0dc", "#b8e6f8"], "#2a5878", 6, 7, "glint", "#ffffff"),
          S([(0, "#1a3050"), (0.55, "#5a88b8"), (1, "#d8ecf8")], [(900, 420, 500, "#fff4d8", 130)], 40,
            ["ridge:430,90,3,r1,4", "ridge:510,50,5,r2,6", "haze"], ["lake", "snow:80"],
            r1="#7a9ec4", r2="#5a80a8", rim="#ffffff", haze="#e8f4ff", lake_top="#bce4f8", lake="#4a88b8", glint="#ffffff"),
          flat("#8ac0e0", "#f4fcff", "#2a5070", "#ffffff", "pebbles"), ("#3a6890", False), ("#1a3450", "#6a9cc4", "#f4fcff", "#b8ecff"),
          [(A.o_reeds, ("#7aa0b8", "#d8f0f8")), (o_snowmound, ("#e8f4fc", "#ffffff")), (A.o_rock, ("#5a7a9a", "#9ab8d4")), (o_icecrystal, ("#8ad0f4", "#f4fcff"))],
          ("icicle", "#c8ecff", "#ffffff")),
    world("blizzard", wall_of(["#a8b4c4", "#b4c0d0", "#98a4b4", "#c0ccdc"], "#4a5668", 5, 8, "frost", "#ffffff"),
          S([(0, "#5a6a80"), (0.6, "#98a8bc"), (1, "#dce4ee")], [(640, 300, 600, "#ffffff", 100)], 0,
            ["ridge:480,70,4,r1,6", "haze"], ["pines:260", "drift", "snow:240"],
            r1="#8898ac", haze="#f4f8fc", pine="#34465c", ground="#f4f8fc", flake="#ffffff", rim="#ffffff"),
          snowcap("#8a9ab0", "#d0dae8", "#ffffff"), ("#5a6a80", False), ("#2a3444", "#7a8aa0", "#ffffff", "#c8d8f0"),
          [(o_snowpine, ("#2a3e54", "#ffffff")), (o_snowmound, ("#dde6f0", "#ffffff")), (A.o_post_lamp, ("#3a4658", "#ffd890")), (A.o_rock, ("#6a7a90", "#a8b8cc"))],
          ("icicle", "#d8e4f0", "#ffffff")),
    world("glacierwall", wall_of(["#5aa8c8", "#68b8d8", "#4a98b8", "#78c8e8"], "#0e3a52", 3, 9, "cracks", "#e8fcff", bevel=34),
          S([(0, "#08242e"), (0.6, "#1a5870"), (1, "#5ab0c8")], [(500, 300, 520, "#a0f0ff", 90)], 40,
            ["ridge:380,160,2,r1,3", "ridge:500,110,3,r2,5", "haze"], ["floor", "crystals", "snow:50"],
            r1="#1e6a88", r2="#145068", rim="#c8f8ff", haze="#80e8ff", ground="#0c3448", crys="#4ab8d8", crys_l="#e8ffff"),
          flat("#2a7898", "#b8f4ff", "#08242e", "#ffffff", "pebbles"), ("#0e3a50", True), ("#08242e", "#3a88a8", "#e0fcff", "#7ae8ff"),
          [(o_icecrystal, ("#5ac8e8", "#f0ffff")), (A.o_rock, ("#2a7090", "#6ac0d8")), (o_snowmound, ("#a0e0f0", "#ffffff")), (o_icecrystal, ("#8ae4ff", "#ffffff"))],
          ("icicle", "#9ae8ff", "#ffffff")),
    world("icepalace", wall_of(["#c8e4f8", "#d4ecfc", "#b8d8f0", "#e0f2fe"], "#5a88b0", 5, 8, "frost", "#ffffff"),
          S([(0, "#14306a"), (0.55, "#4a78c0"), (1, "#c8e4ff")], [(640, 300, 600, "#ffffff", 100)], 60,
            ["palace", "haze"], ["floor", "crystals", "snow:70"],
            pil="#7aa8d8", lit="#ffffff", haze="#d8ecff", ground="#8ab4e0", crys="#a8d4f8", crys_l="#ffffff"),
          flat("#a8d0f0", "#ffffff", "#4a78b0", "#ffffff", "tiles"), ("#5a88c0", True), ("#2a4a80", "#8ab8e8", "#ffffff", "#a8e0ff"),
          [(A.o_vase, ("#a8d0f0", "#ffffff")), (o_icecrystal, ("#a8d8ff", "#ffffff")), (A.o_candle, ("#e0f0ff", "#a8e0ff")), (o_snowmound, ("#e8f4ff", "#ffffff"))],
          ("chandelier", "#a8d0f0", "#d8f0ff")),
    world("pinehollow", wall_planks(["#4a3a2e", "#5a4838", "#3a2c22", "#665040"], "#140e0a", "#c8d8e0"),
          S([(0, "#0a1628"), (0.6, "#1e3450"), (1, "#4a6a80")], [(400, 380, 480, "#cfe8ff", 70)], 120,
            ["ridge:470,100,4,r1,5", "haze"], ["pines:95", "pines:210", "drift", "snow:100"],
            r1="#1a3048", haze="#a8c8e0", pine="#0e2832", ground="#e0ecf6", rim="#d8ecff"),
          snowcap("#7a90a8", "#c4d4e6", "#f4fbff"), ("#1e2c3c", False), ("#0c1620", "#4a5e78", "#e8f4ff", "#9ad0ff"),
          [(o_snowpine, ("#0e2832", "#f4faff")), (o_snowpine, ("#163a44", "#ffffff")), (A.o_rock, ("#4a5e78", "#8aa0bc")), (o_snowmound, ("#d8e6f2", "#ffffff"))],
          ("vine", "#c8d8e8", "#ffffff")),
    world("yetiden", wall_of(["#7a6a60", "#8a7a70", "#6a5a50", "#9a8a80"], "#2a201a", 4, 9, "frost", "#f0f4f8"),
          S([(0, "#161c2c"), (0.55, "#3a4660"), (1, "#8a96aa")], [(800, 360, 480, "#ffffff", 70)], 50,
            ["ridge:450,130,3,r1,6", "ridge:540,70,4,r2,8", "haze"], ["drift", "crystals", "snow:100"],
            r1="#3a4660", r2="#262e44", rim="#d8e4f0", haze="#c0cadc", ground="#c8d4e2", crys="#8aa0b8", crys_l="#e8f0f8"),
          snowcap("#6a6a78", "#b8bcc8", "#f4f8fc"), ("#2a2a38", False), ("#12141c", "#6a6a7a", "#f0f4f8", "#b0c0dc"),
          [(A.o_rock, ("#5a5868", "#9a9cac")), (o_snowmound, ("#d0d8e4", "#ffffff")), (F.o_skull, ("#d8d0c0", "#6ab8ff")), (o_icecrystal, ("#8ab0d0", "#f0f8ff"))],
          ("icicle", "#c8d4e4", "#ffffff")),
    world("frozenfall", wall_of(["#68b8d0", "#78c8e0", "#58a8c0", "#88d8f0"], "#0e4058", 5, 8, "glint", "#ffffff"),
          S([(0, "#0c2a3c"), (0.55, "#2a6a8a"), (1, "#9ae0f0")], [(640, 300, 520, "#e8ffff", 100)], 30,
            ["ridge:420,160,3,r1,5", "icicles", "haze"], ["lake", "crystals", "snow:60"],
            r1="#1a5a78", ice="#d8f8ff", haze="#b8f0ff", lake_top="#a8e8f8", lake="#2a7a9a", glint="#ffffff", crys="#58c0e0", crys_l="#ffffff", rim="#e8ffff"),
          flat("#4aa0c0", "#e8ffff", "#0c3448", "#ffffff", "pebbles"), ("#0e4058", True), ("#08242e", "#4a98b8", "#f0ffff", "#8af0ff"),
          [(A.o_reeds, ("#3a90a8", "#b8f0f8")), (o_icecrystal, ("#6ad0f0", "#ffffff")), (A.o_rock, ("#2a6a88", "#78c0d8")), (o_snowmound, ("#b8ecf8", "#ffffff"))],
          ("icicle", "#a8f0ff", "#ffffff")),
    world("moonsnow", wall_of(["#8a98c8", "#98a8d8", "#7a88b8", "#a8b8e8"], "#1c2450", 5, 8, "glint", "#f0f4ff"),
          S([(0, "#04081c"), (0.6, "#101c48"), (1, "#2a3c78")], [(960, 200, 500, "#c8d8ff", 110)], 220,
            ["moon:960,190,70", "ridge:500,110,3,r1,5", "ridge:570,60,5,r2,7"], ["pines:160", "drift", "snow:80"],
            moon="#f4f6ff", moon_g="#b8c8ff", r1="#1c2c60", r2="#101c44", rim="#a8b8f0", pine="#0a1636", ground="#c8d4f0"),
          snowcap("#6a7aa8", "#b4c0e4", "#f0f4ff"), ("#1c2450", False), ("#0c1236", "#4a5a98", "#e8eeff", "#a8b8ff"),
          [(o_snowpine, ("#101c48", "#e8eeff")), (o_snowmound, ("#c4d0ec", "#ffffff")), (o_icecrystal, ("#8a9cf0", "#f0f4ff")), (A.o_rock, ("#38468a", "#7a88c8"))],
          ("icicle", "#b8c8ff", "#ffffff")),
    world("icemine", wall_of(["#3a6a98", "#4a7aa8", "#2c5a88", "#5a8ab8"], "#08203c", 5, 8, "rivets", "#9ad0ff"),
          S([(0, "#040e1c"), (0.6, "#0e2a48"), (1, "#1a4a72")], [(640, 360, 500, "#5ab8ff", 80)], 0,
            ["chains", "icicles", "haze"], ["floor", "crystals", "torches:420"],
            chain="#5a7a9a", ice="#6ab8f0", haze="#3a98e0", ground="#0c2440", crys="#3a98d8", crys_l="#c0f0ff", fire="#6ab8ff"),
          flat("#2a4a6a", "#8ac0e8", "#06101c", "#ffb050", "rivets"), ("#0a1a2c", True), ("#06101c", "#3a6a98", "#d0eaff", "#78d0ff"),
          [(A.o_crate, ("#4a5a6a", "#7a8a9a")), (A.o_post_lamp, ("#2a4a6a", "#8ae0ff")), (o_icecrystal, ("#3a98d8", "#e0f8ff")), (A.o_barrel, ("#3a4a5a", "#6a7a8a"))],
          ("lamp", "#2a4a6a", "#8ae0ff")),
    world("wintertemple", wall_of(["#c8b8a0", "#d6c8b0", "#b8a890", "#e0d4bc"], "#5a4a38", 4, 9, "frost", "#ffffff"),
          S([(0, "#2a2040"), (0.5, "#6a5a88"), (1, "#e8c8b0")], [(640, 420, 520, "#ffe0b8", 110)], 60,
            ["ridge:500,90,3,r1,5", "arches", "haze"], ["floor", "torches:380", "snow:60"],
            r1="#6a5a88", pil="#b8a890", lit="#fff0d8", win="#ffd8a0", haze="#f4d8c8", ground="#8a7a98", fire="#ff9a3a"),
          flat("#b8a890", "#fff0d8", "#4a3a2a", "#ffffff", "tiles"), ("#5a4a3a", True), ("#2a2018", "#a89880", "#fff0d8", "#ffd8a0"),
          [(A.o_vase, ("#c8b8a0", "#e8d8b8")), (A.o_candle, ("#e8d8b8", "#ffb060")), (o_snowmound, ("#f0e8e0", "#ffffff")), (A.o_lanternstone, ("#a89880", "#ffc880"))],
          ("lamp", "#8a7a68", "#ffc060")),
    world("snowfortress", wall_bricks(["#8a96a6", "#98a4b4", "#7a8696", "#a6b2c2"], "#2a3444", "#ffffff"),
          S([(0, "#1a2438"), (0.55, "#4a5a78"), (1, "#a8b4c8")], [(640, 340, 560, "#e8f0ff", 90)], 50,
            ["ridge:520,90,3,r1,5", "wall", "towers", "haze"], ["floor", "banners", "snow:100"],
            r1="#4a5a78", tower="#5a6a84", win="#ffd890", roof="#e8f0fc", haze="#d0dcec", ground="#46566e", flag="#3a68c0", trim="#e8f0ff"),
          flat("#6a788c", "#d8e4f4", "#1a2232", "#ffffff", "tiles"), ("#2a3444", True), ("#141a26", "#5a6a84", "#e8f0ff", "#a8c8ff"),
          [(o_banner, ("#2a3444", "#3a68c0", "#e8f0ff")), (o_armor, ("#8a96a6", "#c8d4e4")), (A.o_crate, ("#5a6a7c", "#8a9aac")), (o_snowmound, ("#d8e2f0", "#ffffff"))],
          ("chandelier", "#5a6a84", "#ffd890")),
    world("frozenship", wall_planks(["#5a4a46", "#6a5a54", "#4a3a36", "#76645e"], "#1a1210", "#e0eef8"),
          S([(0, "#0c1a30"), (0.55, "#2a4668"), (1, "#7aa0c0")], [(500, 420, 520, "#cfe8ff", 80)], 90,
            ["ridge:470,80,3,r1,5", "haze"], ["lake", "crystals", "snow:100"],
            r1="#2a4668", haze="#b0d0e8", lake_top="#9ac8e4", lake="#2a5a82", glint="#ffffff", crys="#5aa8d0", crys_l="#f0fbff"),
          flat("#5a4038", "#b89888", "#1a100c", "#e8f4ff", "planks"), ("#2a1c18", False), ("#140c0a", "#6a5048", "#e8f0f8", "#9ad0ff"),
          [(A.o_anchor, ("#4a5a6a", "#8a9aaa")), (A.o_barrel, ("#5a4034", "#8a6858")), (o_snowmound, ("#dce8f4", "#ffffff")), (A.o_crate, ("#6a5044", "#9a7a68"))],
          ("lamp", "#4a3a36", "#ffc880")),
    world("coldcatacomb", wall_of(["#5a6a7a", "#667686", "#4a5a6a", "#728292"], "#10161e", 5, 8, "cracks", "#c8e4ff"),
          S([(0, "#04060c"), (0.6, "#0c1624"), (1, "#18283c")], [(640, 360, 500, "#5a98d8", 70)], 0,
            ["arches", "haze"], ["floor", "torches:300", "fog", "snow:40"],
            pil="#2a3848", lit="#7aa8d8", win="#5a98d8", haze="#3a68a8", ground="#0c1420", fire="#58a8ff", fogc="#a8c8e8"),
          flat("#2a3848", "#7a98b8", "#06080e", "#9ad0ff", "tiles"), ("#0c121c", True), ("#06080e", "#4a5a6a", "#d8eaff", "#7ab8ff"),
          [(F.o_skull, ("#c8d4de", "#58a8ff")), (A.o_candle, ("#8a9aaa", "#7ac0ff")), (A.o_vase, ("#3a4858", "#7a98b8")), (F.o_chain, ("#6a7a8a", "#58a8ff"))],
          ("chandelier", "#3a4858", "#7ac0ff")),
    world("stormsummit", wall_of(["#6a7488", "#767f94", "#5a6478", "#828ca0"], "#1a2030", 4, 9, "veins", "#d0e0ff"),
          S([(0, "#14182c"), (0.5, "#3a4262"), (1, "#8a96b8")], [(640, 160, 500, "#e8f0ff", 90)], 40,
            ["ridge:330,220,2,r1,6", "ridge:470,130,3,r2,6", "haze"], ["drift", "pines:300", "snow:200"],
            r1="#2a3252", r2="#3a4468", rim="#e0eaff", haze="#aab6d4", pine="#1a2640", ground="#cdd6e8"),
          snowcap("#6a7694", "#b4bed8", "#f4f8ff"), ("#262e48", False), ("#10142a", "#5a6684", "#eef2ff", "#a8c0ff"),
          [(A.o_rock, ("#4a5478", "#8a94b8")), (o_snowmound, ("#cdd6e8", "#ffffff")), (o_icecrystal, ("#8a9cd8", "#f4f8ff")), (o_snowpine, ("#1a2640", "#f4f8ff"))],
          ("icicle", "#c4d0ec", "#ffffff")),
    world("frostqueen", wall_of(["#6a9ad8", "#7aaae8", "#5a8ac8", "#8abaf4"], "#14285a", 4, 8, "runes", "#d8f0ff"),
          S([(0, "#0a1440"), (0.55, "#2a4aa8"), (1, "#7aa8f0")], [(640, 320, 600, "#aad0ff", 120)], 130,
            ["aurora", "palace", "haze"], ["floor", "crystals", "snow:90"],
            aur=["#58c0ff", "#a888ff"], pil="#2a4a98", lit="#cfe8ff", haze="#7ab0ff", ground="#14286a", crys="#5a98f0", crys_l="#ffffff"),
          flat("#2a4a98", "#a8d0ff", "#080e2c", "#ffffff", "sparkle"), ("#0e1a48", True), ("#080e2c", "#3a5aa8", "#e0f0ff", "#8ac8ff"),
          [(o_icecrystal, ("#5a98f0", "#ffffff")), (o_throne, ("#3a5aa8", "#cfe8ff")), (A.o_candle, ("#d8e8ff", "#8ac8ff")), (o_icecrystal, ("#9ac8ff", "#ffffff"))],
          ("chandelier", "#3a5aa8", "#a8d8ff")),
]

WORLDS81 = [
    world("castlegate", wall_bricks(["#58586a", "#626274", "#4a4a5c", "#6c6c80"], "#12121c", None),
          S([(0, "#0c0a1c"), (0.55, "#2a2048"), (1, "#6a4a78")], [(900, 260, 500, "#c8a0ff", 90)], 90,
            ["moon:900,200,60", "ridge:540,60,4,r1,6", "towers", "haze"], ["floor", "torches:360", "embers:30"],
            moon="#efe8ff", moon_g="#b090ff", r1="#1c1636", tower="#26203e", win="#ffc060", roof="#3a2c58", haze="#8a60c0", ground="#140e24", fire="#ff9a3a", emb=("#ffb040", "#ffd870")),
          flat("#3a3450", "#8a80a8", "#0c0a18", None, "tiles"), ("#14102a", True), ("#0c0a18", "#5a5470", "#e0dcf0", "#c8a0ff"),
          [(o_armor, ("#6a6a80", "#c8c8e0")), (o_banner, ("#2a2030", "#8a1a2a", "#e8c060")), (F.o_brazier, ("#3a3450", "#ff9a3a")), (A.o_crate, ("#4a3a30", "#7a5e48"))],
          ("chandelier", "#3a3450", "#ffc060")),
    world("dungeon", wall_of(["#4a4a46", "#545450", "#3c3c38", "#5e5e5a"], "#0a0a08", 5, 8, "cracks", "#101010"),
          S([(0, "#06060a"), (0.7, "#14141c"), (1, "#22222c")], [(640, 360, 480, "#ff9a3a", 60)], 0,
            ["chains", "haze"], ["floor", "torches:300", "fog", "embers:20"],
            chain="#5a5a64", haze="#ff9a3a", ground="#0e0e12", fire="#ff9a3a", fogc="#6a6a78", emb=("#ffb040", "#ffd870")),
          flat("#34342f", "#7a7a72", "#0a0a08", None, "pebbles"), ("#0c0c0a", True), ("#0a0a08", "#4a4a44", "#d8d8d0", None),
          [(F.o_chain, ("#6a6a72", "#ff9a3a")), (F.o_skull, ("#c8c0a8", "#ff9a3a")), (A.o_barrel, ("#3a2a1a", "#6a4a2a")), (F.o_brazier, ("#3a3a34", "#ff9a3a"))],
          ("chandelier", "#3a3a34", "#ff9a3a")),
    world("torchhall", wall_bricks(["#6a4a3a", "#765444", "#5a3c2e", "#825e4c"], "#1a0e08", "#ffd890"),
          S([(0, "#140806"), (0.6, "#3a1a10"), (1, "#7a3a1c")], [(640, 360, 600, "#ff8a2a", 100)], 0,
            ["arches", "haze"], ["floor", "torches:240", "embers:40"],
            pil="#3a2018", lit="#ff9a50", win="#ff8a2a", haze="#ff7a2a", ground="#1a0c08", fire="#ff8a2a", emb=("#ffb040", "#ff7a2a")),
          flat("#4a2a20", "#c88a50", "#140806", "#ffb050", "tiles"), ("#1e0e08", True), ("#140806", "#7a4a34", "#ffe0b0", "#ff9a3a"),
          [(F.o_brazier, ("#4a2a20", "#ff8a2a")), (A.o_vase, ("#6a3a28", "#c88a50")), (F.o_brazier, ("#5a3a28", "#ffb040")), (A.o_candle, ("#e8c890", "#ff9a40"))],
          ("lamp", "#4a2a20", "#ff9a3a")),
    world("bonecrypt", wall_of(["#8a8470", "#968e7a", "#7a7462", "#a49c88"], "#1a1810", 5, 8, "veins", "#2a2418"),
          S([(0, "#06080a"), (0.6, "#14181a"), (1, "#242a2a")], [(640, 360, 480, "#a0ffc0", 50)], 0,
            ["arches", "haze"], ["floor", "fog", "torches:420"],
            pil="#2a302c", lit="#8ad8a8", win="#6ad898", haze="#4ad890", ground="#0e1210", fire="#6aff9a", fogc="#a8d8b8"),
          flat("#3a3c34", "#a8aa94", "#0a0c08", "#d8d8c0", "pebbles"), ("#10140e", True), ("#0a0c08", "#7a7a66", "#f0f0dc", "#8affb0"),
          [(F.o_skull, ("#d8d4b8", "#4aff90")), (A.o_rock, ("#4a4c40", "#8a8c78")), (F.o_skull, ("#cac6aa", "#6affa8")), (A.o_candle, ("#d8d4b8", "#6aff9a"))],
          ("vine", "#8a8c78", "#6affa8")),
    world("armory", wall_of(["#5a606c", "#666c78", "#4a505c", "#727884"], "#0e1018", 5, 8, "rivets", "#c8d0e0"),
          S([(0, "#0a0c14"), (0.6, "#1c2234"), (1, "#3a4258")], [(640, 360, 520, "#ffb060", 60)], 0,
            ["banners", "haze"], ["floor", "torches:300", "banners"],
            flag="#a02030", trim="#e8c060", haze="#6a7a98", ground="#10141e", fire="#ff9a3a"),
          flat("#3a4252", "#9aa4b8", "#0a0c14", "#ffb050", "rivets"), ("#12161e", True), ("#0a0c14", "#5a6274", "#e8ecf8", "#ffb050"),
          [(o_armor, ("#7a8294", "#d0d8e8")), (A.o_crate, ("#4a3a2c", "#7a6048")), (A.o_gear, ("#5a6274", "#9aa4b8")), (o_banner, ("#2a2a34", "#a02030", "#e8c060"))],
          ("chandelier", "#4a5264", "#ffb050")),
    world("clocktower", wall_of(["#6a5a3a", "#76663f", "#5a4a30", "#827046"], "#1a1408", 4, 8, "rivets", "#f2d078"),
          S([(0, "#10182c"), (0.55, "#2a3a60"), (1, "#8a7a68")], [(640, 340, 500, "#ffd890", 90)], 100,
            ["moon:320,170,52", "towers", "haze"], ["floor", "chains", "embers:25"],
            moon="#f4efe0", moon_g="#ffd890", tower="#1c2038", win="#ffd070", roof="#2a3050", haze="#c8a878", ground="#141830", chain="#8a7a50", emb=("#ffd070", "#fff0a0")),
          flat("#5a4a30", "#e8c870", "#1a1408", "#ffe090", "rivets"), ("#20180c", True), ("#1a1408", "#8a7448", "#f8ecc0", "#ffd870"),
          [(A.o_gear, ("#8a7448", "#e8c870")), (A.o_gear, ("#6a5a38", "#c8a850")), (A.o_pipe, ("#8a7448", "#e8c870")), (A.o_post_lamp, ("#3a2a14", "#ffd070"))],
          ("chandelier", "#6a5a38", "#ffd070")),
    world("gargoylebridge", wall_of(["#4a4e5a", "#545866", "#3c404c", "#5e6272"], "#0a0c14", 4, 9, "frost", "#8a90a8"),
          S([(0, "#080a1c"), (0.55, "#1c2048"), (1, "#4a3a70")], [(300, 220, 520, "#a080ff", 90)], 150,
            ["moon:1000,170,64", "gargoyles", "towers"], ["floor", "fog", "torches:420"],
            moon="#e8e4ff", moon_g="#9a88ff", tower="#14162c", win="#ff9a50", roof="#24284a", fogc="#6a60a8", ground="#0c0e1c", fire="#b080ff"),
          flat("#2c3040", "#7a80a0", "#080a14", None, "tiles"), ("#0e1020", True), ("#080a14", "#4a4e66", "#d8dcf0", "#b8a0ff"),
          [(F.o_skull, ("#aab0c8", "#b080ff")), (F.o_brazier, ("#3a3e54", "#b080ff")), (A.o_vase, ("#3a3e54", "#7a80a0")), (F.o_chain, ("#6a7088", "#b080ff"))],
          ("chandelier", "#2c3040", "#b890ff")),
    world("bloodlibrary", F.wall_redbooks,
          S([(0, "#0c0408"), (0.6, "#2a0c14"), (1, "#5a1c24")], [(640, 360, 560, "#ff4a3a", 90)], 0,
            ["arches", "haze"], ["floor", "torches:260", "embers:30"],
            pil="#2a0c14", lit="#ff6a5a", win="#ff4a3a", haze="#ff3a2a", ground="#14060a", fire="#ff5a3a", emb=("#ff6a4a", "#ffa070")),
          flat("#4a1418", "#c89040", "#14060a", None, "planks"), ("#1e0a0c", True), ("#14060a", "#8a2a2a", "#ffd0b0", "#ff5a3a"),
          [(A.o_candle, ("#d8a030", "#ff7a3a")), (A.o_vase, ("#8a1a22", "#d8a030")), (F.o_brazier, ("#4a1418", "#ff5a2a")), (A.o_crate, ("#5a2a1c", "#8a4a30"))],
          ("chandelier", "#4a1418", "#ff7a4a")),
    world("royalgallery", wall_bricks(["#7a6aa0", "#8676b0", "#6a5a90", "#9282c0"], "#1c1230", "#f0d890"),
          S([(0, "#140c2c"), (0.55, "#3a2a68"), (1, "#8a6aa8")], [(640, 340, 600, "#ffe0a0", 90)], 60,
            ["arches", "banners", "haze"], ["floor", "banners", "embers:30"],
            pil="#4a3a78", lit="#f0e0ff", win="#ffd890", haze="#b890e0", ground="#241848", flag="#6a1a80", trim="#f0d070", emb=("#ffe090", "#ffffff")),
          flat("#5a4a88", "#d8c0f8", "#140c2c", "#f0d070", "tiles"), ("#241848", True), ("#140c2c", "#7a6aa8", "#f0e8ff", "#e0b8ff"),
          [(A.o_vase, ("#6a5a98", "#f0d070")), (o_banner, ("#2a1c48", "#6a1a80", "#f0d070")), (o_throne, ("#5a4a88", "#f0d070")), (A.o_candle, ("#f0e8c8", "#ffd070"))],
          ("chandelier", "#6a5a98", "#ffe090")),
    world("chainpit", wall_of(["#3a3c3a", "#444644", "#2c2e2c", "#4e504e"], "#060606", 5, 8, "rivets", "#808480"),
          S([(0, "#040404"), (0.7, "#100c0a"), (1, "#2a1810")], [(640, 600, 520, "#ff6a1a", 110)], 0,
            ["chains", "lava", "haze"], ["floor", "chains", "embers:50"],
            chain="#6a6c68", lava="#c8400a", lava_hot="#ffd060", haze="#ff6a1a", ground="#0a0806", emb=("#ff9a40", "#ffd070")),
          flat("#2c2e2c", "#7a7c78", "#060606", "#ff6a1a", "rivets"), ("#0a0a08", True), ("#060606", "#4a4c48", "#e0e2de", "#ff7a2a"),
          [(F.o_chain, ("#6a6c68", "#ff7a2a")), (F.o_emberpile, ("#2a2220", "#ff6a1a")), (A.o_pipe, ("#4a4c48", "#8a8c88")), (F.o_skull, ("#c8c4b0", "#ff6a1a"))],
          ("chandelier", "#3a3c3a", "#ff7a2a")),
    world("cursedchapel", wall_of(["#4a3a5a", "#564668", "#3c2e4c", "#605074"], "#0e0816", 5, 8, "runes", "#c080ff"),
          S([(0, "#080410"), (0.6, "#1c0c34"), (1, "#3a1a5a")], [(640, 340, 560, "#b050ff", 100)], 60,
            ["arches", "haze"], ["floor", "torches:300", "fog"],
            pil="#1c0e2c", lit="#c080ff", win="#b050ff", haze="#9a40e0", ground="#10081c", fire="#b050ff", fogc="#9a60d0"),
          flat("#2c1c40", "#9a6ad8", "#0a0410", "#d0a0ff", "tiles"), ("#10081c", True), ("#0a0410", "#5a3a88", "#f0e0ff", "#c070ff"),
          [(A.o_candle, ("#b890e8", "#c070ff")), (F.o_brazier, ("#3a2858", "#b050ff")), (A.o_vase, ("#3a2858", "#9a6ad8")), (F.o_skull, ("#c8c0d8", "#c070ff"))],
          ("chandelier", "#3a2858", "#c070ff")),
    world("blackforge", wall_of(["#2c2c34", "#36363e", "#22222a", "#404048"], "#04040a", 4, 9, "rivets", "#ff6a1a"),
          S([(0, "#080606"), (0.6, "#240c08"), (1, "#5a1c0c")], [(640, 560, 560, "#ff6a1a", 120)], 0,
            ["lava", "chains", "haze"], ["floor", "torches:280", "embers:60"],
            lava="#ff5a0a", lava_hot="#ffe070", chain="#5a5a64", haze="#ff5a1a", ground="#0a0606", fire="#ff6a1a", emb=("#ffb040", "#ff7a2a")),
          flat("#30303a", "#7a7a88", "#06060a", "#ff6a1a", "rivets"), ("#0a0a10", True), ("#06060a", "#4a4a58", "#e8e8f4", "#ff7a2a"),
          [(F.o_barrelhot, ("#4a2a18", "#8a5a30")), (A.o_gear, ("#4a4a58", "#8a8a98")), (A.o_pipe, ("#4a4a58", "#8a8a98")), (F.o_emberpile, ("#2a2220", "#ff6a1a"))],
          ("chandelier", "#30303a", "#ff7a2a")),
    world("mirrorhall", wall_of(["#7a8ab0", "#8696c0", "#6a7aa0", "#92a2d0"], "#10182c", 3, 9, "glint", "#ffffff", bevel=34),
          S([(0, "#0a1024"), (0.55, "#242e58"), (1, "#5a6aa0")], [(640, 320, 600, "#d8e4ff", 110)], 80,
            ["arches", "haze"], ["floor", "fog", "torches:420"],
            pil="#3a4678", lit="#e8f0ff", win="#d0e0ff", haze="#a8b8f0", ground="#141c3a", fire="#8ac0ff", fogc="#a8b8f0"),
          flat("#3a4678", "#c8d8ff", "#0a1024", "#ffffff", "sparkle"), ("#141c3a", True), ("#0a1024", "#5a6aa0", "#f4f8ff", "#a8c8ff"),
          [(A.o_vase, ("#5a6aa0", "#d0e0ff")), (A.o_candle, ("#e8f0ff", "#a8d0ff")), (o_throne, ("#4a5688", "#d0e0ff")), (A.o_vase, ("#6a7ab0", "#ffffff"))],
          ("chandelier", "#4a5688", "#d0e0ff")),
    world("voidstairs", wall_of(["#201a30", "#2a2240", "#181224", "#322a4a"], "#04020a", 4, 9, "runes", "#8a6aff"),
          S([(0, "#02010a"), (0.6, "#0c0620"), (1, "#1c0e3c")], [(640, 300, 560, "#7a40ff", 100)], 200,
            ["moon:640,220,80", "haze"], ["floor", "crystals", "embers:50"],
            moon="#2a1a50", moon_g="#8a50ff", haze="#7a40ff", ground="#0a0618", crys="#6a40d8", crys_l="#d0b0ff", emb=("#c8a0ff", "#8a5aff")),
          flat("#1c1634", "#6a4ad0", "#04020a", "#b090ff", "sparkle"), ("#080414", True), ("#04020a", "#3a2a70", "#e0d0ff", "#9a70ff"),
          [(o_icecrystal, ("#6a40d8", "#e0d0ff")), (F.o_brazier, ("#2a2048", "#9a50ff")), (A.o_vase, ("#2a2048", "#7a50d8")), (F.o_skull, ("#a898c8", "#9a50ff"))],
          ("orb", "#2a2048", "#b080ff")),
    world("demoncourt", wall_of(["#4a1c2a", "#562434", "#3c1420", "#602c3c"], "#10040a", 4, 8, "veins", "#ff3a4a"),
          S([(0, "#10040a"), (0.55, "#3a0c1c"), (1, "#8a1a2a")], [(640, 400, 620, "#ff2a3a", 110)], 40,
            ["towers", "gargoyles", "haze"], ["floor", "torches:240", "embers:50"],
            tower="#2a0c16", win="#ff3a3a", roof="#4a1424", haze="#ff2a3a", ground="#14060c", fire="#ff2a3a", emb=("#ff4a3a", "#ff9a5a")),
          flat("#3a1424", "#b83a4a", "#10040a", "#ff3a4a", "tiles"), ("#1a060e", True), ("#10040a", "#7a1c2a", "#ffc8c8", "#ff3a4a"),
          [(F.o_skull, ("#d0b8a8", "#ff2a3a")), (F.o_brazier, ("#4a1c2c", "#ff3a3a")), (o_throne, ("#4a1c2c", "#ff3a4a")), (F.o_chain, ("#6a5a64", "#ff2a3a"))],
          ("chandelier", "#4a1c2c", "#ff3a3a")),
    world("lavamoat", wall_of(["#3a2c28", "#443430", "#2e2220", "#4e3c38"], "#0a0402", 5, 8, "cracks", "#ff6a1a"),
          S([(0, "#100604"), (0.55, "#4a1608"), (1, "#c8481a")], [(640, 560, 600, "#ff8a2a", 130)], 30,
            ["towers", "lava", "haze"], ["floor", "banners", "embers:70"],
            tower="#201010", win="#ffb040", roof="#3a1a14", lava="#ff6a14", lava_hot="#ffe070", haze="#ff6a1a", ground="#120806", flag="#a01a10", trim="#ffb040", emb=("#ffb040", "#ff7a2a")),
          flat("#3a2420", "#a85a40", "#0e0604", "#ff7a2a", "pebbles"), ("#160a08", True), ("#0e0604", "#6a2a20", "#ffc080", "#ff7a2a"),
          [(o_banner, ("#2a1410", "#a01a10", "#ffb040")), (F.o_lavarock, ("#2e1410", "#ff6a1a")), (o_armor, ("#5a4038", "#a88878")), (F.o_emberpile, ("#2a1410", "#ff7a1a"))],
          ("chandelier", "#3a2420", "#ff8a2a")),
    world("thronepath", wall_bricks(["#6a2030", "#76283a", "#5a1828", "#823044"], "#1a060c", "#ffd070"),
          S([(0, "#14060c"), (0.55, "#481424"), (1, "#a02a3a")], [(640, 360, 620, "#ffd070", 90)], 50,
            ["arches", "banners", "haze"], ["floor", "banners", "torches:300"],
            pil="#3a0c1c", lit="#ffd070", win="#ffb040", haze="#ff4a4a", ground="#1c0810", flag="#8a1020", trim="#ffd070", fire="#ffb040"),
          flat("#4a1424", "#d8a040", "#14060c", "#ffd070", "tiles"), ("#220a12", True), ("#14060c", "#8a2a3a", "#ffe8c0", "#ffd070"),
          [(o_banner, ("#2a0c14", "#8a1020", "#ffd070")), (o_throne, ("#5a1828", "#ffd070")), (A.o_chest, ("#6a3018", "#d8a030", "#ffd84a")), (F.o_brazier, ("#4a1424", "#ffb040"))],
          ("chandelier", "#4a1424", "#ffd070")),
    world("stormkeep", wall_of(["#3a4254", "#444c60", "#2e3646", "#4e566a"], "#06080e", 4, 9, "cracks", "#a0c0ff"),
          S([(0, "#06080e"), (0.5, "#1c2236"), (1, "#3a4668")], [(640, 160, 600, "#a0c0ff", 110)], 40,
            ["ridge:420,150,3,r1,6", "towers", "haze"], ["floor", "torches:380", "snow:120"],
            r1="#161c2c", tower="#12182a", win="#ffd070", roof="#1e2640", haze="#6a80b8", ground="#0c1020", fire="#a0c0ff", flake="#a0c0ff"),
          flat("#262e44", "#7a88b0", "#06080e", "#a0c0ff", "tiles"), ("#0c1020", True), ("#06080e", "#4a5678", "#e0e8ff", "#a0c0ff"),
          [(A.o_post_lamp, ("#2a3248", "#a0c0ff")), (o_armor, ("#5a6684", "#a8b8d8")), (A.o_rock, ("#2a3248", "#5a6684")), (o_banner, ("#1c2234", "#2a4a98", "#e0e8ff"))],
          ("lamp", "#2a3248", "#a0c0ff")),
    world("hellgate", wall_of(["#3a1010", "#481818", "#2c0a0a", "#522020"], "#080202", 4, 8, "veins", "#ff4a10"),
          S([(0, "#100202"), (0.55, "#4a0c08"), (1, "#c82a0a")], [(640, 420, 640, "#ff5a1a", 130)], 30,
            ["arches", "lava", "haze"], ["floor", "torches:220", "embers:90"],
            pil="#2a0808", lit="#ff6a3a", win="#ff4a1a", lava="#ff4a0a", lava_hot="#ffd060", haze="#ff3a0a", ground="#140404", fire="#ff4a1a", emb=("#ff7a2a", "#ffd070")),
          flat("#3a1010", "#c8402a", "#0c0202", "#ff5a1a", "tiles"), ("#1a0606", True), ("#0c0202", "#7a1c10", "#ffc8a0", "#ff5a1a"),
          [(F.o_skull, ("#d0bca8", "#ff3a1a")), (F.o_brazier, ("#4a1410", "#ff4a1a")), (F.o_chain, ("#6a5050", "#ff3a1a")), (F.o_emberpile, ("#2a0e0a", "#ff5a1a"))],
          ("chandelier", "#3a1010", "#ff5a2a")),
    world("devilthrone", wall_of(["#2a0a1a", "#341226", "#220614", "#3e1a30"], "#06010a", 4, 8, "runes", "#ff2a5a"),
          S([(0, "#0a0210"), (0.55, "#3a0a24"), (1, "#8a1230")], [(640, 360, 640, "#ff2a5a", 130)], 120,
            ["moon:640,240,90", "towers", "banners", "haze"], ["floor", "torches:200", "embers:90"],
            moon="#8a1230", moon_g="#ff2a5a", tower="#1a0614", win="#ff2a5a", roof="#2a0a1e", haze="#ff2a5a", ground="#0e0208", flag="#a0102a", trim="#ffb040", fire="#ff2a5a", emb=("#ff4a6a", "#ffb0b0")),
          flat("#2a0a1c", "#a82a50", "#06010a", "#ff2a5a", "sparkle"), ("#14040c", True), ("#06010a", "#6a1a38", "#ffc0c8", "#ff2a5a"),
          [(o_throne, ("#3a0e24", "#ff2a5a")), (F.o_skull, ("#c8b8b8", "#ff2a5a")), (F.o_brazier, ("#3a0e24", "#ff2a5a")), (o_banner, ("#1a0614", "#a0102a", "#ffb040"))],
          ("chandelier", "#3a0e24", "#ff2a5a")),
]

A.WORLDS = []


def build(num):
    if 61 <= num <= 80:
        A.BASE = 60
        A.WORLDS = WORLDS61
        A.make(num - 60)
    else:
        A.BASE = 80
        A.WORLDS = WORLDS81
        A.make(num - 80)


if __name__ == "__main__":
    os.makedirs(M.OUT, exist_ok=True)
    for n in [int(a) for a in sys.argv[1:]] or range(61, 101):
        build(n)
        print("art", n)
