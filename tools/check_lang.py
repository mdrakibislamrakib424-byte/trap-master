#!/usr/bin/env python3
"""Checks data/lang/bn.json (run by the GitHub build, not part of the APK).
  1. valid JSON, no empty translation
  2. same % placeholders (%d, %s) in the key and in the Bangla text
  3. every key is really used somewhere in scripts/ or data/ (a typo means it never matches)
Prints which UI texts of the scripts have no Bangla yet (information only)."""
import glob, json, re, sys

ROOT = __file__.rsplit("/tools/", 1)[0] if "/tools/" in __file__ else "."
table = json.load(open(f"{ROOT}/data/lang/bn.json", encoding="utf-8"))
errors = 0

def ph(text):
    return sorted(re.findall(r"%[ds]", text))

for key, value in table.items():
    if not value.strip():
        print("EMPTY:", key); errors += 1
    if ph(key) != ph(value):
        print("PLACEHOLDER MISMATCH:", key, "->", value); errors += 1

sources = ""
for path in glob.glob(f"{ROOT}/scripts/**/*.gd", recursive=True) + glob.glob(f"{ROOT}/data/**/*.json", recursive=True):
    if path.endswith("bn.json"):
        continue
    sources += open(path, encoding="utf-8").read() + "\n"
for key in table:
    needle = json.dumps(key, ensure_ascii=False)[1:-1]
    if needle not in sources and key.replace("\n", "\\n") not in sources:
        print("UNUSED KEY (typo?):", key); errors += 1

pat = re.compile(r'(?:UIKit\.(?:label|button|stat_tile)|_wrapped|_toggle_row|_heading|_show_banner)\s*\(\s*(?:[a-z_]+,\s*)?("(?:[^"\\]|\\.)*")')
missing = {}
for path in glob.glob(f"{ROOT}/scripts/**/*.gd", recursive=True):
    for n, line in enumerate(open(path, encoding="utf-8"), 1):
        for m in pat.finditer(line):
            text = json.loads(m.group(1))
            if re.search(r"[A-Za-z]{3}", text) and text not in table and "%" not in text and text not in ("PrimaryButton", "DangerButton"):
                missing.setdefault(text, f"{path.split('/scripts/')[-1]}:{n}")
if missing:
    print(f"\nINFO: {len(missing)} UI texts have no Bangla yet (shown in English):")
    for text, where in sorted(missing.items()):
        print("  ", where, "|", text)
print(f"\n{len(table)} translations, {errors} problems")
sys.exit(1 if errors else 0)
