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
        self.secrets, self.special = [], False
        self.boss = None
        self.enemies = []
        self.spawn, self.exit_pos = [60, 600], None

    def block(self, x, y, w, h): self.blocks.append([x, y, w, h])
    def ground(self, x0, x1, y=600, depth=500): self.block(x0, y, x1 - x0, depth)
    def spike(self, x, y, n, d='up'): self.spikes.append([x, y, n] + ([d] if d == 'down' else []))
    def cp(self, x, y=600): self.cps.append([x, y])
    def sign(self, x, y, text, size=22): self.signs.append({'pos': [x, y], 'text': text, 'size': size})
    def exit(self, x, y=600): self.exit_pos = [x, y]
    def secret(self, x, y=600): self.secrets.append([x, y])
    def secret_wall(self, x, y, w=64, h=64): self.trap('secret_wall', x, y, w=w, h=h)

    def trap(self, t, x, y, **params):
        e = {'type': t, 'pos': [x, y]}
        if params: e['params'] = params
        self.traps.append(e)

    def enemy(self, t, x, y=600, **params):
        e = {'type': t, 'pos': [x, y]}
        if params: e['params'] = params
        self.enemies.append(e)

    def encore(self, hint, length=900):
        """Adds a new flat section after the old exit: a checkpoint where the door
        was, then room for one new obstacle. Returns (start_x, floor_y)."""
        x, y = self.exit_pos
        for b in self.blocks:
            if b[1] == y and b[0] <= x <= b[0] + b[2]:
                b[2] = max(b[2], x + length + 300 - b[0])
                break
        else:
            raise ValueError('no floor under the exit of level %d' % self.num)
        self.cp(x, y)
        self.hints.append(hint)
        self.exit(x + length, y)
        return x, y

    def gauntlet(self, first, saw_at, second):
        """Extra length: one danger, then the flash saw, then another danger."""
        x, y = self.encore('Look at the floor. A scratched slot means: jump over it.', 1600)
        self.hazard(first, x + 350, y)
        self.trap('flash_saw', x + saw_at, y)
        self.hazard(second, x + saw_at + 420, y)

    def hazard(self, kind, x, y):
        if kind == 'spikes': self.spike(x, y, 2)
        elif kind == 'spikes3': self.spike(x, y, 3)
        elif kind == 'hidden': self.trap('hidden_spike', x, y, count=2)
        elif kind == 'sudden': self.trap('sudden_spike', x, y)
        elif kind == 'saw': self.trap('moving_saw', x, y - 26, to=[160, 0], speed=200)
        elif kind == 'front_saw': self.trap('surprise_saw', x + 380, y - 26)
        elif kind == 'rock': self.trap('falling_trap', x, y - 450, fall=416)
        elif kind == 'laser': self.trap('laser_trap', x, y - 250, dir='down', length=250, phase=0.7)
        elif kind == 'crusher': self.trap('crushing_trap', x, y - 380)
        elif kind == 'bomb': self.trap('time_bomb', x, y)
        elif kind == 'wall': self.trap('sudden_wall', x, y)
        else: raise ValueError(kind)

    def save(self):
        if self.num <= 20:
            return                    # levels 1-20 are mazes now: tools/make_rooms.py and make_rooms2.py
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
        if self.secrets: data['secrets'] = self.secrets
        if self.special: data['special'] = True
        if self.enemies: data['enemies'] = self.enemies
        if self.boss:
            data['boss'] = self.boss
            data['exit_locked_until_boss'] = True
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
l.sign(2900, 380, 'One mistake starts the level over. Each level gives you 5 lives.', 22)
l.cp(3040, 536)
l.spike(3260, 536, 2)
l.exit(3560, 536)
l.gauntlet('spikes', 800, 'spikes')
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
l.gauntlet('hidden', 850, 'spikes3')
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
l.gauntlet('spikes3', 750, 'hidden')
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
l.gauntlet('saw', 880, 'spikes3')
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
l.gauntlet('spikes', 900, 'rock')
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
l.gauntlet('hidden', 760, 'wall')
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
l.gauntlet('laser', 850, 'spikes3')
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
l.trap('falling_trap', 3100, 150, fall=416)
l.exit(3700)
l.gauntlet('rock', 900, 'hidden')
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
l.gauntlet('sudden', 720, 'bomb')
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
l.gauntlet('saw', 890, 'crusher')
l.save()

