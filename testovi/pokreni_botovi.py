"""Testovi za botove skrivalice: BotLogika (botovi.spec.luau) i mozgovi BotTragac + BotCuvar u lažnoj noći
od 180 s (botovi_noc.spec.luau: ravna mapa bez prepreka, prava Buka logika i domet hvatanja).

Pokretanje:  python3 testovi/pokreni_botovi.py [putanja do luau]
"""
import os, re, shutil, subprocess, sys, tempfile

KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
SS = os.path.join(KOREN, "src", "ServerScriptService", "TillDawn", "Botovi")
CISTI = [("Botovi", "KonfigBota"), ("Botovi", "BotLogika"), ("Runda", "KonfigRunde"), ("Buka", "KonfigBuke"),
         ("Buka", "BukaLogika"), ("Cuvar", "KonfigCuvara"), ("Cuvar", "CuvarLogika"), ("Skrivanje", "KonfigSkrivanja"), ("JeleSuma", "KonfigSuma")]

luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
analyze = os.path.join(os.path.dirname(luau), "luau-analyze")


def citaj(*put):
    return open(os.path.join(*put), encoding="utf-8").read()


with tempfile.TemporaryDirectory() as tmp:
    for folder, m in CISTI:
        shutil.copy(os.path.join(TD, folder, m + ".luau"), tmp)
    shutil.copy(os.path.join(KOREN, "testovi", "botovi.spec.luau"), tmp)
    kod = 0
    if os.path.exists(analyze):
        r = subprocess.run([analyze, "KonfigBota.luau", "BotLogika.luau"], cwd=tmp)
        print("luau-analyze:", "OK" if r.returncode == 0 else "GREŠKE")
        kod |= r.returncode
    kod |= subprocess.run([luau, "botovi.spec.luau"], cwd=tmp).returncode

    def mozak(ime):
        src = citaj(SS, ime + ".luau").replace("--!strict", "")
        src = re.sub(r'require\([^\n]*WaitForChild\("(Ucesnici|BotKretanje|Skrivanje|Buka|PomocCuvara|Jurnjava|Cuvar)"\)\)', r"LAZNO.\1", src)
        src = re.sub(r'require\([^\n]*WaitForChild\("(\w+)"\)\)', r'require("./\1")', src)
        return src.replace("BotKretanje.Kretac", "any")

    spec = citaj(KOREN, "testovi", "botovi_noc.spec.luau")
    spec = spec.replace("--@TRAGAC@", mozak("BotTragac")).replace("--@CUVAR@", mozak("BotCuvar"))
    red = re.search(r"for _, nacin in \{ (.*) \} do --@NACINI@", spec)
    # svaki način je zaseban proces, svi u isto vreme
    procesi = []
    for i, nacin in enumerate(re.findall(r'"[^"]+"', red.group(1))):
        ime = f"noc{i}.luau"
        open(os.path.join(tmp, ime), "w", encoding="utf-8").write(spec.replace(red.group(0), "for _, nacin in { " + nacin + " } do"))
        procesi.append(subprocess.Popen([luau, ime], cwd=tmp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True))
    for p in procesi:
        print(p.communicate()[0], end="")
        kod |= p.returncode
    sys.exit(kod)
