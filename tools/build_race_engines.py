#!/usr/bin/env python3
"""Baut die Motoren der legendären Autos aus echten Rennwagen-Aufnahmen (assets/audio/engine/race_*, muscle_*).

Quelle: "Drag racing SFX" von Fun Gi Development, CC0, https://opengameart.org/content/drag-racing-sfx
(Datei "drag racing uncut sfx 2.mp3"). Aufruf: python3 tools/build_race_engines.py <Pfad zur MP3>
Braucht numpy und ffmpeg.

Die Wagen fahren am Mikrofon vorbei und schalten dabei durch. Damit daraus Schleifen werden:
1. Tonhöhe verfolgen (f0 = Arbeitsspiele pro Sekunde, Drehzahl = f0 * 120),
2. Aufnahme so dehnen, dass die Tonhöhe stillsteht (das nimmt auch den Doppler-Effekt heraus),
3. Lautstärke glätten, Stücke aus ganzen Arbeitsspielen neu mischen und nahtlos aneinandersetzen.
Leerlauf gibt es in den Aufnahmen nicht, er ist berechnet und klanglich angeglichen.
"""
import subprocess
import sys
import zlib

import numpy as np

import build_sounds as bs

SR = bs.SR
LOOP = 2.6
# (Beginn, Ende) in Sekunden in der MP3, dazu der Tonbereich
PULLS = {
    "muscle_a": (32.75, 36.45), "muscle_a2": (36.75, 40.2),       # derselbe Wagen: erster und zweiter Gang
    "muscle_b": (52.95, 56.85), "muscle_b2": (57.2, 60.4),
    "race_a": (43.35, 45.75), "race_a2": (46.35, 49.3),
    "race_b": (86.6, 90.6),
    "race_c": (66.3, 69.5),
}
ENGINES = {
    # je Drehzahl: aus welchen Zügen die Stücke kommen dürfen
    "race": dict(idle=1000, red=7900, rms=.20, src=[None, ["muscle_a", "muscle_b"], ["race_a", "muscle_a2", "muscle_b2"],
                                                     ["race_a2", "race_c", "race_b"], ["race_a", "race_b"]],
                 synth=dict(fire="v8", header=3.0, pipe=8.0, refl=.62, muffle=4500, front=.18, sat=1.5, rough=.16, gas=.3,
                            intake=.2, mech=.02, bite=1.0, rms=.2)),
    "muscle": dict(idle=800, red=5600, rms=.20, src=[None, ["muscle_a", "muscle_b"], ["muscle_a", "muscle_b"],
                                                     ["muscle_a2", "muscle_b2"], ["muscle_a", "muscle_b"]],
                   synth=dict(fire="v8", header=4.1, pipe=9.5, refl=.68, muffle=3800, front=.2, sat=1.6, rough=.19, gas=.3,
                              intake=.18, mech=.02, bite=1.0, rms=.2)),
}


def track(x, lo=17, hi=66, n=6400, hop=320):
    """Grundton über die Zeit: Kamm aus 24 Obertönen, danach der glatteste Weg (Viterbi)."""
    cand = np.exp(np.linspace(np.log(lo), np.log(hi), 700))
    freqs = np.fft.rfftfreq(4 * n, 1 / SR)
    k = np.arange(1, 25)
    score = []
    for i in range(0, len(x) - n, hop):
        s = np.log(np.abs(np.fft.rfft(x[i:i + n] * np.hanning(n), 4 * n)) + 1e-4)
        score.append(np.interp(np.outer(cand, k), freqs, s).mean(1) - np.interp(np.outer(cand, k - .5), freqs, s).mean(1))
    score = np.array(score)
    pen = ((np.log(cand)[:, None] - np.log(cand)[None]) / .015) ** 2 * .1
    best, back = score.copy(), np.zeros(score.shape, int)
    for i in range(1, len(score)):
        m = best[i - 1][None] - pen
        back[i] = m.argmax(1)
        best[i] += m.max(1)
    path = [best[-1].argmax()]
    for i in range(len(score) - 1, 0, -1):
        path.append(back[i][path[-1]])
    f = np.log(cand[np.array(path[::-1])])
    f = np.convolve(np.pad(f, 4, mode="edge"), np.hanning(11)[1:-1] / np.hanning(11).sum(), "valid")
    at = np.arange(len(score)) * hop + n / 2
    return np.exp(np.interp(np.arange(len(x)), at, f))


def flatten(x, f0):
    """Zeitachse in Arbeitsspielen: danach dauert jedes gleich lang. Gibt (Klang, f0) und Samples je Spiel zurück."""
    phase = np.cumsum(f0) / SR
    per = 1600                                                           # Samples je Arbeitsspiel
    grid = np.arange(0, phase[-1], 1 / per)
    pos = np.interp(grid, phase, np.arange(len(x)))
    # bandbegrenzt hochrechnen, sonst rauscht die Dehnung
    up = np.fft.irfft(np.fft.rfft(x), len(x) * 4) * 4
    y = np.interp(pos * 4, np.arange(len(up)), up)
    env = np.sqrt(np.maximum(np.convolve(y ** 2, np.hanning(per * 9) / np.hanning(per * 9).sum(), "same"), 1e-9))
    return y / env, np.interp(pos, np.arange(len(x)), f0), per


