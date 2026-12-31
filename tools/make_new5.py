#!/usr/bin/env python3
"""Levels 101-110 (World 6, "Hard"): the hardest levels of the game. Eight or nine legs through all four floors,
dangers packed so close that every jump has to be placed exactly, hidden spikes everywhere, fast saws and short windows.
Every level is checked by tools/solve_rooms.py, so each one CAN be beaten - but only by a perfect run.
Run:  python3 tools/make_new5.py [numbers]      (the seeds that worked are kept in tools/level_seeds5.json)"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_new4 as N4          # noqa: E402
import solve_rooms as S         # noqa: E402

LEVELS = range(101, 111)
N4.NAMES.update({101: 'Last Warning', 102: 'No Mercy', 103: 'The Gauntlet', 104: 'Razor Stairs', 105: 'Hellstorm',
                 106: 'Abyss Run', 107: 'Chaos Tower', 108: 'Bone Grinder', 109: 'Final Trial', 110: 'End of Hope'})
N4.SIGNS.update({101: 'Nobody has ever finished this world.', 110: 'If you read this, you are very brave.'})
DENS = {n: 2.0 + 0.1 * (n - 101) for n in range(101, 105)}
DENS.update({n: 2.1 + 0.02 * (n - 105) for n in range(105, 111)})      # gaps between dangers are almost always zero
N4.EXTRA_DIFF.update({n: 0.25 + 0.05 * (n - 101) for n in range(101, 111)})   # saws, walls and lasers much faster
LIMIT = int(os.environ.get('LIMIT', '200000'))
PATH = os.path.join(HERE, 'level_seeds5.json')
seeds = {}      # fresh search (the old, easier seeds are not used any more)


def legs_for(num):
    return 8 if num <= 105 else 9


def routes():
    # the routes of 61-100 are drawn first, so that no new level repeats one of them
    for num in range(61, 101):
        N4.gen_route(num, N4.legs_for(num), num in (80, 100), 1 + json.load(open(os.path.join(HERE, 'level_seeds4.json'))).get('route' + str(num), 0))
    return {n: N4.gen_route(n, legs_for(n), False, 1 + seeds.get('route' + str(n), 0)) for n in LEVELS}


def check(num):
    L = S.load(os.path.join(N4.OUT, 'level_%d.json' % num))
    secs, _ = S.solve(L, limit=LIMIT)
    return secs


def build(num, route, attempt, dens):
    k, x, d, steps = route
    N4.SEEDS = dict(seeds, **{str(num): attempt})
    return N4.build4(num, k, x, d, steps, 1, 0, dens)


if __name__ == '__main__':
    only = [int(a) for a in sys.argv[1:]] or list(LEVELS)
    R = routes()
    for num in only:
        dens = seeds.get('dens' + str(num), DENS[num])
        done = False
        start = seeds.get(str(num), 1)
        for attempt in range(start, start + 60):
            w, n = build(num, R[num], attempt, dens)
            secs = check(num)
            if secs is not None:
                seeds[str(num)] = attempt
                seeds['dens' + str(num)] = dens
                print('level %d %-14s width %3d, %3d dangers, solver run %.1f s (seed %d, density %.2f)' % (num, N4.NAMES[num], w, n, secs, attempt, dens), flush=True)
                done = True
                break
            if attempt % 3 == 0:
                dens = round(dens - 0.15, 2)
        merged = json.load(open(PATH)) if os.path.exists(PATH) else {}
        merged.update({k: v for k, v in seeds.items() if k.endswith(str(num))})
        json.dump(merged, open(PATH, 'w'), indent=1)
        if not done:
            print('level %d: no beatable version found' % num, flush=True)
