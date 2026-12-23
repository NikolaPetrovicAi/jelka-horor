"""Zvučna slika igre Till Dawn: sve sintetički (bez tuđih snimaka). Melodija: Silent Night (Gruber, 1818, javno dobro).
python3 alati/zvuk_igre.py izvoz/zvuk_igre [ime ...]     treba numpy, scipy, ffmpeg
Petlje su kružne: svaki događaj i odjek koji pređe kraj nastavlja se na početku, pa nema šava."""
import os, subprocess, sys, zlib
import numpy as np
from scipy.signal import lfilter, fftconvolve
from scipy.io import wavfile

SR = 44100
rng = np.random.default_rng(1)


# ---------------------------------------------------------------- osnovno
def novo(s): return np.zeros((2, int(s * SR)))
def hz(m): return 440 * 2 ** ((m - 69) / 12)   # MIDI nota -> Hz


def dodaj(o, x, t, g=1.0, pan=0.0, krug=True):
    """mono x u stereo o od trenutka t (s); krug = višak ide na početak"""
    L, R = np.cos((pan + 1) * np.pi / 4) * g * 1.2, np.sin((pan + 1) * np.pi / 4) * g * 1.2
    n, i = o.shape[1], int(t * SR)
    if krug:
        i %= n
        while len(x):
            k = min(len(x), n - i)
            o[0, i:i + k] += x[:k] * L; o[1, i:i + k] += x[:k] * R
            x, i = x[k:], 0
    else:
        k = min(len(x), n - i)
        if k > 0:
            o[0, i:i + k] += x[:k] * L; o[1, i:i + k] += x[:k] * R


def sum_(n, f0, f1, strmina=1.0):
    """periodičan šum u opsegu f0..f1 (log-gaus), norm. na rms 1"""
    F = np.fft.rfft(rng.standard_normal(n)); f = np.maximum(np.fft.rfftfreq(n, 1 / SR), .01)
    F *= np.exp(-.5 * ((np.log(f) - np.log(np.sqrt(f0 * f1))) / (np.log(f1 / f0) / 2 / strmina)) ** 2)
    x = np.fft.irfft(F, n); return x / (x.std() + 1e-12)


def talas(n, spor, brz, lo=0., hi=1.):
    """periodična spora kriva lo..hi (naleti vetra)"""
    k = max(256, int(n / SR * 40)); F = np.fft.rfft(rng.standard_normal(k)); f = np.fft.rfftfreq(k, n / SR / k)
    F[(f < spor) | (f > brz)] = 0; y = np.fft.irfft(F, k); y = (y - y.min()) / (y.max() - y.min())
    return lo + (hi - lo) * np.interp(np.arange(n) / n * k, np.arange(k + 1), np.append(y, y[0]))


def odjek(o, s=2.5, mokro=.3, tamno=3500, krug=True):
    m = int(s * SR); t = np.arange(m) / SR; iz = o.copy()
    for c in (0, 1):
        ir = rng.standard_normal(m) * np.exp(-6.9 * t / s) * np.clip(t / .015, 0, 1)
        F = np.fft.rfft(ir); f = np.fft.rfftfreq(m, 1 / SR)
        ir = np.fft.irfft(F / (1 + (f / tamno) ** 2) * (f > 90), m); ir /= np.sqrt((ir ** 2).sum())
        w = fftconvolve(o[c], ir)
        n = o.shape[1]; r = w[:n].copy()
        if krug: r[:min(n, len(w) - n)] += w[n:2 * n]
        iz[c] += mokro * r
    return iz


# ---------------------------------------------------------------- instrumenti
def zvonce(m, s=2.6, svetlo=1.0):          # muzička kutija
    t = np.arange(int(s * SR)) / SR; f = hz(m); y = 0
    for k, a, d in ((1, 1, 1.5), (2.0, .28, 2.4), (3.01, .2, 4), (5.4, .16 * svetlo, 8), (8.9, .08 * svetlo, 16)):
        if f * k < 16000: y = y + a * np.sin(2 * np.pi * f * k * t) * np.exp(-d * t)
    klik = sum_(len(t), 3000, 9000) * np.exp(-t * 400) * .05
    return (y + klik) * np.clip(t / .002, 0, 1) * np.clip((s - t) / .2, 0, 1) * .5


