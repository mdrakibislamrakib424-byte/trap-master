#!/usr/bin/env python3
"""The NEW levels 11-20: two floors (a lower and an upper road joined by stairs or a drop).
Bigger and harder than levels 1-10; each level has its own shape and its own world (art 31-40).
Written to data/levels/.
Run:  python3 tools/make_new2.py && python3 tools/solve_rooms.py --new 11 12 ...
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_rooms2 import Lvl, CELL  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'levels')
LO, UP = 11, 5                         # the walking rows of the lower and the upper road
TOP = {LO: 7, UP: 1}                   # first free row above each road

PALETTES = {
    11: ('#2a1608', '#d8a838', '#4a2a12', '#e8b830'),
    12: ('#ece4cc', '#4aa850', '#a8e8ff', '#58d058'),
    13: ('#e8403a', '#f2c230', '#9ad0ff', '#d0d4e0'),
    14: ('#8a6a3a', '#6a8a34', '#e8c870', '#e8dcb0'),
    15: ('#d8303c', '#ffd0c8', '#2a1450', '#ff4a8a'),
    16: ('#3a4a5a', '#c84030', '#2a1c54', '#c84030'),
    17: ('#4a586a', '#d8f0f0', '#a8c8d8', '#8a98a8'),
    18: ('#c8502a', '#a8f070', '#3a7af0', '#40d0ff'),
    19: ('#f0a818', '#ffe070', '#e8a020', '#e8a010'),
    20: ('#2e1a44', '#e8c040', '#1c0c2c', '#a060e0'),
}


class Course(Lvl):
    def __init__(self, width):
        super().__init__(width)
        self.balls = []
        self.room(1, width - 1, 1, UP)             # upper road
        self.room(1, width - 1, 7, LO)             # lower road (the slab between the roads is one row)
        self.rock(1, 7, 1, 2)                       # rock behind the HUD
        self.log = []

    def ev(self, kind, c):
        self.log.append((c, kind))

    # ---- ways between the roads
    def stairs_up(self, c, right=True):
        """Climb from the lower to the upper road in an open bay (10 columns, c..c+9).
        The upper floor ends in an overhang (offsets 0-3). A wide block (offsets 1-5) is the first step
        (two rows up), a floating stone (offsets 6-8) the second, then jump back onto the overhang."""
        def m(o):
            return c + o if right else c + 9 - o

        def span(o0, o1):
            a, b = sorted((m(o0), m(o1)))
            return a, b + 1
        # remove the slab where the bay is open (offsets 4-9 and beyond)
        if right:
            self.fill(c + 4, self.w - 1, 6, 6, '.')
        else:
            self.fill(1, c + 6, 6, 6, '.')
        a, b = span(1, 5)
        self.rock(a, b, 10, 11)
        a, b = span(6, 8)
        self.rock(a, b, 8, 8)

    def up_fwd(self, c, right=True):
        """Three steps of two rows (offsets 1-6) that carry on in the same direction; the upper road
        begins at offset 7 and the lower road below it is sealed."""
        def sp(o0, o1):
            if right:
                return c + o0, c + o1
            return c + 7 - o1, c + 7 - o0
        for o0, o1, top in ((1, 3, 10), (3, 5, 8), (5, 7, 6)):
            a, b = sp(o0, o1)
            self.rock(a, b, top, 12)
        if right:
            self.fill(c, c + 5, 6, 6, '.')
        else:
            self.fill(c + 2, c + 7, 6, 6, '.')

    def reopen_lower(self, c0, c1):
        self.fill(c0, c1, 7, 11, '.')

    def drop(self, c, w=4):
        """A hole in the floor of the upper road: fall down onto the lower road."""
        self.fill(c, c + w, 6, 6, '.')

    def mob(self, kind, c, floor, **kw):
        self.ev('enemy', c)
        self.enemy(kind, c, floor, **kw)

    def rolling(self, floor, c, travel=160, speed=140):
        self.ev('saw', c)
        self.saw(c, floor, travel, speed)

    def slot(self, floor, c):
        self.ev('flash', c)
        self.flash(c, floor)

    # ---- things on a road
    def spikes(self, floor, c, n=1):
        self.ev('spike', c)
        self.put(c, floor, '^' * n)

    def hide(self, floor, c, pat='^hh'):
        self.ev('hide', c)
        self.put(c, floor, pat)

    def pit(self, floor, c, w=3, stone=True):
        self.ev('pit', c)
        if floor == LO:
            self.chasm(c, c + w, floor)
        else:                                        # upper road: a spiked trough in the one-row slab
            self.put(c, 6, '^' * w)
            self.rock(c, c + w, 7, 7)
        if stone and w >= 4:
            self.rock(c + 1, c + w - 1, floor - 1, floor - 1)

    def ball(self, floor, c, phase=0.0, period=2.4):
        self.ev('ball', c)
        self.balls.append({'cell': [c, floor - 2], 'length': 96, 'amp': 55, 'period': period, 'phase': phase})

    def lasers(self, floor, c, phase=0.0):
        self.ev('laser', c)
        self.laser(c, TOP[floor], floor, phase)

    def press(self, floor, c, phase=0.0):
        self.ev('press', c)
        self.crusher(c, TOP[floor], floor, phase)

    def rocks(self, floor, c, radius=28):
        self.ev('rock', c)
        self.rockfall(c, TOP[floor], floor, radius)

    def wall(self, floor, c, travel=200, speed=120):
        self.ev('wall', c)
        self.trap('moving_wall', c * CELL, self.y(floor) - 60, w=40, h=60, to=[travel, 0], speed=speed)

    def arc(self, floor, c):
        self.ev('arc', c)
        self.trap('electric_trap', c * CELL, self.y(floor) - 22, dir='right', length=144, on_time=0.8, off_time=1.8)

    def blink(self, floor, c, n=3, phase0=0):
        self.ev('blink', c)
        for i in range(n):
            self.trap('disappearing_platform', (c + i * 2) * CELL + 6, self.y(floor) - 24, w=96, h=20, phase=float((i + phase0) % 2))

    def ceil_drop(self, floor, c):
        self.ev('ceil', c)
        y0 = (TOP[floor] + 1) * CELL
        self.trap('falling_ceiling', c * CELL, y0, w=144, h=40, fall=self.y(floor) - 100 - y0 - 40)

    def pop(self, floor, c, n=2):
        self.ev('pop', c)
        self.on_floor('sudden_spike', c, floor, count=n)

    def sawv(self, floor, c, rise=96, speed=150):
        self.ev('sawv', c)
        self.trap('moving_saw', c * CELL + 24, self.y(floor) - 118, to=[0, rise], speed=speed, radius=24)

    def bump(self, c0, c1, floor, rows=2):
        """Rock hanging from the ceiling of a road, for looks."""
        self.rock(c0, c1, TOP[floor], TOP[floor] + rows - 1)


HINT = {
    'spike': 'Spikes ahead. Jump early.', 'pit': 'A gap. Jump from the very edge.',
    'ball': 'A pendulum swings here. Run when it swings away.', 'saw': 'A saw rolls here. Wait, then jump over it.',
    'flash': 'A saw shoots out of the floor slot. Jump over it.', 'press': 'A press slams down. Watch its shadow.',
    'laser': 'A laser blinks. Run through when it is off.', 'rock': 'A rock falls when you walk under it. Run!',
    'pop': 'Floor spikes pop up. Jump early.', 'hide': 'Some spikes are hidden here.',
    'wall': 'A wall slides back and forth. Time it.', 'arc': 'Lightning blinks. Cross when it is off.',
    'blink': 'The stones blink in and out. Jump when they are solid.', 'ceil': 'The ceiling falls. Run, do not stop.',
    'enemy': 'A creature walks here. Jump over it.', 'sawv': 'A saw moves up and down. Pass when it is low.',
    'climb': 'Climb the steps.',
}
START_HINT = 'Run to the door. Jump over the dangers.'


def sections(L):
    """Marks and hints made from the dangers on both roads (the hint follows the x of the death)."""
    marks, hints, last = [], [START_HINT], -99
    for c, kind in sorted(L.log):
        if c - last < 6 and marks:
            continue
        marks.append(max(2, c - 4))
        hints.append(HINT[kind])
        last = c
    L.marks = [[m * CELL, 600] for m in marks]
    return hints


def save(num, L, name, hints, sign, signs=(), **extra):
    if hints is None:
        hints = sections(L)
    wall, edge, back, spike = PALETTES[num]
    sl = [{'pos': [70, 64], 'text': sign, 'size': 22}] if sign else []
    for col, floor, text in signs:
        sl.append({'pos': [col * CELL, (TOP[floor] + 1) * CELL], 'text': text, 'size': 22})
    data = {'id': num, 'name': name, 'world': 1, 'theme': 20 + num, 'max_tier': 2, 'requires': '',
            'map': L.rows(), 'palette': {'wall': wall, 'edge': edge, 'back': back, 'spike': spike},
            'traps': L.traps, 'checkpoints': L.marks, 'hints': hints, 'signs': sl}
    if L.enemies:
        data['enemies'] = L.enemies
    if L.balls:
        data['balls'] = L.balls
    data.update(extra)
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, 'level_%02d.json' % num), 'w') as f:
        json.dump(data, f, indent=1)



def haz(L, floor, items):
    for it in items:
        kind, c = it[0], it[1]
        arg = it[2] if len(it) > 2 else {}
        if kind in ('spike', 'spikes'):
            L.spikes(floor, c, arg.get('n', 1))
        elif kind == 'pit':
            L.pit(floor, c, arg.get('w', 3))
        elif kind == 'hide':
            L.hide(floor, c, arg.get('pat', '^hh'))
        elif kind == 'saw':
            L.rolling(floor, c, arg.get('travel', 160), arg.get('speed', 140))
        elif kind == 'flash':
            L.slot(floor, c)
        elif kind in ('patroller', 'hopper', 'flyer'):
            if kind == 'hopper':
                L.mob(kind, c, floor, range=96, hop_height=40)
            elif kind == 'flyer':
                L.mob(kind, c, floor, range=200, altitude=100, amp=18)
            else:
                L.mob(kind, c, floor, range=arg.get('range', 120))
        else:
            fn = {'ball': L.ball, 'laser': L.lasers, 'press': L.press, 'rock': L.rocks, 'wall': L.wall, 'arc': L.arc,
                  'blink': L.blink, 'ceil': L.ceil_drop, 'pop': L.pop, 'sawv': L.sawv}[kind]
            fn(floor, c, **arg)


def level11():     # Library: lower road right, steps back, upper road left. Pendulums.
    L = Course(66)
    L.stairs_up(55, True)
    haz(L, LO, [('spike', 9), ('pit', 15), ('ball', 24), ('ball', 32, {'phase': 0.5}), ('spike', 38, {'n': 2}), ('flash', 44), ('press', 50)])
    haz(L, UP, [('ball', 52, {'phase': 0.25}), ('spike', 45), ('ball', 38, {'phase': 0.75}), ('pit', 29), ('saw', 23), ('ball', 17, {'phase': 0.5}), ('spike', 12, {'n': 2})])
    for c0, c1, f in ((12, 15, LO), (28, 31, LO), (20, 23, UP), (40, 43, UP)):
        L.bump(c0, c1, f, 1)
    L.start(2, LO); L.door(9, UP)
    save(11, L, 'The Reading Room', None, 'Two floors: climb, then run back', signs=[(24, LO, 'Wait for the swing')])


def level12():     # Greenhouse: steps in the middle, creatures
    L = Course(104)
    L.up_fwd(48, True)
    haz(L, LO, [('spike', 9), ('patroller', 15), ('pit', 20), ('rock', 26), ('spike', 31, {'n': 2}), ('hopper', 37), ('saw', 42)])
    haz(L, UP, [('spike', 60), ('hopper', 66), ('pit', 72, {'w': 4}), ('rock', 79), ('saw', 84, {'travel': 128}), ('pop', 90), ('patroller', 95)])
    L.bump(12, 16, LO, 1); L.bump(60, 64, UP, 1); L.bump(86, 90, UP, 1)
    L.start(2, LO); L.door(101, UP)
    save(12, L, 'The Glass House', None, 'Climb in the middle')

def level13():     # Toy room: up, down, up
    L = Course(112)
    L.up_fwd(24, True)
    L.reopen_lower(50, 89)
    L.drop(52, 4)
    L.up_fwd(82, True)
    haz(L, LO, [('spike', 8), ('wall', 13), ('pop', 18)])
    haz(L, UP, [('wall', 35), ('pit', 40), ('pop', 46)])
    haz(L, LO, [('saw', 60), ('blink', 65), ('pop', 75)])
    haz(L, UP, [('pop', 94), ('spike', 99, {'n': 2}), ('wall', 103)])
    L.start(2, LO); L.door(109, UP)
    save(13, L, 'Toy Box', None, 'Up, down, up again')

def level14():     # Prehistoric: start high, jump down, run back on the lower road
    L = Course(78)
    L.start(8, UP); L.door(5, LO)
    haz(L, UP, [('spike', 13), ('rock', 20), ('pit', 27, {'w': 4}), ('patroller', 36), ('ceil', 44), ('pop', 52), ('rock', 58)])
    L.drop(68, 4)
    haz(L, LO, [('rock', 62), ('hide', 56), ('patroller', 48), ('pit', 40), ('ceil', 32), ('pop', 25), ('spike', 17, {'n': 2}), ('rock', 10)])
    save(14, L, 'The Lost Valley', None, 'Jump down and run back')


def level15():     # Carnival: start lower right, run left, climb, run right on the upper road
    L = Course(74)
    L.stairs_up(2, False)
    haz(L, LO, [('spike', 64), ('flash', 58), ('arc', 51), ('press', 44), ('laser', 37), ('flash', 30), ('arc', 22)])
    haz(L, UP, [('flash', 20), ('laser', 28), ('arc', 36), ('pit', 42), ('press', 50), ('saw', 57), ('spike', 64, {'n': 2})])
    L.start(70, LO); L.door(71, UP)
    save(15, L, 'Midnight Fair', None, 'Run left, climb, run right')


def level16():     # Lantern street: start high at the right, run left, steps down, run left on the lower road
    L = Course(76)
    L.up_fwd(30, True)
    haz(L, UP, [('press', 64), ('wall', 58), ('hide', 52), ('laser', 46), ('pit', 41), ('saw', 36)])
    haz(L, LO, [('press', 24), ('ball', 18), ('hide', 13), ('wall', 9)])
    L.start(72, UP); L.door(4, LO)
    save(16, L, 'Lantern Street', None, 'Come down the steps')


def level17():     # Fjord: up, down, up, down
    L = Course(96)
    L.up_fwd(16, True)
    L.reopen_lower(40, 60)
    L.drop(40, 4)
    L.up_fwd(56, True)
    L.reopen_lower(80, 94)
    L.drop(80, 4)
    haz(L, LO, [('spike', 8), ('hopper', 12)])
    haz(L, UP, [('sawv', 28), ('spike', 33), ('pit', 36)])
    haz(L, LO, [('saw', 46), ('pop', 51)])
    haz(L, UP, [('rock', 66), ('hopper', 71), ('sawv', 76)])
    haz(L, LO, [('pop', 84), ('spike', 89, {'n': 2})])
    L.start(2, LO); L.door(92, LO)
    save(17, L, 'Fjord of Echoes', None, 'Up, down, up, down')


def level18():     # Pixel arcade: start lower right, mirror of the above
    L = Course(94)
    L.up_fwd(72, False)
    L.reopen_lower(34, 60)
    L.drop(54, 4)
    L.up_fwd(30, False)
    L.reopen_lower(1, 20)
    L.drop(12, 4)
    haz(L, LO, [('blink', 82), ('pop', 88)])
    haz(L, UP, [('pit', 66, {'w': 4}), ('hide', 61)])
    haz(L, LO, [('saw', 46), ('pop', 41)])
    haz(L, UP, [('blink', 22), ('pop', 16)])
    L.start(90, LO); L.door(5, LO)
    save(18, L, 'Pixel Arcade', None, 'Run left, climb, drop, repeat')


def level19():     # Honey hive: long, steps in the middle, hidden dangers everywhere
    L = Course(130)
    L.up_fwd(56, True)
    haz(L, LO, [('hide', 9), ('flash', 15), ('pit', 21), ('ceil', 27), ('pop', 34), ('hide', 38, {'pat': 'hh^'}), ('flash', 44), ('pit', 48)])
    haz(L, UP, [('hopper', 66), ('hide', 72), ('pop', 78), ('ceil', 84), ('flash', 91), ('pit', 97, {'w': 4}), ('hide', 105, {'pat': '^hh'}), ('pop', 110), ('hopper', 115), ('ceil', 120)])
    L.bump(14, 18, LO, 1); L.bump(74, 78, UP, 1); L.bump(100, 104, UP, 1)
    L.start(2, LO); L.door(127, UP)
    save(19, L, 'The Hive', None, 'Nothing here is what it seems')

def level20():     # Dragon's hoard: the longest road, everything at once, then the Root Golem
    D = 38                                           # the boss hall takes the first 38 columns
    L = Course(160)
    L.stairs_up(109 + D, True)
    L.fill(8, 37, 6, 6, '.')                         # no slab: the hall is two floors high
    L.rock(37, 40, 7, 11)                            # wall between the hall and the start of the road
    lo = [('spike', 8), ('flash', 13), ('ball', 19), ('press', 25), ('hide', 31), ('arc', 36), ('wall', 42), ('pit', 49, {'w': 4}), ('hopper', 57), ('rock', 63), ('laser', 69), ('blink', 75), ('pop', 86), ('ceil', 92), ('saw', 99)]
    up = [('ball', 100, {'phase': 0.3}), ('flash', 93), ('press', 86), ('hide', 80), ('hopper', 73), ('wall', 66), ('laser', 59), ('pit', 53, {'w': 4}), ('arc', 46), ('sawv', 40), ('pop', 33), ('hide', 27, {'pat': 'hh^'}), ('ball', 21, {'phase': 0.6}), ('spike', 13, {'n': 2})]
    shift = lambda items: [(it[0], it[1] + D) + tuple(it[2:]) for it in items]
    haz(L, LO, shift(lo))
    haz(L, UP, shift(up))
    L.start(40, LO)
    L.door(33, LO)
    save(20, L, "The Dragon's Hoard", None, 'The last road of this part',
         boss={'type': 'root_golem', 'pos': [20 * CELL + 24, 576]}, exit_locked_until_boss=True)


if __name__ == '__main__':
    for fn in (level11, level12, level13, level14, level15, level16, level17, level18, level19, level20):
        fn()
    print('new levels 11-20 written to data/levels')
