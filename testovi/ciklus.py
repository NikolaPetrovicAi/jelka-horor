"""Unit testovi za čiste module TillDawn/Ciklus (nit T4): CiklusLogika i SvetloFaze.

Pokretanje:  python3 testovi/ciklus.py [putanja do luau]
Isto kao testovi/pokreni.py (luau CLI sa github.com/luau-lang/luau/releases).
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = [("Ciklus", "CiklusLogika"), ("Ciklus", "SvetloFaze"), ("Osnova", "KonfigCiklusa")]

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    for folder, m in MODULI:
        src = open(os.path.join(TD, folder, m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    shutil.copy(os.path.join(KOREN, "testovi", "ciklus.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze] + [m + ".luau" for _, m in MODULI] + ["ciklus.spec.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    r = subprocess.run([luau, "ciklus.spec.luau"], cwd=tmp)
    kod |= r.returncode
    sys.exit(kod)
