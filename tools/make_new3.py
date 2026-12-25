#!/usr/bin/env python3
"""Levels 41-60 (World 3, "Lava Hell"): FOUR floors, 19 rows. Every level has its own route through
the four roads (stairs, turns, drops), its own mix of dangers (about half of them hidden) and its own art (41-60).
Roads are the rows 15, 11, 7, 3 (corridors three rows high); one row of rock lies between two roads.
Run:  python3 tools/make_new3.py && python3 tools/solve_rooms.py 41 42 ..."""
import json
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_rooms2 import Lvl, CELL  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'data', 'levels')
CORR = 4                             # corridor height in rows (v0.20.0: was 3)
ROWS = 4 * (CORR + 1) + 3             # four (corridor + slab) + border + rock below
FL = [ROWS - 4 - k * (CORR + 1) for k in range(4)]   # walking rows of the four roads (bottom first)
TOPOFF = CORR - 1                    # rows between a road and its ceiling


def edges():
    t = open(os.path.join(ROOT, 'scripts', 'levels', 'room', 'maze_theme.gd')).read()
    body = t[t.index('const EDGES'):t.index(']', t.index('const EDGES'))]
    return re.findall(r'"(#[0-9a-fA-F]{6})"', body)


def palette(num):
    e = edges()[num - 1]
    r, g, b = (int(e[i:i + 2], 16) for i in (1, 3, 5))
    wall = '#%02x%02x%02x' % (int(r * .16 + 26), int(g * .10 + 12), int(b * .10 + 12))
    back = '#%02x%02x%02x' % (int(r * .42 + 30), int(g * .30 + 16), int(b * .26 + 16))
    return wall, e, back, '#ffe6c8'


WIDTH = {'spike': 2, 'hide': 3, 'hs': 3, 'pit': 3, 'saw': 6, 'flash': 2, 'wall': 6, 'arc': 4, 'laser': 1, 'press': 2,
         'rock': 1, 'patroller': 5, 'hopper': 3, 'blink': 6, 'pop': 2, 'sawv': 2}
HINT = {
    'spike': 'Spikes ahead. Jump early.', 'pit': 'A gap. Jump from the very edge.',
    'saw': 'A saw rolls here. Wait, then jump over it.', 'flash': 'A saw shoots out of the floor slot. Jump over it.',
    'press': 'A press slams down. Watch its shadow.', 'laser': 'A laser blinks. Run through when it is off.',
    'rock': 'A rock falls when you walk under it. Run!', 'pop': 'Floor spikes pop up. Jump early.',
    'hide': 'Some spikes are hidden here.', 'wall': 'A wall slides back and forth. Time it.',
    'arc': 'Lightning blinks. Cross when it is off.', 'blink': 'The stones blink in and out. Jump when they are solid.',
    'enemy': 'A creature walks here. Jump over it.', 'sawv': 'A saw moves up and down. Pass when it is low.',
}
KIND_HINT = {'hs': 'hide', 'patroller': 'enemy', 'hopper': 'enemy'}
START_HINT = 'Run to the door. Jump over the dangers.'
MIX_HINT = 'Dangers on several floors. Look first, then run.'


