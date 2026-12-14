"""Unit testovi za čiste module TillDawn/UI (Kompas, UIFormat) — nit T8.

Pokretanje:  python3 testovi/pokreni_ui.py [putanja do luau]
Isto kao pokreni.py (Osnova): kopira module u privremeni folder, menja require u "./X",
proveri tipove (luau-analyze, ako postoji pored luau) i pokrene testovi/ui.spec.luau.
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = {
    "Kompas": os.path.join(TD, "UI"),
    "UIFormat": os.path.join(TD, "UI"),
    "KonfigJela": os.path.join(TD, "Osnova"),
    "Tipovi": os.path.join(TD, "Osnova"),
    "KonfigCiklusa": os.path.join(TD, "Osnova"),
    "Ekonomija": os.path.join(TD, "Osnova"),
}

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    for m, folder in MODULI.items():
        src = open(os.path.join(folder, m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    shutil.copy(os.path.join(KOREN, "testovi", "ui.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "Kompas.luau", "UIFormat.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    r = subprocess.run([luau, "ui.spec.luau"], cwd=tmp)
    kod |= r.returncode
    sys.exit(kod)
