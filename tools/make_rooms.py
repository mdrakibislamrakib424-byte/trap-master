#!/usr/bin/env python3
"""Maze levels 1-10 (cells of 48 px, 15 rows; the camera shows 32 columns and follows the player).
Run:  python3 tools/make_rooms.py && python3 tools/solve_rooms.py

Map letters:  # wall   . air   ^ v < > spikes (the way they point)
              P start  D door  K key (door stays locked without it)
              h half-hidden spike (shoots out when you come near)   f fake floor (falls when stepped on)

Three corridors: A = rows 1-3, B = rows 5-7, C = rows 9-11. Slabs in rows 4 and 8, rock below.
Rule checked here: hazards of one corridor never crowd each other (GAP cells between them).
"""
import json, os

OUT = os.path.join(os.path.dirname(__file__), '..', 'data', 'levels')
H, CELL = 15, 48
A, B, C = 3, 7, 11                 # the walking row of each corridor
GAP = 3                            # free cells between two hazards
CROWDED = []


class Room:
    def __init__(self, width):
        self.w = width
        self.g = [['.'] * width for _ in range(H)]
        self.traps, self.balls = [], []
        self.used = {A: [], B: [], C: []}
        self.mix = 0
        self.box(0, 0, width, 1); self.box(0, 0, 1, H); self.box(width - 1, 0, 1, H)
        self.box(0, 4, width, 1); self.box(0, 8, width, 1); self.box(0, 12, width, 3)
        self.box(1, 1, 5, 1); self.box(width - 6, 1, 5, 1)          # rock behind the HUD

    def box(self, c, r, w=1, h=1, ch='#'):
        for y in range(r, r + h):
            for x in range(c, c + w):
                self.g[y][x] = ch

    def put(self, c, r, chars):
        for i, ch in enumerate(chars):
            self.g[r][c + i] = ch

    def hole(self, c, slab, w=3):                  # way up / down through row 4 or 8
        self.box(c, slab, w, 1, '.')

    def claim(self, row, c, w, what):
        for a, b, other in self.used[row]:
            if c < b + GAP and a < c + w + GAP:
                CROWDED.append('crowded: %s at %d and %s at %d (row %d)' % (what, c, other, a, row))
        self.used[row].append((c, c + w, what))

    def trap(self, kind, x, y, **params):
        t = {'type': kind, 'pos': [x, y]}
        if params:
            t['params'] = params
        self.traps.append(t)

    def floor_y(self, row):
        return (row + 1) * CELL

    # ---- hazards, placed by the walking row and the column
    # A row of spikes: a few show from the start, most are hidden and shoot up when you come near.
    def spikes(self, row, c, n=2):
        pats = ('^h',) if n == 1 else ('^hh', 'h^h', 'hh^')     # changes, so it cannot be guessed
        pat = pats[self.mix % len(pats)]
        self.mix += 1
        self.claim(row, c, len(pat), 'spikes'); self.put(c, row, pat)

    def hidden(self, row, c, n=1):
        self.spikes(row, c, 2)

    def ceil(self, row, c, n=2):                   # spikes hanging from the ceiling: jump low
        self.claim(row, c, n, 'ceiling'); self.put(c, row - 2, 'v' * n)

    def saw(self, row, c, ahead=1):                # sudden fast saw
        self.claim(row, c, 1, 'saw')
        self.trap('flash_saw', c * CELL, self.floor_y(row), w=48, speed=1000, reach=440, **{'from': ahead})

    def wheel(self, row, c, speed=150):            # saw that goes up and down: time your run
        self.claim(row, c, 1, 'wheel')
        self.trap('moving_saw', c * CELL + 24, self.floor_y(row) - 118, to=[0, 92], speed=speed, radius=24)

    def ball(self, row, c, phase=0.0, period=2.4):
        self.claim(row, c - 1, 3, 'ball')
        self.balls.append({'cell': [c, row - 2], 'length': 96, 'amp': 55, 'period': period, 'phase': phase})

    def rock(self, row, c, radius=30, kind='falling_rock'):
        self.claim(row, c, 1, 'rock')
        top = self.floor_y(row) - 3 * CELL
        self.trap(kind, c * CELL + 24, top + radius + 2, fall=144 - 2 * radius - 2, radius=radius)

    def beam(self, row, c, phase=0.0, kind='laser_trap'):
        self.claim(row, c, 1, 'beam')
        self.trap(kind, c * CELL + 24, self.floor_y(row) - 144, dir='down', length=144,
                  on_time=0.8, off_time=1.6, phase=phase)

    def bomb(self, row, c):
        self.claim(row, c, 1, 'bomb')
        self.trap('time_bomb', c * CELL + 24, self.floor_y(row), blast_radius=100)

    def pit(self, c, w):                           # deadly hole in the bottom corridor
        self.claim(C, c, w, 'pit'); self.box(c, 12, w, 1, '.'); self.put(c, 13, '^' * w)

    def fake_pit(self, c, w=2):                    # looks like floor
        self.claim(C, c, w, 'fake floor'); self.put(c, 12, 'f' * w); self.put(c, 13, '^' * w)

    def mirror(self):
        """Turn the whole level around: start on the right, run to the left."""
        swap = {'<': '>', '>': '<'}
        self.g = [[swap.get(ch, ch) for ch in reversed(r)] for r in self.g]
        px = self.w * CELL
        wide = {'flash_saw': 72, 'fake_door': 64, 'fake_safe_zone': 200, 'moving_wall': 40,
                'sudden_wall': 40, 'monster_trap': 44, 'disappearing_platform': 128,
                'crushing_trap': 130, 'hidden_spike': 96, 'sudden_spike': 64}
        for t in self.traps:
            q = t.get('params', {})
            w = q.get('w', wide.get(t['type'], 0))
            if t['type'] == 'sudden_spike':
                w = q.get('count', 2) * 32
            t['pos'] = [px - t['pos'][0] - w, t['pos'][1]]
            for key in ('to', 'walk', 'target'):
                if key in q:
                    q[key] = [-q[key][0], q[key][1]]
            if 'from' in q:
                q['from'] = -q['from']
        for b in self.balls:
            b['cell'] = [self.w - 1 - b['cell'][0], b['cell'][1]]

    def rows(self): return [''.join(r) for r in self.g]


