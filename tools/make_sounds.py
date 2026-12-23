#!/usr/bin/env python3
"""Synthesizes every sound in audio/ from noise and sine waves, so nothing needs a license.

Run it after changing a recipe: python3 tools/make_sounds.py (needs numpy). Commit the .wav files.
"""
import pathlib
import wave

import numpy as np

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / "audio"
rng = np.random.default_rng(4)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds):
    return rng.uniform(-1, 1, int(RATE * seconds))


def low(x, hz):
    """One-pole low-pass, run twice for a steeper slope."""
    a = 1 - np.exp(-2 * np.pi * hz / RATE)
    for _ in range(2):
        y, out = 0.0, np.empty_like(x)
        for i, v in enumerate(x):
            y += a * (v - y)
            out[i] = y
        x = out
    return x


def high(x, hz):
    return x - low(x, hz)


def decay(seconds, tau, attack=0.002):
    s = t(seconds)
    return np.exp(-s / tau) * np.minimum(s / attack, 1)


def sweep(seconds, start, end, curve=1.0):
    s = t(seconds)
    f = start + (end - start) * (s / seconds) ** curve
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def tone(hz, seconds, tau, harmonics=(1, 0.4, 0.2)):
    s = t(seconds)
    wavef = sum(a * np.sin(2 * np.pi * hz * (i + 1) * s) for i, a in enumerate(harmonics))
    return wavef * decay(seconds, tau, 0.005)


def notes(sequence, gap, length, tau, harmonics=(1, 0.4, 0.2)):
    out = np.zeros(int(RATE * (gap * (len(sequence) - 1) + length)))
    for i, hz in enumerate(sequence):
        n = tone(hz, length, tau, harmonics)
        at = int(RATE * gap * i)
        out[at:at + len(n)] += n
    return out


def brass(hz, seconds):
    s = t(seconds)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5 * s)
    w = sum(np.sin(2 * np.pi * hz * k * np.cumsum(vib) / RATE) / k for k in range(1, 9))
    env = np.minimum(s / 0.08, 1) * np.minimum((seconds - s) / 0.35, 1)
    return low(w * env, 1500)


def explosion(seconds, tau, rumble):
    boom = sweep(seconds, 95, 28, 0.4) * decay(seconds, tau * 0.8)
    body = low(noise(seconds), rumble) * decay(seconds, tau) * 3.5
    crack = high(noise(seconds), 1500) * decay(seconds, 0.03) * 0.5
    return np.tanh(1.6 * (boom + body + crack))


def ambience(seconds=16):
    """A dark drone with a slow pulse. Every part repeats a whole number of times, so it loops."""
    s = t(seconds)
    f = lambda hz: np.round(hz * seconds) / seconds
    drone = sum(a * np.sin(2 * np.pi * f(hz) * s) for hz, a in [(55, 1), (55.4, 0.8), (82.4, 0.5), (110, 0.25), (130.8, 0.18)])
    drone *= 0.8 + 0.2 * np.sin(2 * np.pi * s * 2 / seconds)
    pulse = np.zeros_like(s)
    beat = tone(48, 0.5, 0.14, (1, 0.3))
    for i in range(16):
        at = i * RATE
        pulse[at:at + len(beat)] += beat * (1.0 if i % 4 == 0 else 0.45)
    wind = low(noise(seconds), 400)
    fade = int(RATE * 1.0)
    ramp = np.linspace(0, 1, fade)
    wind[:fade] = wind[:fade] * ramp + wind[-fade:] * (1 - ramp)
    return drone * 0.35 + pulse * 0.6 + wind * (0.8 + 0.5 * np.sin(2 * np.pi * s * 3 / seconds))


def boss_horn(seconds):
    """Two detuned low blasts with grinding metal under them."""
    s = t(seconds)
    swell = np.minimum(s / 0.35, 1) * np.minimum((seconds - s) / 0.9, 1)
    blast = sum(np.tanh(3 * np.sin(2 * np.pi * hz * s + 0.6 * np.sin(2 * np.pi * 5 * s))) for hz in (43.7, 44.3, 65.8))
    grind = low(noise(seconds), 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * s))
    return low(blast, 700) * swell + grind * swell * 1.5


