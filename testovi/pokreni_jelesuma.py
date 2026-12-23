"""Testovi za jele u rundi i ranac, bez Roblox-a: čisti moduli (jelesuma.spec.luau) i serverski moduli
JeleSuma + Ranac sa lažnim servisima (jele_ranac_server.spec.luau).

Pokretanje:  python3 testovi/pokreni_jelesuma.py [putanja do luau]
Isto kao testovi/pokreni.py (T1): kopira module u privremeni folder, menja require(script...)
u require("./X"), proveri tipove (luau-analyze) i pokrene testovi/jelesuma.spec.luau.
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RS = os.path.join(KOREN, "src", "ReplicatedStorage")
MODULI = {
    "Tipovi": os.path.join(RS, "TillDawn", "Osnova"),
    "KonfigJela": os.path.join(RS, "TillDawn", "Osnova"),
    "KonfigCiklusa": os.path.join(RS, "TillDawn", "Osnova"),
    "KonfigProfila": os.path.join(RS, "TillDawn", "Osnova"),
    "Inventar": os.path.join(RS, "TillDawn", "Osnova"),
    "ProfilSema": os.path.join(RS, "TillDawn", "Osnova"),
    "KonfigRunde": os.path.join(RS, "TillDawn", "Runda"),
    "KonfigRanca": os.path.join(RS, "TillDawn", "Ranac"),
    "KonfigSuma": os.path.join(RS, "TillDawn", "JeleSuma"),
    "Raspored": os.path.join(RS, "TillDawn", "JeleSuma"),
    "Biomi": RS,
}

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    for m, folder in MODULI.items():
        src = open(os.path.join(folder, m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script(?:\.Parent)+(?:\.\w+)*\.(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    shutil.copy(os.path.join(KOREN, "testovi", "jelesuma.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigSuma.luau", "Raspored.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    r = subprocess.run([luau, "jelesuma.spec.luau"], cwd=tmp)
    kod |= r.returncode

    # serverski moduli: teme i Roblox servisi su lažni (LAZNO), čisti moduli su pravi
    LAZNI = "Profili|RemotesServer|Signal|Buka|Runda|KonfigOtvaranja|Biomi"
    spec = open(os.path.join(KOREN, "testovi", "jele_ranac_server.spec.luau"), encoding="utf-8").read()
    for oznaka, put in {
        "--@PROVERA@": os.path.join(RS, "TillDawn", "Osnova", "Provera.luau"),
        "--@RANAC@": os.path.join(KOREN, "src", "ServerScriptService", "TillDawn", "Ranac", "Ranac.luau"),
        "--@SUMA@": os.path.join(KOREN, "src", "ServerScriptService", "TillDawn", "JeleSuma", "JeleSuma.luau"),
    }.items():
        src = open(put, encoding="utf-8").read().replace("--!strict", "")
        src = re.sub(r'require\([^\n]*WaitForChild\("(%s|Provera|Ranac)"\)\)' % LAZNI, r"LAZNO.\1", src)
        src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
        spec = spec.replace(oznaka, src)
    open(os.path.join(tmp, "server.luau"), "w", encoding="utf-8").write(spec)
    kod |= subprocess.run([luau, "server.luau"], cwd=tmp).returncode
    sys.exit(kod)
