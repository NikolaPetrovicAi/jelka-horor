"""Testovi predstave otvaranja jele (OtvaranjeFX).   python3 testovi/pokreni_otvaranje_fx.py [putanja do luau]
1) čista matematika: KonfigFX, TokFX, MereFX (otvaranje_fx.spec.luau)
2) proba cele predstave na lažnom Robloxu (otvaranje_fx_proba.luau): sve retkosti, vrste, preskakanje, otkazivanje.
   Hvata greške u izvršavanju; NE zamenjuje probu u Studiju (izgled, zvuk, kamera)."""
import os, re, shutil, subprocess, sys, tempfile
KOREN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = os.path.join(KOREN, "src", "ReplicatedStorage", "TillDawn"); KL = os.path.join(KOREN, "src", "StarterPlayer", "StarterPlayerScripts", "TillDawn")
MODULI = {**{m: os.path.join(TD, "OtvaranjeFX") for m in ("KonfigFX", "TokFX", "MereFX", "ModelJele")},
          **{m: os.path.join(KL, "OtvaranjeFX") for m in ("OtvaranjeFX", "ScenaFX", "NatpisFX", "OkvirFX", "NagradaFX", "ZvukFX", "StubFX")},
          "Signal": os.path.join(TD, "Osnova"), "KonfigSkinova": os.path.join(TD, "Skinovi"), "Stil": os.path.join(KL, "UI"), "ZnakStrane": os.path.join(KL, "UI"), "KonfigPowerupa": os.path.join(TD, "Powerupi"), "SlikeUI": os.path.join(TD, "UI")}
luau = sys.argv[1] if len(sys.argv) > 1 else (shutil.which("luau") or "luau")
with tempfile.TemporaryDirectory() as tmp:
    lazni = open(os.path.join(KOREN, "testovi", "lazni_roblox.luau"), encoding="utf-8").read(); open(os.path.join(tmp, "lazni_roblox.luau"), "w", encoding="utf-8").write(lazni)
    for m, folder in MODULI.items():
        s = open(os.path.join(folder, m + ".luau"), encoding="utf-8").read()
        s = re.sub(r'require\([^\n]*?WaitForChild\("(\w+)"\)\)', r'require("./\1")', s); s = re.sub(r"require\(script\.Parent\.(\w+)\)", r'require("./\1")', s)
        if m not in ("KonfigFX", "TokFX", "MereFX", "Signal"):  # u istom redu, da brojevi redova u greškama ostanu tačni
            s = 'local _L = require("./lazni_roblox"); local game, workspace, script, Instance, Enum, Vector3, Vector2, CFrame, Color3, UDim, UDim2, NumberRange, NumberSequence, NumberSequenceKeypoint, ColorSequence, TweenInfo, Font, OverlapParams, task, warn = _L.game, _L.workspace, _L.script("' + m + '"), _L.Instance, _L.Enum, _L.Vector3, _L.Vector2, _L.CFrame, _L.Color3, _L.UDim, _L.UDim2, _L.NumberRange, _L.NumberSequence, _L.NumberSequenceKeypoint, _L.ColorSequence, _L.TweenInfo, _L.Font, nil, _L.task, _L.warn; ' + s.replace("--!strict", "", 1).lstrip("\n")
        else: s = s.replace("task.spawn", "(function(f, ...) f(...) end)") if m == "Signal" else s
        open(os.path.join(tmp, m + ".luau"), "w", encoding="utf-8").write(s)
    kod = 0
    for t in ("otvaranje_fx.spec.luau", "otvaranje_fx_proba.luau"):
        shutil.copy(os.path.join(KOREN, "testovi", t), tmp); kod |= subprocess.run([luau, t], cwd=tmp).returncode
    sys.exit(kod)
