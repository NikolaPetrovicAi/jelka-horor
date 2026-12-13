"""
ZVUK KORAKA: ATLAS  (alat, ne ide u igru; pokreće se na PC-u ili u oblaku)

Od skinutih CC0 paketa koraka pravi JEDAN zvučni fajl (atlas) sa svim pojedinačnim koracima
jedan za drugim, i spisak segmenata (od-do u sekundama) po vrsti podloge.
Zašto jedan fajl: Roblox ograničava broj audio upload-a mesečno; skripta ZvukKoraka pušta samo
deo atlasa (Sound.PlaybackRegion).

Upotreba:
  python zvuk_koraka_atlas.py <folder izvor> <folder izlaz>
Izlaz:
  ZvukoviKoraka_Atlas.ogg   (mono 44100 Hz, OGG Vorbis)
  segmenti.json             { vrsta: [[od, do], ...] }
  segmenti_luau.txt         jedna linija po vrsti, "od-do;od-do;..." (za atribute Sound-a)
  izvestaj.txt              koji fajl je dao koji segment
Treba: pip install soundfile numpy
"""
import json
import os
import re
import sys

import numpy as np
import soundfile as sf

SR = 44100
PAUZA = 0.30  # tišina između segmenata u atlasu
MAX_PO_VRSTI = 8
MIN_DUZ, MAX_DUZ = 0.07, 0.85  # sekundi po koraku

# (vrsta, regex na relativnu putanju malim slovima) — prvi koji se poklopi odlučuje
PRAVILA = [
    ("Led", r"oga_snow_corsica.*ice"),
    ("DubokSneg", r"oga_snow_corsica"),
    ("Sneg", r"kenney.*footstep_snow"),
    ("Zemlja", r"kenney.*footstep_grass"),
    ("Drvo", r"(kenney.*footstep_wood|oga_tinyworlds.*wood)"),
    ("Kamen", r"(kenney.*footstep_concrete|oga_tinyworlds.*stone)"),
    ("Sljunak", r"oga_[^/]*gravel|oga_tinyworlds.*gravel"),
    ("Blato", r"oga_[^/]*mud|oga_tinyworlds.*mud"),
    ("Iglice", r"oga_tinyworlds.*lea"),
    ("Metal", r"kenney.*impactmetal_light"),
    ("LedPuca", r"oga_ice_ignasd"),
]
VRSTE_LIMIT = {"LedPuca": 3}

# Opciono: pravila.json u folderu izvora zamenjuje PRAVILA (lakše menjanje izbora bez izmene skripte):
#   [["Sneg", "oga_snow_fresh_.*"], ["UtabanSneg", "oga_snow_packed_.*"], ...]   (redosled bitan)
# i "preskoci": regex-i fajlova koji se ne koriste, u preskoci.json: ["kenney.*footstep_concrete", ...]


def ucitaj(put):
    x, sr = sf.read(put, dtype="float32", always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        n = int(round(len(x) * SR / sr))
        x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x).astype("float32")
    return x


def ovojnica(x, prozor=0.01):
    w = max(1, int(SR * prozor))
    e = np.sqrt(np.convolve(x * x, np.ones(w) / w, mode="same"))
    return e


def podeli(e, s0, k):
    """Deli dug komad na udarce: udarac počinje gde ovojnica naglo poraste (onset)."""
    w = int(0.05 * SR)
    sub = e[s0:k]
    vrh = float(sub.max())
    onseti = []
    posl = -10 * SR
    korak = int(0.005 * SR)
    for t in range(w, len(sub) - korak, korak):
        pre = float(sub[max(0, t - w):t].mean())
        sad = float(sub[t:t + korak * 4].max())
        if sad > vrh * 0.35 and sad > pre * 2.2 and t - posl > int(0.25 * SR):
            onseti.append(t)
            posl = t
    out = []
    for a, b in zip(onseti, onseti[1:] + [len(sub)]):
        a0 = max(0, a - int(0.01 * SR))
        b = min(b, a0 + int(MAX_DUZ * SR))
        if (b - a0) / SR >= MIN_DUZ:
            out.append((s0 + a0, s0 + b))
    return out


def pisi_ogg(put, a):
    # u delovima: libsndfile 1.2.x na Windows-u pada (stack overflow) kad ceo Vorbis ide jednim pozivom
    with sf.SoundFile(put, "w", SR, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(a), 4096):
            f.write(a[i:i + 4096])