# ------------------------------------------------------------------ 11  Into the Woods (precision)
l = Level(11, 'Into the Woods', [
    'Jump from platform to platform. Do not rush.',
    'Spikes hide in the floor here. Jump early.',
    'More platforms. Every gap is about the same size.',
    'Watch the spikes, then time the saw.'])
l.ground(-400, 800)
for x, y in [(950, 600), (1190, 536), (1430, 472), (1670, 536), (1910, 600)]: l.block(x, y, 96, 40)
l.ground(2160, 3400)
for x, y in [(3560, 600), (3800, 600), (4040, 536), (4280, 536)]: l.block(x, y, 96, 40)
l.block(4520, 536, 1080, 564)
l.sign(40, 440, 'Small platforms. Take your time.', 24)
l.cp(2250)
l.trap('hidden_spike', 2600, 600, count=3)
l.cp(3300)
l.cp(4620, 536)
l.trap('sudden_spike', 4900, 536)
l.trap('moving_saw', 5100, 510, to=[200, 0], speed=200)
l.exit(5500, 536)
x, y = l.encore('A grumpy blob guards the path. Jump over it.')
l.enemy('patroller', x + 450, y)
l.gauntlet('spikes3', 770, 'saw')
l.save()

# ------------------------------------------------------------------ 12  Rolling Logs (moving obstacles)
l = Level(12, 'Rolling Logs', [
    'Walls slide back and forth. Jump over them.',
    'The second wall is faster. Watch its rhythm.',
    'Two saws. Pass the first one, stop, then the second.',
    'Wait for the saw to move away.',
    'Spikes and a wall slide along the floor. Jump early.',
    'Last wall, then the door.'])
l.ground(-400, 5200)
l.sign(40, 440, 'Everything moves here', 26)
l.trap('moving_wall', 900, 504, to=[300, 0], speed=140)
l.trap('moving_wall', 1500, 504, to=[260, 0], speed=170)
l.cp(1350)
l.cp(1880)
l.trap('moving_saw', 2050, 574, to=[300, 0], speed=240)
l.cp(2500)
l.trap('moving_saw', 2650, 574, to=[300, 0], speed=240)
l.cp(3070)
l.trap('moving_spikes', 3400, 600, count=4, to=[300, 0], speed=170)
l.trap('moving_wall', 3900, 504, to=[300, 0], speed=150)
l.cp(4330)
l.exit(4800)
x, y = l.encore('A wall can rise from the floor. Be ready to jump.')
l.trap('sudden_wall', x + 500, y)
l.gauntlet('wall', 920, 'front_saw')
l.save()

# ------------------------------------------------------------------ 13  Deep Pit (fake floor + blinking + secret)
l = Level(13, 'Deep Pit', [
    'Blinking platforms first, then cracked tiles. Skip the cracked ones.',
    'Spikes hide in the floor, and a ceiling waits above the next part.',
    'Climb the steps and cross the top. Not every wall is solid.'])
