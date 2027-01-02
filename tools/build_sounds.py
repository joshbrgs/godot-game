#!/usr/bin/env python3
"""Makes every sound and all music of the game from nothing but arithmetic. Needs numpy and ffmpeg.

    python3 tools/build_sounds.py            # all of them
    python3 tools/build_sounds.py blade day  # or just some

Effects have a few versions each, name_1.wav and so on, so that they don't sound like a machine.
What loops has its tail laid over its start, so that there is no seam. Let Godot import them afterwards.
"""
import os
import subprocess
import sys
import tempfile
import wave
import zlib

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "sounds")
rng = np.random.default_rng(1)


# --- Building blocks ---

def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return rng.uniform(-1, 1, int(seconds * RATE))


def band(signal, low, high):
    """Lets through what lies between two frequencies, with soft edges."""
    spectrum = np.fft.rfft(signal)
    f = np.fft.rfftfreq(len(signal), 1 / RATE)
    gain = 1 / np.sqrt(1 + (f / high) ** 6)
    if low > 0:
        gain = gain / np.sqrt(1 + (low / np.maximum(f, 1e-3)) ** 6)
    return np.fft.irfft(spectrum * gain, len(signal))


def decay(seconds, half, attack=0.002):
    """Rises at once and then halves every so often."""
    t = time(seconds)
    return np.minimum(t / attack, 1) * 0.5 ** (t / half) * np.clip((seconds - t) / 0.02, 0, 1)


