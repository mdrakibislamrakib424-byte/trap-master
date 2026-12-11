#!/usr/bin/env python3
"""Generates data/levels/level_NN.json for World 1 (levels 1-10).
Run:  python3 tools/make_levels.py && python3 tools/validate_levels.py
Coordinates are in pixels. Ground top is y = 600. One tile = 64 px.
Player limits (see player.gd): single jump clears about 130 px up and ~190 px across,
double jump about 240 px up and ~310 px across."""
import json, math, os

OUT = os.path.join(os.path.dirname(__file__), '..', 'data', 'levels')


class Level:
    def __init__(self, num, name, hints, max_tier=1, requires=''):
        self.num, self.name, self.hints = num, name, hints
        self.max_tier, self.requires = max_tier, requires
        self.blocks, self.spikes, self.cps, self.traps, self.signs = [], [], [], [], []
        self.spawn, self.exit_pos = [60, 600], None

    def block(self, x, y, w, h): self.blocks.append([x, y, w, h])
    def ground(self, x0, x1, y=600, depth=500): self.block(x0, y, x1 - x0, depth)
    def spike(self, x, y, n, d='up'): self.spikes.append([x, y, n] + ([d] if d == 'down' else []))
    def cp(self, x, y=600): self.cps.append([x, y])
    def sign(self, x, y, text, size=22): self.signs.append({'pos': [x, y], 'text': text, 'size': size})
    def exit(self, x, y=600): self.exit_pos = [x, y]

    def trap(self, t, x, y, **params):
        e = {'type': t, 'pos': [x, y]}
        if params: e['params'] = params
        self.traps.append(e)

    def save(self):
        assert len(self.hints) == len(self.cps) + 1, (self.num, 'need one hint per checkpoint + 1')
        max_x = max([b[0] + b[2] for b in self.blocks] + [self.exit_pos[0]]) 
        width = int(math.ceil((max_x + 448 + 256) / 64.0)) * 64
        data = {
            'id': self.num, 'name': self.name, 'world': 1,
            'bounds': [-448, -896, width, 2048], 'kill_y': 1000,
            'spawn': self.spawn, 'exit': self.exit_pos,
            'max_tier': self.max_tier, 'requires': self.requires,
            'blocks': self.blocks, 'spikes': self.spikes, 'checkpoints': self.cps,
            'traps': self.traps, 'signs': self.signs, 'hints': self.hints,
        }
        with open(os.path.join(OUT, 'level_%02d.json' % self.num), 'w') as f:
            json.dump(data, f, indent=1)


def sign_start(l, text):
    l.sign(40, 440, text, 26)


# ------------------------------------------------------------------ 1  First Steps
l = Level(1, 'First Steps', [
    'Use the left and right buttons to run, and JUMP to jump.',
    'Jump over the spikes. Hold JUMP for a higher jump.',
    'Almost there. Jump the gap, then reach the door.'])
l.ground(-400, 1500); l.ground(1660, 2300); l.block(2300, 536, 500, 564); l.block(2960, 536, 800, 564)
l.sign(40, 440, 'RUN with the left and right buttons', 24)
l.sign(560, 440, 'JUMP: tap for a low jump, hold for a high jump', 22)
l.spike(760, 600, 2)
l.sign(1500, 440, 'Gaps are fine. Jump!', 22)
l.cp(1740)
l.spike(1950, 600, 3)
l.sign(2900, 380, 'Checkpoint flags save your place', 22)
l.cp(3040, 536)
l.spike(3260, 536, 2)
l.exit(3560, 536)
l.save()

# ------------------------------------------------------------------ 2  Surprise!
l = Level(2, 'Surprise!', [
    'Some spikes are hiding in the floor. Jump early.',
    'Spikes pop up when you get close. Jump before they appear.',
    'The last spikes appear right in front of you. Be ready.'])
l.ground(-400, 2400); l.ground(2560, 3800)
l.sign(40, 440, 'Not everything is what it seems', 24)
l.trap('hidden_spike', 860, 600, count=3)
l.cp(1250)
l.spike(1500, 600, 2)
l.trap('hidden_spike', 1900, 600, count=2, trigger_margin=90)
l.cp(2640)
l.trap('sudden_spike', 3100, 600)
l.exit(3560)
l.save()

# ------------------------------------------------------------------ 3  Do Not Trust the Floor
l = Level(3, 'Do Not Trust the Floor', [
    'Some tiles have cracks. Jump over the cracked ones.',
    'Cracked tiles crumble when you step on them. Skip them.',
    'Same trick again, with more tiles. Look for the cracks.'])
l.ground(-400, 900)
l.block(900, 600, 128, 40); l.trap('fake_ground', 1028, 600, w=128, h=40)
l.block(1156, 600, 128, 40); l.trap('fake_ground', 1284, 600, w=128, h=40)
l.block(1412, 600, 128, 40)
l.ground(1668, 2600)
l.trap('fake_ground', 2600, 600, w=128, h=40); l.block(2728, 600, 128, 40)
l.trap('fake_ground', 2856, 600, w=128, h=40); l.block(2984, 600, 128, 40)
l.trap('fake_ground', 3112, 600, w=128, h=40); l.block(3240, 600, 128, 40)
l.ground(3368, 4100)
l.sign(40, 440, 'Do not trust the floor', 26)
l.cp(1740)
l.cp(3440)
l.exit(3860)
l.save()

# ------------------------------------------------------------------ 4  Sharp Things
l = Level(4, 'Sharp Things', [
    'Climb the stairs and keep going right.',
    'Jump over the spikes on the ground.',
    'Wait for the saw to move away, then jump over it.',
    'Two saws in a row. Take them one at a time.'])