def zica(m, s=3.0, meko=.5):               # gitara (Karplus-Strong)
    f = hz(m); N = SR / f - .5; Ni = int(N); n = int(s * SR); x = np.zeros(n)
    e = lfilter([1 - meko], [1, -meko], rng.uniform(-1, 1, Ni)); x[:Ni] = e - e.mean()
    fr = N - Ni; g = .5 ** (1 / (f * 1.1)); a = np.zeros(Ni + 3); a[0] = 1
    a[Ni] -= g * .5 * (1 - fr); a[Ni + 1] -= g * .5; a[Ni + 2] -= g * .5 * fr
    y = lfilter([1], a, x); t = np.arange(n) / SR
    return y / np.abs(y).max() * np.clip((s - t) / .3, 0, 1) * .6


def jastuk(ms, s, napad=1.2, pusti=1.5, tamno=900, vib=.12):   # topao/hladan akord
    n = int(s * SR); t = np.arange(n) / SR; y = np.zeros(n)
    for m in ms:
        for det in (-.07, .0, .06):
            f = hz(m + det); fi = 2 * np.pi * f * t + vib * np.sin(2 * np.pi * rng.uniform(3.5, 5) * t + rng.uniform(0, 6))
            for k in range(1, 14):
                if f * k > 9000: break
                y += np.sin(k * fi + rng.uniform(0, 6)) / k / (1 + (f * k / tamno) ** 2)
    return y / (3 * len(ms)) * np.clip(t / napad, 0, 1) ** 1.5 * np.clip((s - t) / pusti, 0, 1) ** 1.2


def hor(m, s, samogl=((600, 1), (1040, .5), (2250, .2)), napad=1.5, pusti=1.8):   # daleki hor "aa"
    n = int(s * SR); t = np.arange(n) / SR; y = np.zeros(n)
    for _ in range(4):
        f = hz(m + rng.uniform(-.12, .12)); lut = np.cumsum(sum_(n, .5, 5)) / SR * .5
        fi = 2 * np.pi * (f * t + lut + .02 * np.sin(2 * np.pi * rng.uniform(4.5, 5.6) * t))
        for k in range(1, int(4000 / f)):
            F = f * k; a = sum(g * np.exp(-.5 * ((F - c) / (90 + c * .07)) ** 2) for c, g in samogl) + .15 / k
            y += a * np.sin(k * fi + rng.uniform(0, 6))
    return y / 5 * np.clip(t / napad, 0, 1) ** 1.5 * np.clip((s - t) / pusti, 0, 1) ** 1.5


def zvono(m, s=7, udar=1.0):               # veliko zvono (Dawn Bell / kapela)
    t = np.arange(int(s * SR)) / SR; f = hz(m); y = 0
    for k, a, d in ((.5, .5, .35), (1, .9, .5), (1.19, .55, .7), (1.5, .3, .9), (2, .6, 1), (2.52, .25, 1.6), (3.0, .2, 2), (4.1, .15 * udar, 3), (5.4, .1 * udar, 5)):
        y = y + a * (np.sin(2 * np.pi * f * k * t) + np.sin(2 * np.pi * (f * k + .6) * t)) * np.exp(-d * t)
    return y * np.clip(t / .004, 0, 1) * np.clip((s - t) / .8, 0, 1) * .25


def srce(jac=1.0):
    o = np.zeros(int(.8 * SR))
    for t0, g in ((0, 1), (.24, .7)):
        t = np.arange(int(.3 * SR)) / SR; f = 46 + 45 * np.exp(-t * 45)
        x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 15) + .25 * np.sin(4 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 26) + .30 * np.sin(2 * np.pi * 7 * np.cumsum(f) / SR) * np.exp(-t * 34) + .10 * sum_(len(t), 300, 900) * np.exp(-t * 45)
        i = int(t0 * SR); o[i:i + len(x)] += x * g * jac * np.clip(t / .004, 0, 1) * np.clip((.3 - t) / .05, 0, 1)
    return o


