#!/usr/bin/env python3
"""Generates the Phase 11 sound effects (assets/audio/sfx/*.wav).

    python3 tools/make_audio.py            # writes the 14 new effects
    python3 tools/make_audio.py --list     # only prints the names
    python3 tools/make_audio.py --polish   # removes clicks at the start/end of older effects

Needs numpy. The output is deterministic (fixed random seed), 22050 Hz, mono, 16 bit,
the same format as the older effects. The older effects and the music are not touched.
After running, check everything with:  python3 tools/validate_audio.py
"""
import os
import sys
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx")
rng = np.random.default_rng(1103)


# ------------------------------------------------------------------ building blocks
def axis(d):
    return np.arange(int(SR * d)) / SR


def sweep(f0, f1, d, shape="sine", curve=1.0):
    t = axis(d)
    f = f0 + (f1 - f0) * (t / d) ** curve
    ph = 2.0 * np.pi * np.cumsum(f) / SR
    if shape == "square":
        return np.sign(np.sin(ph)) * 0.7
    if shape == "tri":
        return 2.0 / np.pi * np.arcsin(np.sin(ph))
    if shape == "saw":
        return 2.0 * ((ph / (2.0 * np.pi)) % 1.0) - 1.0
    return np.sin(ph)


def noise(d):
    return rng.uniform(-1.0, 1.0, int(SR * d))


def lowpass(x, cutoff):
    a = float(np.exp(-2.0 * np.pi * cutoff / SR))
    y = np.zeros_like(x)
    prev = 0.0
    for i in range(len(x)):
        prev = (1.0 - a) * x[i] + a * prev
        y[i] = prev
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def decay(d, tau, attack=0.002):
    t = axis(d)
    e = np.exp(-t / tau)
    if attack > 0.0:
        e *= np.minimum(t / attack, 1.0)
    return e


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def cat(*parts):
    return np.concatenate(parts)


def finish(x, peak=0.8, fade_ms=8.0):
    x = np.asarray(x, dtype=np.float64)
    top = float(np.max(np.abs(x)))
    if top > 0.0:
        x = x / top * peak
    fade = max(1, int(SR * fade_ms / 1000.0))
    x[-fade:] *= np.linspace(1.0, 0.0, fade)
    head = max(1, int(SR * 0.0008))
    x[:head] *= np.linspace(0.0, 1.0, head)
    return np.clip(x, -1.0, 1.0)


def save(name, x):
    os.makedirs(OUT, exist_ok=True)
    data = (np.round(x * 32767.0)).astype("<i2").tobytes()
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print("wrote %-14s %.2fs" % (name, len(x) / SR))


# ------------------------------------------------------------------ the sounds
def s_jump():
    d = 0.16
    x = 0.5 * sweep(330, 720, d, "square", 0.7) + 0.5 * sweep(330, 720, d, "sine", 0.7)
    return lowpass(x * decay(d, 0.07), 5000)


def s_double_jump():
    a = sweep(500, 900, 0.09, "tri") * decay(0.09, 0.05)
    b = sweep(760, 1350, 0.12, "tri") * decay(0.12, 0.06)
    return lowpass(cat(a, b), 6000)


def s_wall_jump():
    d = 0.15
    tone = sweep(260, 560, d, "square", 0.8) * decay(d, 0.07)
    tick = highpass(noise(d), 1500) * decay(d, 0.012) * 0.8
    return lowpass(mix(tone, tick), 5500)


def s_land():
    d = 0.14
    body = sweep(150, 55, d, "sine", 0.5) * decay(d, 0.05)
    grit = lowpass(noise(d), 900) * decay(d, 0.025) * 0.5
    return mix(body, grit)


def s_land_hard():
    d = 0.26
    body = sweep(110, 38, d, "sine", 0.5) * decay(d, 0.09)
    grit = lowpass(noise(d), 1400) * decay(d, 0.05) * 0.8
    crack = highpass(noise(0.04), 2000) * decay(0.04, 0.01) * 0.4
    return mix(body, grit, crack)


def s_step():
    d = 0.07
    tap = lowpass(noise(d), 2200) * decay(d, 0.018)
    thump = sweep(150, 100, d, "sine") * decay(d, 0.02) * 0.4
    return mix(tap, thump)


def s_dash():
    d = 0.22
    n = noise(d)
    dark = lowpass(n, 700)
    bright = lowpass(n, 4500)
    k = np.linspace(0.0, 1.0, len(n))
    body = dark * (1.0 - k) + bright * k
    shape = np.sin(np.pi * np.minimum(axis(d) / d, 1.0)) ** 0.7
    tone = sweep(380, 900, d, "sine", 0.8) * 0.25
    return (body + tone) * shape


def s_enemy_shot():
    d = 0.18
    x = sweep(950, 280, d, "square", 0.6) * decay(d, 0.07)
    return lowpass(x, 4500)


