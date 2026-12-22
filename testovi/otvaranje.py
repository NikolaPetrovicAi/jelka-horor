"""Unit testovi za otvaranje jela: KonfigOtvaranja, OtvaranjeLogika, KonfigPowerupa (otvaranje.spec.luau)
i serverski modul Otvaranje sa lažnim Profili/RemotesServer/MessagingService (otvaranje_server.spec.luau).

Pokretanje:  python3 testovi/otvaranje.py [putanja do luau]
Isto kao testovi/pokreni.py (luau CLI sa github.com/luau-lang/luau/releases).
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
MODULI = [
    ("Otvaranje", "KonfigOtvaranja"),
    ("Otvaranje", "OtvaranjeLogika"),
    ("Powerupi", "KonfigPowerupa"),
    ("Skinovi", "KonfigSkinova"),
]
# Color3 ne postoji van Roblox-a: test dobija prostu zamenu
COLOR3 = "local Color3 = { fromRGB = function(r: number, g: number, b: number): any return { r, g, b } end }\n"

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    for folder, m in MODULI:
        src = open(os.path.join(TD, folder, m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script\.Parent\.(?:Parent\.\w+\.)?(\w+)\)", r'require("./\1")', src)
        if "Color3" in src:
            src = src.replace("--!strict\n", "--!strict\n" + COLOR3, 1).replace(": Color3", ": any")
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    shutil.copy(os.path.join(KOREN, "testovi", "otvaranje.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze] + [m + ".luau" for _, m in MODULI], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    r = subprocess.run([luau, "otvaranje.spec.luau"], cwd=tmp)
    kod |= r.returncode

    # serverski modul: pravi Inventar/Provera/Sema, lažni servisi iz otvaranje_server.spec.luau
    for m in ["Tipovi", "KonfigJela", "KonfigCiklusa", "KonfigProfila", "Inventar", "ProfilSema"]:
        src = open(os.path.join(TD, "Osnova", m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    put = os.path.join(KOREN, "src", "ServerScriptService", "TillDawn", "Otvaranje", "Otvaranje.luau")
    src = open(put, encoding="utf-8").read()
    src = re.sub(r'local (\w+) = require\(.*WaitForChild\("(Profili|RemotesServer|Signal|Provera)"\)\)', r"local \1 = LAZNO.\2", src)
    src = re.sub(r'require\(.*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
    spec = open(os.path.join(KOREN, "testovi", "otvaranje_server.spec.luau"), encoding="utf-8").read()
    prov = open(os.path.join(TD, "Osnova", "Provera.luau"), encoding="utf-8").read()
    spec = spec.replace("--@PROVERA@", prov.replace("--!strict", "")).replace("--@MODUL@", src.replace("--!strict", ""))
    open(os.path.join(tmp, "server.luau"), "w", encoding="utf-8").write(spec)
    r = subprocess.run([luau, "server.luau"], cwd=tmp)
    kod |= r.returncode
    sys.exit(kod)
