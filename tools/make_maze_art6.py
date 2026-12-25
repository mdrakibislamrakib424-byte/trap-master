#!/usr/bin/env python3
"""Art of the ten "impossible" levels 101-110 (world 6). Each one is a colour-turned copy of a castle / hell
set (levels 88-100) so that no two look alike. Also prints the EDGES and AIR lines for maze_theme.gd.
Run:  python3 tools/make_maze_art6.py"""
import colorsys
import os
import re
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, 'assets', 'art', 'maze')
PARTS = ['cap', 'decor', 'far', 'hang', 'near', 'sky', 'spike_d', 'spike_l', 'spike_r', 'spike_u', 'under', 'wall']
# level: (source art, hue turn in degrees, brightness, saturation)
SPEC = {101: (92, 150, 0.95, 1.10), 102: (93, 210, 0.95, 1.15), 103: (94, 270, 1.00, 1.15), 104: (95, 320, 0.95, 1.20),
        105: (96, 110, 0.95, 1.10), 106: (97, 45, 0.90, 1.20), 107: (98, 185, 0.95, 1.15), 108: (99, 235, 0.90, 1.20),
        109: (90, 285, 0.95, 1.15), 110: (100, 340, 0.90, 1.25)}


def rgb_to_hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a.max(-1), a.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m & (mx == r), ((g - b) / np.where(m, d, 1)) % 6, 0)
    gc = np.where(m & (mx == g) & (mx != r), (b - r) / np.where(m, d, 1) + 2, 0)
    bc = np.where(m & (mx == b) & (mx != r) & (mx != g), (r - g) / np.where(m, d, 1) + 4, 0)
    h = (rc + gc + bc) / 6.0
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return np.stack([h % 1.0, s, mx], -1)


def hsv_to_rgb(a):
    h, s, v = a[..., 0], a[..., 1], a[..., 2]
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    out = np.zeros(a.shape)
    for k, (rr, gg, bb) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        m = i == k
        out[..., 0] = np.where(m, rr, out[..., 0])
        out[..., 1] = np.where(m, gg, out[..., 1])
        out[..., 2] = np.where(m, bb, out[..., 2])
    return out


def turn(img, deg, bright, sat):
    a = np.asarray(img.convert('RGBA'), dtype=np.float64) / 255.0
    hsv = rgb_to_hsv(a[..., :3])
    hsv[..., 0] = (hsv[..., 0] + deg / 360.0) % 1.0
    hsv[..., 1] = np.clip(hsv[..., 1] * sat, 0, 1)
    hsv[..., 2] = np.clip(hsv[..., 2] * bright, 0, 1)
    rgb = hsv_to_rgb(hsv)
    alpha = a[..., 3]
    rgb = np.where(alpha[..., None] > 0, rgb, 0.0)            # no hidden colour under clear pixels (smaller files)
    out = np.dstack([rgb, alpha])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA')


def turn_hex(hexcol, deg, bright, sat):
    r, g, b = (int(hexcol[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    r, g, b = colorsys.hsv_to_rgb((h + deg / 360.0) % 1.0, min(1.0, s * sat), min(1.0, v * bright))
    return '#%02x%02x%02x' % (round(r * 255), round(g * 255), round(b * 255))


def theme_lists():
    t = open(os.path.join(ROOT, 'scripts', 'levels', 'room', 'maze_theme.gd')).read()
    edges = re.findall(r'"(#[0-9a-fA-F]{6})"', t[t.index('const EDGES'):t.index(']', t.index('const EDGES'))])
    body = t[t.index('const AIR'):]
    airs = re.findall(r'^\s*\["(#[0-9a-fA-F]{6})", ([-\d.]+), ([-\d.]+), (\d+), ([\d.]+)\]', body, re.M)
    return edges, airs


def main():
    edges, airs = theme_lists()
    lines_e, lines_a = [], []
    for n, (src, deg, br, sat) in SPEC.items():
        for p in PARTS:
            im = turn(Image.open(os.path.join(DIR, '%d_%s.png' % (src, p))), deg, br, sat)
            im.save(os.path.join(DIR, '%d_%s.png' % (n, p)), optimize=True)
        lines_e.append(turn_hex(edges[src - 1], deg, 1.0, 1.0))
        c, fall, drift, amount, size = airs[src - 1]
        lines_a.append('    ["%s", %s, %s, %s, %s],    # %d' % (turn_hex(c, deg, 1.0, 1.0), fall, drift, amount, size, n))
    print('EDGES:', ', '.join('"%s"' % e for e in lines_e))
    print('\n'.join(lines_a))


if __name__ == '__main__':
    main()
