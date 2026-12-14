#!/usr/bin/env python3
"""Offline checker for Phase 13 (no Godot needed). Usage: python3 tools/check_phase13.py
Checks the data files and their cross references, scene/script paths, sound names, indentation
and a few GDScript mistakes that only show up when the game starts."""
import json, os, re, sys, glob
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
P = lambda *a: os.path.join(ROOT, *a)
errors = []
def err(msg): errors.append(msg); print('ERROR  ' + msg)

def jload(path):
    try: return json.load(open(path))
    except Exception as e: err('%s: %s' % (path, e)); return {}

ach = jload(P('data/phase13/achievements.json')).get('achievements', [])
skins = jload(P('data/phase13/skins.json')).get('skins', [])
prog = jload(P('data/phase13/progression.json'))
chal = jload(P('data/phase13/challenges.json'))
chars = jload(P('data/characters.json')).get('characters', [])
char_ids = {c['id'] for c in chars}
skin_keys = set()
for s in skins:
    if s['character'] not in char_ids: err('skin %s: unknown character' % s['id'])
    for k in ('body', 'accent'):
        if not re.fullmatch(r'#[0-9a-fA-F]{6}', s[k]): err('skin %s: bad colour %s' % (s['id'], s[k]))
    if s['accessory'] not in ('none', 'cape', 'cap', 'headband', 'hood', 'crown', 'horns', 'scarf', 'halo'): err('skin %s: unknown accessory' % s['id'])
    key = '%s:%s' % (s['character'], s['id'])
    if key in skin_keys: err('duplicate skin ' + key)
    skin_keys.add(key)
    if not os.path.exists(P('assets/art/hero_%s_%s.png' % (s['character'], s['id']))): err('missing sprite sheet for ' + key)
    if any(s['id'] == x['id'] for c in chars for x in c['skins']): err('skin id clashes with characters.json: ' + s['id'])

STATS = {'levels_cleared','best_level','jumps','dashes','flawless_levels','records_broken','clutch_finishes','bosses_defeated','secrets','deaths','login_streak_max','daily_done','weekly_done','events_done','player_level','shop_purchases','costumes_owned','levels_finished','login_days','endless_best','boss_rush_best','speedruns','speedrun_worlds','custom_done'} | {'world_clear_%d' % i for i in range(1, 6)}
ids = set()
def check_cond(c, aid):
    if 'all' in c:
        for x in c['all']: check_cond(x, aid)
    elif c.get('all_others'): pass
    elif c.get('stat') not in STATS: err('achievement %s: unknown stat %s' % (aid, c.get('stat')))
for a in ach:
    if a['id'] in ids: err('duplicate achievement ' + a['id'])
    ids.add(a['id'])
    check_cond(a['cond'], a['id'])
    r = a['reward']
    if r.get('xp', 0) <= 0: err('achievement %s must give XP (reset detection)' % a['id'])
    if 'skin' in r and r['skin'] not in skin_keys: err('achievement %s: unknown skin %s' % (a['id'], r['skin']))
    if a['tier'] not in ('bronze', 'silver', 'gold', 'diamond'): err('achievement %s: bad tier' % a['id'])
for need in ('first_victory','survivor','master_jumper','no_death','speed_demon','devil_hunter','secret_finder','ultimate_master'):
    if need not in ids: err('roadmap achievement missing: ' + need)
for m in prog.get('milestones', []):
    if 'skin' in m and m['skin'] not in skin_keys: err('milestone skin missing ' + m['skin'])
for s in chal['weekly']['skins']:
    if s not in skin_keys: err('weekly skin missing ' + s)
for lv in chal['daily']['pool'] + chal['weekly']['pool']:
    if not os.path.exists(P('data/levels/level_%02d.json' % lv)): err('pool level %d does not exist' % lv)
if len(prog['login_cycle']) != 7: err('login cycle should have 7 days')

# GDScript checks
sfx = {os.path.basename(f)[:-4] for f in glob.glob(P('assets/audio/sfx/*.wav'))}
for f in glob.glob(P('scripts/phase13/*.gd')) + glob.glob(P('tools/smoke_phase13.gd')):
    txt = open(f).read(); name = os.path.relpath(f, ROOT)
    if '\t' in txt: err(name + ': contains tab characters (project uses 4 spaces)')
    for pre in re.findall(r'preload\("([^"]+)"\)', txt):
        if not os.path.exists(P(pre[6:])): err('%s: preload target missing %s' % (name, pre))
    for s in re.findall(r'play_sfx\("([a-z_0-9]+)"', txt):
        if s not in sfx: err('%s: unknown sound %s' % (name, s))
    for ch, pair in ('(', ')'), ('[', ']'), ('{', '}'):
        clean = re.sub(r'"(?:\\.|[^"\\])*"', '""', txt)
        clean = re.sub(r'#.*', '', clean)
        if clean.count(ch) != clean.count(pair): err('%s: unbalanced %s%s' % (name, ch, pair))
    for i, line in enumerate(txt.split('\n'), 1):
        code = re.sub(r'"(?:\\.|[^"\\])*"', '""', line.split('#')[0])
        if re.search(r':=\s*\w+(\.\w+)*\.get\(', code) or re.search(r':=\s*\w+(\.\w+)*\[', code):
            err('%s:%d: ":=" with a Variant value (use an explicit type): %s' % (name, i, line.strip()))
        if (len(line) - len(line.lstrip(' '))) % 4 and line.strip() and not line.strip().startswith(('#', ')', ']', '}')):
            pass
for sc in glob.glob(P('scenes/phase13/*.tscn')):
    path = re.search(r'path="res://([^"]+)"', open(sc).read()).group(1)
    if not os.path.exists(P(path)): err('%s: script missing %s' % (sc, path))
if 'Phase13=' not in open(P('project.godot')).read(): print('NOTE   autoload Phase13 is not registered in project.godot yet (see PHASE13_README.md step 3)')
print('%d achievements, %d costumes, %d errors' % (len(ach), len(skins), len(errors)))
sys.exit(1 if errors else 0)
