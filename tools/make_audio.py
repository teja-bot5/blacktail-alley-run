#!/usr/bin/env python3
"""Renders every sound in assets/audio from scratch (numpy + scipy + ffmpeg).
No samples, no licences. Music is three loop-locked stems in raga Hindolam:
base (bass, tabla, drone), lead (plucked veena, flute), drive (dhol, claps)."""
import os, subprocess, tempfile
import numpy as np
from scipy.signal import lfilter, butter, fftconvolve
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
T = lambda s: np.arange(int(s * SR)) / SR
noise = lambda s: rng.uniform(-1, 1, int(s * SR))
def lp(x, f): b, a = butter(2, f / (SR / 2)); return lfilter(b, a, x)
def hp(x, f): b, a = butter(2, f / (SR / 2), "high"); return lfilter(b, a, x)
def bp(x, lo, hi): b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], "band"); return lfilter(b, a, x)
def sweep(f): return np.sin(2 * np.pi * np.cumsum(f) / SR)

def save(name, x, peak, q=4):
    x = np.asarray(x); x = x / (np.abs(x).max() + 1e-9) * peak
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f.name, "-c:a", "libvorbis", "-q:a", str(q), os.path.join(OUT, name + ".ogg")], check=True)

def pluck(f, dur, bright=0.5, damp=0.996, bend=0.0):
    """Karplus-Strong string; `bend` slides up into the note (gamaka)."""
    n = int(dur * SR * 1.1); N = max(2, int(SR / f - 0.5))
    x = np.zeros(n); x[:N] = lp(rng.uniform(-1, 1, N), 1500 + 9000 * bright)
    a = np.zeros(N + 2); a[0] = 1; a[N] = -damp / 2; a[N + 1] = -damp / 2
    y = lfilter([1], a, x)
    m = int(dur * SR); t = np.arange(m) / SR
    semis = -bend * np.exp(-t * 16) + (0.12 * np.sin(2 * np.pi * 5.6 * t) * np.clip(t * 2.5 - .3, 0, 1) if bend else 0)
    y = np.interp(np.cumsum(2 ** (semis / 12) * np.ones(m)), np.arange(n), y)
    return y * np.minimum(1, (m - np.arange(m)) / 1500)