l.ground(-400, 800)
l.trap('disappearing_platform', 840, 600, phase=0.0)
l.block(1090, 600, 128, 40); l.trap('fake_ground', 1218, 600, w=128, h=40); l.block(1346, 600, 128, 40)
l.trap('disappearing_platform', 1520, 600, phase=1.0)
l.trap('disappearing_platform', 1700, 600, phase=2.0)
l.trap('disappearing_platform', 1880, 600, phase=0.0)
l.ground(2130, 5000)
l.block(3230, 536, 100, 64); l.block(3330, 472, 70, 128)       # steps up
l.block(3400, 408, 600, 128)                                     # slab (a hidden room is underneath)
l.block(3400, 536, 64, 64); l.secret_wall(3936, 536)
l.sign(40, 440, 'Pits ahead', 26)
l.cp(2210)
l.trap('hidden_spike', 2500, 600, count=3)
l.trap('falling_ceiling', 2800, 280, w=200, h=40, fall=260)
l.cp(3100)
l.secret(3700, 600)
l.exit(4600)
l.gauntlet('hidden', 820, 'rock')
l.save()

# ------------------------------------------------------------------ 14  Night Watch (timed traps)
l = Level(14, 'Night Watch', [
    'Lasers flicker before they fire. Cross while they are off.',
    'Two crushers. Watch the shadow on the floor.',
    'An electric arc, then a laser. Time both.',
    'Three lasers in a row, then a crusher.',
    'Almost there. One more crusher and the door.',
    'The door is close.'])
l.ground(-400, 5200)
l.trap('laser_trap', 900, 350, dir='down', length=250, phase=0.0)
l.trap('laser_trap', 1150, 350, dir='down', length=250, phase=1.4)
l.cp(1350)
l.trap('crushing_trap', 1700, 220)
l.trap('crushing_trap', 2100, 220, phase=1.5)
l.cp(1930)
l.trap('electric_trap', 2500, 578)
l.cp(2815)
l.trap('laser_trap', 2900, 350, dir='down', length=250, phase=0.7)
l.cp(3100)
l.trap('laser_trap', 3300, 350, dir='down', length=250, phase=0.0)
l.trap('laser_trap', 3500, 350, dir='down', length=250, phase=1.4)
l.trap('laser_trap', 3700, 350, dir='down', length=250, phase=0.7)
l.trap('crushing_trap', 4000, 220)
l.cp(4350)
l.exit(4800)
x, y = l.encore('Something flies at you from the front. Jump!')
l.trap('surprise_saw', x + 700, y - 26)
l.gauntlet('laser', 780, 'crusher')
l.save()

# ------------------------------------------------------------------ 15  Upside Down (SPECIAL: gravity + wind)
l = Level(15, 'Upside Down', [
    'Step into the purple zone. Gravity flips, so walk on the ceiling.',
    'The wind blows in gusts. Cross the gap when it is calm. You need a double jump.',
    'Another gravity zone with a saw on the ceiling. Jump over it.',
    'The door is ahead.'], max_tier=2, requires='double_jump')
l.special = True
l.ground(-400, 2100); l.ground(2380, 6000)
l.block(900, 300, 720, 60); l.block(3000, 300, 800, 60)
l.sign(40, 440, 'SPECIAL LEVEL: gravity and wind', 26)
l.trap('reverse_gravity', 940, 360, zone=[0, 0, 640, 240])
l.spike(1000, 600, 16)
l.cp(1750)
l.trap('wind_trap', 2040, 320, zone=[0, 0, 440, 280], force=-900)
l.cp(2560)
l.cp(2850)
l.trap('reverse_gravity', 3040, 360, zone=[0, 0, 720, 240])
l.trap('moving_saw', 3300, 386, to=[300, 0], speed=220)
l.exit(4400)
l.gauntlet('saw', 930, 'sudden')
l.save()

# ------------------------------------------------------------------ 16  Monster Den
l = Level(16, 'Monster Den', [
    'Monsters burst out of the floor. Jump over them.',
    'A second monster, slower to appear. Jump over it.',
    'A rock hangs above. Run through quickly.',
    'Your shadow chases you. Keep moving and do not stop.',
    'The last monster waits near the door.'])
