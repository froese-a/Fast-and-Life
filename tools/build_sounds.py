#!/usr/bin/env python3
"""Erzeugt alle Motorsounds und Effekte nach assets/audio (alles selbst berechnet, keine fremden Aufnahmen).

Aufruf: python3 tools/build_sounds.py      (braucht numpy)

Motoren: Jede Zündung ist ein kurzer Druckstoß. Zylinderzahl und Zündabstände ergeben den Klang,
danach formt der Auspuff (Resonanzen, Dämpfer, Verzerrung) den Ton. Gerechnet wird im Kreis (FFT),
deshalb laufen die Schleifen ohne Knacken durch. Je Motor gibt es fünf Drehzahlen unter Gas (on1..on5)
und drei im Schub (off1..off3), das Spiel blendet dazwischen über und passt die Tonhöhe an.
"""
import os
import struct
import zlib
from multiprocessing import Pool

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")


def save(path, x, loop=False):
    """16-Bit-WAV, bei Schleifen mit "smpl"-Block (Godot liest daraus die Schleife)."""
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    body = b"WAVE" + b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16)
    body += b"data" + struct.pack("<I", len(data)) + data
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(x) - 1, 0, 0)
        body += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    path = os.path.join(OUT, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", len(body)) + body)


def level(x, rms, peak=0.95):
    """Auf gleiche Lautheit bringen, Spitzen weich begrenzen."""
    x = x - x.mean()
    x = x * (rms / np.sqrt(np.mean(x * x)))
    return np.tanh(x / peak) * peak


def spectrum_filter(x, gain):
    """Filter im Frequenzbereich (kreisförmig): gain(f) -> Verstärkung."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * gain(np.maximum(f, 1.0)), len(x))


def lowpass(x, fc, order=2):
    return spectrum_filter(x, lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * order)))


def highpass(x, fc, order=2):
    return spectrum_filter(x, lambda f: 1 / np.sqrt(1 + (fc / f) ** (2 * order)))


def band(x, fc, width):
    return spectrum_filter(x, lambda f: np.exp(-(((f - fc) / width) ** 2)))


# ------------------------------------------------------------------ Motoren

def fire_angles(kind):
    """Zündwinkel in Grad (ein Arbeitsspiel = 720 Grad) und Zylinderbank."""
    if kind == "i1":
        return [(0, 0)]
    if kind == "v2":                       # V2-Cruiser: ungleichmäßig, "Potato-Potato"
        return [(0, 0), (315, 1)]
    if kind == "i4":
        return [(a, 0) for a in range(0, 720, 180)]
    if kind == "v6":
        return [(a, k % 2) for k, a in enumerate(range(0, 720, 120))]
    if kind == "v8":                       # Kreuzwelle: Bänke zünden unregelmäßig, das gibt das Blubbern
        return [(a, b) for a, b in zip(range(0, 720, 90), [0, 1, 1, 0, 1, 0, 0, 1])]
    if kind == "v12":
        return [(a, k % 2) for k, a in enumerate(range(0, 720, 60))]
    raise ValueError(kind)


# Anteil zwischen Leerlauf und Begrenzer, bei dem aufgenommen wird: unter Gas und im Schub (Fuß vom Gas)
ON = (0.0, 0.22, 0.45, 0.72, 1.0)
OFF = (0.15, 0.45, 0.9)
LOOP = 2.2                                 # Sekunden je Schleife

# idle/red: Leerlauf und Begrenzer (wie in scripts/engine_sound.gd)
# header/pipe: Laufzeit hin und zurück im Krümmer und in der ganzen Anlage (ms), refl: Rückwurf am Rohrende
# muffle: Dämpfer (Hz), front: Anstieg des Druckstoßes (ms, klein = hart), sat: Übersteuern,
# bite: wie stark die Obertöne herauskommen
# rough: Streuung von Zündung zu Zündung, gas: Strömungsrauschen, intake: Ansauggeräusch, mech: Ventiltrieb
ENGINES = {
    "small": dict(fire="i4", idle=850, red=5200, header=2.6, pipe=15.5, refl=.45, muffle=650, front=.55, sat=.3,
                  rough=.10, gas=.10, intake=.10, mech=.045, bite=0.6, rms=.16),
    "sport4": dict(fire="i4", idle=900, red=6300, header=2.9, pipe=13.0, refl=.55, muffle=1300, front=.40, sat=.6,
                   rough=.11, gas=.16, intake=.16, mech=.035, bite=0.75, rms=.17),
    "v6": dict(fire="v6", idle=850, red=6900, header=3.1, pipe=12.0, refl=.58, muffle=2000, front=.32, sat=.8,
               rough=.12, gas=.20, intake=.16, mech=.03, bite=0.85, rms=.18),
    "v8": dict(fire="v8", idle=800, red=7200, header=3.6, pipe=11.5, refl=.62, muffle=2900, front=.26, sat=1.1,
               rough=.15, gas=.26, intake=.18, mech=.025, bite=0.95, rms=.19),
    "v12": dict(fire="v12", idle=1100, red=9200, header=1.9, pipe=7.4, refl=.62, muffle=6500, front=.13, sat=1.2,
                rough=.11, gas=.30, intake=.24, mech=.03, bite=1.15, rms=.20),
    "blower": dict(fire="v8", idle=780, red=6900, header=4.1, pipe=9.5, refl=.68, muffle=4300, front=.20, sat=1.6,
                   rough=.19, gas=.34, intake=.18, mech=.02, bite=1.0, rms=.20, whine=11.3),
    "bike1": dict(fire="i1", idle=1300, red=8400, header=3.0, pipe=6.0, refl=.5, muffle=1700, front=.30, sat=.7,
                  rough=.13, gas=.18, intake=.16, mech=.06, bite=0.7, rms=.16),
    "bike2": dict(fire="v2", idle=850, red=5400, header=3.8, pipe=7.5, refl=.6, muffle=2300, front=.28, sat=1.1,
                  rough=.17, gas=.22, intake=.12, mech=.05, bite=0.8, rms=.19),
    "bike4": dict(fire="i4", idle=1400, red=12000, header=2.1, pipe=4.6, refl=.6, muffle=5500, front=.15, sat=1.0,
                  rough=.10, gas=.26, intake=.24, mech=.04, bite=1.0, rms=.18),
}


def outdoors(n, seed, tail=.09, wet=.35):
    """Umgebung (Spektrum): Rückwurf vom Boden, von Wänden und ein kurzer Nachklang. Ohne klingt alles nach Synthesizer."""
    rng = np.random.default_rng(seed)
    h = np.zeros(n)
    h[0] = 1
    for ms, g in ((1.7, -.32), (4.9, .22), (11.3, .17), (19.7, .13), (31.0, .10)):
        h[int(ms * SR / 1000)] += g
    k = int(min(tail * 4, n / SR * .9) * SR)
    t = np.arange(k) / SR
    diff = rng.standard_normal(k) * np.exp(-t / tail) * np.minimum(t / .006, 1)
    h[:k] += diff * wet / np.sqrt(np.sum(diff ** 2))
    f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.rfft(h) / np.sqrt(1 + (f / 9000) ** 2)


def tube(f, ms, refl, damp):
    """Offenes Rohr: der Druckstoß läuft hin und her, wird am Ende umgekehrt und jedes Mal dumpfer."""
    return 1 / (1 + refl / (1 + 1j * f / damp) * np.exp(-2j * np.pi * f * ms / 1000))


def engine_loop(e, frac, throttle, seed):
    """Eine Schleife bei frac (0 Leerlauf .. 1 Begrenzer). throttle: 1 = Vollgas, 0 = Schub."""
    rng = np.random.default_rng(seed)
    rpm = e["idle"] + frac * (e["red"] - e["idle"])
    cycles = max(6, round(LOOP * rpm / 120))
    period = 120 / rpm * SR
    n = round(cycles * period)
    period = n / cycles
    f = np.fft.rfftfreq(n, 1 / SR)
    fires = fire_angles(e["fire"])
    # Ohne Gas verbrennt es unregelmäßiger, manche Zündung fällt fast aus
    uneven = e["rough"] * (1.0 if throttle else 2.6) * (1.5 if frac == 0 else 1.0)
    cyl = 1 + .8 * e["rough"] * rng.standard_normal(len(fires))
    cyl_at = rng.standard_normal(len(fires)) * 2.2                       # Grad: jeder Zylinder sitzt etwas anders
    spec = np.zeros((2, 2, len(f)), complex)                             # [Bank][hart/weich]
    puffs = np.zeros(n)
    drift = np.cumsum(rng.standard_normal(cycles))
    drift -= np.linspace(0, drift[-1], cycles)                           # Drehzahl schwankt leicht, schließt sich zum Kreis
    drift *= .010 * period / max(1, np.max(np.abs(drift)))
    for c in range(cycles):
        for k, (ang, b) in enumerate(fires):
            at = (c + (ang + cyl_at[k] + rng.standard_normal() * 14 * uneven) / 720) * period + drift[c]
            amp = cyl[k] * np.exp(uneven * rng.standard_normal())
            hard = np.clip(.5 + .35 * rng.standard_normal(), 0, 1)
            w = amp * np.exp(-2j * np.pi * f * at / SR)
            spec[b, 0] += hard * w
            spec[b, 1] += (1 - hard) * w
            puffs[int(at) % n] += amp
    # Druckstoß: Auslassventil öffnet, Überdruck schlägt heraus, danach Unterdruck
    t = np.arange(n) / SR
    crank = 1 / rpm * 60 / 360                                           # Sekunden je Grad Kurbelwinkel
    def blow(front, length):
        y = (1 - np.exp(-t / front)) * np.exp(-t / length)
        dip = (1 - np.exp(-t / (length * .8))) * np.exp(-t / (length * 1.9))
        return np.fft.rfft(y - dip * y.sum() / dip.sum())
    front = e["front"] / 1000 * (1.0 if throttle else 2.0)
    length = front * 1.3 + 14 * crank
    shapes = (blow(front, length), blow(front * 2.4, length * 1.5))
    exhaust = np.zeros(len(f), complex)
    for b in range(2):
        s = sum(spec[b, i] * shapes[i] for i in range(2))
        exhaust += s * tube(f, e["header"] * (1 + .17 * b), e["refl"], 3200) * np.exp(-2j * np.pi * f * .0009 * b)
    exhaust *= tube(f, e["pipe"], e["refl"] * .8, 1500)
    y = np.fft.irfft(exhaust, n)
    # Weniger Wummern, mehr Biss: kleine Lautsprecher geben unter 150 Hz kaum etwas wieder
    y = spectrum_filter(y, lambda q: (np.minimum(q, 6000) / 150) ** e["bite"])
    y /= np.sqrt(np.mean(y * y))
    # Strömungsrauschen schießt mit jedem Druckstoß heraus
    kern = np.exp(-t / (length * 1.6)) * (1 - np.exp(-t / .0003))
    gust = np.fft.irfft(np.fft.rfft(puffs) * np.fft.rfft(kern), n)
    gust = np.maximum(gust, 0) / np.sqrt(np.mean(gust ** 2))
    hiss = spectrum_filter(rng.standard_normal(n), lambda q: (q / 900) / (1 + (q / 900) ** 1.7))
    hiss /= np.sqrt(np.mean(hiss ** 2))
    y += hiss * gust * e["gas"] * (.45 + .8 * frac) * (1.0 if throttle else .75)
    # Übersteuern, unsymmetrisch: die Überdruckseite staucht stärker
    d = e["sat"] * (1.0 if throttle else .45)
    y = np.where(y > 0, np.tanh(y * d) / d, y / (1 + .25 * d * np.abs(y)))
    y = lowpass(y, e["muffle"] * (.7 + .5 * frac) * (1.0 if throttle else .62), 1)
    y /= np.sqrt(np.mean(y * y))
    if throttle:                                                         # Ansaugen: hohles Röhren aus dem Luftfilter
        air = band(rng.standard_normal(n), 330, 170) * 6 + band(rng.standard_normal(n), 1050, 420) * 2
        y += air / np.sqrt(np.mean(air ** 2)) * (.4 + gust * .6) * e["intake"] * (.3 + frac)
    ticks = np.zeros(n)                                                  # Ventiltrieb: feines Ticken
    per = len(fires) * 2
    for c in range(cycles * per):
        ticks[int((c + .12 * rng.standard_normal()) / per * period) % n] += rng.uniform(.4, 1)
    ticks = band(ticks, 3600, 1500)
    y += ticks / np.sqrt(np.mean(ticks ** 2)) * e["mech"] * (1.4 if frac < .3 else 1)
    if "whine" in e:                                                     # Kompressor: Zahnräder heulen mit der Drehzahl
        turns = round(e["whine"] * rpm / 60 * n / SR)
        ph = 2 * np.pi * turns * np.arange(n) / n + .5 * np.sin(2 * np.pi * np.arange(n) * cycles / n)
        y += (np.sin(ph) + .45 * np.sin(2 * ph + 1) + .3 * np.sin(3 * ph)) * (.03 + .19 * frac ** 1.3) * (1.0 if throttle else .4)
    y = np.fft.irfft(np.fft.rfft(y) * outdoors(n, 99), n)
    return level(highpass(y, 38), e["rms"], .9)


def electric(frac, seed):
    """Elektromotor: Summen und feines Surren vom Umrichter."""
    rng = np.random.default_rng(seed)
    n = SR + SR // 2
    base = 60 + 780 * frac
    ph = lambda f: 2 * np.pi * round(f * n / SR) * np.arange(n) / n
    y = np.sin(ph(base)) + .5 * np.sin(ph(base * 2.0)) + .35 * np.sin(ph(base * 3.01)) + .25 * np.sin(ph(base * 6.02) + .3 * np.sin(ph(9)))
    y += .12 * np.sin(ph(base * 9.0)) + .1 * lowpass(rng.standard_normal(n), 900) * 4
    y *= 1 + .06 * np.sin(ph(6))
    return level(y, .10)


# ------------------------------------------------------------------ Schleifen: Umgebung, Fluggeräte

def noise_loop(sec, seed):
    return np.random.default_rng(seed).standard_normal(int(SR * sec))


def cyc(f, n):
    return 2 * np.pi * round(f * n / SR) * np.arange(n) / n


def skid():
    """Reifenquietschen: mehrere wackelnde Töne aus schmalem Rauschen."""
    x = noise_loop(2.0, 5)
    n = len(x)
    y = 1.0 * band(x, 870, 28) + .8 * band(np.roll(x, 99), 1130, 34) + .5 * band(np.roll(x, 777), 1760, 55) + .25 * band(np.roll(x, 1777), 2620, 90)
    y /= np.sqrt(np.mean(y * y))
    y += .28 * band(x, 1500, 1500)
    y *= 1 + .25 * np.sin(cyc(13, n)) * np.sin(cyc(3, n))
    return level(y, .16)


def wind():
    x = noise_loop(3.0, 6)
    y = spectrum_filter(x, lambda f: 1 / (1 + (f / 260) ** 1.35)) * (1 + .2 * np.sin(cyc(.7, len(x))))
    return level(highpass(y, 45), .16)


def gravel():
    rng = np.random.default_rng(7)
    n = SR * 2
    hits = np.zeros(n)
    at = rng.integers(0, n, 900)
    hits[at] = rng.standard_normal(900) * rng.random(900) ** 2
    y = band(hits, 1500, 1300) * 3 + .25 * band(noise_loop(2.0, 8), 420, 380)
    return level(y, .14)


def siren():
    """Streifenwagen: auf- und abschwellendes Heulen (4 s Schleife)."""
    n = SR * 4
    f = 950 + 430 * np.sin(2 * np.pi * np.arange(n) / n * 1 - np.pi / 2)
    ph = np.cumsum(f)
    ph = 2 * np.pi * ph / SR
    ph *= round(ph[-1] / (2 * np.pi)) * 2 * np.pi / ph[-1]
    y = np.tanh(2.2 * np.sin(ph)) + .3 * np.sin(2 * ph + .4)
    return level(band(y, 1300, 1500), .15)


def horn():
    n = SR
    y = sum(np.tanh(2.5 * np.sin(cyc(f, n))) for f in (415, 523))
    return level(lowpass(y, 3000), .19)


def heli():
    n = SR
    p = np.arange(n) / n * 11 % 1.0                       # 11 Blattschläge pro Sekunde
    chop = np.exp(-p * 7.0)
    x = noise_loop(1.0, 9)
    y = lowpass(x, 240) * 7 * chop + .55 * np.sin(2 * np.pi * 68 * np.arange(n) / SR) * chop ** 1.5
    y += .35 * band(x, 1100, 700) * (0.25 + chop) + .05 * np.sin(cyc(1900, n))
    return level(y, .20)


def jet():
    x = noise_loop(3.0, 10)
    n = len(x)
    y = spectrum_filter(x, lambda f: 1 / (1 + (f / 420) ** 1.1)) * (1 + .25 * lowpass(noise_loop(3.0, 11), 14) * 20)
    y /= np.sqrt(np.mean(y * y))
    y += .16 * np.sin(cyc(2350, n)) + .10 * np.sin(cyc(3130, n) + .5 * np.sin(cyc(5, n)))
    return level(highpass(y, 38), .20)


def prop():
    e = dict(fire="v6", idle=700, red=2400, header=3.4, pipe=6.5, refl=.55, muffle=1900, front=.3, sat=1.2,
             rough=.14, gas=.35, intake=.1, mech=.03, bite=.8, rms=.20)
    return engine_loop(e, .85, 1, 12)


def boat():
    e = dict(fire="v6", idle=700, red=4200, header=3.6, pipe=9.0, refl=.55, muffle=1100, front=.4, sat=.8,
             rough=.15, gas=.2, intake=.1, mech=.03, bite=.7, rms=.17)
    y = engine_loop(e, .55, 1, 13)
    x = np.random.default_rng(14).standard_normal(len(y))
    return level(y + .5 * band(x, 700, 600) * (1 + .4 * np.sin(cyc(2, len(y)))), .19)


# ------------------------------------------------------------------ Einzelne Geräusche

def fade_out(x, ms=30):
    k = int(SR * ms / 1000)
    x[-k:] *= np.linspace(1, 0, k)
    return x


def pop(seed, power, sec):
    """Ein Knall aus dem Auspuff: unverbrannter Sprit zündet im heißen Rohr.
    Stoßwelle (steil hoch, sofort Unterdruck), Fauchen der Flamme, Nachschwingen im Rohr, Echo der Umgebung.
    power 0 = leises Blubbern .. 1 = harter Schlag."""
    rng = np.random.default_rng(seed)
    n = int(SR * sec)
    t = np.arange(n) / SR
    f = np.fft.rfftfreq(2 * n, 1 / SR)
    y = np.zeros(n)
    for k in range(rng.integers(1, 3 if power < .6 else 4)):               # oft zünden zwei, drei Nester kurz nacheinander
        s = 0 if k == 0 else rng.uniform(.004, .026)
        tt = np.maximum(t - s, 0)
        g = (1 if k == 0 else rng.uniform(.3, .7)) * (t >= s)
        dur = rng.uniform(.0011, .0019) * (1.7 - .7 * power)
        y += g * (1 - tt / dur) * np.exp(-tt / dur) * 2.2
        fire = rng.standard_normal(n) * np.exp(-tt / rng.uniform(.006, .013)) * (1 - np.exp(-tt / .0004))
        y += g * fire * (.25 + .5 * power)
        y += g * .5 * power * np.sin(2 * np.pi * rng.uniform(58, 85) * tt * np.exp(-tt * 5)) * np.exp(-tt * 28)
    head = tube(f, rng.uniform(3.2, 4.6), .62, 2600) * tube(f, rng.uniform(8, 11), .5, 1400)
    head = head / np.sqrt(1 + (f / (1500 + 5500 * power)) ** 2)
    y = np.fft.irfft(np.fft.rfft(y, 2 * n) * head, 2 * n)[:n]
    y = np.tanh(y / np.max(np.abs(y)) * (1.2 + 2.2 * power))
    y = np.fft.irfft(np.fft.rfft(y, 2 * n) * outdoors(2 * n, seed + 500, .05 + .07 * power, .28 + .25 * power), 2 * n)[:n]
    y = highpass(np.concatenate([y, np.zeros(n)]), 45)[:n]
    return fade_out(y / np.max(np.abs(y)) * .92, 60)


def blowoff():
    """Turbo-Abblasventil: Pschhh."""
    n = int(SR * .55)
    t = np.arange(n) / SR
    x = np.random.default_rng(20).standard_normal(n)
    a = band(x, 4200, 2200) * np.exp(-t * 11) + .8 * band(x, 2300, 900) * np.exp(-t * 7)
    a *= np.minimum(t / .012, 1) * (1 + .35 * np.sin(2 * np.pi * 27 * t) * np.exp(-t * 5))
    return fade_out(a / np.max(np.abs(a)) * .6)


def crash(seed, sec, low, metal):
    rng = np.random.default_rng(seed)
    n = int(SR * sec)
    t = np.arange(n) / SR
    y = 1.6 * np.sin(2 * np.pi * low * t * np.exp(-t * 3)) * np.exp(-t * 16)
    y += lowpass(rng.standard_normal(n), 2600) * np.exp(-t * 13) * 1.5
    for _ in range(14):                                    # Blech und Scherben
        f, d, s = rng.uniform(500, 5200), rng.uniform(9, 26), rng.uniform(0, .18 * sec)
        tt = np.maximum(t - s, 0)
        y += metal * .13 * np.sin(2 * np.pi * f * tt) * np.exp(-tt * d) * (t >= s)
    y = np.tanh(y * 1.4)
    return fade_out(y / np.max(np.abs(y)) * .9)


def explosion():
    n = int(SR * 2.4)
    t = np.arange(n) / SR
    x = np.random.default_rng(30).standard_normal(n)
    y = 1.5 * np.sin(2 * np.pi * (28 * t + 9 * (1 - np.exp(-t * 7)))) * np.exp(-t * 2.4)
    y += lowpass(x, 420) * 5 * np.exp(-t * 2.2) + .9 * lowpass(x, 3500) * np.exp(-t * 9)
    y = np.tanh(y * 1.6)
    return fade_out(y / np.max(np.abs(y)) * .95, 300)


def build_engine(name):
    for thr, tag, fracs in ((1, "on", ON), (0, "off", OFF)):
        for k, frac in enumerate(fracs):
            seed = zlib.crc32(f"{name}{tag}{k}".encode())
            save(f"engine/{name}_{tag}{k + 1}.wav", engine_loop(ENGINES[name], frac, thr, seed), True)


def main():
    with Pool() as pool:
        pool.map(build_engine, ENGINES)
    for tag, fracs in (("on", ON), ("off", OFF)):
        for k, frac in enumerate(fracs):
            save(f"engine/electric_{tag}{k + 1}.wav", electric(frac, 50 + k), True)
    loops = dict(skid=skid, wind=wind, gravel=gravel, siren=siren, horn=horn, heli=heli, jet=jet, prop=prop, boat=boat)
    for name, fn in loops.items():
        save(f"fx/{name}.wav", fn(), True)
    for k in range(6):                                     # pop: Blubbern und Knistern, bang: harte Schläge
        save(f"fx/pop_{k + 1}.wav", pop(80 + k, .15 + .08 * k, .32))
    for k in range(4):
        save(f"fx/bang_{k + 1}.wav", pop(90 + k, .8 + .06 * k, .6))
    shots = dict(blowoff=blowoff(), explosion=explosion(),
                 crash_small=crash(70, .5, 110, .7), crash_big=crash(71, 1.1, 70, 1.3))
    for name, x in shots.items():
        save(f"fx/{name}.wav", x)


if __name__ == "__main__":
    main()
