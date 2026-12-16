#!/usr/bin/env python3
"""Art of the NEW maze levels 1-10 (ten more worlds, art numbers 21-30).

Same parts as make_maze_art.py (wall, cap, under, spike_*, sky, far, near, decor, hang), written to
assets/art/maze/<21..30>_<part>.png. World 21 belongs to the new level 1, world 30 to the new level 10.

usage: python3 tools/make_maze_art2.py [world 1-10 ...]
"""
import math
import os
import random
import sys

from PIL import Image

import make_maze_art as M
from make_maze_art import (Canvas, W, H, SS, col, mix, gradient, ridge, stars, cloud, stones, bricks, crack,
                           noise)

BASE = 20          # art number = BASE + world


def hills(c, rng, base, amp, k, color, jag=0.0):
    c.poly(ridge(rng, base, amp, k, jag), col(color))


def gear(c, x, y, r, teeth, color, hole="#00000000", rot=0.0):
    pts = []
    for i in range(teeth * 2):
        a = rot + i * math.pi / teeth
        rr = r if i % 2 == 0 else r * 0.78
        pts += [(x + math.cos(a - 0.12) * rr, y + math.sin(a - 0.12) * rr), (x + math.cos(a + 0.12) * rr, y + math.sin(a + 0.12) * rr)]
    c.poly(pts, col(color))
    c.ell(x, y, r * 0.55, r * 0.55, col(mix(color, "#000000", 0.25)))
    c.ell(x, y, r * 0.18, r * 0.18, col(mix(color, "#ffffff", 0.3)))


# ================================================================= floor surface (96 px repeat, 4 variants)
def cap_grass(rng, dark, mid, light, flowers, density=100):
    c = Canvas(384, 64, wrap_x=True)
    y = 32
    c.rect(-8, y, 392, y + 14, col(mid))
    c.rect(-8, y, 392, y + 5, col(light))
    c.rect(-8, y + 11, 392, y + 16, col(dark))
    for _ in range(density):
        x = rng.uniform(0, 384)
        h = rng.uniform(5, 14)
        c.poly([(x - 2.5, y + 3), (x + rng.uniform(-5, 5), y - h), (x + 2.5, y + 3)], col(rng.choice((dark, mid, light))))
    for _ in range(9):
        x = rng.uniform(0, 384)
        c.ell(x, y - 3, 3.2, 3.2, col(rng.choice(flowers)))
    return c.done()


def cap_flat(rng, base, light, dark, accent=None, kind="plain"):
    c = Canvas(384, 64, wrap_x=True)
    y = 32
    c.rect(-8, y, 392, y + 13, col(base))
    c.rect(-8, y + 9, 392, y + 14, col(dark))
    c.rect(-8, y, 392, y + 4, col(light))
    if kind == "tiles":
        for x in range(0, 384, 48):
            c.rect(x - 1, y + 4, x + 1, y + 11, col(dark, 200))
    if kind == "rivets":
        for x in range(12, 384, 48):
            c.ell(x, y + 7, 2.6, 2.6, col(mix(light, "#ffffff", 0.3)))
            c.ell(x + 0.8, y + 7.8, 1.2, 1.2, col(dark))
    if kind == "planks":
        for x in range(0, 384, 96):
            c.rect(x - 1, y + 1, x + 1, y + 12, col(dark))
        for _ in range(30):
            x = rng.uniform(0, 384)
            c.line([(x, y + rng.uniform(3, 8)), (x + rng.uniform(8, 22), y + rng.uniform(3, 10))], col(dark, 150), 1)
    if kind == "sparkle":
        for _ in range(22):
            x = rng.uniform(0, 384)
            c.ell(x, y + rng.uniform(1, 8), 1.4, 1.4, col("#ffffff", 230))
    if kind == "pebbles":
        for _ in range(45):
            c.ell(rng.uniform(0, 384), rng.uniform(y + 2, y + 11), rng.uniform(1, 2.6), rng.uniform(0.8, 1.8), col(mix(base, "#000000", 0.35), 190))
    if accent:
        c.rect(-8, y + 5, 392, y + 7.5, col(accent))
    return c.done()


def under_trim(rng, dark, hard=False):
    c = Canvas(384, 32, wrap_x=True)
    c.rect(-8, -8, 392, 6, col(dark))
    if hard:
        c.rect(-8, 6, 392, 9, col(mix(dark, "#ffffff", 0.3), 220))
    else:
        for i in range(22):
            c.ell(i * 17.45 + rng.uniform(-4, 4), 5, rng.uniform(7, 11), rng.uniform(3, 8), col(dark))
    return c.done()


def spike_art(line, body, tip, glow=None):
    c = Canvas(96, 96)
    if glow:
        for i in (0, 1):
            c.glow(i * 48 + 24, 62, 30, glow, 140)
    for i in (0, 1):
        x = i * 48
        c.poly([(x + 1, 96), (x + 24, 30), (x + 47, 96)], col(line))
        c.poly([(x + 8, 92), (x + 24, 42), (x + 40, 92)], col(body))
        c.poly([(x + 24, 42), (x + 40, 92), (x + 24, 92)], col(mix(body, "#000000", 0.28)))
        c.poly([(x + 17, 63), (x + 24, 36), (x + 31, 63), (x + 24, 58)], col(tip))
        c.line([(x + 13, 86), (x + 22, 56)], col("#ffffff", 120), 3)
    c.rect(0, 90, 96, 96, col(line))
    return c.done()


# ================================================================= floor ornaments (96x96 frames, floor at the bottom)
def o_bush(c, rng, x, b, p):
    for _ in range(13):
        c.ell(x + rng.uniform(-24, 24), b - rng.uniform(6, 26), rng.uniform(9, 16), rng.uniform(7, 13), col(rng.choice(p[:3])))
    for _ in range(5):
        c.ell(x + rng.uniform(-22, 22), b - rng.uniform(10, 28), 3, 3, col(p[3]))


def o_flowers(c, rng, x, b, p):
    for dx in (-22, -9, 6, 20):
        h = rng.uniform(22, 44)
        c.line([(x + dx, b), (x + dx + rng.uniform(-3, 3), b - h)], col(p[0]), 3)
        c.ell(x + dx, b - h, 7, 7, col(p[1]))
        c.ell(x + dx, b - h, 3, 3, col(p[2]))


def o_rock(c, rng, x, b, p):
    for dx, s in ((-12, 1.0), (14, 0.6)):
        c.poly([(x + dx - 20 * s, b), (x + dx - 14 * s, b - 24 * s), (x + dx + 4 * s, b - 30 * s), (x + dx + 20 * s, b - 12 * s), (x + dx + 22 * s, b)], col(p[0]))
        c.poly([(x + dx - 14 * s, b - 24 * s), (x + dx + 4 * s, b - 30 * s), (x + dx + 6 * s, b - 18 * s)], col(p[1]))


def o_crate(c, rng, x, b, p):
    c.rect(x - 22, b - 40, x + 22, b, col(p[0]), r=3)
    c.rect(x - 18, b - 36, x + 18, b - 4, col(p[1]), r=2)
    c.line([(x - 18, b - 36), (x + 18, b - 4)], col(p[0]), 4)
    c.line([(x + 18, b - 36), (x - 18, b - 4)], col(p[0]), 4)