l.ground(-400, 3200); l.ground(3380, 5600)
l.block(2000, 40, 200, 80)
l.sign(40, 440, 'Monster Den', 28)
l.trap('surprise_monster', 900, 600)
l.cp(1220)
l.trap('monster_trap', 1500, 600, walk=[-240, 0])
l.cp(1850)
l.trap('falling_rock', 2100, 150)
l.cp(2450)
l.trap('clone_trap', 2700, 600)
l.spike(3000, 600, 2)
l.cp(3460)
l.trap('monster_trap', 3800, 600, walk=[-240, 0])
l.exit(4400)
x, y = l.encore('Not every tree stump is a stump. Watch for an open eye.')
l.enemy('mimic_stump', x + 500, y)
l.gauntlet('spikes3', 740, 'hidden')
l.save()

# ------------------------------------------------------------------ 17  Bomb Squad
l = Level(17, 'Bomb Squad', [
    'Bombs start a fuse when you get close. Back off or wait for the blast.',
    'Green pads are not safe. Do not stand on them.',
    'Another bomb. Be patient.',
    'This flag is fake. A real checkpoint stays calm.',
    'Two bombs close together. Use the gap between the blasts.',
    'One last fake pad, then the door.'])
l.ground(-400, 5500)
l.sign(40, 440, 'Careful with the bombs', 26)
l.trap('time_bomb', 900, 600)
l.cp(1180)
l.trap('fake_safe_zone', 1500, 600, w=200)
l.cp(1800)
l.trap('time_bomb', 2100, 600)
l.cp(2430)
l.trap('fake_checkpoint', 2600, 600)
l.cp(2800)
l.trap('time_bomb', 3200, 600)
l.trap('time_bomb', 3600, 600)
l.cp(3900)
l.trap('fake_safe_zone', 4200, 600, w=200)
l.exit(4900)
x, y = l.encore('It squats before it hops. Watch the shadow.')
l.enemy('hopper', x + 450, y)
l.gauntlet('bomb', 940, 'spikes3')
l.save()

# ------------------------------------------------------------------ 18  Treetop Run (vertical, double jump)
l = Level(18, 'Treetop Run', [
    'Climb the platforms. Each jump is a small gap.',
    'A ceiling waits above the high platform. Move fast.',
    'Spikes hide in the floor below.',
    'The gap is wide. Use your double jump.',
    'A saw and then the door.'], max_tier=2, requires='double_jump')
l.ground(-400, 800)
for x, y in [(950, 536), (1180, 472), (1420, 408), (1660, 344)]: l.block(x, y, 128, 40)
l.block(1900, 344, 700, 756)
l.ground(2720, 3600); l.ground(3900, 5400)
l.sign(40, 440, 'Up we go', 26)
l.cp(1980, 344)
l.trap('falling_ceiling', 2300, 36, w=200, h=40, fall=260)
l.cp(2800)
l.trap('hidden_spike', 3200, 600, count=3)
l.cp(3500)
l.cp(4000)
l.trap('moving_saw', 4400, 574, to=[300, 0], speed=220)
l.exit(5000)
x, y = l.encore('The bat never flies to the floor. Stay low.')
l.enemy('flyer', x + 450, y)
l.gauntlet('rock', 830, 'saw')
l.save()

# ------------------------------------------------------------------ 19  Everything Lies (secret)
l = Level(19, 'Everything Lies', [
    'Doors lie. Jump over them.',
    'The green gate lies too.',
    'Portals send you back. Jump over them.',
    'Flags can lie as well.',
    'Green pads are not safe. A real checkpoint stays calm.',
    'One more fake door.',
    'Climb the steps. Look under the slab after you jump down.'])