# ------------------------------------------------ sound effects
def fx():
    for i in range(3):
        t = T(.06); save(f"step{i}", bp(noise(.06), 500 + 260 * i, 2400 + 500 * i) * np.exp(-t * 95) + .5 * np.sin(2 * np.pi * (170 + 20 * i) * t) * np.exp(-t * 90), .5)
    t = T(.22); save("jump", bp(noise(.22), 700, 4200) * np.sin(np.pi * t / .22) ** 2 * .7 + .35 * sweep(280 + 900 * t) * np.exp(-t * 16), .55)
    t = T(.30); save("flip", bp(noise(.30), 900, 6500) * (np.sin(np.pi * t / .15) ** 2) * np.exp(-t * 4) + .4 * sweep(420 + 1500 * t) * np.exp(-t * 11), .55)
    t = T(.20); save("land", sweep(125 * np.exp(-t * 11) + 48) * np.exp(-t * 22) + .35 * lp(noise(.2), 1700) * np.exp(-t * 34), .75)
    t = T(.5);  save("slide", bp(noise(.5), 500, 3000) * np.minimum(1, t * 30) * np.exp(-t * 5), .4)
    t = T(.42); save("fish", (np.sin(2 * np.pi * 1174.7 * t) + .5 * np.sin(2 * np.pi * 2349.3 * t) + .22 * np.sin(2 * np.pi * 3524 * t)) * np.exp(-t * 17) * np.minimum(1, t * 900), .5)
    a = np.zeros(int(.9 * SR))
    for k, f in enumerate([587.3, 698.5, 880, 1174.7]):
        s = int(k * .075 * SR); tt = T(.5); a[s:s + len(tt)] += np.sin(2 * np.pi * f * tt + 1.2 * np.sin(2 * np.pi * f * 2 * tt) * np.exp(-tt * 9)) * np.exp(-tt * 7)
    save("milk", a, .55)
    t = T(.42); save("hit", sweep(210 * np.exp(-t * 9) + 45) * np.exp(-t * 11) + .8 * bp(noise(.42), 300, 3600) * np.exp(-t * 26), .85)
    t = T(.65); x = sweep(160 * np.exp(-t * 10) + 42) * np.exp(-t * 9) + .9 * bp(noise(.65), 400, 6000) * np.exp(-t * 14)
    for k in range(9):
        s = int(rng.uniform(.04, .4) * SR); tt = T(.07); x[s:s + len(tt)] += .5 * np.sin(2 * np.pi * rng.uniform(700, 2300) * tt) * np.exp(-tt * 60)
    save("smash", x, .85)
    t = T(.55); save("boing", sweep(150 + 460 * (1 - np.exp(-t * 6)) + 42 * np.sin(2 * np.pi * 17 * t) * np.exp(-t * 6)) * np.exp(-t * 5.5) + .3 * pluck(220, .55, .9), .65)
    t = T(.28); save("close", bp(noise(.28), 1800, 9000) * np.exp(-((t - .07) / .05) ** 2) + .4 * np.sin(2 * np.pi * 1760 * t) * np.exp(-t * 20), .5)
    d = 1.1; t = T(d); save("zoom", sweep(130 + 900 * (t / d) ** 2) * np.minimum(1, t * 6) * np.exp(-np.clip(t - .75, 0, 1) * 9) * .5 + bp(noise(d), 900, 7000) * (t / d) ** 2 * np.exp(-np.clip(t - .75, 0, 1) * 12), .7)
    a = np.zeros(int(1.5 * SR))
    for k, f in enumerate([587.3, 784, 932.3, 1174.7, 1174.7]):
        p = pluck(f, .8, .8); s = int([0, .11, .22, .36, .5][k] * SR); a[s:s + len(p)] += p
    save("mission", a, .65)
    t = T(.07); save("tap", np.sin(2 * np.pi * 420 * t) * np.exp(-t * 70) + .3 * noise(.07) * np.exp(-t * 160), .5)
    a = np.zeros(int(2.0 * SR))
    for k, f in enumerate([293.7, 261.6, 233.1, 146.8]):
        s = int(k * .24 * SR); p = pluck(f, 1.2, .5, bend=1.0)[:len(a) - s]; a[s:s + len(p)] += p
    save("over", a, .7)
    a = np.zeros(int(.9 * SR))
    for k in range(16):
        s = int((k * .045 + rng.uniform(0, .02)) * SR); tt = T(.05); a[s:s + len(tt)] += bp(noise(.05), 500, 2800) * np.exp(-tt * 70) * np.exp(-k * .12)
    save("flap", a, .45)

def ambience():
    d, f = 12.0, 1.0; n = int((d + f) * SR); x = np.zeros((n, 2)); t = np.arange(n) / SR
    for c in range(2):
        x[:, c] = lp(rng.uniform(-1, 1, n), 420) * (.7 + .3 * np.sin(2 * np.pi * t / 6 + c)) * .5 + bp(rng.uniform(-1, 1, n), 90, 240) * .5
    for _ in range(9):                                   # birds
        s = int(rng.uniform(.5, d - 1) * SR); pan = rng.uniform(.2, .8); base = rng.uniform(2300, 3400)
        for k in range(rng.integers(2, 5)):
            tt = T(.09); y = sweep(base + 900 * np.sin(np.pi * tt / .09)) * np.sin(np.pi * tt / .09) * .035; i = s + int(k * .13 * SR)
            x[i:i + len(tt), 0] += y * (1 - pan); x[i:i + len(tt), 1] += y * pan
    for s, f0 in [(3.2, 392), (8.4, 330)]:               # far-off horns
        tt = T(.32); y = lp(np.sign(np.sin(2 * np.pi * f0 * tt)) + np.sign(np.sin(2 * np.pi * f0 * 1.26 * tt)), 900) * np.sin(np.pi * tt / .32) ** 2 * .014; i = int(s * SR); x[i:i + len(tt)] += y[:, None]
    k = int(f * SR); r = np.linspace(0, 1, k)[:, None]; x[:k] = x[:k] * np.sqrt(r) + x[-k:] * np.sqrt(1 - r)
    save("ambience", x[:-k], .5, 3)

