#!/usr/bin/env python3
"""Maze levels 11-20: ten different shapes, built from the traps, enemies, secrets and the boss
that these levels already had. Cells are 48 px, 15 rows; the camera follows sideways.
Run:  python3 tools/make_rooms2.py && python3 tools/solve_rooms.py

Map letters:  # rock   . air   ^ v < > spikes   P start   D door
              s air hidden behind a secret wall (drawn like rock until you walk in)

A "floor row" f is the row the player walks in: the feet are at y = (f + 1) * 48.
"""
import json
import os

OUT = os.path.join(os.path.dirname(__file__), '..', 'data', 'levels')
H, CELL = 15, 48


class Lvl:
    def __init__(self, width):
        self.w = width
        self.g = [['#'] * width for _ in range(H)]
        self.traps, self.enemies, self.secrets, self.marks = [], [], [], []
        self.boss = None

    # ---- shaping
    def fill(self, c0, c1, r0, r1, ch):
        """Columns c0 .. c1-1, rows r0 .. r1."""
        for r in range(r0, r1 + 1):
            for c in range(c0, c1):
                self.g[r][c] = ch

    def room(self, c0, c1, top, floor):
        self.fill(c0, c1, top, floor, '.')

    def rock(self, c0, c1, r0, r1):
        self.fill(c0, c1, r0, r1, '#')

    def chasm(self, c0, c1, floor, bottom=13):
        """A deadly gap in the floor row `floor`, with spikes at the bottom."""
        self.fill(c0, c1, floor + 1, bottom, '.')
        self.fill(c0, c1, bottom, bottom, '^')

    def put(self, c, r, chars):
        for i, ch in enumerate(chars):
            self.g[r][c + i] = ch

    def start(self, c, floor):
        self.g[floor][c] = 'P'

    def door(self, c, floor):
        self.g[floor][c] = 'D'

    def mark(self, *cols):
        """Where the sections begin: they pick the hint shown after a death."""
        self.marks = [[c * CELL, 600] for c in cols]

    @staticmethod
    def y(floor):
        return (floor + 1) * CELL

    # ---- things in the level
    def trap(self, kind, x, y, **params):
        t = {'type': kind, 'pos': [int(x), int(y)]}
        if params:
            t['params'] = params
        self.traps.append(t)

    def on_floor(self, kind, col, floor, **params):
        self.trap(kind, col * CELL, self.y(floor), **params)

    def flash(self, col, floor):
        self.on_floor('flash_saw', col, floor, w=72)

    def saw(self, col, floor, travel, speed):
        self.trap('moving_saw', col * CELL + 24, self.y(floor) - 24, to=[travel, 0], speed=speed, radius=24)

    def laser(self, col, top, floor, phase=0.0):
        self.trap('laser_trap', col * CELL + 24, top * CELL, dir='down', length=self.y(floor) - top * CELL,
                  phase=phase, on_time=0.9, off_time=1.7)

    def crusher(self, col, top, floor, phase=0.0):
        self.trap('crushing_trap', col * CELL, top * CELL, w=96, h=70,
                  drop=self.y(floor) - top * CELL - 70, phase=phase)

    def rockfall(self, col, top, floor, radius=30, kind='falling_rock'):
        y = top * CELL + radius + 2
        self.trap(kind, col * CELL + 24, y, fall=self.y(floor) - radius - y, radius=radius)

    def enemy(self, kind, col, floor, **params):
        e = {'type': kind, 'pos': [col * CELL + 24, self.y(floor)]}
        if params:
            e['params'] = params
        self.enemies.append(e)

    def secret(self, c0, c1, r0, r1, col):
        """A hidden room behind a secret wall, with the star standing on its floor."""
        self.fill(c0, c1, r0, r1, 's')
        self.trap('secret_wall', c0 * CELL, r0 * CELL, w=(c1 - c0) * CELL, h=(r1 - r0 + 1) * CELL)
        self.secrets.append([col * CELL + 24, self.y(r1)])

    def rows(self):
        return [''.join(r) for r in self.g]