def save(num, name, room, palette, hint, sign, wall=None, sign_size=22, requires='', sign_x=70):
    data = {'id': num + 20, 'theme': num, 'name': name, 'world': 1, 'max_tier': 2, 'requires': requires,
            'map': room.rows(), 'palette': palette, 'balls': room.balls, 'traps': room.traps,
            'hints': [hint], 'signs': [{'pos': [sign_x, 60 if sign_size > 22 else 64], 'text': sign, 'size': sign_size}]}
    if wall:
        data['wall'] = wall
    with open(os.path.join(OUT, 'level_%02d.json' % (num + 20)), 'w') as f:
        json.dump(data, f, indent=1)


ORANGE = {'wall': '#8f2a1c', 'edge': '#c4512f', 'back': '#ffbe6b', 'spike': '#5c160e'}
GREEN = {'wall': '#2f4a3a', 'edge': '#58a06c', 'back': '#cfe8b4', 'spike': '#17291f'}
TEAL = {'wall': '#173f5a', 'edge': '#2f8fae', 'back': '#a9e4ef', 'spike': '#0b2233'}
PURPLE = {'wall': '#3a2352', 'edge': '#8a5cc2', 'back': '#e3c9f7', 'spike': '#1f1030'}
RED = {'wall': '#2a0d12', 'edge': '#a3263a', 'back': '#ff9d8a', 'spike': '#2a0d12'}


def level1():
    r = Room(48)
    r.put(2, A, 'P'); r.hole(42, 4); r.hole(3, 8)
    r.spikes(A, 9); r.ceil(A, 15); r.spikes(A, 21); r.hidden(A, 28); r.spikes(A, 34)
    r.put(46, B - 1, '<'); r.put(46, B, '<')
    r.spikes(B, 36); r.saw(B, 30, -1); r.spikes(B, 23); r.wheel(B, 17); r.hidden(B, 11)
    r.put(1, C - 1, '>'); r.put(1, C, '>')
    r.spikes(C, 9); r.saw(C, 15); r.spikes(C, 21); r.hidden(C, 28); r.pit(34, 3)
    r.put(44, C, 'D')
    save(1, 'The Long Way Down', r, ORANGE,
         'Jump the spikes. Some stay hidden until you are close. A scratched slot throws a saw.', 'Find the door')


