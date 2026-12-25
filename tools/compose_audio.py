#!/usr/bin/env python3
"""Composes the game's music and synthesises every sound effect. All of it is original.

    pip install numpy scipy soundfile
    python3 tools/compose_audio.py            # everything
    python3 tools/compose_audio.py sfx        # only sound effects
    python3 tools/compose_audio.py menu       # one song: menu, battle or boss

The results in assets/audio are committed, so builds never need this script.
"""
import pathlib
import random
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, fftconvolve, sosfilt, sosfiltfilt

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(20261224)


# --- Building blocks ---------------------------------------------------------

def hz(midi):
    return 440.0 * 2.0 ** ((np.asarray(midi, dtype=float) - 69.0) / 12.0)


def seconds(length):
    return np.arange(int(length * RATE)) / RATE


def band(x, low=None, high=None, order=2):
    if low and high:
        sos = butter(order, [low, high], "bandpass", fs=RATE, output="sos")
    elif low:
        sos = butter(order, low, "highpass", fs=RATE, output="sos")
    else:
        sos = butter(order, high, "lowpass", fs=RATE, output="sos")
    return sosfilt(sos, x, axis=0)


def swept_low(x, cutoff, blocks=48):
    """Low-pass whose cutoff follows an array, by crossfading fixed filters."""
    edges = np.geomspace(max(60.0, cutoff.min()), min(18000.0, cutoff.max() + 1.0), min(blocks, 10))
    layers = np.stack([band(x, high=float(e)) for e in edges])
    place = np.interp(cutoff, edges, np.arange(len(edges)))
    lower = np.clip(place.astype(int), 0, len(edges) - 2)
    part = place - lower
    index = np.arange(len(x))
    return layers[lower, index] * (1 - part) + layers[lower + 1, index] * part


def adsr(n, attack, decay, sustain, release):
    t = np.arange(n) / RATE
    env = np.minimum(1.0, t / max(attack, 1e-4))
    env *= sustain + (1 - sustain) * np.exp(-np.maximum(0, t - attack) / max(decay, 1e-4))
    tail = int(release * RATE)
    if 0 < tail < n:
        env[-tail:] *= np.linspace(1, 0, tail) ** 1.5
    return env


def noise(n):
    return rng.standard_normal(n)


