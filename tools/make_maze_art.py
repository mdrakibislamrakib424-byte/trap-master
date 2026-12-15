#!/usr/bin/env python3
"""Art of the maze levels: ten separate worlds, one per level (1-10).

Writes assets/art/maze/<level>_<part>.png:
  wall      384x384  4x4 cells of rock, repeats in both directions
  cap       384x64   the floor surface, drawn from 16 px above a cell (2x scale)
  under     384x32   trim under a ceiling
  spike_u/d/l/r 96x96
  sky       1280x720 still picture behind everything
  far, near 1280x720 silhouettes that scroll, repeat sideways
  decor     384x96   four floor ornaments
  hang      96x192   a lamp or ornament hanging from a ceiling

usage: python3 tools/make_maze_art.py [level ...]
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "maze")
W, H = 1280, 720
SS = 2  # supersampling


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def col(h, a=255):
    return rgb(h) + (a,)


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return "#%02x%02x%02x" % tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


class Canvas:
    """Supersampled drawing surface in final pixels; `wrap` repeats shapes over the edges."""

    def __init__(self, w, h, wrap_x=False, wrap_y=False):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        self.ox = (-w, 0, w) if wrap_x else (0,)
        self.oy = (-h, 0, h) if wrap_y else (0,)

    def _layer(self, fn):
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for dx in self.ox:
            for dy in self.oy:
                fn(d, dx, dy)
        self.im.alpha_composite(layer)

    def poly(self, pts, fill):
        self._layer(lambda d, x, y: d.polygon([((p[0] + x) * SS, (p[1] + y) * SS) for p in pts], fill=fill))

    def line(self, pts, fill, width=1):
        self._layer(lambda d, x, y: d.line([((p[0] + x) * SS, (p[1] + y) * SS) for p in pts],
                                           fill=fill, width=max(1, int(width * SS)), joint="curve"))

    def ell(self, cx, cy, rx, ry, fill):
        self._layer(lambda d, x, y: d.ellipse([(cx - rx + x) * SS, (cy - ry + y) * SS,
                                               (cx + rx + x) * SS, (cy + ry + y) * SS], fill=fill))

    def rect(self, x0, y0, x1, y1, fill, r=0):
        self._layer(lambda d, x, y: d.rounded_rectangle([(x0 + x) * SS, (y0 + y) * SS, (x1 + x) * SS, (y1 + y) * SS],
                                                        radius=r * SS, fill=fill))

    def glow(self, cx, cy, radius, color, strength=200):
        g = radial(int(radius * 2 * SS), color, strength)
        for dx in self.ox:
            for dy in self.oy:
                paste_over(self.im, g, int((cx + dx - radius) * SS), int((cy + dy - radius) * SS))

    def paste(self, image):
        paste_over(self.im, image, 0, 0)

    def done(self):
        return self.im.resize((self.w, self.h), Image.LANCZOS)


def paste_over(base, top, x, y):
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    layer.paste(top, (x, y))
    base.alpha_composite(layer)


def radial(size, color, strength):
    y, x = np.mgrid[0:size, 0:size]
    d = np.hypot(x - size / 2.0, y - size / 2.0) / (size / 2.0)
    a = (np.clip(1.0 - d, 0, 1) ** 2 * strength).astype(np.uint8)
    out = np.zeros((size, size, 4), np.uint8)
    out[..., :3] = rgb(color)
    out[..., 3] = a
    return Image.fromarray(out, "RGBA")


def gradient(w, h, stops):
    ys = np.linspace(0, 1, h)
    out = np.zeros((h, w, 4), np.uint8)
    for i in range(3):
        out[..., i] = np.interp(ys, [s[0] for s in stops], [rgb(s[1])[i] for s in stops])[:, None]
    out[..., 3] = 255
    return Image.fromarray(out, "RGBA")


def ridge(rng, base, amp, peaks, jag=0.0):
    """Outline of a range of hills that repeats every W pixels."""
    pts = []
    phases = [(k, rng.random() * 6.28, rng.random() * 0.6 + 0.4) for k in (peaks, peaks * 2 + 1, peaks * 5 + 2)]
    for x in range(-8, W + 16, 8):
        v = 0.0
        for i, (k, ph, a) in enumerate(phases):
            v += a * math.sin(x / W * 6.283 * k + ph) / (i * 1.7 + 1)
        j = rng.uniform(-jag, jag) if 0 < x < W else 0.0
        pts.append((x, base - amp * (v * 0.5 + 0.6) + j))
    return pts + [(W + 16, H + 10), (-8, H + 10)]


def peaks(rng, base, lo, hi, n):
    """Sharp mountains spread over one period; returns (polygon, tip) pairs."""
    out = []
    for i in range(n):
        x = (i + rng.uniform(0.2, 0.8)) * W / n
        h = rng.uniform(lo, hi)
        half = h * rng.uniform(0.75, 1.1)
        out.append(([(x - half, base), (x - half * 0.45, base - h * 0.6), (x - half * 0.3, base - h * 0.55),
                     (x, base - h), (x + half * 0.25, base - h * 0.68), (x + half * 0.42, base - h * 0.62),
                     (x + half, base)], (x, base - h, half, h)))
    return out


def stars(c, rng, n, color="#ffffff", ymax=420):
    for _ in range(n):
        x, y = rng.uniform(0, W), rng.uniform(0, ymax)
        r = rng.choice((0.7, 0.9, 1.2, 1.8))
        c.ell(x, y, r, r, col(color, rng.randint(90, 220)))


def cloud(c, rng, x, y, s, color, alpha):
    lay = Canvas(W, H, wrap_x=True)
    for _ in range(9):
        dx = rng.uniform(-1.6, 1.6) * s
        r = rng.uniform(0.45, 0.85) * s * (1.0 - abs(dx) / (s * 2.6))
        lay.ell(x + dx, y - r * 0.4, r, r * 0.8, col(color))
    lay.rect(x - s * 1.6, y - s * 0.28, x + s * 1.6, y + s * 0.18, col(color), r=s * 0.2)
    im = lay.im
    im.putalpha(im.getchannel("A").point(lambda v: v * alpha // 255))
    c.paste(im)


# ================================================================= textures of walls
def voronoi(size, seeds):
    """Toroidal Voronoi: (nearest id, distance gap to the second, offset to the own seed)."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    best = np.full((size, size), 1e9, np.float32)
    second = best.copy()
    ident = np.zeros((size, size), np.int32)
    ox = np.zeros((size, size), np.float32)
    oy = ox.copy()
    for i, (sx, sy) in enumerate(seeds):
        dx = (x - sx + size / 2) % size - size / 2
        dy = (y - sy + size / 2) % size - size / 2
        d = np.hypot(dx, dy)
        near = d < best
        second = np.where(near, best, np.minimum(second, d))
        ident[near] = i
        ox[near] = dx[near]
        oy[near] = dy[near]
        best = np.minimum(best, d)
    return ident, second - best, ox, oy


def noise(size, rng, cell, amp):
    n = size // cell
    a = np.array([[rng.uniform(-1, 1) for _ in range(n)] for _ in range(n)], np.float32)
    big = np.tile(a, (3, 3))
    im = Image.fromarray(((big + 1) * 127.5).astype(np.uint8), "L").resize((size * 3, size * 3), Image.BICUBIC)
    return (np.asarray(im, np.float32)[size:size * 2, size:size * 2] / 127.5 - 1.0) * amp


