#!/usr/bin/env python3
"""Proves that every maze level can be beaten: an A* search that moves a copy of the player
with the same numbers as scripts/player/player.gd (run, jump, double jump, wall jump; no
dash). Spikes, swinging balls and the chasing wall are simulated, hazards a few px bigger
than in the game. Hidden spikes count as always up and fake floors as always gone.
Traps of the "traps" list: timed ones (saws, lasers, electric arcs, moving walls, crushers,
blinking platforms) move with the clock; touched-off ones (sudden saw, lying door, fake flag,
fake safe zone, portal, monster, sudden wall) are treated as something that must be jumped.
Falling rocks and time bombs are not simulated: running on is always the way past them.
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


def sine(t, dist, speed):
    """Position 0..1 of a patrol (sine ease there and back), like the tweens of the traps."""
    dur = max(0.1, dist / speed)
    k = (t / dur) % 2.0
    k = k if k <= 1.0 else 2.0 - k
    return 0.5 - 0.5 * math.cos(math.pi * k)


def trap_shapes(L):
    """(static hazard rects, timed hazards, static solids, timed solids)"""
    haz, timed, solid, tsolid = [], [], [], []
    boost = 1.15 if L.get('id', 0) >= 4 else 1.0
    for tr in L.get('traps', []):
        k, (x, y), p = tr['type'], tr['pos'], tr.get('params', {})
        if k == 'flash_saw':
            haz.append((x, y - 14, x + p.get('w', 72), y))
        elif k in ('hidden_spike', 'sudden_spike'):
            n = p.get('count', 3 if k == 'hidden_spike' else 2)
            haz.append((x + 6, y - 26, x + n * 32 - 6, y))
        elif k == 'fake_door':
            haz.append((x + 6, y - 26, x + p.get('w', 64) - 6, y))
        elif k == 'fake_exit':
            haz.append((x - 90, y - 140, x + 90, y))
        elif k == 'fake_checkpoint':
            haz.append((x - 72, y - 30, x + 72, y))
        elif k == 'fake_safe_zone':
            haz.append((x, y - 30, x + p.get('w', 200), y))
        elif k == 'teleport_trap':
            haz.append((x - 30, y - p.get('h', 86), x + 30, y))
        elif k == 'monster_trap':
            wx = p.get('walk', [-240, 0])[0]
            haz.append((x + min(0, wx), y - 34, x + p.get('w', 44) + max(0, wx), y))
        elif k == 'sudden_wall':
            solid.append((x, y - p.get('h', 110), x + p.get('w', 40), y))
        elif k in ('laser_trap', 'electric_trap'):
            on, off, ph, ln = p.get('on_time', 1.2), p.get('off_time', 1.6), p.get('phase', 0.0), p.get('length', 300)
            def beam(t, x=x, y=y, on=on, off=off, ph=ph, ln=ln):
                return (x - 5, y, x + 5, y + ln) if (t + ph) % (on + off) < on else None
            timed.append(beam)
        elif k == 'moving_saw':
            tx, ty = p.get('to', [260, 0]); sp = p.get('speed', 220) * boost; rad = p.get('radius', 26) * 0.85
            def saw(t, x=x, y=y, tx=tx, ty=ty, sp=sp, rad=rad):
                q = sine(t, math.hypot(tx, ty), sp)
                return (x + tx * q - rad, y + ty * q - rad, x + tx * q + rad, y + ty * q + rad)
            timed.append(saw)
        elif k == 'moving_wall':
            tx, ty = p.get('to', [320, 0]); sp = p.get('speed', 120) * boost
            w, h = p.get('w', 40), p.get('h', 96)
            def mwall(t, x=x, y=y, tx=tx, ty=ty, sp=sp, w=w, h=h):
                q = sine(t, math.hypot(tx, ty), sp)
                return (x + tx * q - 3, y + ty * q - 3, x + tx * q + w + 3, y + ty * q + h + 3)
            timed.append(mwall)
        elif k == 'crushing_trap':
            w, h, drop, ph = p.get('w', 130), p.get('h', 70), p.get('drop', 310), p.get('phase', 0.0)
            def crush(t, x=x, y=y, w=w, h=h, drop=drop, ph=ph):
                u = (t + ph) % 2.89
                if u < 1.8: off = 0.0
                elif u < 1.89: off = drop * ((u - 1.8) / 0.09) ** 2
                elif u < 2.19: off = drop
                else: off = drop * (1.0 - (u - 2.19) / 0.7)
                return (x, y + off, x + w, y + off + h)
            timed.append(crush)
        elif k == 'disappearing_platform':
            on, off, ph = p.get('on_time', 1.6), p.get('off_time', 1.4), p.get('phase', 0.0)
            w, h = p.get('w', 128), p.get('h', 20)
            def plat(t, x=x, y=y, w=w, h=h, on=on, off=off, ph=ph):
                return (x, y, x + w, y + h) if (t + ph) % (on + off) < on else None
            tsolid.append(plat)
        elif k not in ('falling_rock', 'falling_trap', 'time_bomb'):
            raise SystemExit('solver does not know the trap %s' % k)
    return haz, timed, solid, tsolid


def ball_pos(b, t):
    a = math.radians(b['amp']) * math.sin(math.tau * (t / b['period'] + b['phase']))
    ax, ay = b['cell'][0] * C + 24, b['cell'][1] * C
    return ax + math.sin(a) * b['length'], ay + math.cos(a) * b['length']


def solve(L, limit=1500000, trace=None):
    solid = L['solid']
    spikes = L['spikes']
    balls = L.get('balls', [])
    wall = L.get('wall')
    key = L.get('key')
    door = L['door']

    fake = L.get('fake', set())
    cols, rows = len(L['map'][0]), len(L['map'])
    haz, timed, rects, trects = trap_shapes(L)
    spikes = spikes + haz
    near, tnear = {}, {}
    for i in range(cols * 48 // 96 + 1):
        lo, hi = i * 96 - 40, i * 96 + 96 + 40
        near[i] = [q for q in spikes if q[0] < hi and q[2] > lo]
        tnear[i] = []
    for f in timed:
        seen_x = [q for q in (f(k * 0.05) for k in range(600)) if q]
        x0, x1 = min(q[0] for q in seen_x), max(q[2] for q in seen_x)
        for i in tnear:
            if x0 < i * 96 + 136 and x1 > i * 96 - 40:
                tnear[i].append(f)

    def blocked(x, y, up=False, t=0.0):
        x0, x1 = int((x - 18 + 0.01) // C), int((x + 18 - 0.01) // C)
        y0, y1 = int((y - 56 + 0.01) // C), int((y - 0.01) // C)
        for cx in range(x0, x1 + 1):
            for cy in range(y0, y1 + 1):
                # fake floor holds from below, and is treated as gone from above
                if (cx, cy) in solid or (up and (cx, cy) in fake):
                    return True
        for q in rects + [f(t) for f in trects]:
            if q and x - 18 < q[2] - 0.01 and x + 18 > q[0] + 0.01 and y - 56 < q[3] - 0.01 and y > q[1] + 0.01:
                return True
        return False

    def dead(x, y, t):
        l, r, tp = x - 18 - PAD, x + 18 + PAD, y - 56 - PAD
        for a, b, c, d in near.get(int(x // 96), ()):
            if l < c and r > a and tp < d and y + PAD > b:
                return True
        for f in tnear.get(int(x // 96), ()):
            q = f(t)
            if q and l < q[2] and r > q[0] and tp < q[3] and y + PAD > q[1]:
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
    sidespikes = {(c, r) for r, row in enumerate(L['map']) for c, ch in enumerate(row) if ch in '<>'}

    def flood(cell):
        d = {cell: 0}
        q = deque([cell])
        while q:
            c, r = q.popleft()
            for n in ((c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)):
                if (c, r) in fake and n[1] > r:        # nobody climbs up through a fake floor
                    continue
                if any((fc, fr - 1) in sidespikes for fc, fr in (n, (c, r)) if (fc, fr) in fake):
                    continue                           # a fake floor beside wall spikes is a dead end
                if n not in d and n not in solid and 0 <= n[0] < cols and 0 <= n[1] < rows:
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
        x, y, vx, vy, floor, coyote, airj, wallco, lastwall, lock, held, got, t, flt = s
        buf = 0.0
        for i in range(STEP):
            now = t * DT
            just_pressed = jump == 1 and i == 0
            just_released = jump == 0 and held and i == 0
            now_held = jump != 0
            side = 0
            if not floor:
                if blocked(x + 3, y, False, now): side = 1
                elif blocked(x - 3, y, False, now): side = -1
            if floor:
                coyote, airj, flt = 0.1, 1, 0.45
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
                if vy > 50.0 and flt > 0.0 and now_held:
                    vy, flt = 50.0, flt - DT
                if side and vy > 0 and dx == side:
                    vy = min(vy, 120.0)
            if buf > 0.0:
                if coyote > 0.0:
                    vy, coyote, buf = -790.0, 0.0, 0.0
                elif wallco > 0.0:
                    vx, vy = -lastwall * 430.0, -720.0
                    lock, buf, wallco, airj, flt = 0.16, 0.0, 0.0, 1, 0.45
                elif airj > 0:
                    airj -= 1
                    vy, buf = -720.0, 0.0
            if just_released and vy < 0:
                vy *= 0.45
            held = now_held
            # move, one axis at a time
            nx = x + vx * DT
            if blocked(nx, y, False, now):
                nx = (math.floor((nx + 18) / C) * C - 18) if vx > 0 else ((math.floor((nx - 18) / C) + 1) * C + 18)
                vx = 0.0
            x = nx
            ny = y + vy * DT
            if blocked(x, ny, vy < 0, now):
                if vy > 0:
                    tops = [q[1] for q in rects + [f(now) for f in trects]
                            if q and x - 18 < q[2] and x + 18 > q[0] and y <= q[1] + 1.0 and ny > q[1]]
                    ny = min(tops) if tops else math.floor((ny - 0.01) / C) * C
                else:
                    ny = (math.floor((ny - 56) / C) + 1) * C + 56
                vy = 0.0
            y = ny
            floor = vy >= 0 and blocked(x, y + 1.0, False, now)
            t += 1
            sec = t * DT
            if dead(x, y, sec):
                return None, False
            if trace is not None:
                trace.add((int(x), int(y), got))
            if key and not got and abs(x - key[0]) < 18 + 20 and y - 56 - 20 < key[1] < y + 20:
                got = True
            if (got or not key) and abs(x - door[0]) < 18 + 26 and y - 56 < door[1] and y > door[1] - 104:
                return (x, y, vx, vy, floor, coyote, airj, wallco, lastwall, lock, held, got, t, flt), True
        return (x, y, vx, vy, floor, coyote, airj, wallco, lastwall, lock, held, got, t, flt), False

    def bucket(s):
        if wall:
            tb = s[12] // 24
        elif timed or trects:
            tb = (s[12] % 432) // 24
        else:
            tb = (s[12] % 144) // 12 if balls else 0
        return (int(s[0] // 12), int(s[1] // 12), int(s[2] // 150), int(s[3] // 200), s[4], s[6], s[10], s[11], tb, int(s[13] * 6))

    sx, sy = L['spawn']
    start = (sx, sy, 0.0, 0.0, True, 0.1, 1, 0.0, 0, 0.0, False, False, 0, 0.45)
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
                heapq.heappush(heap, (ns[12] + 9.0 * e, count, ns, ((ns[0], ns[1]), path)))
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