def skripa(s, f0, f1, hrap=28):            # drvo/daska škripi (niz sitnih zapinjanja kroz rezonance)
    n = int(s * SR); t = np.arange(n) / SR; u = t / s
    br = hrap * (.6 + .9 * np.sin(np.pi * u) ** 2) * (1 + .25 * np.interp(t, np.linspace(0, s, 12), rng.standard_normal(12)))
    faz = np.cumsum(np.maximum(br, 4)) / SR; imp = (np.diff(np.floor(faz), prepend=0) > 0) * rng.uniform(.4, 1, n)
    y = np.zeros(n); c = f0 + (f1 - f0) * u.mean()
    for k, g in ((1, 1), (1.62, .6), (2.7, .4), (4.3, .18)):
        r = np.exp(-np.pi * 55 * k ** .5 / SR); w = 2 * np.pi * c * k / SR
        y += g * lfilter([1 - r], [1, -2 * r * np.cos(w), r * r], imp)
    y *= np.sin(np.pi * u) ** .7; return y / (np.abs(y).max() + 1e-9)


def sova(f=370):
    o = np.zeros(int(2.6 * SR))
    for t0, d, k in ((0, .28, 1), (.5, .16, .97), (.74, .16, .97), (1.1, .55, .93)):
        t = np.arange(int(d * SR)) / SR; e = np.sin(np.pi * t / d) ** .8
        fi = 2 * np.pi * np.cumsum(f * k * (1 + .035 * np.sin(np.pi * t / d))) / SR
        i = int(t0 * SR); o[i:i + len(t)] += e * (np.sin(fi) + .12 * np.sin(2 * fi) + .05 * sum_(len(t), 300, 900))
    return o


def kap(f=1100):
    t = np.arange(int(.18 * SR)) / SR
    return np.sin(2 * np.pi * np.cumsum(f * (1 + 1.1 * np.clip(t / .05, 0, 1))) / SR) * np.exp(-t * 38) * np.clip(t / .002, 0, 1)


def metal(f, s=1.6, d=3.0):                # lanac, šina, lim
    t = np.arange(int(s * SR)) / SR
    return sum(a * np.sin(2 * np.pi * f * k * t + k) * np.exp(-d * k ** .5 * t) for k, a in ((1, 1), (1.47, .7), (2.09, .6), (2.56, .4), (3.9, .3), (5.1, .15))) * np.clip(t / .001, 0, 1) * .4


def ptica(br=5):
    d = .09; o = np.zeros(int((br * .13 + .1) * SR)); f0 = rng.uniform(2700, 4200)
    for i in range(br):
        t = np.arange(int(d * SR)) / SR; f = f0 * (1 + rng.uniform(-.12, .12) + .28 * np.sin(np.pi * t / d * rng.uniform(.7, 1.8)))
        a = int(i * .13 * SR); o[a:a + len(t)] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 2 * rng.uniform(.5, 1)
    return o


def vetar(s, opsezi, naleti=(.03, .25)):
    """opsezi: (f0, f1, jačina, najmanje) – svaki ima svoje nalete, levo i desno različito"""
    n = int(s * SR); o = np.zeros((2, n))
    for f0, f1, g, lo in opsezi:
        e = talas(n, *naleti, lo, 1)
        for c in (0, 1): o[c] += g * sum_(n, f0, f1) * (.7 * e + .3 * talas(n, *naleti, lo, 1))
    return o


def zvizduk(s, f, g):                      # vetar kroz pukotinu: uzak opseg koji luta
    n = int(s * SR); x = sum_(n, 1.5, 14); y = np.zeros(n)
    luta = talas(n, .05, .4, -.12, .12); faz = 2 * np.pi * np.cumsum(f * (1 + luta)) / SR
    y = (np.sin(faz) * (1 + .5 * x) + .4 * np.sin(2.01 * faz) * x) * talas(n, .04, .22, 0, 1) ** 3
    y *= np.clip(np.arange(n) / 2000, 0, 1) * np.clip((n - np.arange(n)) / 2000, 0, 1)
    return y * g


