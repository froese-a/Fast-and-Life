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
PAN = {"h": .22, "o": -.2, "r": .35}
LEVEL = {"k": .85, "s": .55, "S": .6, "c": .55, "h": .34, "o": .3, "r": .4}
WET = {"k": 0, "h": .03, "o": .05}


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
                self.hit(name, t, v * gain)

    def hit(self, name, t, gain=1.0):
        self.add(DRUMS[name], t, gain * LEVEL[name], PAN.get(name, 0), WET.get(name, .22))

    def roll(self, bar, step, length, count, name="h", gain=.8):
        """Wirbel: count Schläge auf length Sechzehnteln, wird lauter"""
        for k in range(count):
            self.hit(name, self.at(bar, 0) + (step + length * k / count) / 4 * self.beat, gain * (.45 + .55 * k / count))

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

    def sub(self, bar, step, midi, length, gain=.5, drive=2.2, slide=None):
        """808-Bass: tiefer Sinus, leicht verzerrt (damit ihn auch kleine Lautsprecher zeigen).
        slide: Tonhöhe, zu der er in der zweiten Hälfte gleitet"""
        n = int(length / 4 * self.beat * SR)
        t = np.arange(n) / SR
        m = np.full(n, float(midi))
        if slide is not None:
            m += (slide - midi) * np.clip((np.arange(n) / n - .5) / .15, 0, 1)
        f = hz(m) * (1 + 1.5 * np.exp(-t * 60))
        y = np.tanh(np.sin(2 * np.pi * np.cumsum(f) / SR) * drive) * adsr(n, .003, 1.1, .35, .04)
        self.add(lowpass(y, 1800), self.at(bar, step), gain, 0, 0, True)

    def bell(self, bar, step, midi, length=4, gain=.12, pan=0.0, wet=.6):
        """Glocke mit Echo, für Trap"""
        n = int(length / 4 * self.beat * SR) + int(.6 * SR)
        t = np.arange(n) / SR
        f = hz(midi)
        y = np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t * 7) * np.sin(2 * np.pi * 3.5 * f * t)) + .35 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 5)
        y *= np.exp(-t * 2.6) * adsr(n, .003, 9, 1, .3)
        t0 = self.at(bar, step)
        self.add(y, t0, gain, pan, wet)
        self.add(y, t0 + .75 * self.beat, gain * .3, -pan - .4, wet)

    def cowbell(self, bar, step, midi, gain=.16, pan=0.0):
        """Gestimmte Kuhglocke, das Kennzeichen von Phonk"""
        n = int(.34 * SR)
        t = np.arange(n) / SR
        f = hz(midi)
        y = osc(f, n, "square", 14) + .6 * osc(f * 1.5, n, "square", 10)
        y = np.tanh(highpass(y, 350) * (.55 * np.exp(-t * 9) + .7 * np.exp(-t * 45)) * 2.2)
        y[-400:] *= np.linspace(1, 0, 400)
        t0 = self.at(bar, step)
        self.add(y, t0, gain, pan, .25)
        self.add(y, t0 + .75 * self.beat, gain * .22, -.5, .3)

    def whistle(self, bar, notes, gain=.085):
        """Hoher Westcoast-Synth: ein Ton gleitet in den nächsten. notes wie bei melody"""
        n = int((max(st + ln for st, _, ln in notes) / 4 * self.beat + .3) * SR)
        m, e = np.full(n, float(notes[0][1])), np.zeros(n)
        for st, midi, ln in notes:
            a = int((self.at(bar + st // 16, st % 16) - self.at(bar, 0)) * SR)
            k = int(ln / 4 * self.beat * SR * .96)
            m[a:] = midi
            e[a:a + k] = 1
        k = int(.045 * SR)                     # gleiten und weich an- und absetzen
        box = np.ones(k) / k
        size = 1 << (n + k).bit_length()
        smooth = lambda x: np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(box, size), size)[:n]
        m = smooth(m - m[0]) + m[0]
        t = np.arange(n) / SR
        ph = 2 * np.pi * np.cumsum(hz(m) * (1 + .006 * np.sin(2 * np.pi * 5.2 * t))) / SR
        y = sum(np.sin(h * ph) / h ** 1.6 for h in range(1, 7)) * smooth(e)
        self.add(y, self.at(bar, 0), gain, .05, .45)
        self.add(y, self.at(bar, 0) + .75 * self.beat, gain * .22, -.5, .4)

    def crackle(self, gain=.05):
        """Knistern wie von einer Schallplatte"""
        y = np.zeros(self.n)
        at = rng.integers(0, self.n, int(self.n / SR * 9))
        y[at] = rng.standard_normal(len(at))
        y = highpass(lowpass(y, 6000), 900) * 6 + lowpass(highpass(rng.standard_normal(self.n), 1500), 5000) * .05
        self.add(y, 0, gain)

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

def sunset_strip():
    """Westcoast-Hip-Hop zum Cruisen, f-Moll, 94 bpm"""
    s = Song(94, 40, swing=.12)
    prog = ["Fm7", "Fm7", "A#m7", "C7"]
    hook = [(0, 84, 6), (6, 82, 2), (8, 80, 4), (12, 77, 4), (16, 80, 3), (19, 82, 3), (22, 84, 8),
            (32, 85, 6), (38, 84, 2), (40, 82, 6), (46, 80, 2), (48, 79, 6), (54, 82, 4), (58, 84, 6)]
    hook2 = [(0, 89, 6), (6, 87, 2), (8, 84, 8), (18, 80, 2), (20, 82, 2), (22, 84, 8),
             (32, 89, 4), (36, 85, 4), (40, 82, 6), (48, 88, 6), (54, 84, 4), (58, 82, 2), (60, 79, 4)]
    for b in range(40):
        c = prog[b % 4]
        rest = 24 <= b < 28
        s.pad(b, c, gain=.035, bright=4)
        if b < 38:
            for st, ln in ((2, 1.5), (6, 2.5), (10, 1.5), (14, 1.5)):
                s.keys(b, st, c, ln, gain=.085)
        if b >= 2 and b < 38:
            r = root_low(c)
            for st, d, ln in ((0, 0, 3), (3, 0, 1.5), (6, 12, 1.5), (7, 10, 1.5), (10, 0, 3), (13, 7, 1.4), (14, 10, 1.8)):
                s.bass(b, st, r + d, ln, gain=.36, bright=6, shape="square")
        if 4 <= b < 38:
            s.drums(b, k="x.....xo..x....." if not rest else "x...............", c="....x.......x...", h="x.x.x.xox.x.x.xo")
        if b in (11, 19, 27, 35):
            s.drums(b, r="..........x.x.xx")
        if b in (4, 12, 20, 28, 36):
            s.crash(b, .1)
    for start, m in ((4, hook), (8, hook), (12, hook2), (16, hook), (20, hook2), (28, hook), (32, hook2)):
        s.whistle(start, m)
    return s.mix(pump=.35, hall=1.5, hall_gain=.26)


def goldregen():
    """Melodischer Trap, cis-Moll, 140 bpm (fühlt sich halb so schnell an)"""
    s = Song(140, 56)
    prog = ["C#m", "C#m", "A", "A", "F#m", "F#m", "G#", "G#"]
    mel = [(0, 80, 6), (6, 76, 6), (12, 73, 4), (20, 75, 4), (24, 76, 8), (32, 81, 6), (38, 80, 6), (44, 76, 4), (52, 73, 4), (56, 76, 8),
           (64, 81, 6), (70, 78, 6), (76, 73, 4), (84, 76, 4), (88, 78, 8), (96, 80, 6), (102, 75, 6), (108, 72, 4), (116, 75, 4), (120, 80, 8)]
    for b in range(56):
        c = prog[b % 8]
        r = root_low(c)
        full = 8 <= b < 32 or 36 <= b < 54
        s.pad(b, c, gain=.06, bright=3.5)
        if full:
            if b % 2 == 0:
                s.sub(b, 0, r, 9.5)
                s.sub(b, 10, r, 5.5)
            else:
                s.sub(b, 3, r, 5)
                s.sub(b, 10, r, 6, slide=r + (12 if b % 4 == 1 else 7))
            s.drums(b, k="x.........x....." if b % 2 == 0 else "...x......x.....", s="........x.......", c="........x.......",
                    h="x.x.x.x.x.x.x.x.")
            if b % 4 == 1:
                s.roll(b, 12, 4, 12)
            elif b % 4 == 2:
                s.roll(b, 4, 2, 6)
            elif b % 4 == 3:
                s.roll(b, 6, 2, 8)
                s.roll(b, 13, 3, 6)
        elif b >= 4 and b < 54:
            s.drums(b, .7, h="x...x...x...x...", c="........x.......")
        if b in (7, 35):
            s.riser(b)
            s.roll(b, 8, 8, 16, "r")
        if b in (8, 24, 36, 44):
            s.crash(b, .13)
    for start in range(0, 48, 8):
        for st, note, ln in mel:
            s.bell(start + st // 16, st % 16, note, ln, gain=.12 if start else .1, pan=.15)
            if start in (16, 40):
                s.bell(start + st // 16, st % 16, note + 12, ln, gain=.04, pan=-.5)
    for start in (24, 40):
        for st, note, ln in mel:
            s.pluck(start + st // 16, st % 16, note - 12, ln, gain=.07, pan=-.25, bright=5)
    return s.mix(pump=.4, hall=2.2, hall_gain=.32)


def nachtschicht():
    """Lo-Fi-Hip-Hop für ruhige Fahrten bei Nacht, C-Dur/a-Moll, 82 bpm mit viel Swing"""
    s = Song(82, 32, swing=.32)
    prog = ["Dm9", "G7", "Cmaj7", "Am7"]
    mel = [(2, 76, 2), (4, 77, 4), (8, 81, 6), (18, 79, 2), (20, 77, 4), (26, 74, 5), (34, 76, 2), (36, 79, 4), (40, 83, 6), (50, 81, 2), (52, 79, 2), (54, 76, 8)]
    mel2 = [(0, 81, 6), (6, 77, 4), (12, 76, 4), (16, 74, 8), (26, 71, 4), (32, 72, 4), (36, 76, 4), (40, 79, 6), (48, 76, 6), (56, 72, 6)]
    s.crackle()
    for b in range(32):
        c = prog[b % 4]
        s.keys(b, 0, c, 6, gain=.15)
        s.keys(b, 7, c, 2, gain=.08)
        s.keys(b, 10, c, 5, gain=.11)
        if b >= 2 and b < 31:
            r = root_low(c)
            for st, d, ln in ((0, 0, 5), (6, 0, 1.5), (7, 7, 2.5), (10, 12, 3), (14, 7, 2)):
                s.bass(b, st, r + d, ln, gain=.3, bright=2)
        if b >= 4 and b < 30:
            quiet = 16 <= b < 18
            s.drums(b, .8, h="x.xox.xox.xox.xo", **({} if quiet else {"k": "x......x..x.....", "S": "....x.......x..o"}))
        if b in (11, 19, 27):
            s.drums(b, .7, r="..........o.x.oo")
    for start, m in ((4, mel), (8, mel), (12, mel2), (20, mel), (24, mel2)):
        for st, note, ln in m:
            s.pluck(start + st // 16, st % 16, note, ln * 1.2, gain=.13, pan=.15, bright=3, shape="square", wet=.6)
    y = s.mix(pump=.3, hall=1.8, hall_gain=.3)
    return np.array([lowpass(c, 7500) for c in y])          # dumpf wie vom Band


def driftnacht():
    """Drift-Phonk für Rennen und Verfolgungsjagd, f-Moll, 150 bpm"""
    s = Song(150, 52)
    prog = ["Fm", "Fm", "C#", "C"]
    riff = [(0, 77), (3, 77), (6, 80), (8, 77), (11, 84), (14, 82), (16, 80), (19, 77), (22, 75), (24, 77), (27, 80), (30, 84),
            (32, 77), (35, 77), (38, 80), (40, 85), (43, 84), (46, 80), (48, 79), (51, 76), (54, 72), (56, 79), (59, 82), (62, 84)]
    riff2 = [(0, 89), (3, 87), (6, 84), (8, 80), (11, 82), (14, 84), (16, 89), (19, 87), (22, 84), (24, 82), (27, 80), (30, 77),
             (32, 85), (35, 84), (38, 80), (40, 85), (43, 87), (46, 89), (48, 88), (51, 84), (54, 82), (56, 79), (59, 82), (62, 88)]
    for b in range(52):
        c = prog[b % 4]
        r = root_low(c)
        full = 4 <= b < 24 or 28 <= b < 50
        s.pad(b, c, gain=.045, bright=6)
        if full:
            for st, ln in ((0, 2.8), (3, 2.8), (6, 1.8), (8, 2.8), (11, 2.8), (14, 1.8)):
                s.sub(b, st, r + (12 if st == 14 and b % 2 else 0), ln, gain=.42, drive=5)
            s.drums(b, k="x...x...x...x..." if b % 4 != 3 else "x...x...x..xx.x.", c="....x.......x...", h="xoxoxoxoxoxoxoxo", o="..x...x...x...x.")
            if b % 4 == 3:
                s.roll(b, 14, 2, 6)
        elif b < 4:
            s.drums(b, k="x...x...x...x...", h="..x...x...x...x.")
        elif b < 50:
            s.drums(b, c="....x.......x...", h="x.x.x.x.x.x.x.x.")
        if 12 <= b < 24 or 36 <= b < 50:
            s.drums(b, S="....x.......x...")
        if b in (3, 27):
            s.riser(b, gain=.13)
            s.roll(b, 8, 8, 16, "r", 1)
        if b in (4, 12, 20, 28, 36, 44):
            s.crash(b, .16)
    for start, m in ((0, riff), (4, riff), (8, riff), (12, riff2), (16, riff), (20, riff2), (24, riff), (28, riff), (32, riff), (36, riff2), (40, riff), (44, riff2)):
        for st, note in m:
            s.cowbell(start + st // 16, st % 16, note, gain=.21 if start else .14, pan=.1)
    return s.mix(pump=.65, hall=1.1, hall_gain=.2)


SONGS = {"sunset_strip": sunset_strip, "goldregen": goldregen, "nachtschicht": nachtschicht, "driftnacht": driftnacht}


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
