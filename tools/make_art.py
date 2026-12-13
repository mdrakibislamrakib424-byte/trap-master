#!/usr/bin/env python3
"""Phase 10 pixel art generator. Draws every sprite on a small canvas, adds a dark
outline and saves it upscaled 2x into assets/art/.  Usage: python3 tools/make_art.py
(Needs Pillow. The PNGs are committed, so the game build does not need it.)"""
import json, math, os, random
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), '..')
OUT = os.path.join(ROOT, 'assets', 'art')
INK = (16, 12, 24, 255)


def rgb(h, a=255):
    h = h.lstrip('#'); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c, d, t):
    return tuple(int(c[i] + (d[i] - c[i]) * t) for i in range(3)) + (c[3],)


def light(c, t=0.3): return mix(c, (255, 255, 255, 255), t)
def dark(c, t=0.3): return mix(c, (0, 0, 0, 255), t)


def canvas(w, h):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def outline(im, color=INK):
    src = im.load(); out = im.copy(); dst = out.load(); w, h = im.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + dx < w and 0 <= y + dy < h and src[x + dx, y + dy][3] > 200:
                        dst[x, y] = color; break
    return out


def save(im, name, scale=2):
    im.resize((im.width * scale, im.height * scale), Image.NEAREST).save(os.path.join(OUT, name + '.png'))


