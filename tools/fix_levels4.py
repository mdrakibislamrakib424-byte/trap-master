#!/usr/bin/env python3
"""Tries other seeds (and a little more room between dangers) for levels 61-100 that the solver cannot beat.
Keeps the seeds that work in tools/level_seeds4.json.  usage: python3 tools/fix_levels4.py 64 82 ..."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_new4 as N4          # noqa: E402
import solve_rooms as S         # noqa: E402

PATH = os.path.join(HERE, 'level_seeds4.json')
LIMIT = int(os.environ.get('LIMIT', '150000'))
seeds = json.load(open(PATH)) if os.path.exists(PATH) else {}


def check(num):
    L = S.load(os.path.join(N4.OUT, 'level_%d.json' % num))
    secs, _ = S.solve(L, limit=LIMIT)
    if secs is None:
        return False
    for star in L.get('secrets', []):
        found, _ = S.solve(dict(L, key=(star[0], star[1] - 24)), limit=LIMIT)
        if found is None:
            return False
    return True


ROUTES = {n: N4.gen_route(n, N4.legs_for(n), n in (80, 100), 1 + seeds.get('route' + str(n), 0)) for n in range(61, 101)}
for num in [int(a) for a in sys.argv[1:]]:
    k, x, d, steps = ROUTES[num]
    done = False
    for attempt in range(1, 40):
        seeds[str(num)] = attempt
        # after a few misses make the dangers a little less tight
        shift = 0 if attempt < 6 else 1 if attempt < 14 else 2
        N4.SEEDS = seeds
        N4.build4(num, k, x, d, steps, 1, shift, seeds.get('dens' + str(num), N4.DENS.get(num, 1.0)))
        if check(num):
            seeds['gap' + str(num)] = shift
            print('level %d ok with seed %d (gap shift %d)' % (num, attempt, shift), flush=True)
            done = True
            break
        print('level %d seed %d failed' % (num, attempt), flush=True)
    json.dump(seeds, open(PATH, 'w'), indent=1)
    if not done:
        print('level %d still failing' % num)
