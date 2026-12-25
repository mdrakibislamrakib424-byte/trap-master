#!/usr/bin/env python3
"""Levels 61-100 (World 4 "Frozen", 61-80, and World 5 "Devil Castle", 81-100): four floors, 19 rows.
Harder level by level: more dangers, closer together, faster saws and shorter windows; new kinds of danger come in step by step
(crumbling floors, sliding spikes, fake doors ...). About half of the dangers are hidden. Every level ends with a hidden
spike right before the door. Levels 92-97 are brutal and 98-100 almost impossible - but every level is proven beatable by tools/solve_rooms.py.
Every level has its own route. Boss halls: level 80 (Frost Queen) and 100 (Devil King).
Run:  python3 tools/make_new4.py [numbers]      (the seeds that worked are kept in tools/level_seeds4.json)"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_new3 as N3                                    # noqa: E402
from make_new3 import Tower, compile_route, FL, CELL, OUT, WIDTH, HINT, palette, TOPOFF, ROWS   # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
WIDTH.update({'fake': 3, 'mspike': 6})
HINT.update({
    'fake': 'Some floor crumbles. Do not trust every floor.',
    'mspike': 'Spikes slide along the floor. Time your jump.',
    'lastspike': 'Even the last steps before the door can bite.',
})
MIX_HINT = N3.MIX_HINT

NAMES = {
    61: 'Frost Gate', 62: 'Ice Cave', 63: 'Snow Village', 64: 'Aurora Peak', 65: 'Crystal Spires', 66: 'Frozen Lake',
    67: 'Blizzard Pass', 68: 'Glacier Wall', 69: 'Ice Palace', 70: 'Pine Hollow', 71: 'Yeti Den', 72: 'Frozen Falls',
    73: 'Moonlit Snow', 74: 'Ice Mine', 75: 'Winter Temple', 76: 'Snow Fortress', 77: 'Frozen Ship', 78: 'Cold Catacombs',
    79: 'Storm Summit', 80: 'The Frost Queen', 81: 'Castle Gate', 82: 'The Dungeon', 83: 'Torch Hall', 84: 'Bone Crypt',
    85: 'The Armory', 86: 'Clock Tower', 87: 'Gargoyle Bridge', 88: 'Blood Library', 89: 'Royal Gallery', 90: 'Chain Pit',
    91: 'Cursed Chapel', 92: 'Black Forge', 93: 'Mirror Hall', 94: 'Void Stairs', 95: 'Demon Court', 96: 'Lava Moat',
    97: 'Throne Path', 98: 'Storm Keep', 99: 'Hell Gate', 100: 'The Devil King',
}
SIGNS = {
    61: 'Welcome to the ice. Look at your feet.', 64: 'Not every wall is solid.', 67: 'The wind hides a lot.',
    71: 'Not every wall is solid.', 74: 'Dark tunnels. Look at the floor.', 78: 'Not every wall is solid.',
    80: 'The Frost Queen waits at the end.', 81: 'The castle is full of surprises.', 85: 'Not every wall is solid.',
    90: 'Down here, nothing is what it seems.', 96: 'Not every wall is solid.', 100: 'The Devil King waits at the end.',
}
SECRET = {64, 71, 78, 85, 96}

INTRO = {'spike': 61, 'hide': 61, 'pop': 61, 'pit': 61, 'saw': 61, 'flash': 61, 'fake': 62, 'hs': 62, 'wall': 63,
         'laser': 64, 'rock': 65, 'arc': 67, 'press': 68, 'blink': 69, 'sawv': 71, 'mspike': 73, 'patroller': 75}
VIS = ['spike', 'pit', 'saw', 'flash', 'wall', 'laser', 'rock', 'arc', 'press', 'blink', 'sawv', 'mspike', 'patroller']
HID = ['hide', 'pop', 'hs', 'fake']

try:
    SEEDS = json.load(open(os.path.join(HERE, 'level_seeds4.json')))
except OSError:
    SEEDS = {}


class Tower4(Tower):
    diff = 0.0

    def __init__(self, width):
        super().__init__(width)
        self.occ = set()

    def place(self, k, kind, lo, rng):
        f = FL[k]
        d = self.diff
        n0 = len(self.traps)
        wd = WIDTH[kind]
        for c in range(lo - 1, lo + wd + 1):
            self.occ.add((k, c))
        if kind == 'fake':
            ok = k == 0 or (self.g[f + 2][lo] == '#' and self.g[f + 2][lo + 2] == '#' and self.g[f + 3][lo] == '#')
            if ok:
                self.log.append((lo, 'fake'))
                self.fill(lo, lo + 3, f + 1, f + 1, 'f')
                self.fill(lo, lo + 3, f + 2, f + 2, '^')
                return
            kind = 'pit'
        if kind == 'mspike':
            self.log.append((lo, 'mspike'))
            self.on_floor('moving_spikes', lo, f, count=3, to=[192, 0], speed=int(130 * (1 + 0.5 * d)))
            return
        if kind == 'pit' and d > 0.45:
            # a little wider pit later in the game
            f2 = f
            w = rng.choice((2, 3, 3, 4))
            self.log.append((lo, 'pit'))
            if k == 0:
                self.fill(lo, lo + w, f2 + 1, f2 + 2, '.')
                self.fill(lo, lo + w, f2 + 2, f2 + 2, '^')
            else:
                self.fill(lo, lo + w, f2 + 1, f2 + 1, '^')
                self.fill(lo, lo + w, f2 + 2, f2 + 2, '#')
            return
        super().place(k, kind, lo, rng)
        for t in self.traps[n0:]:
            p = t.setdefault('params', {})
            if t['type'] in ('moving_saw', 'moving_wall'):
                p['speed'] = int(p.get('speed', 150) * (1 + 0.55 * d))
            elif t['type'] in ('laser_trap', 'electric_trap'):
                p['on_time'] = p.get('on_time', 1.2)
                p['off_time'] = round(max(0.8, p.get('off_time', 1.6) * (1 - 0.35 * d)), 2)


def route_seq(k, steps):
    seq = [k]
    for _, tr in steps[:-1]:
        k += 1 if tr in ('ur', 'ut') else -1
        seq.append(k)
    return tuple(seq), tuple(t for _, t in steps[:-1])


USED = set()
for (_n, _nm, _k, _x, _d, _steps, *_r) in N3.L:
    USED.add(route_seq(_k, _steps))


def gen_route(num, legs, hall, seed):
    rng = random.Random(seed * 104729 + num * 31 + 7)
    d = (num - 61) / 39.0
    for _ in range(20000):
        k = rng.choice((0, 1, 2, 3))
        dd = rng.choice((1, -1))
        trans, seq, kk = [], [k], k
        for _i in range(legs - 1):
            opts = []
            if kk < 3:
                opts += [('ur', kk + 1), ('ut', kk + 1)]
            if kk > 0:
                opts += [('ds', kk - 1), ('db', kk - 1)]
            t, kk = rng.choice(opts)
            trans.append(t)
            seq.append(kk)
        if set(seq) != {0, 1, 2, 3} or (hall and kk != 0):
            continue
        lens = [rng.randint(30, 40) + int(10 * d) for _ in range(legs)]
        steps = [(lens[i], trans[i]) for i in range(legs - 1)] + [(lens[-1] if not hall else lens[-1] + 12, 'hall' if hall else None)]
        sig = route_seq(k, steps)
        if sig in USED:
            continue
        x0 = 6 + rng.randint(0, 4)
        try:
            lg, _, _ = compile_route(k, x0, dd, steps)
        except Exception:
            continue
        ok = True
        for i, a in enumerate(lg):
            for b in lg[i + 1:]:
                if a['k'] == b['k'] and not (max(a['cols']) + 3 < min(b['cols']) or max(b['cols']) + 3 < min(a['cols'])):
                    ok = False
        if hall:
            e = lg[-1]['e']
            if lg[-1]['d'] != 1 or any(max(o['cols']) >= e - 2 for o in lg[:-1]):
                ok = False
        span = max(c for g in lg for c in g['cols']) - min(c for g in lg for c in g['cols'])
        if not ok or span > 400:
            continue
        USED.add(sig)
        return k, x0, dd, steps
    raise SystemExit('no route for level %d' % num)


def pool_for(num, rng):
    vis = [k for k in VIS if INTRO[k] <= num]
    hid = [k for k in HID if INTRO.get(k, 61) <= num]
    news = [k for k in vis + hid if INTRO.get(k, 61) >= num - 2]
    feat = rng.sample(vis, min(len(vis), 7 + (num - 61) // 14))
    vis_pool = feat * 2 + news * 3 + vis
    hid_pool = hid * ((len(vis_pool) + len(hid) - 1) // len(hid))
    return vis_pool + hid_pool


EXTRA_DIFF = {}                  # make_new5.py: even faster saws and shorter windows for levels 101-110


def build4(num, k, x, d, steps, seed, gap_shift=0, dens=1.0):
    diff = (num - 61) / 39.0 + EXTRA_DIFF.get(num, 0.0)
    rng = random.Random((seed + SEEDS.get(str(num), 0)) * 7919 + num)
    pool = pool_for(num, rng)
    hall = steps[-1][1] == 'hall'
    legs, holes, blocks = compile_route(k, x, d, steps)
    secret = num in SECRET
    sroom = None
    if secret:
        if d > 0:
            sroom = (x - 10, x - 3)
            legs[0]['cols'].append(x - 3)
        else:
            sroom = (x + 4, x + 11)
            legs[0]['cols'].append(x + 3)
    allc = [c for lg in legs for c in lg['cols']] + ([sroom[0], sroom[1]] if sroom else [])
    shift = max(2 - min(allc), 0)
    for lg in legs:
        if lg['k'] == 3:
            shift = max(shift, 14 - min(lg['cols']))
    width = max(allc) + shift + 3 + (33 if hall else 0)
    T = Tower4(width)
    T.diff = diff

    def sh(v):
        return v + shift
    for lg in legs:
        T.road(lg['k'], sh(min(lg['cols'])), sh(max(lg['cols'])) + 1)
    for row, c0, c1 in holes:
        T.fill(sh(c0), sh(c1) + 1, row, row, '.')
    for r0, r1, c0, c1 in blocks:
        T.fill(sh(c0), sh(c1) + 1, r0, r1, '#')
    glo = max(1, round(3 - 2 * diff)) + gap_shift
    ghi = max(glo + 1, round(7 - 4 * diff) + gap_shift)
    for lg in legs:
        s = lg['d']
        a, e = lg['x'], lg['e']
        end = lg.get('end')
        ms = 6 if lg['first'] else 5
        me = 9 if end == 'hall' else (7 if end is None and lg is not legs[-1] else 6)
        cur = a + s * ms
        stop = e - s * me
        prev = None
        while True:
            kind = rng.choice(pool)
            if kind == prev:
                kind = rng.choice(pool)
            wd = WIDTH[kind]
            lo = cur if s > 0 else cur - (wd - 1)
            hi = lo + wd - 1
            if (s > 0 and hi > stop) or (s < 0 and lo < stop):
                break
            T.place(lg['k'], kind, sh(lo), rng)
            prev = kind
            cur += s * (wd + int(rng.randint(glo, ghi) / dens))
    last = legs[-1]
    T.start(sh(x), FL[k])
    ee = sh(last['e'])
    kf = last['k']
    fs = last['d']
    if hall:
        hs = ee + 1
        T.fill(hs, hs + 31, FL[kf] - 10, FL[kf], '.')
        doorc = hs + 27
        T.door(doorc, FL[kf])
        T.boss = {'type': 'frost_queen' if num == 80 else 'devil_king', 'pos': [(hs + 15) * CELL + 24, T.y(FL[kf])]}
        T.put(doorc - 3, FL[kf], 'hh')
    else:
        doorc = ee
        T.door(ee, FL[kf])
        T.put(ee - 3 * fs - (1 if fs < 0 else 0) + (0 if fs > 0 else 1), FL[kf], 'hh') if False else None
        lo = ee - 3 if fs > 0 else ee + 2
        T.put(lo, FL[kf], 'hh')
    T.log.append((doorc - 4 if fs > 0 else doorc + 2, 'lastspike'))
    if num <= 80:                                       # fake doors in the frozen world
        free = [c for c in range(min(sh(last['x']), ee) + 8, max(sh(last['x']), ee) - 8)
                if all((kf, c + j) not in T.occ for j in range(-2, 4)) and abs(c - doorc) > 9]
        rng.shuffle(free)
        placed = []
        for c in free:
            if all(abs(c - q) > 10 for q in placed):
                T.on_floor('fake_door', c, FL[kf], w=64)
                T.log.append((c, 'fakedoor'))
                placed.append(c)
                for j in range(-2, 4):
                    T.occ.add((kf, c + j))
            if len(placed) >= 2:
                break
    if sroom:
        T.secret(sh(sroom[0]), sh(sroom[1]), FL[k] - TOPOFF, FL[k], (sh(sroom[0]) + sh(sroom[1])) // 2)
    # sections
    marks, groups, lastc = [], [], -99
    for c, kind in sorted(T.log):
        if c - lastc >= 8 or not groups:
            groups.append([])
            marks.append(max(2, c - 4))
        groups[-1].append(kind)
        lastc = c
    out_m, out_h = [], [N3.START_HINT]
    for m, g in zip(marks, groups):
        if out_m and m <= out_m[-1]:
            continue
        out_m.append(m)
        out_h.append(HINT[g[0]] if len(set(g)) == 1 else MIX_HINT)
    wall, edge, back, spike = palette(num)
    sign = SIGNS.get(num, '')
    data = {'id': num, 'name': NAMES[num], 'world': 4 if num <= 80 else 5 if num <= 100 else 6, 'theme': num, 'max_tier': 2, 'requires': '',
            'map': T.rows(), 'palette': {'wall': wall, 'edge': edge, 'back': back, 'spike': spike},
            'traps': T.traps, 'checkpoints': [[m * CELL, 600] for m in out_m], 'hints': out_h,
            'signs': [{'pos': [70, 64], 'text': sign, 'size': 22}] if sign else []}
    if T.enemies:
        data['enemies'] = T.enemies
    if T.secrets:
        data['secrets'] = T.secrets
    if T.boss:
        data['boss'] = T.boss
        data['exit_locked_until_boss'] = True
    with open(os.path.join(OUT, 'level_%d.json' % num), 'w') as fh:
        json.dump(data, fh, indent=1)
    return width, len(T.log)


DENS = dict([(n, 1.25) for n in range(92, 98)] + [(n, 1.6) for n in (98, 99, 100)])   # the brutal ones: dangers closer together


def legs_for(num):
    return 5 if num <= 70 else 6 if num <= 88 or num == 100 else 7


if __name__ == '__main__':
    only = [int(a) for a in sys.argv[1:]]
    for num in range(61, 101):
        hall = num in (80, 100)
        legs = legs_for(num)
        route = gen_route(num, legs, hall, 1 + SEEDS.get('route' + str(num), 0))
        if only and num not in only:
            continue
        k, x, d, steps = route
        w, n = build4(num, k, x, d, steps, 1, SEEDS.get('gap' + str(num), 0), SEEDS.get('dens' + str(num), DENS.get(num, 1.0)))
        print('level %d %-18s width %3d, %3d dangers' % (num, NAMES[num], w, n))