def swell(seconds, rise, fall):
    t = time(seconds)
    return np.sin(np.pi / 2 * np.clip(t / rise, 0, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((seconds - t) / fall, 0, 1)) ** 2


def tone(frequency, seconds):
    """The frequency may be an array that changes over time."""
    f = np.broadcast_to(frequency, int(seconds * RATE))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def glide(start, end, seconds, half):
    return end + (start - end) * 0.5 ** (time(seconds) / half)


def mix(length, *parts):
    """Each part is (when, signal)."""
    out = np.zeros(int(length * RATE))
    for when, signal in parts:
        i = int(when * RATE)
        n = min(len(signal), len(out) - i)
        if n > 0:
            out[i:i + n] += signal[:n]
    return out


def ring(partials, seconds, half):
    """Metal: partials that don't fit together, the higher ones fading sooner."""
    out = 0
    for f in partials:
        out = out + tone(f, seconds) * decay(seconds, half * (partials[0] / f) ** 0.6, 0.001) * rng.uniform(0.4, 1)
    return out / len(partials)


def some(low, high):
    return rng.uniform(low, high)


# --- Effects ---

def blade():
    base = some(1500, 2300)
    clash = ring([base * k for k in (1, 1.47, 2.09, 2.56, 3.42, 4.1)], 0.5, 0.05)
    return clash + 0.5 * band(noise(0.5), 2500, 9000) * decay(0.5, 0.012) + 0.4 * tone(some(160, 220), 0.5) * decay(0.5, 0.02)


def club():
    return tone(glide(some(130, 170), 55, 0.45, 0.03), 0.45) * decay(0.45, 0.06) + 1.1 * band(noise(0.45), 200, 2200) * decay(0.45, 0.025)


def swing():
    """A blade through the air."""
    seconds = 0.26
    air = band(noise(seconds), 500, 2600) * swell(seconds, 0.09, 0.15)
    return air + 0.4 * band(noise(seconds), 2600, 7000) * swell(seconds, 0.11, 0.1)


def parry():
    """Steel stopped by steel, brighter and longer than a hit."""
    base = some(2300, 2900)
    return ring([base * k for k in (1, 1.34, 1.93, 2.71, 3.3)], 0.9, 0.13) + 0.6 * band(noise(0.9), 3000, 11000) * decay(0.9, 0.01)


def block():
    """Into a shield."""
    wood = tone(glide(some(210, 260), 110, 0.35, 0.02), 0.35) * decay(0.35, 0.035)
    return wood + 0.8 * band(noise(0.35), 300, 1800) * decay(0.35, 0.018) + 0.15 * ring([1700, 2500, 3900], 0.35, 0.03)


def hurt():
    """Something heavy into mail and what is under it."""
    thud = tone(glide(some(105, 130), 48, 0.4, 0.03), 0.4) * decay(0.4, 0.07)
    return thud + 0.5 * band(noise(0.4), 250, 1500) * decay(0.4, 0.03) + 0.2 * band(noise(0.4), 3000, 7000) * decay(0.4, 0.015)


def bite():
    snap = band(noise(0.3), 700, 3500) * decay(0.3, 0.015)
    return snap + 0.5 * growl_voice(0.3, some(95, 130)) * decay(0.3, 0.07)


def bow():
    string = tone(glide(some(230, 300), some(140, 170), 0.35, 0.03), 0.35) * decay(0.35, 0.035)
    return string + 0.55 * band(noise(0.35), 1800, 6000) * swell(0.35, 0.05, 0.28) * 0.6


def crossbow():
    """A knock of wood and a short, hard twang."""
    knock = tone(glide(some(150, 180), 70, 0.3, 0.02), 0.3) * decay(0.3, 0.03) + 0.5 * band(noise(0.3), 300, 1800) * decay(0.3, 0.012)
    return 1.1 * knock + 0.6 * tone(glide(some(420, 480), 260, 0.3, 0.02), 0.3) * decay(0.3, 0.025)


def arrow_hit():
    return tone(glide(some(320, 420), 140, 0.2, 0.012), 0.2) * decay(0.2, 0.02) + 0.6 * band(noise(0.2), 500, 3000) * decay(0.2, 0.01)


def spell():
    seconds = 0.8
    crackle = noise(seconds) * (rng.random(int(seconds * RATE)) < 0.02) * 6
    hum = np.sign(tone(glide(some(500, 700), 90, seconds, 0.1), seconds)) * 0.3
    return (band(crackle, 1200, 9000) + band(hum, 80, 2500) + 0.5 * band(noise(seconds), 400, 5000)) * decay(seconds, 0.12)


def hex():
    """Whispers that draw in, and something cold that rings on."""
    seconds = 1.5
    breath = band(noise(seconds), 900, 5200) * swell(seconds, 0.45, 0.25) * (0.6 + 0.4 * np.sign(tone(some(9, 12), seconds)))
    low = tone(glide(some(150, 170), 62, seconds, 0.5), seconds) * swell(seconds, 0.4, 0.4)
    ring = sum(tone(some(620, 640) * k, seconds) / (i + 1) for i, k in enumerate((1.0, 1.06, 2.71))) * swell(seconds, 0.5, 0.35)
    return 0.8 * breath + 0.6 * low + 0.22 * ring


def catapult():
    creak = np.sign(tone(glide(some(60, 75), 130, 0.3, 0.2), 0.3)) * swell(0.3, 0.2, 0.08)
    arm = club()
    whoosh = band(noise(0.7), 250, 1500) * swell(0.7, 0.12, 0.5)
    return mix(1.2, (0, 0.2 * band(creak, 200, 1800)), (0.28, arm), (0.3, 0.6 * whoosh))


def door():
    """A heavy one on old hinges, and the latch."""
    creak = np.sign(tone(glide(some(95, 115), some(150, 180), 0.5, 0.3), 0.5)) * swell(0.5, 0.15, 0.25) * wander(0.5, 60)
    thud = tone(glide(85, 45, 0.5, 0.06), 0.5) * decay(0.5, 0.1) + band(noise(0.5), 80, 900) * decay(0.5, 0.05)
    latch = band(noise(0.1), 1500, 5000) * decay(0.1, 0.01)
    return mix(1.2, (0, 0.3 * latch), (0.05, 0.22 * band(creak, 250, 2200)), (0.55, thud), (0.62, 0.35 * latch))


def crash():
    out = [(0, tone(glide(90, 38, 1.2, 0.08), 1.2) * decay(1.2, 0.16)), (0, band(noise(1.2), 60, 1800) * decay(1.2, 0.09))]
    out += [(some(0.05, 0.7), some(0.1, 0.4) * stone()) for _ in range(9)]
    return mix(1.4, *out)


def blast():
    """Black powder: a crack, a boom that shakes the ground, and what comes down afterwards."""
    crack = band(noise(2.2), 400, 7000) * decay(2.2, 0.035)
    boom = tone(glide(120, 28, 2.2, 0.12), 2.2) * decay(2.2, 0.4) * 1.5 + band(noise(2.2), 30, 500) * decay(2.2, 0.35) * 1.6
    return mix(2.4, (0, crack), (0, boom), *[(some(0.35, 1.8), some(0.05, 0.25) * stone()) for _ in range(14)])


def fuse():
    seconds = 6.0
    return band(noise(seconds), 3000, 9500) * swell(seconds, 0.05, 0.3) * wander(seconds, 25)


def stone():
    return band(noise(0.15), some(500, 1100), some(1800, 3500)) * decay(0.15, some(0.008, 0.02))


def pour():
    """Boiling oil: a splash that goes on hissing."""
    seconds = 1.5
    hiss = band(noise(seconds), 2500, 9000) * decay(seconds, 0.3, 0.05)
    splash = band(noise(seconds), 200, 1600) * swell(seconds, 0.08, 1.2) * wander(seconds, 40)
    bubbles = [(some(0, 0.7), some(0.1, 0.35) * tone(glide(some(250, 500), some(500, 900), 0.08, 0.03), 0.08) * swell(0.08, 0.01, 0.04)) for _ in range(16)]
    return 0.5 * hiss + splash + mix(seconds, *bubbles)


def splash():
    """Somebody comes up out of thick water."""
    seconds = 1.3
    surge = band(noise(seconds), 90, 1300) * swell(seconds, 0.05, 0.5) * 1.6
    spray = band(noise(seconds), 1500, 7000) * swell(seconds, 0.1, 0.45) * 0.5
    drops = [(some(0.3, 1.1), some(0.1, 0.3) * tone(glide(some(300, 600), some(600, 1100), 0.06, 0.02), 0.06) * swell(0.06, 0.008, 0.03)) for _ in range(14)]
    return surge + spray + mix(seconds, *drops)


def collapse():
    seconds = 2.8
    t = time(seconds)
    rumble = band(noise(seconds), 30, 260) * swell(seconds, 0.12, 2.2) * 2.6
    dust = band(noise(seconds), 300, 2600) * swell(seconds, 0.2, 2.4) * 0.35
    out = [(0, rumble + dust)]
    out += [(some(0, 1) ** 1.6 * 2.2, some(0.2, 0.9) * (stone() if rng.random() < 0.6 else club())) for _ in range(34)]
    return mix(seconds, *out)


def fall():
    """Somebody in armour drops to the ground."""
    parts = [(0.06, 0.9 * club()[: int(0.4 * RATE)])]
    for _ in range(4):
        base = some(1700, 3600)
        parts.append((some(0.02, 0.3), 0.3 * ring([base, base * 1.6, base * 2.3], 0.2, 0.025)))
    return mix(0.7, *parts)


def hammer():
    base = some(700, 950)
    return (tone(glide(base, base * 0.6, 0.18, 0.01), 0.18) * decay(0.18, 0.018)
            + 0.7 * band(noise(0.18), 900, 4500) * decay(0.18, 0.006))


def chop():
    return (tone(glide(some(260, 340), 110, 0.25, 0.015), 0.25) * decay(0.25, 0.03)
            + 0.9 * band(noise(0.25), 400, 2600) * decay(0.25, 0.014))


def timber():
    """Wood that cracks, slowly and then all at once."""
    seconds = 1.8
    out = [(some(0, 1) ** 0.6 * 1.3, some(0.15, 0.5) * chop()) for _ in range(12)]
    t = time(seconds)
    creak = band(tone(150 + 60 * t + 25 * np.sin(2 * np.pi * 9 * t), seconds) * (0.5 + band(noise(seconds), 0, 40) * 9), 120, 1400) * swell(seconds, 0.5, 0.6)
    return mix(seconds, (0, creak * 0.5), *out)


def thud():
    seconds = 1.1
    out = [(0, tone(glide(75, 34, seconds, 0.07), seconds) * decay(seconds, 0.13)), (0, band(noise(seconds), 50, 700) * decay(seconds, 0.1))]
    out += [(some(0, 0.35), some(0.1, 0.3) * chop()) for _ in range(5)]
    return mix(seconds, *out, (0, band(noise(seconds), 1500, 5000) * swell(seconds, 0.05, 0.8) * 0.25))


def pick():
    base = some(2300, 2900)
    return 0.8 * ring([base, base * 1.52, base * 2.31], 0.3, 0.035) + 0.8 * stone_at(0.3)


def stone_at(seconds):
    return band(noise(seconds), 900, 3800) * decay(seconds, 0.012)


def shield_wall():
    """Shields knocked together, one after the other."""
    parts = []
    for i in range(7):
        seconds = 0.35
        wood = tone(glide(some(210, 290), some(120, 150), seconds, 0.02), seconds) * decay(seconds, 0.03)
        rim = ring([some(700, 900), some(1500, 1900), some(2600, 3100)], seconds, 0.03)
        parts.append((some(0, 0.4), some(0.6, 1) * (wood + 0.35 * rim + 0.6 * band(noise(seconds), 300, 2500) * decay(seconds, 0.012))))
    return room(mix(0.9, *parts), 0.2, 0.5)


def volley():
    """Many bows at nearly the same time, and the arrows leaving."""
    rush = band(noise(0.9), 1200, 7000) * swell(0.9, 0.12, 0.7) * 0.5
    return mix(1.0, (0.05, rush), *[(some(0, 0.16), bow() * some(0.5, 1)) for _ in range(9)])


def charge():
    """A short call, and hooves."""
    hooves = []
    for i in range(16):
        thump = tone(glide(some(120, 160), 60, 0.2, 0.02), 0.2) * decay(0.2, 0.03) + 0.7 * band(noise(0.2), 200, 1800) * decay(0.2, 0.015)
        hooves.append((0.35 + 0.085 * i + some(-0.015, 0.015), 0.6 * thump * some(0.6, 1)))
    return mix(2.0, (0, 0.6 * horn(((0, 220.0, 0.22), (0.2, 293.7, 0.6)), 1.4)), *hooves)


def horn(notes=((0, 146.8, 0.55), (0.5, 220.0, 1.3)), length=2.0):
    parts = []
    for when, f, seconds in notes:
        t = time(seconds)
        vibrato = 1 + 0.004 * np.sin(2 * np.pi * 5 * t) * np.clip(t / 0.4, 0, 1)
        bright = np.clip(t / 0.12, 0, 1)
        note = sum(tone(f * k * vibrato, seconds) * bright ** (k * 0.4) / k ** 1.15 for k in range(1, 12))
        parts.append((when, note * swell(seconds, 0.07, 0.25)))
    return room(mix(length, *parts), 0.25, 0.9)


def growl_voice(seconds, pitch):
    t = time(seconds)
    rough = 1 + 0.6 * band(noise(seconds), 0, 30) * 12
    source = np.sign(tone(pitch * (1 + 0.06 * np.sin(2 * np.pi * 7 * t)), seconds)) * np.clip(rough, 0, 2)
    return band(source, 120, 420) + 0.5 * band(source, 700, 1100)


def growl():
    return growl_voice(0.9, some(70, 95)) * swell(0.9, 0.12, 0.55)


def roar():
    """Something as large as a hall, and not pleased."""
    seconds = 2.6
    t = time(seconds)
    pitch = np.interp(t, [0, 0.35, 1.4, 2.6], [70, 118, 92, 48])
    voice = growl_voice(seconds, pitch) + 0.7 * band(noise(seconds), 200, 1400) * (1 + 0.5 * np.sin(2 * np.pi * 23 * t))
    return room((voice + 0.8 * tone(pitch / 2, seconds)) * swell(seconds, 0.3, 1.2), 0.5, 2.2)


def breath():
    return band(noise(0.7), 90, 1100) * swell(0.7, 0.12, 0.4) + 0.4 * band(noise(0.7), 1500, 5000) * swell(0.7, 0.1, 0.25)


def howl():
    seconds = 3.0
    t = time(seconds)
    top = some(480, 560)
    pitch = np.interp(t, [0, 0.5, 1.7, 3.0], [top * 0.55, top, top * 0.97, top * 0.6]) * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t))
    voice = tone(pitch, seconds) + 0.35 * tone(pitch * 2, seconds) + 0.12 * tone(pitch * 3, seconds)
    return room((voice + 0.05 * band(noise(seconds), 400, 1500)) * swell(seconds, 0.35, 1.3), 0.55, 1.8)