l.ground(-400, 5600)
l.block(3930, 536, 100, 64); l.block(4030, 472, 70, 128)
l.block(4100, 408, 600, 128); l.block(4100, 536, 64, 64); l.secret_wall(4636, 536)
l.sign(40, 440, 'Everything lies', 26)
l.trap('fake_door', 900, 600)
l.cp(1150)
l.trap('fake_exit', 1400, 600)
l.cp(1700)
l.trap('teleport_trap', 1900, 600, target=[-420, 0])
l.cp(2150)
l.trap('fake_checkpoint', 2400, 600)
l.cp(2620)
l.trap('fake_safe_zone', 2800, 600, w=200)
l.cp(3160)
l.trap('fake_door', 3400, 600)
l.cp(3700)
l.secret(4400, 600)
l.exit(5100)
x, y = l.encore('This spot remembers you. It changes on every visit.')
l.trap('visit_trap', x + 450, y, variants=[
    {'type': 'sudden_spike', 'pos': [150, 0]},
    {'type': 'sudden_wall', 'pos': [150, 0]},
    {'type': 'none'}])
l.gauntlet('sudden', 860, 'front_saw')
l.save()

# ------------------------------------------------------------------ 20  The Guardian's Gate (finale gauntlet)
l = Level(20, "The Guardian's Gate", [
    'The finale of World 1. Everything you learned is here.',
    'A wide gap. Use your double jump.',
    'A laser, then a saw. Time them.',
    'A short gap, then rocks and crushers.',
    'Blinking platforms over the last pit.',
    'A bomb and a fake exit. The real door glows gold.',
    'The guardian waits past the fake exit.',
    'Spikes, then a scratched slot. Jump over both.',
    'Dodge the shockwave, rocks and vine. After a slam, double jump on the sunk head.'], max_tier=2, requires='double_jump')
l.ground(-400, 1500); l.ground(1760, 3000); l.ground(3180, 4400); l.ground(4950, 9224)
l.block(3450, 40, 200, 80)
l.sign(40, 440, "The Guardian's Gate", 30)
l.trap('hidden_spike', 800, 600, count=3)
l.cp(1130)
l.cp(1850)
l.cp(2060)
l.trap('laser_trap', 2200, 350, dir='down', length=250, phase=0.0)
l.trap('moving_saw', 2500, 574, to=[260, 0], speed=220)
l.cp(3260)
l.trap('falling_rock', 3550, 150)
l.trap('crushing_trap', 3900, 220)
l.cp(4150)
l.trap('disappearing_platform', 4440, 600, phase=0.0)
l.trap('disappearing_platform', 4610, 600, phase=1.0)
l.trap('disappearing_platform', 4780, 600, phase=2.0)
l.cp(5030)
l.trap('time_bomb', 5400, 600)
l.trap('fake_exit', 5800, 600)
l.cp(6100)
l.spike(6450, 600, 3)
l.trap('flash_saw', 6900, 600)
l.trap('hidden_spike', 7300, 600, count=2)
l.cp(7800)
l.block(9160, -200, 64, 800)                                     # arena end wall
l.boss = {'type': 'root_golem', 'pos': [8520, 600]}              # arena x 7880..9160
l.exit(9060)
l.save()

# ------------------------------------------------------------------ 101  Hidden Grove (secret level)
# Opens when the stars of levels 13 and 19 are both found.
l = Level(101, 'Hidden Grove', [
    'The floor is icy. Start and stop early.',
    'Water slows you. Tap JUMP to swim.',
    'Something shimmers on the floor. Jump over it.',
    'The turning bar is optional. The door is ahead.'])
l.ground(-400, 4000)
l.sign(40, 440, 'You found the secret level!', 26)
l.trap('ice_trap', 350, 600)
l.cp(950)
l.trap('water_trap', 1200, 470, zone=[0, 0, 380, 130])
l.cp(1850)
l.trap('invisible_trap', 2300, 600, count=2)
l.cp(2700)
l.trap('rotating_platform', 3100, 430, length=180)
l.exit(3600)
x, y = l.encore('One last scratched slot.', 800)
l.trap('flash_saw', x + 400, y)
l.save()

print('levels written')
