"""Testovi za spajanje jela i ciljeve: SpajanjeLogika (spajanje.spec.luau) i serverski modul Spajanje
sa lažnim Profili/RemotesServer/Plac/PlacPrikaz/Runda/Otvaranje (spajanje_server.spec.luau).

Pokretanje:  python3 testovi/spajanje.py [putanja do luau]
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = [("Osnova", m) for m in ["Tipovi", "KonfigJela", "KonfigCiklusa", "KonfigProfila", "Inventar", "ProfilSema"]] + [
    ("Plac", "KonfigPlaca"),
    ("Plac", "KonfigSpajanja"),
    ("Plac", "SpajanjeLogika"),
    ("Powerupi", "KonfigPowerupa"),
]

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")


def citaj(*put):
    return open(os.path.join(*put), encoding="utf-8").read()


with tempfile.TemporaryDirectory() as tmp:
    for folder, m in MODULI:
        src = re.sub(r"local Osnova = script\.Parent\.Parent\.Osnova\n", "", citaj(TD, folder, m + ".luau"))
        src = re.sub(r"require\((?:script\.Parent|Osnova)\.(?:Parent\.\w+\.)?(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    shutil.copy(os.path.join(KOREN, "testovi", "spajanje.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigSpajanja.luau", "SpajanjeLogika.luau", "Inventar.luau", "ProfilSema.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    kod |= subprocess.run([luau, "spajanje.spec.luau"], cwd=tmp).returncode

    src = citaj(KOREN, "src", "ServerScriptService", "TillDawn", "Plac", "Spajanje.luau")
    src = re.sub(r'require\([^\n]*WaitForChild\("(Profili|RemotesServer|Signal|Provera|Plac|PlacPrikaz|Runda|Otvaranje|Ranac)"\)\)', r"LAZNO.\1", src)
    src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
    spec = citaj(KOREN, "testovi", "spajanje_server.spec.luau")
    spec = spec.replace("--@PROVERA@", citaj(TD, "Osnova", "Provera.luau").replace("--!strict", ""))
    spec = spec.replace("--@MODUL@", src.replace("--!strict", ""))
    open(os.path.join(tmp, "server.luau"), "w", encoding="utf-8").write(spec)
    kod |= subprocess.run([luau, "server.luau"], cwd=tmp).returncode
    sys.exit(kod)