def shriek():
    """Something in the woods that isn't an owl."""
    seconds = 1.7
    t = time(seconds)
    top = some(1150, 1500)
    pitch = np.interp(t, [0, 0.12, 0.6, 1.7], [top * 0.6, top, top * 1.08, top * 0.45]) * (1 + 0.05 * band(noise(seconds), 0, 40) * 9)
    voice = sum(tone(pitch * k, seconds) / k for k in (1, 2, 3)) + 1.1 * band(noise(seconds), 1400, 4200)
    return room(band(voice, 700, 4200) * swell(seconds, 0.07, 1.1), 1.1, 2.4)


def whisper():
    """Somebody right behind one, who isn't there."""
    parts = []
    at = 0.0
    for _ in range(rng.integers(5, 8)):
        long = some(0.09, 0.24)
        low = some(900, 2200)
        parts.append((at, some(0.5, 1.0) * band(noise(long), low, low * some(1.5, 2.6)) * swell(long, 0.03, 0.06)))
        at += long * some(0.8, 1.5)
    return room(mix(at + 0.3, *parts), 0.9, 1.6)


def creak():
    """An old door, or a branch with a weight on it."""
    seconds = some(1.1, 1.7)
    t = time(seconds)
    rate = np.interp(t, [0, seconds * 0.6, seconds], [some(18, 30), some(45, 70), some(14, 22)])
    clicks = np.diff(np.floor(np.cumsum(rate) / RATE), prepend=0)
    body = np.convolve(clicks, decay(0.05, 0.007) * band(noise(0.05), 300, 1500), mode="same")
    return room(body * swell(seconds, 0.2, 0.4), 0.6, 1.4)


