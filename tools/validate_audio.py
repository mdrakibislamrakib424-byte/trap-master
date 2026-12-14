#!/usr/bin/env python3
"""Checks every audio file and every sound name used by the game (Phase 11).

    python3 tools/validate_audio.py

Fails (exit code 1) when:
  - a script or data file plays a sound effect that has no .wav file,
  - a music path in the data files does not exist,
  - a .wav is not 16 bit PCM, is empty, clips, or starts/ends with a loud jump (it would click),
  - a music loop has a big jump from its last sample back to its first sample.
Only warns about sound effects that nothing uses.
Uses only the Python standard library.
"""
import glob
import json
import math
import os
import re
import struct
import sys
import wave

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
SFX = os.path.join(AUDIO, "sfx")

PLAY_RX = re.compile(r'play_(?:sfx|near)\("([a-z_0-9]+)"')
ZONE_RX = re.compile(r'Vector2\.ZERO, "([a-z_0-9]+)"')
DATA_RX = re.compile(r'"sfx_[a-z_]+"\s*:\s*"([a-z_0-9]+)"')
MUSIC_RX = re.compile(r'"music"\s*:\s*"(res://[^"]+)"')
MUSIC_CONST_RX = re.compile(r'"(res://assets/audio/[^"]+\.wav)"')

errors = []
warnings = []


def read_wav(path):
    with wave.open(path, "rb") as w:
        n = w.getnframes()
        info = (w.getnchannels(), w.getsampwidth(), w.getframerate(), n)
        raw = w.readframes(n)
    if info[1] != 2:
        return info, None
    count = len(raw) // 2
    return info, struct.unpack("<%dh" % count, raw)


def check_wav(path, is_music):
    rel = os.path.relpath(path, AUDIO)
    try:
        info, samples = read_wav(path)
    except Exception as exc:  # noqa: BLE001
        errors.append("%s: cannot be read (%s)" % (rel, exc))
        return
    channels, width, rate, frames = info
    if width != 2:
        errors.append("%s: must be 16 bit (is %d bit)" % (rel, width * 8))
        return
    if frames == 0 or not samples:
        errors.append("%s: empty file" % rel)
        return
    if channels != 1:
        warnings.append("%s: %d channels (the game uses mono)" % (rel, channels))
    step = channels
    mono = samples[::step]
    peak = max(abs(s) for s in mono) / 32768.0
    if peak >= 0.995:
        errors.append("%s: clips (peak %.3f)" % (rel, peak))
    if peak < 0.05:
        errors.append("%s: almost silent (peak %.3f)" % (rel, peak))
    first, last = mono[0] / 32768.0, mono[-1] / 32768.0
    if is_music:
        # the loop goes from the last sample back to the first one
        if abs(last - first) > 0.15:
            errors.append("%s: loop point jumps %.2f (it will click when looping)" % (rel, abs(last - first)))
    else:
        if abs(last) > 0.05:
            errors.append("%s: ends loudly (%.2f), it will click" % (rel, last))
        if abs(first) > 0.35:
            warnings.append("%s: starts loudly (%.2f)" % (rel, first))


def scan(folder, extensions, patterns, found):
    for dirpath, _dirs, files in os.walk(folder):
        for name in files:
            if not name.endswith(extensions):
                continue
            path = os.path.join(dirpath, name)
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
            for rx in patterns:
                for m in rx.finditer(text):
                    found.setdefault(m.group(1), os.path.relpath(path, ROOT))


def main():
    sfx_used = {}
    music_used = {}
    scan(os.path.join(ROOT, "scripts"), (".gd",), [PLAY_RX, ZONE_RX], sfx_used)
    scan(os.path.join(ROOT, "data"), (".json",), [DATA_RX], sfx_used)
    scan(os.path.join(ROOT, "data"), (".json",), [MUSIC_RX], music_used)
    scan(os.path.join(ROOT, "scripts"), (".gd",), [MUSIC_CONST_RX], music_used)

    # sound effects
    files = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(SFX, "*.wav"))}
    for name, where in sorted(sfx_used.items()):
        if name not in files:
            errors.append("sound effect '%s' is used in %s but assets/audio/sfx/%s.wav is missing" % (name, where, name))
    # names used through code that the regexes cannot see
    indirect = {"respawn", "checkpoint", "death_bonk", "death_pop", "death_squeak", "death_boing", "death_wah",
                "death_fall", "jump", "double_jump", "wall_jump", "land", "land_hard", "step", "dash",
                "splash", "ui_tick", "victory", "level_complete", "secret"}
    for name in sorted(files - set(sfx_used) - indirect):
        warnings.append("sound effect '%s' is not used by any script or data file" % name)

    # music
    for path, where in sorted(music_used.items()):
        real = os.path.join(ROOT, path.replace("res://", ""))
        if not os.path.exists(real):
            errors.append("music file %s is used in %s but does not exist" % (path, where))

    # file quality
    for path in sorted(glob.glob(os.path.join(AUDIO, "**", "*.wav"), recursive=True)):
        rel = os.path.relpath(path, AUDIO)
        check_wav(path, is_music=("music" in rel or rel.startswith("menu_music") or rel.startswith("boss_music")))

    # the volume tables in the sound manager must name real files
    with open(os.path.join(ROOT, "scripts", "autoload", "audio_manager.gd"), encoding="utf-8") as fh:
        manager = fh.read()
    block = re.search(r"const MIX := \{(.*?)\n\}", manager, re.S)
    if block:
        for name in re.findall(r'^\s+"([a-z_0-9]+)": \{', block.group(1), re.M):
            if name != "click" and name not in files:
                errors.append("audio_manager.gd MIX has '%s' but there is no such sound file" % name)

    # the data files must still be valid JSON
    for path in glob.glob(os.path.join(ROOT, "data", "**", "*.json"), recursive=True):
        try:
            with open(path, encoding="utf-8") as fh:
                json.load(fh)
        except ValueError as exc:
            errors.append("%s: invalid JSON (%s)" % (os.path.relpath(path, ROOT), exc))

    print("sound effects used: %d, files: %d, music files used: %d" % (len(sfx_used), len(files), len(music_used)))
    for w in warnings:
        print("WARNING:", w)
    for e in errors:
        print("ERROR:  ", e)
    if errors:
        print("AUDIO CHECK FAILED (%d errors)" % len(errors))
        sys.exit(1)
    print("AUDIO CHECK OK")


if __name__ == "__main__":
    main()
