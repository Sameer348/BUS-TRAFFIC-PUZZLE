#!/usr/bin/env python3
"""Synthesises every Bus Rush sound effect and the music loop from scratch (no samples).

Run:  python3 Tools/gen_audio.py
Writes WAV files to BusRush/Resources/Audio, then converts the music to AAC (.m4a) with afconvert.
Uses only the Python standard library, so the output is fully original.
"""
import math
import os
import random
import struct
import subprocess
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "BusRush", "Resources", "Audio")


def write(name, samples, rate=RATE):
    os.makedirs(OUT, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.89 / peak
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples))
    return path


def env(i, n, attack=0.01, release=0.3):
    t = i / n
    a = min(1.0, t / attack) if attack > 0 else 1.0
    r = min(1.0, (1 - t) / release) if release > 0 else 1.0
    return a * r


def tone(freq_fn, dur, wave_fn=math.sin, attack=0.01, release=0.4, vol=1.0):
    n = int(dur * RATE)
    out, phase = [], 0.0
    for i in range(n):
        f = freq_fn(i / RATE)
        phase += 2 * math.pi * f / RATE
        out.append(wave_fn(phase) * env(i, n, attack, release) * vol)
    return out


def tri(p):
    x = (p / (2 * math.pi)) % 1.0
    return 4 * abs(x - 0.5) - 1


def soft_square(p):
    return math.tanh(3 * math.sin(p))


def saw(p):
    x = (p / (2 * math.pi)) % 1.0
    return 2 * x - 1


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def offset(track, seconds):
    return [0.0] * int(seconds * RATE) + track


def noise(dur, vol=1.0, release=0.8, seed=1):
    rnd = random.Random(seed)
    n = int(dur * RATE)
    out, last = [], 0.0
    for i in range(n):
        last = 0.6 * last + 0.4 * rnd.uniform(-1, 1)  # gentle low-pass
        out.append(last * env(i, n, 0.005, release) * vol)
    return out


def note(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def sfx():
    write("tap", tone(lambda t: 1250 - 2000 * t, 0.045, release=0.7, vol=0.6))
    write("move", mix(tone(lambda t: 110 + 260 * t, 0.32, saw, attack=0.03, release=0.5, vol=0.35),
                      tone(lambda t: 55 + 130 * t, 0.32, tri, attack=0.03, release=0.5, vol=0.5),
                      noise(0.32, 0.25, seed=2)))
    write("bump", mix(tone(lambda t: 95 - 40 * t, 0.18, math.sin, attack=0.002, release=0.8),
                      noise(0.12, 0.5, seed=3)))
    write("board", tone(lambda t: 620 + 900 * t, 0.07, math.sin, attack=0.005, release=0.6, vol=0.7))
    horn = mix(tone(lambda t: 392, 0.16, soft_square, attack=0.01, release=0.3, vol=0.4),
               tone(lambda t: 494, 0.16, soft_square, attack=0.01, release=0.3, vol=0.35))
    horn2 = offset(mix(tone(lambda t: 392, 0.22, soft_square, attack=0.01, release=0.5, vol=0.4),
                       tone(lambda t: 494, 0.22, soft_square, attack=0.01, release=0.5, vol=0.35)), 0.2)
    write("depart", mix(horn, horn2, offset(noise(0.4, 0.2, release=0.9, seed=4), 0.3)))
    arp = [72, 76, 79, 84]
    win = mix(*[offset(tone(lambda t, f=note(m): f, 0.35, tri, attack=0.01, release=0.7, vol=0.6), i * 0.11)
                for i, m in enumerate(arp)],
              offset(tone(lambda t: note(88), 0.6, math.sin, attack=0.01, release=0.9, vol=0.35), 0.44),
              offset(tone(lambda t: note(91), 0.6, math.sin, attack=0.01, release=0.9, vol=0.25), 0.5))
    write("win", win)
    fail = mix(*[offset(tone(lambda t, f=note(m): f * (1 - 0.03 * t), 0.32, tri, attack=0.01, release=0.6, vol=0.6), i * 0.18)
                 for i, m in enumerate([67, 64, 60])],
               offset(tone(lambda t: 98 + 6 * math.sin(t * 30), 0.6, math.sin, release=0.8, vol=0.4), 0.54))
    write("fail", fail)
    write("booster", mix(*[offset(tone(lambda t, b=b: b + 2400 * t, 0.16, math.sin, release=0.7, vol=0.45), i * 0.06)
                           for i, b in enumerate([700, 900, 1100, 1300])]))
    write("coin", mix(tone(lambda t: 988, 0.09, math.sin, release=0.5, vol=0.6),
                      offset(tone(lambda t: 1319, 0.35, math.sin, release=0.9, vol=0.6), 0.08)))


def music():
    bpm = 108
    beat = 60.0 / bpm
    bars = 16
    total = int(bars * 4 * beat * RATE)
    track = [0.0] * total

    def add(samples, at, vol=1.0):
        start = int(at * RATE)
        for i, s in enumerate(samples):
            j = start + i
            if j >= total:
                j -= total  # wrap so the loop is seamless
            track[j] += s * vol

    # I - vi - IV - V  in C, played twice with a variation (vi - IV - I - V) in the middle.
    prog = [(60, [60, 64, 67]), (57, [57, 60, 64]), (53, [53, 57, 60]), (55, [55, 59, 62])]
    prog2 = [(57, [57, 60, 64]), (53, [53, 57, 60]), (60, [60, 64, 67]), (55, [55, 59, 62])]
    chords = prog + prog + prog2 + prog
    rnd = random.Random(7)
    scale = [0, 2, 4, 7, 9]  # pentatonic: always consonant
    for bar, (root, triad) in enumerate(chords):
        t0 = bar * 4 * beat
        # bass: root on 1 and 3, fifth on the "and" of 4
        for b, n in ((0, root - 24), (2, root - 24), (3.5, root - 17)):
            add(tone(lambda t, f=note(n): f, beat * 0.9, tri, attack=0.01, release=0.5), t0 + b * beat, 0.42)
        # chord stabs on the off-beats
        for b in (0.5, 1.5, 2.5, 3.5):
            for n in triad:
                add(tone(lambda t, f=note(n): f, beat * 0.35, soft_square, attack=0.01, release=0.6), t0 + b * beat, 0.05)
        # melody: two-bar phrases from the pentatonic scale, gentle sine with vibrato
        if bar % 8 not in (7,):
            steps = [0, 1, 1.5, 2, 3] if bar % 2 == 0 else [0, 0.5, 1, 2, 2.5, 3]
            for b in steps:
                deg = rnd.choice(scale)
                octave = 72 if rnd.random() < 0.7 else 84
                n = octave + deg
                d = beat * (0.45 if b % 1 else 0.8)
                add(tone(lambda t, f=note(n): f * (1 + 0.004 * math.sin(2 * math.pi * 5.5 * t)), d, math.sin,
                         attack=0.02, release=0.6), t0 + b * beat, 0.22)
        # light percussion: soft kick on 1 & 3, shaker on eighths
        for b in (0, 2):
            add(tone(lambda t: 120 * math.exp(-t * 18) + 45, 0.16, math.sin, attack=0.002, release=0.9), t0 + b * beat, 0.5)
        for k in range(8):
            add(noise(0.05, 1.0, release=0.9, seed=100 + bar * 8 + k), t0 + k * beat / 2, 0.06 if k % 2 else 0.035)
    path = write("music", track)
    m4a = path.replace(".wav", ".m4a")
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", path, m4a], check=True)
    os.remove(path)


if __name__ == "__main__":
    sfx()
    music()
    print("audio written to", os.path.abspath(OUT))