SOUNDS = {
    "rifle": (0.6, lambda: high(noise(0.12), 500) * decay(0.12, 0.022) + sweep(0.12, 260, 70, 0.5) * decay(0.12, 0.03)),
    "unit_rifle": (0.4, lambda: high(noise(0.09), 900) * decay(0.09, 0.016) + sweep(0.09, 340, 120, 0.5) * decay(0.09, 0.02) * 0.6),
    "launcher": (0.7, lambda: low(noise(0.4), 900) * decay(0.4, 0.11) * 3 + sweep(0.4, 150, 45, 0.5) * decay(0.4, 0.1)),
    "explosion": (0.8, lambda: explosion(0.9, 0.2, 700)),
    "collapse": (0.95, lambda: explosion(2.2, 0.6, 420)),
    "hit": (0.45, lambda: tone(1900, 0.05, 0.012, (1, 0.5)) + high(noise(0.05), 3000) * decay(0.05, 0.008) * 0.6),
    "kill": (0.55, lambda: notes([880, 1320], 0.05, 0.16, 0.05, (1, 0.3))),
    "hurt": (0.6, lambda: low(noise(0.2), 600) * decay(0.2, 0.05) * 3 + sweep(0.2, 180, 70) * decay(0.2, 0.06)),
    "death": (0.4, lambda: low(noise(0.25), 1100) * decay(0.25, 0.06) * 2.5),
    "dash": (0.45, lambda: high(low(noise(0.28), 2600), 500) * np.sin(np.pi * t(0.28) / 0.28) ** 2 * 3),
    "claim": (0.55, lambda: notes([392, 523, 659], 0.09, 0.4, 0.16)),
    "build": (0.6, lambda: notes([196, 294], 0.12, 0.45, 0.14) + np.pad(low(noise(0.2), 900) * decay(0.2, 0.05) * 2, (0, int(RATE * 0.57) - int(RATE * 0.2)))),
    "upgrade": (0.55, lambda: notes([392, 494, 587, 784], 0.08, 0.5, 0.2)),
    "denied": (0.45, lambda: notes([160, 130], 0.1, 0.16, 0.08, (1, 0.7, 0.5))),
    "horn": (0.8, lambda: brass(146.8, 1.3) + 0.7 * brass(220.2, 1.3)),
    "charge": (0.75, lambda: np.concatenate([brass(196, 0.45), brass(293.7, 0.8)])),
    "alert": (0.5, lambda: notes([622, 466], 0.16, 0.35, 0.12, (1, 0.6, 0.3))),
    "incoming": (0.5, lambda: sweep(1.2, 1500, 420, 1.4) * np.linspace(0.2, 1, int(RATE * 1.2)) ** 2),
    "victory": (0.75, lambda: notes([262, 330, 392, 523, 659], 0.16, 1.5, 0.5)),
    "defeat": (0.75, lambda: notes([220, 208, 165, 110], 0.28, 1.6, 0.6)),
    "click": (0.35, lambda: tone(700, 0.05, 0.012)),
    "ambience": (0.5, ambience),
    "boss_horn": (0.9, lambda: boss_horn(3.2)),
    "boss_step": (0.7, lambda: sweep(0.6, 75, 28, 0.4) * decay(0.6, 0.16) * 2 + low(noise(0.6), 260) * decay(0.6, 0.1) * 4),
    "boss_vent": (0.6, lambda: high(noise(1.6), 1800) * decay(1.6, 0.5, 0.05) + low(noise(1.6), 300) * decay(1.6, 0.3) * 2),
    "boss_down": (0.95, lambda: explosion(3.0, 0.9, 300) + sweep(3.0, 130, 26, 0.5) * decay(3.0, 0.9) * 0.6),
    "scattergun": (0.8, lambda: low(noise(0.32), 2400) * decay(0.32, 0.06) * 2.2 + sweep(0.32, 170, 40, 0.5) * decay(0.32, 0.09)),
    "autocannon": (0.6, lambda: low(noise(0.16), 1800) * decay(0.16, 0.03) * 2 + sweep(0.16, 190, 60, 0.5) * decay(0.16, 0.045)),
    "weapon_drop": (0.45, lambda: notes([523, 523, 784], 0.13, 0.35, 0.1, (1, 0.5, 0.25))),
    "weapon_pickup": (0.6, lambda: high(noise(0.3), 1200) * decay(0.3, 0.03) * 0.6 + np.pad(notes([330, 494], 0.08, 0.2, 0.07), (0, int(RATE * 0.3) - int(RATE * 0.28)))[:int(RATE * 0.3)]),
}


def main():
    OUT.mkdir(exist_ok=True)
    for name, (peak, make) in SOUNDS.items():
        x = make()
        x = x / np.max(np.abs(x)) * peak
        if name != "ambience":
            tail = min(200, len(x))
            x[-tail:] *= np.linspace(1, 0, tail)
        with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((x * 32767).astype("<i2").tobytes())
        print(name, f"{len(x) / RATE:.2f} s")


if __name__ == "__main__":
    main()