class Tower(Lvl):
    def __init__(self, width):
        self.w = width
        self.g = [['#'] * width for _ in range(ROWS)]
        self.traps, self.enemies, self.secrets, self.marks = [], [], [], []
        self.boss = None
        self.balls = []
        self.log = []

    def road(self, k, a, b):
        self.fill(a, b, FL[k] - TOPOFF, FL[k], '.')

    # ---- hazards (lo = left column)
    def place(self, k, kind, lo, rng):
        f = FL[k]
        self.log.append((lo, KIND_HINT.get(kind, kind)))
        if kind == 'spike':
            self.put(lo, f, '^' * rng.choice((1, 2)))
        elif kind == 'hide':
            self.put(lo, f, rng.choice(('^hh', 'hh^', 'hhh', 'h^h')))
        elif kind == 'hs':
            self.on_floor('hidden_spike', lo, f, count=3)
        elif kind == 'pit':
            w = rng.choice((2, 3))
            if k == 0:
                self.fill(lo, lo + w, f + 1, f + 2, '.')
                self.fill(lo, lo + w, f + 2, f + 2, '^')
            else:
                self.fill(lo, lo + w, f + 1, f + 1, '^')
                self.fill(lo, lo + w, f + 2, f + 2, '#')
        elif kind == 'saw':
            self.saw(lo, f, 160, rng.choice((130, 150, 170)))
        elif kind == 'flash':
            self.flash(lo, f)
        elif kind == 'wall':
            self.trap('moving_wall', lo * CELL, self.y(f) - 60, w=40, h=60, to=[200, 0], speed=rng.choice((110, 125)))
        elif kind == 'arc':
            self.trap('electric_trap', lo * CELL, self.y(f) - 22, dir='right', length=144, on_time=0.8, off_time=1.8)
        elif kind == 'laser':
            self.laser(lo, f - TOPOFF, f, rng.choice((0.0, 0.5)))
        elif kind == 'press':
            self.crusher(lo, f - TOPOFF, f, rng.choice((0.0, 0.5)))
        elif kind == 'rock':
            self.rockfall(lo, f - TOPOFF, f, 28)
        elif kind == 'patroller':
            self.enemy('patroller', lo + 2, f, range=120)
        elif kind == 'hopper':
            self.enemy('hopper', lo + 1, f, range=96, hop_height=40)
        elif kind == 'blink':
            for i in range(3):
                self.trap('disappearing_platform', (lo + i * 2) * CELL + 6, self.y(f) - 24, w=96, h=20, phase=float(i % 2))
        elif kind == 'pop':
            self.on_floor('sudden_spike', lo, f, count=2)
        elif kind == 'sawv':
            self.trap('moving_saw', lo * CELL + 24, self.y(f) - 118, to=[0, 96], speed=150, radius=24)
        else:
            raise ValueError(kind)


def compile_route(k, x, d, steps):
    """The legs of the route in relative columns. Each leg: floor, walk start x, walk end e, columns it needs."""
    legs, cur = [], {'k': k, 'd': d, 'x': x, 'cols': [x], 'first': True}
    holes, blocks = [], []                       # (row, c0, c1)
    for n, tr in steps:
        s = d
        e = x + s * n
        cur['e'] = e
        cur['cols'] += [x, e]
        legs.append(cur)
        nxt = None
        if tr in ('ur', 'ut'):
            up = FL[k + 1]
            holes.append((up + 1, min(e, e + 4 * s), max(e, e + 4 * s)))
            offs = (2, 3) if tr == 'ur' else (1, 2)
            blocks.append((FL[k] - TOPOFF + 1, FL[k], min(e + offs[0] * s, e + offs[1] * s), max(e + offs[0] * s, e + offs[1] * s)))
            cur['cols'] += [e, e + 4 * s]
            if tr == 'ur':
                nxt = {'k': k + 1, 'd': d, 'x': e + 5 * s, 'cols': [e, e + 5 * s]}
            else:
                nxt = {'k': k + 1, 'd': -d, 'x': e - s, 'cols': [e - s, e + 4 * s]}
        elif tr in ('ds', 'db'):
            holes.append((FL[k] + 1, min(e, e + 3 * s), max(e, e + 3 * s)))
            cur['cols'] += [e, e + 3 * s]
            if tr == 'ds':
                nxt = {'k': k - 1, 'd': d, 'x': e + 4 * s, 'cols': [e, e + 3 * s, e + 4 * s]}
            else:
                nxt = {'k': k - 1, 'd': -d, 'x': e - s, 'cols': [e, e + 3 * s, e - s]}
        elif tr in (None, 'hall'):
            cur['end'] = tr or 'door'
            break
        nxt['first'] = False
        cur = nxt
        k, x, d = nxt['k'], nxt['x'], nxt['d']
        cur['x'] = x
        cur['cols'] = list(cur['cols']) + [x]
    return legs, holes, blocks