def stones(rng, colors, mortar, n=6, gap=7.0, bevel=26.0, jitter=0.33, facet=False):
    size = 384
    step = size / n
    seeds = [((i + 0.5 + (j % 2) * 0.5 + rng.uniform(-jitter, jitter)) * step % size,
              (j + 0.5 + rng.uniform(-jitter, jitter)) * step) for j in range(n) for i in range(n)]
    ident, edge, ox, oy = voronoi(size, seeds)
    base = np.array([rgb(rng.choice(colors)) for _ in seeds], np.float32)[ident]
    r = step * 0.62
    if facet:
        ang = np.floor((np.arctan2(oy, ox) + 3.1416) / 1.0472)
        light = np.choose((ang.astype(np.int32) % 6), [-22.0, -8.0, 26.0, 40.0, 10.0, -30.0])
    else:
        light = np.clip((-oy * 0.8 - ox * 0.5) / r, -1, 1) * 24.0
    shade = light + noise(size, rng, 8, 7.0) + noise(size, rng, 32, 8.0)
    inner = np.clip((edge - gap) / bevel, 0, 1)
    shade = shade * (0.4 + 0.6 * inner) - (1 - inner) * 14.0
    out = base + shade[..., None]
    t = np.clip((edge - gap * 0.6) / gap, 0, 1)[..., None]
    out = np.array(rgb(mortar), np.float32) * (1 - t) + out * t
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB").convert("RGBA"), edge


def bricks(rng, colors, mortar, bw, bh, gap=5, radius=7):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col(mortar))
    for j in range(384 // bh):
        x = (j % 2) * bw / 2.0
        for i in range(384 // bw):
            base = rng.choice(colors)
            x0, y0 = x + i * bw + gap / 2, j * bh + gap / 2
            x1, y1 = x0 + bw - gap, y0 + bh - gap
            c.rect(x0, y0, x1, y1, col(mix(base, "#000000", 0.28)), r=radius)
            c.rect(x0, y0, x1 - 3, y1 - 5, col(mix(base, "#ffffff", 0.18)), r=radius)
            c.rect(x0 + 3, y0 + 4, x1 - 3, y1 - 5, col(base), r=radius)
            for _ in range(5):
                px, py = rng.uniform(x0 + 8, x1 - 8), rng.uniform(y0 + 8, y1 - 8)
                c.ell(px, py, rng.uniform(1.5, 4), rng.uniform(1.0, 3), col(mix(base, "#000000", 0.2), 170))
    return c


def crack(c, rng, x, y, color, width, steps=5):
    pts = [(x, y)]
    a = rng.uniform(0, 6.28)
    for _ in range(steps):
        a += rng.uniform(-0.9, 0.9)
        x, y = x + math.cos(a) * 13, y + math.sin(a) * 13
        pts.append((x, y))
    c.line(pts, color, width)


def wall_jungle(rng):
    im, _ = stones(rng, ["#5b4030", "#634634", "#52382b", "#6a4d38"], "#2a1b16", n=6)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(16):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        for _ in range(10):
            c.ell(x + rng.uniform(-18, 18), y + rng.uniform(-6, 8), rng.uniform(3, 8), rng.uniform(2, 6),
                  col(rng.choice(("#3f7d2c", "#4f9433", "#356b27")), 215))
    return c.done()


def wall_desert(rng):
    c = bricks(rng, ["#c8823f", "#d18d47", "#bd7838", "#cc8a4c"], "#7c4520", 128, 64)
    for _ in range(7):
        x = rng.randrange(6) * 64 + 32
        y = rng.randrange(6) * 64 + 32
        ink = col("#8a5026", 200)
        kind = rng.randrange(3)
        if kind == 0:
            c.ell(x, y, 11, 11, ink)
            c.ell(x, y, 7, 7, col("#d18d47", 255))
            c.ell(x, y, 3, 3, ink)
        elif kind == 1:
            c.line([(x - 12, y + 9), (x, y - 11), (x + 12, y + 9), (x - 12, y + 9)], ink, 3)
        else:
            for k in (-8, 0, 8):
                c.line([(x - 11, y + k), (x - 4, y + k - 4), (x + 4, y + k + 2), (x + 11, y + k - 2)], ink, 3)
    return c.done()


def wall_snow(rng):
    c = bricks(rng, ["#4f86bd", "#5a92c8", "#4a7db3", "#6aa2d2"], "#2c527e", 96, 96, gap=5, radius=14)
    for j in range(4):
        for i in range(4):
            x = i * 96 + (j % 2) * 48 + rng.uniform(18, 40)
            y = j * 96 + rng.uniform(18, 30)
            c.line([(x, y + 34), (x + 30, y)], col("#ffffff", 75), 9)
            c.line([(x + 18, y + 44), (x + 40, y + 20)], col("#ffffff", 55), 4)
            if rng.random() < 0.4:
                crack(c, rng, x + 20, y + 30, col("#d8f2ff", 110), 1.5, 3)
    return c.done()


def wall_lava(rng):
    im, edge = stones(rng, ["#2c2326", "#342a2c", "#262023", "#3a2c2b"], "#150c0c", n=5, gap=6, bevel=20, jitter=0.4)
    a = np.asarray(im, np.float32)
    mask = np.maximum(noise(384, rng, 64, 2.6), 0)
    mask = np.clip(mask, 0, 1)
    hot = np.clip(1 - edge / 11.0, 0, 1) * mask
    core = np.clip(1 - edge / 4.0, 0, 1) * mask
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - hot[..., None]) + np.array(rgb("#e8420c"), np.float32) * hot[..., None]
    out[..., :3] = out[..., :3] * (1 - core[..., None]) + np.array(rgb("#ffc233"), np.float32) * core[..., None]
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def wall_castle(rng):
    c = bricks(rng, ["#3b3656", "#433d62", "#35304d", "#47406a"], "#17132a", 64, 48, gap=5, radius=5)
    for _ in range(9):
        crack(c, rng, rng.uniform(0, 384), rng.uniform(0, 384), col("#120f20", 200), 2, 3)
    return c.done()


def wall_grave(rng):
    im, _ = stones(rng, ["#4b4f3c", "#555a45", "#424634", "#5b5846"], "#1f2118", n=5, gap=8, jitter=0.42)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(7):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        pts = [(x, y)]
        for _ in range(9):
            x, y = x + rng.uniform(6, 22), y + rng.uniform(-12, 12)
            pts.append((x, y))
        c.line(pts, col("#6e4a2a", 230), 6)
        c.line([(p[0], p[1] - 2) for p in pts], col("#9a6f42", 160), 2)
    for _ in range(26):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(2, 6), rng.uniform(1.5, 4), col("#c0611f", 170))
    return c.done()


def wall_neon(rng):
    c = bricks(rng, ["#141a33", "#171d38", "#11162c", "#1a2140"], "#05070f", 96, 96, gap=4, radius=8)
    for j in range(4):
        for i in range(4):
            x0, y0 = i * 96 + (j % 2) * 48, j * 96
            for px, py in ((12, 12), (84, 12), (12, 84), (84, 84)):
                c.ell(x0 + px, y0 + py, 3, 3, col("#5a689c"))
            kind = rng.randrange(4)
            color = rng.choice(("#19d9ff", "#19d9ff", "#c94bff"))
            if kind == 0:
                pts = [(x0 + 16, y0 + 60), (x0 + 40, y0 + 60), (x0 + 58, y0 + 34), (x0 + 80, y0 + 34)]
                c.line(pts, col(color, 60), 9)
                c.line(pts, col(color, 210), 2.5)
                c.ell(x0 + 80, y0 + 34, 5, 5, col(color))
            elif kind == 1:
                for k in range(4):
                    c.rect(x0 + 24, y0 + 30 + k * 11, x0 + 72, y0 + 35 + k * 11, col("#05070f"), r=2)
            elif kind == 2:
                c.rect(x0 + 30, y0 + 44, x0 + 66, y0 + 52, col(color, 55), r=4)
                c.rect(x0 + 34, y0 + 46, x0 + 62, y0 + 50, col(color, 230), r=2)
    return c.done()