# one palette per world: rock, light edge, back, spike (used by traps that draw themselves)
PALETTES = {
    11: ('#6b4526', '#e8a83a', '#f6d58a', '#5a2410'),
    12: ('#5a3a20', '#c79355', '#e0b878', '#3a2010'),
    13: ('#143038', '#35d6b0', '#1c4a55', '#0a3a30'),
    14: ('#3a4250', '#f2c230', '#667085', '#d8dde8'),
    15: ('#3a3a4c', '#a9a9d0', '#101030', '#8fd8ff'),
    16: ('#2c3a22', '#9be04a', '#3c5030', '#e8f0b0'),
    17: ('#545a3c', '#b8b070', '#8a907a', '#2c2c20'),
    18: ('#7a4a3a', '#ff9ac0', '#ffd8e4', '#6a2038'),
    19: ('#c4487a', '#ffe0f0', '#aef0e0', '#7a1850'),
    20: ('#23403c', '#6af0b0', '#356058', '#c8ffe0'),
}


def save(num, lvl, name, hints, sign, requires='', special=False, **extra):
    wall, edge, back, spike = PALETTES[num]
    data = {'id': num + 20, 'theme': num, 'name': name, 'world': 1, 'max_tier': 2 if requires else 1, 'requires': requires,
            'map': lvl.rows(), 'palette': {'wall': wall, 'edge': edge, 'back': back, 'spike': spike},
            'traps': lvl.traps, 'checkpoints': lvl.marks, 'hints': hints,
            'signs': [{'pos': [70, 64], 'text': sign, 'size': 22}] if sign else []}
    if lvl.enemies:
        data['enemies'] = lvl.enemies
    if lvl.secrets:
        data['secrets'] = lvl.secrets
    if lvl.boss:
        data['boss'] = lvl.boss
        data['exit_locked_until_boss'] = True
    if special:
        data['special'] = True
    data.update(extra)
    with open(os.path.join(OUT, 'level_%02d.json' % (num + 20)), 'w') as f:
        json.dump(data, f, indent=1)


HINT_SLOT = 'Look at the floor. A scratched slot means: jump over it.'


def level11():
    """Autumn woods: small slabs over a sea of thorns, with islands of ground between them."""
    L = Lvl(90)
    L.room(1, 89, 3, 11)
    L.rock(1, 7, 1, 2)
    L.chasm(10, 27, 11)
    for c, f, w in ((12, 11, 3), (17, 10, 3), (22, 11, 3)):
        L.rock(c, c + w, f + 1, f + 1)
    L.on_floor('hidden_spike', 31, 11, count=3)
    L.chasm(37, 53, 11)
    for c, f, w in ((39, 10, 3), (44, 9, 3), (49, 10, 2)):
        L.rock(c, c + w, f + 1, f + 1)
    L.on_floor('sudden_spike', 56, 11)
    L.saw(60, 11, 200, 180)
    L.enemy('patroller', 70, 11, range=144)
    L.flash(76, 11)
    L.saw(81, 11, 96, 170)
    for c, r in ((24, 3), (25, 3), (46, 3), (47, 3), (66, 3), (66, 4)):
        L.rock(c, c + 1, r, r)
    L.start(2, 11)
    L.door(87, 11)
    L.mark(9, 28, 37, 54, 66, 74)
    save(11, L, 'Into the Woods',
         ['Jump from platform to platform. Do not rush.', 'Spikes hide in the floor here. Jump early.',
          'More platforms. Every gap is about the same size.', 'Watch the spikes, then time the saw.',
          'A grumpy blob guards the path. Jump over it.', HINT_SLOT],
         'Small platforms. Take your time.')


