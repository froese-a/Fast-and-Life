#!/usr/bin/env python3
"""Erzeugt alle Motorsounds und Effekte nach assets/audio (alles selbst berechnet, keine fremden Aufnahmen).

Aufruf: python3 tools/build_sounds.py      (braucht numpy)

Motoren: Jede Zündung ist ein kurzer Druckstoß. Zylinderzahl und Zündabstände ergeben den Klang,
danach formt der Auspuff (Resonanzen, Dämpfer, Verzerrung) den Ton. Gerechnet wird im Kreis (FFT),
deshalb laufen die Schleifen ohne Knacken durch. Je Motor gibt es drei Drehzahlen (low, mid, high),
das Spiel blendet dazwischen über und passt die Tonhöhe an.
"""
import os
import struct
import zlib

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


# res: Auspuff-Resonanzen (Hz, Stärke, Güte), muffle: Dämpfer (Hz), drive: Verzerrung,
# rough: Unruhe von Zündung zu Zündung, noise: Strömungsrauschen, tilt: Obertöne, bank: wie verschieden die Bänke klingen
ENGINES = {
    # gewöhnlich: kleiner, braver Vierzylinder mit großem Schalldämpfer
    "small": dict(fire="i4", rpm=(1000, 2900, 5400), res=[(95, 1.0, 2), (210, .7, 3), (480, .25, 3)],
                  muffle=620, drive=0.7, rough=.06, noise=.05, bank=0, tilt=0.5, rms=.17),
    # ungewöhnlich: Vierzylinder mit etwas mehr Biss
    "sport4": dict(fire="i4", rpm=(1000, 3200, 6200), res=[(110, 1.0, 2), (260, 1.0, 3), (620, .6, 3), (1250, .25, 4)],
                   muffle=1300, drive=1.4, rough=.08, noise=.07, bank=0, tilt=0.75, rms=.18),
    # selten: V6, kehlig
    "v6": dict(fire="v6", rpm=(1000, 3300, 6600), res=[(85, 1.0, 2), (190, 1.0, 3), (430, .9, 3), (980, .5, 4), (1900, .2, 4)],
               muffle=2100, drive=2.0, rough=.10, noise=.08, bank=.25, tilt=1.0, rms=.19),
    # episch: V8 mit Klappenauspuff
    "v8": dict(fire="v8", rpm=(900, 3200, 6800), res=[(62, 1.3, 2), (125, 1.2, 3), (290, 1.0, 3), (720, .7, 4), (1700, .35, 4)],
               muffle=2900, drive=3.0, rough=.15, noise=.10, bank=.55, tilt=1.25, rms=.20),
    # legendär (Sportwagen): V12, schreit bis 9000
    "v12": dict(fire="v12", rpm=(1200, 4200, 8600), res=[(80, 1.1, 2), (210, 1.0, 3), (520, 1.1, 4), (1150, 1.2, 5), (2400, .8, 5), (4200, .35, 5)],
                muffle=6500, drive=3.6, rough=.10, noise=.12, bank=.35, tilt=1.15, rms=.21),
    # legendär (Gelände und Pickup): Kompressor-V8, tief und brutal mit Heulen
    "blower": dict(fire="v8", rpm=(850, 3000, 6400), res=[(48, 1.8, 2), (98, 1.6, 3), (230, 1.2, 3), (610, .9, 4), (1500, .55, 4), (3000, .25, 4)],
                   muffle=4200, drive=5.0, rough=.18, noise=.12, bank=.7, tilt=1.25, rms=.21, whine=11.3),
    "bike1": dict(fire="i1", rpm=(1400, 4000, 8200), res=[(140, 1.0, 2), (390, .8, 3), (900, .5, 3)],
                  muffle=1700, drive=1.6, rough=.10, noise=.07, bank=0, tilt=0.6, rms=.17),
    "bike2": dict(fire="v2", rpm=(900, 2400, 5200), res=[(70, 1.4, 2), (150, 1.2, 3), (360, .9, 3), (850, .45, 4)],
                  muffle=2100, drive=3.0, rough=.16, noise=.09, bank=.3, tilt=0.8, rms=.20),
    "bike4": dict(fire="i4", rpm=(1500, 5500, 11500), res=[(160, .9, 2), (420, 1.0, 3), (980, 1.1, 4), (2100, .8, 5), (3900, .3, 5)],
                  muffle=5200, drive=2.8, rough=.08, noise=.10, bank=0, tilt=1.0, rms=.19),
}


