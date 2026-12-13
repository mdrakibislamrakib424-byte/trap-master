#!/usr/bin/env python3
"""Checks every data/levels/*.json against the player's movement limits.
Rule 1 of the game: no level may be impossible. This tool proves that the standing
surfaces of a level can be reached from the spawn to the exit with the allowed moves:
  tier 1 = run + single jump, tier 2 = also double jump.
Traps are not simulated; they are designed to have a fair solution (see data/traps.json).
Usage: python3 tools/validate_levels.py"""
import glob, json, math, os, sys
from collections import deque

RUN, G_UP, G_DOWN = 340.0, 2100.0, 2730.0
H1 = 740.0 ** 2 / (2 * G_UP)             # single jump height  ~130 px
H2 = H1 + 680.0 ** 2 / (2 * G_UP)        # with double jump    ~240 px
T1 = 740.0 / G_UP
T2 = T1 + 680.0 / G_UP
SAFE = 0.85                               # safety margin on horizontal distance
MAX_RISE = {1: 104.0, 2: 200.0}


def reach_distance(rise, tier):
    h, t_up = (H1, T1) if tier == 1 else (H2, T2)
    if h - rise < 0:
        return -1.0
    return SAFE * RUN * (t_up + math.sqrt(2 * (h - rise) / G_DOWN))


def can_reach(a, b, tier):
    """Can the player get from surface a to surface b (each = [x0, x1, y])?"""
    gap = max(0.0, b[0] - a[1], a[0] - b[1])
    rise = a[2] - b[2]                    # > 0 means b is higher
    if rise > MAX_RISE[tier]:
        return False
    return gap <= reach_distance(rise, tier)


def surfaces(level):
    segs = []
    for x, y, w, h in level['blocks']:
        segs.append([x, x + w, y])
    for t in level.get('traps', []):
        if t['type'] == 'disappearing_platform':
            p = t.get('params', {})
            segs.append([t['pos'][0], t['pos'][0] + p.get('w', 128), t['pos'][1]])
    segs.sort(key=lambda s: (s[2], s[0]))
    merged = []
    for s in segs:                         # merge touching pieces at the same height
        if merged and merged[-1][2] == s[2] and s[0] <= merged[-1][1] + 0.5:
            merged[-1][1] = max(merged[-1][1], s[1])
        else:
            merged.append(list(s))
    return merged


def surface_at(surfs, x, y):
    for i, s in enumerate(surfs):
        if s[0] - 1 <= x <= s[1] + 1 and abs(s[2] - y) <= 2:
            return i
    return -1


def reachable(surfs, start, tier):
    seen, q = {start}, deque([start])
    while q:
        i = q.popleft()
        for j in range(len(surfs)):
            if j not in seen and can_reach(surfs[i], surfs[j], tier):
                seen.add(j); q.append(j)
    return seen


def danger_interval(t):
    """x interval around a trap in which a respawning player would be in trouble."""
    x = t['pos'][0]; p = t.get('params', {}); ty = t['type']
    if ty in ('hidden_spike', 'sudden_spike'):
        m = p.get('trigger_margin', 40 if ty == 'sudden_spike' else 110)
        return x - m, x + 32 * p.get('count', 2 if ty == 'sudden_spike' else 3) + m
    if ty == 'fake_door': return x - 110, x + 64 + 110
    if ty in ('fake_exit',): return x - 90, x + 90
    if ty == 'time_bomb': return x - 170, x + 170
    if ty == 'fake_checkpoint': return x - 80, x + 80
    if ty == 'fake_safe_zone': return x, x + p.get('w', 200)
    if ty == 'moving_saw': return x - 26, x + max(0, p.get('to', [260, 0])[0]) + 26
    if ty == 'moving_wall': return x, x + p.get('to', [320, 0])[0] + p.get('w', 40)
    if ty == 'laser_trap': return x - 10, x + 10
    if ty == 'electric_trap': return x, x + p.get('length', 240)
    if ty == 'crushing_trap': return x, x + p.get('w', 130)
    if ty in ('falling_rock', 'falling_trap'): return x - 70, x + 70
    if ty == 'falling_ceiling': return x - 20, x + p.get('w', 200) + 20
    if ty in ('monster_trap', 'surprise_monster'): return x - 170, x + 44 + 170
    if ty == 'teleport_trap': return x - 30, x + 30
    if ty == 'moving_spikes': return x, x + p.get('to', [300, 0])[0] + 32 * p.get('count', 4)
    if ty == 'flash_saw': return x, x + p.get('w', 72)
    if ty == 'sudden_wall': return x - 120, x + p.get('w', 40)
    if ty == 'surprise_saw': return x - 446, x + 26
    if ty == 'visit_trap': return x - 30, x + 250
    if ty == 'invisible_trap': return x, x + 32 * p.get('count', 4)
    return None