def vatra(s):
    n = int(s * SR); o = np.zeros((2, n))
    e = talas(n, .3, 3, .55, 1)
    for c in (0, 1): o[c] += (.032 * sum_(n, 60, 260) + .012 * sum_(n, 500, 2500)) * e
    for _ in range(int(s * 13)):
        m = int(rng.uniform(.002, .02) * SR); f = rng.uniform(900, 4500)
        z = sum_(m, f, f * 2.5) * np.exp(-np.arange(m) / m * 5)
        dodaj(o, z, rng.uniform(0, s), .06 * rng.pareto(2.2) if rng.random() < .8 else .17, rng.uniform(-.5, .5))
    return np.clip(o, -.6, .6)


# ---------------------------------------------------------------- melodija (doba, C-dur, 3/4)
_g = [(67, 1.5), (69, .5), (67, 1), (64, 3)]
_a = [(69, 2), (69, 1), (72, 1.5), (71, .5), (69, 1)]
TIHA = _g + _g + [(74, 2), (74, 1), (71, 3), (72, 2), (72, 1), (67, 3)] + _a + _g + _a + _g + \
    [(74, 2), (74, 1), (77, 1.5), (74, .5), (71, 1), (72, 3), (76, 3), (72, 1.5), (67, .5), (64, 1), (67, 1.5), (65, .5), (62, 1), (60, 6)]
C, G, F, Am = (48, 55, 60, 64), (43, 55, 59, 62), (41, 53, 57, 60), (45, 52, 57, 60)
TAKTOVI = [C, C, C, C, G, G, C, Am, F, F, C, C, F, F, C, Am, G, G, C, Am, C, G, C, C]
MOL = {4: 3, 9: 8, 11: 10}


def mol(m): return m - m % 12 + MOL.get(m % 12, m % 12)


# ---------------------------------------------------------------- ŠUMA PO BIOMU
def suma_sever():      # Blackwood: gusta, duboka, jele stenju, sova
    s = 40; o = vetar(s, [(70, 260, .05, .25), (260, 1100, .035, .1), (1500, 5000, .008, .0)])
    for t, f in ((6, 170), (17.5, 130), (29, 205), (35, 150)): dodaj(o, skripa(rng.uniform(1.4, 2.6), f, f * 1.2, 24), t, .11, rng.uniform(-.8, .8))
    dodaj(o, sova(), 11.5, .10, -.6); dodaj(o, sova(330), 25.2, .055, .7)
    return odjek(o, 3.2, .5, 2200)


def suma_istok():      # The Old Mine: šuplje, kapanje, lift i šine zvone
    s = 40; o = vetar(s, [(45, 130, .075, .4), (130, 420, .03, .1), (450, 1500, .012, .05)], (.03, .15))
    for f, g in ((98, .012), (147, .008)): dodaj(o, zvizduk(s, f, g), 0)
    t = 1.0
    while t < s - 1:
        dodaj(o, kap(rng.choice([820, 1010, 1240])), t, rng.uniform(.06, .15), rng.uniform(-.7, .7)); t += rng.uniform(1.4, 4.2)
    for t, f in ((9, 210), (22.4, 165), (33, 240)): dodaj(o, metal(f, 3, 1.5), t, .09, rng.uniform(-.8, .8))
    dodaj(o, skripa(2.8, 420, 520, 34), 15, .08, .6)
    return odjek(o, 4.5, .85, 2600)


def suma_jug():        # Frozen Sawmill: otvoreno, vetar kroz daske, lanac, tabla
    s = 40; o = vetar(s, [(110, 420, .045, .15), (500, 2200, .026, .05), (2500, 8000, .008, 0)], (.05, .4))
    dodaj(o, zvizduk(s, 520, .016), 0, 1, -.4); dodaj(o, zvizduk(s, 690, .010), 0, 1, .5)
    for t in (4, 5.7, 19, 20.6, 22.1, 31): dodaj(o, skripa(rng.uniform(.6, 1.1), 330, 420, 40), t, .09, .5)
    for t0 in (12.4, 27.2, 36):
        for k in range(rng.integers(3, 6)): dodaj(o, metal(rng.uniform(1300, 2300), .5, 9), t0 + k * rng.uniform(.09, .2), rng.uniform(.03, .07), -.5)
    dodaj(o, skripa(.5, 160, 150, 60), 15.5, .12, .1)
    return odjek(o, 1.8, .3, 4000)


