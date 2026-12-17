#!/usr/bin/env python3
"""Checks the Phase 17 online parts (run by the GitHub build, no Godot needed):
  python3 tools/validate_online.py
- the config file is valid and holds no secret key
- every server function the game calls exists in supabase/schema.sql with the same parameter names
  and may be called by the right role
- every error the server can raise has a text (and a Bangla text)
- scenes, autoload, internet permission, level limits for every official level"""
import base64, glob, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
problems = []


def p(msg):
    problems.append(msg)
    print("PROBLEM:", msg)


def read(path):
    return open(os.path.join(ROOT, path), encoding="utf-8").read()


# ---------------------------------------------------------------- config
cfg = json.loads(read("data/online_config.json"))
url, key = str(cfg.get("url", "")).strip(), str(cfg.get("anon_key", "")).strip()
if (url == "") != (key == ""):
    p("online_config.json: fill in both url and anon_key, or leave both empty")
if url and not url.startswith("https://"):
    p("online_config.json: url must start with https://")
if key:
    parts = key.split(".")
    if len(parts) != 3:
        p("online_config.json: anon_key is not a key (it should look like xxxxx.yyyyy.zzzzz)")
    else:
        try:
            body = parts[1] + "=" * (-len(parts[1]) % 4)
            role = json.loads(base64.urlsafe_b64decode(body)).get("role")
            if role == "service_role":
                p("online_config.json holds the SECRET service_role key. Remove it at once and make a new key in Supabase!")
            elif role != "anon":
                p("online_config.json: the key has role '%s', expected 'anon'" % role)
        except Exception as e:  # noqa
            p("online_config.json: the key cannot be read (%s)" % e)
print("config:", "set (%s)" % url if url else "empty (online is off, the game works offline)")

for path in glob.glob(os.path.join(ROOT, "**/*"), recursive=True):
    if os.path.isdir(path) or not path.endswith((".gd", ".json", ".tscn", ".tres", ".cfg", ".godot", ".yml", ".yaml", ".txt")):
        continue
    rel = os.path.relpath(path, ROOT)
    if rel in ("scripts/online/online_core.gd", "tools/validate_online.py", "tools/smoke_online.gd", "data/online_config.json") or rel.startswith("supabase/"):
        continue
    try:
        if "service_role" in open(path, encoding="utf-8", errors="ignore").read():
            p("%s mentions service_role (the secret key must never be in the game)" % rel)
    except OSError:
        pass

# ---------------------------------------------------------------- SQL functions
sql = read("supabase/schema.sql")
funcs = {}
for m in re.finditer(r"create or replace function public\.(\w+)\((.*?)\)\s*returns", sql, re.S):
    args = []
    for a in m.group(2).split(","):
        a = a.strip()
        if a:
            args.append(a.split()[0])
    funcs[m.group(1)] = args
grants = {}
for m in re.finditer(r"grant execute on function public\.(\w+)\(.*?\)\s+to ([\w, ]+);", sql):
    grants[m.group(1)] = [r.strip() for r in m.group(2).split(",")]
print("SQL functions:", len(funcs))

calls = {}
for path in glob.glob(os.path.join(ROOT, "scripts/**/*.gd"), recursive=True):
    text = open(path, encoding="utf-8").read()
    for m in re.finditer(r'(?:call_server|call_api)\(\s*"(\w+)"\s*,\s*(\{[^}]*\}|\{\})', text):
        name, argtext = m.group(1), m.group(2)
        keys = re.findall(r'"(p_\w+)"', argtext)
        calls.setdefault(name, []).append((os.path.basename(path), keys, 'false' in text[m.end():m.end() + 80] or ', false)' in text[m.end() - 3:m.end() + 60]))
for name, uses in sorted(calls.items()):
    if name not in funcs:
        p("the game calls server function '%s' but schema.sql does not have it" % name)
        continue
    for fname, keys, anon in uses:
        for k in keys:
            if k not in funcs[name]:
                p("%s sends '%s' to %s() but the SQL function has no such parameter (%s)" % (fname, k, name, ", ".join(funcs[name])))
    if name not in grants:
        p("function %s has no 'grant execute'" % name)
for name in ("submit_run", "ensure_profile", "cloud_put", "share_level", "delete_account"):
    if name in grants and "anon" in grants[name]:
        p("%s must not be callable by anon" % name)
print("game calls:", ", ".join(sorted(calls)))

# ---------------------------------------------------------------- errors
util = read("scripts/online/online_util.gd")
texts = set(re.findall(r'^\s+"(\w+)": "', util.split("const ERROR_TEXT")[1].split("\n}\n")[0], re.M))
bn = json.loads(read("data/lang/bn.json"))
for m in re.finditer(r'^\s+"\w+": "((?:[^"\\]|\\.)*)",?$', util.split("const ERROR_TEXT")[1].split("\n}\n")[0], re.M):
    if m.group(1) not in bn:
        p("no Bangla text for: " + m.group(1))
for code in sorted(set(re.findall(r"raise exception '(\w+)'", sql))):
    if code not in texts:
        p("the server can raise '%s' but online_util.gd has no text for it" % code)

# ---------------------------------------------------------------- project
proj = read("project.godot")
if 'Online="*res://scripts/online/online_core.gd"' not in proj:
    p("project.godot: autoload Online is missing")
if "permissions/internet=true" not in read("export_presets.cfg"):
    p("export_presets.cfg: permissions/internet=true is missing (without it the phone blocks all online features)")
for scene in glob.glob(os.path.join(ROOT, "scenes/online/*.tscn")):
    t = open(scene).read()
    sp = re.search(r'path="res://([^"]+)"', t)
    if not sp or not os.path.exists(os.path.join(ROOT, sp.group(1))):
        p("%s: script not found" % os.path.basename(scene))
for path in ("scenes/online/leaderboard.tscn", "scenes/online/account.tscn", "scenes/online/online_levels.tscn"):
    if not os.path.exists(os.path.join(ROOT, path)):
        p("missing " + path)

# ---------------------------------------------------------------- level limits
limits = {int(m.group(1)): int(m.group(2)) for m in re.finditer(r"^\s+\((\d+), (\d+),", read("supabase/level_limits.sql"), re.M)}
for path in sorted(glob.glob(os.path.join(ROOT, "data/levels/level_*.json"))):
    n = int(re.search(r"level_(\d+)", path).group(1))
    if n <= 100 and n not in limits:
        p("supabase/level_limits.sql has no limit for level %d (run tools/make_online_limits.py)" % n)
for n, ms in limits.items():
    if ms < 1000 or ms > 600000:
        p("level %d: strange fastest time %d ms" % (n, ms))
print("level limits:", len(limits), "levels")

print("PROBLEMS:", len(problems))
sys.exit(1 if problems else 0)
