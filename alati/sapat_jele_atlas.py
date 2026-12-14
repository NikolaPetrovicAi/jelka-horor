"""Šapat ukletih jela (nit T6): pravi sintetički šapat (bez tuđih snimaka, bez licence) u jedan atlas.

Pokretanje:  python3 alati/sapat_jele_atlas.py <izlazni folder>
Treba: numpy, ffmpeg (sa libvorbis).
Izlaz: sapat_atlas.ogg (mono 44,1 kHz) + regije.txt ("od-do;od-do..." za atribut "Regije" na Sound-u).

Kako: beli šum se u STFT-u boji formantima samoglasnika (kao kad se šapuće: nema glasa, samo vazduh),
slogovi imaju svoje anvelope, ubačeni su suglasnici "s", "š", "h", "f", na kraju kratka jeka.
Svaki šapat je drugačiji (seme), nijedna reč nije prava reč — samo osećaj da drvo nešto govori.
"""
import os, subprocess, sys, wave
import numpy as np

SR = 44100
N = 1024
HOP = 256
rng = np.random.default_rng(14122026)

# formanti (Hz) šaputanih samoglasnika
SAMOGLASNICI = {
    "a": (800, 1250, 2600), "e": (500, 1900, 2600), "i": (320, 2300, 3000),
    "o": (500, 900, 2500), "u": (350, 750, 2400),
}
SUGLASNICI = {  # (centar Hz, širina Hz)
    "s": (6500, 2500), "š": (3200, 1500), "h": (1500, 2500), "f": (5000, 4000),
}
frek = np.fft.rfftfreq(N, 1 / SR)


def gaus(c, w):
    return np.exp(-0.5 * ((frek - c) / w) ** 2)


def slog_plan(n_slogova):
    """lista okvira: (spektralna anvelopa, glasnoća)"""
    okviri = []
    for _ in range(n_slogova):
        if rng.random() < 0.7:
            c, w = SUGLASNICI[rng.choice(list(SUGLASNICI))]
            dug = int(rng.uniform(0.05, 0.14) * SR / HOP)
            env = gaus(c, w) * 0.8
            for k in range(dug):
                okviri.append((env, 0.5 + 0.5 * np.sin(np.pi * (k + 1) / (dug + 1))))
        v = SAMOGLASNICI[rng.choice(list(SAMOGLASNICI))]
        v2 = SAMOGLASNICI[rng.choice(list(SAMOGLASNICI))]
        dug = int(rng.uniform(0.12, 0.3) * SR / HOP)
        for k in range(dug):
            t = k / max(1, dug - 1)
            f1, f2, f3 = [(1 - t * 0.4) * a + t * 0.4 * b for a, b in zip(v, v2)]
            env = gaus(f1, 90) + 0.8 * gaus(f2, 130) + 0.35 * gaus(f3, 220) + 0.05
            jac = np.sin(np.pi * (k + 1) / (dug + 1)) ** 0.6
            okviri.append((env, jac))
        if rng.random() < 0.35:  # kratka pauza
            for _ in range(int(rng.uniform(0.04, 0.1) * SR / HOP)):
                okviri.append((np.zeros_like(frek), 0.0))
    return okviri


def sapat(n_slogova):
    okviri = slog_plan(n_slogova)
    duz = len(okviri) * HOP + N
    izlaz = np.zeros(duz)
    prozor = np.hanning(N)
    nagib = (frek / 1000 + 0.3) ** -0.3  # malo manje visokih
    nagib[0] = 0
    for i, (env, jac) in enumerate(okviri):
        if jac <= 0:
            continue
        sp = np.fft.rfft(rng.standard_normal(N) * prozor)
        sp *= env * nagib * jac
        izlaz[i * HOP:i * HOP + N] += np.fft.irfft(sp, N) * prozor
    # spora drhtavica glasnoće (dah)
    t = np.arange(duz) / SR
    izlaz *= 0.85 + 0.15 * np.sin(2 * np.pi * rng.uniform(3, 6) * t)
    # jeka: kratak rep od opadajućeg šuma (FFT konvolucija)
    rep_n = int(0.6 * SR)
    rep = rng.standard_normal(rep_n) * np.exp(-np.arange(rep_n) / (0.12 * SR)) * 0.08
    rep[0] = 1.0
    m = 1 << int(np.ceil(np.log2(duz + rep_n)))
    izlaz = np.fft.irfft(np.fft.rfft(izlaz, m) * np.fft.rfft(rep, m), m)[: duz + rep_n]
    # fade in/out
    f = int(0.02 * SR)
    izlaz[:f] *= np.linspace(0, 1, f)
    izlaz[-f * 5:] *= np.linspace(1, 0, f * 5)
    return izlaz / (np.abs(izlaz).max() + 1e-9) * 0.8


def main():
    izl = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(izl, exist_ok=True)
    tisina = np.zeros(int(0.5 * SR))
    delovi, regije, poz = [], [], 0.0
    for n in [3, 4, 5, 3, 6, 4, 2, 5, 7, 3]:
        s = sapat(n)
        regije.append(f"{poz:.2f}-{poz + len(s) / SR:.2f}")
        delovi += [s, tisina]
        poz += (len(s) + len(tisina)) / SR
    sve = np.concatenate(delovi)
    wav = os.path.join(izl, "sapat_atlas.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(sve, -1, 1) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                    os.path.join(izl, "sapat_atlas.ogg")], check=True)
    open(os.path.join(izl, "regije.txt"), "w").write(";".join(regije) + "\n")
    print(f"{len(regije)} šapata, {poz:.1f} s ->", izl)
    print(";".join(regije))


if __name__ == "__main__":
    main()