def suma_zapad():      # Mourning Birch: tanko, tiho, kapela u daljini
    s = 40; o = vetar(s, [(300, 1200, .022, .1), (1800, 6500, .014, .05), (60, 160, .03, .3)], (.03, .2))
    dodaj(o, zvizduk(s, 880, .007), 0, 1, .3); dodaj(o, zvizduk(s, 1175, .004), 0, 1, -.4)
    for t in (8, 26): dodaj(o, zvono(58, 8, .3), t, .12, -.5)
    for t, f in ((14, 480), (33.5, 560)): dodaj(o, skripa(.9, f, f, 30), t, .05, .6)
    for m, t in ((62, 17), (61, 20.5)): dodaj(o, hor(m, 6), t, .035, .2)
    return odjek(o, 5, .8, 3000)


# ---------------------------------------------------------------- RUNDA: 3 sloja istih petlji, igra ih meša po daljini
DR = 48  # s, sve tri petlje iste dužine


def dron():
    n = DR * SR; t = np.arange(n) / SR; o = np.zeros((2, n))
    for m, g in ((24, .5), (31, .22), (36, .3), (37, .06), (43, .07)):
        f = round(hz(m) * DR) / DR                      # ceo broj perioda = bez šava
        for c in (0, 1):
            y = sum(np.sin(2 * np.pi * f * k * t + rng.uniform(0, 6)) / k ** .95 for k in range(1, 15))
            o[c] += g * y * talas(n, .03, .15, .35, 1)
    for c in (0, 1): o[c] += .12 * sum_(n, 50, 170) * talas(n, .03, .2, .2, 1)
    for c in (0, 1): o[c] += .11 * sum_(n, 380, 900) * talas(n, .06, .3, 0, 1) ** 2      # dah, da se ton čuje i na telefonu
    return o * .16


def runda1():        # daleko: dubok ton i slomljena muzička kutija (Silent Night u molu, sa rupama)
    o = dron() * .75; doba = .75; t = 1.5
    for i, (m, d) in enumerate(TIHA[:4] + [(0, 5)] + TIHA[4:8] + [(0, 6)] + TIHA[8:14] + [(0, 5)] + TIHA[19:23]):
        if m and rng.random() > .1:
            f = mol(m) + 12 + rng.choice([0, 0, 0, -.22, .16, -.38]); dodaj(o, zvonce(f, 2.6, .6), t + rng.normal(0, .02), .075, .25 * np.sin(i))
        t += d * doba * (1 + (.05 if i % 4 == 3 else 0))
    return odjek(o, 4.5, .8, 2600)


def runda2():          # bliže: otkucaj srca (60/min) + sitno drhtanje žica
    o = novo(DR); n = o.shape[1]
    for k in range(DR): dodaj(o, srce(), k, .5 if k % 4 else .58)
    for c in (0, 1): o[c] += .022 * sum_(n, 700, 2600) * (.5 + .5 * np.sin(2 * np.pi * 8 * np.arange(n) / SR)) ** 3 * talas(n, .05, .2, .2, 1)
    for i, t in enumerate(range(0, DR, 8)): dodaj(o, jastuk((48, 51, 54) if i % 2 else (48, 53, 54), 9.5, 2.5, 2.5, 1500), t, .15, 0)
    return odjek(o, 2, .25, 1800)


def runda3():          # tik iza tebe: visoke žice u klasteru, dupli puls
    o = novo(DR); n = o.shape[1]; t = np.arange(n) / SR
    for c, ms in enumerate(((84, 85, 90), (84.3, 87, 91))):
        for m in ms:
            f = hz(m); trem = .6 + .4 * np.sin(2 * np.pi * 11 * t + rng.uniform(0, 6))
            o[c] += .010 * np.sin(2 * np.pi * np.round(f * DR) / DR * t + .8 * np.sin(2 * np.pi * 5 * t)) * trem * talas(n, .1, .5, .4, 1)
    for k in range(DR * 2): dodaj(o, srce(.8)[:int(.3 * SR)], k * .5 + .0, .34)
    for i, tt in enumerate(range(0, DR, 6)): dodaj(o, jastuk((66, 67, 72, 73), 7, 1.5, 2, 2200, .5), tt, .10, (-.3, .3)[i % 2])
    return odjek(o, 2.2, .3, 4000)