def level2():
    r = Room(48)
    r.put(2, C, 'P'); r.hole(22, 8); r.hole(4, 4); r.hole(34, 8)
    r.box(29, 9, 1, 3); r.put(28, 10, '<'); r.put(28, 11, '<'); r.put(30, 10, '>'); r.put(30, 11, '>')
    r.spikes(C, 8); r.spikes(C, 14, 1); r.hidden(C, 40)
    r.put(45, C, 'D')
    r.spikes(B, 10); r.saw(B, 16); r.spikes(B, 27)
    r.put(1, B - 1, '>'); r.put(1, B, '>')
    r.spikes(A, 11, 1); r.ball(A, 17); r.spikes(A, 23); r.rock(A, 30); r.hidden(A, 36)
    r.put(46, A - 1, '<'); r.put(46, A, '<')
    r.put(43, A, 'K')
    save(2, 'Key Keeper', r, GREEN,
         'Climb with a double jump. The key is at the top, the door is bottom right.', 'The door needs a key')


def level3():
    r = Room(48)
    r.put(2, C, 'P'); r.hole(42, 8); r.hole(3, 4)
    r.ball(A, 8); r.spikes(A, 13); r.ball(A, 20, 0.5); r.spikes(A, 26); r.beam(A, 32); r.ball(A, 37, 0.25)
    r.put(46, B, '<')
    r.spikes(B, 37, 1); r.ball(B, 31, 0.25); r.spikes(B, 24); r.ball(B, 18, 0.75); r.saw(B, 13, -1)
    r.spikes(B, 8, 1)
    r.spikes(C, 9); r.ball(C, 16); r.spikes(C, 21); r.ball(C, 28, 0.5); r.beam(C, 33, 1.2); r.hidden(C, 38)
    r.put(44, A, 'D')
    save(3, 'Pendulum Halls', r, TEAL,
         'Wait until a ball swings away or a laser stops, then run.', 'Watch the rhythm')


def level4():
    # one tall obstacle course, chased by the wall
    W = 48
    r = Room(W)
    r.g = [list('#' + '.' * (W - 2) + '#') for _ in range(H)]
    r.box(0, 0, W, 1); r.box(1, 1, 5, 1); r.box(W - 6, 1, 5, 1); r.box(0, 12, W, 3)
    old = [  # the middle of the first version of this level (columns 1-26), kept as it was
        '#####...........#........#', '................#.........', '...............<#.........',
        '.......##.......#.........', '........#.......#>.....#..', '....##..#..###..#......#..',
        '........#.......#....###..', '......###.......#......#..', '........#.........##...#..',
        '....##..#..............#..', '..P.....#..^hh......h^h#..']
    for i, row in enumerate(old):
        r.put(1, 1 + i, row)
    # the new second half
    r.box(29, 8, 1, 4)                              # low wall
    r.box(33, 1, 1, 7)                              # hanging wall: slide under it
    r.put(31, 11, '^h')
    r.box(36, 9, 3, 1)                              # step
    r.put(39, 11, 'h')
    r.box(41, 7, 1, 5)                              # tall wall: wall jump or double jump from the step
    r.box(36, 6, 1, 1)
    r.put(45, 11, 'D')
    r.trap('flash_saw', 27 * CELL, 12 * CELL, w=48, speed=1000, reach=440)
    r.trap('moving_saw', 34 * CELL + 24, 11 * CELL - 10, to=[0, 58], speed=110, radius=22)
    save(4, 'The Wall Is Coming', r, PURPLE,
         'Do not stop: the red wall follows you. Climb the ledges to get over the walls.', 'RUN!',
         wall={'speed': 80, 'delay': 2.5}, sign_size=26)


