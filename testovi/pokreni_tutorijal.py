"""Testovi za tutorijal bez Roblox-a: TutorijalLogika i serverski modul Tutorijal sa lažnim servisima.

Pokretanje:  python3 testovi/pokreni_tutorijal.py [putanja do luau]
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = [("Tutorijal", "KonfigTutorijala"), ("Tutorijal", "TutorijalLogika"), ("Plac", "KonfigSpajanja"), ("Runda", "RundaLogika")]
MODULI += [("Osnova", m) for m in ("KonfigProfila", "Tipovi", "Inventar", "ProfilSema", "KonfigJela", "KonfigCiklusa")]
luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")


def citaj(*put):
    return open(os.path.join(*put), encoding="utf-8").read()


with tempfile.TemporaryDirectory() as tmp:
    for folder, m in MODULI:
        src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', citaj(TD, folder, m + ".luau"))
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigTutorijala.luau", "TutorijalLogika.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    src = citaj(KOREN, "src", "ServerScriptService", "TillDawn", "Tutorijal", "Tutorijal.luau").replace("--!strict", "")
    src = re.sub(r'require\([^\n]*WaitForChild\("(Profili|RemotesServer|Runda|SmeProbu|Novcici)"\)\)', r"LAZNO.\1", src)
    src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
    profili = citaj(KOREN, "src", "ServerScriptService", "TillDawn", "Osnova", "Profili.luau").replace("--!strict", "")
    profili = re.sub(r'require\([^\n]*WaitForChild\("(RemotesServer|Signal)"\)\)', r"LAZNO.\1", profili)
    profili = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', profili)
    spec = citaj(KOREN, "testovi", "tutorijal.spec.luau").replace("--@MODUL@", src).replace("--@PROFILI@", profili)
    open(os.path.join(tmp, "tutorijal.luau"), "w", encoding="utf-8").write(spec)
    kod |= subprocess.run([luau, "tutorijal.luau"], cwd=tmp).returncode
    sys.exit(kod)
