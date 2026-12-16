#!/usr/bin/env python3
"""Art of the maze levels: twenty separate worlds, one per level (1-20).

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



# ================================================================= worlds 11-20
def wall_autumn(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#3a2415"))
    for i in range(4):          # upright roots and earth
        x = i * 96 + 48
        for k, shade in enumerate(("#6b4526", "#7a522d", "#5e3b20")):
            pts = [(x + (k - 1) * 26 + math.sin(y / 384.0 * 6.283 * 2 + i + k) * 9, y) for y in range(-24, 432, 24)]
            c.line(pts, col(shade), 22)
            c.line([(p[0] - 6, p[1]) for p in pts], col(mix(shade, "#ffffff", 0.18), 180), 4)
    for _ in range(70):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(4, 8), rng.uniform(2.5, 4.5), col(rng.choice(("#e8761c", "#f2a62a", "#c4451c")), 200))
    return c.done()


def wall_timber(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#2a190c"))
    for j in range(8):
        y = j * 48
        offset = (j % 3) * 70
        for i in range(2):
            x = offset + i * 192
            base = rng.choice(("#8a5a30", "#7c4f29", "#966436"))
            c.rect(x + 3, y + 3, x + 189, y + 45, col(base), r=6)
            c.rect(x + 3, y + 3, x + 189, y + 11, col(mix(base, "#ffffff", 0.2)), r=4)
            for _ in range(3):
                gy = y + rng.uniform(16, 40)
                c.line([(x + 10, gy), (x + 70, gy + rng.uniform(-4, 4)), (x + 180, gy)], col(mix(base, "#000000", 0.3), 190), 2)
            for px in (x + 16, x + 176):
                c.ell(px, y + 24, 5, 5, col("#3a3a40"))
                c.ell(px - 1.5, y + 22, 2, 2, col("#c8c8d0"))
    return c.done()


def wall_mushroom(rng):
    im, _ = stones(rng, ["#14333a", "#17404a", "#112b33", "#1b3b40"], "#06151a", n=5, gap=8, bevel=34, jitter=0.45)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(12):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        color = rng.choice(("#35ffc0", "#5ad8ff", "#c8ff6a"))
        c.glow(x, y, 16, color, 110)
        for _ in range(4):
            c.ell(x + rng.uniform(-9, 9), y + rng.uniform(-9, 9), 2.2, 2.2, col(color, 210))
    return c.done()


def wall_steel(rng):
    c = bricks(rng, ["#4a5466", "#525d70", "#434c5d"], "#1c212b", 128, 96, gap=4, radius=3)
    for j in range(4):
        for i in range(3):
            x0, y0 = i * 128 + (j % 2) * 64, j * 96
            for px, py in ((10, 10), (116, 10), (10, 84), (116, 84)):
                c.ell(x0 + px, y0 + py, 4, 4, col("#9aa6bc"))
                c.ell(x0 + px + 1, y0 + py + 1, 2, 2, col("#2a3040"))
            if (i + j) % 3 == 0:
                c.rect(x0 + 20, y0 + 38, x0 + 108, y0 + 58, col("#22262e"), r=2)
                for k in range(5):
                    c.poly([(x0 + 22 + k * 18, y0 + 56), (x0 + 30 + k * 18, y0 + 40), (x0 + 39 + k * 18, y0 + 40),
                            (x0 + 31 + k * 18, y0 + 56)], col("#f2c230"))
            elif (i + j) % 3 == 1:
                for k in range(3):
                    c.rect(x0 + 30, y0 + 30 + k * 16, x0 + 98, y0 + 37 + k * 16, col("#252a35"), r=3)
    return c.done()


def wall_moon(rng):
    im, _ = stones(rng, ["#4a4a5e", "#54546a", "#414154", "#5c5a70"], "#24242f", n=4, gap=4, bevel=40, jitter=0.4)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(26):
        x, y, r = rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(5, 17)
        c.ell(x, y, r, r * 0.85, col("#262634", 210))
        c.ell(x + 1.5, y + 2, r * 0.75, r * 0.6, col("#4c4c60", 230))
        c.line([(x - r, y + r * 0.4), (x, y + r), (x + r, y + r * 0.4)], col("#9a9ab8", 150), 1.5)
    return c.done()


def wall_slime(rng):
    im, edge = stones(rng, ["#31461f", "#3a5226", "#283a1a", "#46603a"], "#101a0a", n=5, gap=9, bevel=38, jitter=0.45)
    c = Canvas(384, 384, True, True)
    c.paste(im.resize((768, 768), Image.BICUBIC))
    for _ in range(30):
        x, y, r = rng.uniform(0, 384), rng.uniform(0, 384), rng.uniform(4, 11)
        c.ell(x, y, r, r, col("#6fae2c", 190))
        c.ell(x - r * 0.3, y - r * 0.3, r * 0.35, r * 0.35, col("#e0ff9a", 230))
        if rng.random() < 0.4:
            c.line([(x, y), (x, y + rng.uniform(16, 34))], col("#6fae2c", 170), r * 0.7)
    for _ in range(5):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, 8, 6, col("#f0e2a0", 230))
        c.ell(x, y, 2, 5, col("#2a1a08"))
    return c.done()


def wall_sandbag(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#2e3020"))
    for j in range(8):
        for i in range(4):
            x, y = i * 96 + (j % 2) * 48, j * 48
            base = rng.choice(("#77774c", "#6b6c44", "#837f55", "#62643e"))
            c.rect(x + 2, y + 3, x + 94, y + 46, col(mix(base, "#000000", 0.25)), r=20)
            c.rect(x + 4, y + 4, x + 91, y + 38, col(base), r=17)
            c.rect(x + 14, y + 8, x + 74, y + 14, col(mix(base, "#ffffff", 0.18), 200), r=3)
            for k in range(10):
                c.line([(x + 12 + k * 8, y + 26), (x + 16 + k * 8, y + 28)], col("#3e402a", 200), 2)
    return c.done()


def wall_blossom(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#3c2220"))
    for i in range(6):              # bark
        x = i * 64 + 32
        base = rng.choice(("#7a4a3a", "#6e4033", "#85523f"))
        c.rect(x - 29, -10, x + 29, 394, col(base))
        c.rect(x - 29, -10, x - 20, 394, col(mix(base, "#ffffff", 0.16)))
        for _ in range(9):
            y = rng.uniform(0, 384)
            c.line([(x - 10, y), (x - 4 + rng.uniform(-4, 4), y + 24), (x - 8, y + 48)], col("#3c2220", 200), 3.5)
    for _ in range(46):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        c.ell(x, y, rng.uniform(3, 6), rng.uniform(2.5, 4.5), col(rng.choice(("#ffb0cc", "#ff8ab4", "#ffd8e8")), 225))
    return c.done()


def wall_candy(rng):
    c = Canvas(384, 384, True, True)
    c.rect(-10, -10, 394, 394, col("#c4487a"))
    for k in range(-8, 16):         # candy stripes
        x = k * 64
        c.poly([(x, -10), (x + 30, -10), (x + 30 + 404, 394), (x + 404, 394)], col("#e8709c"))
    for j in range(4):
        for i in range(4):
            x, y = i * 96 + (j % 2) * 48 + 48, j * 96 + 48
            color = ("#ffe066", "#8ae8ff", "#b8ff8a", "#ffffff")[(i + j * 2) % 4]
            c.ell(x, y, 22, 22, col("#7a1850", 220))
            c.ell(x, y, 18, 18, col(color))
            c.line([(x + math.cos(t / 3.0) * t * 0.9, y + math.sin(t / 3.0) * t * 0.9) for t in range(0, 19)], col("#c4487a"), 3.5)
            c.ell(x - 6, y - 8, 5, 3.5, col("#ffffff", 200))
    return c.done()


def wall_ruins(rng):
    c = bricks(rng, ["#27524a", "#2d5c52", "#214840", "#326155"], "#0c201d", 128, 64, gap=5, radius=6)
    for j in range(6):
        for i in range(3):
            if (i + j) % 2:
                continue
            x, y = i * 128 + (j % 2) * 64 + 64, j * 64 + 32
            ink = col("#6affc0", 150)
            c.glow(x, y, 20, "#3affa8", 70)
            kind = rng.randrange(3)     # old marks, deliberately not like letters
            if kind == 0:
                c.line([(x, y - 11), (x + 11, y), (x, y + 11), (x - 11, y), (x, y - 11)], ink, 3)
                c.ell(x, y, 3, 3, ink)
            elif kind == 1:
                c.ell(x, y, 10, 10, ink)
                c.ell(x, y, 6, 6, col("#24483f"))
                c.ell(x, y, 2, 2, ink)
            else:
                for dx in (-10, 0, 10):
                    c.ell(x + dx, y, 3, 3, ink)
                c.line([(x - 12, y + 10), (x + 12, y + 10)], ink, 3)
    for _ in range(12):
        x, y = rng.uniform(0, 384), rng.uniform(0, 384)
        for _ in range(8):
            c.ell(x + rng.uniform(-14, 14), y + rng.uniform(-5, 6), rng.uniform(3, 7), rng.uniform(2, 5), col("#4f8f3a", 200))
    return c.done()


def scene_autumn(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#7ab8e8"), (0.45, "#ffe4ac"), (1, "#f6b45a")]))
    sky.glow(760, 130, 220, "#fff0b0", 220)
    for x, y, s in ((200, 90, 40), (520, 150, 30), (1080, 80, 48)):
        cloud(sky, rng, x, y, s, "#fff6e0", 200)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 470, 150, 2), col("#d8904a"))
    for _ in range(90):
        x, y = rng.uniform(0, W), rng.uniform(360, 500)
        far.ell(x, y, rng.uniform(22, 40), rng.uniform(30, 52), col(rng.choice(("#e8a03a", "#d0702c", "#c05a2a", "#eab84a"))))
    near = Canvas(W, H, wrap_x=True)
    for i in range(13):             # birches
        x = i * W / 13 + rng.uniform(-26, 26)
        w = rng.uniform(8, 14)
        near.rect(x - w, 40, x + w, H, col("#f4ead8", 235))
        for _ in range(12):
            y = rng.uniform(60, 500)
            near.rect(x - w, y, x - w + rng.uniform(8, 20), y + 5, col("#5a4638", 230))
    for _ in range(150):
        near.ell(rng.uniform(0, W), rng.uniform(20, 170), rng.uniform(16, 36), rng.uniform(12, 26),
                 col(rng.choice(("#f0a02a", "#e2701f", "#f4c23c", "#c8481c")), 225))
    near.poly(ridge(rng, 560, 70, 5), col("#a8601f"))
    return sky, far, near


def scene_timber(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#1c1008"), (0.5, "#4a2c14"), (1, "#7a4c20")]))
    sky.glow(640, 420, 520, "#ffb040", 110)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 540, 110, 4, 22), col("#3c2410"))
    for x in range(0, W, 256):      # mine timbers
        far.rect(x + 40, 60, x + 68, H, col("#5a381c"))
        far.rect(x + 200, 60, x + 228, H, col("#5a381c"))
        far.rect(x + 20, 60, x + 250, 92, col("#6a4422"))
        far.line([(x + 68, 150), (x + 130, 92)], col("#5a381c"), 14)
        far.line([(x + 200, 150), (x + 140, 92)], col("#5a381c"), 14)
    near = Canvas(W, H, wrap_x=True)
    near.rect(-8, 486, W + 8, 494, col("#8a8a94"))
    for x in range(0, W, 40):
        near.rect(x, 494, x + 18, 506, col("#4a2e16"))
    near.rect(-8, 506, W + 8, H, col("#1a0f07"))
    for x in (210, 690, 1100):      # ore carts
        near.poly([(x - 56, 420), (x + 56, 420), (x + 42, 474), (x - 42, 474)], col("#4a4a55"))
        near.rect(x - 60, 414, x + 60, 426, col("#6a6a78"), r=3)
        for _ in range(12):
            near.ell(x + rng.uniform(-44, 44), 412 - rng.uniform(0, 14), 9, 8, col(rng.choice(("#d8a030", "#8a6a3a", "#f4c850"))))
        for dx in (-28, 28):
            near.ell(x + dx, 478, 12, 12, col("#22222a"))
    for x in (90, 470, 900):
        near.line([(x, 0), (x, 150)], col("#2a1a0c"), 3)
        near.glow(x, 166, 80, "#ffc04a", 190)
        near.rect(x - 11, 150, x + 11, 180, col("#ffd870"), r=6)
    return sky, far, near


def mushroom(c, rng, x, base, h, color, alpha=255, light=True):
    c.poly([(x - h * 0.07, base), (x - h * 0.045, base - h), (x + h * 0.045, base - h), (x + h * 0.09, base)],
           col(mix(color, "#0a1c22", 0.55), alpha))
    if light:
        c.glow(x, base - h, h * 0.75, color, 150)
    c.ell(x, base - h, h * 0.42, h * 0.2, col(color, alpha))
    c.rect(x - h * 0.42, base - h, x + h * 0.42, base - h + h * 0.07, col(mix(color, "#000000", 0.25), alpha), r=4)
    for _ in range(6):
        c.ell(x + rng.uniform(-0.3, 0.3) * h, base - h - rng.uniform(0.02, 0.14) * h, h * 0.03, h * 0.022, col("#ffffff", 170))


def scene_mushroom(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#05161e"), (0.5, "#0c3440"), (1, "#155a58")]))
    for x, y, r in ((300, 420, 330), (980, 300, 300)):
        sky.glow(x, y, r, "#22c8a0", 120)
    stars(sky, rng, 120, "#a8ffe0", 600)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 560, 100, 3, 20), col("#0e2e36"))
    for i in range(11):
        mushroom(far, rng, i * W / 11 + rng.uniform(-30, 30), 520, rng.uniform(90, 330),
                 rng.choice(("#1d8a86", "#2a6a9a", "#4a5aa0")), 235, False)
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 570, 60, 6, 10), col("#071a20"))
    for i in range(8):
        mushroom(near, rng, i * W / 8 + rng.uniform(-50, 50), 520, rng.uniform(50, 140),
                 rng.choice(("#35e0b0", "#c46ae0", "#5ab8ff")))
    return sky, far, near


def scene_steel(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#070b14"), (0.6, "#1c2a44"), (1, "#3c5070")]))
    stars(sky, rng, 100)
    sky.glow(200, 110, 110, "#dfe8ff", 210)
    sky.ell(200, 110, 34, 34, col("#eef3ff"))
    beams = Canvas(W, H)
    for x, to in ((420, 260), (900, 1140), (700, 640)):
        beams.poly([(x - 9, 520), (x + 9, 520), (to + 90, -10), (to - 90, -10)], col("#cfe0ff", 46))
    sky.paste(beams.im.filter(ImageFilter.GaussianBlur(5)))
    far = Canvas(W, H, wrap_x=True)
    for x, w, h in ((60, 150, 170), (260, 90, 250), (420, 200, 130), (700, 120, 210), (900, 220, 150), (1160, 100, 240)):
        far.rect(x, 500 - h, x + w, H, col("#2a3850"))
        for wy in range(int(500 - h) + 16, 490, 34):
            for wx in range(int(x) + 12, int(x + w) - 20, 30):
                if rng.random() < 0.28:
                    far.rect(wx, wy, wx + 14, wy + 10, col("#ffd860", 220))
    for x in (180, 620, 1060):      # chimneys and smoke
        far.rect(x, 190, x + 34, 500, col("#344460"))
        for k in range(3):
            far.rect(x, 210 + k * 40, x + 34, 222 + k * 40, col("#8a3a42"))
        for k in range(5):
            far.ell(x + 30 + k * 24, 170 - k * 20, 22 + k * 7, 16 + k * 4, col("#7a88a8", 90 - k * 12))
    near = Canvas(W, H, wrap_x=True)
    ink = col("#0d121e")
    near.rect(-8, 500, W + 8, H, ink)
    for x in range(0, W, 64):       # fence and razor wire
        near.rect(x, 380, x + 6, 500, ink)
        near.line([(x, 390), (x + 64, 470)], col("#1a2234"), 2)
        near.line([(x + 64, 390), (x, 470)], col("#1a2234"), 2)
    near.line([(t, 376 + 9 * math.sin(t / 9.0)) for t in range(-8, W + 12, 6)], col("#56648a"), 2)
    for x in (300, 960):            # watch towers
        near.line([(x - 40, 500), (x - 22, 250)], ink, 10)
        near.line([(x + 40, 500), (x + 22, 250)], ink, 10)
        near.rect(x - 46, 196, x + 46, 256, ink)
        near.poly([(x - 60, 198), (x, 158), (x + 60, 198)], ink)
        near.rect(x - 30, 212, x + 30, 236, col("#ffe27a"))
    return sky, far, near


def scene_space(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#02020c"), (0.55, "#10103a"), (1, "#2a1a50")]))
    neb = Canvas(W, H)
    for _ in range(60):
        neb.ell(rng.uniform(150, 1100), rng.gauss(300, 80), rng.uniform(30, 90), rng.uniform(20, 55),
                col(rng.choice(("#6a2ac0", "#2a6ac8", "#c03a8a")), 38))
    sky.paste(neb.im.filter(ImageFilter.GaussianBlur(30)))
    stars(sky, rng, 420, "#ffffff", 720)
    sky.glow(960, 160, 170, "#8ab8ff", 140)
    sky.ell(960, 160, 74, 74, col("#3a70c8"))
    for dx, dy, rx, ry in ((-20, -18, 30, 20), (26, 20, 22, 30), (-34, 30, 16, 10)):
        sky.ell(960 + dx, 160 + dy, rx, ry, col("#4fae72"))
    sky.ell(975, 148, 60, 60, col("#0a0a30", 70))
    sky.ell(300, 130, 34, 34, col("#e8a860"))
    sky.line([(236 + t * 4.3, 152 - t * 1.5) for t in range(31)], col("#f6dca8", 220), 5)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 540, 120, 3, 14), col("#2c2c48"))
    for x, y in ((150, 330), (620, 250), (1040, 360)):
        r = rng.uniform(30, 52)
        far.poly([(x - r, y), (x - r * 0.4, y - r * 0.7), (x + r * 0.7, y - r * 0.5), (x + r, y + r * 0.2),
                  (x + r * 0.2, y + r * 0.8), (x - r * 0.6, y + r * 0.6)], col("#48486a"))
        far.ell(x - r * 0.2, y - r * 0.1, r * 0.22, r * 0.18, col("#34344e"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 560, 55, 5, 8), col("#1a1a2e"))
    for x in (380, 900):            # moon base
        near.ell(x, 500, 78, 66, col("#56608a"))
        near.ell(x - 18, 478, 30, 24, col("#8ae8ff", 160))
        near.rect(x - 90, 496, x + 90, 560, col("#3a4264"))
        near.line([(x + 40, 440), (x + 40, 388)], col("#8a92b8"), 4)
        near.ell(x + 40, 386, 6, 6, col("#ff5a6a"))
    return sky, far, near


def scene_slime(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#0a140c"), (0.5, "#24401c"), (1, "#5a7a20")]))
    sky.glow(640, 440, 460, "#a8e030", 130)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 560, 120, 4, 24), col("#1c3018"))
    for i in range(9):
        x = i * W / 9 + rng.uniform(-40, 40)
        h = rng.uniform(70, 260)
        far.poly([(x - 56, -5), (x - 18, h * 0.55), (x - 9, h), (x + 9, h), (x + 20, h * 0.5), (x + 60, -5)], col("#203a1a"))
        far.ell(x, h + 12, 12, 16, col("#4a6a20"))
    for _ in range(16):             # eyes in the dark
        x, y = rng.uniform(0, W), rng.uniform(200, 440)
        far.glow(x, y, 20, "#e8ff4a", 100)
        for dx in (-8, 8):
            far.ell(x + dx, y, 4.5, 3, col("#f4ff8a"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 570, 70, 6, 8), col("#0c180a"))
    for i in range(11):
        x, b = i * W / 11 + rng.uniform(-30, 30), 505
        pts = [(x + math.sin(t * 0.7 + i) * (6 + t * 2), b - t * 18) for t in range(int(rng.uniform(5, 12)))]
        near.line(pts, col("#16280f"), 16)
        near.ell(pts[-1][0], pts[-1][1], 14, 17, col("#8ab830", 220))
    for x in (250, 720, 1120):      # bubbling pools
        near.ell(x, 500, 90, 14, col("#9ad42c", 230))
        for _ in range(7):
            near.ell(x + rng.uniform(-70, 70), 496 - rng.uniform(0, 30), rng.uniform(4, 10), rng.uniform(4, 10), col("#c8f060", 170))
    return sky, far, near


def scene_rain(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#39424a"), (0.55, "#6e7a7a"), (1, "#b0a888")]))
    for _ in range(34):
        cloud(sky, rng, rng.uniform(0, W), rng.uniform(20, 190), rng.uniform(34, 72), "#2e363c", 150)
    sky.line([(850, 0), (820, 90), (858, 96), (806, 220)], col("#f4f8ff", 210), 4)
    sky.glow(830, 110, 160, "#dfe8ff", 90)
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 500, 130, 3), col("#5e675e"))
    for x, h in ((200, 150), (560, 110), (980, 170)):   # broken houses
        far.poly([(x - 60, 500), (x - 60, 500 - h), (x - 34, 500 - h - 24), (x - 10, 500 - h + 30), (x + 26, 500 - h + 6),
                  (x + 60, 500 - h + 46), (x + 60, 500)], col("#474f4c"))
        for wx in (-40, 8):
            far.rect(x + wx, 500 - h + 56, x + wx + 24, 500 - h + 90, col("#232927"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 560, 75, 4, 6), col("#3a3c2a"))
    ink = col("#22241a")
    for i in range(14):             # posts and barbed wire
        x = i * W / 14 + rng.uniform(-20, 20)
        near.line([(x - 8, 440), (x + 8, 520)], ink, 8)
        near.line([(x + 8, 440), (x - 8, 520)], ink, 8)
    for y in (452, 478):
        near.line([(t, y + 8 * math.sin(t / 37.0 + y)) for t in range(-8, W + 12, 8)], ink, 2.5)
        for t in range(10, W, 34):
            near.line([(t - 4, y - 5), (t + 4, y + 5)], ink, 2)
    for x in (320, 880):            # a tent and a flag
        near.poly([(x - 90, 500), (x, 420), (x + 90, 500)], col("#55593a"))
        near.poly([(x - 18, 500), (x, 450), (x + 18, 500)], col("#1e2014"))
        near.line([(x + 80, 500), (x + 80, 360)], ink, 5)
        near.poly([(x + 82, 362), (x + 138, 376), (x + 82, 394)], col("#8a3a2c"))
    return sky, far, near


def scene_blossom(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#8ac4f4"), (0.45, "#ffd0e4"), (1, "#ffb8c8")]))
    sky.glow(300, 120, 200, "#ffffff", 210)
    sky.ell(300, 120, 46, 46, col("#fffaf0"))
    for x, y, s in ((600, 80, 38), (1000, 150, 44), (120, 220, 28)):
        cloud(sky, rng, x, y, s, "#ffffff", 210)
    far = Canvas(W, H, wrap_x=True)
    for poly, (x, top, half, h) in peaks(rng, 520, 240, 330, 2):   # a snow capped mountain
        far.poly(poly, col("#a89ac8"))
        far.poly([(x, top), (x - half * 0.3, top + h * 0.34), (x - half * 0.1, top + h * 0.27), (x + half * 0.05, top + h * 0.36),
                  (x + half * 0.25, top + h * 0.32)], col("#fff4fa"))
    far.poly(ridge(rng, 530, 90, 4), col("#d894b4"))
    x = 760                          # pagoda
    for k, (w, y) in enumerate(((96, 470), (78, 408), (60, 350), (44, 298))):
        far.rect(x - w * 0.55, y - 44, x + w * 0.55, y + 12, col("#8a3a4a"))
        far.poly([(x - w, y - 40), (x - w * 0.6, y - 56), (x + w * 0.6, y - 56), (x + w, y - 40)], col("#5a2438"))
    far.line([(x, 242), (x, 206)], col("#5a2438"), 5)
    near = Canvas(W, H, wrap_x=True)
    for tx in (90, 520, 1010):
        dead_tree(near, rng, tx, 560, -1.57 + rng.uniform(-0.2, 0.2), 130, 26, col("#5a2c34"))
        for _ in range(130):
            near.ell(tx + rng.gauss(0, 85), rng.gauss(250, 52), rng.uniform(8, 17), rng.uniform(6, 13),
                     col(rng.choice(("#ff9ac4", "#ffb8d4", "#ff7aac", "#ffe0ec")), 225))
    near.poly(ridge(rng, 570, 60, 5), col("#b05a78"))
    return sky, far, near


def scene_candy(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#6ad8e0"), (0.5, "#b8f4e4"), (1, "#ffe0f0")]))
    for x, y, s, color in ((180, 90, 46, "#ffffff"), (620, 140, 34, "#ffd8ee"), (1040, 70, 52, "#ffffff")):
        cloud(sky, rng, x, y, s, color, 235)
    far = Canvas(W, H, wrap_x=True)
    for x, r, color in ((140, 150, "#ff9ac8"), (420, 110, "#b89af4"), (700, 170, "#8ad8a8"), (1020, 130, "#ffc46a")):
        far.ell(x, 500, r, r, col(color))
        far.ell(x, 500 - r * 0.78, r * 0.52, r * 0.2, col("#fff4fa"))
        for _ in range(14):
            far.ell(x + rng.uniform(-r, r) * 0.6, 500 - rng.uniform(0.15, 0.75) * r, 6, 6, col("#ffffff", 200))
    far.rect(-8, 500, W + 8, H, col("#f8a8d0"))
    near = Canvas(W, H, wrap_x=True)
    for i in range(8):               # lollipops
        x = i * W / 8 + rng.uniform(-40, 40)
        top, r = rng.uniform(250, 420), rng.uniform(30, 48)
        near.rect(x - 5, top, x + 5, 540, col("#fff8f0"), r=4)
        a, b = rng.choice((("#ff5a96", "#ffe0ee"), ("#4ac8e0", "#e0fbff"), ("#ffb03a", "#fff0cc")))
        near.ell(x, top, r, r, col(a))
        near.line([(x + math.cos(t / 3.0) * r * t / 40.0, top + math.sin(t / 3.0) * r * t / 40.0) for t in range(41)], col(b), 6)
    near.poly(ridge(rng, 560, 45, 9), col("#f27ab4"))
    for x in (260, 780):             # candy canes
        ink, stripe = col("#ffffff"), col("#e8305a")
        pts = [(x, 540), (x, 350)] + [(x + 26 - math.cos(t / 8.0 * 3.1416) * 26, 350 - math.sin(t / 8.0 * 3.1416) * 26) for t in range(9)]
        near.line(pts, ink, 16)
        for k in range(8):
            near.line([(x - 8, 520 - k * 24), (x + 8, 508 - k * 24)], stripe, 7)
    return sky, far, near


def scene_ruins(rng):
    sky = Canvas(W, H)
    sky.paste(gradient(W * SS, H * SS, [(0, "#0b1a2c"), (0.45, "#1c5050"), (0.8, "#5aa878"), (1, "#c8d884")]))
    stars(sky, rng, 110, "#d8fff0", 230)
    sky.glow(640, 170, 330, "#9affc8", 150)
    sky.ell(640, 170, 56, 56, col("#e8ffee"))
    far = Canvas(W, H, wrap_x=True)
    far.poly(ridge(rng, 500, 120, 3), col("#2c6458"))
    tx = 380                          # the world tree
    far.poly([(tx - 80, 520), (tx - 36, 400), (tx - 30, 230), (tx + 30, 230), (tx + 40, 400), (tx + 90, 520)], col("#1e4a40"))
    for side in (-1, 1):
        dead_tree(far, rng, tx, 260, -1.57 + side * 0.7, 80, 30, col("#1e4a40"))
    for _ in range(90):
        far.ell(tx + rng.gauss(0, 100), rng.gauss(150, 40), rng.uniform(20, 42), rng.uniform(14, 28),
                col(rng.choice(("#2c7a54", "#3a9060", "#22664a")), 235))
    for x, h in ((760, 210), (850, 150), (1100, 250), (90, 130)):
        far.rect(x - 22, 500 - h, x + 22, 520, col("#24584c"))
        far.rect(x - 32, 488 - h, x + 32, 506 - h, col("#2e6a5a"))
    near = Canvas(W, H, wrap_x=True)
    near.poly(ridge(rng, 565, 70, 5, 8), col("#123028"))
    for x in (170, 640, 1090):        # stone heads with glowing eyes
        near.rect(x - 56, 380, x + 56, 540, col("#173a32"), r=26)
        near.rect(x - 62, 424, x + 62, 440, col("#204a3e"), r=4)
        for dx in (-22, 22):
            near.glow(x + dx, 456, 26, "#6affc0", 200)
            near.ell(x + dx, 456, 10, 6, col("#c8ffe4"))
        near.rect(x - 24, 484, x + 24, 494, col("#0c201c"), r=3)
    for i in range(12):
        x = i * W / 12 + rng.uniform(-30, 30)
        pts = [(x + math.sin(t / 2.0) * 7, t * 20) for t in range(int(rng.uniform(3, 10)))]
        near.line(pts, col("#1a4432", 230), 4)
        for p in pts[1::2]:
            near.ell(p[0] + 7, p[1], 9, 5, col("#2a6a44", 230))
    return sky, far, near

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
    elif level == 10:  # gold trim
        c.rect(-8, y, 392, y + 15, col("#8a6418"))
        c.rect(-8, y, 392, y + 11, col("#e8b934"))
        c.rect(-8, y, 392, y + 3, col("#fff0a8"))
        for i in range(0, 384, 32):
            c.poly([(i + 16, y + 4), (i + 22, y + 8), (i + 16, y + 12), (i + 10, y + 8)], col("#a97c1c"))
            c.ell(i + 32, y + 8, 2.5, 2.5, col("#fff3bd"))
    else:
        cap_more(c, rng, level, y)
    return c.done()


def cap_more(c, rng, level, y):
    dots = lambda colors, n, a, b, r: [c.ell(rng.uniform(0, 384), rng.uniform(y + a, y + b), r, r * 0.7,
                                             col(rng.choice(colors))) for _ in range(n)]
    if level == 11:   # fallen leaves
        c.rect(-8, y, 392, y + 11, col("#8a4a18"))
        dots(("#f2a62a", "#e2641c", "#ffcf4a", "#c4381c"), 130, -3, 9, 5.5)
    elif level == 12:  # plank walk
        c.rect(-8, y, 392, y + 13, col("#3a2210"))
        for i in range(8):
            c.rect(i * 48 + 1, y - 1, i * 48 + 46, y + 9, col("#c08a4a"), r=3)
            c.rect(i * 48 + 1, y - 1, i * 48 + 46, y + 2, col("#e8b874"), r=1)
            c.ell(i * 48 + 8, y + 5, 2, 2, col("#3a3a40"))
            c.ell(i * 48 + 39, y + 5, 2, 2, col("#3a3a40"))
    elif level == 13:  # glowing moss
        c.rect(-8, y, 392, y + 10, col("#0e5a48"))
        band(c, wavy(rng, y + 1, 2.5, 8), y + 5, col("#35e0b0"))
        dots(("#c8ffee", "#8affd8"), 30, -4, 6, 2.2)
    elif level == 14:  # hazard plate
        c.rect(-8, y, 392, y + 13, col("#22262e"))
        for i in range(0, 408, 24):
            c.poly([(i - 12, y + 12), (i, y + 2), (i + 10, y + 2), (i - 2, y + 12)], col("#f2c230"))
        c.rect(-8, y - 1, 392, y + 3, col("#aab6cc"))
    elif level == 15:  # moon dust
        c.rect(-8, y, 392, y + 8, col("#7a7a96"))
        band(c, wavy(rng, y, 1.8, 9), y + 4, col("#c8c8e0"))
        dots(("#5a5a74", "#9a9ab8"), 60, 2, 11, 3)
    elif level == 16:  # slime
        c.rect(-8, y, 392, y + 7, col("#5a8a1c"))
        band(c, wavy(rng, y - 1, 2.5, 6), y + 4, col("#a8e03a"))
        for _ in range(17):
            x, d = rng.uniform(0, 384), rng.uniform(8, 22)
            c.line([(x, y + 4), (x, y + d)], col("#8acc2a"), 5)
            c.ell(x, y + d, 3.6, 4.2, col("#8acc2a"))
        dots(("#eaffa0",), 20, -2, 3, 2)
    elif level == 17:  # wet mud
        c.rect(-8, y, 392, y + 12, col("#3a3220"))
        band(c, wavy(rng, y + 1, 2, 5), y + 6, col("#7a6a44"))
        for _ in range(10):
            x = rng.uniform(0, 384)
            c.ell(x, y + 4, rng.uniform(12, 24), 2.2, col("#aab8b8", 190))
        dots(("#55603a",), 40, 4, 11, 3)
    elif level == 18:  # petals on grass
        c.rect(-8, y, 392, y + 11, col("#4a7a34"))
        c.rect(-8, y, 392, y + 4, col("#8ac456"))
        dots(("#ff9ac4", "#ffd0e2", "#ff7aac"), 110, -3, 6, 4.5)
    elif level == 19:  # icing
        c.rect(-8, y, 392, y + 8, col("#fff4fa"))
        for i in range(16):
            x = i * 24 + rng.uniform(-3, 3)
            d = rng.uniform(8, 18)
            c.line([(x, y + 4), (x, y + d)], col("#fff4fa"), 11)
            c.ell(x, y + d, 5.5, 5.5, col("#fff4fa"))
        for _ in range(40):
            x, sy = rng.uniform(0, 384), rng.uniform(y, y + 6)
            c.line([(x, sy), (x + rng.uniform(-5, 5), sy + rng.uniform(-2, 2))],
                   col(rng.choice(("#ff5a96", "#4ac8e0", "#ffb03a", "#8ad84a"))), 2.2)
    else:              # ancient stone with a glowing line
        c.rect(-8, y, 392, y + 13, col("#10302a"))
        c.rect(-8, y - 1, 392, y + 8, col("#4a8a74"))
        c.rect(-8, y + 3, 392, y + 5, col("#8affd0"))
        for i in range(0, 384, 64):
            c.rect(i, y - 1, i + 3, y + 8, col("#10302a"))
        dots(("#6fae3a",), 26, -3, 2, 4)


def under(rng, level):
    """Short round trim below a ceiling. Never pointed, so it cannot be taken for a spike."""
    c = Canvas(384, 32, wrap_x=True)
    dark = {1: "#24521c", 2: "#8a4e22", 3: "#bfe0ff", 4: "#9c2a0c", 5: "#0f0c1d",
            6: "#2c3320", 7: "#c94bff", 8: "#1d0f33", 9: "#1c7a5c", 10: "#a97c1c", 11: "#8a4a18", 12: "#2a190c",
            13: "#0e5a48", 14: "#1c212b", 15: "#24242f", 16: "#5a8a1c", 17: "#2e3020", 18: "#8a4a5a", 19: "#fff4fa",
            20: "#2c5a44"}[level]
    c.rect(-8, -8, 392, 6, col(dark))
    if level in (5, 7, 10, 12, 14):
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
        11: ("#3a1206", "#b8361a", "#ffd870"),  # autumn thorns
        12: ("#22140a", "#8a8f9c", "#f4f6ff"),  # iron stakes
        13: ("#3a0a4a", "#b84ae0", "#ffd8ff"),  # poison caps
        14: ("#10131a", "#d8dde8", "#ff5a4a"),  # blades
        15: ("#08304a", "#4ac8ff", "#ffffff"),  # star metal
        16: ("#24300c", "#d8d090", "#fffbe0"),  # fangs
        17: ("#14140e", "#7a7a62", "#f0d860"),  # rusty stakes
        18: ("#3a0c1c", "#c8305a", "#ffe0ea"),  # rose thorns
        19: ("#6a1040", "#ffffff", "#ff3a7a"),  # sharp candy
        20: ("#06201a", "#3ad898", "#eafff6"),  # jade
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
def decor_more(c, rng, level, f, x, b):
    if level == 11:
        for _ in range(26):
            dx = rng.gauss(0, 12)
            c.ell(x + dx, b - max(2, rng.uniform(2, 22) - abs(dx) * 0.5), 7, 4.5,
                  col(rng.choice(("#f2a62a", "#e2641c", "#ffcf4a", "#c4381c"))))
    elif level == 12:
        if f < 2:
            c.rect(x - 20, b - 40, x + 20, b, col("#7c4f29"), r=9)
            for yy in (b - 33, b - 11):
                c.rect(x - 21, yy, x + 21, yy + 5, col("#50505c"))
        else:
            for dx, dy in ((-13, 11), (13, 11), (0, 31)):
                c.ell(x + dx, b - dy, 13, 12, col("#96642c"))
                c.ell(x + dx, b - dy, 8, 7.5, col("#d8ac68"))
                c.ell(x + dx, b - dy, 3, 3, col("#96642c"))
    elif level in (13, 16):
        colors = ("#35e0b0", "#c46ae0", "#5ab8ff", "#c8ff6a") if level == 13 else ("#a8e03a", "#d8c840", "#8ad860", "#e0a03a")
        for dx, h in ((-13, 24), (6, 40), (19, 18)):
            mushroom(c, rng, x + dx, b, h, colors[f])
    elif level == 14:
        if f < 2:
            c.rect(x - 19, b - 44, x + 19, b, col("#c8a030" if f else "#a83a36"), r=5)
            for yy in (b - 34, b - 12):
                c.rect(x - 20, yy, x + 20, yy + 4, col("#2a2e38"))
        else:
            c.rect(x - 24, b - 30, x + 24, b, col("#6a7488"), r=3)
            c.line([(x - 22, b - 28), (x + 22, b - 2)], col("#3a4250"), 4)
            c.line([(x + 22, b - 28), (x - 22, b - 2)], col("#3a4250"), 4)
    elif level == 15:
        if f < 2:
            c.glow(x, b - 44, 18, "#ff5a6a" if f else "#5affc0", 190)
            c.line([(x, b), (x, b - 44)], col("#9aa0c0"), 4)
            c.ell(x, b - 44, 5, 5, col("#ffffff"))
            c.ell(x, b - 8, 15, 8, col("#6a7094"))
        else:
            for _ in range(5):
                crystal_shard(c, x + rng.uniform(-18, 18), b, rng.uniform(14, 34), 12, rng.uniform(-0.4, 0.4), "#7ab8e0", 220)
    elif level == 17:
        if f < 2:
            c.rect(x - 24, b - 26, x + 24, b, col("#5a6038"), r=3)
            c.rect(x - 24, b - 20, x + 24, b - 16, col("#2e3020"))
        else:
            c.ell(x, b - 8, 19, 11, col("#55603a"))
            c.rect(x - 22, b - 10, x + 22, b - 5, col("#3c4428"), r=2)
    elif level == 18:
        if f < 2:
            c.rect(x - 4, b - 34, x + 4, b, col("#5a3a34"))
            for _ in range(22):
                c.ell(x + rng.gauss(0, 10), b - 40 + rng.gauss(0, 7), 6, 5, col(rng.choice(("#ff9ac4", "#ffd0e2", "#ff7aac"))))
        else:
            c.rect(x - 15, b - 8, x + 15, b, col("#8a8294"), r=2)
            c.rect(x - 4, b - 30, x + 4, b - 6, col("#a8a0b0"))
            c.glow(x, b - 40, 22, "#ffd870", 180)
            c.rect(x - 11, b - 48, x + 11, b - 30, col("#ffe08a"), r=3)
            c.poly([(x - 19, b - 47), (x, b - 62), (x + 19, b - 47)], col("#8a8294"))
    elif level == 19:
        color = ("#ff5a96", "#4ac8e0", "#ffb03a", "#9a6ae0")[f]
        if f % 2 == 0:
            c.ell(x, b - 16, 18, 17, col(color))
            c.ell(x - 6, b - 23, 5, 4, col("#ffffff", 210))
        else:
            c.rect(x - 3, b - 30, x + 3, b, col("#fff8f0"))
            c.ell(x, b - 40, 16, 16, col(color))
            c.line([(x + math.cos(t / 3.0) * t * 0.7, b - 40 + math.sin(t / 3.0) * t * 0.7) for t in range(20)], col("#ffffff"), 3.5)
    else:
        if f < 2:
            c.rect(x - 16, b - (50 if f else 34), x + 16, b, col("#35685a"), r=5)
            c.glow(x, b - 22, 18, "#6affc0", 170)
            c.line([(x - 6, b - 14), (x, b - 30), (x + 6, b - 14)], col("#c8ffe4"), 3)
        else:
            for _ in range(10):
                px = x + rng.uniform(-20, 20)
                c.line([(x + (px - x) * 0.4, b), (px, b - rng.uniform(12, 34))], col(rng.choice(("#4f9f4a", "#3a8a50"))), 4)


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
        elif level > 10:
            decor_more(c, rng, level, f, x, b)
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
    plants = {1: "#3f8f3a", 6: "#7a6a2c", 9: "#2f9c78", 11: "#c8761c", 13: "#1d9a7a", 16: "#6a9a24", 18: "#d8648c",
              20: "#3a8a5a"}
    if level in plants:
        color = plants[level]
        for dx, h in ((-18, 90), (0, 140), (17, 70)):
            pts = [(x + dx + math.sin(t * 0.8 + dx) * 6, t * h / 10.0) for t in range(11)]
            c.line(pts, col(color), 4)
            for p in pts[1::2]:
                c.ell(p[0] + rng.choice((-7, 7)), p[1], 9, 5, col(mix(color, "#ffffff", 0.18)))
            c.ell(pts[-1][0], pts[-1][1], 6, 8, col(mix(color, "#ffffff", 0.3)))
        return c.done()
    chain = {2: "#7a4a28", 3: "#8fb8d8", 4: "#2a181a", 5: "#6a6488", 7: "#3a4680", 8: "#6a4a98", 10: "#c79a2e",
             12: "#3a3a40", 14: "#22262e", 15: "#6a7094", 17: "#3a3c2a", 19: "#fff4fa"}[level]
    light = {2: "#ffc23a", 3: "#a8e8ff", 4: "#ff7a18", 5: "#ffb23a", 7: "#19d9ff", 8: "#d85cf0", 10: "#fff0a0",
             12: "#ffc04a", 14: "#ff6a4a", 15: "#5ad8ff", 17: "#e8d860", 19: "#ff7ab0"}[level]
    for k in range(7):
        c.ell(x, 6 + k * 13, 4, 8, col(chain))
    c.glow(x, 116, 48, light, 190)
    if level in (8, 15, 19):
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


WALLS_MORE = [wall_autumn, wall_timber, wall_mushroom, wall_steel, wall_moon, wall_slime, wall_sandbag, wall_blossom,
              wall_candy, wall_ruins]
SCENES_MORE = [scene_autumn, scene_timber, scene_mushroom, scene_steel, scene_space, scene_slime, scene_rain,
               scene_blossom, scene_candy, scene_ruins]
WALLS = [wall_jungle, wall_desert, wall_snow, wall_lava, wall_castle, wall_grave, wall_neon, wall_crystal,
         wall_ocean, wall_temple]
SCENES = [scene_jungle, scene_desert, scene_snow, scene_lava, scene_castle, scene_grave, scene_neon,
          scene_crystal, scene_ocean, scene_temple]
WALLS += WALLS_MORE
SCENES += SCENES_MORE


# how much of the sky shows through the far and near scenery of each level
FADE = [(0.0, 0.10), (0.0, 0.18), (0.18, 0.20), (0.0, 0.0), (0.0, 0.0), (0.10, 0.34), (0.0, 0.08), (0.28, 0.55),
        (0.08, 0.22), (0.05, 0.10),
        (0.12, 0.30), (0.20, 0.48), (0.10, 0.20), (0.05, 0.12), (0.0, 0.18), (0.10, 0.25), (0.10, 0.20), (0.08, 0.30),
        (0.10, 0.28), (0.08, 0.28)]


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
    for n in [int(a) for a in sys.argv[1:]] or range(1, 21):
        make(n)
        print("level", n, "done")
