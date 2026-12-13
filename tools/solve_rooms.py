#!/usr/bin/env python3
"""Proves that every maze level can be beaten: an A* search that moves a copy of the player
with the same numbers as scripts/player/player.gd (run, jump, double jump, wall jump; no
dash). Spikes, swinging balls and the chasing wall are simulated, hazards a few px bigger
than in the game. Hidden spikes count as always up and fake floors as always gone.
Usage: python3 tools/solve_rooms.py [level ...]"""
import glob, heapq, json, math, os, sys
from collections import deque

C = 48.0
DT = 1.0 / 60.0
STEP = 6                      # frames per decision (0.1 s)
PAD = 3.0                     # extra size of hazards


def load(path):
    L = json.load(open(path))
    if 'map' not in L:
        return None
    m = L['map']
    L['solid'] = {(c, r) for r, row in enumerate(m) for c, ch in enumerate(row) if ch == '#'}
    L['fake'] = {(c, r) for r, row in enumerate(m) for c, ch in enumerate(row) if ch == 'f'}
    spikes = []
    for r, row in enumerate(m):
        for c, ch in enumerate(row):
            x, y = c * C, r * C
            if ch in '^h': spikes.append((x + 8, y + C - 22, x + 40, y + C))
            elif ch == 'v': spikes.append((x + 8, y, x + 40, y + 22))
            elif ch == '<': spikes.append((x + C - 22, y + 8, x + C, y + 40))
            elif ch == '>': spikes.append((x, y + 8, x + 22, y + 40))
            elif ch == 'P': L['spawn'] = (x + 24, y + C)
            elif ch == 'D': L['door'] = (x + 24, y + C)
            elif ch == 'K': L['key'] = (x + 24, y + 24)
    L['spikes'] = spikes
    return L


def ball_pos(b, t):
    a = math.radians(b['amp']) * math.sin(math.tau * (t / b['period'] + b['phase']))
    ax, ay = b['cell'][0] * C + 24, b['cell'][1] * C
    return ax + math.sin(a) * b['length'], ay + math.cos(a) * b['length']