def level12():
    """Timber mine: one tall tunnel with wooden beams above and log steps below."""
    L = Lvl(100)
    L.room(1, 99, 5, 11)
    L.rock(1, 6, 1, 5)
    for c, w, depth in ((15, 2, 2), (30, 2, 1), (41, 2, 2), (53, 2, 1), (68, 2, 2), (86, 3, 1)):
        L.rock(c, c + w, 5, 4 + depth)
        L.fill(c, c + w, 2, 4, '#')
    for c, w in ((19, 2), (30, 2), (53, 1)):
        L.rock(c, c + w, 11, 11)
    for c in (8, 24, 36, 48, 62, 76, 90):
        L.room(c, c + 4, 3, 4)
    y = L.y(11)
    L.trap('moving_wall', 10 * CELL, y - 60, w=40, h=60, to=[220, 0], speed=110)
    L.trap('moving_wall', 23 * CELL, y - 60, w=40, h=60, to=[200, 0], speed=135)
    L.saw(34, 11, 220, 190)
    L.saw(45, 11, 240, 190)
    L.trap('moving_spikes', 57 * CELL, y, count=3, to=[192, 0], speed=130)
    L.trap('moving_wall', 66 * CELL, y - 60, w=40, h=60, to=[144, 0], speed=120)
    L.on_floor('sudden_wall', 73, 11, h=64, to=[0, -64])
    L.on_floor('sudden_wall', 79, 11, h=64, to=[0, -64])
    L.flash(83, 11)
    L.trap('surprise_saw', 95 * CELL, y - 26)
    L.start(2, 11)
    L.door(97, 11)
    L.mark(8, 22, 33, 43, 55, 64, 72, 81)
    save(12, L, 'Rolling Logs',
         ['Walls slide back and forth. Jump over them.', 'The second wall is faster. Watch its rhythm.',
          'Two saws. Pass the first one, stop, then the second.', 'Wait for the saw to move away.',
          'Spikes and a wall slide along the floor. Jump early.', 'Last wall, then the door.',
          'A wall can rise from the floor. Be ready to jump.', HINT_SLOT],
         'Everything moves here')


def level13():
    """Mushroom chasm: a high ledge, a long drop, then a climb over a hollow ledge."""
    L = Lvl(82)
    L.room(1, 34, 2, 6)
    L.chasm(9, 30, 6, bottom=11)
    y = L.y(6)
    for x, phase in ((476, 0.0), (800, 1.0), (1000, 2.0), (1200, 0.0)):
        L.trap('disappearing_platform', x, y, w=128, h=20, phase=phase)
    L.trap('fake_ground', 668, y, w=96, h=30)
    L.room(34, 38, 2, 12)                              # the shaft down
    L.room(38, 81, 8, 12)
    L.on_floor('hidden_spike', 41, 12, count=3)
    L.trap('falling_ceiling', 46 * CELL, 8 * CELL, w=144, h=40, fall=L.y(12) - 40 - 8 * CELL)
    L.room(52, 67, 5, 12)
    L.rock(53, 55, 11, 12)                             # first step
    L.rock(55, 63, 9, 12)                              # the ledge
    L.secret(59, 63, 11, 12, 60)
    L.on_floor('hidden_spike', 68, 12, count=2)
    L.flash(71, 12)
    L.rockfall(75, 8, 12, radius=34, kind='falling_trap')
    L.start(2, 6)
    L.door(79, 12)
    L.mark(8, 39, 51, 66)
    save(13, L, 'Deep Pit',
         ['Blinking platforms first, then cracked tiles. Skip the cracked ones.',
          'Spikes hide in the floor, and a ceiling waits above the next part.',
          'Climb the steps and cross the top. Not every wall is solid.', HINT_SLOT],
         'Pits ahead')


def level14():
    """Steel night shift: rooms of different heights with low doorways between them."""
    L = Lvl(100)
    for c0, c1, top, floor in ((1, 7, 8, 11), (8, 19, 5, 11), (20, 33, 7, 11), (34, 47, 8, 11),
                               (48, 63, 3, 9), (64, 73, 7, 11), (74, 99, 6, 11)):
        L.room(c0, c1, top, floor)
    for c, top, floor in ((7, 9, 11), (19, 9, 11), (33, 9, 11), (47, 7, 11), (63, 8, 11), (73, 9, 11)):
        L.room(c, c + 1, top if c != 47 else 6, floor)
    L.rock(47, 48, 10, 11)                             # the step up to the high hall
    L.rock(46, 47, 11, 11)
    L.laser(11, 5, 11)
    L.laser(16, 5, 11, 1.4)
    L.crusher(23, 7, 11)
    L.crusher(28, 7, 11, 1.5)
    y = L.y(11)
    L.trap('electric_trap', 36 * CELL, y - 22, dir='right', length=144, on_time=0.8, off_time=1.8)
    L.laser(43, 8, 11, 0.7)
    L.laser(51, 3, 9)
    L.laser(55, 3, 9, 1.4)
    L.laser(59, 3, 9, 0.7)
    L.crusher(67, 7, 11)
    L.trap('surprise_saw', 82 * CELL, y - 26)
    L.laser(83, 6, 11, 0.7)
    L.flash(86, 11)
    L.crusher(91, 6, 11)
    L.start(2, 11)
    L.door(97, 11)
    L.mark(8, 20, 35, 49, 65, 72, 75, 85)
    save(14, L, 'Night Watch',
         ['Lasers flicker before they fire. Cross while they are off.',
          'Two crushers. Watch the shadow on the floor.', 'An electric arc, then a laser. Time both.',
          'Three lasers in a row, then a crusher.', 'Almost there. One more crusher and the door.',
          'The door is close.', 'Something flies at you from the front. Jump!', HINT_SLOT], '')