def o_barrel(c, rng, x, b, p):
    c.ell(x, b - 22, 22, 24, col(p[0]))
    c.rect(x - 21, b - 40, x + 21, b - 4, col(p[1]), r=10)
    for yy in (-32, -22, -12):
        c.rect(x - 21, b + yy - 2, x + 21, b + yy + 2, col(p[0]))
    c.line([(x - 12, b - 38), (x - 12, b - 6)], col("#ffffff", 70), 3)


def o_post_lamp(c, rng, x, b, p):
    c.rect(x - 3, b - 70, x + 3, b, col(p[0]))
    c.glow(x, b - 74, 40, p[1], 170)
    c.rect(x - 9, b - 88, x + 9, b - 68, col(p[1], 240), r=5)
    c.rect(x - 12, b - 92, x + 12, b - 86, col(p[0]), r=2)


def o_reeds(c, rng, x, b, p):
    for dx in range(-20, 24, 8):
        h = rng.uniform(40, 70)
        c.line([(x + dx, b), (x + dx + rng.uniform(-8, 8), b - h)], col(p[0]), 3)
        c.ell(x + dx + 1, b - h, 3, 8, col(p[1]))


def o_cactus(c, rng, x, b, p):
    c.rect(x - 8, b - 58, x + 8, b, col(p[0]), r=8)
    c.rect(x - 22, b - 40, x - 12, b - 24, col(p[0]), r=5)
    c.rect(x - 22, b - 28, x - 8, b - 22, col(p[0]), r=3)
    c.rect(x + 12, b - 46, x + 22, b - 30, col(p[0]), r=5)
    c.rect(x + 8, b - 34, x + 22, b - 28, col(p[0]), r=3)
    c.line([(x - 3, b - 54), (x - 3, b - 6)], col(p[1]), 2)
    c.ell(x, b - 60, 4, 4, col(p[2]))


def o_pine(c, rng, x, b, p):
    c.rect(x - 4, b - 14, x + 4, b, col(p[0]))
    for k, (w, y) in enumerate(((26, 12), (21, 34), (15, 54))):
        c.poly([(x - w, b - y), (x, b - y - 34), (x + w, b - y)], col(mix(p[1], "#000000", 0.15 * k)))
        c.poly([(x - w * 0.5, b - y - 12), (x, b - y - 34), (x + w * 0.5, b - y - 12)], col(p[2]))


def o_bamboo(c, rng, x, b, p):
    for dx, h in ((-14, 62), (0, 84), (15, 50)):
        c.rect(x + dx - 4, b - h, x + dx + 4, b, col(p[0]), r=3)
        for yy in range(12, int(h), 20):
            c.rect(x + dx - 5, b - yy - 1, x + dx + 5, b - yy + 2, col(p[1]))
        c.ell(x + dx + 9, b - h + 6, 10, 3, col(p[1]))


def o_gear(c, rng, x, b, p):
    gear(c, x, b - 20, 20, 8, p[0])
    c.rect(x - 4, b - 6, x + 4, b, col(p[1]))
    gear(c, x + 24, b - 12, 12, 6, p[1], rot=0.3)


def o_pipe(c, rng, x, b, p):
    c.rect(x - 10, b - 60, x + 10, b, col(p[0]), r=3)
    c.rect(x - 14, b - 66, x + 14, b - 56, col(p[1]), r=3)
    c.rect(x - 6, b - 58, x - 2, b, col("#ffffff", 70))
    c.ell(x, b - 80, 14, 10, col("#ffffff", 70))
    c.ell(x + 6, b - 94, 10, 8, col("#ffffff", 40))


def o_vase(c, rng, x, b, p):
    c.poly([(x - 10, b), (x - 18, b - 30), (x - 8, b - 46), (x - 8, b - 56), (x + 8, b - 56), (x + 8, b - 46), (x + 18, b - 30), (x + 10, b)], col(p[0]))
    c.rect(x - 16, b - 34, x + 16, b - 28, col(p[1]))
    c.rect(x - 11, b - 60, x + 11, b - 55, col(p[1]), r=2)


def o_candle(c, rng, x, b, p):
    c.rect(x - 14, b - 6, x + 14, b, col(p[0]), r=2)
    c.rect(x - 3, b - 48, x + 3, b - 6, col(p[0]))
    for dx in (-18, 18):
        c.line([(x, b - 36), (x + dx, b - 44), (x + dx, b - 54)], col(p[0]), 3)
        c.rect(x + dx - 3, b - 66, x + dx + 3, b - 54, col("#fff4e0"))
        c.glow(x + dx, b - 74, 22, p[1], 200)
        c.ell(x + dx, b - 72, 3, 6, col("#ffe27a"))
    c.rect(x - 3, b - 68, x + 3, b - 48, col("#fff4e0"))
    c.glow(x, b - 76, 24, p[1], 200)
    c.ell(x, b - 74, 3, 6, col("#ffe27a"))


def o_anchor(c, rng, x, b, p):
    c.line([(x, b - 56), (x, b - 8)], col(p[0]), 5)
    c.line([(x - 12, b - 44), (x + 12, b - 44)], col(p[0]), 5)
    c.line([(x - 22, b - 20), (x - 12, b - 6), (x, b - 8), (x + 12, b - 6), (x + 22, b - 20)], col(p[0]), 5)
    c.ell(x, b - 60, 6, 6, col(p[1]))


def o_chest(c, rng, x, b, p):
    c.rect(x - 24, b - 34, x + 24, b, col(p[0]), r=4)
    c.rect(x - 24, b - 34, x + 24, b - 20, col(mix(p[0], "#ffffff", 0.15)), r=8)
    c.rect(x - 26, b - 22, x + 26, b - 17, col(p[1]))
    c.rect(x - 5, b - 24, x + 5, b - 12, col(p[1]), r=2)
    for _ in range(5):
        c.ell(x + rng.uniform(-22, 22), b - rng.uniform(0, 2), 4, 3, col(p[2]))


def o_cloudpuff(c, rng, x, b, p):
    for dx, r in ((-16, 12), (0, 17), (16, 12)):
        c.ell(x + dx, b - r * 0.8, r, r * 0.8, col(p[0], 235))


def o_shell(c, rng, x, b, p):
    c.ell(x, b - 12, 18, 14, col(p[0]))
    for a in range(-3, 4):
        c.line([(x, b - 2), (x + a * 6, b - 22)], col(p[1]), 2)
    c.ell(x + 22, b - 8, 8, 6, col(p[2]))


def o_pumpkin(c, rng, x, b, p):
    for dx in (-10, 10):
        c.ell(x + dx, b - 16, 15, 16, col(p[0]))
        c.ell(x + dx, b - 16, 8, 16, col(mix(p[0], "#ffffff", 0.18)))
        c.rect(x + dx - 2, b - 38, x + dx + 2, b - 28, col(p[1]))


