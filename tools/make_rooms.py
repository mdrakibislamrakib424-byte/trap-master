#!/usr/bin/env python3
"""Maze levels 1-5: one screen each (32 x 15 cells of 48 px).
Run:  python3 tools/make_rooms.py && python3 tools/solve_rooms.py

Map letters:  # wall   . air   ^ v < > spikes (the way they point)
              P start  D door  K key (door stays locked without it)
              h hidden spike (pops up when you come near)   f fake floor (falls when stepped on)
"""
import json, os

OUT = os.path.join(os.path.dirname(__file__), '..', 'data', 'levels')
W, H = 32, 15


class Room:
    def __init__(self):
        self.g = [['.'] * W for _ in range(H)]
        self.box(0, 0, W, 1); self.box(0, 0, 1, H); self.box(W - 1, 0, 1, H)

    def box(self, c, r, w=1, h=1, ch='#'):
        for y in range(r, r + h):
            for x in range(c, c + w):
                self.g[y][x] = ch

    def hole(self, c, r, w=1, h=1): self.box(c, r, w, h, '.')
    def put(self, c, r, chars):
        for i, ch in enumerate(chars):
            self.g[r][c + i] = ch

    def rows(self): return [''.join(r) for r in self.g]


def save(num, name, room, palette, hints, signs=(), balls=(), wall=None):
    data = {'id': num, 'name': name, 'world': 1, 'max_tier': 2, 'requires': '',
            'map': room.rows(), 'palette': palette, 'balls': list(balls), 'hints': list(hints),
            'signs': [{'pos': [x, y], 'text': t, 'size': s} for x, y, t, s in signs]}
    if wall:
        data['wall'] = wall
    with open(os.path.join(OUT, 'level_%02d.json' % num), 'w') as f:
        json.dump(data, f, indent=1)


def floors():
    """Three corridors: rows 1-3, 5-7, 9-11 with slabs in rows 4 and 8, rock below."""
    r = Room()
    r.box(0, 4, W, 1); r.box(0, 8, W, 1); r.box(0, 12, W, 3)
    r.box(1, 1, 5, 1); r.box(26, 1, 5, 1)          # rock behind the HUD
    return r


ORANGE = {'wall': '#8f2a1c', 'edge': '#c4512f', 'back': '#ffbe6b', 'spike': '#5c160e'}
GREEN = {'wall': '#2f4a3a', 'edge': '#58a06c', 'back': '#cfe8b4', 'spike': '#17291f'}
TEAL = {'wall': '#173f5a', 'edge': '#2f8fae', 'back': '#a9e4ef', 'spike': '#0b2233'}
PURPLE = {'wall': '#3a2352', 'edge': '#8a5cc2', 'back': '#e3c9f7', 'spike': '#1f1030'}
RED = {'wall': '#2a0d12', 'edge': '#a3263a', 'back': '#ff9d8a', 'spike': '#2a0d12'}


def level1():
    r = floors()
    r.put(2, 3, 'P')
    r.put(9, 3, '^^'); r.put(18, 3, '^^'); r.box(13, 1, 2, 1, 'v')
    r.hole(26, 4, 3)                                # down, right side
    r.put(19, 7, '^^'); r.put(12, 7, '^^'); r.put(7, 7, 'h'); r.box(17, 5, 1, 1, 'v'); r.put(30, 6, '<'); r.put(30, 7, '<')
    r.hole(3, 8, 3)                                 # down, left side
    r.put(9, 11, '^^'); r.put(15, 11, '^^'); r.put(22, 11, 'h'); r.put(12, 9, 'v'); r.put(1, 10, '>'); r.put(1, 11, '>')
    r.put(28, 11, 'D')
    save(1, 'The Long Way Down', r, ORANGE,
         ['Jump the spikes, then drop through the gaps. Some floors hide spikes: jump early.'],
         signs=[(70, 64, 'Find the door', 22)])