def wall_crystal(rng):
    im, _ = stones(rng, ["#452a68", "#3a2259", "#523176", "#2f1c4a"], "#160b28", n=5, gap=5, bevel=14, jitter=0.45, facet=True)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(8):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        color = rng.choice(("#59e6ff", "#e070ff"))
        c.glow(x, y, 26, color, 120)
        h = rng.uniform(9, 16)
        c.poly([(x, y - h), (x + h * 0.5, y), (x, y + h * 0.7), (x - h * 0.5, y)], col(color, 235))
        c.poly([(x, y - h), (x, y + h * 0.7), (x - h * 0.5, y)], col("#ffffff", 70))
    return c.done()


def wall_ocean(rng):
    im, _ = stones(rng, ["#1f6670", "#25737a", "#1b5a68", "#2b7a75"], "#0b2c3c", n=6, gap=7, bevel=30)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(46):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        r = rng.uniform(2, 6)
        c.ell(x, y, r, r, col("#9fd8c8", 150))
        c.ell(x, y, r * 0.45, r * 0.45, col("#0b2c3c", 200))
    for _ in range(6):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        for k in range(3):
            pts = [(x - 20 + t * 5, y + k * 8 + math.sin(t * 1.4 + k) * 4) for t in range(9)]
            c.line(pts, col("#e2798a", 190), 3.5)
    return c.done()


def wall_temple(rng):
    c = bricks(rng, ["#e6d9bd", "#ded0b2", "#ece2ca", "#d8c9a8"], "#a98a4e", 128, 96, gap=5, radius=4)
    for j in range(4):
        for i in range(3):
            x0, y0 = i * 128 + (j % 2) * 64, j * 96
            for _ in range(2):
                pts = [(x0 + rng.uniform(14, 40), y0 + rng.uniform(14, 80))]
                for _ in range(5):
                    pts.append((pts[-1][0] + rng.uniform(8, 17), pts[-1][1] + rng.uniform(-9, 9)))
                c.line(pts, col("#b9a988", 130), 1.5)
            if (i + j) % 2 == 0:
                cx, cy = x0 + 64, y0 + 48
                gold = col("#c79a2e")
                c.poly([(cx, cy - 20), (cx + 20, cy), (cx, cy + 20), (cx - 20, cy)], gold)
                c.poly([(cx, cy - 12), (cx + 12, cy), (cx, cy + 12), (cx - 12, cy)], col("#e8dcc0"))
                c.ell(cx, cy, 5, 5, gold)
            else:
                c.rect(x0 + 12, y0 + 12, x0 + 116, y0 + 15, col("#c79a2e", 190))
                c.rect(x0 + 12, y0 + 81, x0 + 116, y0 + 84, col("#c79a2e", 190))
    return c.done()


# ================================================================= floor surfaces and ceiling trims
def wavy(rng, y, amp, k):
    ph = rng.random() * 6.28
    return [(x, y + amp * math.sin(x / 384.0 * 6.283 * k + ph) + amp * 0.5 * math.sin(x / 384.0 * 6.283 * (k * 3 + 1)))
            for x in range(-8, 400, 6)]


def band(c, top, bottom_y, fill):
    c.poly(top + [(392, bottom_y), (-8, bottom_y)], fill)


def cap(rng, level):
    """The floor line sits at y = 32 of the 64 px strip."""
    c = Canvas(384, 64, wrap_x=True)
    y = 32
    if level == 1:  # grass
        band(c, wavy(rng, y + 16, 4, 6), y, col("#2f6a22"))
        c.rect(-8, y, 392, y + 14, col("#4f9c2e"))
        c.rect(-8, y, 392, y + 5, col("#8fd64b"))
        for _ in range(110):
            x = rng.uniform(0, 384)
            h = rng.uniform(5, 14)
            c.poly([(x - 2.5, y + 3), (x + rng.uniform(-5, 5), y - h), (x + 2.5, y + 3)],
                   col(rng.choice(("#6fbf36", "#8fd64b", "#559e2c"))))
        for _ in range(7):
            x = rng.uniform(0, 384)
            c.ell(x, y - 3, 3.5, 3.5, col(rng.choice(("#ffe45c", "#ff8fc4", "#ffffff"))))
    elif level == 2:  # sand drifts
        c.rect(-8, y, 392, y + 8, col("#e8b05e"))
        band(c, wavy(rng, y + 13, 3, 4), y + 5, col("#e8b05e"))
        band(c, wavy(rng, y + 1, 2.5, 3), y + 6, col("#ffd98a"))
        for _ in range(90):
            c.ell(rng.uniform(0, 384), rng.uniform(y + 3, y + 14), 1.3, 1.0, col("#a96b2c", 190))
    elif level == 3:  # deep snow
        c.rect(-8, y, 392, y + 11, col("#dcecff"))
        for i in range(20):
            x = i * 19.2 + rng.uniform(-4, 4)
            c.ell(x, y + 10, rng.uniform(9, 14), rng.uniform(7, 11), col("#dcecff"))
        band(c, wavy(rng, y - 3, 2.5, 5), y + 9, col("#ffffff"))
        for _ in range(24):
            c.ell(rng.uniform(0, 384), rng.uniform(y, y + 10), 1.5, 1.5, col("#a9d4ff", 220))
    elif level == 4:  # glowing crust
        c.rect(-8, y, 392, y + 12, col("#3b1d18"))
        for _ in range(26):
            c.glow(rng.uniform(0, 384), y + 4, 16, "#ff7a1a", 160)
        band(c, wavy(rng, y + 1, 2, 7), y + 6, col("#ff6a12"))
        c.line(wavy(rng, y + 1, 2, 7), col("#ffd23f"), 2.5)
        c.rect(-8, y + 9, 392, y + 13, col("#1c0f0f"))
    elif level == 5:  # stone ledge
        c.rect(-8, y, 392, y + 15, col("#0f0c1d"))
        for i in range(8):
            x = i * 48
            c.rect(x + 1, y - 1, x + 47, y + 12, col("#6a619c"), r=3)
            c.rect(x + 3, y, x + 45, y + 3, col("#a89ee0"), r=2)
    elif level == 6:  # withered grass and fallen leaves
        c.rect(-8, y, 392, y + 13, col("#46361c"))
        c.rect(-8, y, 392, y + 5, col("#9a7a30"))
        for _ in range(80):
            x = rng.uniform(0, 384)
            c.line([(x, y + 3), (x + rng.uniform(-7, 7), y - rng.uniform(3, 11))],
                   col(rng.choice(("#c09a3e", "#8f7a35"))), 1.8)
        for _ in range(34):
            x, ly = rng.uniform(0, 384), rng.uniform(y - 1, y + 7)
            c.ell(x, ly, rng.uniform(3, 6), rng.uniform(2, 3.5), col(rng.choice(("#e8741f", "#c4451c", "#e0a32a"))))
    elif level == 7:  # neon rail
        c.rect(-8, y, 392, y + 11, col("#232c55"))
        for i in range(0, 384, 24):
            c.glow(i + 12, y + 2, 17, "#19d9ff", 120)
        c.rect(-8, y, 392, y + 4, col("#6ef3ff"))
        for i in range(0, 384, 32):
            c.rect(i + 4, y + 7, i + 18, y + 10, col("#c94bff"), r=1)
    elif level == 8:  # crystal dust
        c.rect(-8, y, 392, y + 10, col("#6d46a8"))
        c.rect(-8, y, 392, y + 3, col("#c9a6ff"))
        for _ in range(34):
            x, h = rng.uniform(0, 384), rng.uniform(4, 11)
            color = rng.choice(("#7df0ff", "#c59bff", "#ef9bff"))
            c.poly([(x - 4, y + 3), (x - 3, y - h * 0.5), (x, y - h), (x + 3, y - h * 0.5), (x + 4, y + 3)], col(color, 235))
        for _ in range(20):
            c.ell(rng.uniform(0, 384), rng.uniform(y + 4, y + 9), 1.4, 1.4, col("#ffffff", 200))
    elif level == 9:  # coral sand
        c.rect(-8, y, 392, y + 11, col("#d9b98a"))
        band(c, wavy(rng, y, 2.5, 6), y + 6, col("#f4dcae"))
        for _ in range(26):
            x = rng.uniform(0, 384)
            h = rng.uniform(6, 13)
            color = col(rng.choice(("#ff7b8a", "#ff9a5a", "#4fd3a6")))
            c.line([(x, y + 3), (x + rng.uniform(-3, 3), y - h)], color, 3.5)
            c.line([(x, y - h * 0.4), (x + rng.choice((-6, 6)), y - h * 0.8)], color, 2.5)
        for _ in range(14):
            c.ell(rng.uniform(0, 384), y + rng.uniform(4, 9), 3, 2, col("#fff1d6"))
    else:  # gold trim
        c.rect(-8, y, 392, y + 15, col("#8a6418"))
        c.rect(-8, y, 392, y + 11, col("#e8b934"))
        c.rect(-8, y, 392, y + 3, col("#fff0a8"))
        for i in range(0, 384, 32):
            c.poly([(i + 16, y + 4), (i + 22, y + 8), (i + 16, y + 12), (i + 10, y + 8)], col("#a97c1c"))
            c.ell(i + 32, y + 8, 2.5, 2.5, col("#fff3bd"))
    return c.done()


