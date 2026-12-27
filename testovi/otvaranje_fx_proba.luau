-- Cela predstava na lažnom Robloxu. Vidi pokreni_otvaranje_fx.py
local L = require("./lazni_roblox")
local K = require("./KonfigFX")
local M = require("./MereFX")
local T = require("./TokFX")
local FX = require("./OtvaranjeFX")
local DT = 1 / 60
local n = 0
local function ok(u, o) n += 1; if not u then error("PAO: " .. o, 2) end end
local function cisto(o)
	ok(next(L.vezano) == nil, o .. ": kamera otkačena")
	ok(#L.PlayerGui:GetChildren() == 0, o .. ": ekran čist")
	ok(L.workspace:FindFirstChild("TD_OtvaranjeScena") == nil, o .. ": scena obrisana")
	ok(L.Lighting.Ambient == "staro_Ambient" and L.atm.Color == "staro_Color" and L.Lighting:GetAttribute("Ciklus_Pauza") == nil, o .. ": svetlo vraćeno")
	ok(L.workspace.CurrentCamera.CameraType == "Custom" and L.workspace.CurrentCamera.FieldOfView == 70, o .. ": kamera vraćena")
	ok(not FX.uToku(), o .. ": uToku")
end
local function tap() L.S.UserInputService.InputBegan:Fire({ KeyCode = "KeyCode.Space" }, false) end
local function vozi(p, dok, najvise) local t = 0; while not dok() and t < najvise do L.frejm(DT); t += DT end; return t end
local function nagrada(r, jos) local x = { tip = "Powerup", id = "NotMe", retkost = r, ime = "Ghost Step", opis = "d", nov = true }; for k, v in jos or {} do x[k] = v end; return x end

for krug = 1, 2 do -- 1 = bez modela i zvuka (pre uvoza), 2 = sa modelima i zvukom
	if krug == 2 then
		local f = L.Instance.new("Folder"); f.Name = "Modeli"; f.Parent = L.fx
		for ime in M.KUTIJE do local d = L.Instance.new("MeshPart"); d.Name = ime; d.Parent = f end
		local s = L.Instance.new("Sound"); s.Name = "ZvukoviOtvaranja"; s.SoundId = "rbxassetid://1"; s.Parent = L.S.SoundService
	end
	if krug == 2 then
		local f = L.Instance.new("Folder"); f.Name = "Skinovi"; f.Parent = L.fx
		local m = L.Instance.new("Model"); m.Name = "SnowGlobeLantern"; m.Parent = f; for _ = 1, 3 do local d = L.Instance.new("MeshPart"); d.Parent = m; L.Instance.new("PointLight").Parent = d end
		for _, x in { { "Powerup", "QuietHands" }, { "Skin", "SnowGlobeLantern" }, { "Skin", "StarfallSense" }, { "Skin", "NemaMe" } } do
			local p = FX.pusti({ jela = { vrsta = "Skin", biom = "Jug", nivo = 1 } }); p:postaviNagradu(nagrada("Rare", { tip = x[1], id = x[2] })); tap(); tap(); tap()
			local sc = L.workspace:FindFirstChild("TD_OtvaranjeScena"); vozi(p, function() return p.faza == "Crno" end, 10)
			ok(sc:FindFirstChild("NagradaCrna") and sc:FindFirstChild("NagradaObris") and not sc:FindFirstChild("Nagrada"), x[2] .. ": prvo crn")
			vozi(p, function() return p.faza == "Karta" end, 10); ok(sc:FindFirstChild("Nagrada") and not sc:FindFirstChild("NagradaCrna") and not sc:FindFirstChild("NagradaObris"), x[2] .. ": otkriven"); p:otkazi(); cisto(x[2])
		end
	end
	for i, r in K.RED do
		for _, vrsta in { "Tragac", "Cuvar", "Skin" } do
			local p = FX.pusti({ jela = { vrsta = vrsta, biom = ({ "Sever", "Istok", "Jug", "Zapad" })[i % 4 + 1], nivo = i } })
			local karta, kraj = 0, nil
			p.Karta:Connect(function() karta += 1 end); p.Kraj:Connect(function(x) kraj = x end)
			for _ = 1, 40 do L.frejm(DT) end
			p:postaviNagradu(nagrada(r))
			tap(); L.frejm(DT); tap(); L.frejm(DT); tap(); tap()
			local t = vozi(p, function() return karta > 0 end, 20)
			ok(math.abs(t - (T.tok(r).karta + K.POSLE_TAPA)) < 0.1, `{r} {vrsta}: karta posle {t} s`)
			for _ = 1, 240 do L.frejm(DT) end
			p:zatvori(); vozi(p, function() return kraj ~= nil end, 3)
			ok(kraj == "Zatvoreno" and karta == 1, r .. ": zatvoreno"); cisto(r)
		end
	end
	-- svaki tap: jače svetlo, u boji sjaja jele, i kad se skok smiri
	for vrsta, boja in K.BOJA_VRSTE do
		local p = FX.pusti({ jela = { vrsta = vrsta, biom = "Sever", nivo = 1 } }); for _ = 1, 90 do L.frejm(DT) end
		local sv = L.workspace:FindFirstChild("TD_OtvaranjeScena"):FindFirstChild("SvetloJele"):GetChildren()[1]; local pre = sv.Brightness
		for i = 1, 3 do
			tap(); L.frejm(DT); local skok = sv.Brightness; for _ = 1, if i < 3 then 90 else 15 do L.frejm(DT) end
			ok(skok > pre * 1.4 and sv.Brightness > pre * 1.25, `{vrsta}: {i}. tap jači ({pre} -> {sv.Brightness})`); pre = sv.Brightness
			ok(math.abs(sv.Color.R - boja[1] / 255) < 0.01 and math.abs(sv.Color.B - boja[3] / 255) < 0.01, vrsta .. ": boja sjaja")
		end
		p:otkazi(); cisto("svetlo " .. vrsta)
	end
	-- nikad se ne otvara sama, ni posle dva minuta; posle 3 tapa da
	local p = FX.pusti({ jela = { vrsta = "Tragac", biom = "Sever", nivo = 1 } }); local krenulo = 0; p.Krenulo:Connect(function() krenulo += 1; p:postaviNagradu(nagrada("Common")) end)
	local k = false; p.Karta:Connect(function() k = true end); vozi(p, function() return k end, 120); ok(not k and p.faza == "Tapovi" and p.cekaTap and krenulo == 0, "čeka igrača")
	tap(); tap(); vozi(p, function() return k end, 30); ok(not k and p.cekaTap and krenulo == 1, "ni dva tapa nisu dovoljna"); tap(); ok(not p.cekaTap, "krenulo"); local t = vozi(p, function() return k end, 20); ok(k and krenulo == 1, "otvori se posle trećeg: " .. t)
	-- Open all preko stare predstave, bez gašenja scene
	local stara; p.Kraj:Connect(function(x) stara = x end)
	local scena = L.workspace:FindFirstChild("TD_OtvaranjeScena")
	for _, r in { "Rare", "Mythic" } do
		local q = FX.pusti({ jela = { vrsta = "Skin", biom = "Jug", nivo = 2 }, brzo = true }); q:postaviNagradu(nagrada(r)); k = false; q.Karta:Connect(function() k = true end); tap(); tap(); tap()
		vozi(q, function() return k end, 20); ok(k, "zaredom " .. r); p = q
	end
	ok(stara == "Zatvoreno" and L.workspace:FindFirstChild("TD_OtvaranjeScena") == scena, "scena ostaje između jela")
	p:otkazi(); p:otkazi(); cisto("otkazi na karti")
	-- tri jele jedna pored druge: tapovi tresu sve, pucaju jedna po jedna
	for _, retkosti in { { "Common", "Rare", "Legendary" }, { "Uncommon", "Mythic", "Secret" }, { "Common", "Common" } } do
		local g = {}
		for i in retkosti do table.insert(g, { vrsta = ({ "Tragac", "Cuvar", "Skin" })[i], biom = ({ "Sever", "Istok", "Zapad" })[i], nivo = i }) end
		local function brojJela() local c = 0; for _, d in L.workspace:FindFirstChild("TD_OtvaranjeScena"):GetChildren() do if string.sub(d.Name, 1, 5) == "Jela_" then c += 1 end end; return c end
		local pre
		for i, r in retkosti do
			local mesto = ({ 3, 1, 2 })[i]; if #g == 2 then mesto = i end
			local q = FX.pusti({ jela = g[mesto], grupa = g, red = i, mesto = if i > 1 then mesto else nil }); q:postaviNagradu(nagrada(r, { mesto = mesto })); k = false; q.Karta:Connect(function() k = true end)
			if i == 1 then
				ok(brojJela() == #g, "grupa: sve jele stoje")
				for _ = 1, 60 do L.frejm(DT) end; ok(q.faza == "Tapovi", "grupa čeka tapove"); tap(); L.frejm(DT); tap(); L.frejm(DT); tap()
			else
				ok(q.faza == "Prelaz" and L.workspace:FindFirstChild("TD_OtvaranjeScena") == pre, "grupa: scena ostaje"); for _ = 1, 10 do L.frejm(DT); tap() end
			end
			pre = L.workspace:FindFirstChild("TD_OtvaranjeScena")
			local t = vozi(q, function() return k end, 20)
			ok(k and math.abs(t - (T.tok(r).karta + (if i == 1 then K.POSLE_TAPA else K.GRUPA.prelaz - 10 * DT))) < 0.1, `grupa {i} {r}: puna animacija, {t} s`)
			ok(brojJela() == #g - i, "grupa: pukla je samo jedna")
			local dodir = false; q.Dodir:Connect(function() dodir = true end); tap(); ok(dodir, "tap na karti")
			p = q
		end
		if #g == 2 then
			local q = FX.pusti({ jela = g[1] }); q:postaviNagradu(nagrada("Common")); L.frejm(DT); ok(brojJela() == 1, "posle grupe jedna jela"); q:otkazi()
		else p:zatvori(); vozi(p, function() return not FX.uToku() end, 3) end
		cisto("grupa")
	end
	for _, posle in { 0, 1, 4, 7, 12 } do
		local g = { { vrsta = "Skin", biom = "Jug", nivo = 6 }, { vrsta = "Cuvar", biom = "Zapad", nivo = 1 }, { vrsta = "Tragac", biom = "Sever", nivo = 1 } }
		local q = FX.pusti({ jela = g[1], grupa = g, red = 1 }); q:postaviNagradu(nagrada("Secret")); tap(); tap(); tap(); for _ = 1, posle * 60 do L.frejm(DT) end; q:otkazi(); cisto("grupa otkazi " .. posle)
	end
	-- otkazivanje u svakom trenutku Secret predstave
	for _, posle in { 0, 0.1, 0.5, 1.5, 3, 5, 7.5, 9, 11, 13, 15 } do
		local q = FX.pusti({ jela = { vrsta = "Cuvar", biom = "Zapad", nivo = 3 } }); q:postaviNagradu(nagrada("Secret")); tap(); tap(); tap()
		for _ = 1, posle * 60 do L.frejm(DT) end
		q:otkazi(); cisto("otkazi posle " .. posle); L.frejm(DT); q:zatvori(); cisto("posle otkazi")
	end
	-- preskakanje: ne sme bez dozvole, sme sa dozvolom, i podešavanjem
	local q = FX.pusti({ jela = { vrsta = "Skin", biom = "Istok", nivo = 1 } }); q:postaviNagradu(nagrada("Legendary", { smePreskok = false })); k = false; q.Karta:Connect(function() k = true end)
	for _ = 1, 60 do L.frejm(DT) end; tap(); tap(); tap(); for _ = 1, 60 do L.frejm(DT); tap() end; ok(not k and q.faza == "Lestvica", "bez dozvole nema preskakanja"); q:otkazi()
	q = FX.pusti({ jela = { vrsta = "Skin", biom = "Istok", nivo = 1 }, smePreskok = false }); q:postaviNagradu(nagrada("Legendary", { smePreskok = true })); q.Karta:Connect(function() k = true end)
	for _ = 1, 60 do L.frejm(DT) end; tap(); tap(); tap(); for _ = 1, 50 do L.frejm(DT) end; tap(); L.frejm(DT); ok(q.faza == "Crno", "tap preskače na siluetu"); for _ = 1, 30 do L.frejm(DT) end; tap(); L.frejm(DT); ok(q.faza == "Otkrivanje", "tap otkriva"); q:zatvori(); vozi(q, function() return not FX.uToku() end, 3); cisto("preskok")
	L.igrac:SetAttribute("TD_PreskociAnimaciju", true)
	q = FX.pusti({ jela = { vrsta = "Skin", biom = "Istok", nivo = 1 }, smePreskok = true }); q:postaviNagradu(nagrada("Epic")); k = false; q.Karta:Connect(function() k = true end)
	for _ = 1, 60 do L.frejm(DT) end; tap(); tap(); tap(); t = vozi(q, function() return k end, 20); ok(k and t < 2.5, "Skip animation: " .. t); q:otkazi(); L.igrac:SetAttribute("TD_PreskociAnimaciju", nil)
	-- greška u crtanju ne zaglavi igrača
	do local q2 = FX.pusti({ jela = { vrsta = "Tragac", biom = "Sever", nivo = 1 } }); local kr; q2.Kraj:Connect(function(x) kr = x end); L.frejm(DT); q2.smer = nil; L.ocekujem = true; for _ = 1, 90 do if not kr then L.frejm(DT) end end; ok(kr == "Otkazano", "greška otkaže predstavu"); L.ocekujem = false; cisto("greška") end
	-- server ne odgovori
	q = FX.pusti({ jela = { vrsta = "Tragac", biom = "Sever", nivo = 1 } }); local kraj; q.Kraj:Connect(function(x) kraj = x end); tap(); tap(); tap(); vozi(q, function() return kraj ~= nil end, 30); ok(kraj == "Otkazano", "bez servera se otkaže"); cisto("bez servera")
	for _, r in { "Common", "Legendary", "Mythic", "Secret" } do FX.stub(L.Vector3.new(0, 0, 0), r); for _ = 1, 600 do L.frejm(DT) end; ok(L.workspace:FindFirstChild("TD_StubPlaca") == nil, "stub se ugasi") end
	for _ = 1, 900 do L.frejm(DT) end
	ok(#L.S.SoundService:GetChildren() == (if krug == 2 then 1 else 0), "zvuci počišćeni")
end
print(`proba predstave: {n} provera prošlo, zvukova pušteno: {L.zvukova}`)