def level5():
    r = Room(48)
    r.put(40, C, 'P'); r.hole(3, 8); r.hole(41, 4)
    r.put(45, C, 'D')
    r.put(1, C - 1, '>'); r.put(1, C, '>')
    r.spikes(C, 34); r.saw(C, 29, -1); r.ball(C, 23); r.rock(C, 17); r.spikes(C, 11, 1)
    r.spikes(B, 10); r.hole(16, 8, 2); r.put(16, 8, 'ff'); r.spikes(B, 22); r.beam(B, 28)
    r.ball(B, 34, 0.5)
    r.put(46, B - 1, '<'); r.put(46, B, '<'); r.put(46, 8, 'f')
    r.put(1, A - 1, '>')
    r.put(3, A, 'K')
    r.hidden(A, 9); r.spikes(A, 15); r.bomb(A, 21); r.ball(A, 27, 0.25); r.saw(A, 33, -1)
    save(5, "Devil's Box", r, RED,
         'Bottom to top for the key, then find the fast way back down. Trust nothing.', 'No mercy')


# ---- 6-10: each keeps the trick it used to teach
def level6():
    r = Room(64)
    r.put(2, A, 'P'); r.hole(57, 4); r.hole(8, 8)
    fy = r.floor_y
    r.claim(A, 10, 2, 'fake door'); r.trap('fake_door', 10 * CELL, fy(A), w=64)
    r.spikes(A, 17); r.hidden(A, 24, 2)
    r.claim(A, 33, 1, 'sudden wall')
    r.trap('sudden_wall', 33 * CELL, fy(A), w=40, h=64, to=[0, -64])
    r.spikes(A, 40); r.saw(A, 48)
    r.claim(B, 50, 1, 'portal'); r.trap('teleport_trap', 50 * CELL + 24, fy(B), target=[336, 0], h=56)
    r.spikes(B, 43); r.claim(B, 35, 2, 'fake door'); r.trap('fake_door', 35 * CELL, fy(B), w=64)
    r.saw(B, 28, -1); r.hidden(B, 20, 2); r.wheel(B, 14)
    r.spikes(C, 16); r.saw(C, 23)
    r.claim(C, 30, 2, 'fake door'); r.trap('fake_door', 30 * CELL, fy(C), w=64)
    r.pit(37, 3); r.hidden(C, 44, 2)
    r.put(52, C, 'D')
    r.trap('fake_exit', 60 * CELL, fy(C))          # past the real door: the liar
    save(6, 'The Door Was Lying', r, ORANGE,
         'A door is not always an exit. Jump over the lying ones, and over the portal.', 'Look for the golden door')


def level7():
    r = Room(64)
    r.put(2, A, 'P'); r.hole(57, 4); r.hole(3, 8)
    r.beam(A, 11); r.spikes(A, 18); r.beam(A, 26, 1.2); r.saw(A, 33); r.beam(A, 41, 0.7); r.hidden(A, 48)
    r.spikes(B, 49); r.beam(B, 41, 0.7); r.wheel(B, 34); r.spikes(B, 27); r.beam(B, 20, 1.4)
    r.saw(B, 12, -1)
    # two wide pits with blinking platforms
    for start, phases in ((13, (0.0, 1.0)), (35, (2.0, 0.0))):
        r.pit(start, 10)
        for i, ph in enumerate(phases):
            r.trap('disappearing_platform', (start + 2 + i * 4) * CELL, 12 * CELL, w=96, h=20,
                   on_time=1.9, off_time=1.1, phase=ph)
    r.spikes(C, 29); r.hidden(C, 50)
    r.put(60, C, 'D')
    r.mirror()
    save(7, 'Blink', r, TEAL,
         'Platforms blink before they vanish, lasers flicker before they fire. Wait, then go.', 'Platforms blink, then disappear', sign_x=2650)