def under(rng, level):
    """Short round trim below a ceiling. Never pointed, so it cannot be taken for a spike."""
    c = Canvas(384, 32, wrap_x=True)
    dark = {1: "#24521c", 2: "#8a4e22", 3: "#bfe0ff", 4: "#9c2a0c", 5: "#0f0c1d",
            6: "#2c3320", 7: "#c94bff", 8: "#1d0f33", 9: "#1c7a5c", 10: "#a97c1c"}[level]
    c.rect(-8, -8, 392, 6, col(dark))
    if level in (5, 7, 10):
        c.rect(-8, 6, 392, 9, col(mix(dark, "#ffffff", 0.3), 220))
        if level == 10:
            for i in range(0, 384, 24):
                c.ell(i + 12, 9, 7, 5, col(dark))
    else:
        for i in range(22):
            x = i * 17.45 + rng.uniform(-4, 4)
            c.ell(x, 5, rng.uniform(7, 11), rng.uniform(3, 8), col(dark))
    return c.done()


# ================================================================= spikes
def spike(level):
    """Two teeth pointing up in a 96x96 picture."""
    looks = {
        1: ("#4a2a14", "#9c6a34", "#f4ead2"),   # thorns
        2: ("#3d1d10", "#a05a2c", "#ffe2b0"),   # bronze
        3: ("#1f4d86", "#7cc4f2", "#ffffff"),   # ice
        4: ("#14080a", "#4a2a30", "#ffae2e"),   # obsidian
        5: ("#14121f", "#a7adc4", "#ffffff"),   # steel
        6: ("#2e2618", "#d8ccaa", "#fffbe8"),   # bone
        7: ("#4a0436", "#ff2fae", "#ffe3f6"),   # neon
        8: ("#06435a", "#2fd6ef", "#eaffff"),   # crystal
        9: ("#4c0b16", "#e2413c", "#ffd9a0"),   # urchin
        10: ("#4a3205", "#d99a12", "#fff6c4"),  # gold
    }
    line, body, tip = looks[level]
    c = Canvas(96, 96)
    if level == 7:
        for i in (0, 1):
            c.glow(i * 48 + 24, 62, 30, "#ff2fae", 150)
    for i in (0, 1):
        x = i * 48
        c.poly([(x + 1, 96), (x + 24, 30), (x + 47, 96)], col(line))
        c.poly([(x + 8, 92), (x + 24, 42), (x + 40, 92)], col(body))
        c.poly([(x + 24, 42), (x + 40, 92), (x + 24, 92)], col(mix(body, "#000000", 0.28)))
        c.poly([(x + 17, 63), (x + 24, 36), (x + 31, 63), (x + 24, 58)], col(tip))
        c.line([(x + 13, 86), (x + 22, 56)], col("#ffffff", 120), 3)
    c.rect(0, 90, 96, 96, col(line))
    return c.done()


# ================================================================= backgrounds
def scene_jungle(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#4fb8e8"), (0.55, "#b8ecd8"), (1, "#e8f6b8")]))
    sky.glow(1040, 90, 210, "#fff8c0", 230)
    sky.ell(1040, 90, 44, 44, col("#fffbe0"))
    for x, y, s in ((190, 100, 46), (560, 60, 34), (860, 170, 30)):
        cloud(sky, rng, x, y, s, "#ffffff", 190)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 420, 170, 3), col("#8fcfae"))
    far.poly(ridge(rng, 500, 130, 4), col("#6cb896"))
    for _ in range(70):
        x, y = rng.uniform(0, W), rng.uniform(400, 500)
        far.ell(x, y, rng.uniform(20, 44), rng.uniform(26, 56), col("#5aa883"))
    near = Canvas(W, H, wrap_x=True)
    for i in range(7):
        x = i * W / 7 + rng.uniform(-40, 40)
        near.poly([(x - 13, H), (x - 7, 150), (x + 7, 150), (x + 16, H)], col("#3f7a5c", 215))
        for _ in range(16):
            near.ell(x + rng.uniform(-80, 80), rng.uniform(60, 190), rng.uniform(30, 62), rng.uniform(22, 42),
                     col(rng.choice(("#35784f", "#44895a")), 235))
        px = x + rng.uniform(40, 130)
        pts = [(px + math.sin(t / 3.0) * 9, t * 22) for t in range(int(rng.uniform(7, 15)))]
        near.line(pts, col("#3f7a4a", 210), 5)
        for p in pts[1::2]:
            near.ell(p[0] + 7, p[1], 9, 5, col("#4f9455", 220))
    near.poly(ridge(rng, 560, 90, 6), col("#3f8a5e"))
    return sky, far, near