def solve(L, limit=700000, trace=None):
    solid = L['solid']
    spikes = L['spikes']
    balls = L.get('balls', [])
    wall = L.get('wall')
    key = L.get('key')
    door = L['door']

    fake = L.get('fake', set())

    def blocked(x, y, up=False):
        x0, x1 = int((x - 18 + 0.01) // C), int((x + 18 - 0.01) // C)
        y0, y1 = int((y - 56 + 0.01) // C), int((y - 0.01) // C)
        for cx in range(x0, x1 + 1):
            for cy in range(y0, y1 + 1):
                # fake floor holds from below, and is treated as gone from above
                if (cx, cy) in solid or (up and (cx, cy) in fake):
                    return True
        return False

    def dead(x, y, t):
        l, r, tp = x - 18 - PAD, x + 18 + PAD, y - 56 - PAD
        for a, b, c, d in spikes:
            if l < c and r > a and tp < d and y + PAD > b:
                return True
        for ball in balls:
            bx, by = ball_pos(ball, t)
            dx = max(x - 18 - bx, 0.0, bx - (x + 18))
            dy = max(y - 56 - by, 0.0, by - y)
            if dx * dx + dy * dy < (20 + PAD) ** 2:
                return True
        if wall and x - 18 < C + max(0.0, t - wall['delay']) * wall['speed'] + PAD:
            return True
        return y > 15 * C

    # walking distance in cells, to guide the search
    def flood(cell):
        d = {cell: 0}
        q = deque([cell])
        while q:
            c, r = q.popleft()
            for n in ((c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)):
                if n not in d and n not in solid and 0 <= n[0] < 32 and 0 <= n[1] < 15:
                    d[n] = d[(c, r)] + 1
                    q.append(n)
        return d

    dd = flood((int(door[0] // C), int((door[1] - 1) // C)))
    dk = flood((int(key[0] // C), int(key[1] // C))) if key else None
    key_to_door = dd.get((int(key[0] // C), int(key[1] // C)), 99) if key else 0

    def h(s):
        cell = (int(s[0] // C), int((s[1] - 28) // C))
        cells = dd.get(cell, 80) if (s[11] or not key) else dk.get(cell, 80) + key_to_door
        return cells * C / 340.0 * 60.0

    def run(s, dx, jump):
        x, y, vx, vy, floor, coyote, airj, wallco, lastwall, lock, held, got, t = s
        buf = 0.0
        for i in range(STEP):
            just_pressed = jump == 1 and i == 0
            just_released = jump == 0 and held and i == 0
            now_held = jump != 0
            side = 0
            if not floor:
                if blocked(x + 3, y): side = 1
                elif blocked(x - 3, y): side = -1
            if floor:
                coyote, airj = 0.1, 1
            else:
                coyote = max(coyote - DT, 0.0)
            buf = 0.12 if just_pressed else max(buf - DT, 0.0)
            if side:
                wallco, lastwall = 0.1, side
            else:
                wallco = max(wallco - DT, 0.0)
            lock = max(lock - DT, 0.0)
            if lock <= 0.0:
                if dx:
                    vx += max(-(2800 if floor else 2000) * DT, min((2800 if floor else 2000) * DT, dx * 340.0 - vx))
                else:
                    f = (3400 if floor else 900) * DT
                    vx = max(0.0, vx - f) if vx > 0 else min(0.0, vx + f)
            if floor:
                vy = 0.0
            else:
                g = 2100.0 * (1.3 if vy > 0 else 1.0)
                vy = min(vy + g * DT, 920.0)
                if side and vy > 0 and dx == side:
                    vy = min(vy, 120.0)
            if buf > 0.0:
                if coyote > 0.0:
                    vy, coyote, buf = -740.0, 0.0, 0.0
                elif wallco > 0.0:
                    vx, vy = -lastwall * 430.0, -720.0
                    lock, buf, wallco, airj = 0.16, 0.0, 0.0, 1
                elif airj > 0:
                    airj -= 1
                    vy, buf = -680.0, 0.0
            if just_released and vy < 0:
                vy *= 0.45
            held = now_held
            # move, one axis at a time
            nx = x + vx * DT
            if blocked(nx, y):
                nx = (math.floor((nx + 18) / C) * C - 18) if vx > 0 else ((math.floor((nx - 18) / C) + 1) * C + 18)
                vx = 0.0
            x = nx
            ny = y + vy * DT
            if blocked(x, ny, vy < 0):
                if vy > 0:
                    ny = math.floor((ny - 0.01) / C) * C
                else:
                    ny = (math.floor((ny - 56) / C) + 1) * C + 56
                vy = 0.0
            y = ny
            floor = vy >= 0 and blocked(x, y + 1.0)
            t += 1
            sec = t * DT
            if dead(x, y, sec):
                return None, False
            if trace is not None:
                trace.add((int(x), int(y), got))
            if key and not got and abs(x - key[0]) < 18 + 20 and y - 56 - 20 < key[1] < y + 20:
                got = True
            if (got or not key) and abs(x - door[0]) < 18 + 26 and y - 56 < door[1] and y > door[1] - 104:
                return (x, y, vx, vy, floor, coyote, airj, wallco, lastwall, lock, held, got, t), True
        return (x, y, vx, vy, floor, coyote, airj, wallco, lastwall, lock, held, got, t), False

    def bucket(s):
        tb = s[12] // 24 if wall else ((s[12] % 144) // 12 if balls else 0)
        return (int(s[0] // 12), int(s[1] // 12), int(s[2] // 150), int(s[3] // 200), s[4], s[6], s[10], s[11], tb)

    sx, sy = L['spawn']
    start = (sx, sy, 0.0, 0.0, True, 0.1, 1, 0.0, 0, 0.0, False, False, 0)
    heap = [(0.0, 0, start, ())]
    seen = {bucket(start)}
    n = count = 0
    best = 1e9
    while heap and n < limit:
        _, _, s, path = heapq.heappop(heap)
        n += 1
        for dx in (1, -1, 0):
            for jump in ((0, 1, 2) if s[10] else (0, 1)):
                ns, won = run(s, dx, jump)
                if ns is None:
                    continue
                if won:
                    L['path'] = []
                    node = path
                    while node:
                        L['path'].append(node[0])
                        node = node[1]
                    L['path'].reverse()
                    return ns[12] / 60.0, n
                k = bucket(ns)
                if k in seen:
                    continue
                seen.add(k)
                count += 1
                e = h(ns)
                best = min(best, e)
                heapq.heappush(heap, (ns[12] + 4.0 * e, count, ns, ((ns[0], ns[1]), path)))
    return None, n


if __name__ == '__main__':
    root = os.path.join(os.path.dirname(__file__), '..', 'data', 'levels')
    paths = [os.path.join(root, 'level_%02d.json' % int(a)) for a in sys.argv[1:]] or sorted(glob.glob(os.path.join(root, 'level_*.json')))
    bad = 0
    for p in paths:
        L = load(p)
        if L is None:
            continue
        secs, n = solve(L)
        if secs is None:
            bad += 1
            print('FAIL %s (%s): no way through (%d states)' % (os.path.basename(p), L['name'], n))
        else:
            print('ok   %s (%s): best found run %.1f s (%d states)' % (os.path.basename(p), L['name'], secs, n))
    sys.exit(1 if bad else 0)