def raven():
    parts = []
    for i in range(rng.integers(2, 4)):
        long = some(0.2, 0.3)
        t = time(long)
        source = np.sign(tone(some(260, 320) * (1 - 0.25 * t / long), long)) * (0.7 + 0.5 * np.sign(tone(62, long)))
        parts.append((i * some(0.36, 0.46), (band(source, 800, 2300) + 0.25 * band(noise(long), 1000, 3000)) * swell(long, 0.02, 0.1)))
    return room(mix(1.5, *parts), 0.7, 1.8)


def neigh():
    """A horse in pain: high, shaking, and falling."""
    seconds = 1.3
    t = time(seconds)
    top = some(900, 1080)
    pitch = np.interp(t, [0, 0.15, 0.5, 1.3], [top * 0.7, top, top * 0.85, top * 0.4]) * (1 + 0.07 * np.sin(2 * np.pi * 12 * t))
    voice = sum(tone(pitch * k, seconds) / k for k in (1, 2, 3, 4)) + 0.7 * band(noise(seconds), 900, 3500)
    return band(voice, 600, 3800) * (0.65 + 0.35 * np.sin(2 * np.pi * 12 * t)) * swell(seconds, 0.05, 0.7)


def bell():
    f = 392
    return room(sum(tone(f * k, 2.4) * decay(2.4, h) * a for k, h, a in
                    ((0.5, 0.7, 0.5), (1, 0.5, 1), (1.19, 0.35, 0.5), (1.5, 0.25, 0.35), (2, 0.2, 0.5), (2.74, 0.1, 0.25))), 0.3, 1.4)


def click():
    return (tone(some(850, 900), 0.07) * decay(0.07, 0.007) + 0.4 * band(noise(0.07), 1500, 5000) * decay(0.07, 0.003))


def select():
    return mix(0.25, (0, pluck(some(292, 295), 0.25) * 0.8))


def order():
    return mix(0.3, (0, 0.7 * club()[: int(0.2 * RATE)]), (0.05, 0.5 * hammer()))


def place():
    return mix(0.6, (0, club()), (0.09, 0.6 * chop()), (0.2, 0.4 * hammer()))


def notice():
    return mix(0.6, (0, pluck(440, 0.6)), (0.09, pluck(587.3, 0.5)))


def finished():
    return room(mix(1.6, *[(i * 0.11, pluck(f, 1.2)) for i, f in enumerate((293.7, 440, 587.3))]), 0.25, 0.9)


def coins():
    parts = []
    for i in range(5):
        base = some(3200, 5200)
        parts.append((i * 0.05 + some(0, 0.03), ring([base, base * 1.34, base * 1.9], 0.25, 0.03)))
    return mix(0.6, *parts)


