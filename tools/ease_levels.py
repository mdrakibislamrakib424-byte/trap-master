#!/usr/bin/env python3
"""v0.21.0: easier first half. Levels 1-50 lose about half of their dangers, levels 51-80 about a quarter;
81-110 stay as they are, so the difficulty still grows level after level.
The untouched levels live in tools/levels_before_ease/ - this script always starts from them, so it can be
run again with other numbers (RATE below).  Afterwards:  python3 tools/solve_rooms.py N   for every level.
Run:  python3 tools/ease_levels.py [level ...]"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, '..', 'data', 'levels')
SRC = os.path.join(HERE, 'levels_before_ease')
# dangers only - platforms, fakes, doors, keys and secret walls are never removed
DANGERS = {'sudden_spike', 'hidden_spike', 'moving_saw', 'flash_saw', 'laser_trap', 'falling_rock', 'crushing_trap',
           'moving_wall', 'electric_trap', 'moving_spikes', 'falling_ceiling', 'time_bomb', 'surprise_saw',
           'falling_trap', 'monster_trap', 'surprise_monster', 'clone_trap'}
SPIKES = '^v<>h'


def every(n):
    """keep-pattern: drop every n-th item (n=2 drops half, n=4 drops a quarter)"""
    return lambda i: i % n != n - 1 if n > 2 else i % 2 == 0


def rate(level):
    return 2 if level <= 50 else 4            # 1-50: half of them go, 51-80: a quarter


def ease_map(rows, n):
    keep = every(n)
    g = [list(r) for r in rows]
    h, w = len(g), len(g[0])
    seen = set()
    runs = []
    for x in range(w):
        for y in range(h):
            ch = g[y][x]
            if ch in SPIKES and (x, y) not in seen:
                cells = [(x, y)]
                seen.add((x, y))
                dx, dy = (0, 1) if ch in '<>' else (1, 0)
                cx, cy = x + dx, y + dy
                while 0 <= cx < w and 0 <= cy < h and g[cy][cx] == ch and (cx, cy) not in seen:
                    cells.append((cx, cy))
                    seen.add((cx, cy))
                    cx, cy = cx + dx, cy + dy
                runs.append(cells)
    for i, cells in enumerate(runs):
        if not keep(i):
            for cx, cy in cells:
                g[cy][cx] = '.'
        elif len(cells) > 3:
            for cx, cy in cells[3:]:
                g[cy][cx] = '.'
    return [''.join(r) for r in g]


def ease(L, n):
    if 'map' in L:
        L['map'] = ease_map(L['map'], n)
    keep = every(n)
    dang = sorted((t for t in L.get('traps', []) if t['type'] in DANGERS), key=lambda t: (t['pos'][0], t['pos'][1]))
    drop = {id(t) for i, t in enumerate(dang) if not keep(i)}
    L['traps'] = [t for t in L.get('traps', []) if id(t) not in drop]
    for key in ('enemies', 'balls'):
        if L.get(key):
            def xof(o):
                return o['pos'][0] if 'pos' in o else o['cell'][0] * 48
            items = sorted(L[key], key=xof)
            L[key] = [o for i, o in enumerate(items) if keep(i)]
    return L


if __name__ == '__main__':
    only = [int(a) for a in sys.argv[1:]] or range(1, 81)
    for lv in only:
        name = 'level_%02d.json' % lv
        L = json.load(open(os.path.join(SRC, name)))
        out = ease(L, rate(lv))
        json.dump(out, open(os.path.join(DATA, name), 'w'), indent=1)
        print('level', lv, 'eased')