def o_lanternstone(c, rng, x, b, p):
    c.rect(x - 14, b - 10, x + 14, b, col(p[0]), r=2)
    c.rect(x - 5, b - 34, x + 5, b - 10, col(p[0]))
    c.glow(x, b - 46, 30, p[1], 150)
    c.rect(x - 11, b - 58, x + 11, b - 34, col(p[0]), r=2)
    c.rect(x - 6, b - 54, x + 6, b - 38, col(p[1], 240))
    c.poly([(x - 18, b - 56), (x, b - 72), (x + 18, b - 56)], col(mix(p[0], "#000000", 0.2)))


def decor_art(rng, items):
    c = Canvas(384, 96)
    for f, (fn, pal) in enumerate(items):
        fn(c, rng, f * 96 + 48, 96, pal)
    return c.done()


# ================================================================= hanging ornaments (96x192)
def hang_art(rng, kind, a, b="#ffffff"):
    c = Canvas(96, 192)
    x = 48
    if kind == "vine":
        for dx, h in ((-18, 90), (0, 140), (17, 70)):
            pts = [(x + dx + math.sin(t * 0.8 + dx) * 6, t * h / 10.0) for t in range(11)]
            c.line(pts, col(a), 4)
            for p in pts[1::2]:
                c.ell(p[0] + rng.choice((-7, 7)), p[1], 9, 5, col(mix(a, "#ffffff", 0.18)))
            c.ell(pts[-1][0], pts[-1][1], 6, 8, col(b))
        return c.done()
    if kind == "icicle":
        for dx, h in ((-20, 80), (-4, 130), (14, 96), (28, 60)):
            c.poly([(x + dx - 8, 0), (x + dx + 8, 0), (x + dx, h)], col(a, 235))
            c.poly([(x + dx - 3, 0), (x + dx + 8, 0), (x + dx, h)], col(mix(a, "#ffffff", 0.5), 235))
        c.glow(x, 110, 40, b, 90)
        return c.done()
    for k in range(7):
        c.ell(x, 6 + k * 13, 4, 8, col(a))
    c.glow(x, 116, 48, b, 190)
    if kind == "orb":
        c.ell(x, 116, 20, 20, col(b, 235))
        c.ell(x - 5, 110, 7, 7, col("#ffffff", 200))
        c.rect(x - 9, 92, x + 9, 100, col(a), r=3)
    elif kind == "chandelier":
        c.rect(x - 34, 100, x + 34, 108, col("#e0b040"), r=3)
        for dx in (-30, -15, 0, 15, 30):
            c.rect(x + dx - 3, 84, x + dx + 3, 100, col("#fff4e0"))
            c.glow(x + dx, 78, 18, b, 220)
            c.ell(x + dx, 80, 3, 6, col("#ffe27a"))
            c.line([(x + dx, 108), (x + dx * 0.6, 132)], col("#e0b040"), 2)
            c.ell(x + dx * 0.6, 134, 3, 5, col("#fff4ff", 230))
    else:   # lamp
        c.rect(x - 16, 98, x + 16, 138, col(b, 235), r=9)
        c.ell(x, 118, 8, 12, col("#ffffff", 210))
        c.rect(x - 21, 90, x + 21, 101, col(a), r=4)
        c.rect(x - 16, 135, x + 16, 144, col(a), r=4)
        for dx in (-10, 10):
            c.rect(x + dx - 2, 98, x + dx + 2, 138, col(a))
    return c.done()


# ================================================================= walls (384x384, repeat)
def wall_soil(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#6a4527"))
    for _ in range(120):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(10, 30), rng.uniform(6, 16), col(rng.choice(("#7a5230", "#5a3a20", "#845a36")), 150))
    for _ in range(60):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(4, 8), rng.uniform(3, 6), col(rng.choice(("#d8c8a8", "#b8a888", "#e8dcc0"))))
        c.ell(x - 1, y - 1, 2, 1.5, col("#ffffff", 150))
    for _ in range(14):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.line([(x, y), (x + rng.uniform(-30, 30), y + rng.uniform(10, 40)), (x + rng.uniform(-40, 40), y + rng.uniform(30, 70))], col("#3e2614", 200), 3)
    return c.done()


def wall_chalk(rng):
    im, edge = stones(rng, ["#ebe8da", "#dfdccd", "#f4f1e4", "#d4d8d0"], "#8f9488", n=5, gap=7, bevel=22)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(26):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(5, 10), rng.uniform(4, 7), col("#3a4452", 230))
        c.ell(x - 2, y - 2, 2.5, 1.8, col("#9ab0c8", 200))
    for _ in range(8):
        crack(c, rng, rng.uniform(0, 384), rng.uniform(0, 384), col("#9a9a86", 190), 2)
    return c.done()


def wall_slate(rng):
    im, edge = stones(rng, ["#5a4a8a", "#66549a", "#4e3f7a", "#72609e"], "#1e1238", n=6, gap=6, bevel=24, facet=True)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(30):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(2, 5), rng.uniform(2, 5), col("#d8c0ff", 150))
    return c.done()


def wall_bamboo_stone(rng):
    im, edge = stones(rng, ["#3e5a40", "#486a48", "#34503a", "#52704a"], "#122416", n=5, gap=7, bevel=24)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(40):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        for _ in range(6):
            c.ell(x + rng.uniform(-12, 12), y + rng.uniform(-5, 5), rng.uniform(4, 8), rng.uniform(2, 4), col(rng.choice(("#78c050", "#5aa83e", "#9ad868")), 200))
    for x in (60, 190, 310):
        c.rect(x - 5, -10, x + 5, 394, col("#b8c868", 90), r=4)
    return c.done()


def wall_iceblock(rng):
    c = bricks(rng, ["#5a9ed8", "#68ace4", "#4e90cc", "#74b6ea"], "#1c4a82", 128, 64, gap=6, radius=5)
    for _ in range(26):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.line([(x, y), (x + 14, y - 14)], col("#ffffff", 170), 2)
        c.line([(x + 5, y + 4), (x + 12, y - 3)], col("#ffffff", 120), 2)
    for _ in range(10):
        crack(c, rng, rng.uniform(0, 384), rng.uniform(0, 384), col("#e8fbff", 180), 2, 6)
    return c.done()


def wall_strata(rng):
    c = Canvas(384, 384, True, True)
    cols = ["#b4502c", "#c8663a", "#a0442a", "#d88048", "#8c3a24", "#c05a34", "#e09a60", "#a84c2c"]
    for i in range(8):
        y = i * 48
        pts = [(x, y + 3 * math.sin(x / 384.0 * 6.283 * (i % 3 + 1) + i)) for x in range(-8, 400, 8)]
        c.poly(pts + [(400, y + 52), (-8, y + 52)], col(cols[i]))
        c.line(pts, col(mix(cols[i], "#ffd8a0", 0.35), 200), 2)
        c.line([(p[0], p[1] + 46) for p in pts], col(mix(cols[i], "#000000", 0.35), 160), 3)
    for _ in range(110):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(1.5, 4), rng.uniform(1, 2.5), col(rng.choice(("#6a2a18", "#f0b070", "#e8946a")), 200))
    for _ in range(7):
        crack(c, rng, rng.uniform(0, 384), rng.uniform(0, 384), col("#4a1a10", 170), 2, 4)
    return c.done()


