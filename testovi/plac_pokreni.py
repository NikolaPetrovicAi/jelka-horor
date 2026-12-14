"""Unit testovi za čiste module TillDawn/Plac (nit T7), bez Roblox-a.

Pokretanje:  python3 testovi/plac_pokreni.py [putanja do luau]
Kopira module Osnova + Plac u privremeni folder, menja require(script.Parent.X) / require(Osnova.X)
u require("./X"), proveri tipove (luau-analyze) i pokrene testovi/plac.spec.luau.
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = {
    "Osnova": ["Tipovi", "KonfigJela", "KonfigCiklusa", "Ekonomija"],
    "Plac": ["KonfigPlaca", "PlacLogika"],
}

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    imena = []
    for folder, lista in MODULI.items():
        for m in lista:
            src = open(os.path.join(TD, folder, m + ".luau"), encoding="utf-8").read()
            src = re.sub(r"local Osnova = script\.Parent\.Parent\.Osnova\n", "", src)
            src = re.sub(r"require\((?:script\.Parent|Osnova)\.(\w+)\)", r'require("./\1")', src)
            open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
            imena.append(m + ".luau")
    shutil.copy(os.path.join(KOREN, "testovi", "plac.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze] + imena, cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    r = subprocess.run([luau, "plac.spec.luau"], cwd=tmp)
    kod |= r.returncode
    sys.exit(kod)