def victory():
    chord = [(0, 293.7), (0, 440), (0.45, 440), (0.9, 587.3), (0.9, 698.5), (0.9, 293.7), (0.9, 146.8)]
    parts = [(w, horn(((0, f, 0.4 if w < 0.9 else 2.6),), 3.2)) for w, f in chord]
    return mix(5, *parts, (0.9, 2.0 * drum(1.4)), (0, 1.4 * drum(1.0)))


def defeat():
    parts = [(w, horn(((0, f, 1.0 if w < 2 else 2.6),), 3.4)) for w, f in
             ((0, 220), (0, 146.8), (1, 196), (1, 130.8), (2, 174.6), (2, 146.8), (2, 110))]
    return mix(6, *parts, *[(w, 1.6 * drum(1.4)) for w in (0, 1, 2)])


# --- Instruments ---

def note(name):
    """'D4' or 'Bb3' to a frequency."""
    step = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[name[0]] + name.count("#") - name.count("b")
    return 440 * 2 ** ((step - 9 + (int(name[-1]) - 4) * 12) / 12)


def pluck(f, seconds, soft=0.55):
    """A string: a burst of noise that goes round and round and loses its edge (Karplus and Strong)."""
    period = max(int(RATE / f - 0.5), 2)
    # Only whole periods work, so make it a little too high and stretch it to the right pitch.
    stretch = RATE / f / (period + 0.5)
    wanted = int(seconds * RATE)
    n = int(wanted / stretch) + 2
    burst = band(np.tile(rng.uniform(-1, 1, period), 3), 0, 1200 + 5000 * (1 - soft))[period:2 * period]
    out = np.empty(n + period + 1)
    out[0] = 0
    out[1:period + 1] = burst
    at = period + 1
    keep = 0.5 ** (1 / (f * 1.3))
    while at < len(out):
        m = min(period, len(out) - at)
        out[at:at + m] = keep * 0.5 * (out[at - period:at - period + m] + out[at - period - 1:at - period - 1 + m])
        at += m
    out = np.interp(np.arange(wanted) / stretch, np.arange(n), out[1:n + 1])
    return out / np.abs(burst).max() * np.clip((seconds - time(seconds)[:wanted]) / 0.05, 0, 1)


def strings(f, seconds, rise=0.5, fall=0.8, bright=5):
    seconds += fall
    out = 0
    for detune in (-0.0035, 0.0005, 0.004):
        phase = some(0, 1)
        out = out + sum(np.sin(2 * np.pi * (f * (1 + detune) * k * time(seconds) + phase * k)) / k ** 1.3 for k in range(1, bright + 1))
    return out / 3 * swell(seconds, rise, fall)


def choir(f, seconds, rise=0.9, fall=1.2):
    seconds += fall
    t = time(seconds)
    out = 0
    for voice in range(4):
        wobble = 1 + 0.004 * np.sin(2 * np.pi * some(4.2, 5.6) * t + some(0, 6)) + some(-0.003, 0.003)
        for k in range(1, 9):
            # Louder where a mouth saying "ah" would be.
            loud = np.exp(-((f * k - 650) / 260) ** 2) + 0.6 * np.exp(-((f * k - 1080) / 200) ** 2) + 0.25 / k
            out = out + loud * tone(f * k * wobble, seconds)
    return out / 5 * swell(seconds, rise, fall)


def flute(f, seconds):
    seconds += 0.12
    t = time(seconds)
    vibrato = 1 + 0.006 * np.sin(2 * np.pi * 4.8 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    breath = band(noise(seconds), f * 0.9, f * 2.5) * 0.25
    return (tone(f * vibrato, seconds) + 0.3 * tone(2 * f * vibrato, seconds) + 0.08 * tone(3 * f * vibrato, seconds) + breath) \
        * swell(seconds, 0.07, 0.14)


def low_horn(f, seconds):
    seconds += 0.2
    t = time(seconds)
    bright = np.clip(t / 0.15, 0, 1)
    return sum(tone(f * k, seconds) * bright ** (k * 0.5) / k ** 1.2 for k in range(1, 9)) * swell(seconds, 0.06, 0.25)


def drum(seconds=0.9, high=95, low=48):
    return tone(glide(high, low, seconds, 0.04), seconds) * decay(seconds, 0.16) + 0.25 * band(noise(seconds), 80, 900) * decay(seconds, 0.02)


def rattle():
    return band(noise(0.12), 3000, 9000) * decay(0.12, 0.018)


def room(signal, amount, seconds):
    """Reverb, in one channel."""
    tail = band(noise(seconds), 150, 4500) * 0.5 ** (time(seconds) / (seconds / 7))
    tail /= np.sqrt((tail ** 2).sum())
    n = len(signal) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(signal, n) * np.fft.rfft(tail, n), n)
    return np.pad(signal, (0, len(tail))) + amount * wet


# --- Music ---

