#!/usr/bin/env python3
"""Komponiert die Hintergrundmusik und schreibt sie nach assets/audio/music (eigene Stücke, keine fremde Musik).

MP3, weil jeder Browser (auch Safari auf dem iPad) das selbst abspielen kann, siehe scripts/web_music.gd.

Aufruf: python3 tools/build_music.py [Name ...]      (braucht numpy und ffmpeg)

Jedes Stück besteht aus Akkorden, einem Aufbau in Abschnitten und wenigen Instrumenten:
Fläche (pad), Bass, Arpeggio, Melodie (lead) und Schlagzeug.
"""
import os
import subprocess
import sys

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "music")
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
CHORDS = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "m9": (0, 3, 7, 10, 14), "sus": (0, 5, 7)}
rng = np.random.default_rng(1)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def chord(name):
    """'F#m7' -> (Grundton 0..11, Abstände)"""
    k = 2 if len(name) > 1 and name[1] == "#" else 1
    return NAMES[name[:k]], CHORDS[name[k:]]


_tables = {}


def table(shape, harmonics, soft):
    """Wellenform aus Obertönen (ohne Störtöne). soft: dunkler."""
    key = (shape, harmonics, soft)
    if key not in _tables:
        ph = 2 * np.pi * np.arange(2049) / 2048
        y = np.zeros(2049)
        for h in range(1, harmonics + 1):
            if shape == "square" and h % 2 == 0:
                continue
            y += np.sin(h * ph) / h / np.sqrt(1 + (h / soft) ** 4)
        _tables[key] = y / np.max(np.abs(y))
    return _tables[key]


def osc(f, n, shape="saw", bright=20.0, detune=0.0, vib=0.0):
    f = f * 2 ** (detune / 1200)
    if shape == "sine":
        tab = table("saw", 1, 99)
    else:
        tab = table(shape, max(1, min(60, int(14000 / f))), bright)
    t = np.arange(n) / SR
    ph = f * t + rng.random()
    if vib:
        ph += vib * f / 5.5 / (2 * np.pi) * np.sin(2 * np.pi * 5.5 * t) * np.minimum(t / .35, 1)
    x = (ph % 1.0) * 2048
    i = x.astype(int)
    fr = x - i
    return tab[i] * (1 - fr) + tab[i + 1] * fr


def adsr(n, a, d, s, r):
    """Hüllkurve über n Samples, r (Sekunden) liegt am Ende"""
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1) * (s + (1 - s) * np.exp(-np.maximum(t - a, 0) / d))
    k = min(int(r * SR), n)
    if k:
        e[-k:] *= np.linspace(1, 0, k) ** 1.5
    return e


def lowpass(x, fc, order=2):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / fc) ** (2 * order)), len(x))


def highpass(x, fc, order=2):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), .1)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (fc / f) ** (2 * order)), len(x))


# ------------------------------------------------------------------ Schlagzeug

def _kick(punch=1.0):
    t = np.arange(int(SR * .32)) / SR
    ph = 47 * t + 115 / 34 * (1 - np.exp(-t * 34))
    y = np.sin(2 * np.pi * ph) * np.exp(-t * 9)
    y[:200] += punch * .4 * rng.standard_normal(200) * np.linspace(1, 0, 200)
    y[-400:] *= np.linspace(1, 0, 400)
    return np.tanh(y * 1.6)


def _snare(tone=190, size=.22):
    t = np.arange(int(SR * size * 1.6)) / SR
    y = .55 * np.sin(2 * np.pi * tone * t) * np.exp(-t * 26) + highpass(rng.standard_normal(len(t)), 1300) * np.exp(-t / size * 4.2) * .55
    y[-300:] *= np.linspace(1, 0, 300)
    return y


def _clap():
    t = np.arange(int(SR * .26)) / SR
    e = sum(np.exp(-np.maximum(t - d, 0) * 190) * (t >= d) for d in (0, .011, .023)) + 1.1 * np.exp(-np.maximum(t - .032, 0) * 20) * (t >= .032)
    y = highpass(lowpass(rng.standard_normal(len(t)), 5200), 850) * e * .5
    y[-300:] *= np.linspace(1, 0, 300)
    return y


def _hat(decay):
    t = np.arange(int(SR * min(decay * 6, .4))) / SR
    y = highpass(rng.standard_normal(len(t)), 7200, 3) * np.exp(-t / decay) * .4
    y[-100:] *= np.linspace(1, 0, 100)
    return y


