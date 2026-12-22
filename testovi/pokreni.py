"""Unit testovi za čiste module TillDawn/Osnova (bez Roblox-a).

Pokretanje:  python3 testovi/pokreni.py [putanja do luau]
Treba luau CLI (https://github.com/luau-lang/luau/releases, luau-ubuntu.zip / luau-windows.zip).
Skripta kopira module u privremeni folder, menja `require(script.Parent.X)` u `require("./X")`,
proveri tipove (luau-analyze, ako postoji pored luau) i pokrene testovi/osnova.spec.luau.
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OSNOVA = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn", "Osnova")
MODULI = ["Tipovi", "KonfigJela", "KonfigCiklusa", "KonfigProfila", "Inventar", "Ekonomija", "ProfilSema"]

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    for m in MODULI:
        src = open(os.path.join(OSNOVA, m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    shutil.copy(os.path.join(KOREN, "testovi", "osnova.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze] + [m + ".luau" for m in MODULI], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    r = subprocess.run([luau, "osnova.spec.luau"], cwd=tmp)
    kod |= r.returncode
    sys.exit(kod)