# ---------------------------------------------------------------- SVITANJE: tačno 30 s
def svitanje():
    s = 34; o = novo(s); n = o.shape[1]; t = np.arange(n) / SR
    d = dron()[:, :n] * np.clip(1 - t / 16, 0, 1) ** 1.2
    akordi = [(48, 55, 60, 63), (44, 51, 60, 63), (41, 53, 60, 65), (43, 55, 62, 65), (48, 55, 64, 67), (48, 60, 64, 67, 72)]
    for i, a in enumerate(akordi): dodaj(o, jastuk(a, 7.5, 2, 2.5, 700 + 380 * i), i * 5, .10 + .045 * i, 0, False)
    tt = 11.0
    for m, du in TIHA[:8]: dodaj(o, zvonce(m + 12), tt, .10, .2, False); tt += du * .72
    for m, du in ((72, 1.5), (76, .5), (79, 1), (84, 3)): dodaj(o, zvonce(m), tt, .11, -.1, False); tt += du * .6
    for t0 in (20, 25, 30): dodaj(o, zvono(60, 7 if t0 < 30 else 4), t0, .10 + .012 * (t0 - 20), 0, False)
    for _ in range(16): dodaj(o, ptica(rng.integers(3, 7)), 15 + 15 * rng.random() ** .7, .018, rng.uniform(-.9, .9), False)
    o = odjek(o, 3.5, .4, 4000, False) + d
    return o * np.clip((s - t) / 3, 0, 1) * np.clip(t / .5, 0, 1)


# ---------------------------------------------------------------- PLAC I TRG
DOBA = .64


def _podloga(s, g=.10):
    o = novo(s)
    for i, a in enumerate(TAKTOVI): dodaj(o, jastuk(a[1:], 3 * DOBA + 1.6, .9, 1.4, 650), i * 3 * DOBA, g)
    return o


def plac():          # muzička kutija + topao jastuk
    s = 78 * DOBA; o = _podloga(s); t = 0
    for i, (m, d) in enumerate(TIHA): dodaj(o, zvonce(m + 12, 3), t + rng.normal(0, .006), .13, .15 * np.sin(i)); t += d * DOBA
    for i, a in enumerate(TAKTOVI + [C, G]):
        dodaj(o, zica(a[0], 2.6, .8), i * 3 * DOBA, .16, -.1)
        for k in (1, 2): dodaj(o, zvonce(a[1 + k] + 12, 1.6, .4), (i * 3 + k) * DOBA, .035, .35)
    dodaj(o, jastuk(C[1:], 5, 1, 2, 650), 72 * DOBA, .10)
    return odjek(o, 2.4, .35, 4500) + vatra(s) * .55


def trg():             # sama lomača i žamor zvončića; bez muzike
    s = 24; o = vatra(s) * 1.3 + vetar(s, [(200, 900, .008, .2)])
    for _ in range(9): dodaj(o, zvonce(rng.choice([84, 88, 91, 96]), 2), rng.uniform(0, s), .018, rng.uniform(-.8, .8))
    return odjek(o, 1.2, .15)


# ---------------------------------------------------------------- KRATKI UDARCI
def pocetak():
    o = novo(6.5); dodaj(o, zvono(41, 6, .6), 1.3, .5, 0, False)
    n = int(1.4 * SR); u = np.arange(n) / n; dodaj(o, sum_(n, 200, 1600) * u ** 3 * np.clip((1 - u) / .03, 0, 1), 0, .11, 0, False)
    dodaj(o, zvono(65, 5), 1.3, .22, 0, False); dodaj(o, srce(1.3), 1.3, .6, 0, False); dodaj(o, jastuk((48, 49, 54), 4.5, .8, 3, 1800), 1.4, .3, 0, False)
    return odjek(o, 3.5, .45, 2500, False)