DRUMS = {"k": _kick(), "s": _snare(), "S": _snare(165, .34), "c": _clap(), "h": _hat(.022), "o": _hat(.085), "r": _snare(330, .06) * .6}


# ------------------------------------------------------------------ Stück

class Song:
    def __init__(self, bpm, bars, swing=0.0):
        self.beat = 60 / bpm
        self.swing = swing
        self.n = int((bars * 4 * self.beat + 3.0) * SR)
        self.bars = bars
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))       # geht in den Hall
        self.pumped = np.zeros((2, self.n))    # wird von der Bassdrum weggedrückt
        self.kicks = []

    def at(self, bar, step):
        """Zeitpunkt in Sekunden, step in Sechzehnteln (mit Swing)"""
        s = step + (self.swing if int(step) % 2 == 1 else 0.0)
        return (bar * 4 + s / 4) * self.beat

    def add(self, x, t, gain=1.0, pan=0.0, wet=0.0, pump=False):
        i = int(t * SR)
        m = min(len(x), self.n - i)
        if m <= 0:
            return
        l, r = np.cos((pan + 1) * np.pi / 4) * 1.41, np.sin((pan + 1) * np.pi / 4) * 1.41
        bus = self.pumped if pump else self.dry
        for c, g in ((0, l), (1, r)):
            bus[c, i:i + m] += x[:m] * gain * g
            if wet:
                self.wet[c, i:i + m] += x[:m] * gain * g * wet

    def drums(self, bar, gain=1.0, **patterns):
        """Muster aus 16 Zeichen: x = Schlag, o = leise, . = Pause"""
        for name, pat in patterns.items():
            for st, ch in enumerate(pat):
                if ch == ".":
                    continue
                t = self.at(bar, st)
                v = 1.0 if ch == "x" else .45
                if name == "k":
                    self.kicks.append(t)
                pan = {"h": .22, "o": -.2, "r": .35}.get(name, 0)
                self.add(DRUMS[name], t, v * gain * {"k": .85, "s": .55, "S": .6, "c": .55, "h": .34, "o": .3, "r": .4}[name], pan, {"k": 0, "h": .03, "o": .05}.get(name, .22))

    def pad(self, bar, name, bars=1, gain=.09, bright=5.0, octave=4):
        root, iv = chord(name)
        n = int(bars * 4 * self.beat * SR * 1.06)
        env = adsr(n, .25, 2.0, .85, .3)
        base = 12 * (octave + 1)
        for k, i in enumerate(iv):
            m = base + root + i
            if m > base + 14:
                m -= 12
            for d, p in ((-9, -.8), (8, .8), (0, 0)):
                self.add(osc(hz(m), n, "saw", bright, d) * env, self.at(bar, 0), gain, p, .45, True)

    def keys(self, bar, step, name, length, gain=.16, octave=4):
        """E-Piano: weicher Anschlag, für ruhige Stücke"""
        root, iv = chord(name)
        n = int(length / 4 * self.beat * SR) + int(.25 * SR)
        t = np.arange(n) / SR
        for k, i in enumerate(iv):
            f = hz(12 * (octave + 1) + root + i - (12 if root > 7 else 0))
            y = np.sin(2 * np.pi * f * t + 1.1 * np.exp(-t * 5) * np.sin(2 * np.pi * f * t) + .25 * np.exp(-t * 18) * np.sin(2 * np.pi * 7 * f * t))
            y *= np.exp(-t * 1.5) * adsr(n, .004, 9, 1, .2) * (1 + .12 * np.sin(2 * np.pi * 4.2 * t))
            self.add(y, self.at(bar, step) + k * .007, gain, (-.4, .4, -.15, .2, 0)[k % 5], .3)

    def bass(self, bar, step, midi, length, gain=.34, bright=6.0, shape="saw"):
        n = int(length / 4 * self.beat * SR)
        y = .7 * osc(hz(midi), n, shape, bright) * adsr(n, .004, .16, .45, .02) + .7 * osc(hz(midi), n, "sine") * adsr(n, .004, .8, .75, .02)
        self.add(np.tanh(y * 1.3), self.at(bar, step), gain, 0, 0, True)

    def pluck(self, bar, step, midi, length=1.6, gain=.13, pan=0.0, bright=9.0, shape="saw", wet=.35):
        n = int(max(length / 4 * self.beat, .12) * SR)
        hi = osc(hz(midi), n, shape, bright * 2.2)
        lo = osc(hz(midi), n, shape, bright * .5, 6)
        t = np.arange(n) / SR
        y = (hi * np.exp(-t * 17) + lo * .8) * adsr(n, .003, .16, .22, .05)
        t0 = self.at(bar, step)
        self.add(y, t0, gain, pan, wet)
        for k in (1, 2):                       # Echo auf punktierten Achteln
            self.add(y, t0 + k * .75 * self.beat, gain * .34 ** k * 1.1, -pan if k % 2 else pan, wet)

    def lead(self, bar, step, midi, length, gain=.17, bright=8.0, shape="saw"):
        n = int(length / 4 * self.beat * SR * .97) + int(.05 * SR)
        y = sum(osc(hz(midi), n, shape, bright, d, .011) for d in (-7, 7)) * .5 + .25 * osc(hz(midi - 12), n, "square", 5, 0, .011)
        y *= adsr(n, .018, .5, .7, .09)
        t0 = self.at(bar, step)
        self.add(y, t0, gain, .08, .5)
        self.add(y, t0 + .75 * self.beat, gain * .26, -.55, .4)

    def melody(self, bar, notes, **kw):
        """notes: [(Sechzehntel ab Takt, Tonhöhe, Länge), ...]"""
        for st, m, ln in notes:
            self.lead(bar + int(st // 16), st % 16, m, ln, **kw)

    def riser(self, bar, bars=1, gain=.1):
        n = int(bars * 4 * self.beat * SR)
        t = np.linspace(0, 1, n)
        x = rng.standard_normal(n)
        self.add((highpass(x, 5000) * t ** 2 + lowpass(highpass(x, 900), 3500) * t ** 3) * .8, self.at(bar, 0), gain, 0, .4)

    def crash(self, bar, gain=.16):
        t = np.arange(int(SR * 1.8)) / SR
        self.add(highpass(rng.standard_normal(len(t)), 4200) * np.exp(-t * 2.6), self.at(bar, 0), gain, 0, .4)

    def mix(self, pump=.55, hall=1.7, hall_gain=.32):
        duck = np.ones(self.n)
        shape = 1 - pump * np.exp(-np.arange(int(.32 * SR)) / SR * 9)
        for t in self.kicks:
            i = int(t * SR)
            m = min(len(shape), self.n - i)
            if m > 0:
                duck[i:i + m] = np.minimum(duck[i:i + m], shape[:m])
        y = self.dry + self.pumped * duck
        k = int(hall * SR)
        size = 1 << (self.n + k - 1).bit_length()
        for c in range(2):
            ir = highpass(lowpass(rng.standard_normal(k), 5200), 260) * np.exp(-np.arange(k) / SR * 6.9 / hall)
            ir /= np.sqrt(np.sum(ir ** 2))
            y[c] += hall_gain * np.fft.irfft(np.fft.rfft(self.wet[c], size) * np.fft.rfft(ir, size), size)[:self.n]
        y = np.array([highpass(c, 32) for c in y])
        y *= .17 / np.sqrt(np.mean(y ** 2))
        y = np.tanh(y * 1.15) / 1.15           # Spitzen weich begrenzen
        k = int(2.5 * SR)
        y[:, -k:] *= np.linspace(1, 0, k) ** 1.5
        return np.clip(y * .92, -1, 1)


def root_low(name, octave=2):
    r = chord(name)[0]
    m = 12 * (octave + 1) + r
    return m - 12 if r >= 9 else m             # A, A#, B eine Oktave tiefer


def arp_notes(name, octave=5):
    r, iv = chord(name)
    b = 12 * (octave + 1) + r - (12 if r > 6 else 0)
    a = [b + i for i in iv[:3]]
    return [a[0], a[1], a[2], a[0] + 12, a[2], a[1], a[2], a[0] + 12]


# ------------------------------------------------------------------ Die Stücke

def neon_boulevard():
    """Synthwave zum Cruisen, a-Moll, 100 bpm"""
    s = Song(100, 40)
    prog = ["Am", "F", "C", "G"]
    alt = ["F", "G", "Am", "Em"]
    hook = [(0, 76, 6), (6, 74, 2), (8, 72, 6), (14, 74, 2), (16, 72, 8), (24, 69, 6), (32, 76, 6), (38, 79, 2), (40, 76, 6), (46, 74, 2), (48, 74, 12)]
    hook2 = [(0, 81, 6), (6, 79, 2), (8, 76, 8), (16, 77, 6), (22, 76, 2), (24, 72, 8), (32, 79, 6), (38, 76, 2), (40, 72, 6), (46, 74, 2), (48, 71, 6), (54, 74, 8)]
    bridge = [(0, 69, 8), (8, 72, 8), (16, 71, 8), (24, 74, 8), (32, 72, 8), (40, 76, 8), (48, 79, 12)]
    for b in range(40):
        c = (alt if 24 <= b < 32 else prog)[b % 4]
        s.pad(b, c, gain=.075, bright=4 if b < 4 else 6)
        if b >= 4 and b < 38:
            r = root_low(c)
            for st in range(0, 16, 2):
                s.bass(b, st, r + (12 if st in (6, 14) else 0), 1.8)
        if b < 8 or 16 <= b < 36:
            for st in range(16):
                s.pluck(b, st, arp_notes(c)[st % 8], gain=.05 if st % 4 else .07, pan=.5 if st % 2 else -.5)
        if 4 <= b < 38:
            s.drums(b, k="x.......x.....o." if b < 8 else "x.....x.x.......", h="x.o.x.o.x.o.x.o.")
        if 8 <= b < 38 and not 24 <= b < 28:
            s.drums(b, S="....x.......x...")
        if b in (15, 23, 31):
            s.drums(b, r="............x.xx")
            s.riser(b)
        if b in (8, 16, 24, 32):
            s.crash(b)
    s.melody(8, hook)
    s.melody(12, hook)
    s.melody(16, hook2)
    s.melody(20, hook)
    s.melody(24, bridge, gain=.14)
    s.melody(28, bridge, gain=.16)
    s.melody(32, hook2)
    return s.mix()


def wuestenmond():
    """Ruhig, nächtliche Wüste, d-Moll, 82 bpm mit Swing"""
    s = Song(82, 32, swing=.28)
    prog = ["Dm9", "Gm7", "A#maj7", "Am7"]
    mel = [(4, 77, 4), (8, 76, 2), (10, 74, 6), (20, 74, 4), (24, 70, 8), (36, 74, 4), (40, 72, 2), (42, 69, 6), (50, 72, 4), (54, 76, 8)]
    mel2 = [(0, 81, 6), (6, 77, 4), (12, 76, 4), (16, 74, 10), (32, 77, 6), (38, 74, 4), (44, 72, 4), (48, 69, 6), (56, 67, 6)]
    for b in range(32):
        c = prog[b % 4]
        s.keys(b, 0, c, 9)
        s.keys(b, 10, c, 5, gain=.10)
        s.pad(b, c, gain=.022, bright=3)
        if b >= 4:
            r = root_low(c)
            for st, m, ln in ((0, r, 5), (6, r + 7, 2), (8, r + 12, 3), (11, r + 7, 3), (14, r, 2)):
                s.bass(b, st, m, ln, gain=.27, bright=2.5)
            s.drums(b, .8, k="x......o..x.....", s="....x.......x...", h="x.xox.xox.xox.xo")
        if b % 8 == 7 and b > 4:
            s.drums(b, .7, r="..........o.x.oo")
    for start, m in ((8, mel), (12, mel2), (20, mel), (24, mel2)):
        for st, note, ln in m:
            s.pluck(start + st // 16, st % 16, note, ln * 1.2, gain=.15, pan=.15, bright=4, shape="square", wet=.6)
    return s.mix(pump=.22, hall=2.4, hall_gain=.38)


def jackpot():
    """Funkiger House für die Stadt, g-Moll, 118 bpm"""
    s = Song(118, 48)
    prog = ["Gm7", "Cm7", "D#maj7", "F"]
    mel = [(0, 74, 3), (3, 77, 3), (6, 79, 4), (12, 77, 2), (14, 74, 2), (16, 75, 3), (19, 74, 3), (22, 72, 6), (32, 70, 3), (35, 74, 3), (38, 77, 4), (44, 79, 2), (46, 77, 2), (48, 81, 6), (54, 77, 8)]
    for b in range(48):
        c = prog[b % 4]
        full = 8 <= b < 24 or 28 <= b < 46
        if b < 46:
            for st, ln in ((2, 1.6), (6, 1.6), (9, 1.2), (12, 2.5)) if b % 2 else ((0, 1.6), (3, 1.4), (6, 2.4), (11, 1.2), (14, 1.6)):
                s.keys(b, st, c, ln, gain=.12)
        s.pad(b, c, gain=.05 if full else .06, bright=4 if full else 3)
        if b >= 4 and not 24 <= b < 26:
            r = root_low(c)
            for st, d, ln in ((0, 0, 2), (3, 0, 1.4), (6, 12, 1.6), (8, 0, 1.6), (10, 7, 1.4), (11, 10, 1.2), (14, 12, 1.6)):
                s.bass(b, st, r + d, ln, gain=.33, bright=7, shape="square")
        if b < 46 and not 24 <= b < 28:
            s.drums(b, k="x...x...x...x...", o="..x...x...x...x.")
        if full:
            s.drums(b, c="....x.......x...", h="xoxoxoxoxoxoxoxo")
        if b in (7, 27, 35):
            s.riser(b)
            s.drums(b, r="........x.x.xxxx")
        if b in (8, 28, 36):
            s.crash(b)
    for start in (12, 16, 20, 28, 32, 40):
        for st, note, ln in mel:
            s.pluck(start + st // 16, st % 16, note + (12 if start == 40 else 0), ln * 1.4, gain=.17, pan=-.1, bright=10, shape="square")
    return s.mix(pump=.6)


def vollgas():
    """Rennen und Verfolgungsjagd, e-Moll, 140 bpm"""
    s = Song(140, 48)
    prog = ["Em", "Em", "C", "D"]
    alt = ["Am", "C", "G", "B"]
    mel = [(0, 83, 6), (6, 81, 2), (8, 79, 4), (12, 78, 4), (16, 76, 12), (32, 79, 6), (38, 78, 2), (40, 76, 4), (44, 79, 4), (48, 78, 8), (56, 81, 8)]
    mel2 = [(0, 84, 6), (6, 83, 2), (8, 81, 8), (16, 79, 6), (22, 76, 2), (24, 84, 8), (32, 83, 6), (38, 81, 2), (40, 79, 8), (48, 78, 6), (54, 75, 2), (56, 83, 8)]
    for b in range(48):
        c = (alt if 24 <= b < 32 else prog)[b % 4]
        r = root_low(c)
        if b < 46:
            for st in range(16):                                # treibender Sechzehntel-Bass
                if st % 4 == 0 and b >= 8:
                    continue
                s.bass(b, st, r + (12 if st in (7, 15) else 0), .9, gain=.32 if st % 4 == 2 else .25, bright=9)
        s.pad(b, c, gain=.05 if b >= 8 else .035, bright=7)
        if 4 <= b < 46:
            s.drums(b, k="x...x...x...x..." if b % 4 != 3 else "x...x...x..xx.x.", h="xoxoxoxoxoxoxoxo")
        if 8 <= b < 46 and b != 23:
            s.drums(b, S="....x.......x...", o="..x...x...x...x.")
        if 16 <= b < 24 or 32 <= b < 46:
            for st in range(16):
                s.pluck(b, st, arp_notes(c)[(st * 3) % 8], 1.1, gain=.05, pan=.6 if st % 2 else -.6, bright=12)
        if b in (7, 23, 31):
            s.riser(b, gain=.13)
            s.drums(b, r="x.x.x.x.xxxxxxxx")
        if b in (8, 16, 24, 32, 40):
            s.crash(b, .18)
    for start, m in ((8, mel), (12, mel), (16, mel), (20, mel), (24, mel2), (28, mel2), (32, mel), (36, mel), (40, mel)):
        s.melody(start, m, gain=.15, bright=11)
    return s.mix(pump=.6, hall=1.2, hall_gain=.24)


SONGS = {"neon_boulevard": neon_boulevard, "wuestenmond": wuestenmond, "jackpot": jackpot, "vollgas": vollgas}


def main():
    global rng
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or SONGS:
        rng = np.random.default_rng(7)
        y = SONGS[name]()
        pcm = (y.T * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libmp3lame", "-b:a", "112k", os.path.join(OUT, name + ".mp3")], input=pcm, check=True)
        print(f"{name}: {y.shape[1] / SR:.0f} s, Spitze {np.max(np.abs(y)):.2f}, rms {np.sqrt(np.mean(y ** 2)):.3f}")


if __name__ == "__main__":
    main()