def iseci(x):
    """Podeli snimak na pojedinačne udarce (koraci razdvojeni tišinom)."""
    e = ovojnica(x)
    vrh = float(e.max()) if len(e) else 0.0
    if vrh <= 1e-5:
        return []
    # prag: ispod vrha, ali iznad šuma snimka (snimci sa više koraka imaju šum između njih)
    sum_ = float(np.percentile(e, 25))
    prag = vrh * 10 ** (-32 / 20)
    if len(x) > 1.0 * SR:  # samo duži snimci (više koraka); kratki jednokoračni ostaju na -32 dB
        prag = max(prag, sum_ * 3.0, vrh * 0.06 if sum_ > vrh * 0.02 else 0.0)
    iznad = e > prag
    segs = []
    i, n = 0, len(x)
    min_tisina = int(0.06 * SR)
    while i < n:
        if not iznad[i]:
            i += 1
            continue
        s = i
        tiho = 0
        j = i
        while j < n and tiho < min_tisina:
            tiho = 0 if iznad[j] else tiho + 1
            j += 1
        k = j - tiho
        s0 = max(0, s - int(0.008 * SR))
        k = min(n, k + int(0.04 * SR))
        if (k - s0) / SR > MAX_DUZ * 1.4:
            # predugačko: više koraka bez prave tišine između -> seci na lokalnim minimumima ovojnice
            segs.extend(podeli(e, s0, k))
        elif (k - s0) / SR >= MIN_DUZ:
            segs.append((s0, k))
        i = j
    out = []
    for s, k in segs:
        y = x[s:k].copy()
        if len(y) > MAX_DUZ * SR:
            y = y[: int(MAX_DUZ * SR)]
        # zvuk mora da bude dovoljno glasan u odnosu na ceo snimak (bez šuma između koraka)
        if np.sqrt(np.mean(y * y)) < vrh * 0.08:
            continue
        fi, fo = int(0.003 * SR), min(int(0.06 * SR), len(y) // 3)
        y[:fi] *= np.linspace(0, 1, fi)
        y[-fo:] *= np.linspace(1, 0, fo)
        out.append(y)
    return out


def glasnoca(y):
    # glasnoća udarca: RMS najglasnijih 50 ms
    e = ovojnica(y, 0.05)
    return float(e.max())


def main(izvor, izlaz):
    os.makedirs(izlaz, exist_ok=True)
    fajlovi = []
    for kor, _, imena in os.walk(izvor):
        for ime in sorted(imena):
            if ime.lower().endswith((".ogg", ".wav", ".flac", ".mp3")):
                put = os.path.join(kor, ime)
                rel = os.path.relpath(put, izvor).replace("\\", "/").lower()
                fajlovi.append((rel, put))
    fajlovi.sort()
    pravila = PRAVILA
    pj = os.path.join(izvor, "pravila.json")
    if os.path.exists(pj):
        with open(pj, encoding="utf-8") as f:
            pravila = [tuple(x) for x in json.load(f)]
    preskoci = []
    sj = os.path.join(izvor, "preskoci.json")
    if os.path.exists(sj):
        with open(sj, encoding="utf-8") as f:
            preskoci = json.load(f)
    fajlovi = [(r, p) for r, p in fajlovi if not any(re.search(x, r) for x in preskoci)]
    po_vrsti = {}
    izv = []
    for rel, put in fajlovi:
        vrsta = None
        for v, rx in pravila:
            if re.search(rx, rel):
                vrsta = v
                break
        if not vrsta:
            continue
        try:
            komadi = iseci(ucitaj(put))
        except Exception as e:  # noqa
            izv.append(f"GRESKA {rel}: {e}")
            continue
        for k, y in enumerate(komadi):
            po_vrsti.setdefault(vrsta, []).append((rel, k, y))
    atlas = [np.zeros(int(0.05 * SR), dtype="float32")]
    t = 0.05
    segmenti = {}
    for vrsta in sorted(po_vrsti):
        lista = po_vrsti[vrsta]
        lim = VRSTE_LIMIT.get(vrsta, MAX_PO_VRSTI)
        # ravnomerno iz svih fajlova (ne svih 8 iz jednog snimka)
        if len(lista) > lim:
            idx = np.linspace(0, len(lista) - 1, lim).round().astype(int)
            lista = [lista[i] for i in sorted(set(idx))]
        # isti nivo unutar vrste (glasnoća vrste se podešava u skripti)
        for rel, k, y in lista:
            g = glasnoca(y)
            if g > 0:
                y = y * (0.25 / g)
            vrh = np.abs(y).max()
            if vrh > 0.89:
                y = y * (0.89 / vrh)
            d = len(y) / SR
            segmenti.setdefault(vrsta, []).append([round(t, 3), round(t + d, 3)])
            izv.append(f"{vrsta:10s} {t:8.3f}-{t + d:8.3f}  {rel} #{k}")
            atlas.append(y.astype("float32"))
            atlas.append(np.zeros(int(PAUZA * SR), dtype="float32"))
            t += d + PAUZA
    a = np.concatenate(atlas)
    pisi_ogg(os.path.join(izlaz, "ZvukoviKoraka_Atlas.ogg"), a)
    with open(os.path.join(izlaz, "segmenti.json"), "w", encoding="utf-8") as f:
        json.dump(segmenti, f, indent=1)
    with open(os.path.join(izlaz, "segmenti_luau.txt"), "w", encoding="utf-8") as f:
        for v, s in segmenti.items():
            f.write(v + " = " + ";".join(f"{a_:.3f}-{b_:.3f}" for a_, b_ in s) + "\n")
    with open(os.path.join(izlaz, "izvestaj.txt"), "w", encoding="utf-8") as f:
        f.write(f"atlas {len(a) / SR:.1f} s, fajlova {len(fajlovi)}\n")
        f.write("\n".join(izv) + "\n")
    print(f"atlas {len(a) / SR:.1f} s")
    for v, s in segmenti.items():
        print(f"{v}: {len(s)}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