def scene_desert(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#5b2a7a"), (0.3, "#d9486a"), (0.62, "#ff9c4a"), (1, "#ffd87a")]))
    sky.glow(380, 250, 300, "#ffd36a", 220)
    sky.ell(380, 250, 92, 92, col("#ffe9a0"))
    for k in range(4):
        sky.rect(270, 272 + k * 19, 490, 276 + k * 19 + k, col("#ff9c4a", 210))
    for x, y in ((800, 110), (1110, 190), (640, 70)):
        sky.rect(x - 130, y, x + 130, y + 9, col("#ffb48a", 130), r=5)
    far = Canvas(W, H, wrap_x=True)
    for x, s in ((250, 190), (480, 125), (930, 230)):
        far.poly([(x - s * 1.25, 500), (x, 500 - s), (x + s * 1.25, 500)], col("#b9546a"))
        far.poly([(x, 500 - s), (x + s * 1.25, 500), (x + s * 0.2, 500)], col("#8f3a5c"))
    far.poly(ridge(rng, 520, 70, 3), col("#d9763e"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 570, 110, 2), col("#b85a2c"))
    for x in (90, 610, 760, 1150):
        base, h = 500 + rng.uniform(-20, 20), rng.uniform(100, 170)
        ink = col("#5a2440")
        near.rect(x - 11, base - h, x + 11, base + 40, ink, r=11)
        for side, at in ((-1, 0.55), (1, 0.72)):
            y = base - h * at
            near.line([(x, y), (x + side * 34, y), (x + side * 34, y - 40)], ink, 15)
            near.ell(x + side * 34, y - 40, 7.5, 7.5, ink)
    return sky, far, near


def scene_snow(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#0d2350"), (0.45, "#2f6aa8"), (1, "#bfe4f4")]))
    stars(sky, rng, 150, ymax=300)
    for color, base, ph in (("#4dffc0", 130, 0.3), ("#7ab8ff", 190, 2.1), ("#c58bff", 95, 4.0)):
        band_ = Canvas(W, H)
        for x in range(0, W, 7):
            y = base + 46 * math.sin(x / 170.0 + ph) + 18 * math.sin(x / 57.0)
            band_.line([(x, y - 60 - 25 * math.sin(x / 31.0 + ph)), (x, y + 14)], col(color, 60), 8)
        sky.paste(band_.im.filter(ImageFilter.GaussianBlur(9)))
    sky.glow(170, 110, 90, "#e8f6ff", 200)
    sky.ell(170, 110, 30, 30, col("#f4fbff"))
    far = Canvas(W, H, wrap_x=True)
    for poly, (x, top, half, h) in peaks(rng, 500, 230, 360, 4):
        far.poly(poly, col("#5a8cc0"))
        far.poly([(x, top), (x + half * 0.25, top + h * 0.32), (x + half * 0.42, top + h * 0.38), (x + half, 500),
                  (x + half * 0.1, 500)], col("#4773a8"))
        far.poly([(x, top), (x - half * 0.3, top + h * 0.45), (x - half * 0.1, top + h * 0.36), (x + 4, top + h * 0.48),
                  (x + half * 0.12, top + h * 0.3), (x + half * 0.25, top + h * 0.32)], col("#eef8ff"))
    far.rect(-8, 495, W + 8, H, col("#8fbfe0"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 560, 90, 3), col("#d4ecfb"))
    for i in range(16):
        x = i * W / 16 + rng.uniform(-30, 30)
        base, h = rng.uniform(480, 530), rng.uniform(100, 190)
        near.rect(x - 5, base - 10, x + 5, base + 30, col("#24425c"))
        for k in range(4):
            y = base - k * h * 0.22
            half = h * (0.32 - k * 0.055)
            near.poly([(x - half, y), (x, y - h * 0.34), (x + half, y)], col("#2f5d78"))
            near.poly([(x - half * 0.5, y - h * 0.17), (x, y - h * 0.34), (x + half * 0.5, y - h * 0.17),
                       (x, y - h * 0.21)], col("#e6f5ff", 235))
    return sky, far, near


def scene_lava(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#14060c"), (0.45, "#56131a"), (0.75, "#a3301a"), (1, "#ee7a1e")]))
    for _ in range(26):
        cloud(sky, rng, rng.uniform(0, W), rng.uniform(20, 190), rng.uniform(34, 70), "#1c0a10", 150)
    far = Canvas(W, H, wrap_x=True)
    for x, h, s in ((330, 330, 1.0), (940, 250, 0.8)):
        top = 510 - h
        far.glow(x, top - 10, 150 * s, "#ff7a1a", 230)
        far.poly([(x - 330 * s, 510), (x - 52 * s, top), (x + 52 * s, top), (x + 340 * s, 510)], col("#3a1218"))
        far.ell(x, top, 52 * s, 11, col("#ffb23a"))
        for side in (-1, 0.25, 1):
            pts = [(x + side * 30 * s, top + 4)]
            for k in range(1, 9):
                pts.append((x + side * 30 * s + side * k * 17 * s + rng.uniform(-14, 14), top + k * h / 9.0))
            far.line(pts, col("#ff5a12", 90), 15)
            far.line(pts, col("#ff9424"), 5)
    far.poly(ridge(rng, 530, 70, 5, 10), col("#2a0d12"))
    near = Canvas(W, H, wrap_x=True)
    for poly, _ in peaks(rng, 520, 90, 200, 7):
        near.poly(poly, col("#170a0e"))
    near.rect(-8, 488, W + 8, H, col("#c93a0e"))
    near.poly(ridge(rng, 505, 12, 9), col("#ff7a18"))
    for _ in range(46):
        near.ell(rng.uniform(0, W), rng.uniform(495, 540), rng.uniform(10, 34), rng.uniform(3, 7), col("#ffd03a", 200))
    return sky, far, near


def scene_castle(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#0b0722"), (0.5, "#35165a"), (1, "#8a2f6a")]))
    stars(sky, rng, 200)
    sky.glow(900, 140, 270, "#ff3b4a", 190)
    sky.ell(900, 140, 88, 88, col("#e8434a"))
    for dx, dy, r in ((-30, -20, 19), (25, 12, 26), (-8, 42, 11), (38, -34, 9)):
        sky.ell(900 + dx, 140 + dy, r, r, col("#c22c3e"))
    for x, y, s in ((760, 190, 30), (1060, 90, 26), (240, 120, 40)):
        cloud(sky, rng, x, y, s, "#1a0c34", 205)
    far = Canvas(W, H, wrap_x=True)
    ink = col("#2a1550")
    far.poly(ridge(rng, 520, 80, 3), ink)
    for x, w, h in ((180, 46, 250), (250, 76, 180), (330, 40, 310), (400, 60, 210), (850, 52, 230), (930, 96, 160), (1030, 42, 280)):
        far.rect(x - w / 2, 500 - h, x + w / 2, 520, ink)
        far.poly([(x - w * 0.72, 500 - h), (x, 500 - h - w * 1.35), (x + w * 0.72, 500 - h)], ink)
        for k in range(int(h // 56)):
            if rng.random() < 0.7:
                far.rect(x - 5, 500 - h + 24 + k * 50, x + 5, 500 - h + 42 + k * 50, col("#ffc24a"), r=5)
    near = Canvas(W, H, wrap_x=True)
    dark = col("#150a2c")
    for x0 in range(0, W, 320):
        near.rect(x0, 420, x0 + 210, H, dark)
        for k in range(0, 210, 42):
            near.rect(x0 + k, 398, x0 + k + 24, 424, dark)
        for k in (50, 130):
            near.ell(x0 + k, 468, 17, 17, col("#341a60"))
            near.rect(x0 + k - 17, 468, x0 + k + 17, H, col("#341a60"))
    near.rect(-8, 500, W + 8, H, dark)
    for _ in range(11):
        x, y, s = rng.uniform(0, W), rng.uniform(60, 330), rng.uniform(9, 18)
        near.poly([(x, y), (x - s, y - s * 0.7), (x - s * 2.4, y - s * 0.2), (x - s * 1.6, y + s * 0.1),
                   (x - s, y + s * 0.5), (x, y + s * 0.3), (x + s, y + s * 0.5), (x + s * 1.6, y + s * 0.1),
                   (x + s * 2.4, y - s * 0.2), (x + s, y - s * 0.7)], col("#10061f"))
    return sky, far, near


def dead_tree(c, rng, x, y, angle, length, width, color):
    if length < 14:
        return
    nx, ny = x + math.cos(angle) * length, y + math.sin(angle) * length
    c.line([(x, y), (nx, ny)], color, width)
    c.ell(nx, ny, width * 0.45, width * 0.45, color)
    for side in (-1, 1):
        dead_tree(c, rng, nx, ny, angle + side * rng.uniform(0.35, 0.75), length * rng.uniform(0.62, 0.78), width * 0.66, color)


def scene_grave(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#1c2a35"), (0.45, "#4c6354"), (0.8, "#b59a4c"), (1, "#e0a045")]))
    sky.glow(240, 140, 240, "#ffe08a", 190)
    sky.ell(240, 140, 70, 70, col("#ffeeb0"))
    for x, y, s in ((380, 165, 36), (880, 80, 48), (1140, 200, 30)):
        cloud(sky, rng, x, y, s, "#26382f", 175)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 500, 150, 3), col("#40594a"))
    hx = 820
    ink = col("#24342c")
    far.rect(hx - 70, 262, hx + 70, 380, ink)
    far.poly([(hx - 92, 268), (hx, 178), (hx + 92, 268)], ink)
    far.rect(hx + 45, 190, hx + 95, 380, ink)
    far.poly([(hx + 34, 195), (hx + 70, 128), (hx + 108, 195)], ink)
    for wx, wy in ((-44, 290), (8, 290), (-44, 336), (60, 225)):
        far.rect(hx + wx, wy, hx + wx + 18, wy + 26, col("#ffb23a"), r=6)
    far.poly(ridge(rng, 540, 80, 5), col("#2f4438"))
    near = Canvas(W, H, wrap_x=True)
    dark = col("#17211b")
    for x in (130, 560, 1080):
        dead_tree(near, rng, x, 520, -1.57 + rng.uniform(-0.12, 0.12), 118, 26, dark)
    near.poly(ridge(rng, 545, 55, 4), dark)
    for i in range(17):
        x = i * W / 17 + rng.uniform(-20, 20)
        base, h = rng.uniform(486, 505), rng.uniform(34, 66)
        if i % 3 == 0:
            near.rect(x - 6, base - h, x + 6, base + 40, dark)
            near.rect(x - 20, base - h + 14, x + 20, base - h + 26, dark)
        else:
            near.rect(x - 18, base - h, x + 18, base + 40, dark, r=18)
    for x in (340, 750, 935):
        near.glow(x, 480, 36, "#ff9a1f", 120)
        for dx in (-13, 0, 13):
            near.ell(x + dx * 0.6, 484, 11, 13, col("#b05c1c"))
        near.rect(x - 2, 468, x + 2, 474, col("#4c6a22"))
        for sx in (-7, 7):
            near.poly([(x + sx - 4, 483), (x + sx, 476), (x + sx + 4, 483)], col("#2a1204"))
        near.poly([(x - 9, 489), (x, 494), (x + 9, 489), (x, 496)], col("#2a1204"))
    return sky, far, near


def scene_neon(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#050418"), (0.5, "#1d0b46"), (0.8, "#5c1a70"), (1, "#c2378a")]))
    stars(sky, rng, 90, "#bfe0ff", 260)
    sky.glow(960, 190, 260, "#ff4fa0", 150)
    sky.ell(960, 190, 96, 96, col("#ff7ab0"))
    for k in range(7):
        sky.rect(850, 188 + k * 15, 1070, 190 + k * 15 + k * 1.3, col("#38105c"))
    far = Canvas(W, H, wrap_x=True)
    near = Canvas(W, H, wrap_x=True)
    for c, color, lo, hi, wmin, wmax, lit in ((far, "#2a1a62", 110, 320, 50, 100, 0.30), (near, "#0d0b2a", 60, 190, 70, 130, 0.22)):
        x = 0.0
        while x < W - 20:
            w = min(rng.uniform(wmin, wmax), W - x)
            h = rng.uniform(lo, hi)
            top = 505 - h
            c.rect(x + 3, top, x + w - 3, H, col(color))
            if rng.random() < 0.5:
                c.rect(x + w * 0.45, top - 30, x + w * 0.5, top, col(color))
                c.ell(x + w * 0.475, top - 32, 3.5, 3.5, col("#ff3b6a"))
            window = rng.choice(("#52e8ff", "#ffd45c", "#ff62c0"))
            for wy in range(int(top) + 10, 500, 19):
                for wx in range(int(x) + 11, int(x + w) - 12, 15):
                    if rng.random() < lit:
                        c.rect(wx, wy, wx + 6, wy + 9, col(window, 225))
            c.rect(x + 3, top, x + w - 3, top + 3, col(rng.choice(("#19d9ff", "#c94bff", "#ff2fae"))))
            x += w + rng.uniform(2, 24)
    near.rect(-8, 500, W + 8, H, col("#090720"))
    near.rect(-8, 500, W + 8, 504, col("#19d9ff"))
    return sky, far, near


def crystal_shard(c, x, y, h, w, angle, color, alpha=255):
    dx, dy = math.sin(angle), -math.cos(angle)
    px, py = -dy, dx
    tip = (x + dx * h, y + dy * h)
    a, b = (x + px * w / 2, y + py * w / 2), (x - px * w / 2, y - py * w / 2)
    sa = (x + dx * h * 0.76 + px * w / 2, y + dy * h * 0.76 + py * w / 2)
    sb = (x + dx * h * 0.76 - px * w / 2, y + dy * h * 0.76 - py * w / 2)
    c.poly([a, sa, tip, sb, b], col(color, alpha))
    c.poly([(x, y), (x + dx * h * 0.76, y + dy * h * 0.76), tip, sa, a], col(mix(color, "#ffffff", 0.25), alpha))


def scene_crystal(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#150b30"), (0.5, "#2b1a58"), (1, "#14405e")]))
    for x, y, r, color in ((260, 260, 300, "#8a3fd0"), (900, 380, 360, "#1fa7b8"), (640, 90, 220, "#5a48d8")):
        sky.glow(x, y, r, color, 150)
    stars(sky, rng, 110, "#c8f4ff", 560)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 540, 90, 4, 16), col("#2c1c58"))
    for i in range(9):
        x = i * W / 9 + rng.uniform(-40, 40)
        color = rng.choice(("#5b3aa8", "#2f6fa8", "#7a3a9c"))
        far.glow(x, 430, 100, color, 130)
        for k in range(4):
            crystal_shard(far, x + (k - 1.5) * 22, 500, rng.uniform(90, 260), rng.uniform(24, 44), (k - 1.5) * 0.22, color, 215)
    for i in range(14):
        x = i * W / 14 + rng.uniform(-30, 30)
        h = rng.uniform(50, 180)
        far.poly([(x - 34, -5), (x - 9, h * 0.8), (x, h), (x + 11, h * 0.7), (x + 36, -5)], col("#231447"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 560, 60, 6, 12), col("#170d32"))
    for i in range(6):
        x = i * W / 6 + rng.uniform(-60, 60)
        color = ("#2fb8d8", "#b04ae0", "#4f7cff")[i % 3]
        near.glow(x, 470, 90, color, 170)
        for k in range(3):
            crystal_shard(near, x + (k - 1) * 20, 500, rng.uniform(55, 120), rng.uniform(18, 30), (k - 1) * 0.45, color, 240)
    return sky, far, near


def scene_ocean(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#6fe0ee"), (0.3, "#2aa6cc"), (0.7, "#145c94"), (1, "#0a3564")]))
    rays = Canvas(W, H)
    for x in (80, 290, 520, 800, 1040, 1200):
        w = rng.uniform(30, 90)
        rays.poly([(x, -10), (x + w, -10), (x + w + 210, 620), (x + 130, 620)], col("#d8fff6", 46))
    sky.paste(rays.im.filter(ImageFilter.GaussianBlur(14)))
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 530, 130, 3, 8), col("#186a94"))
    ruin = col("#155880")
    for x, h in ((200, 220), (270, 170), (340, 250), (900, 190), (975, 130)):
        far.rect(x - 17, 480 - h, x + 17, 520, ruin)
        far.rect(x - 27, 468 - h, x + 27, 486 - h, ruin)
    far.rect(174, 232, 300, 254, ruin)
    for _ in range(5):
        fx, fy, d = rng.uniform(0, W), rng.uniform(80, 340), rng.choice((-1, 1))
        for _ in range(rng.randint(4, 8)):
            x, y = fx + rng.uniform(-70, 70), fy + rng.uniform(-34, 34)
            far.ell(x, y, 13, 6, col("#0f4a74", 190))
            far.poly([(x - d * 11, y), (x - d * 22, y - 7), (x - d * 22, y + 7)], col("#0f4a74", 190))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 565, 75, 5, 6), col("#0b3b58"))
    for i in range(20):
        x = i * W / 20 + rng.uniform(-24, 24)
        h, ph = rng.uniform(80, 250), rng.uniform(0, 6.28)
        color = rng.choice(("#127a68", "#0f6458", "#1d8a5c"))
        pts = [(x + math.sin(t * 0.55 + ph) * 14, 520 - t * h / 12.0) for t in range(13)]
        near.line(pts, col(color), 9)
        for t in range(2, 12, 2):
            near.ell(pts[t][0] + (10 if t % 4 else -10), pts[t][1], 11, 5, col(color))
    for x in (160, 520, 820, 1130):
        color = col(rng.choice(("#c2516e", "#c8743c", "#8a52a8")))
        dead_tree(near, rng, x, 512, -1.57, 46, 15, color)
    return sky, far, near


def scene_temple(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#4f8fe0"), (0.45, "#a8d4f6"), (0.75, "#ffe8b0"), (1, "#ffc86a")]))
    rays = Canvas(W, H)
    for k in range(20):
        a = k / 20.0 * 6.283
        rays.poly([(640, 190), (640 + math.cos(a) * 900, 190 + math.sin(a) * 900),
                   (640 + math.cos(a + 0.12) * 900, 190 + math.sin(a + 0.12) * 900)], col("#fff6c8", 52))
    sky.paste(rays.im.filter(ImageFilter.GaussianBlur(5)))
    sky.glow(640, 190, 260, "#fff0a0", 240)
    sky.ell(640, 190, 66, 66, col("#fffbe0"))
    far = Canvas(W, H, wrap_x=True)
    for x, y, s in ((230, 300, 1.0), (1000, 230, 0.72), (660, 400, 0.55)):
        far.poly([(x - 140 * s, y), (x + 140 * s, y), (x + 60 * s, y + 70 * s), (x + 10 * s, y + 130 * s),
                  (x - 50 * s, y + 76 * s)], col("#b08a70"))
        far.rect(x - 146 * s, y - 12 * s, x + 146 * s, y + 4 * s, col("#8fbf6a"), r=6 * s)
        for k in (-84, -42, 0, 42, 84):
            far.rect(x + (k - 9) * s, y - 102 * s, x + (k + 9) * s, y - 8 * s, col("#e8d6b4"))
        far.rect(x - 108 * s, y - 118 * s, x + 108 * s, y - 100 * s, col("#d8b46a"))
        far.poly([(x - 118 * s, y - 116 * s), (x, y - 180 * s), (x + 118 * s, y - 116 * s)], col("#e8b040"))
        far.ell(x, y - 186 * s, 9 * s, 9 * s, col("#fff0a0"))
    near = Canvas(W, H, wrap_x=True)
    for i in range(22):
        cloud(near, rng, i * W / 22 + rng.uniform(-30, 30), rng.uniform(462, 520), rng.uniform(36, 62),
              rng.choice(("#ffffff", "#fff1d8", "#ffe2bc")), 240)
    near.rect(-8, 505, W + 8, H, col("#ffe8c4"))
    for x in (110, 470, 810, 1180):
        h = rng.uniform(150, 260)
        near.rect(x - 22, 500 - h, x + 22, 505, col("#f4e6c4", 225))
        for k in (-11, 0, 11):
            near.rect(x + k - 2.5, 512 - h, x + k + 2.5, 495, col("#c8b088", 200))
        near.rect(x - 32, 482 - h, x + 32, 502 - h, col("#d8a832", 235), r=4)
    return sky, far, near


# ================================================================= ornaments
def decor(rng, level):
    """Four soft ornaments standing on the floor (bottom of each 96x96 frame)."""
    c = Canvas(384, 96)
    for f in range(4):
        x, b = f * 96 + 48, 96
        if level == 1:
            if f < 2:
                for _ in range(13):
                    dx = rng.uniform(-24, 24)
                    c.ell(x + dx, b - rng.uniform(6, 26), rng.uniform(9, 16), rng.uniform(7, 13),
                          col(rng.choice(("#2f7a3a", "#3f8f44", "#55a84a"))))
                for _ in range(5):
                    c.ell(x + rng.uniform(-22, 22), b - rng.uniform(10, 28), 3, 3, col("#ff5a6a" if f else "#ffe45c"))
            else:
                for dx, s in ((-14, 1.0), (13, 0.65)):
                    c.rect(x + dx - 4 * s, b - 24 * s, x + dx + 4 * s, b, col("#f0e2c4"), r=3)
                    c.ell(x + dx, b - 25 * s, 17 * s, 12 * s, col("#d8443c" if f == 2 else "#e89a2c"))
                    c.ell(x + dx - 6 * s, b - 29 * s, 3 * s, 3 * s, col("#fff4e0"))
        elif level == 2:
            if f < 2:
                c.ell(x, b - 20, 17, 22, col("#a8482c"))
                c.rect(x - 9, b - 52, x + 9, b - 36, col("#a8482c"))
                c.rect(x - 14, b - 56, x + 14, b - 49, col("#c8643a"), r=3)
                c.rect(x - 16, b - 27, x + 16, b - 21, col("#e8b04a"))
            else:
                c.rect(x - 22, b - 14, x + 22, b, col("#b06a38"), r=3)
                c.rect(x - 13, b - (58 if f == 2 else 36), x + 13, b - 12, col("#c8844a"), r=4)
                c.rect(x - 18, b - (64 if f == 2 else 42), x + 18, b - (55 if f == 2 else 33), col("#d99a58"), r=2)
        elif level == 3:
            if f < 2:
                c.ell(x, b - 16, 22, 19, col("#f4fbff"))
                c.ell(x, b - 44, 15, 14, col("#f4fbff"))
                c.ell(x - 5, b - 47, 2.2, 2.2, col("#1f3050"))
                c.ell(x + 5, b - 47, 2.2, 2.2, col("#1f3050"))
                c.poly([(x, b - 43), (x + 13, b - 41), (x, b - 39)], col("#ff8a2a"))
                c.rect(x - 14, b - 34, x + 14, b - 29, col("#d8405a" if f else "#3a8fd8"), r=2)
            else:
                for _ in range(8):
                    c.ell(x + rng.uniform(-22, 22), b - rng.uniform(2, 12), rng.uniform(10, 18), rng.uniform(8, 13), col("#e8f6ff"))
        elif level == 4:
            if f < 2:
                c.ell(x - 8, b - 10, 22, 14, col("#241416"))
                c.ell(x + 14, b - 7, 15, 10, col("#35201e"))
                c.line([(x - 22, b - 12), (x - 9, b - 8), (x - 2, b - 17), (x + 8, b - 5)], col("#ff8a1e"), 2.5)
            else:
                c.glow(x, b - 30, 34, "#ff8a1e", 170)
                c.rect(x - 4, b - 30, x + 4, b, col("#2a181a"))
                c.ell(x, b - 30, 15, 7, col("#3c2426"))
                c.ell(x, b - 39, 8, 11, col("#ff7a18"))
                c.ell(x, b - 36, 4.5, 6, col("#ffd84a"))
        elif level == 5:
            if f < 2:
                for dx, h in ((-15, 30), (2, 46), (18, 24)):
                    c.glow(x + dx, b - h - 8, 18, "#ffb23a", 150)
                    c.rect(x + dx - 5, b - h, x + dx + 5, b, col("#d8d0e8"), r=2)
                    c.ell(x + dx, b - h - 8, 4, 8, col("#ffc23a"))
                    c.ell(x + dx, b - h - 6, 2, 4, col("#fff6c0"))
            else:
                c.ell(x, b - 18, 17, 16, col("#cfc8dc"))
                c.rect(x - 9, b - 12, x + 9, b, col("#cfc8dc"), r=3)
                for dx in (-7, 7):
                    c.ell(x + dx, b - 19, 5, 5.5, col("#1c1430"))
                c.poly([(x, b - 13), (x - 3, b - 7), (x + 3, b - 7)], col("#1c1430"))
        elif level == 6:
            if f < 2:
                c.rect(x - 17, b - 46, x + 17, b, col("#8a8f7c"), r=17 if f == 0 else 4)
                c.rect(x - 12, b - 40, x + 12, b, col("#767b68"), r=12 if f == 0 else 2)
                c.rect(x - 2.5, b - 34, x + 2.5, b - 14, col("#3c4033"))
                c.rect(x - 8, b - 29, x + 8, b - 24, col("#3c4033"))
            else:
                c.glow(x, b - 14, 30, "#ff9a1f", 120)
                for dx in (-9, 0, 9):
                    c.ell(x + dx, b - 14, 12, 14, col("#e8761c"))
                c.rect(x - 2, b - 33, x + 2, b - 25, col("#4c6a22"))
                for sx in (-7, 7):
                    c.poly([(x + sx - 4, b - 15), (x + sx, b - 22), (x + sx + 4, b - 15)], col("#2a1204"))
                c.poly([(x - 9, b - 10), (x, b - 5), (x + 9, b - 10)], col("#2a1204"))
        elif level == 7:
            color = ("#19d9ff", "#ff2fae", "#c94bff", "#52ffb0")[f]
            c.glow(x, b - 34, 34, color, 110)
            if f % 2 == 0:
                c.rect(x - 4, b - 40, x + 4, b, col("#2a3358"))
                c.rect(x - 22, b - 66, x + 22, b - 38, col("#141a33"), r=5)
                c.line([(x - 15, b - 46), (x - 6, b - 58), (x + 3, b - 49), (x + 15, b - 60)], col(color), 3)
            else:
                c.rect(x - 16, b - 30, x + 16, b, col("#232c55"), r=4)
                c.rect(x - 11, b - 24, x + 11, b - 18, col(color), r=2)
                c.rect(x - 11, b - 12, x + 3, b - 9, col("#8fa0e0"))
        elif level == 8:
            color = ("#2fd6ef", "#d85cf0", "#6f8cff", "#52ffc8")[f]
            c.glow(x, b - 18, 38, color, 130)
            for k, h in ((-1, 30), (0, 52), (1, 36)):
                crystal_shard(c, x + k * 11, b, h + rng.uniform(-6, 6), 15, k * 0.42, color, 215)
        elif level == 9:
            if f < 2:
                color = col("#ff7b8a" if f == 0 else "#ffab5a")
                dead_tree(c, rng, x, b, -1.57, 28, 10, color)
            elif f == 2:
                for a in range(-4, 5):
                    ang = -1.57 + a * 0.28
                    c.ell(x + math.cos(ang) * 22, b - 6 + math.sin(ang) * 22, 9, 9, col("#f4b8c8"))
                c.ell(x, b - 8, 18, 12, col("#ffd0da"))
                c.ell(x, b - 16, 6, 6, col("#ffffff"))
            else:
                for dx, h in ((-14, 44), (2, 62), (16, 34)):
                    pts = [(x + dx + math.sin(t * 0.9) * 5, b - t * h / 8.0) for t in range(9)]
                    c.line(pts, col("#35b080"), 7)
        else:
            if f < 2:
                c.rect(x - 18, b - 10, x + 18, b, col("#c8b488"), r=2)
                c.ell(x, b - 30, 17 if f == 0 else 13, 22, col("#e8b934"))
                c.rect(x - 9, b - 60, x + 9, b - 48, col("#e8b934"))
                c.rect(x - 13, b - 64, x + 13, b - 57, col("#fff0a8"), r=3)
                c.line([(x - 9, b - 40), (x - 9, b - 20)], col("#fff6c8", 200), 3)
            else:
                c.rect(x - 20, b - 8, x + 20, b, col("#d8c8a0"))
                c.rect(x - 11, b - (56 if f == 2 else 30), x + 11, b - 6, col("#ece0c2"))
                for k in (-6, 0, 6):
                    c.line([(x + k, b - (52 if f == 2 else 26)), (x + k, b - 8)], col("#c0ac80"), 2)
                c.rect(x - 16, b - (62 if f == 2 else 37), x + 16, b - (53 if f == 2 else 28), col("#e8b934"), r=3)
    return c.done()


def hang(rng, level):
    """Ornament hanging from the top middle of a 96x192 picture (48x96 in the game)."""
    c = Canvas(96, 192)
    x = 48
    if level in (1, 6, 9):
        color = {1: "#3f8f3a", 6: "#7a6a2c", 9: "#2f9c78"}[level]
        for dx, h in ((-18, 90), (0, 140), (17, 70)):
            pts = [(x + dx + math.sin(t * 0.8 + dx) * 6, t * h / 10.0) for t in range(11)]
            c.line(pts, col(color), 4)
            for p in pts[1::2]:
                c.ell(p[0] + rng.choice((-7, 7)), p[1], 9, 5, col(mix(color, "#ffffff", 0.18)))
            c.ell(pts[-1][0], pts[-1][1], 6, 8, col(mix(color, "#ffffff", 0.3)))
        return c.done()
    chain = {2: "#7a4a28", 3: "#8fb8d8", 4: "#2a181a", 5: "#6a6488", 7: "#3a4680", 8: "#6a4a98", 10: "#c79a2e"}[level]
    light = {2: "#ffc23a", 3: "#a8e8ff", 4: "#ff7a18", 5: "#ffb23a", 7: "#19d9ff", 8: "#d85cf0", 10: "#fff0a0"}[level]
    for k in range(7):
        c.ell(x, 6 + k * 13, 4, 8, col(chain))
    c.glow(x, 116, 48, light, 190)
    if level == 8:
        c.ell(x, 116, 20, 20, col(light, 235))
        c.ell(x - 5, 110, 7, 7, col("#ffffff", 200))
        c.rect(x - 9, 92, x + 9, 100, col(chain), r=3)
    elif level == 3:
        for a in range(6):
            ang = a * 1.047
            c.line([(x, 116), (x + math.cos(ang) * 25, 116 + math.sin(ang) * 25)], col("#e8fbff"), 4)
        c.ell(x, 116, 8, 8, col("#ffffff"))
    else:
        c.rect(x - 16, 98, x + 16, 138, col(light, 235), r=9)
        c.ell(x, 118, 8, 12, col("#ffffff", 210))
        c.rect(x - 21, 90, x + 21, 101, col(chain), r=4)
        c.rect(x - 16, 135, x + 16, 144, col(chain), r=4)
        for dx in (-10, 10):
            c.rect(x + dx - 2, 98, x + dx + 2, 138, col(chain))
    return c.done()


WALLS = [wall_jungle, wall_desert, wall_snow, wall_lava, wall_castle, wall_grave, wall_neon, wall_crystal,
         wall_ocean, wall_temple]
SCENES = [scene_jungle, scene_desert, scene_snow, scene_lava, scene_castle, scene_grave, scene_neon,
          scene_crystal, scene_ocean, scene_temple]


# how much of the sky shows through the far and near scenery of each level
FADE = [(0.0, 0.10), (0.0, 0.18), (0.18, 0.20), (0.0, 0.0), (0.0, 0.0), (0.10, 0.34), (0.0, 0.08), (0.28, 0.55),
        (0.08, 0.22), (0.05, 0.10)]


def fade(layer, sky, amount):
    """Mixes the colours of a scenery layer with the sky behind it (like haze)."""
    a = np.asarray(layer, np.float32)
    s = np.asarray(sky.filter(ImageFilter.GaussianBlur(24)), np.float32)
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - amount) + s[..., :3] * amount
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def make(level):
    rng = random.Random(1000 + level * 17)

    def save(name, image, opaque=False):
        if opaque:
            image = image.convert("RGB")
        image.save(os.path.join(OUT, "%d_%s.png" % (level, name)), optimize=True)

    save("wall", WALLS[level - 1](rng).convert("RGBA"), True)
    save("cap", cap(rng, level))
    save("under", under(rng, level))
    up = spike(level)
    save("spike_u", up)
    save("spike_d", up.transpose(Image.FLIP_TOP_BOTTOM))
    save("spike_l", up.transpose(Image.ROTATE_90))
    save("spike_r", up.transpose(Image.ROTATE_270))
    sky, far, near = SCENES[level - 1](rng)
    still = sky.done().convert("RGBA")
    save("sky", still, True)
    # push the scenery back, so that spikes and traps stay the sharpest things on screen
    for name, layer, amount in (("far", far, FADE[level - 1][0]), ("near", near, FADE[level - 1][1])):
        save(name, fade(layer.done(), still, amount))
    save("decor", decor(rng, level))
    save("hang", hang(rng, level))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in [int(a) for a in sys.argv[1:]] or range(1, 11):
        make(n)
        print("level", n, "done")