def level2():
    r = floors()
    r.put(2, 11, 'P')
    r.box(20, 9, 1, 3)                              # the door room is walled off
    r.put(8, 11, '^^'); r.put(13, 11, '^'); r.put(19, 10, '<'); r.put(19, 11, '<')
    r.hole(15, 8, 3)                                # up to the middle floor
    r.put(10, 7, '^^'); r.put(22, 7, '^^'); r.put(1, 6, '>'); r.put(1, 7, '>')
    r.hole(4, 4, 3)                                 # up to the top floor
    r.put(12, 3, '^'); r.put(19, 3, '^^'); r.put(30, 2, '<'); r.put(28, 3, 'K')
    r.hole(26, 8, 3)                                # down into the door room
    r.put(21, 10, '>'); r.put(21, 11, '>'); r.put(24, 11, 'h'); r.put(30, 11, 'D')
    save(2, 'Key Keeper', r, GREEN,
         ['Climb with a double jump. The key is at the top, the door is bottom right.'],
         balls=[{'cell': [16, 1], 'length': 96, 'amp': 55, 'period': 2.4, 'phase': 0.0}],
         signs=[(70, 64, 'The door needs a key', 22)])


def level3():
    r = floors()
    r.put(2, 3, 'P')
    r.put(12, 3, '^^'); r.put(21, 3, '^^')
    r.hole(26, 4, 3)
    r.put(22, 7, '^'); r.put(15, 7, '^^'); r.put(8, 7, '^'); r.put(30, 7, '<')
    r.hole(2, 8, 3)
    r.put(10, 11, '^^'); r.put(19, 11, '^^'); r.put(25, 11, 'h')
    r.put(29, 11, 'D')
    balls = [{'cell': [c, row], 'length': 96, 'amp': 55, 'period': 2.4, 'phase': ph}
             for c, row, ph in ((8, 1, 0.0), (17, 1, 0.5), (19, 5, 0.25), (11, 5, 0.75), (15, 9, 0.0), (23, 9, 0.5))]
    save(3, 'Pendulum Halls', r, TEAL,
         ['Wait until a ball swings away, then run under it.'], balls=balls,
         signs=[(70, 64, 'Watch the rhythm', 22)])


def level4():
    r = Room()
    r.box(0, 12, W, 3); r.box(1, 1, 5, 1); r.box(26, 1, 5, 1)
    r.put(3, 11, 'P')
    r.box(9, 4, 1, 8)                               # wall 1: go over the top
    r.box(5, 10, 2, 1); r.box(7, 8, 2, 1); r.box(5, 6, 2, 1)
    r.box(8, 4, 1, 1)
    r.put(12, 11, '^^^'); r.box(17, 1, 1, 8)        # wall 2: go underneath
    r.box(12, 6, 3, 1); r.put(16, 3, '<'); r.put(18, 5, '>')
    r.put(21, 11, '^^'); r.box(24, 5, 1, 7)         # wall 3: go over again
    r.box(19, 9, 2, 1); r.box(22, 7, 2, 1); r.put(26, 11, '^^'); r.put(23, 11, 'h')
    r.put(29, 11, 'D')
    save(4, 'The Wall Is Coming', r, PURPLE,
         ['Do not stop: the red wall follows you. Climb the ledges to get over the walls.'],
         signs=[(70, 60, 'RUN!', 26)], wall={'speed': 80, 'delay': 2.5})


def level5():
    r = floors()
    r.put(22, 11, '^^'); r.put(16, 11, '^^'); r.put(9, 11, '^'); r.put(1, 10, '>'); r.put(1, 11, '>')
    r.hole(3, 8, 3)                                 # up, left side
    r.put(10, 7, '^^'); r.put(14, 8, 'ff'); r.put(13, 11, '^'); r.put(19, 7, '^^'); r.put(24, 7, 'h'); r.put(30, 6, '<'); r.put(30, 7, '<')
    r.hole(25, 4, 3)                                # up, right side
    r.put(20, 3, '^'); r.put(14, 3, '^^'); r.put(8, 3, 'h'); r.box(17, 1, 2, 1, 'v'); r.put(1, 2, '>'); r.put(2, 3, 'K')
    r.hole(30, 8, 1); r.put(30, 8, 'f')
    r.put(30, 11, 'D'); r.put(29, 11, '.'); r.put(27, 11, 'P')
    balls = [{'cell': [c, row], 'length': 96, 'amp': 55, 'period': 2.4, 'phase': ph}
             for c, row, ph in ((13, 9, 0.0), (17, 5, 0.5), (11, 1, 0.25))]
    save(5, "Devil's Box", r, RED,
         ['Bottom to top for the key, then all the way back down. Trust nothing.'], balls=balls,
         signs=[(70, 64, 'No mercy', 22)])


for f in (level1, level2, level3, level4, level5):
    f()
print('5 rooms written')
