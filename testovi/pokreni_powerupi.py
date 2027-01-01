"""Testovi za powerupe u rundi, bez Roblox-a: serverski moduli teme Powerupi sa lažnim servisima i temama.

Pokretanje:  python3 testovi/pokreni_powerupi.py [putanja do luau]
Ubacuje Radnje, EfektiTragaca, EfektiCuvara i Powerupi u testovi/powerupi.spec.luau; konfizi, logika i Inventar su pravi.
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RS = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
SSS = os.path.join(KOREN, "src", "ServerScriptService", "TillDawn", "Powerupi")
MODULI = {
    "KonfigPowerupa": "Powerupi", "KonfigEfekata": "Powerupi", "PowerupLogika": "Powerupi",
    "KonfigSuma": "JeleSuma", "KonfigBuke": "Buka", "BukaLogika": "Buka",
    "Tipovi": "Osnova", "KonfigProfila": "Osnova", "KonfigJela": "Osnova", "KonfigCiklusa": "Osnova",
    "Inventar": "Osnova", "ProfilSema": "Osnova",
}
LAZNI = "Signal|Ucesnici|RemotesServer|Profili|Buka|Skrivanje|Cuvar|Runda|BotIgrac|BotLik|BotKretanje|Radnje|EfektiTragaca|EfektiCuvara"

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")

with tempfile.TemporaryDirectory() as tmp:
    for m, folder in MODULI.items():
        src = open(os.path.join(RS, folder, m + ".luau"), encoding="utf-8").read()
        src = re.sub(r"require\(script(?:\.Parent)+(?:\.\w+)*\.(\w+)\)", r'require("./\1")', src)
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(src)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigPowerupa.luau", "KonfigEfekata.luau", "PowerupLogika.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    spec = open(os.path.join(KOREN, "testovi", "powerupi.spec.luau"), encoding="utf-8").read()
    for ime in ["Radnje", "EfektiTragaca", "EfektiCuvara", "Powerupi"]:
        src = open(os.path.join(SSS, ime + ".luau"), encoding="utf-8").read().replace("--!strict", "")
        src = re.sub(r'require\([^\n]*WaitForChild\("(%s)"\)\)' % LAZNI, r"LAZNO.\1", src)
        src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
        spec = spec.replace("--@%s@" % ime, src)
    open(os.path.join(tmp, "powerupi.luau"), "w", encoding="utf-8").write(spec)
    kod |= subprocess.run([luau, "powerupi.luau"], cwd=tmp).returncode
    sys.exit(kod)