def pieces(name, pulls, want):
    """Aus einem Zug die Arbeitsspiele holen, deren echte Drehzahl nahe an want (f0) liegt."""
    y, f, per = pulls[name]
    near = np.abs(np.log(f / want))
    limit = max(np.percentile(near, 5) + .10, .10)
    ok = np.flatnonzero(near[:len(near) // per * per].reshape(-1, per).max(1) < limit)
    return y, per, ok


def loop(pulls, names, rpm, rms, seed):
    rng = np.random.default_rng(seed)
    want = rpm / 120
    # nur Züge, die überhaupt in die Nähe dieser Drehzahl kommen
    dist = {n: np.percentile(np.abs(np.log(pulls[n][1] / want)), 5) for n in names}
    names = [n for n in names if dist[n] < min(dist.values()) + .08]
    per = pulls[names[0]][2]
    size = 7                                                             # Arbeitsspiele je Stück
    fade = per                                                           # Überblendung: ein Arbeitsspiel
    starts = []
    for n in names[:1]:                                                  # ein Wagen je Schleife, sonst springt die Klangfarbe
        y, _, ok = pieces(n, pulls, want)
        have = set(ok)
        starts += [(n, c) for c in ok if all(c + j in have for j in range(-1, size + 2)) and c > 0]
    count = max(3, round(LOOP * want / size))
    total = count * size * per
    out = np.zeros(total)
    ramp = np.sin(np.linspace(0, np.pi / 2, fade)) ** 2
    window = np.concatenate([ramp, np.ones(size * per - fade), ramp[::-1]])
    last = []
    for k in range(count):
        free = [s for s in starts if all(abs(s[1] - o) > 2 for o in last)] or starts
        n, c = free[rng.integers(len(free))]
        last = (last + [c])[-2:]
        y = pulls[n][0]
        a = c * per
        at = np.arange(k * size * per, k * size * per + len(window)) % total
        if k:                                                            # Zündungen genau übereinanderlegen
            head = out[at[:fade]]
            shifts = range(-per // 2, per // 2, 10)
            a += max(shifts, key=lambda d: np.dot(head, y[a + d:a + d + fade]) / np.linalg.norm(y[a + d:a + d + fade]))
        out[at] += y[a:a + len(window)] * window
    # auf die Zieldrehzahl umrechnen (kreisförmig, bleibt eine Schleife)
    n = round(count * size / want * SR)
    spec = np.fft.rfft(out)
    m = n // 2 + 1
    spec = spec[:m] if len(spec) >= m else np.pad(spec, (0, m - len(spec)))
    y = np.fft.irfft(spec, n)
    print(f"  {rpm:5.0f} U/min aus {names[0]}: {len(starts)} Stellen, Dehnung {np.exp(dist[names[0]]):.2f}, {n / SR:.1f} s")
    # Näher heran: auf dem Weg zum Mikrofon gehen Höhen verloren
    y = bs.spectrum_filter(y, lambda q: (np.clip(q, 300, 6000) / 300) ** .35)
    return bs.level(bs.highpass(y, 45), rms, .9)


def smooth_spectrum(x):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    p = np.abs(np.fft.rfft(x / np.sqrt(np.mean(x ** 2)))) ** 2 / len(x)
    mid = np.geomspace(40, 15000, 40)
    return mid, np.array([np.sqrt(np.mean(p[(f > m / 1.22) & (f < m * 1.22)])) for m in mid])


def match(x, target, amount=1.0):
    """Klangfarbe von x an target angleichen."""
    mid, a = smooth_spectrum(x)
    _, b = smooth_spectrum(target)
    g = np.clip(np.log(b / a), -2.3, 2.3) * amount
    return bs.spectrum_filter(x, lambda f: np.exp(np.interp(np.log(f), np.log(mid), g)))


def main():
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", sys.argv[1], "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<i2") / 32768
    pulls = {}
    for name, (a, b) in PULLS.items():
        s = x[int(a * SR):int(b * SR)]
        f0 = track(s)
        pulls[name] = flatten(s, f0)
        print(f"{name}: {f0[0] * 120:.0f} bis {f0.max() * 120:.0f} U/min")
    for name, e in ENGINES.items():
        print(name)
        rpm_at = lambda frac: e["idle"] + frac * (e["red"] - e["idle"])
        on = {}
        for k in range(1, 5):
            on[k] = loop(pulls, e["src"][k], rpm_at(bs.ON[k]), e["rms"], zlib.crc32(f"{name}{k}".encode()))
        # Alle Drehzahlen weitgehend an eine gemeinsame Klangfarbe ziehen, damit beim Überblenden nichts springt
        ref = np.concatenate([on[2], on[3]])
        for k in on:
            on[k] = bs.level(match(on[k], ref, .85), e["rms"], .9)
        synth = dict(e["synth"], idle=e["idle"], red=e["red"])
        on[0] = bs.level(match(bs.engine_loop(synth, 0.0, 1, 5), on[1], .8), e["rms"], .9)
        for k in on:
            bs.save(f"engine/{name}_on{k + 1}.wav", on[k], True)
        # Schub: gleiche Aufnahme bei dieser Drehzahl, dumpfer, jede Zündung verschieden stark
        for k, frac in enumerate(bs.OFF):
            rpm = rpm_at(frac)
            near = min(range(1, 5), key=lambda j: abs(np.log(rpm_at(bs.ON[j]) / rpm)))
            y = loop(pulls, e["src"][near], rpm, e["rms"], zlib.crc32(f"{name}off{k}".encode()))
            y = match(y, ref, .85)
            rng = np.random.default_rng(k)
            beats = max(4, round(len(y) / SR * rpm / 120 * 4))
            gain = np.interp(np.arange(len(y)) / len(y) * beats, np.arange(beats + 1), np.resize(np.exp(.35 * rng.standard_normal(beats)), beats + 1))
            bs.save(f"engine/{name}_off{k + 1}.wav", bs.level(bs.lowpass(y * gain, 700 + 700 * frac, 1), e["rms"] * .95, .9), True)


if __name__ == "__main__":
    main()