# ------------------------------------------------ music
BPM = 112.0; B = 60 / BPM; BARS = 16; N = int(BARS * 4 * B * SR)
SA = 146.83; DEG = [0, 3, 5, 8, 10]      # Hindolam: S G2 M1 D1 N2
def note(d): return SA * 2 ** ((DEG[d % 5] + 12 * (d // 5)) / 12)

class Mix:
    def __init__(self): self.b = np.zeros((N + 5 * SR, 2))
    def add(self, beat, y, g=1.0, pan=.5):
        i = int(beat * B * SR); y = y[:len(self.b) - i] * g
        self.b[i:i + len(y), 0] += y * np.cos(pan * np.pi / 2) * 1.41; self.b[i:i + len(y), 1] += y * np.sin(pan * np.pi / 2) * 1.41
    def done(self, wet=.16):
        t = T(1.3); out = np.zeros_like(self.b)
        for c in range(2):
            ir = lp(rng.uniform(-1, 1, len(t)), 4200) * np.exp(-t * 5.0); ir /= np.sqrt((ir ** 2).sum())
            out[:, c] = self.b[:, c] + wet * fftconvolve(self.b[:, c], ir)[:len(self.b)]
        out[:len(out) - N] += out[N:].copy()             # wrap the tail: seamless loop
        return np.tanh(out[:N] * .9)

def dha(g=1): t = T(.42); return g * (sweep(92 + 60 * np.exp(-t * 26) + 22 * np.sin(np.pi * np.minimum(t / .3, 1))) * np.exp(-t * 8) + .35 * np.sin(2 * np.pi * 587 * t) * np.exp(-t * 30))
def na(g=1): t = T(.2); return g * (np.sin(2 * np.pi * 587.3 * t) + .6 * np.sin(2 * np.pi * 1180 * t) + .3 * np.sin(2 * np.pi * 1762 * t)) * np.exp(-t * 26) * .5 + .15 * g * hp(noise(.2), 3000) * np.exp(-t * 90)
def tik(g=1): t = T(.07); return g * bp(noise(.07), 900, 4200) * np.exp(-t * 75) * .8
def dhol(g=1): t = T(.35); return g * (sweep(68 + 110 * np.exp(-t * 32)) * np.exp(-t * 9) + .35 * bp(noise(.35), 200, 1800) * np.exp(-t * 34))
def clap(g=1):
    t = T(.22); e = sum(np.exp(-np.clip(t - d, 0, 9) * 60) * (t >= d) for d in (0, .011, .023)); return g * bp(noise(.22), 900, 5200) * e * .6
def shake(g=1): t = T(.06); return g * hp(noise(.06), 6000) * np.sin(np.pi * t / .06) * .35

def bass(d, beats):
    f = note(d) / 2; t = T(beats * B * .95)
    y = np.tanh(2.2 * (np.sin(2 * np.pi * f * t) + .35 * np.sin(4 * np.pi * f * t)) * np.exp(-t * 2.4)) * np.minimum(1, t * 250)
    return y * np.minimum(1, (len(t) - np.arange(len(t))) / 900)

def flute(d, beats):
    f = note(d); t = T(beats * B); v = 1 + .006 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t * 3 - .4, 0, 1) - .03 * np.exp(-t * 24)
    e = np.minimum(1, t * 11) * np.minimum(1, (t[-1] - t) * 9)
    return (sweep(f * v) + .22 * sweep(2 * f * v) + .05 * bp(rng.uniform(-1, 1, len(t)), f, f * 3.5)) * e

def music():
    base, lead, drive = Mix(), Mix(), Mix()
    roots = [0, 0, 2, 0, 0, 3, 4, 0] * 2
    riff = [(0, 0, .75), (.75, 0, .5), (1.5, 5, .5), (2, 0, .5), (2.5, 4, .5), (3, 2, .5), (3.5, 1, .5)]
    for bar in range(BARS):
        o = bar * 4; r = roots[bar]
        for p, d, l in riff: base.add(o + p, bass(d if r == 0 else r + (5 if d == 5 else 0), l), .36)
        for p, f, g in [(0, dha, 1), (.5, tik, .5), (.75, tik, .4), (1, na, .8), (1.5, dha, .7), (2, na, .6), (2.25, tik, .5), (2.5, dha, .85), (3, na, .9), (3.5, tik, .6), (3.75, na, .4)]:
            base.add(o + p, f(g), .5, .42 if f is dha else .6)
        if bar % 4 == 3:
            for k in range(6): base.add(o + 2.5 + k * .25, na(.4 + .1 * k) if k % 2 else tik(.6), .5, .6)
        for k, d in enumerate([-3, 0, 0, -5]): base.add(o + k, pluck(note(d), 4.0, .35, .9985), .085, .3 + .13 * k)
        for k in range(8): base.add(o + k * .5, shake(.6 if k % 2 else .3), .5, .7)
        for k in range(16): drive.add(o + k * .25, shake(1 if k % 4 == 2 else .55), .55, .3)
        for p, g in [(0, 1), (.75, .7), (1.5, .9), (2, .6), (2.75, .8), (3.25, .6)]: drive.add(o + p, dhol(g), .75, .5)
        for p in (1, 3): drive.add(o + p, clap(), .6, .56)
    A = [(0, 5, 1), (1, 6, .5), (1.5, 7, 1), (2.5, 6, .5), (3, 5, 1), (4, 4, .5), (4.5, 5, 1.5), (6, 3, .5), (6.5, 4, .5), (7, 5, 1)]
    C = [(0, 7, .75), (.75, 8, .75), (1.5, 7, .5), (2, 6, 1), (3, 5, .5), (3.5, 6, .5), (4, 7, 1), (5, 5, .5), (5.5, 4, .5), (6, 5, 2)]
    D = [(0, 10, 1), (1, 9, .5), (1.5, 8, .5), (2, 7, 1), (3, 8, .5), (3.5, 9, .5), (4, 8, 1), (5, 7, .5), (5.5, 6, .5), (6, 5, 2)]
    for start, ph in [(0, A), (8, C), (16, A), (24, D), (40, C), (56, D)]:
        for p, d, l in ph: lead.add(start + p, pluck(note(d), max(l * B * 1.7, .4), .75, .997, 1.2 if l >= 1 else .5), .62, .4)
    for p, d, l in [(32, 7, 2), (34, 8, 1), (35, 7, 1), (36, 5, 3), (39, 6, 1), (48, 10, 2), (50, 9, 1), (51, 8, 1), (52, 7, 3), (55, 8, 1)]:
        lead.add(p, flute(d, l), .20, .62)
    for bar in range(1, BARS, 2):                          # answering off-beat plucks
        for p, d in [(2.5, 10), (2.75, 9), (3.25, 8)]: lead.add(bar * 4 + p, pluck(note(d), .4, .9), .22, .75)
    save("music_base", base.done(), .72, 4); save("music_lead", lead.done(.24), .62, 4); save("music_drive", drive.done(.1), .70, 4)

if __name__ == "__main__":
    fx(); ambience(); music()