def uhvacen():         # mek pad u sneg i zatamnjenje, bez jump scare-a
    o = novo(4.5); n = int(.5 * SR); t = np.arange(n) / SR
    dodaj(o, np.sin(2 * np.pi * np.cumsum(38 + 70 * np.exp(-t * 14)) / SR) * np.exp(-t * 7), .05, .75, 0, False)
    dodaj(o, sum_(n, 300, 2200) * np.exp(-t * 11), .06, .30, 0, False)
    n = int(3.2 * SR); u = np.arange(n) / n
    for m in (67, 70, 73): dodaj(o, np.sin(2 * np.pi * np.cumsum(hz(m - 7 * u ** .6)) / SR) * (1 - u) ** 1.6 * np.clip(u / .05, 0, 1), .15, .13, 0, False)
    return odjek(o, 2.8, .5, 1600, False)


def pobeda():
    o = novo(5)
    for i, m in enumerate((67, 72, 76, 79, 84)): dodaj(o, zvonce(m, 3), i * .14, .22, (i - 2) * .2, False); dodaj(o, zica(m - 12, 2.5, .5), i * .14, .2, 0, False)
    dodaj(o, jastuk((48, 60, 64, 67), 4, .3, 2.5, 1600), .5, .3, 0, False); dodaj(o, zvono(60, 4), .75, .16, 0, False)
    return odjek(o, 2.2, .35, 5000, False)


def poraz():
    o = novo(6); t = 0
    for m, d in ((67, 1.5), (69, .5), (67, 1), (63, 3)): dodaj(o, zvonce(mol(m) + rng.uniform(-.25, .1), 3, .5), t, .24, 0, False); t += d * (.42 + t * .05)
    dodaj(o, jastuk((36, 48, 51, 54), 5, 1.5, 3, 500), .8, .35, 0, False)
    return odjek(o, 3.5, .6, 2000, False)


def ui(vrsta):
    def x(notes, s=1.2, g=.3, boja=.4):
        o = novo(s)
        for m, t in notes: dodaj(o, zvonce(m, min(1.1, s - t), boja), t, g, 0, False)
        return o
    n = int(.05 * SR); t = np.arange(n) / SR; drvo = np.sin(2 * np.pi * 620 * t) * np.exp(-t * 110) + .3 * sum_(n, 800, 3000) * np.exp(-t * 300)
    if vrsta == 'klik': o = novo(.25); dodaj(o, drvo, .005, .4, 0, False); return o
    if vrsta == 'otvori': o = x([(72, .0), (79, .07)], 1, .16); dodaj(o, drvo, 0, .25, 0, False); return o
    if vrsta == 'zatvori': o = x([(79, .0), (72, .07)], 1, .13); dodaj(o, drvo, 0, .25, 0, False); return o
    if vrsta == 'glas': return odjek(x([(76, 0), (83, .09)], 1.4, .24), 1, .2, krug=False)
    if vrsta == 'greska': o = novo(.5); [dodaj(o, np.repeat(drvo, 2) * .9, a, .4, 0, False) for a in (0, .13)]; return o
    if vrsta == 'nagrada': return odjek(x([(72, 0), (76, .08), (79, .16), (84, .24), (88, .32)], 2, .2, 1), 1.5, .3, krug=False)
    if vrsta == 'spojeno': o = x([(67, 0), (74, .12), (79, .24), (86, .36)], 2.2, .2, 1); dodaj(o, jastuk((60, 67, 72), 1.8, .2, 1.2, 1500), .1, .2, 0, False); return odjek(o, 1.8, .35, krug=False)
    if vrsta == 'otkucaj': return x([(84, 0)], .5, .2, .1)


def klik():            # Listener klikće grlom (3D, daje smer): tri niza, razmak 3 s
    o = novo(9)
    for t0, br, r in ((.02, 6, .19), (3.02, 9, .13), (6.02, 5, .24)):
        for k in range(br):
            n = int(.09 * SR); t = np.arange(n) / SR; f = rng.uniform(300, 360)
            z = (np.sin(2 * np.pi * f * t) + .6 * np.sin(2 * np.pi * f * 2.7 * t)) * np.exp(-t * 75) + .25 * sum_(n, 900, 3500) * np.exp(-t * 200)
            dodaj(o, z, t0 + k * r * (1 + .05 * k), .30 * (.6 + .4 * np.sin(np.pi * (k + 1) / (br + 1))), 0, False)
    o = odjek(o, .9, .25, 2200, False)          # kratak odjek: svaki niz stane u svoja 3 s
    return np.repeat(o.mean(0, keepdims=True), 2, 0)