def s_boss_intro():
    d = 1.1
    rumble = lowpass(noise(d), 260) * np.sin(np.pi * np.minimum(axis(d) / d, 1.0)) ** 0.5
    drone = sweep(110, 52, d, "saw", 0.8) * decay(d, 0.6, 0.05) * 0.5
    boom = sweep(80, 36, 0.4, "sine") * decay(0.4, 0.15) * 0.9
    return mix(lowpass(rumble, 300), lowpass(drone, 600), np.concatenate([np.zeros(int(SR * 0.05)), boom]))


def s_boss_roar():
    d = 0.8
    grow = sweep(190, 70, d, "saw", 0.7)
    vibrato = 1.0 + 0.25 * np.sin(2 * np.pi * 28 * axis(d))
    body = lowpass(grow * vibrato, 900) * decay(d, 0.45, 0.03)
    breath = lowpass(noise(d), 1800) * decay(d, 0.3, 0.03) * 0.5
    return mix(body, breath)


def s_boss_hit():
    d = 0.3
    crack = highpass(noise(0.08), 1200) * decay(0.08, 0.02)
    body = sweep(220, 60, d, "square", 0.5) * decay(d, 0.09) * 0.6
    ping = sweep(1200, 700, 0.18, "tri") * decay(0.18, 0.06) * 0.4
    return lowpass(mix(crack, body, ping), 7000)


def s_boss_defeat():
    d = 1.5
    t = axis(d)
    rumble = lowpass(noise(d), 400) * decay(d, 0.55, 0.01)
    boom1 = sweep(90, 30, 0.6, "sine") * decay(0.6, 0.22)
    boom2 = np.concatenate([np.zeros(int(SR * 0.28)), sweep(75, 28, 0.7, "sine") * decay(0.7, 0.25) * 0.8])
    fall = sweep(520, 70, d, "saw", 1.6) * decay(d, 0.4, 0.02) * 0.35
    fizz = highpass(noise(d), 2500) * decay(d, 0.15) * 0.25
    return mix(rumble, boom1, boom2, lowpass(fall, 1500), fizz)


def _note(freq, d, level=1.0):
    t = axis(d)
    x = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(4 * np.pi * freq * t) + 0.15 * np.sin(6 * np.pi * freq * t)
    return x * decay(d, d * 0.55, 0.004) * level


def s_victory():
    # short rising fanfare: C5 E5 G5, then a held C6 chord
    seq = [(523.25, 0.12), (659.25, 0.12), (783.99, 0.12)]
    parts = [_note(f, d) for f, d in seq]
    head = cat(*parts)
    chord = mix(_note(1046.5, 0.7), _note(783.99, 0.7, 0.6), _note(659.25, 0.7, 0.6))
    return cat(head, chord)


def s_ui_tick():
    d = 0.04
    return lowpass(sweep(1500, 1100, d, "tri") * decay(d, 0.012), 6000)


SOUNDS = {
    "jump": s_jump,
    "double_jump": s_double_jump,
    "wall_jump": s_wall_jump,
    "land": s_land,
    "land_hard": s_land_hard,
    "step": s_step,
    "dash": s_dash,
    "enemy_shot": s_enemy_shot,
    "boss_intro": s_boss_intro,
    "boss_roar": s_boss_roar,
    "boss_hit": s_boss_hit,
    "boss_defeat": s_boss_defeat,
    "victory": s_victory,
    "ui_tick": s_ui_tick,
}


def polish():
    """Older effects that start or end on a loud sample click on some phones. Adds a very short
    fade (2 ms in, 12 ms out) to those files only, so running it twice changes nothing more."""
    import glob
    for path in sorted(glob.glob(os.path.join(OUT, "*.wav"))):
        with wave.open(path, "rb") as w:
            params = w.getparams()
            raw = w.readframes(w.getnframes())
        if params.sampwidth != 2 or params.nchannels != 1:
            continue
        x = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
        changed = False
        if abs(x[-1]) > 0.02:
            n = int(SR * 0.012)
            x[-n:] *= np.linspace(1.0, 0.0, n)
            changed = True
        if abs(x[0]) > 0.3:
            n = int(SR * 0.002)
            x[:n] *= np.linspace(0.0, 1.0, n)
            changed = True
        if changed:
            data = (np.round(np.clip(x, -1.0, 1.0) * 32767.0)).astype("<i2").tobytes()
            with wave.open(path, "wb") as w:
                w.setparams(params)
                w.writeframes(data)
            print("polished", os.path.basename(path))


def main():
    if "--polish" in sys.argv:
        polish()
        return
    if "--list" in sys.argv:
        print("\n".join(SOUNDS))
        return
    for name, fn in SOUNDS.items():
        save(name, finish(fn()))


if __name__ == "__main__":
    main()