def engine_loop(e, rpm, seed):
    rng = np.random.default_rng(seed)
    cycle = 120.0 / rpm                                  # Sekunden je Arbeitsspiel
    cycles = max(4, round(1.5 / cycle))
    n = round(cycles * cycle * SR)
    period = n / cycles
    t = np.arange(n) / SR
    banks = [np.zeros(n), np.zeros(n)]
    fires = fire_angles(e["fire"])
    cyl_gain = 1 + e["rough"] * rng.standard_normal(len(fires))
    # Druckstoß: steiler Anstieg, Länge hängt teils an der Drehzahl
    tau = 0.0005 + cycle * 0.008
    pulse = (t / tau) * np.exp(1 - t / tau)
    pulse -= 0.45 * np.roll(pulse, int(tau * 2.2 * SR))
    fp = np.fft.rfft(pulse)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    spec = [np.zeros(len(freqs), complex), np.zeros(len(freqs), complex)]
    for c in range(cycles):
        for k, (ang, b) in enumerate(fires):
            jitter = rng.standard_normal() * e["rough"] * 0.012 * period
            at = (c + ang / 720.0) * period + jitter
            amp = cyl_gain[k] * (1 + 0.6 * e["rough"] * rng.standard_normal())
            spec[b] += amp * np.exp(-2j * np.pi * freqs * at / SR)
    # Auspuff: Summe gedämpfter Resonanzen, zweite Bank mit etwas anderer Rohrlänge
    def pipe(shift):
        h = np.full(len(freqs), 0.25, complex)
        for f0, g, q in e["res"]:
            f0 = f0 * shift
            h += g / (1 + 1j * q * (freqs / f0 - f0 / np.maximum(freqs, 1.0)))
        return h
    y = np.fft.irfft(fp * (spec[0] * pipe(1.0) + spec[1] * (1 - 0.35 * e["bank"]) * pipe(1 - 0.22 * e["bank"])), n)
    # Obertöne anheben: kleine Lautsprecher (Handy, Tablet) geben unter 200 Hz fast nichts wieder
    y = spectrum_filter(y, lambda f: (np.minimum(f, 9000.0) / 100.0) ** e["tilt"])
    y /= np.sqrt(np.mean(y * y))
    env = lowpass(np.abs(y), 60.0)
    hiss = highpass(rng.standard_normal(n), 700.0)
    y += hiss * np.maximum(env, 0) * e["noise"] * (0.5 + rpm / e["rpm"][2])
    y = np.tanh(y * e["drive"] * 0.6) + 0.15 * y          # Verzerrung: rau und kräftig
    y = lowpass(y, e["muffle"] * (0.75 + 0.5 * rpm / e["rpm"][2]))
    if "whine" in e:                                       # Kompressor: heult mit der Drehzahl
        order = round(e["whine"] * rpm / 60 * n / SR)      # ganze Schwingungen, damit die Schleife passt
        ph = 2 * np.pi * order * np.arange(n) / n
        wob = 1 + 0.15 * np.sin(2 * np.pi * np.arange(n) * cycles / n)
        y += (np.sin(ph) + .5 * np.sin(2 * ph) + .22 * np.sin(3 * ph)) * wob * 0.17 * (rpm / e["rpm"][2])
    y = highpass(y, 32.0)
    return level(y, e["rms"])


def electric(rpm_frac, seed):
    """Elektromotor: Summen und feines Surren vom Umrichter."""
    rng = np.random.default_rng(seed)
    n = SR + SR // 2
    base = (90, 330, 820)[rpm_frac]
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
    e = dict(fire="v6", rpm=(1100, 2200, 2400), res=[(75, 1.4, 2), (160, 1.2, 3), (340, .8, 3), (800, .35, 3)],
             muffle=1700, drive=3.0, rough=.12, noise=.16, bank=.4, tilt=.7, rms=.20)
    return engine_loop(e, 2200, 12)


def boat():
    e = dict(fire="v6", rpm=(900, 2600, 3000), res=[(70, 1.6, 2), (140, 1.1, 3), (320, .8, 3), (760, .3, 3)],
             muffle=1000, drive=2.4, rough=.14, noise=.10, bank=.4, tilt=.6, rms=.17)
    y = engine_loop(e, 2600, 13)
    x = np.random.default_rng(14).standard_normal(len(y))
    return level(y + .5 * band(x, 700, 600) * (1 + .4 * np.sin(cyc(2, len(y)))), .19)


# ------------------------------------------------------------------ Einzelne Geräusche

def fade_out(x, ms=30):
    k = int(SR * ms / 1000)
    x[-k:] *= np.linspace(1, 0, k)
    return x


def crackle(seed, count, spread):
    """Fehlzündungen im Auspuff beim Gaswegnehmen."""
    rng = np.random.default_rng(seed)
    n = int(SR * (spread + .3))
    y = np.zeros(n)
    t = np.arange(int(SR * .14)) / SR
    at = 0.0
    for k in range(count):
        g = rng.uniform(.45, 1) * (1 - .5 * k / count)
        body = np.sin(2 * np.pi * rng.uniform(75, 120) * t * (1 - t * 1.5)) * np.exp(-t * 34)
        snap = rng.standard_normal(len(t)) * np.exp(-t * rng.uniform(70, 130))
        i = int(at * SR)
        m = min(len(t), n - i)
        y[i:i + m] += g * (1.2 * body + .8 * snap)[:m]
        at += rng.uniform(.035, .035 + 1.3 * spread / count)
        if at > spread:
            break
    y = np.tanh(lowpass(y, 4200) * 2.4)
    return fade_out(y / np.max(np.abs(y)) * .85)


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


def shift():
    """Gangwechsel bei Sportwagen: kurzer trockener Knall."""
    return crackle(40, 1, .05)


def main():
    for name, e in ENGINES.items():
        for tag, rpm in zip(("low", "mid", "high"), e["rpm"]):
            save(f"engine/{name}_{tag}.wav", engine_loop(e, rpm, zlib.crc32(f"{name}{tag}".encode())), True)
    for k, tag in enumerate(("low", "mid", "high")):
        save(f"engine/electric_{tag}.wav", electric(k, 50 + k), True)
    loops = dict(skid=skid, wind=wind, gravel=gravel, siren=siren, horn=horn, heli=heli, jet=jet, prop=prop, boat=boat)
    for name, fn in loops.items():
        save(f"fx/{name}.wav", fn(), True)
    for k in range(3):
        save(f"fx/crackle_{k + 1}.wav", crackle(60 + k, 5 + 2 * k, .35 + .12 * k))
    shots = dict(blowoff=blowoff(), shift=shift(), explosion=explosion(),
                 crash_small=crash(70, .5, 110, .7), crash_big=crash(71, 1.1, 70, 1.3))
    for name, x in shots.items():
        save(f"fx/{name}.wav", x)


if __name__ == "__main__":
    main()
