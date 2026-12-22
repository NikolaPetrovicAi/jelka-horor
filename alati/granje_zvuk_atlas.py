"""Zvuk prolaska kroz granje/žbun (sve sintetički, bez tuđih snimaka) u jedan atlas.
python3 granje_zvuk_atlas.py <izlazni folder>   (treba numpy, ffmpeg)
Izlaz: granje_atlas.ogg (mono 44,1 kHz) + regije.txt (ime = od, do u sekundama; prepisati u KonfigBuke.GRANJE_ZVUK_REGIJE)
Šuškanje = mnogo kratkih zrnaca filtriranog šuma (iglice o jaknu) na blagom "šššš" talasu, jače varijante imaju
i par pucketanja grančica. Svaka varijanta je drugačija (drugo seme, gustina, boja), da ne zvuči kao ista slika svuda."""
import os, subprocess, sys, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(22122026)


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


def oblik(t, s, napad, vrh):
    # brz napad, pa sporo opadanje (telo prolazi kroz granu)
    a = np.clip(t / napad, 0, 1) ** 1.5
    d = np.exp(-np.maximum(t - vrh, 0) / (s * .35))
    return a * d


def suskanje(s, gustina, svetlina, pucketa, jac):
    n = int(s * SR)
    t = np.arange(n) / SR
    o = np.zeros(n)
    env = oblik(t, s, .05 + rng.uniform(0, .05), .12 + rng.uniform(0, .1))
    # zrnca: iglice
    broj = int(gustina * s)
    for _ in range(broj):
        t0 = rng.uniform(0, s - .03)
        d = rng.uniform(.002, .012)
        m = int(d * SR)
        f0 = rng.uniform(1500, 3000) * svetlina
        z = sum_filt(m, f0, f0 * rng.uniform(2.2, 3.5)) * np.exp(-np.arange(m) / m * rng.uniform(3, 7))
        dodaj(o, z, t0, rng.uniform(.15, 1) * env[int(t0 * SR)])
    # mekan "šššš" ispod (grane klize po odeći)
    mod = .55 + .45 * sum_filt(n, 4, 18)
    o += .35 * sum_filt(n, 500 * svetlina, 4500 * svetlina) * env * mod
    # pucketanje grančica
    for _ in range(pucketa):
        t0 = rng.uniform(.03, s * .6)
        m = int(rng.uniform(.006, .018) * SR)
        k = np.arange(m) / SR
        f = rng.uniform(1800, 3200)
        klik = (sum_filt(m, 1500, 8000) * .6 + np.sin(2 * np.pi * f * k)) * np.exp(-k * rng.uniform(250, 450))
        dodaj(o, klik, t0, rng.uniform(.5, .9))
    m = int(.004 * SR)
    o[:m] *= np.linspace(0, 1, m)
    m = int(.08 * SR)
    o[-m:] *= np.linspace(1, 0, m) ** 2
    return o / (np.abs(o).max() + 1e-9) * jac


# (ime, trajanje, gustina zrnaca/s, svetlina, pucketanja, jačina)
VARIJANTE = [
    ("Tiho1", .65, 260, .85, 0, .55),
    ("Tiho2", .75, 220, .8, 0, .5),
    ("Tiho3", .6, 300, .9, 0, .55),
    ("Hod1", .85, 520, 1.0, 1, .8),
    ("Hod2", .8, 600, 1.05, 0, .8),
    ("Hod3", .9, 480, .95, 2, .8),
    ("Trk1", .9, 900, 1.1, 3, 1.0),
    ("Trk2", .85, 1000, 1.15, 2, 1.0),
]
SLOT = 1.0

def main(izlaz):
    os.makedirs(izlaz, exist_ok=True)
    o = np.zeros(int(SLOT * len(VARIJANTE) * SR))
    regije = []
    for i, (ime, s, g, sv, p, j) in enumerate(VARIJANTE):
        x = suskanje(s, g, sv, p, j)
        dodaj(o, x, i * SLOT)
        regije.append((ime, round(i * SLOT, 3), round(i * SLOT + s, 3)))
    o = o / (np.abs(o).max() + 1e-9) * .89
    wav = os.path.join(izlaz, "granje_atlas.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((o * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6",
                    os.path.join(izlaz, "granje_atlas.ogg")], check=True)
    os.remove(wav)
    with open(os.path.join(izlaz, "regije.txt"), "w", encoding="utf-8") as f:
        for ime, a, b in regije:
            f.write(f"{ime} = {a}, {b}\n")
    print(open(os.path.join(izlaz, "regije.txt")).read())

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "granje_zvuk")