def level8():
    r = Room(64)
    r.put(2, C, 'P'); r.hole(57, 8); r.hole(3, 4)
    fy = r.floor_y
    r.rock(A, 10); r.spikes(A, 17)
    r.claim(A, 25, 5, 'moving wall'); r.trap('moving_wall', 25 * CELL, fy(A) - 60, w=40, h=60, to=[160, 0], speed=110)
    r.hidden(A, 37, 2); r.rock(A, 45, 34, 'falling_trap'); r.saw(A, 51)
    r.rock(B, 50, 34, 'falling_trap'); r.spikes(B, 43)
    r.claim(B, 30, 5, 'monster'); r.trap('monster_trap', 34 * CELL, fy(B), walk=[-96, 0], speed=110)
    r.saw(B, 23, -1); r.rock(B, 17); r.spikes(B, 10)
    r.spikes(C, 9); r.hidden(C, 16); r.wheel(C, 23)
    r.claim(C, 30, 5, 'monster'); r.trap('monster_trap', 34 * CELL, fy(C), walk=[-96, 0], speed=130)
    r.pit(42, 4); r.rock(C, 52)
    r.put(60, A, 'D')
    r.mirror()
    save(8, 'Look Up', r, GREEN,
         'Something hangs above, something waits below. Do not stand still.', 'Look up!', sign_x=2750)


def level9():
    r = Room(64)
    r.put(2, C, 'P'); r.hole(57, 8); r.hole(3, 4)
    fy = r.floor_y

    def flag(row, c):
        r.claim(row, c - 1, 3, 'fake flag'); r.trap('fake_checkpoint', c * CELL + 24, fy(row))

    def safe(row, c):
        r.claim(row, c, 4, 'fake safe zone'); r.trap('fake_safe_zone', c * CELL, fy(row), w=176)

    r.spikes(C, 9); flag(C, 17); r.hidden(C, 24, 2); safe(C, 31); r.pit(40, 4); r.bomb(C, 50)
    r.put(62, C, '<')
    r.spikes(B, 50); r.saw(B, 43, -1); safe(B, 33); r.hidden(B, 26); flag(B, 19); r.bomb(B, 13); r.spikes(B, 7)
    r.put(1, B - 1, '>')
    r.hidden(A, 11, 2); r.spikes(A, 19)
    r.claim(A, 27, 1, 'sudden spike'); r.trap('sudden_spike', 27 * CELL, fy(A), count=2)
    r.wheel(A, 35); r.saw(A, 42); r.spikes(A, 49)
    r.put(58, A, 'D'); r.put(61, C, 'K')
    save(9, 'Fake Everything', r, PURPLE,
         'Not every flag, green pad or floor is safe. Get the key at the bottom, then climb.', 'Trust nothing')


def level10():
    r = Room(64)
    r.put(2, A, 'P'); r.hole(57, 4); r.hole(3, 8)
    fy = r.floor_y

    def crusher(row, c, phase=0.0):
        r.claim(row, c, 2, 'crusher')
        r.trap('crushing_trap', c * CELL, fy(row) - 144, w=96, h=70, drop=74, phase=phase)

    def slider(row, c, speed):
        r.claim(row, c, 3, 'sliding saw')
        r.trap('moving_saw', c * CELL + 24, fy(row) - 22, to=[96, 0], speed=speed, radius=22)

    crusher(A, 10); r.spikes(A, 18); r.beam(A, 26, 0.0, 'electric_trap'); r.hidden(A, 33, 2); slider(A, 41, 140)
    r.saw(A, 51)
    r.spikes(B, 50); crusher(B, 42, 1.3); r.saw(B, 35, -1); slider(B, 26, 130); r.beam(B, 20, 1.2, 'electric_trap')
    r.ball(B, 13)
    r.put(1, B - 1, '>'); r.put(1, B, '>')
    r.spikes(C, 9); r.wheel(C, 16); r.pit(23, 4); crusher(C, 32, 0.6); r.hidden(C, 39, 2); r.saw(C, 46)
    r.put(53, C, 'D')
    r.trap('fake_exit', 61 * CELL, fy(C))
    r.mirror()
    save(10, 'Graduation', r, RED,
         'The last test of the first part. Time the crushers and the arcs, and keep moving.', 'Graduation',
         requires='double_jump', sign_x=2750)


if __name__ == '__main__':
    for fn in (level1, level2, level3, level4, level5, level6, level7, level8, level9, level10):
        fn()
        for line in CROWDED:
            print(fn.__name__, line)
        CROWDED.clear()
    print('levels 1-10 written')