def check(path):
    L = json.load(open(path))
    name = '%s (%s)' % (os.path.basename(path), L['name'])
    errors, notes = [], []
    surfs = surfaces(L)
    tier = int(L.get('max_tier', 1))

    # blocks must not overlap
    bl = L['blocks']
    for i in range(len(bl)):
        for j in range(i + 1, len(bl)):
            a, b = bl[i], bl[j]
            if a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]:
                errors.append('blocks overlap: %s and %s' % (a, b))

    spawn, ex = L['spawn'], L['exit']
    s_i = surface_at(surfs, spawn[0], spawn[1])
    e_i = surface_at(surfs, ex[0], ex[1])
    if s_i < 0: errors.append('spawn %s is not standing on a surface' % spawn)
    if e_i < 0: errors.append('exit %s is not standing on a surface' % ex)
    for c in L['checkpoints']:
        if surface_at(surfs, c[0], c[1]) < 0: errors.append('checkpoint %s is not on a surface' % c)
    xs = [c[0] for c in L['checkpoints']]
    if xs != sorted(xs) or (xs and xs[-1] >= ex[0]):
        errors.append('checkpoints must go left to right and stay before the exit')
    for sp in L['spikes']:
        if surface_at(surfs, sp[0] + 16, sp[1]) < 0 and (len(sp) < 4):
            errors.append('spikes %s are floating' % sp)
    for t in L['traps']:
        if t['type'] in ('hidden_spike', 'sudden_spike', 'invisible_trap', 'fake_door', 'fake_exit', 'fake_checkpoint',
                         'fake_safe_zone', 'time_bomb', 'monster_trap', 'teleport_trap', 'moving_spikes', 'flash_saw'):
            if surface_at(surfs, t['pos'][0] + 8, t['pos'][1]) < 0:
                errors.append('trap %s at %s is not on a surface' % (t['type'], t['pos']))

    # nothing dangerous right at the spawn point or a checkpoint
    safe_points = [spawn[0]] + xs
    for t in L['traps']:
        iv = danger_interval(t)
        if iv:
            for px in safe_points:
                if iv[0] - 70 < px < iv[1] + 70:
                    errors.append('%s at x=%d is too close to a respawn point at x=%d' % (t['type'], t['pos'][0], px))
    for sp in L['spikes']:
        for px in safe_points:
            if sp[0] - 90 < px < sp[0] + 32 * sp[2] + 90:
                errors.append('spikes at x=%d are too close to a respawn point at x=%d' % (sp[0], px))

    # enemies must not reach a respawn point
    for e in L.get('enemies', []):
        for px in safe_points:
            if abs(e['pos'][0] - px) < 300:
                errors.append('enemy %s at x=%d is too close to a respawn point at x=%d' % (e['type'], e['pos'][0], px))

    # secrets must stand on a surface
    for sc in L.get('secrets', []):
        if surface_at(surfs, sc[0], sc[1]) < 0:
            errors.append('secret %s is not standing on a surface' % sc)

    # reachability
    if s_i >= 0 and e_i >= 0:
        r1 = reachable(surfs, s_i, 1)
        r2 = reachable(surfs, s_i, 2)
        need = 1 if e_i in r1 else (2 if e_i in r2 else 0)
        if need == 0:
            errors.append('exit cannot be reached even with a double jump')
        elif need > tier:
            errors.append('exit needs tier %d but the level declares max_tier %d' % (need, tier))
        if L.get('requires') == 'double_jump' and need == 1:
            errors.append('level says it needs a double jump but a single jump is enough')
        # every checkpoint must be reachable too
        for c in L['checkpoints']:
            k = surface_at(surfs, c[0], c[1])
            if k >= 0 and k not in (r1 if tier == 1 else r2):
                errors.append('checkpoint %s is unreachable' % c)
        for sc in L.get('secrets', []):
            k = surface_at(surfs, sc[0], sc[1])
            if k >= 0 and k not in (r1 if tier == 1 else r2):
                errors.append('secret %s is unreachable' % sc)
        notes.append('needs tier %d' % need)
        if L.get('special'): notes.append('SPECIAL')
        if L.get('secrets'): notes.append('%d secret' % len(L['secrets']))
    return name, errors, notes


bad = 0
for p in sorted(glob.glob(os.path.join(os.path.dirname(__file__), '..', 'data', 'levels', 'level_*.json'))):
    if 'map' in json.load(open(p)):
        continue                      # maze levels are checked by tools/solve_rooms.py
    name, errors, notes = check(p)
    print(('FAIL ' if errors else 'ok   ') + name + '  ' + ', '.join(notes))
    for e in errors:
        print('      -', e)
    bad += len(errors)
print('\nproblems:', bad)
sys.exit(1 if bad else 0)
