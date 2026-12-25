"""Testovi za novčiće bez Roblox-a: NovciciLogika i serverski modul Novcici sa lažnim servisima.

Pokretanje:  python3 testovi/pokreni_novcici.py [putanja do luau]
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")


def citaj(*put):
    return open(os.path.join(*put), encoding="utf-8").read()


with tempfile.TemporaryDirectory() as tmp:
    for folder, m in [("Novcici", "KonfigNovcica"), ("Novcici", "NovciciLogika"), ("JeleSuma", "KonfigSuma"), ("JeleSuma", "Raspored")]:
        src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', citaj(TD, folder, m + ".luau"))
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigNovcica.luau", "NovciciLogika.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    src = citaj(KOREN, "src", "ServerScriptService", "TillDawn", "Novcici", "Novcici.luau").replace("--!strict", "")
    src = re.sub(r'require\([^\n]*WaitForChild\("(Profili|RemotesServer|Runda|Skrivanje|Biomi)"\)\)', r"LAZNO.\1", src)
    src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
    spec = citaj(KOREN, "testovi", "novcici.spec.luau").replace("--@MODUL@", src)
    open(os.path.join(tmp, "novcici.luau"), "w", encoding="utf-8").write(spec)
    kod |= subprocess.run([luau, "novcici.luau"], cwd=tmp).returncode
    sys.exit(kod)
