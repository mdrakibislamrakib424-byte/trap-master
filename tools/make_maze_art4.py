#!/usr/bin/env python3
"""Art of the maze levels 41-60 (twenty hell worlds, art numbers 41-60).
Uses the helpers of make_maze_art.py / make_maze_art2.py. More layers, glow, haze and embers than the
older worlds. usage: python3 tools/make_maze_art4.py [world 1-20 ...]
Writes assets/art/maze/<41-60>_<part>.png"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image

import make_maze_art as M
import make_maze_art2 as A
from make_maze_art import Canvas, W, H, SS, col, mix, gradient, stars, cloud, stones, bricks, crack, noise, paste_over
from make_maze_art2 import hills, gear

A.BASE = 40


# ---------------------------------------------------------------- shared helpers
def haze(c, y0, y1, color, a0, a1):
    """A soft band of mist from alpha a0 (at y0) to a1 (at y1)."""
    h = max(1, int((y1 - y0) * SS))
    w = c.im.size[0]
    ramp = np.linspace(a0, a1, h)[:, None] * np.ones((1, w))
    arr = np.zeros((h, w, 4), np.uint8)
    arr[..., :3] = M.rgb(color)
    arr[..., 3] = np.clip(ramp * 255, 0, 255).astype(np.uint8)
    paste_over(c.im, Image.fromarray(arr, "RGBA"), 0, int(y0 * SS))


def embers(c, rng, n, y0, y1, colors=("#ffb040", "#ff7a2a", "#ffd870"), rmax=3.0):
    for _ in range(n):
        x, y = rng.uniform(0, W), rng.uniform(y0, y1)
        r = rng.uniform(0.9, rmax)
        k = rng.choice(colors)
        c.glow(x, y, r * 5, k, 130)
        c.ell(x, y, r, r, col(mix(k, "#ffffff", 0.4)))


def sky(stops, glows=(), star_n=0, rng=None, star_y=380):
    s = Canvas(W, H)
    s.paste(gradient(W * SS, H * SS, stops))
    for x, y, r, k, a in glows:
        s.glow(x, y, r, k, a)
    if star_n:
        stars(s, rng, star_n, "#ffffff", star_y)
    return s


def ridge_layer(c, rng, base, amp, k, color, jag=0.0, rim=None):
    pts = M.ridge(rng, base, amp, k, jag)
    c.poly(pts, col(color))
    if rim:
        c.line(pts[:-2], col(rim, 200), 2)


def volcano(c, x, base, half, height, body, crater="#ff5a1a", lava_a=230):
    c.poly([(x - half, base), (x - half * 0.3, base - height), (x - half * 0.12, base - height * 0.96),
            (x + half * 0.12, base - height * 0.98), (x + half * 0.3, base - height), (x + half, base)], col(body))
    c.poly([(x - half * 0.3, base - height), (x + half * 0.3, base - height), (x + half * 0.12, base - height * 0.9),
            (x - half * 0.12, base - height * 0.9)], col(mix(body, "#000000", 0.3)))
    c.glow(x, base - height, half * 0.6, crater, 190)
    left, right = [], []
    for k in range(9):
        t = k / 8.0
        cx = x + math.sin(t * 5.0) * half * 0.07 * (0.4 + t)
        wd = half * (0.045 + 0.05 * t)
        yy = base - height * (0.96 - 0.78 * t)
        left.append((cx - wd, yy))
        right.append((cx + wd, yy))
        if k % 2 == 0:
            c.glow(cx, yy, half * 0.2, crater, 70)
    c.poly(left + right[::-1], col(crater, lava_a))
    c.line([((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(left, right)], col("#ffe08a", 210), max(2.0, half * 0.018))


def smoke(c, rng, x, y, n, rise, color, a):
    for i in range(n):
        r = 22 + i * 9
        c.ell(x + math.sin(i * 0.9) * 26, y - i * rise, r, r * 0.8, col(color, max(16, a - i * 9)))


def steam(c, rng, x, base, height, color, a=60, blobs=24):
    """A soft rising column of steam: many overlapping, drifting puffs that fade with height."""
    for i in range(blobs):
        t = i / (blobs - 1)
        r = 16 + t * 46 + rng.uniform(-4, 6)
        px = x + math.sin(t * 5.0 + x * 0.01) * (10 + t * 26) + rng.uniform(-8, 8)
        c.ell(px, base - t * height, r, r * 0.78, col(color, int(a * 0.62 * (1.0 - t * 0.85))))


def flame(c, x, b, h, w, outer="#ff5a1a", mid="#ffa030", inner="#fff0a0"):
    c.glow(x, b - h * 0.45, h * 0.9, outer, 150)
    c.poly([(x - w, b), (x - w * 0.9, b - h * 0.5), (x - w * 0.2, b - h * 0.62), (x, b - h), (x + w * 0.3, b - h * 0.6),
            (x + w * 0.95, b - h * 0.45), (x + w, b)], col(outer))
    c.poly([(x - w * 0.6, b), (x - w * 0.4, b - h * 0.45), (x, b - h * 0.78), (x + w * 0.45, b - h * 0.42), (x + w * 0.6, b)], col(mid))
    c.poly([(x - w * 0.28, b), (x - w * 0.1, b - h * 0.38), (x + w * 0.05, b - h * 0.5), (x + w * 0.28, b)], col(inner))


def lava_pool(c, rng, y, thick, color="#ff6a14", hot="#ffd23f", glow="#ff7a1a"):
    c.rect(-10, y, W + 10, y + thick, col(mix(color, "#000000", 0.35)))
    c.glow(W / 2, y + 4, 520, glow, 90)
    for _ in range(36):
        x = rng.uniform(0, W)
        c.ell(x, y + rng.uniform(2, thick - 2), rng.uniform(26, 90), rng.uniform(2.5, 5.5), col(color, 200))
    for _ in range(28):
        x = rng.uniform(0, W)
        c.ell(x, y + rng.uniform(2, thick - 2), rng.uniform(10, 40), 1.8, col(hot, 235))


def pillar(c, x, top, base, w, color, lit="#ffffff", cap=True):
    c.rect(x - w / 2, top, x + w / 2, base, col(color))
    c.rect(x - w / 2, top, x - w / 2 + w * 0.22, base, col(mix(color, lit, 0.16)))
    c.rect(x + w / 2 - w * 0.2, top, x + w / 2, base, col(mix(color, "#000000", 0.35)))
    if cap:
        c.rect(x - w * 0.7, top - 14, x + w * 0.7, top + 6, col(mix(color, "#000000", 0.12)), r=3)
        c.rect(x - w * 0.7, base - 6, x + w * 0.7, base + 8, col(mix(color, "#000000", 0.12)), r=3)


def arch_window(c, x, y, w, h, frame, lit):
    c.glow(x, y + h * 0.4, w * 1.1, lit, 130)
    pts = [(x - w / 2, y + h)] + [(x + math.cos(math.pi + a * math.pi / 10) * w / 2, y + w / 2 - math.sin(a * math.pi / 10) * w / 2)
                                   for a in range(11)] + [(x + w / 2, y + h)]
    c.poly(pts, col(frame))
    inner = [(x - w / 2 + 6, y + h)] + [(x + math.cos(math.pi + a * math.pi / 10) * (w / 2 - 6), y + w / 2 - math.sin(a * math.pi / 10) * (w / 2 - 6))
                                          for a in range(11)] + [(x + w / 2 - 6, y + h)]
    c.poly(inner, col(lit, 235))
    c.line([(x, y + 4), (x, y + h)], col(frame), 3)
    c.line([(x - w / 2 + 6, y + h * 0.55), (x + w / 2 - 6, y + h * 0.55)], col(frame), 3)


def dead_tree(c, rng, x, base, h, color, glow=None):
    c.rect(x - 7, base - h, x + 7, base, col(color))
    for k in range(5):
        y = base - h * (0.35 + k * 0.13)
        d = rng.choice((-1, 1))
        L = rng.uniform(40, 95) * (1.1 - k * 0.12)
        pts = [(x, y), (x + d * L * 0.5, y - L * 0.4), (x + d * L, y - L * 0.55)]
        c.line(pts, col(color), 5 - k * 0.6)
        if glow and rng.random() < 0.6:
            c.glow(x + d * L, y - L * 0.55, 16, glow, 150)


def crystal(c, x, b, h, w, base, light):
    c.poly([(x - w, b), (x - w * 0.8, b - h * 0.62), (x, b - h), (x + w * 0.75, b - h * 0.6), (x + w, b)], col(base))
    c.poly([(x, b - h), (x + w * 0.75, b - h * 0.6), (x + w, b), (x + w * 0.1, b)], col(mix(base, "#000000", 0.3)))
    c.poly([(x - w * 0.8, b - h * 0.62), (x, b - h), (x - w * 0.1, b - h * 0.45)], col(light, 200))


def house(c, x, b, w, h, wall, roof, lit=True):
    c.rect(x - w / 2, b - h, x + w / 2, b, col(wall))
    c.poly([(x - w * 0.62, b - h), (x, b - h - w * 0.5), (x + w * 0.62, b - h)], col(roof))
    if lit:
        for dx in (-w * 0.22, w * 0.22):
            c.glow(x + dx, b - h * 0.55, 26, "#ff8a2a", 190)
            c.rect(x + dx - 6, b - h * 0.55 - 9, x + dx + 6, b - h * 0.55 + 9, col("#ffd070"))


# ---------------------------------------------------------------- walls (384x384, repeat)
def lit_cracks(c, rng, n, color, hot, width=3.0):
    for _ in range(n):
        x, y = rng.uniform(10, 374), rng.uniform(10, 374)
        a = rng.uniform(0, 6.28)
        pts = [(x, y)]
        for _ in range(rng.randint(4, 7)):
            a += rng.uniform(-0.8, 0.8)
            x, y = x + math.cos(a) * rng.uniform(14, 24), y + math.sin(a) * rng.uniform(14, 24)
            pts.append((x, y))
        c.line(pts, col(color, 220), width + 2.5)
        c.line(pts, col(hot), width)


def stone_canvas(rng, colors, mortar, n=5, gap=7, bevel=24, facet=True):
    im, _ = stones(rng, colors, mortar, n=n, gap=gap, bevel=bevel, facet=facet)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    return c


def wall_basalt(rng):
    c = stone_canvas(rng, ["#2c2220", "#342826", "#261c1a", "#3c2e2a"], "#0c0605", n=5, gap=8)
    lit_cracks(c, rng, 8, "#ff4a10", "#ffd060")
    return c.done()


def wall_obsidian(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#08060e"))
    for j in range(6):
        for i in range(6):
            x0, y0 = i * 64 + (j % 2) * 32 - 32, j * 64
            for k in (0, 1):
                x = x0 + k * 64
                base = rng.choice(("#15101f", "#1a1328", "#120c1a", "#1e1630"))
                c.rect(x + 3, y0 + 3, x + 61, y0 + 61, col(mix(base, "#000000", 0.3)), r=5)
                c.rect(x + 3, y0 + 3, x + 59, y0 + 58, col(base), r=5)
                c.poly([(x + 6, y0 + 6), (x + 40, y0 + 6), (x + 6, y0 + 40)], col("#8a5aff", 34))
                c.line([(x + 8, y0 + 56), (x + 56, y0 + 8)], col("#c8a0ff", 40), 2)
                c.line([(x + 4, y0 + 4), (x + 58, y0 + 4)], col("#b080ff", 120), 1.6)
    for _ in range(10):
        c.glow(rng.uniform(0, 384), rng.uniform(0, 384), 22, "#9a50ff", 80)
    return c.done()


def wall_bark(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#150c08"))
    for i in range(12):
        x = i * 32 + rng.uniform(-3, 3)
        base = rng.choice(("#2a1a12", "#32201a", "#241610", "#3a261c"))
        c.rect(x, -10, x + 30, 394, col(base))
        c.rect(x, -10, x + 5, 394, col(mix(base, "#ffffff", 0.1)))
        c.rect(x + 26, -10, x + 30, 394, col(mix(base, "#000000", 0.4)))
    for _ in range(26):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.line([(x, y), (x + rng.uniform(-5, 5), y + rng.uniform(22, 60))], col("#080403"), 2.5)
    for _ in range(20):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.glow(x, y, 20, "#ff5a1a", 130)
        c.ell(x, y, 3.4, 5, col("#ffb040"))
    return c.done()


def wall_sulfur(rng):
    c = stone_canvas(rng, ["#8a8420", "#9a9428", "#7a741a", "#aaa430"], "#3a3608", n=5, gap=6)
    for _ in range(30):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.glow(x, y, 16, "#f4f070", 110)
        for k in range(5):
            a = k * 1.2 + rng.uniform(-0.3, 0.3)
            c.line([(x, y), (x + math.cos(a) * 10, y + math.sin(a) * 10)], col("#fffbb0", 190), 1.6)
    for _ in range(14):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(5, 11), rng.uniform(3, 6), col("#4a5a10", 150))
    return c.done()


def wall_iron(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#14100e"))
    for j in range(4):
        for i in range(4):
            x0, y0 = i * 96, j * 96
            base = rng.choice(("#3a3430", "#443c36", "#36302c", "#4a423c"))
            c.rect(x0 + 3, y0 + 3, x0 + 93, y0 + 93, col(mix(base, "#000000", 0.4)), r=4)
            c.rect(x0 + 3, y0 + 3, x0 + 90, y0 + 90, col(base), r=4)
            c.rect(x0 + 5, y0 + 5, x0 + 90, y0 + 10, col(mix(base, "#ffffff", 0.2)), r=2)
            for (dx, dy) in ((12, 12), (84, 12), (12, 84), (84, 84)):
                c.ell(x0 + dx, y0 + dy, 5, 5, col("#1a1410"))
                c.ell(x0 + dx - 1, y0 + dy - 1, 3.4, 3.4, col("#7a6a5c"))
            if rng.random() < 0.55:
                hx = x0 + rng.uniform(20, 76)
                c.glow(hx, y0 + 76, 34, "#ff5a10", 150)
                c.rect(hx - 22, y0 + 72, hx + 22, y0 + 82, col("#ff8a2a", 230), r=4)
                c.rect(hx - 14, y0 + 74, hx + 14, y0 + 79, col("#ffe08a"), r=2)
    return c.done()


def wall_gothic(rng):
    c = stone_canvas(rng, ["#241a26", "#2c2030", "#1e1620", "#322438"], "#08040a", n=4, gap=8, bevel=28)
    for x in (96, 288):
        c.rect(x - 7, 0, x + 7, 384, col("#0c0710"))
        c.rect(x - 7, 0, x - 3, 384, col("#5a3a64", 160))
    for j in range(4):
        for x in (48, 192, 336):
            c.glow(x, j * 96 + 50, 22, "#ff3a2a", 110)
            c.poly([(x - 9, j * 96 + 68), (x - 9, j * 96 + 40), (x, j * 96 + 26), (x + 9, j * 96 + 40), (x + 9, j * 96 + 68)], col("#ff5a3a", 210))
    return c.done()


def wall_ash(rng):
    c = stone_canvas(rng, ["#5a5658", "#645e60", "#4c484a", "#6c6668"], "#1c1a1c", n=6, gap=6)
    for _ in range(90):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(1.5, 4), rng.uniform(1, 2.5), col("#d8d0d0", 90))
    for _ in range(9):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.glow(x, y, 14, "#ff6a2a", 90)
        c.ell(x, y, 2.4, 2.4, col("#ffc060"))
    return c.done()


def wall_burnt_brick(rng):
    c = bricks(rng, ["#5a2a22", "#4a221c", "#683028", "#3a1a16"], "#120806", 96, 48, gap=5, radius=3)
    for _ in range(24):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(12, 30), rng.uniform(8, 18), col("#0a0605", 70))
    for _ in range(8):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.glow(x, y, 20, "#ff5a1a", 100)
        crack(c, rng, x, y, col("#ffa040"), 2.4)
    return c.done()


def wall_coal(rng):
    im, _ = stones(rng, ["#1a1a1e", "#222228", "#16161a", "#2a2a32"], "#050507", n=7, gap=5, bevel=18, facet=True)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(50):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.poly([(x, y - 4), (x + 4, y), (x, y + 4), (x - 4, y)], col("#a8b0c8", 200))
    for _ in range(5):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.glow(x, y, 18, "#ff7a2a", 110)
    return c.done()


def wall_gold(rng):
    c = bricks(rng, ["#e8b838", "#f0c448", "#d8a828", "#f8d058"], "#7a5410", 96, 48, gap=5, radius=5)
    for _ in range(30):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.glow(x, y, 12, "#fff0a0", 130)
        c.ell(x, y, 1.8, 1.8, col("#ffffff"))
    for j in range(8):
        c.line([(0, j * 48 + 3), (384, j * 48 + 3)], col("#fff0b0", 90), 1.5)
    return c.done()


def wall_bone(rng):
    c = stone_canvas(rng, ["#d8ceb0", "#cfc4a4", "#e2dabe", "#c4b896"], "#5a4a30", n=5, gap=6, bevel=22)
    for _ in range(5):
        x, y = rng.uniform(40, 344), rng.uniform(40, 344)
        a = rng.uniform(0, 3.14)
        dx, dy = math.cos(a) * 30, math.sin(a) * 30
        c.line([(x - dx, y - dy), (x + dx, y + dy)], col("#8a7a58", 170), 8)
        for s in (-1, 1):
            c.ell(x + s * dx, y + s * dy, 8, 8, col("#8a7a58", 170))
    for _ in range(30):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(1.5, 3.5), 1.4, col("#6a5a3a", 120))
    return c.done()


def wall_sandstone(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#5a1c10"))
    for j in range(4):
        for i in range(4):
            x0, y0 = i * 96, j * 96
            base = rng.choice(("#b8442a", "#c24e30", "#a83c24", "#cc5836"))
            c.rect(x0 + 2, y0 + 2, x0 + 94, y0 + 94, col(mix(base, "#000000", 0.35)), r=3)
            c.rect(x0 + 2, y0 + 2, x0 + 92, y0 + 91, col(base), r=3)
            c.rect(x0 + 4, y0 + 4, x0 + 90, y0 + 8, col(mix(base, "#ffffff", 0.22)), r=2)
            gx, gy = x0 + 48, y0 + 48
            c.line([(gx - 24, gy), (gx - 24, gy - 14), (gx, gy - 14), (gx, gy + 14), (gx + 24, gy + 14), (gx + 24, gy)], col("#f2a040", 220), 3)
            c.glow(gx, gy, 28, "#ff8a2a", 70)
    return c.done()


def wall_strata(rng):
    c = Canvas(384, 384, True, True)
    cols = ["#7a2a1c", "#9a3a22", "#b24a2a", "#8a321e", "#c25a32", "#6a2418"]
    y = 0
    while y < 384:
        h = rng.randint(26, 54)
        base = rng.choice(cols)
        c.rect(-10, y, 394, y + h, col(base))
        c.rect(-10, y, 394, y + 4, col(mix(base, "#ffffff", 0.18)))
        c.rect(-10, y + h - 5, 394, y + h, col(mix(base, "#000000", 0.4)))
        for _ in range(8):
            c.ell(rng.uniform(0, 384), y + rng.uniform(5, h - 5), rng.uniform(8, 28), 1.6, col(mix(base, "#000000", 0.3), 150))
        y += h
    for _ in range(6):
        x = rng.uniform(0, 384)
        c.line([(x, -10), (x + rng.uniform(-14, 14), 120), (x + rng.uniform(-22, 22), 260), (x, 394)], col("#1a0806", 190), 3)
    return c.done()


def wall_ruby(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#2a0610"))
    for _ in range(26):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        s = rng.uniform(26, 60)
        base = rng.choice(("#b8183a", "#d82a4a", "#9a1230", "#e84060"))
        pts = [(x + math.cos(a * 1.0472) * s * rng.uniform(0.6, 1.0), y + math.sin(a * 1.0472) * s * rng.uniform(0.6, 1.0)) for a in range(6)]
        c.poly(pts, col(mix(base, "#000000", 0.3)))
        c.poly([(x, y)] + pts[:3], col(base))
        c.poly([(x, y)] + pts[2:5], col(mix(base, "#ffffff", 0.25), 220))
        c.glow(x, y, s * 0.9, "#ff2a5a", 60)
    for _ in range(40):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), 1.8, 1.8, col("#ffd0d8", 220))
    return c.done()


def wall_scorched(rng):
    c = stone_canvas(rng, ["#3a2c24", "#44342a", "#30241c", "#4c3a30"], "#0e0806", n=5, gap=7)
    for _ in range(40):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(8, 26), rng.uniform(5, 12), col("#050303", 80))
    for _ in range(10):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.line([(x, y), (x + rng.uniform(-6, 6), y + rng.uniform(-30, -12))], col("#6a4a30"), 3)
        c.poly([(x, y - 34), (x + 14, y - 28), (x, y - 20)], col("#9a2a22"))
    return c.done()


def wall_redbooks(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#1a0608"))
    palette = ["#8a1a22", "#a82a2a", "#6a1018", "#c8402a", "#4a1018", "#d8a030", "#7a2a3a"]
    for j in range(4):
        y0 = j * 96
        x = 2
        while x < 380:
            w = rng.choice((10, 12, 14, 18, 22))
            h = rng.uniform(58, 82)
            base = rng.choice(palette)
            c.rect(x, y0 + 88 - h, x + w, y0 + 88, col(mix(base, "#000000", 0.3)), r=2)
            c.rect(x + 1, y0 + 88 - h, x + w - 2, y0 + 87, col(base), r=2)
            c.rect(x + 2, y0 + 88 - h + 8, x + w - 3, y0 + 88 - h + 11, col("#f0d070", 200))
            if rng.random() < 0.18:
                c.glow(x + w / 2, y0 + 88 - h + 3, 14, "#ff6a2a", 150)
            x += w + 1
        c.rect(-8, y0 + 88, 392, y0 + 96, col("#3a0e10"))
        c.rect(-8, y0 + 88, 392, y0 + 91, col("#7a2a22"))
    return c.done()


def wall_teal_basalt(rng):
    c = stone_canvas(rng, ["#0e2a2e", "#123238", "#0a2226", "#16383e"], "#030c0e", n=6, gap=6)
    for _ in range(9):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        pts = [(x, y)]
        a = rng.uniform(0, 6.28)
        for _ in range(5):
            a += rng.uniform(-0.8, 0.8)
            x, y = x + math.cos(a) * 20, y + math.sin(a) * 20
            pts.append((x, y))
        c.line(pts, col("#ff6a1a", 160), 5)
        c.line(pts, col("#ffc860"), 2)
    return c.done()


def wall_copper(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#1c0e08"))
    for j in range(8):
        for i in range(4):
            x0, y0 = i * 96 + (j % 2) * 48 - 48, j * 48
            for k in (0, 1):
                x = x0 + k * 96
                base = rng.choice(("#b0643a", "#c0723e", "#a05a32", "#c87a46"))
                if rng.random() < 0.3:
                    base = mix(base, "#3a9a7a", 0.4)       # verdigris
                c.rect(x + 2, y0 + 2, x + 94, y0 + 46, col(mix(base, "#000000", 0.4)), r=3)
                c.rect(x + 2, y0 + 2, x + 92, y0 + 43, col(base), r=3)
                c.rect(x + 4, y0 + 4, x + 90, y0 + 8, col(mix(base, "#ffffff", 0.3)), r=2)
                for dx in (10, 86):
                    c.ell(x + dx, y0 + 24, 3.6, 3.6, col("#4a2a18"))
                    c.ell(x + dx - 0.8, y0 + 23, 2, 2, col("#e8b080"))
    return c.done()


def wall_cliff(rng):
    c = Canvas(384, 384, True, True)
    cols = ["#d8642a", "#e8783a", "#c8522a", "#f08a4a", "#b84422"]
    y = 0
    while y < 384:
        h = rng.randint(20, 44)
        base = rng.choice(cols)
        c.rect(-10, y, 394, y + h, col(base))
        c.rect(-10, y, 394, y + 3, col(mix(base, "#fff0c0", 0.35)))
        c.rect(-10, y + h - 4, 394, y + h, col(mix(base, "#3a0e08", 0.5)))
        for _ in range(7):
            c.ell(rng.uniform(0, 384), y + rng.uniform(4, h - 4), rng.uniform(10, 34), 1.8, col(mix(base, "#3a0e08", 0.4), 130))
        y += h
    for _ in range(40):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(1.5, 3), 1.2, col("#fff0c0", 160))
    return c.done()


def wall_demon(rng):
    c = stone_canvas(rng, ["#1c0e14", "#241018", "#160a10", "#2c1420"], "#050204", n=4, gap=8, bevel=26)
    for j in range(2):
        for i in range(2):
            x, y = i * 192 + 96, j * 192 + 96
            c.glow(x, y, 56, "#ff2a3a", 120)
            c.line([(x - 26, y - 14), (x - 8, y - 22), (x, y - 8)], col("#ff3a3a"), 4)
            c.line([(x + 26, y - 14), (x + 8, y - 22), (x, y - 8)], col("#ff3a3a"), 4)
            c.poly([(x - 20, y + 10), (x - 8, y + 24), (x, y + 12), (x + 8, y + 24), (x + 20, y + 10)], col("#ff3a3a", 230))
            c.ell(x - 14, y - 2, 4, 4, col("#ffe0a0"))
            c.ell(x + 14, y - 2, 4, 4, col("#ffe0a0"))
    lit_cracks(c, rng, 4, "#ff2a10", "#ff9a60", 2.4)
    return c.done()


# ---------------------------------------------------------------- scenes
def scene_magmagate(rng):
    s = sky([(0, "#1a0508"), (0.45, "#7a1a0e"), (0.8, "#e8561a"), (1, "#ffb040")], [(900, 330, 520, "#ff7a2a", 130)], 80, rng, 220)
    far = Canvas(W, H, wrap_x=True)
    ridge_layer(far, rng, 470, 130, 3, "#3a1410", 5, "#ff7a2a")
    volcano(far, 300, 500, 340, 330, "#2e100c")
    volcano(far, 960, 500, 280, 250, "#38140e")
    smoke(far, rng, 300, 190, 7, 26, "#3a1c1a", 150)
    haze(far, 380, 560, "#ff6a20", 0.0, 0.32)
    near = Canvas(W, H, wrap_x=True)
    ridge_layer(near, rng, 620, 70, 4, "#1c0a08", 8, "#ff5a1a")
    for x in (150, 540, 880, 1150):
        near.poly([(x - 40, 640), (x - 18, 560), (x - 6, 580), (x + 6, 540), (x + 24, 590), (x + 46, 640)], col("#120606"))
    lava_pool(near, rng, 640, 80)
    embers(near, rng, 50, 120, 640)
    return s, far, near


def scene_obsidian(rng):
    s = sky([(0, "#050310"), (0.6, "#160a30"), (1, "#32144a")], [(640, 260, 560, "#7a3aff", 90)], 140, rng, 300)
    far = Canvas(W, H, wrap_x=True)
    for x in range(0, W, 160):
        pillar(far, x + 80, 60, 600, 56, "#1c1230", "#8a6aff")
        far.poly([(x + 52, 60), (x + 108, 60), (x + 80, 30)], col("#1c1230"))
    haze(far, 360, 620, "#6a2aff", 0.0, 0.3)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 610, W + 10, H, col("#0a0614"))
    for x in (110, 470, 830, 1180):
        near.rect(x - 4, 520, x + 4, 612, col("#2a1e40"))
        near.poly([(x - 22, 520), (x + 22, 520), (x + 14, 496), (x - 14, 496)], col("#38285a"))
        flame(near, x, 498, 62, 15, "#a040ff", "#d890ff", "#ffffff")
    embers(near, rng, 40, 80, 620, ("#c890ff", "#8a5aff", "#ffffff"), 2.4)
    return s, far, near


def scene_emberforest(rng):
    s = sky([(0, "#10060a"), (0.5, "#5a1810"), (1, "#c8481a")], [(700, 560, 520, "#ff8a2a", 130)], 60, rng, 200)
    far = Canvas(W, H, wrap_x=True)
    for x in range(60, W, 130):
        dead_tree(far, rng, x + rng.uniform(-20, 20), 600, rng.uniform(220, 330), "#1c0a08")
    haze(far, 300, 620, "#ff6a20", 0.0, 0.34)
    near = Canvas(W, H, wrap_x=True)
    for x in range(30, W, 210):
        dead_tree(near, rng, x + rng.uniform(-30, 30), 640, rng.uniform(250, 400), "#0c0404", "#ff7a2a")
    ridge_layer(near, rng, 650, 36, 6, "#0a0404", 6)
    for x in range(40, W, 140):
        near.glow(x, 650, 36, "#ff5a1a", 150)
    embers(near, rng, 70, 100, 660)
    return s, far, near


def scene_sulfur(rng):
    s = sky([(0, "#2a2a08"), (0.5, "#8a8a1c"), (1, "#e8e070")], [(640, 150, 540, "#fffbb0", 150)])
    far = Canvas(W, H, wrap_x=True)
    ridge_layer(far, rng, 470, 120, 4, "#6a6a14", 6, "#f4f070")
    for x in (180, 560, 940):
        far.poly([(x - 60, 500), (x - 14, 330), (x + 14, 330), (x + 60, 500)], col("#7a7418"))
        far.glow(x, 330, 80, "#fffb90", 120)
    haze(far, 300, 560, "#f4f070", 0.0, 0.4)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 620, W + 10, H, col("#3a3a0c"))
    for x in (160, 520, 880, 1180):                                    # steaming pools
        near.ell(x, 640, 120, 22, col("#2a4a1a"))
        near.ell(x, 636, 100, 16, col("#c8e04a"))
        near.glow(x, 630, 90, "#f4ff70", 150)
        steam(near, rng, x, 624, 300, "#fffbd0", 70)
    return s, far, near


def scene_forge(rng):
    s = sky([(0, "#0c0806"), (0.55, "#2a1410"), (1, "#5a2a14")], [(640, 600, 600, "#ff7a1a", 120)])
    far = Canvas(W, H, wrap_x=True)
    far.rect(-10, 90, W + 10, 140, col("#14100e"))
    for x in range(0, W, 220):
        far.rect(x + 100, 140, x + 112, 420, col("#2a2220"))
        gear(far, x + 40, 250, 70, 12, "#34302c")
        gear(far, x + 170, 330, 44, 9, "#3e3834", rot=0.3)
    for x in range(110, W, 330):
        far.line([(x, 140), (x, 380)], col("#3a3430"), 5)
        for k in range(8):
            far.ell(x, 160 + k * 28, 6, 11, col("#4a423c"))
    haze(far, 300, 600, "#ff6a1a", 0.0, 0.3)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 610, W + 10, H, col("#120c0a"))
    for x in (220, 760, 1120):                                          # anvils and furnace glow
        near.glow(x, 600, 120, "#ff6a10", 160)
        near.poly([(x - 56, 560), (x + 56, 560), (x + 40, 584), (x + 20, 590), (x + 20, 610), (x + 46, 610), (x + 46, 620),
                   (x - 46, 620), (x - 46, 610), (x - 20, 610), (x - 20, 590), (x - 40, 584)], col("#2a2624"))
        near.rect(x - 56, 556, x + 56, 566, col("#4a4440"))
    near.poly([(430, 620), (430, 470), (480, 440), (580, 440), (630, 470), (630, 620)], col("#1c1614"))
    near.glow(530, 560, 110, "#ff7a1a", 200)
    near.rect(480, 520, 580, 600, col("#ff8a2a"), r=8)
    near.rect(490, 530, 570, 590, col("#ffe08a"), r=6)
    embers(near, rng, 60, 200, 620)
    return s, far, near


def scene_cathedral(rng):
    s = sky([(0, "#080208"), (0.6, "#2a0a1a"), (1, "#5a1424")], [(640, 360, 600, "#ff3a2a", 90)], 70, rng, 240)
    far = Canvas(W, H, wrap_x=True)
    for x in range(0, W, 213):
        pillar(far, x + 20, 100, 620, 50, "#1c0e1a", "#ff6a5a")
        arch_window(far, x + 130, 190, 84, 260, "#14080f", "#ff4a3a")
    far.rect(-10, 70, W + 10, 108, col("#120810"))
    haze(far, 380, 640, "#ff3a2a", 0.0, 0.26)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 616, W + 10, H, col("#0c0408"))
    for x in (160, 640, 1100):
        near.rect(x - 3, 540, x + 3, 620, col("#2a1a28"))
        near.ell(x, 534, 22, 8, col("#3a2438"))
        flame(near, x, 530, 54, 13)
        near.glow(x, 520, 100, "#ff5a2a", 120)
    embers(near, rng, 40, 120, 620)
    return s, far, near


def scene_ashdunes(rng):
    s = sky([(0, "#2a2426"), (0.6, "#6a5a58"), (1, "#a8847a")], [(880, 210, 300, "#ffa070", 130)])
    s.ell(880, 210, 70, 70, col("#e8c0a0", 230))
    s.ell(880, 210, 46, 46, col("#ffe8d0", 230))
    far = Canvas(W, H, wrap_x=True)
    ridge_layer(far, rng, 500, 90, 3, "#5a4e4c", 0)
    ridge_layer(far, rng, 560, 70, 4, "#463c3c", 0)
    for x in (260, 760, 1110):
        far.poly([(x - 14, 560), (x - 6, 400), (x + 6, 400), (x + 14, 560)], col("#2a2222"))     # dead pillars
        far.poly([(x - 30, 400), (x, 372), (x + 30, 400)], col("#2a2222"))
    haze(far, 380, 600, "#a8847a", 0.0, 0.45)
    near = Canvas(W, H, wrap_x=True)
    ridge_layer(near, rng, 630, 64, 5, "#2a2020", 0)
    ridge_layer(near, rng, 676, 44, 7, "#1a1414", 0)
    for _ in range(110):                                                    # falling ash
        x, y = rng.uniform(0, W), rng.uniform(60, 680)
        near.ell(x, y, rng.uniform(1.4, 3.2), rng.uniform(0.9, 1.8), col("#e8dcd8", rng.randint(80, 190)))
    embers(near, rng, 22, 300, 680, rmax=2.4)
    return s, far, near


def scene_burningtown(rng):
    s = sky([(0, "#0a0408"), (0.55, "#3a1018"), (1, "#c8481a")], [(640, 640, 640, "#ff7a2a", 150)], 70, rng, 220)
    far = Canvas(W, H, wrap_x=True)
    for x in range(40, W, 118):
        h = rng.uniform(80, 170)
        far.rect(x - 38, 590 - h, x + 38, 600, col("#1a0c10"))
        far.poly([(x - 46, 590 - h), (x, 560 - h - rng.uniform(20, 50)), (x + 46, 590 - h)], col("#14080c"))
        if rng.random() < 0.6:
            far.glow(x, 590 - h * 0.55, 30, "#ff8a2a", 190)
            far.rect(x - 7, 590 - h * 0.55 - 10, x + 7, 590 - h * 0.55 + 10, col("#ffc060"))
        if rng.random() < 0.4:
            flame(far, x + rng.uniform(-20, 20), 590 - h, rng.uniform(50, 90), 16)
    haze(far, 380, 620, "#ff6a20", 0.0, 0.34)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 620, W + 10, H, col("#0c0608"))
    for x in (200, 700, 1100):
        near.rect(x - 60, 520, x + 60, 620, col("#1c0e10"))
        near.poly([(x - 70, 520), (x, 460), (x + 70, 520)], col("#120a0c"))
        flame(near, x - 20, 520, 100, 26)
        flame(near, x + 30, 540, 70, 18)
    smoke(near, rng, 700, 430, 8, 34, "#2a1a1c", 130)
    embers(near, rng, 60, 80, 640)
    return s, far, near


def scene_coalmine(rng):
    s = sky([(0, "#06060a"), (1, "#16161e")], [(640, 400, 520, "#ff9a3a", 60)])
    far = Canvas(W, H, wrap_x=True)
    for x in range(0, W, 256):                                              # timber supports and rails
        far.rect(x + 20, 70, x + 40, 620, col("#2a1c12"))
        far.rect(x + 216, 70, x + 236, 620, col("#2a1c12"))
        far.rect(x + 8, 70, x + 248, 100, col("#3a2616"))
        far.line([(x + 40, 100), (x + 90, 70)], col("#3a2616"), 6)
        far.line([(x + 216, 100), (x + 166, 70)], col("#3a2616"), 6)
        far.glow(x + 128, 130, 90, "#ffb050", 150)
        far.rect(x + 120, 88, x + 136, 118, col("#c88a3a"), r=3)
        far.rect(x + 124, 96, x + 132, 112, col("#ffe08a"))
    haze(far, 300, 620, "#ff9a3a", 0.0, 0.14)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 600, W + 10, H, col("#0a0a10"))
    for x in range(0, W, 128):
        near.rect(x, 604, x + 6, 612, col("#3a3a46"))
    near.rect(-10, 596, W + 10, 603, col("#5a5a68"))
    for x in (260, 840):                                                    # mine carts full of coal
        near.poly([(x - 56, 520), (x + 56, 520), (x + 44, 590), (x - 44, 590)], col("#2a2a34"))
        near.rect(x - 60, 514, x + 60, 526, col("#44444e"), r=3)
        for _ in range(12):
            near.ell(x + rng.uniform(-44, 44), 514 - rng.uniform(0, 14), rng.uniform(8, 14), rng.uniform(6, 10), col("#16161c"))
        near.ell(x - 30, 596, 14, 14, col("#14141a"))
        near.ell(x + 30, 596, 14, 14, col("#14141a"))
    embers(near, rng, 26, 300, 600, rmax=2.0)
    return s, far, near


def scene_phoenix(rng):
    s = sky([(0, "#5a1a2a"), (0.4, "#e8662a"), (0.8, "#ffc050"), (1, "#fff0a0")], [(640, 560, 560, "#fff0b0", 200)])
    s.ell(640, 600, 150, 150, col("#fff4c0", 230))
    far = Canvas(W, H, wrap_x=True)
    cloud(far, rng, 220, 200, 120, "#ff9a5a", 200)
    cloud(far, rng, 760, 140, 150, "#ffb070", 190)
    cloud(far, rng, 1100, 260, 110, "#ff8a50", 190)
    ridge_layer(far, rng, 560, 90, 3, "#b8441e", 0, "#ffd070")
    far.poly([(300, 300), (520, 180), (700, 260), (560, 300), (700, 340), (500, 380)], col("#c8402a", 90))
    far.glow(520, 220, 140, "#ffd070", 120)
    near = Canvas(W, H, wrap_x=True)
    ridge_layer(near, rng, 640, 54, 5, "#7a2418", 0, "#ffa040")
    for x in (240, 900):                                                    # the nest and its flame
        near.ell(x, 640, 110, 26, col("#4a1a10"))
        for k in range(18):
            a = k * 0.35
            near.line([(x - 90 + k * 10, 640), (x - 90 + k * 10 + math.cos(a) * 18, 616 + math.sin(a) * 6)], col("#8a3a18"), 5)
        flame(near, x, 628, 120, 34, "#ff8a1a", "#ffd24a", "#ffffff")
    embers(near, rng, 50, 80, 640, ("#ffd870", "#ffffff", "#ffb040"))
    return s, far, near


def scene_dragonbones(rng):
    s = sky([(0, "#2a0a08"), (0.55, "#8a2a14"), (1, "#e8843a")], [(300, 420, 460, "#ffb060", 130)])
    far = Canvas(W, H, wrap_x=True)
    ridge_layer(far, rng, 520, 100, 3, "#5a1c10", 6)
    x = 700                                                                # the giant skull
    far.ell(x, 390, 150, 110, col("#c8b890"))
    far.poly([(x + 60, 410), (x + 220, 420), (x + 230, 470), (x + 80, 480)], col("#c8b890"))
    far.ell(x - 40, 370, 36, 30, col("#2a1008"))
    far.glow(x - 40, 370, 40, "#ff4a1a", 150)
    for k in range(6):
        far.poly([(x + 90 + k * 22, 470), (x + 100 + k * 22, 506), (x + 110 + k * 22, 470)], col("#f2ead0"))
    for k in range(7):                                                     # ribs
        rx = 100 + k * 52
        far.line([(rx, 600), (rx - 22, 520), (rx + 4, 450), (rx + 50, 430)], col("#d8cca4"), 9)
    haze(far, 400, 620, "#e8843a", 0.0, 0.38)
    near = Canvas(W, H, wrap_x=True)
    ridge_layer(near, rng, 640, 50, 5, "#3a1008", 6)
    for x in (400, 1000):
        near.line([(x, 660), (x - 20, 580), (x + 10, 520), (x + 60, 510)], col("#cfc4a0"), 11)
    embers(near, rng, 36, 140, 660, rmax=2.4)
    return s, far, near


def scene_firetemple(rng):
    s = sky([(0, "#10060a"), (0.55, "#4a1410"), (1, "#c8481a")], [(640, 220, 440, "#ff7a2a", 130)], 70, rng, 220)
    far = Canvas(W, H, wrap_x=True)
    for x, w in ((330, 330), (960, 300)):                                  # stepped temples
        for k in range(6):
            far.rect(x - w / 2 + k * 24, 560 - k * 56, x + w / 2 - k * 24, 560 - k * 56 + 58, col(mix("#6a2216", "#c85a2a", k / 8)))
            far.rect(x - w / 2 + k * 24, 560 - k * 56, x + w / 2 - k * 24, 560 - k * 56 + 6, col("#f2a040", 140))
        far.rect(x - 22, 224, x + 22, 270, col("#3a140e"))
        flame(far, x, 224, 90, 24, "#ff5a1a", "#ffaa30", "#fff0a0")
    haze(far, 380, 620, "#ff6a20", 0.0, 0.3)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 616, W + 10, H, col("#120606"))
    for x in (100, 520, 800, 1180):
        near.rect(x - 22, 560, x + 22, 620, col("#3a1812"), r=3)
        near.ell(x, 556, 30, 10, col("#52221a"))
        flame(near, x, 552, 66, 20)
    embers(near, rng, 60, 100, 640)
    return s, far, near


def scene_lavacanyon(rng):
    s = sky([(0, "#2a0a10"), (0.6, "#8a2814"), (1, "#f08a3a")], [(640, 80, 420, "#ffd080", 170)])
    far = Canvas(W, H, wrap_x=True)
    far.poly([(-10, 0), (310, 0), (260, 200), (330, 420), (210, 620), (-10, 620)], col("#5a1a10"))
    far.poly([(W + 10, 0), (W - 310, 0), (W - 260, 220), (W - 340, 440), (W - 200, 620), (W + 10, 620)], col("#4a140c"))
    far.poly([(300, 0), (330, 0), (290, 200), (350, 420)], col("#a8381c", 160))
    for x in (460, 640, 820):                                              # far mesas
        far.rect(x - 80, 340, x + 80, 560, col("#7a2a18"))
        far.rect(x - 80, 340, x + 80, 352, col("#c8582a"))
    haze(far, 300, 600, "#ff8a3a", 0.0, 0.4)
    near = Canvas(W, H, wrap_x=True)
    near.poly([(-10, 720), (-10, 440), (180, 500), (320, 600), (520, 640), (760, 620), (980, 570), (1140, 480), (1290, 430), (1290, 720)], col("#1c0806"))
    lava_pool(near, rng, 650, 70)
    for x in (400, 900):
        near.poly([(x - 30, 660), (x - 10, 560), (x + 10, 560), (x + 30, 660)], col("#2a0e0a"))
    embers(near, rng, 50, 120, 660)
    return s, far, near


def scene_rubycave(rng):
    s = sky([(0, "#14040a"), (1, "#3a0a18")], [(640, 360, 600, "#ff2a5a", 70)])
    far = Canvas(W, H, wrap_x=True)
    for x in range(0, W, 110):
        h = rng.uniform(150, 300)
        crystal(far, x + rng.uniform(-10, 40), 0, -h, rng.uniform(24, 40), "#6a1228", "#ff6a8a")     # stalactites
    for x in range(40, W, 140):
        crystal(far, x, 640, rng.uniform(140, 300), rng.uniform(30, 52), "#9a1a3a", "#ff8aa0")
    haze(far, 300, 640, "#ff2a5a", 0.0, 0.26)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 628, W + 10, H, col("#1c050c"))
    for x in (100, 340, 600, 860, 1120):
        near.glow(x, 600, 80, "#ff2a5a", 150)
        crystal(near, x, 640, rng.uniform(60, 130), rng.uniform(18, 30), "#d82a4a", "#ffc0cc")
        crystal(near, x + 34, 640, rng.uniform(40, 90), rng.uniform(12, 20), "#b8183a", "#ffa0b0")
    embers(near, rng, 40, 100, 640, ("#ff8aa0", "#ffffff", "#ff4a6a"), 2.4)
    return s, far, near


def scene_scorched(rng):
    s = sky([(0, "#1c1214"), (0.6, "#5a3a34"), (1, "#c8803a")], [(400, 560, 520, "#ffb060", 140)])
    far = Canvas(W, H, wrap_x=True)
    ridge_layer(far, rng, 500, 70, 3, "#3a2a28", 0)
    for x in range(60, W, 170):                                             # broken banners and spears
        h = rng.uniform(110, 200)
        far.line([(x, 590), (x - 6, 590 - h)], col("#1a1010"), 5)
        far.poly([(x - 6, 590 - h), (x + 54, 590 - h + 14), (x + 30, 590 - h + 34), (x - 6, 590 - h + 40)], col(rng.choice(("#7a1c1c", "#2a2a5a", "#5a3a1a"))))
    haze(far, 380, 600, "#c8803a", 0.0, 0.4)
    near = Canvas(W, H, wrap_x=True)
    ridge_layer(near, rng, 640, 40, 6, "#1a1010", 4)
    for x in range(100, W, 210):                                            # shields and swords in the ground
        a = rng.uniform(-0.4, 0.4)
        near.line([(x, 660), (x + math.sin(a) * 90, 660 - math.cos(a) * 90)], col("#5a5a64"), 6)
        near.rect(x + math.sin(a) * 90 - 14, 660 - math.cos(a) * 90 - 3, x + math.sin(a) * 90 + 14, 660 - math.cos(a) * 90 + 3, col("#8a7a50"))
    smoke(near, rng, 300, 560, 8, 36, "#2a1e1c", 120)
    smoke(near, rng, 960, 580, 7, 36, "#2a1e1c", 110)
    embers(near, rng, 40, 200, 660, rmax=2.2)
    return s, far, near


def scene_hellibrary(rng):
    s = sky([(0, "#14040a"), (0.6, "#3a0c14"), (1, "#6a1c1c")], [(640, 400, 560, "#ff5a2a", 100)])
    far = Canvas(W, H, wrap_x=True)
    palette = ["#8a1a22", "#a82a2a", "#6a1018", "#c8402a", "#d8a030"]
    for j in range(3):
        y0 = 140 + j * 150
        far.rect(-10, y0 + 118, W + 10, y0 + 130, col("#3a0e10"))
        x = 0
        while x < W:
            w = rng.choice((14, 18, 22, 28))
            h = rng.uniform(80, 116)
            base = mix(rng.choice(palette), "#1a0608", 0.35)
            far.rect(x, y0 + 118 - h, x + w, y0 + 118, col(base), r=2)
            far.rect(x + 3, y0 + 118 - h + 10, x + w - 3, y0 + 118 - h + 13, col("#d8b050", 150))
            x += w + 2
        if j == 1:
            for fx in range(100, W, 260):
                flame(far, fx + rng.uniform(-30, 30), y0 + 118, rng.uniform(50, 90), 16)
    haze(far, 360, 620, "#ff4a1a", 0.0, 0.26)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 610, W + 10, H, col("#1a0608"))
    for x in (240, 760, 1160):
        near.rect(x - 28, 540, x + 28, 612, col("#3a1014"))
        near.rect(x - 34, 530, x + 34, 546, col("#52181c"), r=3)
        near.rect(x - 22, 560, x + 22, 566, col("#d8a030"))
        flame(near, x, 530, 64, 18)
    embers(near, rng, 50, 100, 620, ("#ffb040", "#ff5a1a", "#ffe08a"), 2.6)
    return s, far, near


def scene_hotsprings(rng):
    s = sky([(0, "#04101a"), (0.55, "#0c2a30"), (1, "#1c4a46")], [(900, 200, 360, "#6af0d0", 70)], 150, rng, 300)
    s.ell(900, 160, 44, 44, col("#e8fff4", 235))
    far = Canvas(W, H, wrap_x=True)
    ridge_layer(far, rng, 470, 120, 3, "#0a2228", 5, "#4ad8b0")
    volcano(far, 340, 500, 300, 220, "#0c2026", "#ff6a1a", 210)
    haze(far, 360, 600, "#6af0d0", 0.0, 0.3)
    near = Canvas(W, H, wrap_x=True)
    ridge_layer(near, rng, 640, 40, 5, "#06161a", 5)
    for x in (200, 640, 1060):
        near.ell(x, 650, 170, 26, col("#0a3a40"))
        near.ell(x, 646, 150, 18, col("#3ad8b8"))
        near.glow(x, 640, 140, "#4af0c8", 120)
        steam(near, rng, x, 632, 320, "#d8fff4", 66)
    embers(near, rng, 30, 160, 640, ("#ff9a3a", "#ffd870"), 2.2)
    return s, far, near


def scene_boilers(rng):
    s = sky([(0, "#140c08"), (0.6, "#3a2014"), (1, "#7a4220")], [(640, 300, 600, "#ffa050", 90)])
    far = Canvas(W, H, wrap_x=True)
    for x in range(40, W, 260):
        far.rect(x, 190, x + 180, 600, col("#3a2418"), r=40)
        far.rect(x + 10, 200, x + 36, 590, col("#5a3a26", 200), r=10)
        for k in range(5):
            far.rect(x - 4, 240 + k * 80, x + 184, 252 + k * 80, col("#5a3a26"))
        far.ell(x + 90, 360, 40, 40, col("#1a0e08"))
        far.ell(x + 90, 360, 32, 32, col("#d8a050"))
        far.line([(x + 90, 360), (x + 90 + 18, 346)], col("#2a1608"), 4)
    for y in (140, 520):
        far.rect(-10, y, W + 10, y + 16, col("#5a3a26"))
    haze(far, 300, 620, "#ffa050", 0.0, 0.3)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 612, W + 10, H, col("#120a06"))
    for x in (180, 700, 1100):
        near.rect(x - 8, 420, x + 8, 614, col("#6a4a30"))
        near.rect(x - 20, 410, x + 20, 426, col("#7a5a3a"), r=3)
        steam(near, rng, x, 404, 300, "#e8e0d8", 80)
    for x in (440, 940):
        gear(near, x, 580, 52, 12, "#5a3a26")
    embers(near, rng, 30, 200, 620, rmax=2.2)
    return s, far, near


def scene_emberclifs(rng):
    s = sky([(0, "#3a1a4a"), (0.4, "#d8503a"), (0.75, "#ff9a4a"), (1, "#ffd890")], [(300, 560, 500, "#fff0b0", 170)], 40, rng, 160)
    far = Canvas(W, H, wrap_x=True)
    cloud(far, rng, 180, 420, 150, "#ffb878", 210)
    cloud(far, rng, 620, 480, 170, "#ff9a5a", 200)
    cloud(far, rng, 1050, 400, 140, "#ffb070", 210)
    for x, y, w in ((260, 260, 120), (700, 200, 160), (1060, 310, 100)):   # floating rocks
        far.poly([(x - w, y), (x + w, y), (x + w * 0.6, y + w * 0.5), (x, y + w * 1.1), (x - w * 0.6, y + w * 0.5)], col("#8a2a1e"))
        far.rect(x - w, y - 8, x + w, y + 4, col("#c8582a"))
        far.glow(x, y + w * 1.1, 40, "#ff8a2a", 100)
    haze(far, 380, 620, "#ffb070", 0.0, 0.34)
    near = Canvas(W, H, wrap_x=True)
    near.poly([(-10, 720), (-10, 500), (140, 470), (240, 560), (380, 600), (560, 640), (1290, 640), (1290, 720)], col("#5a1a14"))
    near.poly([(1290, 720), (1290, 460), (1160, 480), (1060, 560), (940, 610), (1290, 640)], col("#4a140e"))
    ridge_layer(near, rng, 690, 28, 6, "#2a0a08", 0)
    embers(near, rng, 40, 120, 660, ("#ffd870", "#ffb040", "#ffffff"))
    return s, far, near


def scene_demongate(rng):
    s = sky([(0, "#06020a"), (0.55, "#240a24"), (1, "#5a1020")], [(640, 300, 520, "#ff2a3a", 120)], 90, rng, 260)
    far = Canvas(W, H, wrap_x=True)
    far.rect(150, 120, 330, 600, col("#14080e"))
    far.rect(950, 120, 1130, 600, col("#14080e"))
    far.rect(150, 120, 1130, 220, col("#18090f"))
    far.poly([(330, 600), (330, 330), (400, 250), (640, 180), (880, 250), (950, 330), (950, 600)], col("#0a0408"))
    far.glow(640, 380, 360, "#ff2a3a", 150)
    for dx in (-110, 110):                                                  # the eyes
        far.poly([(640 + dx - 50, 300), (640 + dx, 276), (640 + dx + 50, 300), (640 + dx, 318)], col("#ff3a2a"))
        far.glow(640 + dx, 300, 54, "#ff5a3a", 200)
        far.ell(640 + dx, 298, 7, 12, col("#fff0a0"))
    for x in (150, 1130):                                                   # horns
        far.poly([(x - 70, 150), (x, 120), (x + 70, 150), (x + 20, 20), (x - 10, 80)], col("#1c0c12"))
    haze(far, 400, 640, "#ff2a3a", 0.0, 0.3)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 620, W + 10, H, col("#08040a"))
    for x in (90, 380, 900, 1190):
        near.rect(x - 4, 520, x + 4, 622, col("#2a1424"))
        near.poly([(x - 18, 520), (x + 18, 520), (x + 12, 500), (x - 12, 500)], col("#3a1c34"))
        flame(near, x, 500, 58, 15, "#ff2a3a", "#ff7a4a", "#ffe0a0")
    embers(near, rng, 70, 60, 640, ("#ff5a3a", "#ffb040", "#ffffff"), 2.8)
    return s, far, near


# ---------------------------------------------------------------- ornaments only these worlds use
def o_lavarock(c, rng, x, b, p):
    c.poly([(x - 24, b), (x - 16, b - 26), (x + 4, b - 32), (x + 22, b - 14), (x + 28, b)], col(p[0]))
    c.line([(x - 6, b), (x - 2, b - 14), (x + 10, b - 22)], col(p[1]), 3)
    c.glow(x, b - 8, 26, p[1], 120)


def o_skull(c, rng, x, b, p):
    c.ell(x, b - 18, 17, 15, col(p[0]))
    c.rect(x - 10, b - 10, x + 10, b - 1, col(p[0]), r=3)
    for dx in (-6, 6):
        c.ell(x + dx, b - 19, 4.2, 4.8, col("#1a0c08"))
        c.glow(x + dx, b - 19, 8, p[1], 130)
    for dx in (-5, 0, 5):
        c.line([(x + dx, b - 8), (x + dx, b - 2)], col("#1a0c08"), 1.4)


def o_brazier(c, rng, x, b, p):
    c.poly([(x - 14, b - 24), (x + 14, b - 24), (x + 8, b - 14), (x + 3, b - 14), (x + 8, b), (x - 8, b), (x - 3, b - 14), (x - 8, b - 14)], col(p[0]))
    flame(c, x, b - 24, 36, 11, p[1], "#ffb040", "#fff0a0")


def o_spikeplant(c, rng, x, b, p):
    for dx, h in ((-14, 28), (0, 40), (14, 24)):
        c.poly([(x + dx - 5, b), (x + dx, b - h), (x + dx + 5, b)], col(p[0]))
        c.line([(x + dx, b - 4), (x + dx, b - h + 6)], col(p[1], 200), 1.6)


def o_emberpile(c, rng, x, b, p):
    c.poly([(x - 30, b), (x - 18, b - 14), (x, b - 20), (x + 18, b - 12), (x + 30, b)], col(p[0]))
    for _ in range(9):
        c.glow(x + rng.uniform(-22, 22), b - rng.uniform(2, 14), 8, p[1], 140)
        c.ell(x + rng.uniform(-22, 22), b - rng.uniform(2, 14), 2, 2, col("#ffe08a"))


def o_chain(c, rng, x, b, p):
    c.line([(x, b), (x, b - 30)], col(p[0]), 3)
    for k in range(5):
        c.ell(x, b - 6 - k * 9, 5, 7, col(p[0]))
    c.ell(x, b - 46, 14, 14, col(p[0]))
    c.ell(x, b - 46, 7, 7, col(p[1]))


def o_barrelhot(c, rng, x, b, p):
    A.o_barrel(c, rng, x, b, p)
    c.glow(x, b - 14, 30, "#ff6a1a", 90)


# ---------------------------------------------------------------- the twenty worlds
def flat(base, light, dark, accent=None, kind="plain"):
    return lambda r: A.cap_flat(r, base, light, dark, accent, kind)


A.WORLDS = [
    dict(name="magmagate", wall=wall_basalt, scene=scene_magmagate, fade=(0.1, 0.15),
         cap=flat("#3a1c18", "#ff7a2a", "#120606", "#ff4a10", "pebbles"), under=("#1c0a08", True),
         spike=("#1a0806", "#6a2a1c", "#ff9a4a", "#ff5a1a"),
         decor=[(o_lavarock, ("#2e1410", "#ff6a1a")), (o_skull, ("#c8b898", "#ff5a1a")), (o_emberpile, ("#2a1410", "#ff7a1a")), (o_lavarock, ("#3a1c16", "#ffa030"))],
         hang=("icicle", "#3a1c18", "#ff7a2a")),
    dict(name="obsidian", wall=wall_obsidian, scene=scene_obsidian, fade=(0.08, 0.1),
         cap=flat("#1c1430", "#9a6aff", "#08040f", "#7a4aff", "tiles"), under=("#0c0818", True),
         spike=("#0a0614", "#3a2a64", "#c8a0ff", "#9a50ff"),
         decor=[(o_brazier, ("#2a1e40", "#a040ff")), (A.o_vase, ("#2a1e40", "#9a6aff")), (o_brazier, ("#38285a", "#c070ff")), (o_spikeplant, ("#2a1e40", "#c8a0ff"))],
         hang=("orb", "#2a1e40", "#b070ff")),
    dict(name="emberforest", wall=wall_bark, scene=scene_emberforest, fade=(0.12, 0.12),
         cap=lambda r: A.cap_grass(r, "#1a0e08", "#3a2214", "#7a4a22", ("#ff7a2a", "#ffb040"), 70),
         under=("#120806", False), spike=("#1a0a06", "#5a3018", "#ffb040", "#ff6a1a"),
         decor=[(o_emberpile, ("#2a1810", "#ff6a1a")), (A.o_rock, ("#3a2418", "#6a4a30")), (o_spikeplant, ("#2a1810", "#ff8a2a")), (o_emberpile, ("#32201a", "#ffa030"))],
         hang=("vine", "#2a1810", "#ff7a2a")),
    dict(name="sulfur", wall=wall_sulfur, scene=scene_sulfur, fade=(0.12, 0.12),
         cap=flat("#8a8420", "#f4f070", "#3a3608", "#d8d040", "pebbles"), under=("#4a460e", False),
         spike=("#3a3608", "#c8c030", "#fffb90", "#f4f070"),
         decor=[(A.o_rock, ("#8a8420", "#c8c040")), (o_spikeplant, ("#6a6a14", "#f4f070")), (A.o_reeds, ("#6a7a1a", "#c8e04a")), (A.o_rock, ("#9a9428", "#d8d050"))],
         hang=("icicle", "#c8c030", "#fffb90")),
    dict(name="forge", wall=wall_iron, scene=scene_forge, fade=(0.06, 0.1),
         cap=flat("#3a3430", "#8a7a6a", "#14100e", "#ff6a1a", "rivets"), under=("#14100e", True),
         spike=("#14100e", "#5a544e", "#e8e0d8", "#ff6a1a"),
         decor=[(A.o_gear, ("#4a423c", "#8a7a6a")), (o_barrelhot, ("#4a2a18", "#8a5a30")), (A.o_pipe, ("#4a423c", "#8a7a6a")), (A.o_crate, ("#5a4030", "#8a6a48"))],
         hang=("chandelier", "#3a3430", "#ff8a2a")),
    dict(name="cathedral", wall=wall_gothic, scene=scene_cathedral, fade=(0.06, 0.1),
         cap=flat("#241a26", "#8a5a64", "#0a0610", "#ff3a2a", "tiles"), under=("#0c0610", True),
         spike=("#0c0610", "#4a2a3a", "#ffb0a0", "#ff3a2a"),
         decor=[(A.o_candle, ("#8a5a64", "#ff7a3a")), (A.o_vase, ("#3a2438", "#ff3a2a")), (o_brazier, ("#3a2438", "#ff5a2a")), (A.o_candle, ("#a06a74", "#ffb040"))],
         hang=("chandelier", "#3a2438", "#ff5a3a")),
    dict(name="ashdunes", wall=wall_ash, scene=scene_ashdunes, fade=(0.18, 0.1),
         cap=flat("#6a6264", "#c8bcb8", "#2a2426", None, "pebbles"), under=("#3a3436", False),
         spike=("#241e20", "#6a6264", "#e8dcd8", None),
         decor=[(A.o_rock, ("#5a5254", "#8a7e7e")), (o_skull, ("#c8bcb0", "#ff6a2a")), (A.o_rock, ("#4a4244", "#7a6e6e")), (o_emberpile, ("#3a3234", "#ff6a2a"))],
         hang=("vine", "#4a4244", "#a89c9c")),
    dict(name="burningtown", wall=wall_burnt_brick, scene=scene_burningtown, fade=(0.08, 0.1),
         cap=flat("#4a2420", "#a85a40", "#160a08", "#ff7a2a", "tiles"), under=("#1a0c0a", True),
         spike=("#1a0a08", "#6a2a22", "#ffb070", "#ff7a2a"),
         decor=[(A.o_crate, ("#4a2a1a", "#8a5a38")), (o_emberpile, ("#2a1410", "#ff7a2a")), (A.o_barrel, ("#3a2012", "#7a4a28")), (A.o_post_lamp, ("#2a1410", "#ff8a3a"))],
         hang=("lamp", "#2a1410", "#ff8a3a")),
    dict(name="coalmine", wall=wall_coal, scene=scene_coalmine, fade=(0.06, 0.1),
         cap=flat("#22222a", "#6a6a7a", "#08080c", None, "pebbles"), under=("#101016", True),
         spike=("#08080c", "#3a3a46", "#c8d0e8", None),
         decor=[(A.o_crate, ("#4a3018", "#7a5a30")), (A.o_post_lamp, ("#3a3a46", "#ffb050")), (A.o_rock, ("#2a2a32", "#5a5a6a")), (A.o_barrel, ("#3a2810", "#6a4a24"))],
         hang=("lamp", "#3a3a46", "#ffb050")),
    dict(name="phoenix", wall=wall_gold, scene=scene_phoenix, fade=(0.15, 0.1),
         cap=flat("#d8a828", "#fff0a0", "#7a5410", "#ff8a2a", "sparkle"), under=("#8a6418", True),
         spike=("#7a2a10", "#f2a030", "#fff0b0", "#ff8a2a"),
         decor=[(A.o_chest, ("#8a5a1a", "#f2c230", "#ffd84a")), (o_brazier, ("#a8741c", "#ff8a1a")), (A.o_candle, ("#e8b838", "#ffc060")), (o_emberpile, ("#a8741c", "#ffb030"))],
         hang=("chandelier", "#d8a828", "#ffc060")),
    dict(name="dragonbones", wall=wall_bone, scene=scene_dragonbones, fade=(0.12, 0.12),
         cap=flat("#8a3a20", "#e8a060", "#2a0e08", "#f2ead0", "pebbles"), under=("#4a1c10", False),
         spike=("#4a3a20", "#e8dcb0", "#fffbe8", "#ff8a3a"),
         decor=[(o_skull, ("#d8ccaa", "#ff5a1a")), (A.o_rock, ("#8a4a2a", "#c87a4a")), (o_skull, ("#cfc4a0", "#ff7a2a")), (o_spikeplant, ("#d8ccaa", "#fffbe8"))],
         hang=("icicle", "#d8ccaa", "#ffe0a0")),
    dict(name="firetemple", wall=wall_sandstone, scene=scene_firetemple, fade=(0.08, 0.1),
         cap=flat("#9a3a24", "#f2a040", "#2a0a06", "#ffcc60", "tiles"), under=("#4a140c", True),
         spike=("#2a0a06", "#8a2a18", "#ffb060", "#ff6a1a"),
         decor=[(o_brazier, ("#6a2216", "#ff5a1a")), (A.o_vase, ("#a8442a", "#ffcc60")), (o_brazier, ("#8a3220", "#ff8a1a")), (A.o_candle, ("#c85a2a", "#ffcc60"))],
         hang=("lamp", "#6a2216", "#ff8a2a")),
    dict(name="lavacanyon", wall=wall_strata, scene=scene_lavacanyon, fade=(0.14, 0.1),
         cap=flat("#7a2a1c", "#e8783a", "#2a0a06", "#ff6a1a", "pebbles"), under=("#3a100a", False),
         spike=("#2a0a06", "#8a2a1a", "#ffa060", "#ff6a1a"),
         decor=[(o_lavarock, ("#5a1c12", "#ff6a1a")), (A.o_cactus, ("#7a3a24", "#c8582a", "#ff8a4a")), (o_lavarock, ("#6a2418", "#ffa030")), (A.o_rock, ("#7a2a1c", "#c8582a"))],
         hang=("icicle", "#7a2a1c", "#ff7a2a")),
    dict(name="rubycave", wall=wall_ruby, scene=scene_rubycave, fade=(0.08, 0.1),
         cap=flat("#6a1228", "#ff6a8a", "#1c040c", "#ffa0b0", "sparkle"), under=("#2a0610", True),
         spike=("#2a0610", "#b8183a", "#ffc0cc", "#ff2a5a"),
         decor=[(o_spikeplant, ("#b8183a", "#ffc0cc")), (A.o_rock, ("#6a1228", "#c8284a")), (o_spikeplant, ("#d82a4a", "#ffd0d8")), (A.o_candle, ("#e84060", "#ff8aa0"))],
         hang=("icicle", "#d82a4a", "#ff6a8a")),
    dict(name="scorched", wall=wall_scorched, scene=scene_scorched, fade=(0.14, 0.1),
         cap=lambda r: A.cap_grass(r, "#201814", "#4a3a2c", "#8a6a44", ("#ff7a2a", "#c8402a"), 50),
         under=("#1a100c", False), spike=("#1a1210", "#6a6a74", "#d8d8e0", None),
         decor=[(A.o_crate, ("#4a3a28", "#7a6040")), (o_emberpile, ("#2a1c18", "#ff7a2a")), (A.o_barrel, ("#3a2a1a", "#6a4a30")), (o_skull, ("#c8bca0", "#ff6a2a"))],
         hang=("vine", "#3a2a1c", "#9a2a22")),
    dict(name="hellibrary", wall=wall_redbooks, scene=scene_hellibrary, fade=(0.06, 0.1),
         cap=flat("#52181c", "#d8a030", "#1a0608", None, "planks"), under=("#2a0a0c", True),
         spike=("#1a0608", "#8a2a2a", "#ffb070", "#ff5a2a"),
         decor=[(A.o_candle, ("#d8a030", "#ff7a3a")), (o_brazier, ("#52181c", "#ff5a1a")), (A.o_vase, ("#8a1a22", "#d8a030")), (A.o_candle, ("#e8b040", "#ff9a40"))],
         hang=("chandelier", "#52181c", "#ff6a3a")),
    dict(name="hotsprings", wall=wall_teal_basalt, scene=scene_hotsprings, fade=(0.14, 0.12),
         cap=flat("#0e2e34", "#4ad8b0", "#030c0e", "#ff6a1a", "pebbles"), under=("#061a1e", True),
         spike=("#041014", "#14505a", "#a0fff0", "#4af0c8"),
         decor=[(A.o_reeds, ("#1a5a5a", "#4ad8b0")), (o_lavarock, ("#0e2a30", "#ff6a1a")), (A.o_rock, ("#16383e", "#2a7a80")), (o_emberpile, ("#0e2a30", "#ff8a2a"))],
         hang=("icicle", "#2a7a80", "#6af0d0")),
    dict(name="boilers", wall=wall_copper, scene=scene_boilers, fade=(0.08, 0.1),
         cap=flat("#8a4a2a", "#e8a070", "#2a1208", None, "rivets"), under=("#2a1408", True),
         spike=("#2a1208", "#8a5a3a", "#f0d0b0", None),
         decor=[(A.o_pipe, ("#8a5a3a", "#d8a070")), (A.o_gear, ("#8a5a3a", "#d8a070")), (A.o_barrel, ("#5a3418", "#a06a38")), (A.o_pipe, ("#6a4a30", "#c89060"))],
         hang=("lamp", "#5a3a26", "#ffb050")),
    dict(name="emberclifs", wall=wall_cliff, scene=scene_emberclifs, fade=(0.18, 0.1),
         cap=flat("#c8522a", "#ffc888", "#3a0e08", "#fff0c0", "sparkle"), under=("#5a1a10", False),
         spike=("#3a0e08", "#b83a1e", "#ffd8a0", "#ff8a2a"),
         decor=[(A.o_cloudpuff, ("#ffd0a0",)), (o_lavarock, ("#8a2a1e", "#ffa030")), (A.o_flowers, ("#6a2a1a", "#ffd870", "#ff8a4a")), (A.o_cloudpuff, ("#ffb888",))],
         hang=("vine", "#8a2a1e", "#ffc060")),
    dict(name="demongate", wall=wall_demon, scene=scene_demongate, fade=(0.06, 0.08),
         cap=flat("#2c1420", "#8a2a3a", "#08040a", "#ff2a3a", "tiles"), under=("#10060c", True),
         spike=("#10060c", "#5a1c2a", "#ffa0a0", "#ff2a3a"),
         decor=[(o_skull, ("#c8b8a8", "#ff2a3a")), (o_brazier, ("#3a1c34", "#ff2a3a")), (o_chain, ("#6a5a64", "#ff2a3a")), (o_brazier, ("#2a1424", "#ff5a3a"))],
         hang=("chandelier", "#3a1c34", "#ff3a3a")),
]


if __name__ == "__main__":
    os.makedirs(M.OUT, exist_ok=True)
    for w in [int(a) for a in sys.argv[1:]] or range(1, 21):
        A.make(w)
        print("world", w, "->", A.BASE + w)