def sheet(frames):
    w, h = frames[0].size
    s = Image.new('RGBA', (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.paste(f, (i * w, 0))
    return s


def silhouette(im):
    s = Image.new('RGBA', im.size, (255, 255, 255, 0))
    s.putalpha(im.getchannel('A'))
    return s


# ------------------------------------------------------------------ player (10.2)
# Frame: 32 x 40 art px, feet on the bottom row, faces right. Body is 18 x 28.
FRAMES = [('idle', 2), ('run', 6), ('jump', 1), ('fall', 1), ('land', 1), ('dash', 1), ('wall', 1), ('death', 4), ('victory', 4)]


def hero(skin, anim, i):
    im, d = canvas(32, 40)
    body = rgb(skin['body']); acc = rgb(skin['accent']); item = skin.get('accessory', 'none')
    shade = dark(body, 0.28); hi = light(body, 0.28); boot = dark(body, 0.55)
    w, h, dy, lean = 18, 23, 0, 0
    legs = [(-6, 0), (2, 0)]        # (x offset, lift)
    if anim == 'idle': dy = i
    elif anim == 'run':
        legs = [[(-8, 0), (4, 2)], [(-6, 0), (2, 3)], [(-2, 1), (-1, 0)], [(2, 2), (-6, 0)], [(2, 3), (-5, 0)], [(-1, 0), (-2, 1)]][i]
        dy = -1 if i in (1, 4) else 0; lean = 1
    elif anim == 'jump': w, h = 16, 25; legs = [(-5, 3), (2, 1)]
    elif anim == 'fall': legs = [(-7, 1), (3, 3)]
    elif anim == 'land': w, h = 22, 18; legs = [(-9, 0), (5, 0)]
    elif anim == 'dash': w, h = 22, 19; lean = 3; legs = [(-11, 2), (-6, 4)]
    elif anim == 'wall': w, h = 16, 24; legs = [(-4, 2), (1, 0)]; lean = 1
    elif anim == 'death': w, h = 18 + i, 23 - i * 3; dy = 0
    elif anim == 'victory':
        dy = [0, -3, -5, -3][i]; legs = [(-7, 0), (3, 0)] if i in (0, 2) else [(-6, 1), (2, 1)]
    cx = 16
    bottom = 39 - 4 + dy          # body bottom (legs are 4 px)
    top = bottom - h
    x0, x1 = cx - w // 2 + lean, cx + w // 2 - 1 + lean
    if item == 'cape':
        flap = {'run': (i % 3), 'dash': 3, 'fall': 2, 'victory': i % 2}.get(anim, 0)
        d.polygon([(x0 + 3, top + 9), (x0 - 5 - flap, 37 - flap * 2), (x0 + 4, 36)], fill=acc)
        d.line([(x0 + 2, top + 12), (x0 - 2 - flap, 34 - flap * 2)], fill=dark(acc, 0.25))
    for lx, lift in legs:
        d.rectangle([cx + lx + lean, 35 + dy - lift, cx + lx + 3 + lean, 38 + dy - lift], fill=boot)
    d.rounded_rectangle([x0, top, x1, bottom], radius=3, fill=body)
    d.rectangle([x0 + 1, bottom - 5, x1 - 1, bottom - 1], fill=shade)
    d.line([(x0 + 2, top + 1), (x1 - 3, top + 1)], fill=hi)
    d.line([(x0 + 1, top + 3), (x0 + 1, bottom - 7)], fill=hi)
    d.rectangle([x0 + 1, bottom - 7, x1 - 1, bottom - 6], fill=acc)     # belt
    d.point((cx + lean + 2, bottom - 7), fill=light(acc, 0.6))
    # arms
    if anim == 'victory':
        up = [6, 10, 12, 10][i]
        for ax in (x0 - 2, x1 + 1):
            d.rectangle([ax, top + 12 - up, ax + 1, top + 14], fill=shade)
    elif anim in ('jump', 'wall'):
        d.rectangle([x1 + 1, top + 6, x1 + 2, top + 13], fill=shade)
    elif anim == 'run':
        sw = [3, 1, -1, -3, -1, 1][i]
        d.rectangle([cx - 4 + sw, top + 13, cx - 3 + sw, top + 17], fill=shade)
    # face
    ey = top + 5
    if anim == 'death':
        for ex in (cx - 4 + lean, cx + 3 + lean):
            d.line([(ex, ey), (ex + 3, ey + 3)], fill=INK); d.line([(ex + 3, ey), (ex, ey + 3)], fill=INK)
    elif anim == 'victory' and i >= 1:
        for ex in (cx - 4, cx + 3):
            d.line([(ex, ey + 2), (ex + 1, ey + 1), (ex + 3, ey + 3)], fill=INK)
        d.rectangle([cx - 1, ey + 6, cx + 3, ey + 7], fill=INK)
    else:
        blink = anim == 'idle' and i == 1
        for ex in (cx - 3 + lean, cx + 3 + lean):
            if blink:
                d.line([(ex, ey + 3), (ex + 4, ey + 3)], fill=INK)
            else:
                d.rectangle([ex, ey, ex + 4, ey + 5], fill=(255, 255, 255, 255))
                d.rectangle([ex + 2, ey + 2, ex + 3, ey + 4], fill=INK)
    # accessory
    if item == 'cap':
        d.rectangle([x0, top - 3, x1, top + 2], fill=acc); d.rectangle([x1 - 3, top + 1, x1 + 4, top + 2], fill=dark(acc, 0.2))
        d.line([(x0 + 2, top - 3), (x1 - 4, top - 3)], fill=light(acc, 0.3))
    elif item == 'headband':
        d.rectangle([x0, top + 2, x1, top + 4], fill=acc)
        wave = i % 2 if anim in ('run', 'dash', 'idle') else 1
        d.line([(x0, top + 3), (x0 - 4, top + 5 + wave), (x0 - 7, top + 4 + wave * 2)], fill=acc, width=2)
    elif item == 'hood':
        d.polygon([(x0 - 1, top + 5), (cx - 3, top - 6), (x1 + 1, top + 5), (x1, top + 2), (x0, top + 2)], fill=shade)
        d.rectangle([x0 + 1, top + 12, x1 - 1, top + 14], fill=acc)
    elif item == 'crown':
        gold = rgb('#ffd43b')
        d.polygon([(x0 + 2, top), (x0 + 2, top - 6), (x0 + 5, top - 3), (cx + lean, top - 8), (x1 - 5, top - 3), (x1 - 2, top - 6), (x1 - 2, top)], fill=gold)
        d.point((cx + lean, top - 2), fill=rgb('#e63946'))
    elif item == 'horns':
        d.polygon([(x0 + 1, top + 1), (x0, top - 7), (x0 + 5, top + 1)], fill=acc)
        d.polygon([(x1 - 1, top + 1), (x1, top - 7), (x1 - 5, top + 1)], fill=acc)
    elif item == 'scarf':
        d.rectangle([x0 - 1, top + 13, x1 + 1, top + 16], fill=acc)
        d.rectangle([x0 - 3, top + 15, x0 + 1, top + 20 + (i % 2)], fill=dark(acc, 0.15))
    elif item == 'halo':
        d.ellipse([cx - 7 + lean, top - 8, cx + 6 + lean, top - 4], outline=acc, width=2)
    return outline(im)


def make_heroes():
    data = json.load(open(os.path.join(ROOT, 'data', 'characters.json')))
    for c in data['characters']:
        for s in c['skins']:
            save(sheet([hero(s, a, i) for a, n in FRAMES for i in range(n)]), 'hero_%s_%s' % (c['id'], s['id']))


# ------------------------------------------------------------------ trap art (10.3)
def make_props():
    steel = rgb('#c9cde0')
    im, d = canvas(16, 17)                                   # spike
    d.polygon([(7, 0), (8, 0), (14, 16), (1, 16)], fill=rgb('#ff4d5e'))
    d.polygon([(7, 1), (7, 16), (2, 16)], fill=rgb('#ff8a94'))
    d.line([(7, 1), (7, 6)], fill=(255, 255, 255, 255))
    d.rectangle([1, 15, 14, 16], fill=rgb('#7a2330'))
    save(outline(im), 'spike')

    frames = []                                              # saw, 4 rotation steps
    for f in range(4):
        im, d = canvas(32, 32); c = 15.5
        pts = []
        for k in range(24):
            a = k * math.tau / 24 + f * math.tau / 48
            r = 15 if k % 2 == 0 else 11
            pts.append((c + math.cos(a) * r, c + math.sin(a) * r))
        d.polygon(pts, fill=steel)
        d.ellipse([7, 7, 24, 24], fill=rgb('#9aa0bd'))
        d.ellipse([11, 11, 20, 20], fill=rgb('#2a2d52'))
        d.arc([8, 8, 23, 23], 180, 280, fill=(255, 255, 255, 255))
        d.rectangle([15, 15, 16, 16], fill=rgb('#ff4d5e'))
        frames.append(outline(im))
    save(sheet(frames), 'saw')

    random.seed(3)
    im, d = canvas(32, 32)                                   # rock
    d.polygon([(8, 2), (22, 1), (30, 10), (29, 23), (20, 30), (8, 29), (2, 20), (1, 9)], fill=rgb('#6c6f8e'))
    d.polygon([(8, 3), (21, 2), (15, 10), (4, 12)], fill=rgb('#8d90b0'))
    d.polygon([(29, 22), (20, 29), (9, 28), (20, 22)], fill=rgb('#4a4d68'))
    d.line([(12, 6), (16, 13), (13, 19), (19, 25)], fill=rgb('#2b2d42'))
    save(outline(im), 'rock')

    frames = []                                              # bomb: calm, red
    for col in ('#2b2d47', '#c63a46'):
        im, d = canvas(20, 24)
        d.ellipse([2, 6, 17, 22], fill=rgb(col)); d.ellipse([5, 9, 8, 12], fill=(255, 255, 255, 200))
        d.rectangle([7, 4, 12, 7], fill=steel); d.line([(10, 4), (13, 1)], fill=rgb('#c9a86a'))
        d.point((14, 0), fill=rgb('#ffcf6b'))
        frames.append(outline(im))
    save(sheet(frames), 'bomb')

    frames = []                                              # pop-up monster
    for f in range(2):
        im, d = canvas(24, 22)
        body = rgb('#7a3fc9')
        d.ellipse([1, 1, 22, 24], fill=body); d.rectangle([1, 12, 22, 21], fill=body)
        d.polygon([(3, 5), (2, 0), (7, 3)], fill=light(body, 0.4)); d.polygon([(20, 5), (21, 0), (16, 3)], fill=light(body, 0.4))
        d.ellipse([4, 4, 9, 8], fill=light(body, 0.3))
        for ex in (6, 14):
            d.rectangle([ex, 7, ex + 4, 11], fill=(255, 255, 255, 255)); d.rectangle([ex + 2, 8, ex + 3, 10], fill=INK)
        d.rectangle([5, 14, 18, 17 + f], fill=rgb('#2a0614'))
        for tx in range(5, 18, 3):
            d.polygon([(tx, 14), (tx + 2, 14), (tx + 1, 16)], fill=(255, 255, 255, 255))
        frames.append(outline(im))
    save(sheet(frames), 'monster')

    for name, frame_col, panel, glyph in (('door', '#3a2a10', '#c98a1a', '#ffd966'),
                                          ('door_trick', '#10301f', '#1f7a46', '#7dffa0'),
                                          ('door_wood', '#2c180c', '#6b3f22', '#c98f5a')):
        im, d = canvas(32, 54)
        d.rounded_rectangle([0, 0, 31, 53], radius=9, fill=rgb(frame_col))
        d.rounded_rectangle([3, 3, 28, 53], radius=7, fill=rgb(panel))
        for px in (10, 16, 22):
            d.line([(px, 6), (px, 53)], fill=dark(rgb(panel), 0.25))
        d.rectangle([7, 8, 24, 20], fill=dark(rgb(panel), 0.35)); d.rectangle([9, 10, 22, 18], fill=rgb(glyph))
        d.line([(10, 11), (14, 11)], fill=(255, 255, 255, 255))
        d.ellipse([22, 28, 25, 31], fill=rgb(glyph))
        d.arc([3, 3, 28, 30], 180, 360, fill=rgb(glyph))
        save(outline(im), name)

    im, d = canvas(20, 20)                                   # star
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5; r = 9.5 if k % 2 == 0 else 4.2
        pts.append((9.5 + math.cos(a) * r, 10 + math.sin(a) * r))
    d.polygon(pts, fill=rgb('#ffd43b')); d.line([(9, 3), (9, 8)], fill=(255, 255, 255, 255)); d.point((7, 9), fill=(255, 255, 255, 255))
    save(outline(im), 'star')

    glow = Image.new('RGBA', (128, 128), (255, 255, 255, 0))  # soft light (additive)
    px = glow.load()
    for y in range(128):
        for x in range(128):
            r = math.hypot(x - 63.5, y - 63.5) / 63.5
            px[x, y] = (255, 255, 255, int(255 * max(0.0, 1.0 - r) ** 2))
    glow.save(os.path.join(OUT, 'glow.png'))

    random.seed(9)
    im, d = canvas(64, 16)                                   # lava surface, tiles sideways
    d.rectangle([0, 3, 63, 15], fill=rgb('#d9480f'))
    for x in range(64):
        y = 3 + int(round(math.sin(x * math.tau / 32) * 1.5))
        d.line([(x, y), (x, y + 2)], fill=rgb('#ffa94d')); d.point((x, y), fill=rgb('#ffe08a'))
    for _ in range(14):
        x, y = random.randrange(1, 61), random.randrange(8, 14)
        d.rectangle([x, y, x + 2, y + 1], fill=rgb(random.choice(['#ffa94d', '#a8330a'])))
    save(im, 'lava')


# ------------------------------------------------------------------ tiles (10.5)
def tile(world, top_col, fill_col):
    """32x32 art tile pair: left = surface tile, right = inner tile (saved at 2x = 64px)."""
    random.seed(100 + world)
    fill = rgb(fill_col); top = rgb(top_col)
    im, d = canvas(64, 32)
    d.rectangle([0, 0, 63, 31], fill=fill)
    for ox in (0, 32):
        if world in (3, 5):          # bricks
            for row in range(4):
                y = row * 8; off = 0 if row % 2 == 0 else 8
                d.line([(ox, y + 7), (ox + 31, y + 7)], fill=dark(fill, 0.4))
                for x in range(off, 32, 16):
                    d.line([(ox + x, y), (ox + x, y + 6)], fill=dark(fill, 0.4))
                    d.line([(ox + x + 1, y), (ox + min(31, x + 14), y)], fill=light(fill, 0.1))
        else:                        # stones / soil
            for _ in range(11):
                x, y = random.randrange(1, 27), random.randrange(2, 28)
                w, h = random.randrange(2, 5), random.randrange(2, 4)
                d.rectangle([ox + x, y, ox + x + w, y + h], fill=dark(fill, random.choice([0.18, 0.3])))
                d.line([(ox + x, y), (ox + x + w - 1, y)], fill=light(fill, 0.14))
        if world == 3 and ox:        # glowing cracks (inner tile only)
            d.line([(ox + 6, 12), (ox + 10, 17), (ox + 8, 22)], fill=rgb('#ff8a3d'))
    # surface layer on the left tile
    d.rectangle([0, 0, 31, 5], fill=top)
    d.line([(0, 0), (31, 0)], fill=light(top, 0.45))
    d.line([(0, 6), (31, 6)], fill=dark(top, 0.4))
    for x in range(0, 32, 2):
        depth = random.randrange(0, 5)
        if depth and world != 5:     # grass, sand drips, lava drips, icicles
            col = light(top, 0.4) if world == 4 else top
            d.line([(x, 6), (x, 6 + depth)], fill=col)
    if world == 1:
        for x in (3, 14, 25):
            d.point((x, 2), fill=rgb('#d8ff9a'))
    if world == 5:
        for x in range(2, 32, 8):
            d.rectangle([x, 2, x + 3, 3], fill=dark(top, 0.45))
    save(im.crop((0, 0, 32, 32)), 'tile_top_%d' % world)
    save(im.crop((32, 0, 64, 32)), 'tile_fill_%d' % world)


def make_small():
    frames = []                                              # flag cloth, waving (tinted by the game)
    for f in range(2):
        im, d = canvas(24, 18)
        d.polygon([(1, 1), (12, 2 + f * 2), (22, 7 + (1 - f) * 2), (12, 11 + f * 2), (1, 16)], fill=(230, 230, 236, 255))
        d.line([(2, 2), (11, 3 + f * 2)], fill=(255, 255, 255, 255))
        d.line([(2, 14), (11, 10 + f * 2)], fill=(170, 170, 184, 255))
        d.rectangle([6, 7, 9, 9], fill=(150, 150, 166, 255))
        frames.append(outline(im))
    save(sheet(frames), 'flag')
    white, grey, shade = (255, 255, 255, 255), (214, 214, 222, 255), (150, 150, 165, 255)
    im, d = canvas(12, 20)                                   # icicle (tinted)
    d.polygon([(1, 1), (10, 1), (6, 18), (5, 18)], fill=grey); d.line([(3, 2), (5, 14)], fill=white); d.line([(8, 2), (6, 14)], fill=shade)
    save(outline(im), 'p_icicle')
    im, d = canvas(16, 16)                                   # rock (tinted)
    d.polygon([(4, 1), (11, 1), (14, 6), (13, 12), (8, 14), (2, 11), (1, 5)], fill=grey)
    d.polygon([(4, 2), (10, 2), (6, 6), (2, 6)], fill=white); d.line([(7, 6), (10, 9), (9, 12)], fill=shade)
    save(outline(im), 'p_rock')
    im, d = canvas(16, 16)                                   # orb (tinted)
    d.ellipse([1, 1, 14, 14], fill=shade); d.ellipse([3, 3, 12, 12], fill=grey); d.ellipse([5, 5, 9, 9], fill=white)
    save(outline(im), 'p_orb')
    im, d = canvas(16, 16)                                   # meteor
    d.ellipse([1, 1, 14, 14], fill=rgb('#e8590c')); d.ellipse([4, 4, 11, 11], fill=rgb('#ffd43b'))
    d.rectangle([6, 6, 8, 8], fill=rgb('#fff3bf')); d.point((3, 10), fill=rgb('#7a2a0a')); d.point((11, 3), fill=rgb('#7a2a0a'))
    save(outline(im), 'p_meteor')
    im, d = canvas(16, 16)                                   # snowball
    d.ellipse([1, 1, 14, 14], fill=rgb('#a5c8f0')); d.ellipse([1, 1, 12, 12], fill=rgb('#eef6ff')); d.rectangle([4, 4, 5, 5], fill=white)
    save(outline(im), 'p_snow')
    im, d = canvas(16, 16)                                   # tumbleweed
    random.seed(5)
    d.ellipse([1, 1, 14, 14], fill=rgb('#a87b3a'))
    for _ in range(12):
        d.line([(random.randrange(2, 14), random.randrange(2, 14)), (random.randrange(2, 14), random.randrange(2, 14))], fill=rgb(random.choice(['#6e4a1c', '#d2a862'])))
    save(outline(im), 'p_tumble')


def make_tiles():
    tile(0, '#4a4f9c', '#1b1d3a')
    for w in json.load(open(os.path.join(ROOT, 'data', 'worlds.json')))['worlds']:
        tile(w['id'], w['theme']['block_top'], w['theme']['block_fill'])


# ------------------------------------------------------------------ parallax (10.4)
BW, BH = 960, 360      # art px; saved at 2x = 1920 x 720, tiles sideways


def ridge(d, base, amp, col, seed, step=1):
    random.seed(seed)
    waves = [(random.randrange(2, 5), random.random() * 6.3, 0.6), (random.randrange(6, 11), random.random() * 6.3, 0.3),
             (random.randrange(14, 22), random.random() * 6.3, 0.1)]
    for x in range(0, BW, step):
        y = base - sum(math.sin(x / BW * math.tau * f + p) * a for f, p, a in waves) * amp
        d.rectangle([x, int(y), x + step - 1, BH], fill=col)


def wrap_poly(d, pts, col):
    for off in (-BW, 0, BW):
        d.polygon([(x + off, y) for x, y in pts], fill=col)


def backgrounds():
    looks = {1: ('#123123', '#0d2418'), 2: ('#4a2f16', '#35210f'), 3: ('#3d0f08', '#240806'),
             4: ('#1b3f63', '#12304d'), 5: ('#261238', '#180a26'), 0: ('#1b1d3a', '#12132a')}
    for world, (far_c, near_c) in looks.items():
        far, near = rgb(far_c), rgb(near_c)
        im, d = canvas(BW, BH)
        if world == 4:
            random.seed(41)
            for i in range(14):
                x = i * BW // 14 + random.randrange(-20, 20); h = random.randrange(80, 170); w = random.randrange(60, 110)
                wrap_poly(d, [(x - w, BH), (x, BH - h), (x + w, BH)], far)
                wrap_poly(d, [(x - w // 4, BH - h + h // 4), (x, BH - h), (x + w // 4, BH - h + h // 4)], rgb('#9ad8ff'))
            ridge(d, 330, 14, far, 4)
        else:
            ridge(d, 250 if world != 2 else 270, 45 if world != 2 else 30, far, world + 1)
        if world == 3:
            wrap_poly(d, [(250, BH), (380, 130), (420, 130), (560, BH)], far)
            d.rectangle([384, 130, 416, 134], fill=rgb('#ff6b3d'))
        save(im, 'bg_far_%d' % world)

        im, d = canvas(BW, BH)
        random.seed(70 + world)
        if world == 1:                                   # pine trees
            for i in range(34):
                x = i * BW // 34 + random.randrange(-12, 12); h = random.randrange(60, 130)
                wrap_poly(d, [(x - 2, BH), (x - 2, BH - 30), (x + 3, BH - 30), (x + 3, BH)], near)
                for k in range(3):
                    y = BH - 24 - k * h // 4
                    wrap_poly(d, [(x - 24 + k * 5, y), (x, y - h // 3), (x + 24 - k * 5, y)], near)
        elif world == 2:                                 # pyramids and cacti
            for x, h in ((150, 100), (260, 65), (650, 120)):
                wrap_poly(d, [(x - h, BH - 20), (x, BH - 20 - h), (x + h, BH - 20)], near)
            for x in (40, 420, 500, 830, 900):
                d.rectangle([x, BH - 70, x + 7, BH], fill=near); d.rectangle([x - 12, BH - 55, x, BH - 49], fill=near)
                d.rectangle([x - 12, BH - 66, x - 7, BH - 49], fill=near); d.rectangle([x + 7, BH - 45, x + 18, BH - 39], fill=near)
                d.rectangle([x + 13, BH - 60, x + 18, BH - 39], fill=near)
        elif world == 3:                                 # jagged rocks
            for i in range(26):
                x = i * BW // 26 + random.randrange(-10, 10); h = random.randrange(30, 100)
                wrap_poly(d, [(x - 30, BH), (x - 6, BH - h), (x + 4, BH - h + 14), (x + 12, BH - h - 8), (x + 34, BH)], near)
        elif world == 4:                                 # ice spikes
            for i in range(30):
                x = i * BW // 30 + random.randrange(-10, 10); h = random.randrange(30, 90)
                wrap_poly(d, [(x - 16, BH), (x, BH - h), (x + 16, BH)], near)
        elif world == 5:                                 # castle
            for i in range(9):
                x = i * BW // 9; h = random.randrange(80, 170)
                d.rectangle([x, BH - h, x + 46, BH], fill=near)
                for k in range(0, 46, 12):
                    d.rectangle([x + k, BH - h - 8, x + k + 6, BH - h], fill=near)
                for wy in range(BH - h + 16, BH - 30, 30):
                    d.rectangle([x + 20, wy, x + 25, wy + 9], fill=rgb('#b36bff', 150))
            d.rectangle([0, BH - 40, BW, BH], fill=near)
        else:
            ridge(d, 320, 20, near, 5, 4)
        ridge(d, 345, 7, near, 90 + world)
        save(im, 'bg_near_%d' % world)


# ------------------------------------------------------------------ enemies and bosses (10.6)
# Eyes are drawn by the game (they blink and look at the player), so sprites have none.
def blob(d, box, col):
    d.ellipse(box, fill=dark(col, 0.25))
    x0, y0, x1, y1 = box
    d.ellipse([x0, y0, x1 - 2, y1 - 2], fill=col)
    d.ellipse([x0 + 3, y0 + 2, x0 + (x1 - x0) // 2, y0 + (y1 - y0) // 3], fill=light(col, 0.3))


def pair(name, w, h, fn):
    frames = []
    for f in range(2):
        im, d = canvas(w, h); fn(d, f); frames.append(outline(im))
    save(sheet(frames), name)


def enemies():
    def patroller(d, f):
        blob(d, [1, 2 + f, 20, 18], rgb('#e0573a'))
        for x in (4, 13):
            d.rectangle([x, 17, x + 4, 19 - (f if x == 4 else 1 - f)], fill=rgb('#8a2f1f'))
    pair('e_patroller', 22, 20, patroller)

    def hopper(d, f):
        blob(d, [1, 1 + f * 2, 18, 19], rgb('#8a63d2'))
    pair('e_hopper', 20, 20, hopper)

    def flyer(d, f):
        wing = rgb('#5a478f')
        y = 3 if f == 0 else 14
        d.polygon([(15, 8), (1, y), (5, 13), (14, 13)], fill=wing); d.polygon([(22, 8), (36, y), (32, 13), (23, 13)], fill=wing)
        d.ellipse([12, 4, 25, 17], fill=rgb('#2c2150'))
        d.polygon([(13, 7), (14, 0), (18, 5)], fill=rgb('#2c2150')); d.polygon([(24, 7), (23, 0), (19, 5)], fill=rgb('#2c2150'))
        d.point((17, 14), fill=(255, 255, 255, 255)); d.point((20, 14), fill=(255, 255, 255, 255))
    pair('e_flyer', 38, 19, flyer)

    def shooter(d, f):
        d.rectangle([1, 16, 26, 23], fill=rgb('#3b3b4a'))
        for x in (4, 12, 20):
            d.rectangle([x, 19, x + 3, 21], fill=rgb('#8a8ca6'))
        blob(d, [3, 4, 24, 20], rgb('#62627c'))
    pair('e_shooter', 28, 24, shooter)

    def chaser(d, f):
        blob(d, [1, 1, 26, 21], rgb('#2e8b57'))
        d.rectangle([7, 13, 21, 14 + f * 3], fill=rgb('#3d0510'))
        for x in range(7, 21, 4):
            d.polygon([(x, 13), (x + 3, 13), (x + 1, 15)], fill=(255, 255, 255, 255))
        for x in (5, 11, 17):
            d.polygon([(x, 3), (x + 2, 0), (x + 4, 3)], fill=rgb('#8fd9a8'))
    pair('e_chaser', 28, 22, chaser)

    def stump(d, f):
        wood = rgb('#7a5230')
        d.rectangle([2, 4, 25, 22], fill=wood); d.rectangle([2, 4, 6, 22], fill=dark(wood, 0.3))
        for x in (10, 16, 22):
            d.line([(x, 8), (x, 20)], fill=dark(wood, 0.3))
        d.ellipse([2, 0, 25, 8], fill=rgb('#c9985f')); d.ellipse([7, 2, 20, 6], outline=rgb('#8d6636'))
        d.polygon([(1, 22), (4, 17), (7, 22)], fill=wood); d.polygon([(20, 22), (24, 17), (26, 22)], fill=wood)
        d.rectangle([3, 14, 5, 15], fill=rgb('#4f7a35'))
    pair('e_stump', 28, 23, stump)

    def worm_head(d, f):
        blob(d, [1, 1, 58, 26], rgb('#d9944d'))
        d.rectangle([22, 15, 38, 21 + f], fill=rgb('#4a0810'))
        for x in range(23, 38, 4):
            d.polygon([(x, 15), (x + 3, 15), (x + 1, 18)], fill=(255, 255, 255, 255))
    pair('e_worm_head', 60, 28, worm_head)
    im, d = canvas(60, 18)
    body = rgb('#c2813f')
    d.rectangle([1, 0, 58, 17], fill=body); d.rectangle([1, 0, 8, 17], fill=dark(body, 0.25)); d.rectangle([44, 0, 50, 17], fill=light(body, 0.2))
    d.line([(1, 16), (58, 16)], fill=rgb('#8e5a24'), width=2)
    d.line([(0, 0), (0, 17)], fill=INK); d.line([(59, 0), (59, 17)], fill=INK)
    save(im, 'e_worm_body')

    def leaper(d, f):
        blob(d, [1, 1 + f, 20, 20], rgb('#ff6b1a'))
        d.ellipse([6, 7 + f, 15, 16], fill=rgb('#ffd43b'))
    pair('e_leaper', 22, 22, leaper)

    def ice(d, f):
        blob(d, [1, 1, 26, 18], rgb('#74c0fc'))
        d.line([(6, 14), (10, 17)], fill=rgb('#d0ebff')); d.line([(18, 4 + f), (22, 7 + f)], fill=(255, 255, 255, 255))
    pair('e_ice', 28, 20, ice)

    def shadow(d, f):
        col = rgb('#1f0d38')
        d.rounded_rectangle([1, 1, 16, 24], radius=3, fill=col)
        for x in (2, 7, 12):
            d.polygon([(x, 24), (x + 3, 24), (x + 1 + f, 27)], fill=col)
        d.rounded_rectangle([1, 1, 16, 24], radius=3, outline=rgb('#b34dff'))
    pair('e_shadow', 18, 28, shadow)


def part(name, im):
    im = outline(im)
    save(im, name, 4)
    save(silhouette(im), name + '_flash', 4)


def bosses():
    # art is quarter size (saved 4x); the game stretches each part to its hit area
    stone, moss = rgb('#6b7a5a'), rgb('#4f7a35')
    im, d = canvas(55, 55)                                    # root golem body
    d.rounded_rectangle([1, 1, 53, 53], radius=6, fill=stone)
    d.rectangle([1, 1, 53, 7], fill=moss)
    random.seed(1)
    for _ in range(16):
        x, y = random.randrange(3, 46), random.randrange(10, 46)
        d.rectangle([x, y, x + random.randrange(4, 9), y + random.randrange(3, 7)], fill=dark(stone, random.choice([0.15, 0.3])))
    for x in (12, 27, 41):
        d.line([(x, 7), (x - 3, 18), (x + 1, 26)], fill=moss, width=2)
    part('b_golem_body', im)
    im, d = canvas(30, 18)                                    # root golem head
    d.rounded_rectangle([1, 4, 28, 16], radius=3, fill=light(stone, 0.1))
    d.polygon([(3, 5), (8, 0), (13, 5)], fill=moss); d.polygon([(17, 5), (23, 0), (27, 5)], fill=moss)
    d.line([(3, 14), (26, 14)], fill=dark(stone, 0.35))
    part('b_golem_head', im)
    im, d = canvas(17, 17); blob(d, [1, 1, 15, 15], dark(stone, 0.05)); d.line([(5, 8), (11, 11)], fill=dark(stone, 0.4)); part('b_golem_fist', im)

    gold, blue = rgb('#d9a82b'), rgb('#2f5fa8')
    im, d = canvas(55, 82)                                    # sand pharaoh (feet at bottom)
    d.polygon([(2, 80), (9, 34), (45, 34), (52, 80)], fill=gold)
    for i in range(5):
        y = 72 - i * 8
        d.rectangle([7 + i, y, 47 - i, y + 2], fill=blue)
    d.rectangle([14, 2, 39, 30], fill=gold)
    for x in range(14, 40, 5):
        d.rectangle([x, 2, x + 2, 30], fill=blue)
    d.rectangle([19, 9, 34, 25], fill=rgb('#e0b58a')); d.line([(23, 21), (30, 21)], fill=INK)
    d.rectangle([25, 26, 29, 34], fill=blue); d.ellipse([24, 0, 30, 5], fill=rgb('#ff4d5e'))
    part('b_pharaoh', im)

    rock = rgb('#4a2c2a')
    im, d = canvas(55, 60)                                    # magma titan body
    d.rounded_rectangle([3, 1, 51, 58], radius=5, fill=rock)
    d.rectangle([1, 2, 10, 14], fill=light(rock, 0.12)); d.rectangle([44, 2, 53, 14], fill=light(rock, 0.12))
    part('b_titan_body', im)
    im, d = canvas(30, 19)                                    # magma titan head
    d.rounded_rectangle([1, 5, 28, 17], radius=3, fill=light(rock, 0.14))
    for x in (4, 12, 20):
        d.polygon([(x, 6), (x + 3, 0), (x + 6, 6)], fill=rgb('#ff6a1a'))
    part('b_titan_head', im)

    ice, deep = rgb('#9fd8ff'), rgb('#3a7bd5')
    im, d = canvas(55, 80)                                    # frost queen
    d.polygon([(2, 78), (19, 28), (35, 28), (52, 78)], fill=deep)
    d.polygon([(10, 78), (27, 31), (44, 78)], fill=ice)
    d.line([(18, 34), (4, 48)], fill=ice, width=4); d.line([(36, 34), (50, 48)], fill=ice, width=4)
    d.line([(27, 34), (27, 76)], fill=(255, 255, 255, 255))
    d.ellipse([17, 9, 38, 30], fill=rgb('#e7f5ff'))
    for i in range(5):
        x = 18 + i * 4
        d.polygon([(x, 12), (x + 2, 1 + (i % 2) * 3), (x + 4, 12)], fill=rgb('#74c0fc'))
    d.line([(24, 25), (30, 25)], fill=deep)
    part('b_queen', im)

    skin = rgb('#2a0d40'); edge = rgb('#b34dff')
    im, d = canvas(55, 55)                                    # devil king body
    d.polygon([(1, 53), (8, 2), (46, 2), (53, 53)], fill=skin)
    d.line([(8, 2), (1, 53)], fill=edge); d.line([(46, 2), (53, 53)], fill=edge)
    d.polygon([(27, 8), (18, 53), (36, 53)], fill=rgb('#7a1230'))
    d.ellipse([22, 10, 32, 20], fill=rgb('#ffcf33')); d.ellipse([25, 13, 29, 17], fill=rgb('#c63a46'))
    part('b_devil_body', im)
    im, d = canvas(32, 20)                                    # devil king head
    d.rounded_rectangle([2, 7, 29, 18], radius=3, fill=skin)
    d.rounded_rectangle([2, 7, 29, 18], radius=3, outline=edge)
    for x in (5, 13, 21):
        d.polygon([(x, 8), (x + 3, 0), (x + 6, 8)], fill=rgb('#f2bf26'))
    part('b_devil_head', im)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    make_heroes(); make_props(); make_small(); make_tiles(); backgrounds(); enemies(); bosses()
    print('%d art files' % len([f for f in os.listdir(OUT) if f.endswith('.png')]))