def level15():
    """Outer space: walk the ceiling over thorn pits, fight the wind, climb the tall rock."""
    L = Lvl(84)
    L.room(1, 83, 5, 10)
    L.rock(1, 7, 4, 4)
    y_top = 5 * CELL
    L.chasm(13, 23, 10, bottom=12)
    L.trap('reverse_gravity', 10 * CELL, y_top, zone=[0, 0, 14 * CELL, 6 * CELL])
    L.put(18, 5, 'vv')
    L.chasm(31, 39, 10, bottom=12)
    L.trap('wind_trap', 29 * CELL, y_top, zone=[0, 0, 11 * CELL, 6 * CELL], force=-900, on_time=1.8, off_time=1.8)
    L.room(40, 47, 2, 10)
    L.rock(43, 46, 7, 10)                              # tall rock: only a double jump gets over
    L.chasm(52, 62, 10, bottom=12)
    L.trap('reverse_gravity', 49 * CELL, y_top, zone=[0, 0, 14 * CELL, 6 * CELL])
    L.trap('moving_saw', 56 * CELL, y_top + 24, to=[96, 0], speed=150, radius=22)
    L.saw(68, 10, 96, 170)
    L.flash(72, 10)
    L.on_floor('sudden_spike', 76, 10)
    L.start(2, 10)
    L.door(81, 10)
    L.mark(9, 27, 46, 65, 71)
    save(15, L, 'Upside Down',
         ['Step into the purple zone. Gravity flips, so walk on the ceiling.',
          'The wind blows in gusts. Cross the gap when it is calm. You need a double jump.',
          'Another gravity zone with a saw on the ceiling. Jump over it.', 'The door is ahead.', HINT_SLOT],
         'SPECIAL LEVEL: gravity and wind', requires='double_jump', special=True)


def level16():
    """Slime den: a crooked cave whose floor and roof keep changing."""
    L = Lvl(82)
    for c0, c1, floor, high in ((1, 8, 11, 4), (8, 24, 12, 5), (24, 32, 11, 5), (32, 40, 10, 5), (40, 43, 11, 5),
                                (43, 52, 12, 5), (52, 55, 11, 5), (55, 66, 10, 5), (66, 73, 11, 5), (73, 81, 12, 5)):
        L.room(c0, c1, floor - high + 1, floor)
    for c0, c1, floor in ((7, 9, 11), (23, 25, 11), (31, 33, 10), (39, 41, 10), (51, 53, 11), (54, 56, 10),
                          (65, 67, 10), (72, 74, 11)):
        L.room(c0, c1, floor - 4, floor)
    for c, r in ((12, 8), (13, 8), (27, 7), (46, 8), (47, 8), (61, 6), (77, 8), (20, 8), (36, 6)):
        L.rock(c, c + 1, r, r)
    L.on_floor('surprise_monster', 13, 12, walk=[-144, 0])
    L.on_floor('monster_trap', 20, 12, walk=[-144, 0], speed=120)
    L.rockfall(28, 7, 11)
    L.on_floor('clone_trap', 35, 10)
    L.on_floor('monster_trap', 49, 12, walk=[-192, 0], speed=130)
    L.enemy('mimic_stump', 62, 10, lunge=144)
    L.flash(68, 11)
    L.on_floor('hidden_spike', 75, 12, count=2)
    L.start(2, 11)
    L.door(79, 12)
    L.mark(9, 17, 25, 33, 44, 57, 66)
    save(16, L, 'Monster Den',
         ['Monsters burst out of the floor. Jump over them.', 'A second monster, slower to appear. Jump over it.',
          'A rock hangs above. Run through quickly.', 'Your shadow chases you. Keep moving and do not stop.',
          'The last monster waits near the door.', 'Not every tree stump is a stump. Watch for an open eye.',
          HINT_SLOT], 'Monster Den')


