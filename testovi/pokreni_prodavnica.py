"""Testovi za prodavnicu bez Roblox-a: ProdavnicaLogika i serverski modul Prodavnica sa lažnim servisima.

Pokretanje:  python3 testovi/pokreni_prodavnica.py [putanja do luau]
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = [("Osnova", m) for m in ["Tipovi", "KonfigJela", "KonfigCiklusa", "KonfigProfila", "Inventar", "ProfilSema"]] + [
    ("Prodavnica", "KonfigProdavnice"),
    ("Prodavnica", "ProdavnicaLogika"),
    ("Powerupi", "KonfigPowerupa"),
    ("Plac", "KonfigSpajanja"),
    ("Plac", "SpajanjeLogika"),
]
luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")


def citaj(*put):
    return open(os.path.join(*put), encoding="utf-8").read()


with tempfile.TemporaryDirectory() as tmp:
    for folder, m in MODULI:
        src = re.sub(r"local Osnova = script\.Parent\.Parent\.Osnova\n", "", citaj(TD, folder, m + ".luau"))
        src = re.sub(r"require\((?:script\.Parent|Osnova)\.(\w+)\)", r'require("./\1")', src)
        if m == "KonfigProdavnice":
            # na sajtu proizvodi još nemaju id: proba im da redne brojeve
            broj = iter(range(101, 200))
            src = re.sub(r"\bp\(0,", lambda _: f"p({next(broj)},", src)
            src = src.replace("VelikiRanac = 0", "VelikiRanac = 901").replace("VIP = 0", "VIP = 902")
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigProdavnice.luau", "ProdavnicaLogika.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    src = citaj(KOREN, "src", "ServerScriptService", "TillDawn", "Prodavnica", "Prodavnica.luau").replace("--!strict", "")
    src = re.sub(r'require\([^\n]*WaitForChild\("(Profili|RemotesServer|TutorijalLogika|Provera)"\)\)', r"LAZNO.\1", src)
    src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
    spec = citaj(KOREN, "testovi", "prodavnica.spec.luau")
    spec = spec.replace("--@PROVERA@", citaj(TD, "Osnova", "Provera.luau").replace("--!strict", "")).replace("--@MODUL@", src)
    open(os.path.join(tmp, "prodavnica.luau"), "w", encoding="utf-8").write(spec)
    kod |= subprocess.run([luau, "prodavnica.luau"], cwd=tmp).returncode
    sys.exit(kod)