class Score:
    """Collects notes, each somewhere between left and right, and turns them into a loop."""

    def __init__(self, tempo, beats):
        self.beat = 60 / tempo
        self.length = int(beats * self.beat * RATE)
        self.out = np.zeros((2, self.length + 8 * RATE))

    def add(self, beat, sound, volume, side=0.0):
        at = int(beat * self.beat * RATE)
        n = min(len(sound), self.out.shape[1] - at)
        for channel, share in enumerate((1 - side, 1 + side)):
            self.out[channel, at:at + n] += sound[:n] * volume * share * 0.7

    def line(self, start, text, voice, volume, side=0.0, up=0):
        """Notes as "D4:1 F4:0.5 -:2", where the number is beats and - is silence."""
        beat = start
        for part in text.split():
            name, length = part.split(":")
            length = float(length)
            if name != "-":
                self.add(beat, voice(note(name) * 2 ** up, length * self.beat), volume, side)
            beat += length
        return beat

    def finish(self, wet, seconds):
        out = [room(channel, wet, seconds) for channel in self.out]
        n = min(len(o) for o in out)
        loop = np.zeros((2, self.length))
        for c in range(2):
            for at in range(0, n, self.length):
                piece = out[c][at:min(at + self.length, n)]
                loop[c, :len(piece)] += piece
        return loop


CHORDS = {
    "Dm": ("D2", "A2", "D3", "F3", "A3", "D4"), "C": ("C2", "G2", "C3", "E3", "G3", "C4"),
    "G": ("G1", "D2", "G2", "B2", "D3", "G3"), "F": ("F1", "C2", "F2", "A2", "C3", "F3"),
    "Am": ("A1", "E2", "A2", "C3", "E3", "A3"), "Bb": ("Bb1", "F2", "Bb2", "D3", "F3", "Bb3"),
    "Gm": ("G1", "D2", "G2", "Bb2", "D3", "G3"), "A": ("A1", "E2", "A2", "C#3", "E3", "A3"),
}
THEME = "A4:1.5 G4:0.5 F4:1 E4:1 D4:3 A3:1 C4:1.5 D4:0.5 E4:1 G4:1 E4:3 D4:1 " \
        "F4:1.5 G4:0.5 A4:1 C5:1 A4:2 G4:1 F4:1 E4:1.5 D4:0.5 C4:1 E4:1 D4:4"
ANSWER = "D5:2 C5:1 A4:1 G4:1.5 A4:0.5 F4:2 E4:1 F4:1 G4:1 A4:1 C5:2 A4:2 " \
         "Bb4:1.5 A4:0.5 G4:1 F4:1 A4:2 F4:1 D4:1 E4:1.5 F4:0.5 E4:1 C4:1 D4:4"


def arpeggio(score, bar, chord, volume, pattern=(0, 2, 3, 4, 5, 4, 3, 2), spread=0.35):
    for i, k in enumerate(pattern):
        if k is not None:
            f = note(CHORDS[chord][k]) * (2 if k else 1)
            score.add(bar * 4 + i * 4 / len(pattern) + some(0, 0.02), pluck(f, 2.6), volume * some(0.8, 1), spread * (-1 if i % 2 else 1))


def day():
    score = Score(74, 128)
    first = ["Dm", "Dm", "C", "Am", "F", "F", "C", "Dm"]
    second = ["Bb", "F", "C", "F", "Gm", "Dm", "Am", "Dm"]
    for bar, chord in enumerate(first + first + second + second):
        arpeggio(score, bar, chord, 0.3)
        for k, side in ((2, -0.4), (4, 0.4)):
            score.add(bar * 4, strings(note(CHORDS[chord][k]), 4 * score.beat), 0.09, side)
    score.line(32, THEME, flute, 0.17, 0.15)
    score.line(64, ANSWER, flute, 0.15, 0.15)
    score.line(96, ANSWER, strings_solo, 0.11, -0.2, -1)
    return score.finish(0.45, 2.6)


def strings_solo(f, seconds):
    return strings(f, seconds, 0.12, 0.25, 8)