def level17():
    """Rainy bunker hill: terraces that go up to a peak and come down again."""
    L = Lvl(92)
    terraces = ((1, 18, 12), (18, 34, 10), (34, 50, 8), (50, 58, 6), (58, 66, 8), (66, 74, 10), (74, 91, 12))
    for c0, c1, floor in terraces:
        L.room(c0, c1, floor - 4, floor)
    for a, b in zip(terraces, terraces[1:]):
        edge = b[0]
        top = min(a[2], b[2]) - 5
        L.room(edge - 2, edge + 2, top, min(a[2], b[2]))
    for c, floor in ((9, 12), (45, 8), (86, 12)):
        L.room(c, c + 3, floor - 5, floor - 5)         # sandbag niches in the roof
    L.on_floor('time_bomb', 10, 12)
    L.on_floor('fake_safe_zone', 23, 10, w=144)
    L.on_floor('time_bomb', 29, 10)
    L.on_floor('fake_checkpoint', 40, 8)
    L.on_floor('time_bomb', 45, 8)
    L.on_floor('time_bomb', 54, 6)
    L.on_floor('fake_safe_zone', 60, 8, w=144)
    L.enemy('hopper', 69, 10, range=96, hop_height=40, hop_len=48)
    L.on_floor('time_bomb', 78, 12)
    L.flash(83, 12)
    L.start(2, 12)
    L.door(89, 12)
    L.mark(9, 20, 27, 38, 43, 58, 66, 80)
    save(17, L, 'Bomb Squad',
         ['Bombs start a fuse when you get close. Back off or wait for the blast.',
          'Green pads are not safe. Do not stand on them.', 'Another bomb. Be patient.',
          'This flag is fake. A real checkpoint stays calm.', 'Two bombs close together. Use the gap between the blasts.',
          'One last fake pad, then the door.', 'It squats before it hops. Watch the shadow.', HINT_SLOT],
         'Careful with the bombs')


def level18():
    """Blossom tree tops: trunks of different heights standing in a sea of thorns."""
    L = Lvl(92)
    L.room(1, 91, 1, 13)
    L.rock(1, 7, 1, 1)
    L.fill(1, 91, 13, 13, '^')

    def trunk(c0, c1, floor):
        L.rock(c0, c1, floor + 1, 13)

    trunk(1, 8, 10)
    trunk(10, 13, 9)
    trunk(15, 18, 8)
    trunk(20, 29, 7)
    trunk(31, 40, 10)
    trunk(44, 55, 6)
    trunk(57, 73, 8)
    trunk(73, 91, 10)
    L.rock(21, 27, 1, 2)                               # the branch the falling slab hangs from
    L.trap('falling_ceiling', 22 * CELL, 3 * CELL, w=144, h=40, fall=L.y(7) - 40 - 3 * CELL)
    L.on_floor('hidden_spike', 34, 10, count=3)
    L.saw(48, 6, 144, 170)
    L.enemy('flyer', 65, 8, range=200, altitude=100, amplitude=18, speed=100)
    L.rockfall(76, 4, 10, radius=34, kind='falling_trap')
    L.rock(75, 78, 1, 3)
    L.flash(79, 10)
    L.saw(83, 10, 96, 170)
    L.start(2, 10)
    L.door(89, 10)
    L.mark(8, 20, 31, 41, 47, 58, 74)
    save(18, L, 'Treetop Run',
         ['Climb the platforms. Each jump is a small gap.', 'A ceiling waits above the high platform. Move fast.',
          'Spikes hide in the floor below.', 'The gap is wide. Use your double jump.', 'A saw and then the door.',
          'The bat never flies to the floor. Stay low.', HINT_SLOT],
         'Up we go', requires='double_jump')