def wall_brass(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#2a180a"))
    for i in range(4):
        for j in range(4):
            x0, y0 = i * 96 + 3, j * 96 + 3
            base = rng.choice(("#9a6428", "#a8722e", "#8a5a24", "#b07a34"))
            c.rect(x0, y0, x0 + 90, y0 + 90, col(mix(base, "#000000", 0.35)), r=6)
            c.rect(x0 + 2, y0 + 2, x0 + 86, y0 + 84, col(mix(base, "#ffffff", 0.25)), r=5)
            c.rect(x0 + 5, y0 + 5, x0 + 85, y0 + 85, col(base), r=4)
            c.rect(x0 + 14, y0 + 14, x0 + 76, y0 + 76, col(mix(base, "#000000", 0.14)), r=3)
            for dx, dy in ((9, 9), (81, 9), (9, 81), (81, 81)):
                c.ell(x0 + dx, y0 + dy, 4.2, 4.2, col("#3a2410"))
                c.ell(x0 + dx - 0.8, y0 + dy - 0.8, 2.6, 2.6, col("#e8b868"))
            if (i + j) % 3 == 0:
                gear(c, x0 + 45, y0 + 45, 22, 8, "#6a4220", rot=(i + j) * 0.3)
            if rng.random() < 0.4:
                x = x0 + rng.uniform(20, 70)
                c.rect(x, y0 + 5, x + 6, y0 + rng.uniform(40, 80), col("#3a8a6a", 120), r=3)
    return c.done()


def wall_marble(rng):
    c = bricks(rng, ["#f2eef8", "#e8e2f2", "#f8f4ff", "#dcd6ea"], "#b4aacc", 192, 96, gap=5, radius=4)
    for _ in range(18):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.line([(x, y), (x + rng.uniform(-40, 40), y + rng.uniform(10, 40)), (x + rng.uniform(-50, 50), y + rng.uniform(30, 80))], col("#a898c8", 120), 2)
    for y in (0, 96, 192, 288):
        c.rect(-8, y - 1.5, 392, y + 1.5, col("#e8b830"))
    for x in (0, 192):
        for y in (48, 144, 240, 336):
            c.poly([(x, y - 10), (x + 10, y), (x, y + 10), (x - 10, y)], col("#e8b830"))
            c.ell(x, y, 3, 3, col("#fff4c0"))
    return c.done()


def wall_planks(rng):
    c = bricks(rng, ["#5a3a1e", "#6a4424", "#4e3018", "#74502a"], "#1a0e06", 192, 48, gap=4, radius=3)
    for _ in range(60):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.line([(x, y), (x + rng.uniform(14, 40), y + rng.uniform(-2, 2))], col("#2a160a", 150), 1.5)
    for j in range(8):
        for x in (14, 178):
            xx = x + (j % 2) * 96
            c.ell(xx, j * 48 + 24, 3, 3, col("#1a1a22"))
            c.ell(xx - 0.7, j * 48 + 23, 1.2, 1.2, col("#8a9098"))
    for _ in range(7):
        x, y = rng.uniform(0, 384), rng.uniform(0, 340)
        c.rect(x, y, x + 6, y + 30, col("#2c7a6a", 40), r=3)
    return c.done()


def wall_brocade(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#5e0c20"))
    for _ in range(200):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(8, 20), rng.uniform(8, 20), col(rng.choice(("#6e1228", "#4e0a1a")), 70))
    for i in range(5):
        for j in range(5):
            x, y = i * 96, j * 96
            c.line([(x, y - 48), (x + 48, y), (x, y + 48), (x - 48, y), (x, y - 48)], col("#d8a838", 220), 2.5)
            c.poly([(x, y - 18), (x + 18, y), (x, y + 18), (x - 18, y)], col("#c08a2c", 240))
            c.poly([(x, y - 9), (x + 9, y), (x, y + 9), (x - 9, y)], col("#f4d070"))
            c.ell(x + 48, y + 48, 4, 4, col("#f4d070"))
    return c.done()


# ================================================================= sceneries (sky, far, near)
def scene_meadow(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#4aa8f0"), (0.5, "#a8e0ff"), (1, "#fff2c8")]))
    sky.glow(1000, 110, 230, "#ffffff", 220)
    sky.ell(1000, 110, 46, 46, col("#fff6c8"))
    for x, y, s in ((200, 110, 44), (560, 70, 36), (820, 190, 50), (1150, 260, 34), (60, 300, 30)):
        cloud(sky, rng, x, y, s, "#ffffff", 235)
    far = Canvas(W, H, wrap_x=True)
    hills(far, rng, 470, 120, 3, "#8cd070")
    hills(far, rng, 520, 110, 4, "#6cbc58")
    x = 820                       # windmill
    far.poly([(x - 34, 560), (x - 20, 400), (x + 20, 400), (x + 34, 560)], col("#f2e8d0"))
    far.poly([(x - 30, 400), (x, 360), (x + 30, 400)], col("#c8402c"))
    far.rect(x - 8, 500, x + 8, 560, col("#8a5a30"), r=3)
    for k in range(4):
        a = k * 1.571 + 0.4
        far.line([(x, 396), (x + math.cos(a) * 110, 396 + math.sin(a) * 110)], col("#8a5a30"), 6)
        ex, ey = x + math.cos(a) * 110, 396 + math.sin(a) * 110
        px, py = -math.sin(a) * 18, math.cos(a) * 18
        far.poly([(x + math.cos(a) * 40, 396 + math.sin(a) * 40), (ex, ey), (ex + px, ey + py), (x + math.cos(a) * 40 + px, 396 + math.sin(a) * 40 + py)], col("#fffaf0"))
    far.ell(x, 396, 8, 8, col("#6a4020"))
    near = Canvas(W, H, wrap_x=True)
    hills(near, rng, 580, 70, 5, "#4ea84a")
    x = 260                       # barn
    near.rect(x - 70, 500, x + 70, 580, col("#c43a2c"))
    near.poly([(x - 80, 504), (x - 40, 450), (x + 40, 450), (x + 80, 504)], col("#a42a20"))
    near.rect(x - 22, 530, x + 22, 580, col("#f4e8d0"))
    near.line([(x - 22, 530), (x + 22, 580)], col("#c43a2c"), 4)
    near.line([(x + 22, 530), (x - 22, 580)], col("#c43a2c"), 4)
    for hx in (700, 1100):
        near.ell(hx, 570, 38, 26, col("#e8c850"))
        near.ell(hx - 10, 562, 22, 12, col("#f6dc78"))
    for fx in range(480, 640, 28):
        near.rect(fx, 540, fx + 8, 590, col("#f4ecd8"), r=2)
    near.rect(470, 552, 640, 560, col("#f4ecd8"))
    for _ in range(40):
        near.ell(rng.uniform(0, W), rng.uniform(585, 640), 3, 3, col(rng.choice(("#ffffff", "#ffe45c", "#ff9ac4"))))
    return sky, far, near


def scene_seaside(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#58b4f0"), (0.45, "#b8e4f8"), (0.62, "#ffe8c0"), (1, "#2a9ac8")]))
    sky.glow(380, 330, 300, "#fff2c0", 190)
    for x, y, s in ((200, 90, 40), (700, 150, 46), (1100, 70, 34)):
        cloud(sky, rng, x, y, s, "#ffffff", 230)
    sky.rect(0, 420, W, H, col("#2a9ac8"))
    far = Canvas(W, H, wrap_x=True)
    for i in range(16):
        y = 425 + i * 16
        for _ in range(9):
            x = rng.uniform(0, W)
            far.line([(x, y), (x + rng.uniform(30, 90), y + rng.uniform(-1, 1))], col("#e8fbff", 110), 2)
    far.poly([(40, 424), (120, 392), (190, 408), (260, 424)], col("#6a8aa8"))   # island
    for x, s in ((520, 1.0), (880, 0.7), (1130, 0.5)):
        far.poly([(x - 26 * s, 440), (x + 26 * s, 440), (x + 18 * s, 452), (x - 18 * s, 452)], col("#8a3a2c"))
        far.line([(x, 440), (x, 386)], col("#5a3a20"), 3)
        far.poly([(x + 3, 388), (x + 34 * s, 436), (x + 3, 436)], col("#ffffff"))
        far.poly([(x - 3, 396), (x - 26 * s, 436), (x - 3, 436)], col("#f4e0c8"))
    for x, y in ((300, 200), (330, 220), (930, 170), (960, 190), (640, 130)):
        far.line([(x - 14, y + 6), (x - 6, y), (x, y + 5), (x + 6, y), (x + 14, y + 6)], col("#f4f8ff"), 3)
    near = Canvas(W, H, wrap_x=True)
    for x0, w in ((-40, 330), (840, 420)):
        near.poly([(x0, H), (x0, 360), (x0 + w * 0.25, 340), (x0 + w * 0.55, 372), (x0 + w, 400), (x0 + w + 60, H)], col("#dedacb"))
        near.poly([(x0, 360), (x0 + w * 0.25, 340), (x0 + w * 0.55, 372), (x0 + w, 400), (x0 + w, 420), (x0, 390)], col("#5cb870"))
        for k in range(5):
            near.line([(x0 + 20 + k * w / 5, 420), (x0 + 28 + k * w / 5, H)], col("#b8b4a2", 160), 3)
    x = 1010                     # lighthouse
    near.poly([(x - 30, 380), (x - 20, 230), (x + 20, 230), (x + 30, 380)], col("#f8f4ea"))
    for yy, hh in ((250, 30), (310, 30)):
        near.poly([(x - 21 - (yy - 230) * 0.05, yy), (x + 21 + (yy - 230) * 0.05, yy), (x + 22 + (yy + hh - 230) * 0.05, yy + hh), (x - 22 - (yy + hh - 230) * 0.05, yy + hh)], col("#d8402c"))
    near.rect(x - 24, 214, x + 24, 232, col("#3a4452"))
    near.rect(x - 14, 190, x + 14, 214, col("#ffe27a"))
    near.glow(x, 202, 80, "#ffe27a", 150)
    near.poly([(x - 26, 190), (x, 164), (x + 26, 190)], col("#d8402c"))
    return sky, far, near


def scene_lavender(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#1c1248"), (0.45, "#6a3a9a"), (0.8, "#f08ab0"), (1, "#ffc8a0")]))
    stars(sky, rng, 160, "#ffffff", 300)
    sky.glow(860, 150, 260, "#ffd8f0", 170)
    sky.ell(860, 150, 62, 62, col("#fff4e8"))
    sky.ell(842, 136, 14, 14, col("#e8d4e0"))
    sky.ell(880, 170, 10, 10, col("#e8d4e0"))
    far = Canvas(W, H, wrap_x=True)
    hills(far, rng, 480, 130, 3, "#5a3a8a")
    hills(far, rng, 540, 90, 4, "#46286e")
    for x, w in ((180, 60), (520, 76), (960, 66), (1170, 50)):   # cottages
        far.rect(x - w / 2, 470, x + w / 2, 520, col("#2a1648"))
        far.poly([(x - w / 2 - 8, 472), (x, 430), (x + w / 2 + 8, 472)], col("#1c0e34"))
        far.rect(x - 8, 486, x + 8, 504, col("#ffd070"))
        far.glow(x, 495, 34, "#ffb050", 150)
    near = Canvas(W, H, wrap_x=True)
    hills(near, rng, 580, 60, 4, "#32184f")
    for row in range(7):          # lavender rows
        y = 560 + row * 22
        for x in range(-10, W + 20, 14):
            h = 20 + row * 3 + rng.uniform(-4, 4)
            near.line([(x + row * 3, y), (x + row * 3 + rng.uniform(-2, 2), y - h)], col(mix("#a070e0", "#e0b8ff", row / 7.0)), 5)
            near.ell(x + row * 3, y - h, 3.5, 6, col("#f0d8ff"))
    for tx in (140, 700, 1060):
        near.rect(tx - 5, 470, tx + 5, 560, col("#1c0e34"))
        for _ in range(7):
            near.ell(tx + rng.uniform(-30, 30), 450 + rng.uniform(-20, 20), rng.uniform(14, 24), rng.uniform(12, 20), col("#241042"))
    return sky, far, near


def scene_bamboo(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#bfe8c0"), (0.5, "#e8f6cc"), (1, "#a8d890")]))
    sky.glow(700, 60, 360, "#ffffe0", 200)
    far = Canvas(W, H, wrap_x=True)
    hills(far, rng, 400, 160, 3, "#9cc89a")
    for i in range(26):
        x = i * W / 26 + rng.uniform(-14, 14)
        w = rng.uniform(10, 18)
        far.rect(x - w / 2, -10, x + w / 2, H, col("#8cc078", 180))
        for y in range(20, H, 70):
            far.rect(x - w / 2 - 1, y, x + w / 2 + 1, y + 4, col("#6aa05a", 200))
    near = Canvas(W, H, wrap_x=True)
    for i in range(9):
        x = i * W / 9 + rng.uniform(-30, 30)
        w = rng.uniform(26, 40)
        near.rect(x - w / 2, -10, x + w / 2, H, col("#4c9a3c"), r=4)
        near.rect(x - w / 2, -10, x - w / 2 + 8, H, col("#7cc85a"), r=3)
        for y in range(30 + int(x) % 50, H, 90):
            near.rect(x - w / 2 - 2, y, x + w / 2 + 2, y + 7, col("#2e6a2a"), r=2)
            for s in (-1, 1):
                near.line([(x, y), (x + s * 70, y - 34), (x + s * 110, y - 20)], col("#3e8a34"), 5)
                near.ell(x + s * 100, y - 26, 30, 7, col("#5ab048"))
    for x in (300, 960):
        near.rect(x - 18, 566, x + 18, 600, col("#8a8a84"), r=3)
        near.rect(x - 10, 534, x + 10, 566, col("#6a6a66"))
        near.rect(x - 24, 516, x + 24, 536, col("#8a8a84"), r=3)
        near.poly([(x - 32, 518), (x, 490), (x + 32, 518)], col("#9a9a94"))
    return sky, far, near


def scene_aurora(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#020618"), (0.55, "#08244a"), (1, "#124a78")]))
    stars(sky, rng, 300, "#ffffff", 440)
    for k, (c1, y0) in enumerate((("#30ffb0", 150), ("#58e8ff", 200), ("#ff6ad0", 120))):
        rib = Canvas(W, H)
        pts = [(x, y0 + 60 * math.sin(x / 190.0 + k * 1.7) + 25 * math.sin(x / 63.0 + k)) for x in range(-20, W + 40, 10)]
        for off, a in ((0, 70), (22, 55), (44, 40), (66, 26), (88, 14)):
            rib.line([(p[0], p[1] + off) for p in pts], col(c1, a), 40)
        sky.paste(rib.im.filter(M.ImageFilter.GaussianBlur(16)))
    far = Canvas(W, H, wrap_x=True)
    for poly, (x, top, half, h) in M.peaks(rng, 520, 200, 320, 3):
        far.poly(poly, col("#0c2a50"))
        far.poly([(x, top), (x - half * 0.3, top + h * 0.34), (x - half * 0.1, top + h * 0.27), (x + half * 0.05, top + h * 0.36), (x + half * 0.25, top + h * 0.32)], col("#9ac8f0"))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 600, W + 10, H, col("#0a1c38"))
    for x in range(0, W, 78):
        h = rng.uniform(150, 280)
        b = 610 + rng.uniform(-8, 8)
        for k in range(5):
            w = 44 - k * 6
            y = b - h + k * h * 0.2
            near.poly([(x - w, y + h * 0.26), (x, y - 20), (x + w, y + h * 0.26)], col("#061428"))
            near.poly([(x - w * 0.6, y + 6), (x, y - 20), (x + w * 0.6, y + 6)], col("#a8d4f8", 230))
        near.rect(x - 5, b - 20, x + 5, b + 10, col("#061428"))
    return sky, far, near


def scene_canyon(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#3a2670"), (0.4, "#e0605a"), (0.75, "#ffb468"), (1, "#ffe0a0")]))
    sky.glow(640, 470, 520, "#ffe8a0", 190)
    sky.ell(640, 470, 90, 90, col("#fff2c0"))
    for x, y, s in ((160, 150, 36), (980, 110, 44)):
        cloud(sky, rng, x, y, s, "#ff9a88", 150)
    far = Canvas(W, H, wrap_x=True)
    for x0, w, top, cc in ((80, 240, 380, "#9a3a42"), (520, 300, 340, "#8a3040"), (980, 220, 400, "#9a3a42")):
        far.poly([(x0, 640), (x0 + 12, top + 40), (x0 + 24, top), (x0 + w - 24, top), (x0 + w - 8, top + 50), (x0 + w, 640)], col(cc))
        for k in range(1, 5):
            far.rect(x0 + 8, top + k * 46, x0 + w - 8, top + k * 46 + 5, col(mix(cc, "#ffb090", 0.35), 200))
    near = Canvas(W, H, wrap_x=True)
    for x0, w, top in ((-20, 260, 430), (420, 330, 480), (900, 360, 440)):
        near.poly([(x0, H), (x0 + 10, top + 50), (x0 + 26, top), (x0 + w - 30, top), (x0 + w - 10, top + 60), (x0 + w, H)], col("#5a1c2a"))
        for k in range(1, 6):
            near.rect(x0 + 10, top + k * 44, x0 + w - 10, top + k * 44 + 5, col("#7a2a34", 220))
    for x, s in ((330, 1.0), (840, 1.3), (1190, 0.8)):
        near.rect(x - 9 * s, 560 - 80 * s, x + 9 * s, 600, col("#3a1220"), r=9)
        near.rect(x - 26 * s, 560 - 56 * s, x - 14 * s, 560 - 30 * s, col("#3a1220"), r=6)
        near.rect(x - 26 * s, 560 - 36 * s, x - 6 * s, 560 - 28 * s, col("#3a1220"), r=4)
        near.rect(x + 14 * s, 560 - 64 * s, x + 26 * s, 560 - 40 * s, col("#3a1220"), r=6)
        near.rect(x + 6 * s, 560 - 46 * s, x + 26 * s, 560 - 38 * s, col("#3a1220"), r=4)
    return sky, far, near


def scene_factory(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#2a160c"), (0.5, "#7a4824"), (1, "#e0a458")]))
    sky.glow(640, 560, 560, "#ffd890", 150)
    for _ in range(14):
        cloud(sky, rng, rng.uniform(0, W), rng.uniform(60, 330), rng.uniform(30, 60), "#a06a40", 90)
    far = Canvas(W, H, wrap_x=True)
    for x in range(60, W, 210):
        h = rng.uniform(220, 340)
        far.rect(x - 24, 640 - h, x + 24, 640, col("#4a2c14"))
        far.rect(x - 30, 640 - h - 14, x + 30, 640 - h, col("#5e3a1c"), r=3)
        for k in range(3):
            far.ell(x + 10 + k * 22, 640 - h - 36 - k * 38, 24 + k * 10, 18 + k * 8, col("#b88a60", 130 - k * 25))
    gear(far, 340, 440, 110, 16, "#5a3a1c", rot=0.1)
    gear(far, 860, 500, 150, 20, "#4e3018", rot=0.2)
    gear(far, 1120, 380, 80, 12, "#60401e")
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 590, W + 10, H, col("#2a180a"))
    for x in (180, 560, 980):
        near.rect(x - 14, 380, x + 14, 600, col("#6a4220"))
        near.rect(x - 18, 380, x + 18, 394, col("#8a5a2c"), r=3)
        near.line([(x - 14, 420), (x - 160, 420), (x - 160, 600)], col("#6a4220"), 20)
        near.ell(x - 160, 420, 14, 14, col("#8a5a2c"))
        near.ell(x + 8, 366, 18, 14, col("#e8d8c0", 140))
        near.ell(x + 22, 340, 22, 16, col("#e8d8c0", 90))
    for x in (380, 780, 1180):
        near.rect(x - 28, 520, x + 28, 592, col("#3a2210"), r=4)
        near.rect(x - 16, 532, x + 16, 560, col("#ffb040", 220))
        near.glow(x, 546, 54, "#ff9a30", 160)
    return sky, far, near


def scene_skytemple(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#5ab4ff"), (0.5, "#cce8ff"), (1, "#fff4e0")]))
    sky.glow(300, 140, 300, "#ffffff", 230)
    for _ in range(9):
        cloud(sky, rng, rng.uniform(0, W), rng.uniform(80, 280), rng.uniform(34, 60), "#ffffff", 235)
    far = Canvas(W, H, wrap_x=True)
    for x, y, w in ((220, 330, 230), (740, 270, 280), (1100, 380, 190)):   # floating isles
        far.poly([(x - w / 2, y), (x + w / 2, y), (x + w * 0.3, y + 50), (x + w * 0.1, y + 120), (x, y + 160), (x - w * 0.12, y + 110), (x - w * 0.34, y + 46)], col("#9a8cb8"))
        far.rect(x - w / 2, y - 12, x + w / 2, y + 4, col("#7ac880"), r=5)
        for k in range(4):
            xx = x - w * 0.3 + k * w * 0.2
            far.rect(xx - 6, y - 70, xx + 6, y - 10, col("#fff8f0"))
            far.rect(xx - 10, y - 78, xx + 10, y - 68, col("#f0d060"), r=2)
        far.rect(x - w * 0.36, y - 82, x + w * 0.36, y - 74, col("#f0d060"), r=2)
        far.poly([(x - w * 0.4, y - 82), (x, y - 120), (x + w * 0.4, y - 82)], col("#fff8f0"))
        far.poly([(x - w * 0.34, y - 84), (x, y - 112), (x + w * 0.34, y - 84)], col("#f0d060"))
    near = Canvas(W, H, wrap_x=True)
    for _ in range(15):
        cloud(near, rng, rng.uniform(0, W), rng.uniform(560, 700), rng.uniform(60, 100), "#ffffff", 250)
    for x, y, s in ((120, 430, 1.0), (640, 390, 0.7), (1000, 450, 0.9)):
        near.poly([(x - 36 * s, y), (x + 36 * s, y), (x + 20 * s, y + 52 * s), (x, y + 76 * s), (x - 22 * s, y + 46 * s)], col("#a898c8"))
        near.rect(x - 36 * s, y - 8 * s, x + 36 * s, y + 3 * s, col("#7ac880"), r=3)
    return sky, far, near


def scene_ship(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#04141e"), (0.5, "#0a3a48"), (1, "#16707a")]))
    stars(sky, rng, 200, "#e8fff8", 360)
    sky.glow(300, 140, 280, "#c8fff0", 160)
    sky.ell(300, 140, 54, 54, col("#f0fff8"))
    for x, y, s in ((700, 120, 50), (1050, 220, 40)):
        cloud(sky, rng, x, y, s, "#1e5a64", 160)
    far = Canvas(W, H, wrap_x=True)
    far.rect(-10, 470, W + 10, H, col("#0c4a58"))
    for i in range(14):
        y = 474 + i * 18
        for _ in range(8):
            x = rng.uniform(0, W)
            far.line([(x, y), (x + rng.uniform(30, 80), y)], col("#4ad8c8", 70), 2)
    x = 780                       # ghost ship far away
    far.poly([(x - 150, 470), (x + 170, 470), (x + 120, 520), (x - 110, 520)], col("#082a32"))
    for mx, mh in ((x - 70, 250), (x + 20, 300), (x + 100, 220)):
        far.rect(mx - 4, 470 - mh, mx + 4, 470, col("#082a32"))
        far.poly([(mx - 50, 470 - mh + 20), (mx + 50, 470 - mh + 20), (mx + 44, 470 - mh + 120), (mx - 44, 470 - mh + 120)], col("#0e4650", 230))
    far.glow(x + 40, 490, 40, "#ffd070", 180)
    near = Canvas(W, H, wrap_x=True)
    for i in range(7):
        pts = [(xx, 600 + i * 12 + 14 * math.sin(xx / 70.0 + i * 1.3)) for xx in range(-8, W + 16, 8)]
        near.poly(pts + [(W + 16, H), (-8, H)], col(mix("#0a4048", "#020c12", i / 7.0), 255))
    for x in (160, 500, 1040):
        near.rect(x - 7, 330, x + 7, 600, col("#2a1808"))
        near.line([(x, 340), (x - 120, 600)], col("#c8b890", 200), 2)
        near.line([(x, 340), (x + 120, 600)], col("#c8b890", 200), 2)
        near.line([(x - 6, 470), (x + 6, 450)], col("#c8b890", 200), 2)
        near.rect(x - 10, 370, x + 10, 388, col("#ffc860", 240), r=4)
        near.glow(x, 380, 50, "#ffb040", 150)
    return sky, far, near


def scene_ballroom(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#1c0310"), (0.5, "#5a0c22"), (1, "#8a1830")]))
    for i in range(0, W, 128):          # curtain folds
        sky.rect(i, 0, i + 18, H, col("#3a0816", 120))
        sky.rect(i + 40, 0, i + 52, H, col("#b02a48", 80))
    far = Canvas(W, H, wrap_x=True)
    for x in range(110, W, 320):        # tall windows with a night sky
        far.rect(x - 70, 140, x + 70, 600, col("#d8a838"), r=8)
        far.rect(x - 58, 152, x + 58, 600, col("#0c1440"), r=8)
        far.ell(x, 178, 58, 58, col("#d8a838"))
        far.ell(x, 180, 52, 52, col("#0c1440"))
        far.rect(x - 58, 180, x + 58, 600, col("#0c1440"))
        for _ in range(16):
            far.ell(x + rng.uniform(-50, 50), rng.uniform(170, 420), 1.4, 1.4, col("#ffffff", 220))
        far.ell(x + 20, 230, 16, 16, col("#fff4d8"))
        far.rect(x - 2, 152, x + 2, 600, col("#d8a838"))
        far.rect(x - 58, 380, x + 58, 384, col("#d8a838"))
    for x in range(30, W, 320):
        far.rect(x - 22, 90, x + 22, 620, col("#c89a34"), r=4)
        far.rect(x - 16, 90, x - 8, 620, col("#f4d070"))
        far.rect(x - 30, 90, x + 30, 112, col("#e8c050"), r=4)
        far.rect(x - 30, 600, x + 30, 630, col("#e8c050"), r=4)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 610, W + 10, H, col("#2a0610"))
    for x in range(80, W, 260):
        near.rect(x - 4, 520, x + 4, 612, col("#d8a838"))
        near.rect(x - 16, 606, x + 16, 616, col("#d8a838"), r=3)
        for dx in (-22, 0, 22):
            near.rect(x + dx - 2, 500, x + dx + 2, 520, col("#fff0d8"))
            near.glow(x + dx, 496, 22, "#ffc860", 200)
        near.line([(x - 22, 520), (x - 22, 508)], col("#d8a838"), 3)
        near.line([(x + 22, 520), (x + 22, 508)], col("#d8a838"), 3)
        near.line([(x - 22, 520), (x + 22, 520)], col("#d8a838"), 4)
    return sky, far, near


# ================================================================= the ten worlds
GREEN = ("#2f7a3a", "#3f8f44", "#55a84a", "#ff5a6a")
WORLDS = [
    dict(name="meadow", wall=wall_soil, scene=scene_meadow, fade=(0.05, 0.12),
         cap=lambda r: cap_grass(r, "#3f8a2a", "#69b83a", "#b4ea5a", ("#ffffff", "#ffe45c", "#ff9ac4")),
         under=("#3e7a26", False), spike=("#4a3016", "#b88448", "#fff0cc", None),
         decor=[(o_bush, GREEN), (o_flowers, ("#3f8f3a", "#ffffff", "#ffe45c")), (o_crate, ("#6a4220", "#b88448")), (o_flowers, ("#3f8f3a", "#ff6a8a", "#ffe45c"))],
         hang=("vine", "#4f9c34", "#ffe45c")),
    dict(name="seaside", wall=wall_chalk, scene=scene_seaside, fade=(0.1, 0.18),
         cap=lambda r: cap_grass(r, "#3a9a62", "#5cc080", "#a8f0b0", ("#ff9ac4", "#ffffff", "#ffd0e0"), 80),
         under=("#9a9a86", True), spike=("#6a1a2e", "#ff7a7a", "#ffeee6", None),
         decor=[(o_shell, ("#fff0e0", "#e8b8a0", "#ff9ab0")), (o_rock, ("#aaa89a", "#d8d6c8")), (o_anchor, ("#3a4a5a", "#d8402c")), (o_reeds, ("#7ab870", "#a8683a"))],
         hang=("lamp", "#6a5a48", "#ffd878")),
    dict(name="lavender", wall=wall_slate, scene=scene_lavender, fade=(0.05, 0.2),
         cap=lambda r: cap_grass(r, "#3a2a6a", "#6a4aa8", "#b898f0", ("#ffd8f4", "#ffffff", "#c8a8ff"), 90),
         under=("#2a1a5a", False), spike=("#240e50", "#9a62e8", "#f4e8ff", "#a070ff"),
         decor=[(o_flowers, ("#4a3a8a", "#c8a8ff", "#fff0ff")), (o_post_lamp, ("#2a1a4a", "#ffc060")), (o_flowers, ("#4a3a8a", "#ff9ad0", "#fff0ff")), (o_rock, ("#5a4a8a", "#8a72c0"))],
         hang=("lamp", "#4a3a7a", "#ffb0e0")),
    dict(name="bamboo", wall=wall_bamboo_stone, scene=scene_bamboo, fade=(0.1, 0.15),
         cap=lambda r: cap_flat(r, "#3c6a3a", "#9adc6a", "#1e3a20", None, "pebbles"),
         under=("#22442a", False), spike=("#4a3a10", "#dcc868", "#fffbd8", None),
         decor=[(o_bamboo, ("#5aa844", "#2e6a2a")), (o_lanternstone, ("#8a8a84", "#ffd070")), (o_bamboo, ("#6ab850", "#2e6a2a")), (o_rock, ("#7a8a78", "#a8b8a0"))],
         hang=("vine", "#5ab048", "#c8f080")),
    dict(name="aurora", wall=wall_iceblock, scene=scene_aurora, fade=(0.0, 0.1),
         cap=lambda r: cap_flat(r, "#8fc8f0", "#f0fcff", "#3a6aa8", "#c8ecff", "sparkle"),
         under=("#3a78b8", True), spike=("#0a2a4a", "#34e0b8", "#e8fff8", "#34ffc8"),
         decor=[(o_pine, ("#4a3020", "#2a7a5a", "#f0fcff")), (o_rock, ("#6a9ac8", "#e8fbff")), (o_pine, ("#4a3020", "#2a6a6a", "#f0fcff")), (o_cloudpuff, ("#f0fcff",))],
         hang=("icicle", "#9adcff", "#60e0ff")),
    dict(name="canyon", wall=wall_strata, scene=scene_canyon, fade=(0.1, 0.2),
         cap=lambda r: cap_flat(r, "#c4602c", "#f4a868", "#6a2a14", None, "pebbles"),
         under=("#7a2e1a", False), spike=("#3a1208", "#b04a2a", "#ffcc98", None),
         decor=[(o_cactus, ("#3a7a3a", "#5aa05a", "#ff6a8a")), (o_rock, ("#8a3a26", "#c8683c")), (o_cactus, ("#468a42", "#68b068", "#ffd84a")), (o_rock, ("#9a4a30", "#d8784a"))],
         hang=("vine", "#a8683a", "#e8b070")),
    dict(name="factory", wall=wall_brass, scene=scene_factory, fade=(0.1, 0.25),
         cap=lambda r: cap_flat(r, "#8a5a2c", "#f0c060", "#3a2410", None, "rivets"),
         under=("#3a2410", True), spike=("#241408", "#c89030", "#fff0b0", "#ffb040"),
         decor=[(o_gear, ("#9a6a30", "#6a4220")), (o_pipe, ("#6a4a2a", "#9a6a30")), (o_barrel, ("#3a2410", "#8a5a2c")), (o_gear, ("#b07a34", "#7a5028"))],
         hang=("lamp", "#4a2e16", "#ffc060")),
    dict(name="skytemple", wall=wall_marble, scene=scene_skytemple, fade=(0.1, 0.1),
         cap=lambda r: cap_flat(r, "#f0ecf4", "#ffffff", "#a89cc8", "#e8b830", "tiles"),
         under=("#c8bedc", True), spike=("#6a5010", "#f0d060", "#ffffff", "#ffe070"),
         decor=[(o_vase, ("#e8e0f4", "#e8b830")), (o_cloudpuff, ("#ffffff",)), (o_vase, ("#f4ecd8", "#e8b830")), (o_cloudpuff, ("#f4f8ff",))],
         hang=("orb", "#c8a838", "#fff0a0")),
    dict(name="ship", wall=wall_planks, scene=scene_ship, fade=(0.1, 0.2),
         cap=lambda r: cap_flat(r, "#6a4020", "#b07a44", "#1a0e06", None, "planks"),
         under=("#2a1808", False), spike=("#0c1c26", "#7a9ab0", "#eef8ff", None),
         decor=[(o_barrel, ("#3a2410", "#7a5028")), (o_chest, ("#6a4020", "#e8b830", "#ffd84a")), (o_anchor, ("#2a3a46", "#e8b830")), (o_crate, ("#4a2e14", "#8a5a2c"))],
         hang=("lamp", "#3a2a14", "#ffc060")),
    dict(name="ballroom", wall=wall_brocade, scene=scene_ballroom, fade=(0.0, 0.1),
         cap=lambda r: cap_flat(r, "#a01c3a", "#e8b830", "#3a0814", "#f4d070", "tiles"),
         under=("#3a0814", True), spike=("#2a0610", "#e4e4f2", "#ff4a5a", None),
         decor=[(o_candle, ("#d8a838", "#ffc860")), (o_vase, ("#f4ecd8", "#d8a838")), (o_candle, ("#d8a838", "#ffd078")), (o_vase, ("#a01c3a", "#e8b830"))],
         hang=("chandelier", "#d8a838", "#ffd078")),
]


def make(world):
    spec = WORLDS[world - 1]
    rng = random.Random(7000 + world * 31)
    n = BASE + world

    def save(name, image, opaque=False):
        if opaque:
            image = image.convert("RGB")
        image.save(os.path.join(M.OUT, "%d_%s.png" % (n, name)), optimize=True)

    save("wall", spec["wall"](rng).convert("RGBA"), True)
    save("cap", spec["cap"](rng))
    save("under", under_trim(rng, *spec["under"]))
    up = spike_art(*spec["spike"])
    save("spike_u", up)
    save("spike_d", up.transpose(Image.FLIP_TOP_BOTTOM))
    save("spike_l", up.transpose(Image.ROTATE_90))
    save("spike_r", up.transpose(Image.ROTATE_270))
    sky, far, near = spec["scene"](rng)
    still = sky.done().convert("RGBA")
    save("sky", still, True)
    for name, layer, amount in (("far", far, spec["fade"][0]), ("near", near, spec["fade"][1])):
        save(name, M.fade(layer.done(), still, amount))
    save("decor", decor_art(rng, spec["decor"]))
    save("hang", hang_art(rng, *spec["hang"]))


if __name__ == "__main__":
    os.makedirs(M.OUT, exist_ok=True)
    for w in [int(a) for a in sys.argv[1:]] or range(1, 11):
        make(w)
        print("world", w, "->", BASE + w)