def night():
    score = Score(52, 80)
    for bar, chord in enumerate(["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "Dm", "Dm", "F", "C", "Bb", "Bb", "Gm", "A", "Dm", "Dm"]):
        score.add(bar * 5, strings(note(CHORDS[chord][0]) * 2, 5 * score.beat, 1.5, 2), 0.16)
        for k, side in ((3, -0.5), (4, 0.5)):
            score.add(bar * 5, choir(note(CHORDS[chord][k]), 5 * score.beat, 2, 2.4), 0.05, side)
        for beat, k in ((1, 5), (2.5, 3), (3, 4)):
            if rng.random() < 0.75:
                score.add(bar * 5 + beat, pluck(note(CHORDS[chord][k]) * 2, 3.5, 0.8), 0.22, some(-0.5, 0.5))
    score.line(40, "A4:3 G4:2 E4:5 F4:3 D4:2 D4:5 Bb3:3 D4:2 E4:3 C#4:2 D4:10", flute, 0.09, 0.2)
    return score.finish(0.8, 4.0)


def battle():
    score = Score(118, 96)
    chords = ["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Bb", "A"] * 3
    for bar, chord in enumerate(chords):
        root = note(CHORDS[chord][0]) * 2
        for i, (k, loud) in enumerate(((1, 1), (1, 0.6), (1.5, 0.7), (1, 0.6), (2, 0.9), (1, 0.6), (1.5, 0.7), (1, 0.6))):
            score.add(bar * 4 + i * 0.5, strings(root * k, 0.12, 0.02, 0.16, 10), 0.2 * loud, -0.15)
        for beat in (0, 1.5, 2, 3) if bar % 2 == 0 else (0, 1.5, 2, 3, 3.5):
            score.add(bar * 4 + beat, drum(), 0.62 if beat in (0, 2) else 0.38, 0.1)
        for beat in np.arange(0, 4, 0.5):
            score.add(bar * 4 + beat, rattle(), 0.07 if beat % 1 else 0.04, 0.4)
        if bar >= 8:
            for k in (3, 5):
                score.add(bar * 4, choir(note(CHORDS[chord][k]) * 2, 4 * score.beat, 0.15, 0.4), 0.06, 0.3 if k == 3 else -0.3)
    call = "D3:3 F3:1 A3:3 G3:1 F3:2 D3:2 E3:4"
    end = "D3:3 F3:1 A3:3 C4:1 Bb3:2 G3:2 A3:4"
    for start, text in ((32, call), (48, end), (64, call), (80, end)):
        score.line(start, text, low_horn, 0.13, 0.1)
        if start >= 64:
            score.line(start, text, strings_solo, 0.1, -0.3, 1)
    return score.finish(0.3, 1.8)


def menu():
    score = Score(63, 96)
    first = ["Dm", "Dm", "C", "Am", "F", "F", "C", "Dm"]
    second = ["Bb", "F", "C", "F", "Gm", "Dm", "Am", "Dm"]
    for bar, chord in enumerate(first + second + first):
        score.add(bar * 4, strings(note(CHORDS[chord][0]) * 2, 4 * score.beat, 0.8, 1.2), 0.17)
        for k, side in ((3, -0.4), (4, 0.4), (5, 0)):
            score.add(bar * 4, choir(note(CHORDS[chord][k]), 4 * score.beat), 0.05 if bar >= 8 else 0.03, side)
        arpeggio(score, bar, chord, 0.2, (0, None, 2, 3, 5, None, 4, 3))
        if bar >= 8 and bar % 2 == 0:
            score.add(bar * 4, drum(1.4, 80, 42), 0.45)
    score.line(0, THEME, low_horn, 0.1)
    score.line(32, ANSWER, strings_solo, 0.13, 0.1)
    score.line(32, ANSWER, low_horn, 0.07, -0.1, -1)
    score.line(64, THEME, flute, 0.14, 0.15)
    score.line(64, THEME, low_horn, 0.06, -0.1, -1)
    return score.finish(0.6, 3.4)


# --- Surroundings ---

def loop(seconds, *layers):
    """Two channels of (seconds + 2), faded over themselves into a loop."""
    fade = 2 * RATE
    out = np.array([sum(layer() for layer in layers) for _ in range(2)])
    n = int(seconds * RATE)
    ramp = np.sin(np.linspace(0, np.pi / 2, fade))
    start = out[:, :fade] * ramp + out[:, n:n + fade] * ramp[::-1]
    return np.concatenate([start, out[:, fade:n]], axis=1)


def wander(seconds, points):
    """Goes up and down between 0 and 1."""
    return np.interp(time(seconds), np.linspace(0, seconds, points), rng.random(points))


def wind(seconds, volume, high):
    return lambda: volume * band(noise(seconds), 90, high) * (0.3 + 0.9 * wander(seconds, 12)) \
        + volume * 0.4 * band(noise(seconds), 350, 800) * wander(seconds, 9) ** 2


def bird():
    kind = rng.integers(3)
    f = some(2300, 4300)
    parts = []
    for i in range(rng.integers(2, 7)):
        seconds = some(0.05, 0.14)
        bend = np.linspace(1, some(0.75, 1.3), int(seconds * RATE))
        if kind == 1:
            bend = 1 + 0.12 * np.sin(2 * np.pi * 28 * time(seconds))
        parts.append((i * some(0.11, 0.17), tone(f * bend, seconds) * swell(seconds, 0.015, 0.03)))
    return room(mix(1.2, *parts), 0.35, 0.8)


def birds_layer(seconds, count):
    return lambda: mix(seconds, *[(some(2, seconds - 4), some(0.02, 0.09) * bird()) for _ in range(count)])


def cricket_layer(seconds):
    def make():
        out = np.zeros(int(seconds * RATE))
        t = time(seconds)
        for _ in range(3):
            f = some(3900, 4700)
            pulses = np.clip(np.sin(2 * np.pi * some(24, 30) * t), 0, 1) * (np.sin(2 * np.pi * some(0.9, 1.4) * t + some(0, 6)) > 0.1)
            out += some(0.01, 0.025) * tone(f, seconds) * band(pulses, 0, 200) * wander(seconds, 8)
        owls = [(some(3, seconds - 5), 0.05 * room(mix(1.4, *[(w, tone(some(370, 380), l) * swell(l, 0.05, 0.1)) for w, l in ((0, 0.25), (0.45, 0.15), (0.65, 0.5))]), 0.8, 1.6)) for _ in range(2)]
        return out + mix(seconds, *owls)
    return make


def day_air():
    return loop(32, wind(34, 0.5, 420), birds_layer(34, 15))


def night_air():
    return loop(32, wind(34, 0.6, 300), cricket_layer(34))


def dread_air():
    """Where the vampires live: a deep hum that never quite agrees with itself, wind, and a bell nobody rings."""
    def hum():
        out = 0
        for f in (49.0, 51.9, 73.4, 98.5):
            out = out + tone(f * (1 + 0.004 * np.sin(2 * np.pi * some(0.05, 0.12) * time(34) + some(0, 6))), 34) * (0.35 + 0.65 * wander(34, 9))
        return 0.5 * out
    def toll():
        return mix(34, *[(at, 0.35 * room(ring([130.8, 311, 392, 622], 3.5, 1.3), 1.2, 2.5)) for at in (some(4, 9), some(18, 26))])
    def moan():
        f = 330 * 2 ** (np.interp(time(34), np.linspace(0, 34, 18), rng.uniform(-3, 3, 18)) / 12)
        return 0.07 * (tone(f, 34) + 0.5 * tone(f * 1.5, 34)) * wander(34, 12) ** 2
    return loop(32, hum, wind(34, 0.8, 260), toll, moan)


def water():
    def bubbles():
        parts = []
        for _ in range(420):
            f = some(350, 1300)
            seconds = some(0.03, 0.09)
            parts.append((some(0, 15.8), some(0.02, 0.12) * tone(np.linspace(f, f * some(1.1, 1.6), int(seconds * RATE)), seconds) * swell(seconds, 0.008, 0.02)))
        return mix(16, *parts)
    return loop(14, lambda: 0.5 * band(noise(16), 250, 1700) * (0.6 + 0.4 * wander(16, 30)), bubbles)


def fire():
    """A low roar, and crackling."""
    def crackle():
        parts = []
        for _ in range(230):
            seconds = some(0.004, 0.03)
            parts.append((some(0, 13.8), some(0.08, 0.7) ** 2 * band(noise(seconds + 0.02), some(900, 2500), some(4000, 9000)) * decay(seconds + 0.02, seconds / 3, 0.001)))
        return mix(14, *parts)
    return loop(12, lambda: 0.35 * band(noise(14), 60, 420) * (0.5 + 0.5 * wander(14, 40)), crackle)


# --- Files ---

EFFECTS = {
    # Versions, and how loud the loudest moment is.
    blade: (4, 0.6), swing: (3, 0.5), parry: (2, 0.65), block: (3, 0.65), hurt: (3, 0.75), club: (3, 0.8), bite: (3, 0.6), bow: (3, 0.45), crossbow: (3, 0.5), arrow_hit: (3, 0.5), spell: (3, 0.6), hex: (2, 0.6),
    catapult: (2, 0.8), crash: (3, 0.95), collapse: (2, 0.95), blast: (2, 0.95), fuse: (1, 0.4), pour: (2, 0.6), splash: (2, 0.6), door: (2, 0.6), fall: (3, 0.6), hammer: (4, 0.45), chop: (3, 0.55), timber: (2, 0.6), thud: (3, 0.8),
    pick: (3, 0.45), growl: (3, 0.7), roar: (2, 0.9), breath: (3, 0.5), neigh: (2, 0.6), howl: (2, 0.6), shriek: (3, 0.55), whisper: (3, 0.35), creak: (3, 0.4), raven: (3, 0.45), horn: (1, 0.6), shield_wall: (2, 0.6), volley: (2, 0.55), charge: (2, 0.65), bell: (1, 0.5), click: (2, 0.3),
    select: (2, 0.35), order: (2, 0.4), place: (2, 0.7), notice: (1, 0.35), finished: (1, 0.5), coins: (2, 0.35),
    victory: (1, 0.85), defeat: (1, 0.85),
}
LOOPS = {
    # How loud on average.
    day: 0.1, night: 0.085, battle: 0.13, menu: 0.11, day_air: 0.05, night_air: 0.05, dread_air: 0.07, water: 0.06, fire: 0.08,
}


def write(path, sound):
    """One channel, or two as rows."""
    sound = np.atleast_2d(sound)
    data = (np.clip(sound, -1, 1).T * 32767).astype("<i2")
    with wave.open(path, "wb") as file:
        file.setnchannels(sound.shape[0])
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data.tobytes())


def main():
    global rng
    wanted = sys.argv[1:]
    os.makedirs(OUT, exist_ok=True)
    for make, (versions, peak) in EFFECTS.items():
        name = make.__name__
        if wanted and name not in wanted:
            continue
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        for i in range(versions):
            sound = make()
            sound = sound - sound.mean()
            loud = np.nonzero(np.abs(sound) > np.abs(sound).max() * 0.002)[0]
            sound = sound[:loud[-1] + 1]
            end = min(len(sound), 400)
            sound[-end:] *= np.linspace(1, 0, end)
            write(os.path.join(OUT, "%s_%d.wav" % (name, i + 1)), sound / np.abs(sound).max() * peak)
    for make, level in LOOPS.items():
        name = make.__name__
        if wanted and name not in wanted:
            continue
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        sound = make()
        sound = sound / np.sqrt((sound ** 2).mean()) * level
        # Bend the loudest moments instead of cutting them off.
        sound = np.tanh(sound / 0.9) * 0.9
        with tempfile.TemporaryDirectory() as folder:
            raw = os.path.join(folder, "loop.wav")
            write(raw, sound)
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3",
                            "-fflags", "+bitexact", "-flags:a", "+bitexact", os.path.join(OUT, name + ".ogg")], check=True)


if __name__ == "__main__":
    main()