def level19():
    """Candy palace: a high gallery, a drop, a ledge with a secret under it."""
    L = Lvl(104)
    L.room(1, 33, 4, 8)
    L.room(33, 37, 4, 12)
    L.room(37, 103, 8, 12)
    for c in (7, 15, 23, 42, 52):
        L.room(c, c + 4, 2 if c < 33 else 6, 3 if c < 33 else 7)
    L.on_floor('fake_door', 10, 8)
    L.on_floor('fake_exit', 18, 8)
    L.on_floor('teleport_trap', 28, 8, target=[-384, 0])
    L.on_floor('fake_checkpoint', 41, 12)
    L.on_floor('fake_safe_zone', 48, 12, w=144)
    L.on_floor('fake_door', 56, 12)
    L.room(60, 76, 4, 12)
    L.rock(62, 64, 11, 12)                             # steps
    L.rock(64, 66, 10, 12)
    L.rock(66, 74, 9, 12)                              # the slab
    L.secret(70, 74, 11, 12, 71)
    L.on_floor('visit_trap', 82, 12, variants=[{'type': 'sudden_spike', 'pos': [150, 0]},
                                               {'type': 'sudden_wall', 'pos': [150, 0]}, {'type': 'none'}])
    L.on_floor('sudden_spike', 89, 12)
    L.flash(93, 12)
    L.trap('surprise_saw', 99 * CELL, L.y(12) - 26)
    L.start(2, 8)
    L.door(101, 12)
    L.mark(8, 14, 24, 39, 46, 54, 60, 78, 91)
    save(19, L, 'Everything Lies',
         ['Doors lie. Jump over them.', 'The green gate lies too.', 'Portals send you back. Jump over them.',
          'Flags can lie as well.', 'Green pads are not safe. A real checkpoint stays calm.', 'One more fake door.',
          'Climb the steps. Look under the slab after you jump down.',
          'This spot remembers you. It changes on every visit.', HINT_SLOT], 'Everything lies')


def level20():
    """Guardian ruins: a long road of old traps that ends in the great hall of the golem."""
    L = Lvl(156)
    L.room(1, 125, 6, 11)
    L.rock(1, 7, 5, 5)
    for c in (10, 28, 44, 54, 86, 96, 112):
        L.room(c, c + 5, 4, 5)                         # broken arches
    L.on_floor('hidden_spike', 8, 11, count=3)
    L.chasm(16, 25, 11)
    L.laser(32, 6, 11)
    L.saw(37, 11, 192, 180)
    L.chasm(48, 52, 11)
    L.rockfall(58, 6, 11)
    L.crusher(64, 6, 11)
    L.chasm(70, 82, 11)
    for i, x in enumerate((71 * CELL, 71 * CELL + 180, 71 * CELL + 360)):
        L.trap('disappearing_platform', x, L.y(11), w=128, h=20, phase=float(i))
    L.on_floor('time_bomb', 90, 11)
    L.on_floor('fake_exit', 100, 11)
    L.flash(108, 11)
    L.on_floor('hidden_spike', 116, 11, count=2)
    L.room(124, 155, 1, 11)                            # the hall
    boss_x = 139 * CELL + 24
    L.boss = {'type': 'root_golem', 'pos': [boss_x, L.y(11)]}
    L.start(2, 11)
    L.door(152, 11)
    L.mark(7, 14, 30, 46, 69, 88, 98, 106, 122)
    save(20, L, "The Guardian's Gate",
         ['The finale of World 1. Everything you learned is here.', 'A wide gap. Use your double jump.',
          'A laser, then a saw. Time them.', 'A short gap, then rocks and crushers.',
          'Blinking platforms over the last pit.', 'A bomb and a fake exit. The real door glows gold.',
          'The guardian waits past the fake exit.', 'Spikes, then a scratched slot. Jump over both.',
          'Dodge the shockwave, rocks and vine. After a slam, double jump on the sunk head.'],
         "The Guardian's Gate", requires='double_jump')


if __name__ == '__main__':
    for fn in (level11, level12, level13, level14, level15, level16, level17, level18, level19, level20):
        fn()
    print('levels 11-20 written')