UI = ['klik', 'otvori', 'zatvori', 'glas', 'greska', 'otkucaj', 'nagrada', 'spojeno']
# ime: (funkcija, ciljna glasnoća). Glasnoća u igri je u KonfigZvuka.
PETLJE = {
    'suma_sever': (suma_sever, -24), 'suma_istok': (suma_istok, -24), 'suma_jug': (suma_jug, -24), 'suma_zapad': (suma_zapad, -24),
    'runda1': (runda1, -25), 'runda2': (runda2, -23), 'runda3': (runda3, -22),
    'plac': (plac, -21), 'trg': (trg, -24), 'svitanje': (svitanje, -20), 'klik': (klik, -22),
}
UDARCI = {'pocetak': (pocetak, -18), 'uhvacen': (uhvacen, -19), 'pobeda': (pobeda, -18), 'poraz': (poraz, -20)}
UDARCI.update({'ui_' + v: ((lambda v=v: ui(v)), -22) for v in UI})
SVE = {**PETLJE, **UDARCI}
_kes = {}


def glasnoca(o):       # gruba K-težina, dovoljna da zvuci budu međusobno ujednačeni
    n = o.shape[1]; F = np.fft.rfft(o, axis=1); f = np.fft.rfftfreq(n, 1 / SR)
    w = (f ** 2 / (f ** 2 + 60 ** 2)) * (1 + .58 * f ** 2 / (f ** 2 + 1500 ** 2)); x = np.fft.irfft(F * w, n)
    b = int(.4 * SR); p = np.add.reduceat((x ** 2).sum(0), np.arange(0, n, b)) / b
    p = p[p > p.max() * .01]; return -.69 + 10 * np.log10(p.mean())


def PRAVI(ime):
    if ime not in _kes:
        global rng; rng = np.random.default_rng(zlib.crc32(ime.encode()))
        fn, cilj = SVE[ime]; o = fn(); o = o - o.mean(1, keepdims=True)
        if cilj is not None: o = o * 10 ** ((cilj - glasnoca(o)) / 20)
        v = np.abs(o).max()
        if v > .89: o = np.where(np.abs(o) > .7, np.sign(o) * (.7 + .22 * np.tanh((np.abs(o) - .7) / .22)), o)  # mek limiter
        _kes[ime] = o
    return _kes[ime]


def snimi(o, ime, iz):
    w = f'{iz}/{ime}.wav'; wavfile.write(w, SR, (o.T * 32767).astype(np.int16))
    mono = ['-ac', '1'] if ime == 'klik' else []
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w, *mono, '-c:a', 'libvorbis', '-q:a', '5', f'{iz}/{ime}.ogg'], check=True); os.remove(w)
    print(f'{ime:12} {o.shape[1]/SR:5.1f} s  vrh {np.abs(o).max():.2f}', flush=True)


if __name__ == '__main__':
    iz = sys.argv[1]; os.makedirs(iz, exist_ok=True)
    for ime in sys.argv[2:] or [*PETLJE, 'udarci']:
        if ime != 'udarci': snimi(PRAVI(ime), ime, iz); continue
        delovi, regije, t = [], [], .05                  # atlas: tišina između, granice u regije.txt (prepisati u KonfigZvuka.REGIJE)
        delovi.append(np.zeros((2, int(.05 * SR))))
        for u in UDARCI:
            o = PRAVI(u); d = o.shape[1] / SR; regije.append(f'{u.removeprefix("ui_")} = {t:.3f}, {t + d:.3f}')
            delovi += [o, np.zeros((2, int(.12 * SR)))]; t += d + int(.12 * SR) / SR
        snimi(np.concatenate(delovi, 1), 'udarci', iz); open(f'{iz}/regije.txt', 'w').write('\n'.join(regije) + '\n')
