"""Zvukovi powerupa (sve sintetički, bez tuđih snimaka) u jedan atlas.
python3 powerupi_zvuk_atlas.py <izlazni folder>   (treba numpy, ffmpeg)
Izlaz: powerupi_atlas.ogg (mono 44,1 kHz) + regije.txt (ime = od, do u sekundama; prepisati u KonfigEfekata.REGIJE)."""
import os, subprocess, sys, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(23122026)


def vreme(s):
    return np.arange(int(s * SR)) / SR


def sum_filt(n, f0, f1):
    F = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    F *= np.exp(-.5 * ((np.log(np.maximum(f, 1)) - np.log(np.sqrt(f0 * f1))) / (np.log(f1 / f0) / 2)) ** 2)
    x = np.fft.irfft(F, n)
    return x / (np.abs(x).max() + 1e-9)


def dodaj(o, x, t0, g=1.0):
    i = int(t0 * SR)
    n = min(len(x), len(o) - i)
    if n > 0:
        o[i:i + n] += x[:n] * g


def rezonanca(x, vrhovi):
    # grlo vrane: pojačaj nekoliko opsega
    F = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = sum(j * np.exp(-.5 * ((f - c) / w) ** 2) for c, w, j in vrhovi)
    return np.fft.irfft(F * g, len(x))


def kra(s, osnova):
    t = vreme(s)
    f = osnova * (1 + .12 * np.sin(np.pi * t / s) - .18 * (t / s) ** 2) * (1 + .02 * sum_filt(len(t), 20, 90))
    faza = 2 * np.pi * np.cumsum(f) / SR
    izvor = sum(np.sin(k * faza) / k ** .6 for k in range(1, 14))
    hrapavo = .6 + .4 * np.sign(np.sin(2 * np.pi * 62 * t)) * np.abs(np.sin(2 * np.pi * 62 * t)) ** .5
    x = izvor * hrapavo + 2.2 * sum_filt(len(t), 900, 4500)
    x = rezonanca(x, [(1150, 260, 1.0), (1800, 350, .8), (3100, 600, .35), (480, 150, .25)])
    env = np.clip(t / .025, 0, 1) * np.clip((s - t) / .09, 0, 1)
    x *= env
    return x / np.abs(x).max()


def graktanje():
    o = np.zeros(int(.7 * SR))
    dodaj(o, kra(.29, 560), 0, 1)
    dodaj(o, kra(.32, 520), .36, .85)
    return o


def zvek(f, s, prig):
    t = vreme(s)
    return sum(np.sin(2 * np.pi * f * r * t + rng.uniform(0, 6)) * a * np.exp(-t * prig * (1 + .5 * i))
               for i, (r, a) in enumerate([(1, 1), (2.76, .7), (5.4, .45), (8.9, .25)]))


def lanac():
    o = np.zeros(int(1.4 * SR))
    # čeljust klopne, pa lanac zvecka sve ređe
    n = int(.08 * SR)
    dodaj(o, sum_filt(n, 300, 5000) * np.exp(-vreme(.08) * 60), 0, 1.4)
    dodaj(o, zvek(310, .5, 9), 0, .5)
    t0 = .06
    while t0 < 1.2:
        dodaj(o, zvek(rng.uniform(1100, 2900), .16, rng.uniform(28, 55)), t0, rng.uniform(.15, .45) * (1.25 - t0))
        t0 += rng.exponential(.022 + .05 * t0)
    return o


def grana():
    o = np.zeros(int(.9 * SR))
    for t0, g in [(0, 1.3), (.035, .8), (.09, .6)] + [(rng.uniform(.12, .7), rng.uniform(.08, .3)) for _ in range(14)]:
        d = rng.uniform(.02, .07)
        t = vreme(d)
        x = sum_filt(len(t), 700, 7000) * np.exp(-t * rng.uniform(70, 160))
        x += .7 * np.sin(2 * np.pi * rng.uniform(300, 700) * t) * np.exp(-t * 90)
        dodaj(o, x, t0, g)
    return o


def udar():
    t = vreme(1.2)
    f = 38 + 60 * np.exp(-t * 16)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 4.5)
    x += .5 * sum_filt(len(t), 90, 700) * np.exp(-t * 12)
    x += .12 * sum_filt(len(t), 1500, 6000) * np.exp(-t * 5)  # sneg se rasprsne
    return x


def zvecak():
    o = np.zeros(int(.4 * SR))
    for f in (3400, 4150, 5200, 4600):
        dodaj(o, zvek(f, .3, rng.uniform(16, 26)), rng.uniform(0, .07), .5)
    return o


def dah():
    t = vreme(1.2)
    a = sum_filt(len(t), 500, 2600) * np.sin(np.pi * np.clip(t / .5, 0, 1)) ** 1.5
    b = sum_filt(len(t), 250, 1400) * np.sin(np.pi * np.clip((t - .45) / .75, 0, 1)) ** 1.5
    return a + .9 * b


izlaz = sys.argv[1]
os.makedirs(izlaz, exist_ok=True)
celo, regije, poz = [np.zeros(int(.05 * SR))], [], .05
for ime, fn, glasno in [("Graktanje", graktanje, .9), ("Lanac", lanac, .9), ("Grana", grana, .95),
                        ("Udar", udar, .95), ("Zvecak", zvecak, .6), ("Dah", dah, .6)]:
    x = fn()
    x = x / np.abs(x).max() * glasno
    x[-200:] *= np.linspace(1, 0, 200)
    celo += [x, np.zeros(int(.2 * SR))]
    regije.append(f"{ime} = {poz:.3f}, {poz + len(x) / SR:.3f}")
    poz += len(x) / SR + .2
sve = np.concatenate(celo)
wav = os.path.join(izlaz, "_atlas.wav")
with wave.open(wav, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((np.clip(sve, -1, 1) * 32767).astype("<i2").tobytes())
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                os.path.join(izlaz, "powerupi_atlas.ogg")], check=True)
os.remove(wav)
open(os.path.join(izlaz, "regije.txt"), "w", encoding="utf-8").write("\n".join(regije) + "\n")
print("\n".join(regije))
