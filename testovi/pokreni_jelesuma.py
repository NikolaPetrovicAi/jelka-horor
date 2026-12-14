"""Unit testovi za čiste module TillDawn/JeleSuma (nit T6), bez Roblox-a.

Pokretanje:  python3 testovi/pokreni_jelesuma.py [putanja do luau]
Isto kao testovi/pokreni.py (T1): kopira module u privremeni folder, menja require(script...)
u require("./X"), proveri tipove (luau-analyze) i pokrene testovi/jelesuma.spec.luau.
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RS = os.path.join(KOREN, "src", "ReplicatedStorage")
MODULI = {
    "KonfigJela": os.path.join(RS, "TillDawn", "Osnova"),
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
    sys.exit(kod)
