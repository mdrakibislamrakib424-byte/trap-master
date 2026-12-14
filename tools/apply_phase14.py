#!/usr/bin/env python3
"""Connects Phase 14 to the rest of the project. Safe to run more than once.

  1. scripts/main_menu.gd : the GAME MODES button opens res://scenes/modes.tscn
                            (only the body of _on_game_modes() is replaced)
  2. .github/workflows/build.yml : adds the Phase 14 smoke test step after the existing one

Usage (from the project folder):  python3 tools/apply_phase14.py
Nothing else of the project is changed. If a file was changed by somebody else in a way this
script does not know, it prints what to do by hand and leaves the file alone.
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
MENU = os.path.join(ROOT, "scripts", "main_menu.gd")
CI = os.path.join(ROOT, ".github", "workflows", "build.yml")

NEW_BODY = '    SceneManager.change_scene("res://scenes/modes.tscn")\n'

CI_STEP = '''
      - name: Smoke test - game modes (Phase 14)
        shell: bash
        run: |
          set +e
          timeout 900 godot --headless --fixed-fps 60 res://tools/smoke_modes.tscn > smoke_modes.log 2>&1
          STATUS=$?
          cat smoke_modes.log
          if [ "$STATUS" -ne 0 ] || ! grep -q "SMOKE MODES DONE" smoke_modes.log || grep -q -E "SCRIPT ERROR|Parse Error" smoke_modes.log; then
            echo ""
            echo "######## MODES SMOKE TEST FAILED (screenshot eta pathao) ########"
            grep -A3 -E "SCRIPT ERROR|Parse Error" smoke_modes.log | head -40
            exit 1
          fi
'''


def patch_menu():
    if not os.path.exists(MENU):
        print("main_menu.gd not found: change _on_game_modes() by hand to:  " + NEW_BODY.strip())
        return False
    text = open(MENU).read()
    if "res://scenes/modes.tscn" in text:
        print("main_menu.gd: already connected")
        return True
    pattern = re.compile(r"(func _on_game_modes\(\) -> void:\n)((?:    .*\n|\n(?=    ))+)")
    m = pattern.search(text)
    if not m:
        print("main_menu.gd: _on_game_modes() was not found. Make the GAME MODES button call:")
        print("    " + NEW_BODY.strip())
        return False
    text = text[:m.start(2)] + NEW_BODY + text[m.end(2):]
    open(MENU, "w").write(text)
    print("main_menu.gd: GAME MODES now opens the modes screen")
    return True


def patch_ci():
    if not os.path.exists(CI):
        print("build.yml not found: add the smoke_modes step by hand (see patches/build_yml_step.txt)")
        return False
    text = open(CI).read()
    if "smoke_modes" in text:
        print("build.yml: Phase 14 smoke test already there")
        return True
    if not text.endswith("\n"):
        text += "\n"
    open(CI, "w").write(text + CI_STEP)
    print("build.yml: Phase 14 smoke test step added")
    return True


if __name__ == "__main__":
    ok = patch_menu()
    ok = patch_ci() and ok
    sys.exit(0 if ok else 1)
