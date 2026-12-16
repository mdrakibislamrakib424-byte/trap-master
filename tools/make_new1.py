#!/usr/bin/env python3
"""The NEW levels 1-10: one winding road (one corridor), from very easy to hard.
Every level brings one new danger and keeps the ones before it, so a new player learns step by step.
Written to data/levels/. Art: worlds 21-30 (tools/make_maze_art2.py).
Run:  python3 tools/make_new1.py && python3 tools/solve_rooms.py --dir data/levels
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_rooms2 import Lvl, CELL  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'levels')
F = 11                         # the row the player walks in

PALETTES = {
    1: ('#6a4527', '#9be04a', '#a8e0ff', '#b88448'),
    2: ('#d8d4c4', '#5cc080', '#b8e4f8', '#ff7a7a'),
    3: ('#4a3a7a', '#b898f0', '#6a3a9a', '#9a62e8'),
    4: ('#3e5a40', '#9adc6a', '#cfeec0', '#dcc868'),
    5: ('#5a9ed8', '#f0fcff', '#08244a', '#34e0b8'),
    6: ('#b4502c', '#f4a868', '#e0605a', '#b04a2a'),
    7: ('#9a6428', '#f0c060', '#7a4824', '#c89030'),
    8: ('#e8e2f2', '#e8b830', '#cce8ff', '#f0d060'),
    9: ('#5a3a1e', '#b07a44', '#0a3a48', '#7a9ab0'),
    10: ('#5e0c20', '#e8b830', '#5a0c22', '#e4e4f2'),
}


def spikes(L, c, n=1):
    L.put(c, F, '^' * n)


def ceiling(L, c0, c1, rows=1):
    """Rock hanging from the ceiling, for looks (the road stays 7 rows tall around it)."""
    L.rock(c0, c1, 3, 2 + rows)


def base(width, high=3):
    L = Lvl(width)
    L.room(1, width - 1, high, F)
    L.rock(1, 7, 1, 2)
    return L


def save(num, L, name, hints, sign, signs=(), **extra):
    wall, edge, back, spike = PALETTES[num]
    sl = [{'pos': [70, 64], 'text': sign, 'size': 22}] if sign else []
    for col, text in signs:
        sl.append({'pos': [col * CELL, 4 * CELL], 'text': text, 'size': 22})
    if len(hints) == len(L.marks):
        hints = ['Run to the door. Jump over the dangers.'] + list(hints)
    data = {'id': num, 'name': name, 'world': 1, 'theme': 20 + num, 'max_tier': 1, 'requires': '',
            'map': L.rows(), 'palette': {'wall': wall, 'edge': edge, 'back': back, 'spike': spike},
            'traps': L.traps, 'checkpoints': L.marks, 'hints': hints, 'signs': sl}
    if L.enemies:
        data['enemies'] = L.enemies
    data.update(extra)
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, 'level_%02d.json' % num), 'w') as f:
        json.dump(data, f, indent=1)


# ------------------------------------------------------------------ 1  Meadow: spikes and one small pit
def level1():
    L = base(72)
    for c, a, b in ((12, 3, 5), (30, 3, 4), (58, 4, 5)):
        ceiling(L, c, c + a, 1)
    spikes(L, 12)
    spikes(L, 21, 2)
    L.chasm(31, 34, F)
    spikes(L, 41)
    L.rock(47, 52, F, F)                       # a low step to jump up
    spikes(L, 55, 2)
    L.chasm(61, 64, F)
    spikes(L, 66)
    L.start(2, F)
    L.door(69, F)
    L.mark(5, 19, 29, 39, 54, 60)
    save(1, L, 'First Steps',
         ['Spikes are sharp. Jump over them.', 'Two spikes next to each other. Jump a little earlier.',
          'A gap in the ground. Jump from the very edge.', 'One more spike. You are doing well.',
          'Jump up the step, then over the spikes.', 'Almost there. One last gap.'],
         'Jump over the spikes', signs=[(30, 'Jump across the gap')])


# ------------------------------------------------------------------ 2  Seaside: platforms and wider pits
def level2():
    L = base(80)
    spikes(L, 12)
    L.chasm(18, 22, F)
    for c, f in ((19, F),):
        pass
    L.rock(24, 28, F, F)
    spikes(L, 31, 2)
    L.chasm(38, 42, F)
    L.rock(39, 41, F - 1, F - 1)               # a stepping stone over the pit
    spikes(L, 47)
    L.rock(52, 56, 10, F)                       # a block to climb
    spikes(L, 60)
    spikes(L, 67, 2)
    L.chasm(72, 75, F)
    L.start(2, F)
    L.door(77, F)
    L.mark(6, 16, 36, 45, 50, 64, 71)
    for c0, c1 in ((8, 11), (34, 37), (62, 66)):
        ceiling(L, c0, c1, 2)
    save(2, L, 'Cliffside Path',
         ['Jump over the spike, then over the gap.', 'Wide gap. Run, then jump from the edge.',
          'A stone floats over the pit. Use it.', 'Spikes before the climb.',
          'Climb the block. Jump high.', 'Two spikes in a row. Jump early.', 'The last gap is wide. Jump at the edge.'],
         'The sea is below you', signs=[(18, 'Wide gap ahead')])


# ------------------------------------------------------------------ 3  Lavender: the first saw
def level3():
    L = base(84)
    spikes(L, 11)
    L.saw(19, F, 144, 110)                     # a slow saw rolls on the ground
    spikes(L, 27, 2)
    L.chasm(33, 37, F)
    L.rock(34, 36, F - 1, F - 1)
    L.saw(44, F, 192, 120)
    spikes(L, 52)
    L.rock(56, 60, 10, F)
    L.saw(64, F, 192, 130)
    L.chasm(72, 75, F)
    spikes(L, 78)
    L.start(2, F)
    L.door(81, F)
    L.mark(6, 16, 31, 40, 50, 62, 70)
    for c0, c1 in ((14, 17), (40, 44), (66, 70)):
        ceiling(L, c0, c1, 2)
    save(3, L, 'Lavender Dusk',
         ['A saw rolls on the ground. Wait until it turns away, then jump over it.',
          'Spikes, then a gap. Do not rush.', 'Stay calm. Jump over the saw when it is far from you.',
          'One spike. Then climb the block.', 'The saw is faster here. Watch it first.',
          'A gap, then a spike. Nearly done.', 'Almost at the door.'],
         'Watch the saw', signs=[(19, 'A saw. Wait, then jump.')])


# ------------------------------------------------------------------ 4  Bamboo: surprise spikes and falling rocks
def level4():
    L = base(88)
    spikes(L, 10)
    L.on_floor('sudden_spike', 17, F)          # looks like plain floor: spikes pop up
    L.saw(26, F, 160, 120)
    L.rockfall(34, 3, F, 28)
    spikes(L, 38, 2)
    L.chasm(44, 48, F)
    L.rock(45, 47, F - 1, F - 1)
    L.on_floor('sudden_spike', 54, F)
    L.rockfall(60, 3, F, 28)
    L.rock(64, 68, 10, F)
    spikes(L, 70)
    L.saw(74, F, 144, 130)
    L.on_floor('sudden_spike', 81, F)
    L.start(2, F)
    L.door(85, F)
    L.mark(6, 15, 24, 32, 42, 52, 58, 62, 72)
    for c0, c1 in ((12, 15), (29, 32), (50, 54), (76, 80)):
        ceiling(L, c0, c1, 2)
    save(4, L, 'Bamboo Whispers',
         ['Look at the floor. Some spikes pop up when you come close.', 'A scratched slot means: jump over it.',
          'Pass the saw, then watch for the rock above.', 'A rock falls when you walk under it. Run!',
          'A gap with a stone in the middle.', 'Another hidden spike.', 'A rock above the next step.',
          'Climb the block.', 'Saw, then a last hidden spike.'],
         'Not every spike is visible', signs=[(17, 'Look at the floor')])


# ------------------------------------------------------------------ 5  Aurora: lasers and the first enemy
def level5():
    L = base(92)
    spikes(L, 10)
    L.laser(17, 3, F)
    L.enemy('patroller', 26, F, range=120)
    L.chasm(34, 38, F)
    L.rock(35, 37, F - 1, F - 1)
    L.laser(44, 3, F, phase=1.0)
    spikes(L, 50, 2)
    L.on_floor('sudden_spike', 57, F)
    L.rock(61, 65, 10, F)
    L.laser(70, 3, F)
    L.enemy('patroller', 76, F, range=110)
    L.saw(82, F, 128, 140)
    L.start(2, F)
    L.door(89, F)
    L.mark(6, 15, 24, 32, 42, 48, 55, 60, 68, 74)
    for c0, c1 in ((12, 15), (40, 43), (52, 56), (78, 81)):
        ceiling(L, c0, c1, 2)
    save(5, L, 'Frozen Lights',
         ['A laser beam blinks. Run through when it is off.', 'A grumpy blob walks here. Jump over it.',
          'A gap with a stone.', 'Another laser. Wait for it to switch off.', 'Spikes, then a hidden one.',
          'Floor spikes pop up. Jump early.', 'Climb the block.', 'A laser, then a blob.',
          'A blob blocks the road. Jump over it.', 'The last saw is fast.'],
         'Time your run', signs=[(17, 'Wait for the light to go off')])


# ------------------------------------------------------------------ 6  Canyon: crushers
def level6():
    L = base(96)
    spikes(L, 10)
    L.crusher(17, 4, F)
    L.chasm(24, 28, F)
    L.rock(25, 27, F - 1, F - 1)
    L.enemy('patroller', 34, F, range=120)
    L.crusher(42, 4, F, phase=0.8)
    L.saw(48, F, 160, 140)
    spikes(L, 55, 2)
    L.rock(59, 63, 10, F)
    L.crusher(68, 4, F)
    L.laser(74, 3, F, phase=1.3)
    L.on_floor('sudden_spike', 80, F)
    L.chasm(85, 89, F)
    L.rock(86, 88, F - 1, F - 1)
    L.start(2, F)
    L.door(93, F)
    L.mark(6, 15, 22, 32, 40, 46, 53, 58, 66, 72, 78, 83)
    for c0, c1 in ((12, 15), (30, 33), (50, 54), (78, 82)):
        ceiling(L, c0, c1, 2)
    save(6, L, 'Red Canyon',
         ['A stone press slams down. Watch the shadow, then run under it.', 'A wide gap with a stone.',
          'A blob and a press. Take them one at a time.', 'Press, then a saw.', 'Spikes before the climb.',
          'Climb the block.', 'Press again. Wait for it to go up.', 'A laser after the press.',
          'A hidden spike.', 'Last gap.', 'The door is near.', 'Jump!'],
         'Mind the press', signs=[(17, 'The press slams down')])


# ------------------------------------------------------------------ 7  Factory: fast saws and sliding walls
def level7():
    L = base(100)
    y = L.y(F)
    spikes(L, 10)
    L.flash(16, F)
    L.trap('moving_wall', 23 * CELL, y - 60, w=40, h=60, to=[200, 0], speed=110)
    L.saw(32, F, 192, 150)
    L.chasm(40, 44, F)
    L.rock(41, 43, F - 1, F - 1)
    L.crusher(49, 4, F)
    L.trap('electric_trap', 54 * CELL, y - 22, dir='right', length=144, on_time=0.8, off_time=1.8)
    spikes(L, 61, 2)
    L.rock(65, 69, 10, F)
    L.flash(74, F)
    L.trap('moving_wall', 80 * CELL, y - 60, w=40, h=60, to=[160, 0], speed=130)
    L.on_floor('sudden_spike', 88, F)
    L.chasm(92, 96, F)
    L.rock(93, 95, F - 1, F - 1)
    L.start(2, F)
    L.door(98, F)
    L.mark(6, 14, 21, 30, 38, 47, 52, 59, 64, 72, 78, 86, 91)
    for c0, c1 in ((12, 15), (35, 38), (57, 60), (84, 87)):
        ceiling(L, c0, c1, 2)
    save(7, L, 'Brass Works',
         ['A saw shoots out of the floor slot. Jump over it.', 'A wall slides back and forth. Time it.',
          'The saw rolls. Pass it when it is far away.', 'A gap with a stone.', 'The press, then an arc.',
          'The arc of lightning blinks. Cross when it is off.', 'Spikes before the climb.', 'Climb the block.',
          'Another saw from a slot.', 'A fast wall. Wait.', 'A hidden spike.', 'Two spikes next.', 'Last gap.'],
         'Everything moves here', signs=[(23, 'Wait for the wall')])


# ------------------------------------------------------------------ 8  Sky temple: blinking platforms, fake floor
def level8():
    L = base(104)
    y = L.y(F)
    spikes(L, 10)
    L.chasm(16, 21, F)                         # wide pit crossed by blinking stones
    for i, x in enumerate((16 * CELL + 6, 18 * CELL + 6, 20 * CELL - 70)):
        L.trap('disappearing_platform', x, y - 24, w=96, h=20, phase=float(i % 2))
    L.saw(27, F, 160, 150)
    L.on_floor('sudden_spike', 34, F)
    L.chasm(40, 44, F)
    L.put(40, F + 1, 'ff')                      # a fake floor next to the real stone
    L.put(40, 13, '^^')
    L.rock(45, 49, 10, F)
    L.crusher(55, 4, F, phase=1.0)
    L.enemy('hopper', 61, F, range=96, hop_height=40)
    L.laser(67, 3, F)
    spikes(L, 72, 2)
    L.chasm(78, 84, F)
    for i, x in enumerate((78 * CELL + 6, 80 * CELL + 6, 82 * CELL + 6)):
        L.trap('disappearing_platform', x, y - 24, w=96, h=20, phase=float(i % 2))
    L.flash(90, F)
    L.on_floor('sudden_spike', 96, F)
    L.start(2, F)
    L.door(101, F)
    L.mark(6, 14, 25, 32, 38, 47, 53, 59, 65, 70, 76, 88, 94)
    for c0, c1 in ((8, 12), (46, 50), (84, 88)):
        ceiling(L, c0, c1, 2)
    save(8, L, 'Temple in the Clouds',
         ['White stones blink in and out. Jump when they are solid.', 'Cross the gap on the blinking stones.',
          'A saw rolls here.', 'A hidden spike.', 'Part of the floor is fake. Jump over the whole gap.',
          'Climb the block.', 'A press. Time it.', 'A bouncy ghost jumps up and down.',
          'A laser.', 'Spikes before the big gap.', 'The big gap. Use the stones.', 'A saw from a slot.',
          'A hidden spike before the door.'],
         'Do not look down', signs=[(16, 'The stones blink')])


# ------------------------------------------------------------------ 9  Ship: hidden spikes, falling ceilings
def level9():
    L = base(108)
    y = L.y(F)
    spikes(L, 9)
    L.put(14, F, '^h')
    L.saw(22, F, 144, 150)
    L.trap('falling_ceiling', 30 * CELL, 5 * CELL, w=144, h=40, fall=200)
    L.on_floor('sudden_spike', 38, F)
    L.chasm(44, 48, F)
    L.rock(45, 47, F - 1, F - 1)
    L.enemy('patroller', 54, F, range=120)
    L.put(60, F, 'hh')
    L.crusher(65, 4, F)
    L.rock(70, 74, 10, F)
    L.trap('surprise_saw', 82 * CELL, y - 26)
    L.enemy('hopper', 88, F, range=96, hop_height=40)
    L.flash(93, F)
    L.put(98, F, '^hh')
    L.chasm(102, 105, F)
    L.start(2, F)
    L.door(106, F)
    L.mark(6, 12, 20, 28, 36, 42, 52, 58, 63, 69, 80, 86, 92, 97)
    for c0, c1 in ((12, 16), (50, 54), (76, 80)):
        ceiling(L, c0, c1, 2)
    save(9, L, 'Ghost Ship',
         ['Some spikes hide in the planks.', 'Another hidden spike. Jump early.', 'A saw rolls here.',
          'The ceiling falls when you pass. Run, do not stop.', 'A hidden spike pops up.',
          'A gap with a stone.', 'A blob walks here.', 'The floor hides spikes here.', 'A press. Time it.',
          'Climb the block.', 'A saw rushes out of nowhere.', 'A bouncy ghost.', 'A fast saw.',
          'Spikes, some hidden.'],
         'Trust nothing', signs=[(30, 'The ceiling is loose')])


# ------------------------------------------------------------------ 10  Ballroom: everything together
def level10():
    L = base(120)
    y = L.y(F)
    spikes(L, 9)
    L.flash(14, F)
    L.trap('moving_wall', 21 * CELL, y - 60, w=40, h=60, to=[180, 0], speed=120)
    L.chasm(28, 32, F)
    L.rock(29, 31, F - 1, F - 1)
    L.crusher(38, 4, F)
    L.crusher(42, 4, F, phase=1.0)
    L.laser(48, 3, F)
    L.put(53, F, '^hh')
    L.saw(60, F, 192, 160)
    L.on_floor('sudden_spike', 68, F)
    L.chasm(74, 80, F)
    for i, x in enumerate((74 * CELL + 6, 76 * CELL + 6, 78 * CELL + 6)):
        L.trap('disappearing_platform', x, y - 24, w=96, h=20, phase=float(i % 2))
    L.enemy('hopper', 86, F, range=96, hop_height=40)
    L.trap('falling_ceiling', 91 * CELL, 5 * CELL, w=144, h=40, fall=200)
    L.trap('electric_trap', 97 * CELL, y - 22, dir='right', length=144, on_time=0.8, off_time=1.8)
    L.rock(103, 107, 10, F)
    L.on_floor('fake_door', 111, F)
    L.start(2, F)
    L.door(117, F)
    L.mark(6, 12, 19, 26, 36, 46, 51, 58, 66, 72, 84, 89, 95, 101, 109)
    for c0, c1 in ((8, 12), (34, 38), (62, 66), (100, 104)):
        ceiling(L, c0, c1, 2)
    save(10, L, 'The Grand Ball',
         ['The last test of the first part. Everything you learned is here.', 'A saw from a slot.',
          'A sliding wall.', 'A gap with a stone.', 'Two presses. Watch the shadows.', 'A laser.',
          'A hidden spike.', 'A saw rolls here.', 'A floor spike pops up.', 'Blinking stones over a pit.',
          'A bouncy ghost.', 'The ceiling falls.', 'A lightning arc.', 'Climb the block.',
          'One of the doors is a lie. The real one glows gold.'],
         'The Grand Ball', signs=[(111, 'Which door is real?')])


if __name__ == '__main__':
    for fn in (level1, level2, level3, level4, level5, level6, level7, level8, level9, level10):
        fn()
    print('new levels 1-10 written to data/levels')
