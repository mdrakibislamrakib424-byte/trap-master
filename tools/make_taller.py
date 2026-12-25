#!/usr/bin/env python3
"""v0.20.0: the corridors of levels 21-40 (three floors) get one row (48 px) more head room.
A new air row is put at the TOP of every corridor, so everything that stands on the floor keeps
its shape and its distance to the floor. Things that hang from the ceiling (spikes, lasers,
crushers, falling rocks) stay at the ceiling and are made one row longer.
Only maps with exactly 15 rows are changed (so the script can be run twice without harm).
Run:  python3 tools/make_taller.py [level ...]   then  python3 tools/solve_rooms.py 21 22 ..."""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
CELL = 48
SKIP = {35}                  # gravity flips here: floor and ceiling swap, left as it is
EXTRA = {'laser_trap': 'length', 'crushing_trap': 'drop', 'falling_rock': 'fall', 'falling_trap': 'fall'}


def is_standard(m):
    if len(m) != 15 or set(m[0]) != {'#'}:
        return False
    for r in (4, 8):
        if m[r].count('#') < len(m[r]) * 0.5:
            return False
    return True


def transform(L):
    m = L['map']
    tops = [1, 5, 9]
    rows = [list(r) for r in m]
    new = []
    for r in range(len(rows)):
        if r in tops:
            add = []
            for c, ch in enumerate(rows[r]):
                if ch == '#':
                    add.append('#')
                elif ch == 'v':
                    add.append('v')
                    rows[r][c] = '.'
                elif ch == 's':
                    add.append('s')
                else:
                    add.append('.')
            new.append(add)
        new.append(rows[r])
    L['map'] = [''.join(r) for r in new]

    def shift(y):
        return CELL * sum(1 for t in tops if y >= (t + 1) * CELL)

    def anchored(y):
        return any(t * CELL <= y < (t + 1) * CELL for t in tops)
    for t in L.get('traps', []):
        y = t['pos'][1]
        a = anchored(y)
        t['pos'][1] = y + shift(y)
        key = EXTRA.get(t['type'])
        if a and key and key in t.get('params', {}):
            t['params'][key] += CELL
    for lst in ('enemies', 'signs', 'balls', 'secrets'):
        for o in L.get(lst, []) or []:
            if isinstance(o, dict) and 'pos' in o:
                o['pos'][1] += shift(o['pos'][1])
            elif isinstance(o, list) and len(o) == 2:
                o[1] += shift(o[1])
    if L.get('boss'):
        L['boss']['pos'][1] += shift(L['boss']['pos'][1])
    return L


if __name__ == '__main__':
    only = [int(a) for a in sys.argv[1:]] or range(21, 31)   # 31-40 are open halls, already tall
    for n in only:
        p = os.path.join(ROOT, 'data', 'levels', 'level_%02d.json' % n)
        L = json.load(open(p))
        if n in SKIP or not is_standard(L['map']):
            print('level %d: left as it is' % n)
            continue
        with open(p, 'w') as fh:
            json.dump(transform(L), fh, indent=1)
        print('level %d: taller' % n)
