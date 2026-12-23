"""Testovi zvučne slike igre (TillDawn/Zvuk).   python3 testovi/pokreni_zvuk.py [putanja do luau]
Logika i regije + cela runda pravog Zvuk.client-a na lažnom Robloxu. NE zamenjuje slušanje u Studiju."""
import os, re, shutil, subprocess, sys, tempfile
KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn")
cita = lambda *p: open(os.path.join(*p), encoding="utf-8").read()
luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
OKR = "game, workspace, Instance, Vector3, NumberRange, Enum, Random, os, task, require"
with tempfile.TemporaryDirectory() as tmp:
    pisi = lambda ime, s: open(os.path.join(tmp, ime + ".luau"), "w", encoding="utf-8").write(s)
    lazno = lambda s: s.replace("--!strict", "", 1)
    glava = "local P = require('./lazni_zvuk'); local _o = P.okruzenje; local " + OKR + " = " + ", ".join("_o." + x for x in OKR.split(", ")) + "\n"
    konfig = re.sub(r'= "",', '= "rbxassetid://1",', cita(TD, "Zvuk", "KonfigZvuka.luau"))  # testira se i pre uvoza
    pisi("KonfigZvuka", "local NumberRange = { new = function(a, b) return { Min = a, Max = b } end }\n" + lazno(konfig))
    pisi("ZvukLogika", cita(TD, "Zvuk", "ZvukLogika.luau"))
    pisi("RundaKlijent", glava + lazno(cita(TD, "Runda", "RundaKlijent.luau")))
    pisi("Signal", "local task = { spawn = function(f, ...) f(...) end }\n" + lazno(cita(TD, "Osnova", "Signal.luau")))
    pisi("zvuk_klijent", "return function(" + OKR + ")\n" + lazno(cita(KOREN, "src/StarterPlayer/StarterPlayerScripts/TillDawn/Zvuk/Zvuk.client.luau")) + "\nend")
    pisi("lazni_zvuk", cita(KOREN, "testovi", "lazni_zvuk.luau"))
    spec = cita(KOREN, "testovi", "zvuk.spec.luau").replace('local K = require("./KonfigZvuka")', '''local K = require("./KonfigZvuka")
P.regije = [[''' + cita(KOREN, "izvoz/zvuk_igre/regije.txt") + ''']]
P.moduli.KonfigZvuka = K; P.moduli.ZvukLogika = require("./ZvukLogika"); P.moduli.Signal = require("./Signal"); P.moduli.RundaKlijent = require("./RundaKlijent")
do local o = P.okruzenje; local f = require("./zvuk_klijent"); P.kod = function() f(''' + ", ".join("o." + x for x in OKR.split(", ")) + ''') end end''', 1)
    pisi("zvuk.spec", spec)
    sys.exit(subprocess.run([luau, "zvuk.spec.luau"], cwd=tmp).returncode)
