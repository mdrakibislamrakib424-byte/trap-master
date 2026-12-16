#!/usr/bin/env python3
"""Art of the NEW maze levels 11-20 (ten more worlds, art numbers 31-40).
Uses the helpers of make_maze_art2.py. usage: python3 tools/make_maze_art3.py [world 1-10 ...]"""
import math
import os
import random
import sys

import make_maze_art as M
import make_maze_art2 as A
from make_maze_art import Canvas, W, H, SS, col, mix, gradient, stars, cloud, stones, bricks, crack
from make_maze_art2 import hills, gear

A.BASE = 30


# ---------------------------------------------------------------- walls
def wall_books(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#2a1608"))
    palette = ["#a83a3a", "#3a6aa8", "#3a8a5a", "#c89a2a", "#7a3a8a", "#d8d0b8", "#a8582a", "#2a7a8a"]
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
            c.rect(x + 2, y0 + 80, x + w - 3, y0 + 83, col("#f0d070", 160))
            x += w + 1
        c.rect(-8, y0 + 88, 392, y0 + 96, col("#6a4220"))
        c.rect(-8, y0 + 88, 392, y0 + 91, col("#9a6a38"))
    return c.done()


def wall_ivy(rng):
    c = bricks(rng, ["#ece4cc", "#e2dabe", "#f2ecd6", "#d8d0b4"], "#8a8a70", 96, 48, gap=4, radius=3)
    for _ in range(9):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        pts = [(x + math.sin(t * 0.7) * 10, y + t * 14) for t in range(9)]
        c.line(pts, col("#2a6a2a"), 3)
        for p in pts[1:]:
            c.ell(p[0] + rng.choice((-8, 8)), p[1], 9, 5, col(rng.choice(("#3a8a3a", "#4aa04a", "#2e7a32"))))
    return c.done()


def wall_toy(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#222222"))
    cols = ["#e8403a", "#3a78e8", "#f2c230", "#3ab860", "#f08a2a", "#a050d8"]
    for j in range(8):
        for i in range(4):
            x0, y0 = i * 96 + (j % 2) * 48 - 48, j * 48
            for k in (0, 1):
                xx = x0 + k * 96
                base = rng.choice(cols)
                c.rect(xx + 2, y0 + 8, xx + 94, y0 + 46, col(mix(base, "#000000", 0.35)), r=4)
                c.rect(xx + 2, y0 + 8, xx + 94, y0 + 42, col(base), r=4)
                c.rect(xx + 4, y0 + 10, xx + 92, y0 + 15, col(mix(base, "#ffffff", 0.3)), r=2)
                for s in (20, 48, 76):
                    c.ell(xx + s, y0 + 7, 11, 6, col(mix(base, "#000000", 0.3)))
                    c.ell(xx + s, y0 + 5, 11, 6, col(mix(base, "#ffffff", 0.12)))
                    c.ell(xx + s - 3, y0 + 3, 4, 2.2, col("#ffffff", 150))
    return c.done()


def wall_fossil(rng):
    im, edge = stones(rng, ["#8a6a3a", "#9a7842", "#7a5c30", "#a8844a"], "#3a2a14", n=5, gap=7, bevel=24)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(3):                                 # ammonite spirals
        x, y = rng.uniform(40, 340), rng.uniform(40, 340)
        pts = [(x + math.cos(t * 0.5) * (2 + t * 0.9), y + math.sin(t * 0.5) * (2 + t * 0.9)) for t in range(28)]
        c.line(pts, col("#d8c490", 190), 3)
    for _ in range(4):                                  # bones
        x, y = rng.uniform(30, 350), rng.uniform(30, 350)
        a = rng.uniform(0, 3.14)
        dx, dy = math.cos(a) * 24, math.sin(a) * 24
        c.line([(x - dx, y - dy), (x + dx, y + dy)], col("#e8dcb4", 200), 6)
        for s in (-1, 1):
            c.ell(x + s * dx, y + s * dy, 6, 6, col("#e8dcb4", 200))
    return c.done()


def wall_tent(rng):
    c = Canvas(384, 384, True, True)
    for i in range(8):
        base = "#d8303c" if i % 2 == 0 else "#f8f0e0"
        c.rect(i * 48, -10, i * 48 + 48, 394, col(base))
        c.rect(i * 48 + 36, -10, i * 48 + 48, 394, col(mix(base, "#000000", 0.14)))
        c.rect(i * 48, -10, i * 48 + 6, 394, col(mix(base, "#ffffff", 0.25), 180))
    for _ in range(40):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(5, 14), rng.uniform(3, 8), col("#000000", 14))
    for j in range(4):
        for i in range(4):
            x, y = i * 96 + 24 + (j % 2) * 48, j * 96 + 48
            c.poly([(x + math.cos(a) * (9 if k % 2 == 0 else 4), y + math.sin(a) * (9 if k % 2 == 0 else 4))
                    for k, a in enumerate([n * 0.6283 - 1.57 for n in range(10)])], col("#f2c230", 200))
    return c.done()


def wall_tiles(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#141c26"))
    for j in range(24):
        for i in range(12):
            x = i * 32 + (j % 2) * 16
            y = j * 16
            base = rng.choice(("#3a4a5a", "#425466", "#34445a", "#4a5c6e"))
            c.ell(x + 16, y + 6, 16, 16, col(mix(base, "#000000", 0.35)))
            c.ell(x + 16, y + 5, 15, 15, col(base))
            c.line([(x + 6, y + 8), (x + 16, y + 17), (x + 26, y + 8)], col(mix(base, "#ffffff", 0.22), 200), 2)
    return c.done()


def wall_fjord(rng):
    im, edge = stones(rng, ["#4a586a", "#566476", "#404e60", "#62707e"], "#141c28", n=4, gap=8, bevel=28, facet=True)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(5):
        x, y = rng.uniform(30, 350), rng.uniform(30, 350)
        c.line([(x, y - 16), (x, y + 16)], col("#9ad8f0", 150), 3)
        c.line([(x, y - 8), (x + 10, y - 16)], col("#9ad8f0", 150), 3)
        c.line([(x, y + 2), (x + 10, y - 6)], col("#9ad8f0", 150), 3)
    for _ in range(40):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(1.5, 3), 1.5, col("#ffffff", 190))
    return c.done()


def wall_pixel(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#0a0a18"))
    for j in range(12):
        for i in range(6):
            x0, y0 = i * 64 + (j % 2) * 32 - 32, j * 32
            for k in (0, 1):
                x = x0 + k * 64
                c.rect(x + 2, y0 + 2, x + 62, y0 + 30, col("#c8502a"))
                c.rect(x + 2, y0 + 2, x + 62, y0 + 6, col("#f08a4a"))
                c.rect(x + 2, y0 + 26, x + 62, y0 + 30, col("#8a2a14"))
                c.rect(x + 2, y0 + 2, x + 6, y0 + 30, col("#e8703a"))
    return c.done()


def hexpts(x, y, r, v):
    return [(x + math.cos(a) * r, y + math.sin(a) * r * v) for a in [k * math.pi / 3 for k in range(6)]]


def wall_honey(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#5a2e04"))
    v = 48 / 55.43
    for i in range(-1, 10):
        for j in range(-1, 9):
            x = i * 48
            y = j * 48 + (24 if i % 2 else 0)
            base = rng.choice(("#f0a818", "#e89a10", "#f8b828", "#d88a0c"))
            c.poly(hexpts(x, y, 29, v), col(mix(base, "#000000", 0.3)))
            c.poly(hexpts(x, y, 25, v), col(base))
            c.poly(hexpts(x - 2, y - 3, 16, v), col(mix(base, "#ffffff", 0.2), 190))
            c.ell(x - 7, y - 8, 4, 2.4, col("#ffffff", 150))
    return c.done()


def wall_hoard(rng):
    im, edge = stones(rng, ["#2e1a44", "#38204e", "#26143a", "#42285a"], "#0a0414", n=5, gap=7, bevel=24, facet=True)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((384 * SS, 384 * SS)))
    for _ in range(16):
        x, y = rng.uniform(10, 374), rng.uniform(10, 374)
        gem = rng.choice(("#ff4a6a", "#4ac8ff", "#6aff9a", "#e8c0ff"))
        c.glow(x, y, 16, gem, 120)
        c.poly([(x, y - 7), (x + 6, y), (x, y + 8), (x - 6, y)], col(gem))
        c.poly([(x, y - 7), (x + 6, y), (x, y)], col(mix(gem, "#ffffff", 0.5)))
    for _ in range(50):
        c.ell(rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(1.5, 3), rng.uniform(1.5, 3), col("#ffd84a", 220))
    return c.done()


# ---------------------------------------------------------------- sceneries
def scene_library(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#1c0e06"), (0.6, "#4a2a12"), (1, "#7a4a22")]))
    sky.glow(640, 300, 560, "#ffc870", 120)
    far = Canvas(W, H, wrap_x=True)
    palette = ["#a83a3a", "#3a6aa8", "#3a8a5a", "#c89a2a", "#7a3a8a", "#d8d0b8", "#a8582a", "#2a7a8a"]
    for j in range(3):
        y0 = 150 + j * 150
        far.rect(-10, y0 + 118, W + 10, y0 + 130, col("#4a2c14"))
        x = 0
        while x < W:
            w = rng.choice((14, 18, 22, 28))
            h = rng.uniform(80, 116)
            base = mix(rng.choice(palette), "#2a1608", 0.35)
            far.rect(x, y0 + 118 - h, x + w, y0 + 118, col(base), r=2)
            far.rect(x + 3, y0 + 118 - h + 10, x + w - 3, y0 + 118 - h + 13, col("#d8b050", 160))
            x += w + 2
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 600, W + 10, H, col("#2a1608"))
    for x in (200, 700, 1100):                       # reading lamps and globes
        near.rect(x - 3, 470, x + 3, 600, col("#c89a2a"))
        near.glow(x, 450, 90, "#ffd070", 170)
        near.ell(x, 450, 40, 20, col("#1c6a4a"))
        near.rect(x - 20, 594, x + 20, 604, col("#c89a2a"), r=3)
    for x in (450, 930):
        near.ell(x, 540, 34, 34, col("#3a78a8"))
        near.ell(x - 10, 530, 14, 10, col("#4aa868"))
        near.rect(x - 4, 570, x + 4, 600, col("#c89a2a"))
    return sky, far, near


def scene_greenhouse(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#a8e8ff"), (0.6, "#e0fff0"), (1, "#fffbe0")]))
    sky.glow(640, 40, 500, "#ffffff", 230)
    far = Canvas(W, H, wrap_x=True)
    for i in range(8):                                # iron frame of the glass dome
        x = i * W / 8
        far.line([(x, 0), (x + 160, 330), (x + 320, 0)], col("#e8f4ee", 230), 5)
        far.line([(x, 330), (x + 160, 330)], col("#e8f4ee", 200), 4)
    for x in range(40, W, 150):                       # palms and ferns
        h = rng.uniform(180, 300)
        far.line([(x, 640), (x + rng.uniform(-14, 14), 640 - h)], col("#5a8a5a"), 10)
        for k in range(7):
            a = -2.6 + k * 0.5
            far.line([(x, 640 - h), (x + math.cos(a) * 90, 640 - h + math.sin(a) * 55)], col("#6ab070"), 7)
            far.ell(x + math.cos(a) * 90, 640 - h + math.sin(a) * 55, 26, 8, col("#78c47c"))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 600, W + 10, H, col("#2a5a3a"))
    for x in range(60, W, 230):
        near.poly([(x - 34, 560), (x + 34, 560), (x + 26, 616), (x - 26, 616)], col("#c8683a"))
        near.rect(x - 38, 552, x + 38, 566, col("#d87a48"), r=3)
        for k in range(6):
            a = -3.0 + k * 0.52
            near.ell(x + math.cos(a) * 42, 540 + math.sin(a) * 36, 34, 14, col(rng.choice(("#3a9a4a", "#4aae58", "#2e8a3e"))))
        near.ell(x + 6, 500, 9, 9, col("#ff6a8a"))
    return sky, far, near


def scene_toyroom(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#9ad0ff"), (1, "#d8ecff")]))
    for _ in range(90):
        x, y = rng.uniform(0, W), rng.uniform(0, 600)
        sky.ell(x, y, 6, 6, col("#ffffff", 120))
    for x, y in ((160, 140), (560, 220), (980, 120), (1180, 300)):
        sky.poly([(x + math.cos(a) * (22 if k % 2 == 0 else 9), y + math.sin(a) * (22 if k % 2 == 0 else 9))
                  for k, a in enumerate([n * 0.6283 - 1.57 for n in range(10)])], col("#ffd84a", 200))
    far = Canvas(W, H, wrap_x=True)
    far.rect(-10, 520, W + 10, 560, col("#c89a5a"))
    for x, base in ((140, "#e8403a"), (230, "#3a78e8"), (320, "#f2c230")):          # toy blocks
        far.rect(x - 40, 440, x + 40, 520, col(base), r=5)
        far.rect(x - 34, 450, x + 34, 456, col("#ffffff", 120), r=2)
    far.rect(185 - 40, 360, 185 + 40, 440, col("#3ab860"), r=5)
    x = 640                                                             # teddy
    far.ell(x, 470, 46, 52, col("#a8683a"))
    far.ell(x, 400, 34, 32, col("#b87a46"))
    for s in (-1, 1):
        far.ell(x + s * 28, 374, 13, 13, col("#a8683a"))
        far.ell(x + s * 14, 396, 4, 4, col("#2a1608"))
    far.ell(x, 412, 12, 8, col("#e8c898"))
    x = 960                                                             # toy train
    far.rect(x - 140, 470, x + 140, 516, col("#d8403a"), r=6)
    far.rect(x + 60, 420, x + 140, 470, col("#3a78e8"), r=6)
    for dx in (-100, -30, 40, 110):
        far.ell(x + dx, 520, 22, 22, col("#2a2a34"))
        far.ell(x + dx, 520, 9, 9, col("#e8c850"))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 590, W + 10, H, col("#b8844a"))
    for i in range(0, W, 128):
        near.rect(i, 590, i + 3, H, col("#8a5a2a"))
    for x, base in ((300, "#e8403a"), (700, "#3a78e8"), (1100, "#f2c230")):      # balloons
        near.line([(x, 580), (x - 10, 460)], col("#ffffff", 220), 2)
        near.ell(x - 10, 430, 32, 38, col(base))
        near.ell(x - 22, 416, 8, 12, col("#ffffff", 150))
    return sky, far, near


def scene_prehistoric(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#5a8a6a"), (0.5, "#e8c870"), (1, "#f08a3a")]))
    sky.glow(1000, 330, 300, "#ff9a3a", 160)
    far = Canvas(W, H, wrap_x=True)
    hills(far, rng, 520, 100, 3, "#6a7a5a")
    far.poly([(800, 520), (900, 300), (960, 280), (1040, 280), (1100, 300), (1200, 520)], col("#4a3a34"))
    far.poly([(940, 282), (1000, 250), (1060, 282)], col("#ff6a1a"))
    for k in range(5):
        far.ell(1000 + k * 14, 230 - k * 40, 30 + k * 10, 24 + k * 6, col("#8a7a70", 130 - k * 15))
    for x, y in ((200, 130), (260, 160), (560, 100)):
        far.line([(x - 26, y + 8), (x - 8, y - 6), (x, y + 4), (x + 8, y - 6), (x + 26, y + 8)], col("#3a2a2a"), 4)
    near = Canvas(W, H, wrap_x=True)
    hills(near, rng, 590, 40, 5, "#3a5a2a")
    x = 330                                                             # long neck dinosaur
    near.ell(x, 520, 110, 52, col("#6a8a4a"))
    near.poly([(x + 60, 510), (x + 130, 330), (x + 160, 332), (x + 110, 520)], col("#6a8a4a"))
    near.ell(x + 164, 328, 24, 14, col("#6a8a4a"))
    near.ell(x + 170, 324, 3, 3, col("#1a2a10"))
    near.poly([(x - 100, 510), (x - 190, 560), (x - 100, 540)], col("#6a8a4a"))
    for dx in (-60, 20, 70):
        near.rect(x + dx - 12, 540, x + dx + 12, 604, col("#5a7a3a"), r=6)
    for fx in (80, 700, 1000, 1200):                                    # tree ferns
        near.rect(fx - 6, 480, fx + 6, 604, col("#4a3a2a"))
        for k in range(8):
            a = -3.0 + k * 0.45
            near.line([(fx, 480), (fx + math.cos(a) * 90, 480 + math.sin(a) * 50 + 20)], col("#2e5a28"), 5)
    return sky, far, near


def scene_carnival(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#0a0828"), (0.6, "#2a1450"), (1, "#5a2468")]))
    stars(sky, rng, 120, "#ffffff", 300)
    for x, y, c1 in ((240, 160, "#ff5a8a"), (700, 120, "#5ae8ff"), (1060, 200, "#ffe05a")):    # fireworks
        sky.glow(x, y, 120, c1, 150)
        for k in range(18):
            a = k * 0.349
            sky.line([(x + math.cos(a) * 18, y + math.sin(a) * 18), (x + math.cos(a) * 62, y + math.sin(a) * 62)], col(c1, 230), 3)
            sky.ell(x + math.cos(a) * 66, y + math.sin(a) * 66, 4, 4, col("#ffffff"))
    far = Canvas(W, H, wrap_x=True)
    x, y, r = 760, 400, 170                                             # ferris wheel
    far.ell(x, y, r, r, col("#ffffff", 0))
    for k in range(16):
        a = k * math.pi / 8
        far.line([(x, y), (x + math.cos(a) * r, y + math.sin(a) * r)], col("#c8b8e8"), 3)
        far.rect(x + math.cos(a) * r - 12, y + math.sin(a) * r - 10, x + math.cos(a) * r + 12, y + math.sin(a) * r + 14, col(rng.choice(("#ff5a8a", "#ffe05a", "#5ae8ff"))), r=4)
        far.glow(x + math.cos(a) * r, y + math.sin(a) * r, 22, "#ffffff", 160)
    pts = [(x + math.cos(k * 0.2) * r, y + math.sin(k * 0.2) * r) for k in range(33)]
    far.line(pts, col("#c8b8e8"), 4)
    far.line([(x, y), (x - 70, 640)], col("#8a7ab8"), 6)
    far.line([(x, y), (x + 70, 640)], col("#8a7ab8"), 6)
    for tx in (160, 1100):                                              # big top
        far.poly([(tx - 120, 600), (tx - 90, 470), (tx, 420), (tx + 90, 470), (tx + 120, 600)], col("#d8303c"))
        for k in range(4):
            far.poly([(tx - 90 + k * 60, 470 + k * 0), (tx - 60 + k * 60, 470), (tx - 30 + k * 60 - 30, 600), (tx - 90 + k * 60 - 30, 600)], col("#f8f0e0", 0))
        far.line([(tx, 420), (tx, 380)], col("#c8b8e8"), 4)
        far.poly([(tx, 380), (tx + 40, 392), (tx, 404)], col("#ffe05a"))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 610, W + 10, H, col("#1a0c30"))
    for y0 in (60, 100):                                                # string lights
        pts = [(xx, y0 + 40 * math.sin(xx / W * 6.283 * 3)) for xx in range(-10, W + 20, 10)]
        near.line(pts, col("#2a1a40"), 3)
        for i in range(0, len(pts), 3):
            near.glow(pts[i][0], pts[i][1] + 6, 20, rng.choice(("#ff5a8a", "#ffe05a", "#5ae8ff")), 220)
            near.ell(pts[i][0], pts[i][1] + 6, 5, 6, col("#fff8e0"))
    return sky, far, near


def scene_lanterns(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#0c0a2c"), (0.6, "#2a1c54"), (1, "#7a2a50")]))
    stars(sky, rng, 100, "#ffffff", 300)
    sky.glow(300, 140, 220, "#fff0c0", 150)
    sky.ell(300, 140, 50, 50, col("#fff6d8"))
    far = Canvas(W, H, wrap_x=True)
    for _ in range(40):                                                 # floating lanterns
        x, y, s = rng.uniform(0, W), rng.uniform(40, 420), rng.uniform(0.5, 1.2)
        far.glow(x, y, 46 * s, "#ff9a3a", 190)
        far.rect(x - 13 * s, y - 16 * s, x + 13 * s, y + 16 * s, col("#ffb04a"), r=6)
        far.rect(x - 7 * s, y - 14 * s, x + 7 * s, y + 14 * s, col("#ffe08a", 230), r=5)
    for x0 in range(-40, W, 260):                                       # tiled roofs
        w = rng.uniform(190, 240)
        far.rect(x0 + 20, 500, x0 + w - 20, 620, col("#1c1030"))
        for k, (ww, y) in enumerate(((w, 500), (w * 0.8, 450), (w * 0.6, 405))):
            far.poly([(x0 + w / 2 - ww / 2 - 18, y), (x0 + w / 2 - ww / 2 + 22, y - 32), (x0 + w / 2 + ww / 2 - 22, y - 32), (x0 + w / 2 + ww / 2 + 18, y)], col("#2a1844"))
        for wx in (60, 110, 160):
            far.rect(x0 + wx, 540, x0 + wx + 18, 572, col("#ffc060"))
            far.glow(x0 + wx + 9, 556, 26, "#ffa040", 130)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 610, W + 10, H, col("#14081e"))
    for y0 in (70, 130):
        pts = [(xx, y0 + 30 * math.sin(xx / W * 6.283 * 4 + y0)) for xx in range(-10, W + 20, 10)]
        near.line(pts, col("#3a1818"), 3)
        for i in range(0, len(pts), 8):
            px, py = pts[i]
            near.glow(px, py + 24, 40, "#ff3a2a", 200)
            near.ell(px, py + 24, 15, 20, col("#d83028"))
            near.rect(px - 9, py + 2, px + 9, py + 7, col("#f2c230"))
            near.rect(px - 9, py + 40, px + 9, py + 45, col("#f2c230"))
    return sky, far, near


def scene_fjord(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#3a5a78"), (0.5, "#a8c8d8"), (1, "#e8f0f0")]))
    sky.glow(900, 260, 260, "#ffffff", 200)
    for x, y, s in ((200, 100, 50), (620, 160, 44), (1100, 80, 40)):
        cloud(sky, rng, x, y, s, "#e8f0f4", 200)
    far = Canvas(W, H, wrap_x=True)
    for poly, (x, top, half, h) in M.peaks(rng, 480, 260, 380, 3):
        far.poly(poly, col("#5a7088"))
        far.poly([(x, top), (x - half * 0.3, top + h * 0.34), (x - half * 0.1, top + h * 0.27), (x + half * 0.05, top + h * 0.36), (x + half * 0.25, top + h * 0.32)], col("#f4f8fc"))
    far.rect(-10, 480, W + 10, H, col("#3a6078"))
    x = 360                                                             # longship
    far.poly([(x - 140, 470), (x + 150, 470), (x + 110, 504), (x - 100, 504)], col("#6a3a20"))
    far.poly([(x + 150, 470), (x + 175, 430), (x + 168, 470)], col("#6a3a20"))
    far.rect(x - 3, 360, x + 3, 470, col("#4a2a14"))
    far.poly([(x - 60, 372), (x + 60, 372), (x + 54, 440), (x - 54, 440)], col("#d8403a"))
    for k in range(4):
        far.rect(x - 60 + k * 30, 372, x - 45 + k * 30, 440, col("#f4ead0"))
    for k in range(9):
        far.ell(x - 110 + k * 28, 486, 11, 11, col("#e8c850"))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 600, W + 10, H, col("#1a2430"))
    for px in range(20, W, 110):
        h = rng.uniform(150, 240)
        for k in range(4):
            w = 42 - k * 7
            y = 604 - h + k * h * 0.22
            near.poly([(px - w, y + h * 0.28), (px, y - 16), (px + w, y + h * 0.28)], col("#12202c"))
        near.rect(px - 4, 590, px + 4, 610, col("#12202c"))
    for tx in (260, 900):
        near.rect(tx - 3, 500, tx + 3, 604, col("#4a2a14"))
        near.glow(tx, 488, 70, "#ff9a30", 200)
        near.poly([(tx - 10, 500), (tx, 462), (tx + 10, 500)], col("#ff8a20"))
        near.poly([(tx - 5, 500), (tx, 478), (tx + 5, 500)], col("#ffe070"))
    return sky, far, near


def scene_pixel(rng):
    sky = Canvas(W, H)
    bands = ["#2a6ae0", "#3a7af0", "#4a8af8", "#5a9afc", "#78b0ff", "#98c4ff", "#b8d8ff", "#d8ecff"]
    for i, b in enumerate(bands):
        sky.rect(0, i * 90, W, i * 90 + 91, col(b))
    sky.rect(1000, 96, 1064, 160, col("#ffe85a"))
    for x, y in ((180, 130), (560, 220), (860, 90), (1150, 280)):
        for dx, dy, w, h in ((0, 16, 96, 32), (16, 0, 48, 16), (64, 8, 32, 12)):
            sky.rect(x + dx, y + dy, x + dx + w, y + dy + h, col("#ffffff"))
    far = Canvas(W, H, wrap_x=True)
    for x0, w, h, c1 in ((0, 320, 180, "#3aa84a"), (400, 240, 260, "#2e9a42"), (720, 360, 140, "#3aa84a"), (1120, 160, 220, "#2e9a42")):
        for k in range(0, h, 16):
            inset = min(k // 2, w // 2 - 8)
            far.rect(x0 + inset, 600 - k - 16, x0 + w - inset, 600 - k, col(c1))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 592, W + 10, H, col("#1a3a1a"))
    for x in (120, 520, 940, 1180):
        for dx, dy, w, h in ((0, 0, 64, 32), (16, -16, 32, 16), (-16, 16, 96, 16)):
            near.rect(x + dx, 560 + dy, x + dx + w, 560 + dy + h, col("#58c85a"))
        near.rect(x + 16, 552, x + 24, 560, col("#d8f8a0"))
    for x, y in ((300, 420), (700, 380), (1080, 440)):
        near.rect(x, y, x + 32, y + 32, col("#ffd02a"))
        near.rect(x + 4, y + 4, x + 28, y + 8, col("#fff08a"))
        near.rect(x + 12, y + 12, x + 20, y + 24, col("#c89010"))
    return sky, far, near


def scene_hive(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#8a4a08"), (0.5, "#e8a020"), (1, "#ffd860")]))
    sky.glow(640, 380, 540, "#fff0a0", 160)
    far = Canvas(W, H, wrap_x=True)
    v = 48 / 55.43
    for i in range(-1, 24):
        for j in range(-1, 10):
            x, y = i * 64, j * 74 + (37 if i % 2 else 0)
            far.poly(hexpts(x, y, 38, v * 1.15), col("#c8780c", 110))
            far.poly(hexpts(x, y, 33, v * 1.15), col("#f0a818", 90))
    near = Canvas(W, H, wrap_x=True)
    for x in range(60, W, 190):
        h = rng.uniform(120, 240)
        near.poly([(x - 20, -4), (x + 20, -4), (x + 14, h), (x, h + 24), (x - 14, h)], col("#c8780c", 220))
        near.ell(x, h + 22, 10, 14, col("#e89a10"))
    for x in (160, 480, 840, 1120):
        y = rng.uniform(260, 460)
        near.ell(x, y, 22, 15, col("#f2c230"))
        for k in (-8, 2, 12):
            near.rect(x + k, y - 14, x + k + 6, y + 14, col("#1a1008"))
        near.ell(x - 6, y - 16, 14, 8, col("#ffffff", 190))
        near.ell(x + 8, y - 16, 14, 8, col("#ffffff", 190))
        near.ell(x - 18, y - 2, 4, 4, col("#1a1008"))
    near.rect(-10, 600, W + 10, H, col("#6a3a06"))
    return sky, far, near


def scene_hoard(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#08020e"), (0.6, "#1c0c2c"), (1, "#4a1c2c")]))
    sky.glow(640, 560, 520, "#ff9a30", 140)
    far = Canvas(W, H, wrap_x=True)
    hills(far, rng, 470, 150, 4, "#20102e")
    x, y = 700, 320                                                     # the sleeping dragon
    far.ell(x, y + 80, 230, 120, col("#160a22"))
    far.poly([(x - 200, y + 20), (x - 140, y - 90), (x - 90, y + 10)], col("#160a22"))
    far.poly([(x - 20, y - 20), (x + 20, y - 100), (x + 50, y - 10)], col("#160a22"))
    far.glow(x + 120, y + 40, 60, "#ffb020", 230)
    far.ell(x + 120, y + 40, 16, 9, col("#ffd84a"))
    far.rect(x + 118, y + 32, x + 122, y + 48, col("#1a0a04"))
    near = Canvas(W, H, wrap_x=True)
    near.rect(-10, 600, W + 10, H, col("#2a1204"))
    for x in (140, 520, 900, 1190):
        near.poly([(x - 190, 610), (x - 80, 540), (x, 520), (x + 90, 545), (x + 200, 610)], col("#c8981c"))
        for _ in range(26):
            near.ell(x + rng.uniform(-150, 150), 590 - rng.uniform(0, 60), 9, 6, col(rng.choice(("#ffd84a", "#f2b82a", "#fff08a"))))
        near.glow(x, 540, 120, "#ffc040", 130)
        gem = rng.choice(("#ff4a6a", "#4ac8ff", "#6aff9a"))
        near.glow(x + 30, 530, 34, gem, 200)
        near.poly([(x + 30, 510), (x + 42, 528), (x + 30, 548), (x + 18, 528)], col(gem))
    return sky, far, near


# ---------------------------------------------------------------- floor ornaments
def o_books(c, rng, x, b, p):
    y = b
    for w, base in ((52, p[0]), (44, p[1]), (50, p[2])):
        c.rect(x - w / 2, y - 14, x + w / 2, y, col(base), r=2)
        c.rect(x - w / 2 + 3, y - 10, x + w / 2 - 3, y - 7, col("#f0d070", 190))
        y -= 14
    c.ell(x + 6, y - 6, 9, 6, col("#fff4d8"))


def o_potplant(c, rng, x, b, p):
    c.poly([(x - 16, b - 24), (x + 16, b - 24), (x + 12, b), (x - 12, b)], col(p[0]))
    c.rect(x - 19, b - 30, x + 19, b - 22, col(mix(p[0], "#ffffff", 0.2)), r=3)
    for k in range(7):
        a = -3.0 + k * 0.5
        c.ell(x + math.cos(a) * 20, b - 40 + math.sin(a) * 16, 16, 6, col(p[1]))
    c.ell(x, b - 54, 6, 6, col(p[2]))


def o_toyblock(c, rng, x, b, p):
    c.rect(x - 22, b - 40, x + 22, b, col(p[0]), r=4)
    c.rect(x - 18, b - 36, x + 18, b - 31, col("#ffffff", 120), r=2)
    c.rect(x - 14, b - 78, x + 14, b - 40, col(p[1]), r=4)
    c.ell(x, b - 20, 9, 9, col("#ffffff", 220))


def o_fern(c, rng, x, b, p):
    for k in range(9):
        a = -3.1 + k * 0.4
        c.line([(x, b), (x + math.cos(a) * 34, b - 6 + math.sin(a) * 52)], col(p[0]), 4)
        c.ell(x + math.cos(a) * 34, b - 6 + math.sin(a) * 52, 9, 5, col(p[1]))


def o_balloon(c, rng, x, b, p):
    c.line([(x, b), (x + 4, b - 44)], col("#ffffff", 220), 2)
    c.ell(x + 4, b - 62, 16, 20, col(p[0]))
    c.ell(x - 2, b - 68, 4, 6, col("#ffffff", 160))
    c.rect(x - 10, b - 14, x + 10, b, col(p[1]), r=2)


def o_runestone(c, rng, x, b, p):
    c.poly([(x - 16, b), (x - 12, b - 52), (x, b - 64), (x + 12, b - 52), (x + 16, b)], col(p[0]))
    c.line([(x, b - 50), (x, b - 16)], col(p[1]), 3)
    c.line([(x - 8, b - 38), (x, b - 46), (x + 8, b - 38)], col(p[1]), 3)
    c.glow(x, b - 34, 26, p[1], 90)


def o_pixbush(c, rng, x, b, p):
    for dx, dy, w, h in ((-24, 16, 48, 16), (-16, 0, 32, 16), (-8, 32, 16, 16)):
        c.rect(x + dx, b - 32 + dy - 16, x + dx + w, b - 32 + dy - 16 + h, col(p[0]))
    c.rect(x - 8, b - 48, x + 4, b - 44, col(p[1]))


def o_honeypot(c, rng, x, b, p):
    c.ell(x, b - 22, 22, 22, col(p[0]))
    c.rect(x - 14, b - 48, x + 14, b - 38, col(p[1]), r=3)
    c.rect(x - 14, b - 30, x + 14, b - 22, col("#fff0a0"))
    c.poly([(x - 10, b - 48), (x - 4, b - 38), (x + 2, b - 52), (x + 10, b - 48)], col("#f0a818"))


def o_coins(c, rng, x, b, p):
    c.poly([(x - 36, b), (x - 18, b - 20), (x, b - 28), (x + 18, b - 18), (x + 36, b)], col(p[0]))
    for _ in range(12):
        c.ell(x + rng.uniform(-28, 28), b - rng.uniform(2, 20), 7, 4, col(rng.choice((p[0], p[1], "#fff08a"))))
    c.poly([(x + 8, b - 40), (x + 16, b - 28), (x + 8, b - 14), (x, b - 28)], col(p[2]))


def o_lamp_tall(c, rng, x, b, p):
    A.o_post_lamp(c, rng, x, b, p)


def o_stripe_tent(c, rng, x, b, p):
    c.poly([(x - 26, b), (x - 18, b - 34), (x, b - 56), (x + 18, b - 34), (x + 26, b)], col(p[0]))
    for k in range(-1, 2):
        c.poly([(x + k * 12 - 4, b), (x + k * 8 - 3, b - 44), (x + k * 8 + 3, b - 44), (x + k * 12 + 4, b)], col(p[1]))
    c.line([(x, b - 56), (x, b - 70)], col(p[1]), 2)
    c.poly([(x, b - 70), (x + 14, b - 65), (x, b - 60)], col("#ffe05a"))


# ---------------------------------------------------------------- the ten worlds
A.WORLDS = [
    dict(name="library", wall=wall_books, scene=scene_library, fade=(0.05, 0.15),
         cap=lambda r: A.cap_flat(r, "#7a1c2c", "#d8a838", "#2a0810", None, "planks"),
         under=("#3a1c0a", True), spike=("#3a2410", "#e8b830", "#ff6a6a", None),
         decor=[(o_books, ("#a83a3a", "#3a6aa8", "#c89a2a")), (A.o_candle, ("#c89a2a", "#ffc860")), (o_books, ("#3a8a5a", "#7a3a8a", "#a8582a")), (A.o_vase, ("#3a6aa8", "#e8b830"))],
         hang=("lamp", "#4a2e16", "#9aff9a")),
    dict(name="greenhouse", wall=wall_ivy, scene=scene_greenhouse, fade=(0.1, 0.12),
         cap=lambda r: A.cap_grass(r, "#2e7a3a", "#4aa850", "#9ae070", ("#ff6a8a", "#ffe45c", "#ffffff"), 120),
         under=("#8a8a70", True), spike=("#1a4a1a", "#58d058", "#ffe0f0", None),
         decor=[(o_potplant, ("#c8683a", "#3a9a4a", "#ff6a8a")), (A.o_flowers, ("#3f8f3a", "#ff8ac0", "#fff0a0")), (o_potplant, ("#d87a48", "#2e8a3e", "#ffe45c")), (o_fern, ("#2e7a32", "#4aa850"))],
         hang=("vine", "#3a9a4a", "#ff8ac0")),
    dict(name="toyroom", wall=wall_toy, scene=scene_toyroom, fade=(0.05, 0.1),
         cap=lambda r: A.cap_flat(r, "#c89a5a", "#f0c878", "#6a4420", None, "planks"),
         under=("#6a4420", True), spike=("#4a4a5a", "#d0d4e0", "#ff4a4a", None),
         decor=[(o_toyblock, ("#e8403a", "#3a78e8")), (o_balloon, ("#f2c230", "#3ab860")), (o_toyblock, ("#3ab860", "#f08a2a")), (o_balloon, ("#a050d8", "#e8403a"))],
         hang=("orb", "#aab4d0", "#ff8ac0")),
    dict(name="prehistoric", wall=wall_fossil, scene=scene_prehistoric, fade=(0.1, 0.2),
         cap=lambda r: A.cap_grass(r, "#4a6a24", "#6a8a34", "#a8c860", ("#ff9a3a", "#ffe45c"), 100),
         under=("#4a3820", False), spike=("#4a3a20", "#e8dcb0", "#fffbe8", None),
         decor=[(o_fern, ("#2e5a28", "#4a8a38")), (A.o_rock, ("#8a7a5a", "#b8a884")), (o_fern, ("#3a6a2a", "#5a9a42")), (A.o_rock, ("#7a6a4a", "#a89874"))],
         hang=("vine", "#4a7a2a", "#c8e060")),
    dict(name="carnival", wall=wall_tent, scene=scene_carnival, fade=(0.0, 0.08),
         cap=lambda r: A.cap_flat(r, "#e8403a", "#ffd0c8", "#6a1018", "#f8f0e0", "tiles"),
         under=("#6a1018", True), spike=("#6a0a2a", "#ff4a8a", "#ffffff", "#ff4a8a"),
         decor=[(o_stripe_tent, ("#d8303c", "#f8f0e0")), (o_balloon, ("#ff5a8a", "#ffe05a")), (o_stripe_tent, ("#3a78e8", "#f8f0e0")), (o_balloon, ("#5ae8ff", "#ff5a8a"))],
         hang=("orb", "#3a2a5a", "#ff5a8a")),
    dict(name="lanterns", wall=wall_tiles, scene=scene_lanterns, fade=(0.05, 0.1),
         cap=lambda r: A.cap_flat(r, "#4a5666", "#8a9ab0", "#1a2230", "#c84030", "tiles"),
         under=("#1a2230", True), spike=("#2a1210", "#c84030", "#ffd870", "#ff6a3a"),
         decor=[(A.o_lanternstone, ("#7a8290", "#ff6a3a")), (A.o_post_lamp, ("#3a1818", "#ff5a3a")), (A.o_lanternstone, ("#6a7280", "#ffb040")), (A.o_vase, ("#c84030", "#f2c230"))],
         hang=("lamp", "#3a1818", "#ff4a3a")),
    dict(name="fjord", wall=wall_fjord, scene=scene_fjord, fade=(0.1, 0.12),
         cap=lambda r: A.cap_grass(r, "#3a6a6a", "#5a9a8a", "#d8f0f0", ("#ffffff", "#c8ecff"), 80),
         under=("#2a3a4a", False), spike=("#1a2028", "#8a98a8", "#e8f4ff", None),
         decor=[(o_runestone, ("#6a7a8a", "#6ae8ff")), (A.o_pine, ("#4a3020", "#2a5a4a", "#f0fcff")), (o_runestone, ("#5a6a7a", "#9ad8f0")), (A.o_barrel, ("#3a2410", "#7a5028"))],
         hang=("icicle", "#9acce0", "#9ad8ff")),
    dict(name="pixel", wall=wall_pixel, scene=scene_pixel, fade=(0.0, 0.0),
         cap=lambda r: A.cap_flat(r, "#3aa84a", "#a8f070", "#1a5a2a", None, "tiles"),
         under=("#1a5a2a", True), spike=("#0a0a28", "#40d0ff", "#ffffff", None),
         decor=[(o_pixbush, ("#58c85a", "#d8f8a0")), (A.o_crate, ("#8a2a14", "#f08a4a")), (o_pixbush, ("#3aa84a", "#d8f8a0")), (A.o_crate, ("#2a4ab8", "#6a9aff"))],
         hang=("orb", "#8a8aa8", "#ffe85a")),
    dict(name="hive", wall=wall_honey, scene=scene_hive, fade=(0.1, 0.15),
         cap=lambda r: A.cap_flat(r, "#e8a010", "#ffe070", "#6a3a06", "#fff0a0", "sparkle"),
         under=("#8a5008", False), spike=("#3a2000", "#e8a010", "#fff0a0", None),
         decor=[(o_honeypot, ("#c8780c", "#8a5008")), (A.o_flowers, ("#6a8a2a", "#fff0a0", "#e8a010")), (o_honeypot, ("#e8a010", "#8a5008")), (A.o_flowers, ("#6a8a2a", "#ffb0d0", "#fff0a0"))],
         hang=("icicle", "#f0a818", "#ffd860")),
    dict(name="hoard", wall=wall_hoard, scene=scene_hoard, fade=(0.0, 0.1),
         cap=lambda r: A.cap_flat(r, "#3a2050", "#e8c040", "#10061c", None, "pebbles"),
         under=("#1a0c2a", True), spike=("#10061c", "#a060e0", "#ffe880", "#c080ff"),
         decor=[(o_coins, ("#d8a82a", "#f2c230", "#ff4a6a")), (A.o_chest, ("#5a3a1a", "#f2c230", "#ffd84a")), (o_coins, ("#c8981c", "#f2c230", "#4ac8ff")), (A.o_candle, ("#d8a838", "#ffb040"))],
         hang=("chandelier", "#c8981c", "#ffc060")),
]

if __name__ == "__main__":
    os.makedirs(M.OUT, exist_ok=True)
    for w in [int(a) for a in sys.argv[1:]] or range(1, 11):
        A.make(w)
        print("world", w, "->", A.BASE + w)