def build(num, name, k, x, d, steps, pool, seed, gap=(3, 7), secret=False, sign='', boss=False):
    rng = random.Random((seed + SEEDS.get(str(num), 0)) * 7919 + num)
    legs, holes, blocks = compile_route(k, x, d, steps)
    for lg in legs:
        lg['k'] = lg['k']
    for i, lg in enumerate(legs):                         # the class dict has 'k'; walk values are in lg
        pass
    # secret room next to the start (first leg)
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
    hall = 0
    if legs[-1].get('end') == 'hall':
        hall = 33
    width = max(allc) + shift + 3 + hall
    T = Tower(width)

    def sh(v):
        return v + shift
    for lg in legs:
        T.road(lg['k'], sh(min(lg['cols'])), sh(max(lg['cols'])) + 1)
    # same road may not be used twice in the same place
    for i, a in enumerate(legs):
        for b in legs[i + 1:]:
            if a['k'] == b['k']:
                assert max(a['cols']) + 2 < min(b['cols']) or max(b['cols']) + 2 < min(a['cols']), \
                    'level %d: two legs overlap on floor %d' % (num, a['k'])
    for row, c0, c1 in holes:
        T.fill(sh(c0), sh(c1) + 1, row, row, '.')
    for r0, r1, c0, c1 in blocks:
        T.fill(sh(c0), sh(c1) + 1, r0, r1, '#')
    # hazards
    for i, lg in enumerate(legs):
        s = lg['d']
        a, e = lg['x'], lg['e']
        last = lg.get('end')
        ms = 6 if lg['first'] else 5
        me = 6 if last else 7
        if last == 'hall':
            me = 9
        cur = a + s * ms
        end = e - s * me
        prev = None
        while True:
            kind = rng.choice(pool)
            if kind == prev:
                kind = rng.choice(pool)
            wd = WIDTH[kind]
            lo = cur if s > 0 else cur - (wd - 1)
            hi = lo + wd - 1
            if (s > 0 and hi > end) or (s < 0 and lo < end):
                break
            T.place(lg['k'], kind, sh(lo), rng)
            prev = kind
            cur += s * (wd + rng.randint(*gap))
    last = legs[-1]
    T.start(sh(x), FL[k])
    ee = sh(last['e'])
    if last.get('end') == 'hall':
        hs = ee + 1
        T.fill(hs, hs + 31, FL[last['k']] - 10, FL[last['k']], '.')
        T.door(hs + 27, FL[last["k"]])
        T.boss = {'type': 'magma_titan', 'pos': [(hs + 15) * CELL + 24, T.y(FL[last['k']])]}
    else:
        T.door(ee, FL[last['k']])
    if sroom:
        T.secret(sh(sroom[0]), sh(sroom[1]), FL[k] - TOPOFF, FL[k], (sh(sroom[0]) + sh(sroom[1])) // 2)
    # sections: marks and hints from the dangers, left to right
    marks, hints, groups, lastc = [], [START_HINT], [], -99
    for c, kind in sorted(T.log):
        if c - lastc >= 8 or not groups:
            groups.append([])
            marks.append(max(2, c - 4))
        groups[-1].append(kind)
        lastc = c
    doorx = sh(last['e'])
    out_m, out_h = [], [START_HINT]
    for m, g in zip(marks, groups):
        if out_m and m <= out_m[-1]:
            continue
        if m >= doorx and not hall:
            continue
        out_m.append(m)
        kinds = set(g)
        out_h.append(HINT[g[0]] if len(kinds) == 1 else MIX_HINT)
    T.marks = [[m * CELL, 600] for m in out_m]
    wall, edge, back, spike = palette(num)
    data = {'id': num, 'name': name, 'world': 3, 'theme': num, 'max_tier': 2, 'requires': '',
            'map': T.rows(), 'palette': {'wall': wall, 'edge': edge, 'back': back, 'spike': spike},
            'traps': T.traps, 'checkpoints': T.marks, 'hints': out_h,
            'signs': [{'pos': [70, 64], 'text': sign, 'size': 22}] if sign else []}
    if T.enemies:
        data['enemies'] = T.enemies
    if T.secrets:
        data['secrets'] = T.secrets
    if T.boss:
        data['boss'] = T.boss
        data['exit_locked_until_boss'] = True
    with open(os.path.join(OUT, 'level_%02d.json' % num), 'w') as f:
        json.dump(data, f, indent=1)
    return width, len(T.log)


try:                                   # levels the solver rejected get another seed (tools/level_seeds.json)
    SEEDS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'level_seeds.json')))