l.ground(-400, 900); l.block(900, 536, 256, 564); l.block(1156, 472, 256, 628); l.block(1412, 536, 256, 564)
l.ground(1668, 3200); l.ground(3360, 4400)
l.sign(40, 440, 'Saws patrol along their track', 24)
l.cp(1760)
l.spike(1900, 600, 3)
l.cp(2160)
l.trap('moving_saw', 2300, 574, to=[320, 0], speed=200)
l.spike(2800, 600, 2)
l.cp(3440)
l.trap('moving_saw', 3700, 574, to=[280, 0], speed=240)
l.exit(4250)
l.save()

# ------------------------------------------------------------------ 5  Up and Over  (double jump)
l = Level(5, 'Up and Over', [
    'The gap is too wide for one jump. Jump again in the air.',
    'The ceiling falls when you walk under it. Move fast or wait.',
    'Climb the platforms, then watch the ceiling again.'], max_tier=2, requires='double_jump')
l.ground(-400, 1000); l.ground(1280, 2400)
l.block(2500, 536, 128, 40); l.block(2740, 472, 128, 40); l.block(2980, 408, 128, 40)
l.block(3220, 408, 900, 692)
l.sign(40, 440, 'DOUBLE JUMP: press JUMP again in the air', 24)
l.cp(1360)
l.trap('falling_ceiling', 1700, 280, w=200, h=40, fall=260)
l.cp(3300, 408)
l.trap('falling_ceiling', 3620, 100, w=200, h=40, fall=260)
l.exit(4000, 408)
l.save()

# ------------------------------------------------------------------ 6  The Door Was Lying
l = Level(6, 'The Door Was Lying', [
    'A door is not always an exit. Jump over it.',
    'The green gate looks like the exit. It is not. Jump over it.',
    'Portals send you back. Jump over them.',
    'The real exit glows gold.'])
l.ground(-400, 3900)
l.sign(40, 440, 'Look for the golden door', 26)
l.trap('fake_door', 900, 600)
l.cp(1250)
l.trap('fake_exit', 1700, 600)
l.cp(2050)
l.trap('teleport_trap', 2500, 600, target=[-360, 0])
l.cp(2900)
l.trap('fake_door', 3200, 600)
l.exit(3650)
l.save()

# ------------------------------------------------------------------ 7  Blink
l = Level(7, 'Blink', [
    'The platforms blink before they vanish. Hop forward when the next one is solid.',
    'Lasers flicker before they fire. Cross while they are off.',
    'One last laser, then the door.'])
l.ground(-400, 800); l.ground(1520, 3400)
l.trap('disappearing_platform', 840, 600, phase=0.0)
l.trap('disappearing_platform', 1010, 600, phase=1.0)
l.trap('disappearing_platform', 1180, 600, phase=2.0)
l.trap('disappearing_platform', 1350, 600, phase=0.0)
l.sign(40, 440, 'Platforms blink, then disappear', 24)
l.cp(1600)
l.trap('laser_trap', 2000, 350, dir='down', length=250, phase=0.0)
l.trap('laser_trap', 2300, 350, dir='down', length=250, phase=1.4)
l.cp(2640)
l.trap('laser_trap', 2900, 350, dir='down', length=250, phase=0.7)
l.exit(3200)
l.save()

# ------------------------------------------------------------------ 8  Look Up
l = Level(8, 'Look Up', [
    'Something hangs above the path. Run through quickly.',
    'The wall moves. Jump over it, or wait for a gap.',
    'A monster pops out of the floor. Jump over it.',
    'Another rock waits above. Move on quickly.'])
l.ground(-400, 4000)
l.block(800, 40, 200, 80); l.block(3000, 40, 200, 80)
l.sign(40, 440, 'Look up!', 26)
l.trap('falling_rock', 900, 150)
l.cp(1250)
l.trap('moving_wall', 1700, 504, to=[320, 0], speed=120)
l.cp(2200)
l.trap('monster_trap', 2500, 600)
l.cp(2900)
l.trap('falling_trap', 3100, 150)
l.exit(3700)
l.save()

# ------------------------------------------------------------------ 9  Fake Everything
l = Level(9, 'Fake Everything', [
    'Not every flag is a checkpoint. A real one lights up and stays calm.',
    'The green pad looks safe. Do not stand on it.',
    'The bomb has a fuse. Back off, or wait for the blast.',
    'Another flag. Is it real?'])
l.ground(-400, 4000)
l.sign(40, 440, 'Trust nothing', 26)
l.trap('fake_checkpoint', 700, 600)
l.cp(1100)
l.trap('fake_safe_zone', 1400, 600, w=200)
l.cp(1800)
l.trap('time_bomb', 2100, 600)
l.trap('fake_checkpoint', 2600, 600)
l.cp(2900)
l.trap('fake_safe_zone', 3150, 600, w=200)
l.exit(3750)
l.save()

# ------------------------------------------------------------------ 10  Graduation
l = Level(10, 'Graduation', [
    'The last test of World 1 part one. Everything you learned is here.',
    'Time the crusher, then the electric arc.',
    'Saws and hidden spikes. Keep moving.',
    'One more fake. The real exit glows gold.'], max_tier=2, requires='double_jump')
l.ground(-400, 900); l.ground(1190, 2200); l.ground(2360, 4000)
l.spike(600, 600, 2)
l.sign(40, 440, 'Graduation', 30)
l.cp(1270)
l.trap('crushing_trap', 1700, 220)
l.trap('electric_trap', 2000, 578)
l.cp(2440)
l.trap('moving_saw', 2700, 574, to=[300, 0], speed=220)
l.trap('hidden_spike', 3100, 600, count=2)
l.cp(3350)
l.trap('fake_exit', 3550, 600)
l.exit(3820)
l.save()
print('levels written')