def pink(n):
    spectrum = np.fft.rfft(noise(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spectrum /= np.sqrt(np.maximum(f, 20.0))
    out = np.fft.irfft(spectrum, n)
    return out / np.abs(out).max()


def saw(freq, n, phase=0.0):
    """Band-limited enough: PolyBLEP sawtooth."""
    step = np.broadcast_to(np.asarray(freq, dtype=float) / RATE, (n,))
    p = (np.cumsum(step) + phase) % 1.0
    out = 2.0 * p - 1.0
    low = p < step
    t = p[low] / step[low]
    out[low] -= 2 * t - t * t - 1
    high = p > 1 - step
    t = (p[high] - 1) / step[high]
    out[high] -= t * t + 2 * t + 1
    return out


def soft(x, drive):
    return np.tanh(x * drive) / np.tanh(drive)


def hall(length, damping, spread=0.5, predelay=0.02, size=1.0):
    """Stereo impulse response: early reflections, then a tail that darkens as it fades."""
    n = int(length * RATE)
    t = np.arange(n) / RATE
    out = np.zeros((n, 2))
    for side in range(2):
        tail = noise(n) * np.exp(-6.2 * t / length)
        bright = band(tail, high=7500)
        dark = band(tail, high=1700)
        mix = np.exp(-t * damping)
        out[:, side] = bright * mix + dark * (1 - mix)
        for k in range(9):
            at = int((0.007 + 0.011 * size * k * (1 + 0.21 * rng.random())) * RATE)
            out[at, side] += (0.75 ** k) * (1 if rng.random() < 0.5 else -1) * 6
    mid = out.mean(axis=1, keepdims=True)
    out = mid * (1 - spread) + out * (0.5 + spread)
    out = np.concatenate([np.zeros((int(predelay * RATE), 2)), out])
    return out / np.sqrt((out ** 2).sum(axis=0)).max()


def wet(x, ir):
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    return np.stack([fftconvolve(x[:, i], ir[:, i]) for i in range(2)], axis=1)


class Song:
    """A looping stereo mix. Anything that rings past the end wraps round to the start."""

    def __init__(self, bpm, bars, beats=4):
        self.beat = 60.0 / bpm
        self.size = int(round(bars * beats * self.beat * RATE))
        self.buses = {}

    def add(self, bus, at_beat, sound, gain=1.0, pan=0.0):
        mix = self.buses.setdefault(bus, np.zeros((self.size, 2)))
        if sound.ndim == 1:
            angle = (pan + 1) * np.pi / 4
            sound = np.stack([sound * np.cos(angle), sound * np.sin(angle)], axis=1) * 1.2
        first = int(round(at_beat * self.beat * RATE)) % self.size
        done = 0
        while done < len(sound):
            room = min(self.size - first, len(sound) - done)
            mix[first:first + room] += sound[done:done + room] * gain
            done += room
            first = 0

    def wrap(self, sound):
        out = np.zeros((self.size, 2))
        for start in range(0, len(sound), self.size):
            part = sound[start:start + self.size]
            out[:len(part)] += part
        return out

    def loop_filter(self, bus, **how):
        """Filters a bus as the loop it is, so there is no click at the seam."""
        doubled = np.concatenate([self.buses[bus], self.buses[bus]])
        self.buses[bus] = band(doubled, **how)[self.size:]

    def duck(self, bus, beats, depth, recover):
        """Sidechain: pulls a bus down on every kick."""
        env = np.ones(self.size)
        n = int(recover * RATE)
        shape = 1 - depth * (1 - np.linspace(0, 1, n) ** 0.6)
        for b in beats:
            first = int(b * self.beat * RATE) % self.size
            index = (first + np.arange(n)) % self.size
            env[index] = np.minimum(env[index], shape)
        self.buses[bus] *= env[:, None]

    def master(self, levels, sends, ir, drive=1.15, loud=0.13):
        dry = sum(self.buses[b] * g for b, g in levels.items())
        send = sum(self.buses[b] * g for b, g in sends.items())
        mix = dry + self.wrap(wet(send, ir))
        doubled = np.concatenate([mix, mix])
        mix = sosfiltfilt(butter(2, 28, "highpass", fs=RATE, output="sos"), doubled, axis=0)[self.size // 2:self.size // 2 + self.size]
        mix = np.roll(mix, self.size // 2, axis=0)
        mix *= loud / np.sqrt((mix ** 2).mean())
        # Slow levelling, then a gentle ceiling.
        level = np.sqrt(np.convolve((mix ** 2).mean(axis=1), np.ones(8192) / 8192, "same"))
        mix *= (1 / np.maximum(1.0, level / (loud * 1.35)) ** 0.5)[:, None]
        return soft(mix, drive) * 0.93


# --- Instruments -------------------------------------------------------------

def piano(note, length, force=0.7):
    """Struck string: stretched partials, two detuned strings, a felt thump."""
    n = int((length + 1.6) * RATE)
    t = np.arange(n) / RATE
    f = hz(note)
    out = np.zeros((n, 2))
    stiff = 0.00035 * (f / 261.0) ** 1.1
    decay = 0.55 * (f / 261.0) ** 0.62
    for k in range(1, 15):
        partial = f * k * np.sqrt(1 + stiff * k * k)
        if partial > 15000:
            break
        # A softer touch loses its upper partials first.
        level = (np.sin(np.pi * k * 0.13) + 0.25) / k ** (1.35 + (1 - force) * 1.3)
        fade = 0.75 * np.exp(-t * decay * (1.5 + 0.45 * k)) + 0.25 * np.exp(-t * decay * (0.35 + 0.12 * k))
        for side in range(2):
            split = 1 + (0.00042 if side else -0.00042) * (1 + 0.3 * k)
            out[:, side] += level * fade * np.sin(2 * np.pi * partial * split * t + k * 0.7 + side * 0.4)
    knock = band(noise(n) * np.exp(-t * 60), low=80, high=900) * 0.12 * force
    out += knock[:, None]
    release = np.where(t > length, np.exp(-(t - length) * 5.0), 1.0)
    pan = np.clip((note - 64) / 60, -0.45, 0.45)
    out *= np.array([1 - pan * 0.6, 1 + pan * 0.6])
    return out * (release * np.minimum(1, t / 0.002))[:, None] * force * 0.34


def pad(notes, length, bright=1400, attack=0.9, release=1.6, voices=5):
    n = int((length + release) * RATE)
    out = np.zeros((n, 2))
    drift = 1 + 0.0009 * np.sin(2 * np.pi * 0.23 * np.arange(n) / RATE)
    for note in notes:
        for v in range(voices):
            detune = 2 ** ((v - (voices - 1) / 2) * 7.5 / 1200)
            wave = saw(hz(note) * detune * drift, n, rng.random())
            side = v / max(1, voices - 1)
            out[:, 0] += wave * (1 - side * 0.8)
            out[:, 1] += wave * (0.2 + side * 0.8)
    out = band(out, high=bright, order=2)
    return out * adsr(n, attack, 3.0, 0.75, release)[:, None] / (len(notes) * voices) * 1.1


def strings(note, length, attack=0.09, bright=3200, vibrato=5.4):
    n = int((length + 0.35) * RATE)
    t = np.arange(n) / RATE
    wobble = 1 + 0.0042 * np.minimum(1, t / 0.5) * np.sin(2 * np.pi * vibrato * t)
    out = np.zeros((n, 2))
    for v in range(6):
        wave = saw(hz(note) * 2 ** ((v - 2.5) * 5 / 1200) * wobble, n, rng.random())
        out[:, v % 2] += wave
        out[:, 1 - v % 2] += wave * 0.4
    out = band(out, low=140, high=bright)
    return out * adsr(n, attack, 1.2, 0.85, 0.3)[:, None] / 6


def spiccato(note, length=0.17):
    n = int((length + 0.12) * RATE)
    out = np.zeros(n)
    for v in range(4):
        out += saw(hz(note) * 2 ** ((v - 1.5) * 7 / 1200), n, rng.random())
    out += band(noise(n), low=1800, high=6000) * np.exp(-np.arange(n) / RATE * 70) * 0.8
    out = band(out, low=160, high=4200)
    return out * adsr(n, 0.006, 0.09, 0.25, 0.09) / 4


def pluck(note, length, bright=0.5, body=0.996):
    """Karplus-Strong string, for the zither lines and the guitars."""
    f = float(hz(note))
    n = int(length * RATE)
    period = RATE / f
    size = int(period)
    line = band(np.concatenate([noise(size), np.zeros(64)]), high=800 + 9000 * bright)[:size]
    out = np.zeros(n)
    out[:min(size, n)] = line[:n]
    part = period - size
    keep = body ** (220.0 / f) if f > 220 else body
    # Work a period at a time so numpy does the looping.
    for start in range(size, n, size - 1):
        end = min(start + size - 1, n)
        a = out[start - size:end - size]
        b = out[start - size - 1:end - size - 1] if start > size else np.concatenate([[0.0], out[:end - size - 1]])
        mix = 0.5 + part * 0.35
        out[start:end] = keep * (a * (1 - mix) + b * mix)
    return out / max(1e-6, np.abs(out).max()) * np.minimum(1, (n - np.arange(n)) / (0.03 * RATE))


def guitar(root, length, muted=False, fifth=True):
    """Distorted power chord."""
    n = int(length * RATE)
    out = np.zeros(n)
    for step in ([0, 7, 12] if fifth else [0]):
        out += pluck(root + step, length, 0.8, 0.9988)
    if muted:
        out *= np.exp(-np.arange(n) / RATE * 17)
    out = band(out, low=90)
    out = soft(out, 9.0)
    out = band(out, low=95, high=4300, order=2)
    out += band(out, low=700, high=1500) * 0.5
    return out * adsr(n, 0.002, 2.0, 0.9, 0.03) * 0.42


def bass(note, length, grit=2.6, cut=900):
    n = int(length * RATE)
    t = np.arange(n) / RATE
    f = hz(note)
    wave = saw(f, n) * 0.6 + saw(f * 1.004, n, 0.3) * 0.6
    wave = swept_low(wave, cut * (0.35 + 1.4 * np.exp(-t * 9)))
    wave = soft(wave, grit) * 0.7 + np.sin(2 * np.pi * f * t) * 0.7
    return wave * adsr(n, 0.004, 0.5, 0.7, 0.04) * 0.6


def lead(note, length, slide_from=None):
    n = int((length + 0.12) * RATE)
    t = np.arange(n) / RATE
    f = np.full(n, float(hz(note)))
    if slide_from is not None:
        g = np.exp(-t * 26)
        f = hz(note) * (hz(slide_from) / hz(note)) ** g
    f = f * (1 + 0.006 * np.clip((t - 0.16) / 0.25, 0, 1) * np.sin(2 * np.pi * 5.8 * t))
    out = saw(f, n) + saw(f * 1.006, n, 0.4) * 0.8 + saw(f * 0.5, n, 0.2) * 0.35
    out = band(soft(out * 0.6, 2.2), low=220, high=5200)
    return out * adsr(n, 0.012, 0.6, 0.75, 0.1) * 0.5


def bell(note, length=2.2, shimmer=1.0):
    t = seconds(length)
    f = hz(note)
    out = sum(a * np.sin(2 * np.pi * f * r * t + r) * np.exp(-t * d) for r, a, d in
              [(1, 1, 1.8), (2.004, 0.45, 2.6), (2.76, 0.32 * shimmer, 4.2), (5.40, 0.16 * shimmer, 7.0), (8.93, 0.07 * shimmer, 11.0)])
    return out * np.minimum(1, t / 0.002) * np.minimum(1, (length - t) / 0.05) * 0.4


def choir(notes, length, vowel=(620, 1180, 2700)):
    n = int((length + 1.0) * RATE)
    t = np.arange(n) / RATE
    out = np.zeros((n, 2))
    for note in notes:
        for v in range(6):
            wobble = 1 + 0.005 * np.sin(2 * np.pi * (4.8 + 0.25 * v) * t + v)
            wave = saw(hz(note) * 2 ** ((v - 2.5) * 6 / 1200) * wobble, n, rng.random())
            out[:, v % 2] += wave
    breath = band(noise(n), low=2500, high=7000) * 0.35
    shaped = sum(band(out, low=c * 0.86, high=c * 1.16) * g for c, g in zip(vowel, (1.0, 0.7, 0.28)))
    shaped += breath[:, None] * 0.12
    return shaped * adsr(n, 0.28, 2.0, 0.85, 0.9)[:, None] / (len(notes) * 3)


# Drums

def kick(weight=1.0, click=1.0):
    t = seconds(0.42)
    phase = 2 * np.pi * np.cumsum(46 * weight + 150 * np.exp(-t * 46)) / RATE
    out = np.sin(phase) * np.exp(-t * 8.5)
    out += band(noise(len(t)) * np.exp(-t * 260), low=1500) * 0.5 * click
    return soft(out, 2.1) * 0.95


def snare(crack=1.0):
    t = seconds(0.34)
    body = np.sin(2 * np.pi * np.cumsum(185 + 90 * np.exp(-t * 60)) / RATE) * np.exp(-t * 22)
    rattle = band(noise(len(t)), low=1300, high=11000) * np.exp(-t * 15)
    snap = band(noise(len(t)), low=3500) * np.exp(-t * 120)
    return soft(body * 0.8 + rattle * 0.42 + snap * 0.5 * crack, 1.8) * 0.7


def hat(opened=False):
    t = seconds(0.32 if opened else 0.07)
    metal = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (3151, 4210, 5433, 6127, 7411, 8093)) / 6
    out = band(metal * 0.5 + noise(len(t)) * 0.5, low=7000)
    return out * np.exp(-t * (11 if opened else 62)) * 0.4


def crash(length=2.6):
    t = seconds(length)
    metal = sum(np.sin(2 * np.pi * f * t + f) for f in rng.uniform(2600, 11000, 26)) / 9
    out = band(metal * 0.45 + noise(len(t)) * 0.6, low=2600)
    return out * np.exp(-t * 2.1) * np.minimum(1, t / 0.003) * np.minimum(1, (length - t) / 0.1) * 0.42


def taiko(size=1.0, force=1.0):
    t = seconds(1.05)
    f = 62 / size
    out = np.sin(2 * np.pi * np.cumsum(f + 38 * np.exp(-t * 30)) / RATE) * np.exp(-t * 5.2)
    out += np.sin(2 * np.pi * f * 1.59 * t) * np.exp(-t * 9) * 0.45
    out += np.sin(2 * np.pi * f * 2.14 * t) * np.exp(-t * 13) * 0.28
    skin = band(noise(len(t)), low=180, high=2400) * np.exp(-t * 42) * 0.7
    return soft((out + skin) * force, 1.7) * 0.9


def riser(length):
    n = int(length * RATE)
    t = np.linspace(0, 1, n)
    out = swept_low(noise(n), 300 + 9500 * t ** 2) * t ** 2.2
    tone = np.sin(2 * np.pi * np.cumsum(180 * 2 ** (t * 2.4)) / RATE) * t ** 3 * 0.25
    return (band(out, low=250) * 0.6 + tone) * 0.5


# --- Songs -------------------------------------------------------------------

def compose_menu():
    """Embers over the ruins: a slow piano theme in D minor, 72 beats a minute, 24 bars."""
    song = Song(72, 24)
    chords = [
        [50, 57, 62, 65], [46, 53, 58, 65], [41, 53, 60, 65], [48, 55, 60, 64],
        [50, 57, 62, 65], [43, 55, 58, 62], [46, 53, 58, 62], [45, 52, 57, 61],
    ]
    air = [[74, 81], [77, 82], [72, 77], [76, 79], [74, 77], [74, 79], [77, 82], [73, 76]]
    for bar in range(24):
        c = chords[bar % 8]
        part = bar // 8
        # Left hand: a rolling figure that opens out in the middle section.
        figure = [0, 1, 2, 3, 2, 1, 2, 1] if part != 1 else [0, 1, 2, 3, 1, 2, 3, 2]
        for i, step in enumerate(figure):
            song.add("piano", bar * 4 + i * 0.5 + rng.normal(0, 0.008), piano(c[step], 0.9, 0.30 + 0.14 * (i == 0) + 0.05 * part))
        song.add("low", bar * 4, piano(c[0] - 12, 3.4, 0.5))
        song.add("pad", bar * 4 - 0.4, pad([n + 12 for n in c[1:]], 3.4, 900 + 350 * part), 0.9)
        if part >= 1:
            song.add("strings", bar * 4 - 0.1, strings(air[bar % 8][0], 3.0, 0.8, 2300), 0.6 + 0.2 * (part == 2), -0.2)
        if part == 2:
            song.add("strings", bar * 4 - 0.1, strings(air[bar % 8][1], 3.0, 0.9, 2300), 0.5, 0.25)
            song.add("choir", bar * 4, choir([c[1] + 12, c[2] + 12], 3.0), 0.55)
        if bar % 4 == 3:
            song.add("bell", bar * 4 + 3.0, bell(86 if bar % 8 == 3 else 85, 3.0), 0.35, 0.4)
    # The tune: (beat in the eight-bar phrase, note, length, force).
    tune = [
        (0.0, 69, 1.4, .62), (1.5, 74, 0.5, .55), (2.0, 76, 0.9, .62), (3.0, 77, 1.0, .68),
        (4.0, 74, 2.3, .66), (6.5, 72, 0.5, .5), (7.0, 70, 1.0, .55),
        (8.0, 72, 1.4, .62), (9.5, 69, 0.5, .5), (10.0, 65, 1.9, .55), (12.0, 67, 1.4, .58), (13.5, 72, 0.5, .52), (14.0, 76, 1.9, .66),
        (16.0, 77, 1.4, .7), (17.5, 76, 0.5, .58), (18.0, 74, 0.9, .62), (19.0, 69, 1.0, .56),
        (20.0, 70, 1.9, .6), (22.0, 74, 0.9, .6), (23.0, 79, 1.0, .72),
        (24.0, 77, 2.3, .72), (26.5, 74, 0.5, .56), (27.0, 70, 1.0, .54), (28.0, 73, 2.4, .62), (30.5, 76, 0.5, .5), (31.0, 69, 1.0, .5),
    ]
    for phrase in range(3):
        for beat, note, length, force in tune:
            if phrase == 0 and beat >= 24:
                note -= 0
            at = phrase * 32 + beat
            song.add("tune", at + rng.normal(0, 0.01), piano(note + (12 if phrase == 1 and beat >= 16 else 0), length * song.beat, force))
            if phrase == 2:
                song.add("tune", at, piano(note + 12, length * song.beat, force * 0.55))
    # Low drums far away, and wind.
    for bar in range(8, 24, 2):
        song.add("drum", bar * 4, taiko(1.35, 0.8), 0.6)
        song.add("drum", bar * 4 + 3.5, taiko(1.35, 0.6), 0.35)
    n = song.size
    wind = band(noise(n * 2), low=260, high=900)[n // 2:n // 2 + n]
    fade = np.hanning(int(4 * RATE))
    half = len(fade) // 2
    wind[:half] *= fade[:half]
    wind[-half:] *= fade[half:]
    swell = 0.55 + 0.45 * np.sin(2 * np.pi * 5 * np.arange(n) / n)
    song.add("wind", 0, wind * swell * 0.05, 1.0)
    return song.master(
        {"piano": 0.8, "low": 0.6, "tune": 1.15, "pad": 0.85, "strings": 0.55, "choir": 0.5, "bell": 0.5, "drum": 0.4, "wind": 0.7},
        {"piano": 0.35, "low": 0.15, "tune": 0.55, "pad": 0.35, "strings": 0.45, "choir": 0.6, "bell": 0.8, "drum": 0.4},
        hall(3.6, 1.6, 0.8, 0.03, 1.8), 1.05, 0.115)


def compose_battle():
    """Lanterns up: E minor, 152 beats a minute, 40 bars of drums, guitars, strings and a lead."""
    song = Song(152, 40)
    prog = [40, 40, 36, 38, 40, 43, 36, 35]
    chorus = [36, 38, 40, 40, 36, 38, 43, 35]
    kicks = []
    for bar in range(40):
        section = "intro" if bar < 4 else "verse" if bar < 12 else "chorus" if bar < 20 else "break" if bar < 24 else "verse2" if bar < 32 else "chorus2"
        big = section.startswith("chorus")
        root = (chorus if big else prog)[(bar - (12 if big else 4)) % 8]
        at = bar * 4
        minor = [0, 3, 7] if root in (40, 35) else [0, 4, 7]
        # Drums: a driving broken beat.
        if section != "break":
            for b in ([0, 0.75, 1.5, 2.5, 3.25] if not big else [0, 0.5, 1.5, 2, 2.75, 3.5]):
                if section == "intro" and bar < 2:
                    continue
                song.add("kick", at + b, kick(), 1.0)
                kicks.append(at + b)
            for b in (1, 3):
                song.add("snare", at + b, snare(), 1.0)
            for b in (1.75, 2.25) if bar % 2 else (3.75,):
                song.add("snare", at + b, snare(0.4), 0.28)
            for i in range(8):
                song.add("hat", at + i * 0.5, hat(i % 4 == 3 and big), 0.7 if i % 2 else 1.0, 0.25)
            if bar % 8 == 7:
                for i in range(8):
                    song.add("snare", at + 2 + i * 0.25, snare(0.7), 0.35 + 0.08 * i, -0.2)
        for b, f, s in [(0, 1.0, 1.2), (1.5, 0.7, 0.9), (2.0, 0.9, 1.2), (3.5, 0.7, 0.8)] if section != "verse" else [(0, 0.9, 1.2)]:
            song.add("taiko", at + b, taiko(s, f), 0.9, -0.15 if s > 1 else 0.2)
        if bar in (4, 12, 20, 24, 32) or bar == 0:
            song.add("crash", at, crash(), 0.8, 0.1)
        # Bass and guitars.
        if section != "break":
            for i in range(8):
                if section == "intro" and bar < 2:
                    break
                song.add("bass", at + i * 0.5, bass(root - 12 + (12 if i in (3, 6) and not big else 0), song.beat * 0.46), 1.0)
        if big:
            for b, l in [(0, 1.45), (1.5, 0.95), (2.5, 1.45)]:
                for side in (-0.85, 0.85):
                    song.add("guitar", at + b, guitar(root, l * song.beat), 0.8, side)
        elif section in ("verse", "verse2", "intro"):
            for i, hit in enumerate("x.xx.xx.x.xx.x.x"):
                if hit == "x":
                    for side in (-0.8, 0.8):
                        song.add("guitar", at + i * 0.25, guitar(root, 0.17, True), 0.72 if i % 4 else 0.95, side)
        # Racing strings.
        run = [0, 7, 12, 7, 15 if minor[1] == 3 else 16, 12, 7, 12]
        if section in ("verse2", "chorus", "chorus2", "break") or bar >= 8:
            for i in range(16):
                song.add("spic", at + i * 0.25, spiccato(root + 24 + run[i % 8]), 0.75 if i % 4 else 1.0, 0.35 - 0.05 * (i % 8))
        if big or section == "break":
            song.add("pad", at, pad([root + 24 + s for s in minor], 4 * song.beat * 0.96, 2400, 0.05, 0.25), 0.9)
            song.add("choir", at, choir([root + 24, root + 31, root + 36], 3.6 * song.beat), 0.8)
    # Lead line of the chorus, eight bars.
    line = [
        (0, 79, 1.0), (1, 78, 0.5), (1.5, 76, 1.0), (2.5, 74, 0.5), (3, 76, 1.0), (4, 78, 1.5), (5.5, 74, 0.5), (6, 81, 1.0), (7, 78, 1.0),
        (8, 79, 1.5), (9.5, 76, 0.5), (10, 83, 2.0), (12, 81, 0.5), (12.5, 79, 0.5), (13, 78, 0.5), (13.5, 79, 0.5), (14, 76, 2.0),
        (16, 72, 1.0), (17, 76, 0.5), (17.5, 79, 1.0), (18.5, 84, 1.5), (20, 83, 1.0), (21, 81, 0.5), (21.5, 78, 1.0), (22.5, 74, 1.5),
        (24, 79, 1.0), (25, 83, 1.0), (26, 86, 1.5), (27.5, 83, 0.5), (28, 87, 1.5), (29.5, 83, 0.5), (30, 78, 1.0), (31, 75, 1.0),
    ]
    for start, high in ((12, 0), (32, 0)):
        previous = None
        for beat, note, length in line:
            song.add("lead", start * 4 + beat, lead(note + high, length * song.beat * 0.95, previous), 0.95, -0.08)
            if start == 32:
                song.add("strings", start * 4 + beat, strings(note - 12, length * song.beat, 0.03, 4200), 0.9, 0.3)
            previous = note
    # Zither answer in the verses.
    answer = [(0, 64), (0.75, 67), (1.5, 71), (2, 74), (2.75, 71), (3.5, 69), (4, 67), (5, 64), (6, 62), (6.5, 64), (7, 67)]
    for start in (4, 8, 24, 28):
        for beat, note in answer:
            song.add("zither", start * 4 + beat + 0.0, pluck(note + 12, 1.1, 0.7, 0.997), 0.55, 0.45)
            song.add("zither", start * 4 + beat + 8.0, pluck(note + (12 if beat < 4 else 7), 1.1, 0.7, 0.997), 0.55, -0.4)
    # The break falls away to toms and climbs back.
    for i in range(16):
        song.add("taiko", 80 + i, taiko(0.8 + 0.4 * (i % 4 == 0), 0.6 + 0.02 * i), 0.8, (i % 3 - 1) * 0.4)
    song.add("riser", 88, riser(8 * song.beat), 0.9)
    song.add("riser", 156, riser(4 * song.beat), 0.5)
    song.duck("pad", kicks, 0.5, 0.2)
    song.duck("bass", kicks, 0.45, 0.12)
    song.loop_filter("guitar", low=110)
    song.loop_filter("spic", low=250)
    return song.master(
        {"kick": 1.0, "snare": 0.75, "hat": 0.28, "taiko": 0.55, "crash": 0.42, "bass": 0.62, "guitar": 0.42, "spic": 0.42, "pad": 0.7, "choir": 0.42, "lead": 0.55, "strings": 0.4, "zither": 0.42, "riser": 0.5},
        {"snare": 0.16, "taiko": 0.22, "crash": 0.1, "spic": 0.16, "pad": 0.2, "choir": 0.35, "lead": 0.24, "strings": 0.25, "zither": 0.32, "guitar": 0.05},
        hall(1.9, 2.4, 0.8, 0.015, 1.1), 1.5, 0.19)


def compose_boss():
    """Eclipse: C minor with a flat second, 136 beats a minute in three-three-two, 32 bars."""
    song = Song(136, 32)
    prog = [36, 36, 37, 36, 44, 43, 41, 43]
    kicks = []
    for bar in range(32):
        at = bar * 4
        root = prog[bar % 8]
        part = bar // 8
        minor = [0, 3, 7] if root in (36, 41) else [0, 4, 7]
        heavy = part in (1, 3)
        for b in (0, 1.5, 3) if not heavy else (0, 0.75, 1.5, 2.25, 3, 3.5):
            song.add("kick", at + b, kick(0.92, 1.2), 1.0)
            kicks.append(at + b)
        song.add("snare", at + 2, snare(1.2), 1.0)
        if heavy:
            song.add("snare", at + 3.75, snare(0.5), 0.35)
        for b, s, f in [(0, 1.5, 1.0), (0.5, 1.0, 0.5), (1.5, 1.5, 0.95), (2.0, 0.9, 0.5), (3.0, 1.5, 1.0), (3.5, 0.8, 0.7)]:
            song.add("taiko", at + b, taiko(s, f), 1.0, (0.3 if s < 1.2 else -0.1))
        for i in range(8):
            song.add("hat", at + i * 0.5, hat(heavy and i % 4 == 2), 0.8, -0.25)
        if bar % 8 == 0:
            song.add("crash", at, crash(), 1.0)
        for b, l in [(0, 1.4), (1.5, 1.4), (3, 0.9)]:
            for side in (-0.85, 0.85):
                song.add("guitar", at + b, guitar(root, l * song.beat * (0.95 if heavy else 0.5)), 0.85, side)
        for i, hit in enumerate("x..x..x.x..x..x."):
            if hit == "x" and heavy:
                for side in (-0.7, 0.7):
                    song.add("guitar", at + i * 0.25 + 0.125 * 0, guitar(root + (12 if i % 8 == 6 else 0), 0.16, True), 0.4, side)
        for i in range(8):
            song.add("bass", at + i * 0.5, bass(root - 12 if root > 36 else root - 12, song.beat * 0.47, 4.0, 1300), 1.0)
        # Choir hits and a low brass-like drone.
        for b, l in [(0, 1.3), (1.5, 1.3), (3, 0.9)]:
            if part != 0:
                song.add("choir", at + b, choir([root + 24, root + 24 + minor[1], root + 31, root + 36], l * song.beat, (520, 900, 2500)), 1.0)
        song.add("brass", at, strings(root, 3.8 * song.beat, 0.06, 900, 4.0), 1.0)
        song.add("brass", at, strings(root + 7, 3.8 * song.beat, 0.06, 1100, 4.0), 0.7)
        run = [0, 1, 3, 7, 8, 7, 3, 1] if root == 36 else [0, minor[1], 7, 12, 7, minor[1], 7, 12]
        for i in range(16):
            song.add("spic", at + i * 0.25, spiccato(root + 36 + run[i % 8]), 1.0 if i % 3 == 0 else 0.7, 0.4 if i % 2 else 0.1)
        if part >= 2:
            for i in range(0, 16, 3):
                song.add("bell", at + i * 0.25, bell(root + 48 + run[(i * 3) % 8], 0.9), 0.4, 0.5 - 0.06 * i)
    theme = [
        (0, 72, 1.5), (1.5, 75, 1.5), (3, 79, 1.0), (4, 80, 2.5), (6.5, 79, 0.5), (7, 75, 1.0),
        (8, 77, 1.5), (9.5, 73, 1.5), (11, 80, 1.0), (12, 79, 3.0), (15, 74, 1.0),
        (16, 75, 1.5), (17.5, 80, 1.5), (19, 84, 1.0), (20, 83, 2.5), (22.5, 79, 0.5), (23, 74, 1.0),
        (24, 77, 1.5), (25.5, 80, 1.5), (27, 84, 1.0), (28, 86, 1.5), (29.5, 83, 1.5), (31, 79, 1.0),
    ]
    for start in (8, 24):
        previous = None
        for beat, note, length in theme:
            song.add("lead", start * 4 + beat, lead(note, length * song.beat * 0.96, previous), 0.9)
            song.add("strings", start * 4 + beat, strings(note + (12 if start == 24 else 0), length * song.beat, 0.04, 4600), 1.0, -0.25)
            previous = note
    for beat, note, length in theme:
        song.add("piano", 64 + beat, piano(note - 12, length * song.beat, 0.9), 0.8)
        song.add("piano", 64 + beat, piano(note - 24, length * song.beat, 0.9), 0.7)
    for end in (32, 64, 96, 128):
        song.add("riser", end - 4, riser(4 * song.beat), 0.8)
    song.duck("choir", kicks, 0.35, 0.14)
    song.duck("bass", kicks, 0.4, 0.12)
    song.loop_filter("guitar", low=100)
    return song.master(
        {"kick": 1.0, "snare": 0.75, "hat": 0.2, "taiko": 0.72, "crash": 0.45, "bass": 0.6, "guitar": 0.46, "choir": 0.62, "brass": 0.5, "spic": 0.4, "bell": 0.3, "lead": 0.48, "strings": 0.45, "piano": 0.8, "riser": 0.5},
        {"snare": 0.2, "taiko": 0.28, "crash": 0.1, "choir": 0.45, "brass": 0.15, "spic": 0.18, "bell": 0.4, "lead": 0.22, "strings": 0.3, "piano": 0.35},
        hall(2.6, 1.9, 0.9, 0.02, 1.5), 1.6, 0.2)


# --- Sound effects -----------------------------------------------------------

def whoosh(length, low, high, peak=0.45, gain=0.8, body=0.0):
    """Air pushed aside: band-passed noise whose pitch rises and falls with the swing."""
    n = int(length * RATE)
    t = np.linspace(0, 1, n)
    shape = np.where(t < peak, (t / peak) ** 1.7, ((1 - t) / (1 - peak)) ** 1.5)
    centre = low + (high - low) * shape
    air = swept_low(noise(n), centre * 1.5) - swept_low(noise(n), centre * 0.55) * 0.5
    out = air * shape
    if body:
        out += np.sin(2 * np.pi * np.cumsum(centre * 0.12) / RATE) * shape * body
    return out / np.abs(out).max() * gain


def ring_tone(freqs, length, decay, gain=0.5, attack=0.001):
    t = seconds(length)
    out = np.zeros(len(t))
    for i, f in enumerate(freqs):
        out += np.sin(2 * np.pi * f * t + i * 1.3) * np.exp(-t * decay * (1 + 0.35 * i)) / (1 + 0.45 * i)
    return out * np.minimum(1, t / attack) * np.minimum(1, (length - t) / 0.02) * gain / len(freqs) ** 0.5


def thud(length, start, end, gain=0.9, grit=0.35, knock=1200):
    t = seconds(length)
    tone = np.sin(2 * np.pi * np.cumsum(end + (start - end) * np.exp(-t * 34)) / RATE) * np.exp(-t * 4.6 / length)
    skin = band(noise(len(t)), low=140, high=knock) * np.exp(-t * 38)
    return soft(tone + skin * grit * 2.2, 2.4) * gain * np.minimum(1, (length - t) / 0.02)


def flesh(length=0.16, gain=0.6):
    """The slap of a fist landing."""
    t = seconds(length)
    slap = band(noise(len(t)), low=500, high=3800) * np.exp(-t * 55)
    under = band(noise(len(t)), low=90, high=420) * np.exp(-t * 26)
    return (slap * 0.7 + under * 1.3) * gain


def crumble(length, grains, low, high, gain=0.7):
    n = int(length * RATE)
    out = np.zeros(n)
    for _ in range(grains):
        at = int(n * rng.random() ** 2.0 * 0.85)
        size = min(n - at, int(rng.uniform(0.008, 0.05) * RATE))
        t = np.arange(size) / RATE
        f = rng.uniform(low, high)
        out[at:at + size] += (noise(size) * 0.5 + np.sin(2 * np.pi * f * t)) * np.exp(-t * rng.uniform(60, 220)) * rng.uniform(0.3, 1)
    out = band(out, low=low * 0.5)
    return out / np.abs(out).max() * gain * np.linspace(1, 0.2, n)


def layer(*parts):
    """Mixes (delay in seconds, sound) pairs."""
    n = max(int(at * RATE) + len(sound) for at, sound in parts)
    out = np.zeros(n)
    for at, sound in parts:
        first = int(at * RATE)
        out[first:first + len(sound)] += sound
    return out


def room(x, length=0.5, amount=0.2):
    tail = wet(x, hall(length, 5.0, 0.0, 0.004, 0.5)).mean(axis=1)
    out = np.zeros(len(tail))
    out[:len(x)] += x
    return out + tail * amount


def chime(notes, gap, length=0.5, gain=0.5, shimmer=1.0):
    return layer(*[(i * gap, bell(n, length, shimmer) * gain) for i, n in enumerate(notes)])


def vary(low=0.94, high=1.06):
    return rng.uniform(low, high)


def effects():
    """name -> list of variants. The game picks one at random and shifts its pitch a little."""
    fx = {}

    def make(name, count, builder):
        fx[name] = [builder(i) for i in range(count)]

    # Swings, one voice per fighting style.
    make("swing_blade", 4, lambda i: layer(
        (0, whoosh(0.17 * vary(), 900, 6200 * vary(), 0.38, 0.55)), (0.03, ring_tone([3120 * vary(), 4710, 6930], 0.22, 26, 0.10))))
    make("swing_blade_heavy", 3, lambda i: layer(
        (0, whoosh(0.30 * vary(), 420, 5200 * vary(), 0.42, 0.75, 0.1)), (0.08, ring_tone([2480 * vary(), 3870, 5590, 7340], 0.45, 11, 0.16))))
    make("swing_great", 4, lambda i: whoosh(0.36 * vary(), 170, 1900 * vary(), 0.5, 0.85, 0.35))
    make("swing_great_heavy", 3, lambda i: layer(
        (0, whoosh(0.50 * vary(), 110, 1500 * vary(), 0.52, 0.95, 0.55)), (0.2, thud(0.3, 90, 42, 0.35, 0.1))))
    make("swing_dual", 4, lambda i: layer(
        (0, whoosh(0.12, 1300, 7200 * vary(), 0.35, 0.45)), (0.055, whoosh(0.12, 1500, 7800 * vary(), 0.4, 0.4))))
    make("swing_fist", 4, lambda i: whoosh(0.11 * vary(), 300, 2600 * vary(), 0.4, 0.6, 0.2))
    make("swing_fist_heavy", 3, lambda i: layer(
        (0, whoosh(0.24 * vary(), 160, 3000 * vary(), 0.55, 0.8, 0.4)), (0.05, thud(0.2, 160, 60, 0.3, 0.2))))
    make("swing_chain", 4, lambda i: layer(
        *[(k * 0.052 * vary(), whoosh(0.085, 700, 4800 * vary(), 0.45, 0.42)) for k in range(4)],
        *[(k * 0.031 + rng.random() * 0.02, ring_tone([rng.uniform(2300, 5200), rng.uniform(5200, 8200)], 0.07, 60, 0.07)) for k in range(6)]))
    make("swing_chain_heavy", 3, lambda i: layer(
        *[(k * 0.07, whoosh(0.14, 380, 3800 * vary(), 0.45, 0.55, 0.15)) for k in range(4)],
        *[(k * 0.028 + rng.random() * 0.02, ring_tone([rng.uniform(1900, 4200), rng.uniform(4800, 7600)], 0.1, 42, 0.09)) for k in range(11)]))
    make("swing_spear", 4, lambda i: layer(
        (0, whoosh(0.15 * vary(), 600, 4800 * vary(), 0.24, 0.62, 0.12)), (0.01, ring_tone([1870 * vary(), 3340], 0.12, 40, 0.07))))
    make("swing_spear_heavy", 3, lambda i: layer(
        (0, whoosh(0.34 * vary(), 260, 4200 * vary(), 0.30, 0.85, 0.3)), (0.04, ring_tone([1480 * vary(), 2790, 4630], 0.32, 16, 0.12))))
    make("cast", 4, lambda i: layer(
        (0, whoosh(0.30, 700, 5200, 0.6, 0.30)), (0.02, chime([79 + i, 86 + i, 91 + i], 0.035, 0.45, 0.24)),
        (0, np.sin(2 * np.pi * np.cumsum(np.linspace(260, 1040, int(0.26 * RATE))) / RATE) * np.hanning(int(0.26 * RATE)) * 0.22)))
    make("cast_heavy", 3, lambda i: layer(
        (0, whoosh(0.55, 260, 4200, 0.4, 0.45)), (0.05, thud(0.6, 170, 44, 0.7, 0.2)), (0.04, chime([67 + i, 74 + i, 79 + i, 86 + i], 0.04, 0.9, 0.26))))

    def shot(i):
        t = seconds(0.26)
        crack = noise(len(t)) * np.exp(-t * 95)
        boom = band(noise(len(t)), high=900) * np.exp(-t * 24) * 2.0
        return room(soft(crack * 0.9 + boom + thud(0.26, 230 * vary(), 60, 0.6, 0.1)[:len(t)], 2.6) * 0.8, 0.45, 0.25)
    make("shot", 4, shot)
    make("shot_heavy", 3, lambda i: room(layer((0, shot(i)), (0.012, shot(i) * 0.8), (0.0, thud(0.4, 140, 36, 0.7, 0.4))), 0.7, 0.35))
    make("bow", 3, lambda i: layer((0, pluck(45 + i, 0.16, 0.9, 0.97) * 0.5), (0.0, whoosh(0.2, 900, 6000 * vary(), 0.25, 0.5))))
    make("card", 4, lambda i: layer(*[(k * 0.026, whoosh(0.07, 2200, 9000 * vary(), 0.3, 0.4)) for k in range(3)]))

    # Impacts.
    make("hit_cut", 4, lambda i: layer(
        (0, band(noise(int(0.09 * RATE)), low=1800, high=9500) * np.exp(-seconds(0.09) * 48) * 0.55), (0, thud(0.15, 260 * vary(), 85, 0.5, 0.35)), (0.004, ring_tone([3650 * vary(), 5210], 0.12, 34, 0.08))))
    make("hit_cut_heavy", 3, lambda i: layer(
        (0, band(noise(int(0.2 * RATE)), low=1100, high=9000) * np.exp(-seconds(0.2) * 24) * 0.7), (0, thud(0.4, 190 * vary(), 40, 0.95, 0.5)), (0.006, ring_tone([2150 * vary(), 3380, 5130], 0.35, 13, 0.16))))
    make("hit_blunt", 4, lambda i: layer((0, thud(0.2, 210 * vary(), 62, 0.8, 0.5, 1800)), (0, flesh(0.15, 0.45))))
    make("hit_blunt_heavy", 3, lambda i: layer((0, thud(0.55, 150 * vary(), 30, 1.0, 0.75, 2400)), (0, flesh(0.22, 0.7)), (0.02, crumble(0.35, 16, 300, 2200, 0.3))))
    make("hit_fist", 5, lambda i: layer((0, flesh(0.14 * vary(), 0.85)), (0, thud(0.14, 240 * vary(), 78, 0.6, 0.6, 2600))))
    make("hit_fist_heavy", 3, lambda i: layer((0, flesh(0.24, 1.0)), (0, thud(0.46, 175 * vary(), 34, 1.0, 0.8, 3000)), (0.01, band(noise(int(0.12 * RATE)), low=2500) * np.exp(-seconds(0.12) * 60) * 0.35)))
    make("hit_magic", 4, lambda i: layer((0, thud(0.2, 300 * vary(), 90, 0.45, 0.2)), (0, chime([84 + 2 * i, 91 + i], 0.018, 0.35, 0.3, 1.6)), (0, whoosh(0.18, 900, 6000, 0.1, 0.3))))
    make("hit_magic_heavy", 3, lambda i: layer((0, thud(0.55, 180, 38, 0.9, 0.35)), (0, chime([72 + i, 79 + i, 84 + i, 91 + i], 0.02, 0.8, 0.32, 1.6)), (0, whoosh(0.4, 400, 6500, 0.08, 0.5))))
    make("hurt", 3, lambda i: layer((0, thud(0.24, 300 * vary(), 92, 0.75, 0.5, 1500)), (0, flesh(0.16, 0.5))))
    make("block", 3, lambda i: layer((0, ring_tone([1240 * vary(), 1980, 3110, 4470], 0.3, 20, 0.4)), (0, thud(0.14, 200, 90, 0.5, 0.4))))
    make("parry", 2, lambda i: room(layer((0, ring_tone([1568 * vary(0.98, 1.02), 2349, 3520, 5230, 7010], 0.9, 6, 0.6)), (0, band(noise(int(0.05 * RATE)), low=3000) * np.exp(-seconds(0.05) * 90) * 0.6)), 1.0, 0.3))
    make("armor", 3, lambda i: layer((0, ring_tone([640 * vary(), 1130, 1870, 2930], 0.35, 17, 0.4)), (0, thud(0.2, 150, 60, 0.6, 0.4))))
    make("slam", 3, lambda i: layer((0, thud(0.8, 120 * vary(), 26, 1.0, 0.8, 900)), (0.02, crumble(0.6, 34, 160, 1500, 0.45)), (0, whoosh(0.4, 120, 1500, 0.06, 0.5))))
    make("shockwave", 2, lambda i: layer((0, thud(0.9, 95, 24, 1.0, 0.4)), (0, whoosh(0.75, 90, 2600, 0.10, 0.7, 0.3))))
    make("launch", 2, lambda i: layer((0, whoosh(0.4, 300, 5200, 0.7, 0.6, 0.2)), (0, thud(0.35, 190, 48, 0.9, 0.6))))
    make("break", 4, lambda i: layer((0, crumble(0.5 * vary(), 46, 350, 3400, 0.8)), (0, thud(0.18, 240, 90, 0.5, 0.5))))

    # Moving and the Flare.
    make("dodge", 4, lambda i: layer((0, whoosh(0.32 * vary(), 260, 3600 * vary(), 0.22, 0.75)), (0.02, whoosh(0.20, 1500, 8000, 0.3, 0.18))))
    make("jump", 3, lambda i: layer((0, whoosh(0.20 * vary(), 250, 2100, 0.3, 0.55)), (0, thud(0.08, 180, 110, 0.25, 0.5))))
    make("land", 3, lambda i: thud(0.15, 130 * vary(), 60, 0.5, 0.7, 700))
    make("step", 5, lambda i: thud(0.07, 120 * vary(), 70, 0.35, 0.9, 1500))
    make("flare", 1, lambda i: room(layer((0, riser(0.5) * 0.8), (0.42, thud(0.9, 140, 30, 1.0, 0.5)), (0.42, chime([62, 69, 74, 81, 86], 0.02, 1.4, 0.36, 1.4)), (0.42, whoosh(0.8, 200, 7000, 0.08, 0.6))), 1.4, 0.4))
    make("flare_ready", 1, lambda i: room(chime([74, 81, 86], 0.05, 0.9, 0.42), 0.8, 0.3))
    make("warn", 2, lambda i: layer((0, ring_tone([311, 330, 622], 0.55, 5, 0.6, 0.02)), (0, whoosh(0.5, 200, 1400, 0.75, 0.35, 0.2))))
    make("thunder", 3, lambda i: room(layer((0, band(noise(int(0.12 * RATE)), low=1500) * np.exp(-seconds(0.12) * 40) * 0.9), (0.01, crumble(0.5, 60, 200, 5200, 0.6)), (0.0, thud(0.8, 110, 28, 0.9, 0.8))), 1.0, 0.35))
    make("boss_arrive", 1, lambda i: room(layer((0, thud(1.4, 90, 24, 1.0, 0.5)), (0.0, taiko(1.8, 1.2) * 0.8), (0.32, taiko(1.8, 1.2) * 0.9), (0.0, strings(36, 1.6, 0.05, 1200).mean(axis=1) * 1.2), (0.0, strings(37, 1.6, 0.2, 1200).mean(axis=1) * 0.9)), 1.8, 0.4))
    make("wave", 1, lambda i: room(layer((0, taiko(1.2, 1.0) * 0.8), (0.16, taiko(1.0, 1.0) * 0.8), (0.32, taiko(1.5, 1.2)), (0.32, crash(1.4) * 0.4)), 1.0, 0.3))

    # Rewards and menus.
    make("glim", 5, lambda i: chime([88 + [0, 2, 4, 7, 9][i], 95 + [0, 2, 4, 7, 9][i]], 0.028, 0.32, 0.36, 0.6))
    make("heal", 1, lambda i: room(layer((0, chime([72, 76, 79, 84], 0.06, 0.8, 0.34, 0.5)), (0, whoosh(0.5, 500, 3000, 0.4, 0.15))), 0.8, 0.3))
    make("win", 1, lambda i: room(layer(*[(k * 0.13, piano(n, 1.4, 0.9).mean(axis=1) * 1.1) for k, n in enumerate([62, 69, 74, 78, 81, 86])], (0.78, crash(2.0) * 0.4), (0.78, choir([62, 66, 69, 74], 1.6).mean(axis=1) * 0.9), (0.78, taiko(1.4, 1.1) * 0.7)), 2.0, 0.35))
    make("lose", 1, lambda i: room(layer(*[(k * 0.26, piano(n, 1.6, 0.6).mean(axis=1) * 1.1) for k, n in enumerate([69, 65, 62, 57])], (0.8, taiko(1.7, 0.7) * 0.6)), 2.2, 0.45))
    make("tap", 3, lambda i: layer((0, ring_tone([2093 * vary(0.98, 1.02), 4186, 6272], 0.09, 48, 0.34)), (0.0, band(noise(int(0.012 * RATE)), low=4000) * 0.12), (0.022, ring_tone([3136], 0.08, 50, 0.16))))
    make("hover", 2, lambda i: ring_tone([2637 * vary(0.99, 1.01), 5274], 0.05, 70, 0.14))
    make("back", 1, lambda i: layer((0, ring_tone([1568, 3136], 0.09, 45, 0.3)), (0.03, ring_tone([1175, 2350], 0.1, 40, 0.28))))
    make("open", 1, lambda i: layer((0, whoosh(0.28, 700, 5200, 0.6, 0.22)), (0.05, chime([81, 88], 0.045, 0.4, 0.26, 0.4))))
    make("buy", 1, lambda i: room(chime([76, 81, 85, 88, 93], 0.05, 0.7, 0.36, 0.7), 0.7, 0.25))
    make("deny", 1, lambda i: layer((0, ring_tone([233, 247, 466], 0.13, 14, 0.45)), (0.11, ring_tone([196, 208, 392], 0.18, 14, 0.45))))
    return fx


LOUDNESS = {"tap": 0.35, "hover": 0.16, "back": 0.35, "open": 0.35, "deny": 0.4, "glim": 0.4, "step": 0.22, "land": 0.4, "jump": 0.45, "dodge": 0.6}


def write_effects():
    folder = OUT / "sfx"
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob("*.wav"):
        old.unlink()
    total = 0
    for name, variants in effects().items():
        peak = LOUDNESS.get(name, 0.62 if name.startswith("swing") else 0.85)
        for i, sound in enumerate(variants):
            sound = band(sound, low=30)
            sound = sound / np.abs(sound).max() * peak
            # Trim the silent end and close with a short fade.
            loud = np.nonzero(np.abs(sound) > 0.0015)[0]
            sound = sound[:loud[-1] + 1]
            fade = min(len(sound), 200)
            sound[-fade:] *= np.linspace(1, 0, fade)
            path = folder / f"{name}_{i + 1}.wav"
            sf.write(path, sound, RATE, subtype="PCM_16")
            total += len(sound)
    print(f"{len(list(folder.glob('*.wav')))} effects, {total / RATE:.1f} s")


# --- The eight looping tracks of the modes ------------------------------------
# One composer, eight settings: key, mode, tempo, progression, palette and drum feel. Every track
# is played by the same instruments as the three older songs, so the game still sounds like one
# game, and every one of them loops: sounds that run past the end wrap round to the start.

SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11],
}

# Each track: tempo, bars, tonic (a low MIDI note), mode, the harmony as scale degrees per bar
# (one chord a bar, cycling), the drum feel, and what is playing.
TRACKS = {
    "main_hub": dict(
        bpm=96, bars=24, root=50, mode="major", feel="warm", seed=11,
        progression=[0, 4, 5, 3, 0, 4, 3, 4],
        colors=dict(piano=0.9, pluck=0.35, bell=0.55, pad=0.8, strings=0.5, bass=0.6, drum=0.35,
                    lead=0.0, choir=0.35, guitar=0.0),
        hall=2.8, loud=0.115, drive=1.05,
    ),
    "idle_lobby": dict(
        bpm=112, bars=24, root=53, mode="lydian", feel="cozy", seed=23,
        progression=[0, 5, 3, 4, 0, 5, 1, 4],
        colors=dict(piano=0.55, pluck=0.9, bell=0.7, pad=0.6, strings=0.25, bass=0.55, drum=0.5,
                    lead=0.0, choir=0.0, guitar=0.3),
        hall=1.9, loud=0.12, drive=1.0,
    ),
    "idle_battle": dict(
        bpm=138, bars=32, root=45, mode="minor", feel="pop", seed=37,
        progression=[0, 0, 5, 6, 0, 3, 5, 4],
        colors=dict(piano=0.3, pluck=0.85, bell=0.4, pad=0.5, strings=0.85, bass=0.9, drum=1.0,
                    lead=0.55, choir=0.2, guitar=0.35),
        hall=1.6, loud=0.135, drive=1.25,
    ),
    "action_crimson": dict(
        bpm=152, bars=32, root=40, mode="minor", feel="drive", seed=53,
        progression=[0, 0, 3, 4, 0, 5, 3, 4],
        colors=dict(piano=0.2, pluck=0.3, bell=0.25, pad=0.6, strings=1.0, bass=1.0, drum=1.0,
                    lead=0.8, choir=0.75, guitar=0.7),
        hall=2.2, loud=0.14, drive=1.4,
    ),
    "action_martial": dict(
        bpm=160, bars=32, root=48, mode="phrygian", feel="march", seed=67,
        progression=[0, 0, 1, 0, 4, 4, 1, 0],
        colors=dict(piano=0.15, pluck=0.55, bell=0.3, pad=0.45, strings=0.7, bass=0.9, drum=1.0,
                    lead=0.85, choir=0.3, guitar=0.85),
        hall=1.7, loud=0.14, drive=1.35,
    ),
    "courtroom": dict(
        bpm=126, bars=32, root=43, mode="dorian", feel="brush", seed=79,
        progression=[0, 2, 5, 4, 0, 6, 2, 4],
        colors=dict(piano=0.95, pluck=0.5, bell=0.6, pad=0.3, strings=0.55, bass=0.95, drum=0.7,
                    lead=0.4, choir=0.0, guitar=0.25),
        hall=2.4, loud=0.115, drive=1.1,
    ),
    "boss_theme": dict(
        bpm=168, bars=24, root=38, mode="phrygian", feel="boss", seed=97,
        progression=[0, 0, 1, 0, 0, 5, 1, 0],
        colors=dict(piano=0.25, pluck=0.2, bell=0.35, pad=0.8, strings=0.9, bass=1.0, drum=1.0,
                    lead=0.7, choir=1.0, guitar=0.6),
        hall=3.2, loud=0.145, drive=1.5,
    ),
    "abyssal_swarm": dict(
        bpm=142, bars=32, root=41, mode="phrygian", feel="tribal", seed=113,
        progression=[0, 1, 0, 6, 0, 1, 5, 6],
        colors=dict(piano=0.15, pluck=0.3, bell=0.5, pad=0.7, strings=0.65, bass=0.95, drum=1.0,
                    lead=0.35, choir=0.9, guitar=0.3),
        hall=3.6, loud=0.135, drive=1.3,
    ),
}

MELODY_RHYTHMS = [
    [(0.0, 1.5), (1.5, 0.5), (2.0, 1.0), (3.0, 1.0)],
    [(0.0, 1.0), (1.0, 0.5), (1.5, 0.5), (2.0, 2.0)],
    [(0.0, 0.5), (0.5, 0.5), (1.0, 1.0), (2.0, 1.0), (3.0, 1.0)],
    [(0.0, 2.0), (2.0, 0.5), (2.5, 0.5), (3.0, 1.0)],
]
MELODY_CONTOURS = [
    [0, 2, 1, 3], [0, 3, 2, 1], [4, 2, 3, 1], [0, 1, 5, 4], [2, 4, 3, 5], [0, 4, 2, 6],
]


def _chord(root, scale, degree, width=3):
    """A triad on a scale degree, in the low-middle of the keyboard."""
    notes = []
    for step in range(width):
        index = degree + step * 2
        notes.append(root + scale[index % 7] + 12 * (index // 7))
    return notes


def _melody(rnd, scale, length_bars):
    """A phrase table per track: a rhythm, a contour, and how high it sits."""
    shape = MELODY_RHYTHMS[rnd.randrange(len(MELODY_RHYTHMS))]
    contour = MELODY_CONTOURS[rnd.randrange(len(MELODY_CONTOURS))]
    octave = 12 * rnd.randrange(1, 3)
    end = rnd.randrange(7)
    return [(beat, 1 + (contour[i % len(contour)] + end) % 7, 12 * (i // 4) + octave, length)
            for i, (beat, length) in enumerate(shape)]


def _drums(song, feel, bars, colors):
    """The kit, by feel. Warm and cosy keep it quiet; the boss and the swarm do not."""
    for bar in range(bars):
        beat = bar * 4
        if feel in ("warm", "cozy"):
            song.add("drum", beat, kick(1.0, 0.5), 0.75)
            if feel == "cozy" or bar % 2 == 1:
                song.add("drum", beat + 2, snare(0.45), 0.35)
            for step in range(8):
                song.add("drum", beat + step * 0.5, hat(), 0.18 + 0.06 * (step % 2 == 0))
            if feel == "cozy" and bar % 4 == 2:
                song.add("drum", beat + 3.5, hat(True), 0.14)
        elif feel == "pop":
            song.add("drum", beat, kick(1.0, 0.8), 0.9)
            song.add("drum", beat + 2.5, kick(0.85, 0.7), 0.6)
            song.add("drum", beat + 1, snare(), 0.7)
            song.add("drum", beat + 3, snare(), 0.7)
            for step in range(8):
                song.add("drum", beat + step * 0.5, hat(), 0.2)
            if bar % 8 == 0:
                song.add("drum", beat, crash(2.0), 0.5)
        elif feel == "drive":
            for step in range(4):
                song.add("drum", beat + step, kick(1.0 - 0.1 * (step % 2), 1.0), 0.95)
            song.add("drum", beat + 1, snare(), 0.85)
            song.add("drum", beat + 3, snare(), 0.85)
            for step in range(16):
                song.add("drum", beat + step * 0.25, hat(), 0.13 + 0.07 * (step % 4 == 0))
            if bar % 8 == 0:
                song.add("drum", beat, crash(2.6), 0.6)
        elif feel == "march":
            for step, force in ((0, 1.0), (1, 0.6), (2, 0.85), (3, 0.6)):
                song.add("drum", beat + step, taiko(1.2, force), 0.85)
            song.add("drum", beat + 3.5, taiko(0.9, 0.5), 0.4)
            song.add("drum", beat + 1, snare(0.9), 0.4)
            song.add("drum", beat + 3, snare(0.9), 0.5)
            if bar % 8 == 7:
                for i in range(6):
                    song.add("drum", beat + 2 + i * 0.16, snare(0.7), 0.3 + i * 0.05)
        elif feel == "brush":
            song.add("drum", beat, kick(0.9, 0.4), 0.6)
            song.add("drum", beat + 2, kick(0.7, 0.4), 0.35)
            song.add("drum", beat + 1, snare(0.35), 0.35)
            song.add("drum", beat + 3, snare(0.35), 0.4)
            for step in range(4):
                song.add("drum", beat + step, hat(True), 0.12)
            for step in range(6, 9):
                song.add("drum", beat + step * 0.5, hat(), 0.08)
        elif feel == "tribal":
            for offset, size, force in ((0, 1.4, 1.0), (1.5, 1.0, 0.6), (2.75, 1.1, 0.75),
                                        (3.0, 1.3, 0.9), (3.5, 0.9, 0.5)):
                song.add("drum", beat + offset, taiko(size, force), 0.8)
            song.add("drum", beat + 2, snare(0.5), 0.25)
            if bar % 4 == 0:
                song.add("drum", beat, crash(2.4), 0.3)
        elif feel == "boss":
            song.add("drum", beat, taiko(1.5, 1.0), 1.0)
            song.add("drum", beat + 1.5, taiko(1.2, 0.7), 0.7)
            song.add("drum", beat + 2, taiko(1.5, 0.95), 0.95)
            song.add("drum", beat + 3.5, taiko(1.1, 0.6), 0.6)
            song.add("drum", beat + 1, snare(1.0), 0.55)
            song.add("drum", beat + 3, snare(1.0), 0.65)
            for step in range(8):
                song.add("drum", beat + step * 0.5, hat(), 0.12)
            if bar % 8 == 0:
                song.add("drum", beat, crash(3.0), 0.7)
                song.add("drum", beat, riser(3.5), 0.25)


def compose_track(cfg):
    """One looping track from a setting: harmony, arpeggio, bass, pads, tune and kit."""
    song = Song(cfg["bpm"], cfg["bars"])
    scale = SCALES[cfg["mode"]]
    root = cfg["root"]
    colors = cfg["colors"]
    progression = cfg["progression"]
    rnd = random.Random(cfg["seed"])
    phrase = _melody(rnd, scale, 4)
    # The tune repeats every four bars, moved by the harmony underneath it.
    for bar in range(cfg["bars"]):
        degree = progression[bar % len(progression)]
        chord = _chord(root, scale, degree)
        beat = bar * 4
        song.add("bass", beat, bass(chord[0] - 12, 1.7, 2.2, 700), 1.0)
        song.add("bass", beat + 2, bass(chord[0] - 12 if bar % 2 == 0 else chord[2] - 12, 1.6, 2.2, 700), 0.8)
        song.add("pad", beat - 0.3, pad([n + 12 for n in chord], 3.6, 1000 + 400 * (degree % 3)), 0.85)
        # Arpeggio: an eighth-note figure over the chord.
        figure = [0, 1, 2, 1, 2, 3, 2, 1] if cfg["bpm"] > 130 else [0, 2, 1, 3, 2, 1, 3, 2]
        for step, index in enumerate(figure):
            note = chord[index % 3] + 12 * (index // 3) + 12
            at = beat + step * 0.5 + rnd.gauss(0, 0.006)
            if colors.get("pluck", 0.0) > 0.0:
                song.add("pluck", at, pluck(note, 0.55, 0.5, 0.996), colors["pluck"] * (0.7 if step % 2 else 1.0))
            if step % 2 == 0 and colors.get("piano", 0.0) > 0.0:
                song.add("piano", at, piano(note - 12, 0.7, 0.3), colors["piano"] * 0.7)
        # Strings and choir hold the harmony in the second half of the loop.
        if bar >= cfg["bars"] // 2 and colors.get("strings", 0.0) > 0.0:
            song.add("strings", beat - 0.1, strings(chord[2] + 12, 3.2, 0.7, 2400), colors["strings"] * 0.5, 0.2)
        if colors.get("choir", 0.0) > 0.0 and bar % 4 == 0:
            song.add("choir", beat, choir([chord[1] + 12, chord[2] + 12], 3.6), colors["choir"] * 0.6)
        if colors.get("guitar", 0.0) > 0.0 and bar % 2 == 1:
            song.add("guitar", beat + 2, guitar(chord[0] + 12, 1.6, bar % 4 == 3), colors["guitar"] * 0.55, -0.25)
        # The tune itself: (beat in four bars, scale step, octave, length).
        if colors.get("lead", 0.0) > 0.0 or colors.get("bell", 0.0) > 0.0:
            for step_beat, note_step, octave, length in phrase:
                at = beat + step_beat + rnd.gauss(0, 0.01)
                note = root + scale[(note_step + degree) % 7] + 12 * (octave + (note_step + degree) // 7)
                if colors.get("lead", 0.0) > 0.0:
                    song.add("lead", at, lead(note + 12, length * song.beat * 0.95), colors["lead"] * 0.55, 0.15)
                if colors.get("bell", 0.0) > 0.0 and step_beat == 0:
                    song.add("bell", at, bell(note + 12, 2.4), colors["bell"] * 0.35, -0.35)
        if bar % 8 == 7 and colors.get("bell", 0.0) > 0.0:
            song.add("bell", beat + 3.0, bell(root + 36, 3.0), colors["bell"] * 0.4, 0.4)
    _drums(song, cfg["feel"], cfg["bars"], colors)
    # A breath of air so the loop never sounds like a box.
    n = song.size
    air = band(noise(n * 2), low=220, high=1400)[n // 2:n // 2 + n]
    # Faded to nothing at both ends, so the seam of the loop is silent rather than a click.
    fade = np.hanning(int(3 * RATE))
    half = len(fade) // 2
    air[:half] *= fade[:half]
    air[-half:] *= fade[half:]
    shift = 0.5 + 0.5 * np.sin(2 * np.pi * 7 * np.arange(n) / n)
    song.add("air", 0, air * shift * 0.05)
    levels = {bus: gain for bus, gain in colors.items() if gain > 0.0}
    levels["air"] = 0.8
    sends = {"piano": 0.35, "pluck": 0.4, "bell": 0.8, "pad": 0.4, "strings": 0.5, "choir": 0.7,
             "lead": 0.5, "guitar": 0.4, "drum": 0.3, "bass": 0.1, "air": 0.5}
    sends = {bus: gain for bus, gain in sends.items() if bus in levels}
    return song.master(levels, sends, hall(cfg["hall"], 1.5, 0.8, 0.03, 1.6), cfg["drive"], cfg["loud"])


def compose_main_hub():
    return compose_track(TRACKS["main_hub"])


def compose_idle_lobby():
    return compose_track(TRACKS["idle_lobby"])


def compose_idle_battle():
    return compose_track(TRACKS["idle_battle"])


def compose_action_crimson():
    return compose_track(TRACKS["action_crimson"])


def compose_action_martial():
    return compose_track(TRACKS["action_martial"])


def compose_courtroom():
    return compose_track(TRACKS["courtroom"])


def compose_boss_theme():
    return compose_track(TRACKS["boss_theme"])


def compose_abyssal_swarm():
    return compose_track(TRACKS["abyssal_swarm"])


SONGS = {"menu": compose_menu, "battle": compose_battle, "boss": compose_boss,
         "main_hub": compose_main_hub, "idle_lobby": compose_idle_lobby, "idle_battle": compose_idle_battle,
         "action_crimson": compose_action_crimson, "action_martial": compose_action_martial,
         "courtroom": compose_courtroom, "boss_theme": compose_boss_theme,
         "abyssal_swarm": compose_abyssal_swarm}
## The mode tracks live in their own folder; the three older songs stay where they were.
BGM = {"main_hub", "idle_lobby", "idle_battle", "action_crimson", "action_martial", "courtroom",
       "boss_theme", "abyssal_swarm"}


def write_song(name):
    mix = SONGS[name]()
    # A couple of milliseconds of silence at the seam, so the loop point can never click.
    edge = max(8, int(0.0015 * RATE))
    ramp = np.linspace(0.0, 1.0, edge)[:, None]
    mix[:edge] *= ramp
    mix[-edge:] *= ramp[::-1]
    path = OUT / ("bgm" if name in BGM else "music") / f"{name}.ogg"
    path.parent.mkdir(parents=True, exist_ok=True)
    # Written in blocks: libsndfile overflows its stack on one huge Vorbis write.
    with sf.SoundFile(path, "w", RATE, 2, format="OGG", subtype="VORBIS", compression_level=0.55) as out:
        for start in range(0, len(mix), 65536):
            out.write(mix[start:start + 65536])
    print(f"{name}: {len(mix) / RATE:.1f} s, peak {np.abs(mix).max():.2f}, rms {np.sqrt((mix ** 2).mean()):.3f}, {path.stat().st_size // 1024} KB, seam {np.abs(mix[0] - mix[-1]).max():.3f}")


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["sfx", *SONGS]
    for item in wanted:
        write_effects() if item == "sfx" else write_song(item)