except OSError:
    SEEDS = {}
VIS = ['spike', 'pit', 'saw', 'flash', 'wall', 'arc', 'laser', 'press', 'rock', 'patroller', 'blink', 'sawv']
HID = ['hide', 'hs', 'pop']


def mix(vis, hid):
    """About half hidden: the visible kinds and the hidden kinds get the same weight."""
    return list(vis) * 3 + list(hid) * (3 * len(vis) // len(hid) + (1 if len(vis) % len(hid) else 0))


L = [
    # num, name, k, x, d, steps, visible kinds, hidden kinds, seed, gap, secret, sign
    (41, 'Magma Gate', 0, 6, 1, [(30, 'ut'), (30, 'ut'), (30, 'ut'), (30, None)], ['spike', 'flash', 'saw', 'rock'], ['hide', 'pop'], 1, (3, 8), False, 'Four floors. Climb, turn, climb.'),
    (42, 'Obsidian Stairs', 0, 6, 1, [(26, 'ur'), (26, 'ur'), (26, 'ur'), (26, None)], ['spike', 'pit', 'wall', 'laser', 'saw'], ['hide', 'pop', 'hs'], 2, (3, 8), False, 'The stairs go on and on.'),
    (43, 'Ember Forest', 3, 3, 1, [(30, 'db'), (30, 'db'), (30, 'db'), (30, None)], ['rock', 'patroller', 'saw', 'spike'], ['hide', 'pop'], 3, (3, 8), False, 'Four floors. Fall, then run back.'),
    (44, 'Sulfur Springs', 0, 12, 1, [(28, 'ur'), (28, 'ut'), (28, 'ur'), (28, None)], ['arc', 'flash', 'sawv', 'spike', 'pit'], ['hide', 'pop', 'hs'], 4, (3, 8), True, 'Not every wall is solid.'),
    (45, 'Forge of Fear', 3, 3, 1, [(28, 'ds'), (28, 'ds'), (28, 'ds'), (28, None)], ['press', 'flash', 'laser', 'spike', 'wall'], ['hide', 'pop'], 5, (3, 8), False, 'Down the steps of the forge.'),
    (46, 'Burning Cathedral', 0, 3, -1, [(30, 'ur'), (30, 'ut'), (30, 'ut'), (30, None)], ['laser', 'blink', 'saw', 'spike', 'arc'], ['hide', 'pop', 'hs'], 6, (3, 8), False, 'Start on the right. Run left.'),
    (47, 'Ash Dunes', 3, 3, -1, [(28, 'ds'), (28, 'db'), (30, 'ds'), (30, None)], ['saw', 'pit', 'rock', 'wall', 'patroller'], ['hide', 'pop'], 7, (3, 8), False, 'The dunes hide a lot.'),
    (48, 'Burning Town', 0, 3, -1, [(30, 'ut'), (30, 'ut'), (30, 'ur'), (30, None)], ['patroller', 'flash', 'press', 'spike', 'sawv'], ['hide', 'pop', 'hs'], 8, (3, 8), False, 'Four floors, three turns.'),
    (49, 'Coal Mine', 3, 3, 1, [(30, 'db'), (30, 'ds'), (30, 'db'), (30, None)], ['rock', 'laser', 'spike', 'saw', 'arc'], ['hide', 'pop'], 9, (3, 8), False, 'Dark tunnels. Look at the floor.'),
    (50, 'Phoenix Mountain', 0, 6, 1, [(22, 'ur'), (22, 'ur'), (22, 'ur'), (22, 'ds'), (22, 'ds'), (22, 'ds'), (22, None)], ['spike', 'saw', 'flash', 'pit', 'wall', 'sawv'], ['hide', 'pop', 'hs'], 10, (3, 8), False, 'Up the mountain, then down the other side.'),
    (51, 'Dragon Bones', 3, 3, 1, [(28, 'ds'), (28, 'ds'), (28, 'db'), (28, None)], ['patroller', 'blink', 'spike', 'press'], ['hide', 'pop'], 11, (3, 8), False, 'Bones everywhere. Watch your step.'),
    (52, 'Fire Temple', 0, 12, 1, [(32, 'ut'), (32, 'ur'), (32, 'ut'), (32, None)], ['arc', 'laser', 'press', 'flash', 'spike'], ['hide', 'pop', 'hs'], 12, (3, 8), True, 'Not every wall is solid.'),
    (53, 'Lava Canyon', 3, 3, 1, [(32, 'db'), (32, 'db'), (32, 'ds'), (32, None)], ['saw', 'pit', 'rock', 'wall', 'patroller'], ['hide', 'pop'], 13, (3, 8), False, 'The canyon goes down and down.'),
    (54, 'Ruby Cave', 0, 3, -1, [(30, 'ut'), (30, 'ur'), (30, 'ur'), (30, None)], ['blink', 'saw', 'spike', 'flash', 'sawv'], ['hide', 'pop', 'hs'], 14, (3, 8), False, 'Shiny, but sharp.'),
    (55, 'Scorched Earth', 3, 3, 1, [(30, 'ds'), (30, 'db'), (30, 'db'), (30, None)], ['patroller', 'arc', 'rock', 'laser', 'spike'], ['hide', 'pop'], 15, (3, 8), False, 'Nothing grows here. Plenty bites.'),
    (56, 'Hell Library', 0, 3, -1, [(32, 'ur'), (32, 'ur'), (32, 'ut'), (32, None)], ['press', 'laser', 'wall', 'blink', 'spike'], ['hide', 'pop', 'hs'], 16, (3, 8), False, 'Quiet, please. The books bite.'),
    (57, 'Hot Springs', 3, 3, -1, [(30, 'db'), (30, 'ds'), (30, 'ds'), (30, None)], ['arc', 'flash', 'saw', 'pit', 'patroller'], ['hide', 'pop'], 17, (3, 8), False, 'Hot water, hot traps.'),
    (58, 'Boiler Room', 0, 12, 1, [(28, 'ur'), (28, 'ur'), (28, 'ut'), (44, 'ds'), (24, None)], ['press', 'flash', 'sawv', 'spike', 'wall', 'arc'], ['hide', 'pop', 'hs'], 18, (3, 8), True, 'Not every wall is solid.'),
    (59, 'Ember Cliffs', 1, 6, 1, [(26, 'ur'), (26, 'ut'), (46, 'ds'), (26, None)], ['saw', 'rock', 'pit', 'laser', 'blink', 'patroller'], ['hide', 'pop', 'hs'], 19, (3, 8), False, 'Up, around and down again.'),
    (60, 'The Demon Gate', 3, 3, -1, [(44, 'db'), (40, 'db'), (44, 'db'), (58, 'hall')], ['press', 'laser', 'saw', 'flash', 'wall', 'arc', 'blink', 'spike', 'pit'], ['hide', 'pop', 'hs'], 20, (3, 7), False, 'The last gate. The Magma Titan waits.'),
]

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    only = [int(a) for a in sys.argv[1:]]
    for (num, name, k, x, d, steps, vis, hid, seed, gap, secret, sign) in L:
        if only and num not in only:
            continue
        if num != 60:
            steps = [(int(round(n * (1.1 if num == 50 else 1.4))), tr) for n, tr in steps]
        w, n = build(num, name, k, x, d, steps, mix(vis, hid), seed, (2, 6), secret, sign)
        print('level %d %-18s width %3d, %2d dangers' % (num, name, w, n))
