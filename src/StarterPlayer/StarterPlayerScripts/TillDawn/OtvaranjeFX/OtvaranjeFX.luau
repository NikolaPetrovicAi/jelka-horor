--!strict
--[[
	OTVARANJE FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — predstava otvaranja jele

	Zove je tema Otvaranje (server, šanse, dugmad i pity su tamo). Ovde je samo ono što se vidi i čuje:
	jela sleti na panj -> igrač tapne 3 puta (nikad se ne otvara sama) -> lampice kroz boje retkosti, jela i kamera se cimaju na
	svako zvonce -> jela pukne -> iz panja izađe CRN model sa belim obrisom, bez svetla -> još nekoliko zvona, muk ->
	model se otkrije, ispod njega bukne svetlo u boji retkosti.

	local p = OtvaranjeFX.pusti({ jela = { vrsta = "Tragac", biom = "Sever", nivo = 1 }, brzo = false, smePreskok = true })
	p.Krenulo:Connect(...) prvi tap: tek sad traži nagradu od servera
	p.cekaTap              true dok predstava čeka igrača (koliko god treba)
	p:postaviNagradu({ tip = "Powerup", id = "...", retkost = "Epic", ime = "...", opis = "...", nov = true })
	p.Karta:Connect(...)   nagrada je otkrivena i mirna, pokaži dugmad
	p:zatvori()            model ode u ranac, kamera se vrati
	p:otkazi()             odmah sve očisti (sme uvek, i više puta)
	p.Kraj:Connect(razlog) "Zatvoreno" | "Otkazano"
	Više jela odjednom: pusti({ jela = jele[1], grupa = jele, red = 1 }), pa redom red = 2..n. Za red 1 sve jele stoje jedna pored
	druge i tapovi tresu sve; posle trećeg tapa puca samo jedna, ostale miruju. Za red > 1 (preko stare predstave) kamera pređe na
	sledeću i ona odmah kreće kroz boje, bez novih tapova. Koja jela puca: nagrada.mesto (red 1) ili zahtev.mesto (red > 1),
	indeks u grupi; bez toga ide redom.
	p.Dodir:Connect(...)   igrač je tapnuo dok nagrada stoji
	OtvaranjeFX.uToku() -> boolean
	OtvaranjeFX.stub(centarPlaca, retkost)

	Nagrada je izvučena na serveru; boja lampica je uvek iskrena (nikad ne prođe pa se vrati).
	pusti ne čeka (nema yield) i sme dok stara predstava stoji: scena ostaje, menja se samo jela.
	Greška u crtanju otkaže predstavu (Kraj "Otkazano"), da igrač nikad ne ostane zaglavljen.
	Atributi igrača: TD_ManjeTresenja, TD_PreskociAnimaciju.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local FX = TD:WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local T = require(FX:WaitForChild("TokFX"))
local Signal = require(TD:WaitForChild("Osnova"):WaitForChild("Signal"))
local Scena = require(script.Parent:WaitForChild("ScenaFX"))
local Natpis = require(script.Parent:WaitForChild("NatpisFX"))
local Nagrada = require(script.Parent:WaitForChild("NagradaFX"))
local Zvuk = require(script.Parent:WaitForChild("ZvukFX"))
local Stub = require(script.Parent:WaitForChild("StubFX"))

local igrac = Players.LocalPlayer
local VEZA = "TD_OtvaranjeFX"

type Jela = { vrsta: string, biom: string, nivo: number }
export type Zahtev = { jela: Jela, brzo: boolean?, smePreskok: boolean?, grupa: { Jela }?, red: number?, mesto: number? }
type Faza = string -- "Ulaz" | "Tapovi" | "Prelaz" | "Lestvica" | "Crno" | "Otkrivanje" | "Karta" | "Izlaz" | "Gotovo"

local P = {}
P.__index = P
type Polja = {
	Karta: Signal.Signal,
	Kraj: Signal.Signal,
	Dodir: Signal.Signal,
	Krenulo: Signal.Signal,
	cekaTap: boolean,
	zahtev: Zahtev,
	nagrada: Nagrada.Nagrada?,
	smePreskok: boolean,
	faza: Faza,
	t: number, -- s u trenutnoj fazi
	ukupno: number,
	prviPut: boolean, -- ulaz iz igre (zatamnjenje), ne preko stare predstave
	tapova: number,
	odTapa: number,
	odZvona: number, -- s od poslednjeg zvonca
	smer: number, -- strana na koju se jela cimne, naizmenično
	jacina: number, -- 0..1 jačina poslednjeg trzaja
	zvono: number, -- koliko je zvona odzvonilo dok je nagrada crna
	odPucanja: number,
	mesto: number, -- grupa: koja jela je na redu
	kutija: Zvuk.Kutija,
	tok: T.Tok?,
	boja: number, -- nivo boje na lestvici
	kartaJavljena: boolean,
}
export type Predstava = typeof(setmetatable({} :: Polja, P))

local M = {}

-- zajedničko za sve predstave zaredom
local scena: Scena.Scena? = nil
local ekran: Natpis.Natpis? = nil
local aktivna: Predstava? = nil
local veze: { RBXScriptConnection } = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function bojaNivoa(n: number): (Color3, boolean)
	if n >= 7 then
		return Scena.SJAJ, true
	end
	return rgb(K.BOJA_LAMPICE[K.RED[math.max(1, n)]]), false
end

local function bojaJele(vrsta: string): Color3
	return rgb(K.BOJA_VRSTE[vrsta] or K.BOJA_VRSTE.Tragac)
end

-- svetlo ispred jele za dati naboj
local function jacinaSvetla(naboj: number): number
	return 0.4 + 1.5 * naboj
end

local function tresenje(): number
	return if igrac:GetAttribute("TD_ManjeTresenja") == true then K.MANJE_TRESENJA else 1
end

local function ocistiSve()
	RunService:UnbindFromRenderStep(VEZA)
	for _, v in veze do
		v:Disconnect()
	end
	table.clear(veze)
	if scena then
		scena:ugasi()
		scena = nil
	end
	if ekran then
		ekran:unisti()
		ekran = nil
	end
end

local function zavrsi(p: Predstava, razlog: string)
	if p.faza == "Gotovo" then
		return
	end
	p.faza = "Gotovo"
	p.cekaTap = false
	p.kutija:stani()
	if aktivna == p then
		aktivna = nil
		ocistiSve()
	end
	p.Kraj:Fire(razlog)
end

local function predji(p: Predstava, faza: Faza)
	p.faza = faza
	p.t = 0
end

------------------------------------------------------------------ tap i preskakanje
local function tapni(p: Predstava)
	local s = scena
	if not s or p.tapova >= K.TAPOVA then
		return
	end
	p.tapova += 1
	p.odTapa = 0
	p.smer = -p.smer
	p.cekaTap = p.tapova < K.TAPOVA
	s:tapni(p.tapova)
	local grupa = p.zahtev.grupa
	if grupa then
		for i, j in grupa do
			s:izaberi(i)
			s:lampiceTap(p.tapova / K.TAPOVA, j.vrsta)
		end
		s:izaberi(1)
	else
		s:lampiceTap(p.tapova / K.TAPOVA, p.zahtev.jela.vrsta)
	end
	Zvuk.pusti("Tap" .. p.tapova, (p.tapova - 1) * 1.5 + K.UKUS[p.zahtev.jela.vrsta].ton * 0.4)
	Zvuk.pusti("Nota", 4 + p.tapova * 2 + K.UKUS[p.zahtev.jela.vrsta].ton, 0.9)
	if p.tapova == 1 then
		p.Krenulo:Fire()
	end
end

-- zazvonilo je: jela se cimne na drugu stranu, kamera za njom
local function trgni(p: Predstava, s: Scena.Scena, jacina: number)
	p.odZvona = 0
	p.smer = -p.smer
	p.jacina = jacina
	s:otresi(jacina)
end

local function pukni(p: Predstava)
	local s, e, n, tok = scena, ekran, p.nagrada, p.tok
	if not s or not e or not n or not tok then
		return
	end
	local r = K.RETKOST[n.retkost] or K.RETKOST.Common
	local z = p.zahtev.jela
	p.kutija:stani()
	s:mrak(false)
	s:pukni(z.biom, z.vrsta, n.retkost, rgb(K.BOJA_VRSTE[z.vrsta]))
	Zvuk.pusti("Pucanje", if z.vrsta == "Cuvar" then -4 else 0, 0.7 + 0.3 * r.udar)
	Zvuk.pusti("Zamah", -3, 0.8)
	p.zvono = 0
	p.odPucanja = 0
	predji(p, "Crno")
end

local function otkrij(p: Predstava)
	local s, n = scena, p.nagrada
	if not s or not n then
		return
	end
	local r = K.RETKOST[n.retkost] or K.RETKOST.Common
	local vrsta = p.zahtev.jela.vrsta
	s:otkrijNagradu(n.retkost, (bojaNivoa(r.nivo)))
	if n.retkost == "Legendary" then
		Zvuk.pusti("Fanfara")
	elseif n.retkost == "Mythic" then
		Zvuk.pusti("FanfaraMitska")
	elseif n.retkost == "Secret" then
		Zvuk.pusti("DubokoZvono")
	else
		-- trozvuk na istom zvoncu
		for _, ton in { 7, 11, 14, 19 } do
			Zvuk.pusti("Nota", ton + K.UKUS[vrsta].ton, 0.7)
		end
	end
	Zvuk.pusti("Zvoncici", 0, 0.6 + 0.3 * r.udar)
	Zvuk.pusti("DubokUdar", if vrsta == "Cuvar" then -2 else 3, 0.6 + 0.4 * r.udar)
	predji(p, "Otkrivanje")
end

local function mozeDaPreskoci(p: Predstava): boolean
	return p.smePreskok and p.nagrada ~= nil
end

local function pocniLestvicu(p: Predstava)
	local n = p.nagrada
	local e = ekran
	if not n or not e then
		return
	end
	p.tok = T.tok(n.retkost, p.zahtev.brzo)
	p.kutija:kreni(p.ukupno) -- melodija iz početka, na svaku notu jedan trzaj
	local s = scena
	local grupa = p.zahtev.grupa
	if s and grupa then
		if p.zahtev.red == 1 then
			p.mesto = math.clamp(n.mesto or 1, 1, #grupa)
			p.zahtev.jela = grupa[p.mesto]
			-- tapovi su gotovi: ostale jele se smire i čekaju svoj red
			for i = 1, s:broj() do
				s:izaberi(i)
				s:pomeriJelu(0, 0, 0, 0)
				s:napuni(bojaJele(grupa[i].vrsta), K.NABOJ.ceka)
			end
			s:naRedu(p.mesto)
		end
	end
	p.boja = -1
	e:popuni(n)
	if s then
		s:staviNagradu(n, p.zahtev.jela.vrsta) -- unapred, sakrivena ispod zemlje, da pucanje ne zastane
	end
	predji(p, "Lestvica")
end

local function dodir()
	local p = aktivna
	if not p then
		return
	end
	if p.faza == "Tapovi" or p.faza == "Ulaz" then
		tapni(p)
	elseif p.faza == "Lestvica" and p.t > 0.25 and mozeDaPreskoci(p) then
		pukni(p)
	elseif p.faza == "Crno" and p.t > 0.4 and mozeDaPreskoci(p) then
		otkrij(p)
	elseif p.faza == "Karta" then
		p.Dodir:Fire()
	end
end

------------------------------------------------------------------ crtanje po fazama
local function crtajJelu(p: Predstava, s: Scena.Scena, visina: number, stepeni: number, pomeraj: number?)
	local t = p.ukupno + (pomeraj or 0) -- u grupi se svaka trese malo drugačije
	local a = math.rad(stepeni)
	local n = math.clamp(p.boja, 1, 7)
	local zvono = p.smer * p.jacina * T.trzaj(p.odZvona) * math.rad(K.TRZAJ.jela[n])
	local tap = p.smer * T.trzaj(p.odTapa) * math.rad(11)
	local skok = if p.odTapa < 0.3 then 0.36 * math.sin(p.odTapa / 0.3 * math.pi) else 0
	if p.odZvona < 0.18 then
		skok += K.TRZAJ.skok * p.jacina * math.sin(p.odZvona / 0.18 * math.pi)
	end
	s:pomeriJelu(visina + skok, T.sum(t, 4) * a + 0.35 * math.abs(zvono), math.sin(t * 0.5) * 0.12 + 0.8 * zvono, T.sum(t, 5) * a + zvono + tap)
end

-- kamera kasni mrvicu za jelom i ide na istu stranu (nagib ulevo = pomeraj ulevo)
local function kameraZaJelom(p: Predstava, koliko: number): number
	return -p.smer * (p.jacina * koliko * T.trzaj(p.odZvona - 0.03) + 0.3 * T.trzaj(p.odTapa - 0.03)) * tresenje()
end

local function korakLestvice(p: Predstava, s: Scena.Scena)
	local tok = p.tok :: T.Tok
	local t = p.t
	local n = T.boja(tok, t)
	local tisina = t >= tok.tisinaOd
	if n ~= p.boja then
		p.boja = n
		if n == 0 then
			-- Secret: sve se ugasi, melodija stane, samo šapat
			p.kutija:stani()
			Zvuk.utisaj(0.25)
			Zvuk.pusti("Sapat", -1, 0.9)
		elseif n == 7 then
			Zvuk.pusti("DubokUdar", -2, 0.7)
		elseif n > 1 then
			Zvuk.pusti("Nota", 7 + n + K.UKUS[p.zahtev.jela.vrsta].ton, 1)
		end
	end
	local od = 0
	for _, k in tok.koraci do
		if k.nivo == n then
			od = k.od
		end
	end
	local boja, crna = bojaNivoa(n)
	local jac = 1 + K.TRES_PO_NIVOU_JELE * (p.zahtev.jela.nivo - 1)
	s:mrak(n == 0)
	if n == 0 then
		s:lampiceBoja(nil, false, 1)
		s:bojaObrisa(Color3.new(), 1)
		s:dize(0)
		s:svetlo(boja, 0, T.glatko((t - (tok.mrakOd :: number)) / 0.2), 0, 0)
		crtajJelu(p, s, 0, 0.5)
		s:kadar(0.9, 0, p.ukupno, 0)
		return
	end
	s:lampiceBoja(if crna then nil else boja, crna, (t - od) / K.TALAS_LAMPICA)
	s:bojaObrisa(boja, 0)
	-- treći tap se preliva u lestvicu, pa naboj raste sa svakom bojom do pucanja
	local naboj = math.max(K.NABOJ.lestvica + K.NABOJ.poBoji * n, math.exp(-t * 2.2)) * (if tisina then 0.55 else 1)
	s:napuni(boja, naboj + 0.25 * math.exp(-(t - od) * 5))
	s:dize(if tisina then 0 else n)
	if n >= 4 and n < 7 then
		s:kruzi(6, boja, p.ukupno, T.glatko((t - tok.koraci[4].od) / 0.5))
	elseif n == 7 then
		s:kruzi(#s.kugle, boja, p.ukupno, 1)
	end
	-- boja se upali jače pa smiri; u tišini pre pucanja sve malo utone
	local puls = 1 + 0.9 * math.exp(-(t - od) * 5)
	s:svetlo(boja, (1.3 + 0.35 * n) * puls * (if tisina then 0.55 else 1) + jacinaSvetla(1) * math.exp(-t * 3), 0, if n == 6 then 0.35 else 0, if n == 7 then 1 else 0, naboj)
	crtajJelu(p, s, 0, if tisina then 0.3 else K.TRES_JELE[n] * jac)
	s:kadar(t / tok.pukne, if tisina then 0 else K.TRES_KAMERE[n] * jac * (1 + K.TRES_SKOK * math.exp(-(t - od) * 6)) * tresenje(), p.ukupno, if tisina then 0 else kameraZaJelom(p, K.TRZAJ.kamera[n] * jac))
	if p.kutija:korak(p.ukupno, K.DOBA_LESTVICA[n], n - 1, if tisina then 0 else 0.55 + 0.06 * n) and not tisina then
		trgni(p, s, 1)
	end
	if tisina then
		p.kutija:stani()
	end
end

-- jela je pukla: crn model izađe iz panja, bez svetla; na svako zvonce se cimne, a kamera priđe
local function korakCrno(p: Predstava, s: Scena.Scena, e: Natpis.Natpis)
	local n = p.nagrada :: Nagrada.Nagrada
	local tok = p.tok :: T.Tok
	local r = K.RETKOST[n.retkost] or K.RETKOST.Common
	local C = K.CRNO
	local t = p.t
	s:pomeriKomade(T.usporeno(t, r.usporeno))
	local ukupnoZvona = #tok.zvona
	if p.zvono < ukupnoZvona and tok.pukne + t >= tok.zvona[p.zvono + 1] then
		p.zvono += 1
		p.kutija:udari(3 + p.zvono, 0.75 + 0.25 * p.zvono / ukupnoZvona)
		Zvuk.pusti("Tap1", -7 + p.zvono, 0.45)
		p.odZvona = 0
		p.smer = -p.smer
		p.jacina = 0.6 + 0.4 * p.zvono / ukupnoZvona
	end
	local dizanje = T.odskok(t / (C.prvo * 0.95))
	local tz = p.smer * p.jacina * (if p.zvono > 0 then T.trzaj(p.odZvona) else 0)
	-- muk pre otkrivanja: model se polako skupi i zadrhti
	local muk = T.glatko((tok.pukne + t - tok.zvona[ukupnoZvona] - 0.12) / (C.tisina - 0.12))
	local drhti = muk * 0.035 * T.sum(p.ukupno * 1.6, 6) * tresenje()
	s:pomeriNagradu(CFrame.new(drhti, (dizanje - 1) * 3.4 + 0.05 * math.sin(p.ukupno * 2) + 0.1 * math.abs(tz) - 0.1 * muk, 0)
		* CFrame.Angles(0.06, math.rad(-22) + 0.35 * math.sin(t * 0.9) + tz * 0.35, tz * math.rad(C.okret)))
	s:svetlo(rgb(K.UKUS[p.zahtev.jela.vrsta].svetlo), 0, 0.65 * T.glatko(t / 0.35), 0, 0)
	s:svetloDole(Color3.new(), 0, 0, 0)
	-- svako zvonce privuče kameru za korak
	local prisao = p.zvono - 1 + T.odskok(p.odZvona / 0.2)
	s:kadar(0.25 + C.blize * (if p.zvono > 0 then prisao else 0) * 6 / ukupnoZvona, (0.35 + 0.5 * r.udar) * math.exp(-t * K.TRES_PUCANJE_GASI) * tresenje(), p.ukupno, -tz * C.trzaj * tresenje())
	e:blesak(Color3.fromRGB(235, 240, 255), 0.3 * math.exp(-t * 7) * (if t < 0.9 then 1 else 0))
	e:trake(T.glatko((t - 0.2) / 0.4))
end

-- nagrada se vidi: t od otkrivanja, stoji dok se ne zatvori
local function korakKarte(p: Predstava, s: Scena.Scena, e: Natpis.Natpis, t: number)
	local n = p.nagrada :: Nagrada.Nagrada
	local r = K.RETKOST[n.retkost] or K.RETKOST.Common
	local boja, crna = bojaNivoa(r.nivo)
	s:pomeriKomade(T.usporeno(p.odPucanja, r.usporeno))
	local slavi = T.glatko(t / 0.12) * (0.6 + 0.4 * math.exp(-t * 0.5))
	if r.stub then
		s:stubSvetla(n.retkost, slavi)
	end
	if r.kugle > 0 then
		s:kruzi(r.kugle, boja, p.ukupno, T.glatko(t / 0.5))
	end
	s:svetloDole(boja, T.glatko(t / 0.1) * (0.8 + 0.06 * math.sin(p.ukupno * 2.2) + 0.9 * math.exp(-t * 3)), r.zraci, t)
	s:posleOtkrivanja(t, boja)
	-- brz okret pri otkrivanju, pa se smiri licem ka igraču (skin se polako okreće u krug)
	local okret = (1 - T.glatko(t / 0.85)) * -math.pi * 2 + (if n.tip == "Skin" then t * 0.7 else 0.42 * math.sin(t * 0.9))
	s:pomeriNagradu(CFrame.new(0, 0.32 * math.exp(-t * 5) * math.sin(math.min(t * 14, math.pi)) + 0.07 * math.sin(p.ukupno * 1.6), 0) * CFrame.Angles(0.07, okret, 0))
	local crveno = if n.retkost == "Mythic" then 0.35 + 0.65 * T.glatko(t / 0.5) * T.glatko((7 - t) / 2) else 0
	-- prednje svetlo malo toplije i jače, da se model lepo vidi
	s:svetlo(Color3.new(1, 0.97, 0.92):Lerp(boja, 0.25), 1.6 + 1.6 * r.udar * math.exp(-t * 3), 0, crveno, if crna then T.glatko((1.6 - t) / 1.2) else 0)
	s:kadar(1 - 0.65 * T.glatko(t / 0.35), (0.3 + 0.7 * r.udar) * K.TRES_PUCANJE * math.exp(-t * K.TRES_PUCANJE_GASI) * tresenje(), p.ukupno, 0, 7 * math.exp(-t * 7))
	-- jedan blesak koji samo opada, bez treperenja
	e:blesak(if crna then Scena.SJAJ else boja:Lerp(Color3.new(1, 1, 1), 0.45), r.blesak * math.exp(-t * 5) * (if t < 1.3 then 1 else 0))
	e:trake(1 - T.glatko(t / 0.22))
	e:nacrtaj(t)
end

-- model odleti dole levo, u ranac; u 0..1
local function uRanac(s: Scena.Scena, e: Natpis.Natpis, u: number)
	e:odlazak(u)
	s:pomeriNagradu(CFrame.new(-5.5 * u * u, 0.9 * math.sin(math.pi * u) - 3.6 * u * u, 2.6 * u) * CFrame.Angles(0, u * 5, 0.8 * u))
end

local function korak(dt: number)
	local p, s, e = aktivna, scena, ekran
	if not p or not s or not e then
		return
	end
	dt = math.min(dt, 0.1)
	p.t += dt
	p.ukupno += dt
	p.odTapa += dt
	p.odZvona += dt
	p.odPucanja += dt
	local z = p.zahtev
	s:vodiKameru(p.faza == "Ulaz" or p.faza == "Tapovi", dt)
	local bojaSjaja = bojaJele(z.jela.vrsta)

	if p.faza == "Ulaz" or p.faza == "Tapovi" then
		-- jela padne na panj i odskoči; tap važi i pre nego što se smiri
		local u = math.clamp(p.ukupno / K.ULAZ, 0, 1)
		local function pad(x: number): number
			return if x < 0.55 then 7 * (1 - (x / 0.55) ^ 2) else 0.5 * math.sin((x - 0.55) / 0.45 * math.pi) * (1 - x)
		end
		if p.faza == "Ulaz" and u >= 0.55 then
			s:tapni(1)
			Zvuk.pusti("Tap1", -5, 0.7)
			p.kutija:kreni(p.ukupno + 0.15)
			p.odTapa = 0
			predji(p, "Tapovi")
		end
		e:zatamni(if p.prviPut then 1 - T.glatko(p.ukupno / K.PRELAZ) else 0)
		if p.faza == "Tapovi" then
			-- čeka igrača koliko god treba, nikad sama; "Skip animation" posle 3. tapa ide pravo na nagradu
			if p.tapova >= K.TAPOVA and p.odTapa >= K.POSLE_TAPA then
				if p.nagrada then
					pocniLestvicu(p)
					if igrac:GetAttribute("TD_PreskociAnimaciju") == true and mozeDaPreskoci(p) then
						pukni(p)
						otkrij(p)
					end
					return -- izabrana je jela koja puca; ispod bi se izbor vratio na prvu
				elseif p.odTapa > K.CEKAJ_SERVER then
					zavrsi(p, "Otkazano")
					return
				end
			end
		end
		-- svaki tap: skok svetla, pa se smiri na višem nego pre
		local N = K.NABOJ
		local naboj = N.tap[p.tapova + 1] + (if p.tapova > 0 then N.skok * math.exp(-p.odTapa * N.gasi) else 0)
		s:svetlo(bojaSjaja, jacinaSvetla(naboj), 0, 0, 0, naboj)
		if z.grupa then
			for i = s:broj(), 1, -1 do
				s:izaberi(i)
				crtajJelu(p, s, pad(math.clamp((p.ukupno - (i - 1) * 0.09) / K.ULAZ, 0, 1)), 0.4 + 0.35 * p.tapova, (i - 1) * 2.3)
				s:napuni(bojaJele(z.grupa[i].vrsta), naboj)
			end
		else
			crtajJelu(p, s, pad(u), 0.4 + 0.35 * p.tapova)
			s:napuni(bojaSjaja, naboj)
		end
		s:kadar(0, (K.TRES_TAP[p.tapova] or 0) * math.exp(-p.odTapa * K.TRES_TAP_GASI) * tresenje(), p.ukupno, kameraZaJelom(p, K.TRZAJ.kamera[1]))
		e:tapovi(p.tapova, if p.tapova >= K.TAPOVA then 0 else T.glatko((p.ukupno - 0.5) / 0.3), p.ukupno)
		if p.kutija:korak(p.ukupno, K.DOBA_TAPOVI, p.tapova, 0.45) then
			trgni(p, s, K.TRZAJ.miruje[p.tapova + 1])
		end
	elseif p.faza == "Prelaz" then
		-- karta prethodne ode u ranac, kamera pređe na sledeću jelu
		e:zatamni(0)
		local naboj = T.glatko((p.t - 0.4) / (K.GRUPA.prelaz - 0.4))
		s:svetlo(bojaSjaja, jacinaSvetla(naboj), 0, 0, 0, naboj)
		if p.t < 0.4 then
			s:svetloDole(bojaSjaja, 0, 0, 0)
			uRanac(s, e, p.t / 0.4)
		else
			if s.izabrana ~= p.mesto then
				e:ocisti()
				s:naRedu(p.mesto)
			end
			crtajJelu(p, s, 0, 0.4 + 0.35 * K.TAPOVA)
			s:napuni(bojaSjaja, math.max(K.NABOJ.ceka, naboj))
		end
		s:kadar(0, 0, p.ukupno, 0)
		if p.t >= K.GRUPA.prelaz then
			if p.nagrada then
				e:ocisti()
				pocniLestvicu(p)
				if igrac:GetAttribute("TD_PreskociAnimaciju") == true and mozeDaPreskoci(p) then
					pukni(p)
					otkrij(p)
				end
			elseif p.t > K.CEKAJ_SERVER then
				zavrsi(p, "Otkazano")
			end
		end
	elseif p.faza == "Lestvica" then
		e:zatamni(0)
		e:tapovi(0, 0, 0)
		korakLestvice(p, s)
		if p.t >= (p.tok :: T.Tok).pukne then
			pukni(p)
		end
	elseif p.faza == "Crno" then
		e:zatamni(0)
		e:tapovi(0, 0, 0)
		korakCrno(p, s, e)
		local tok = p.tok :: T.Tok
		if p.t >= tok.otkrij - tok.pukne then
			otkrij(p)
		end
	elseif p.faza == "Otkrivanje" or p.faza == "Karta" then
		e:zatamni(0)
		e:tapovi(0, 0, 0)
		korakKarte(p, s, e, p.t)
		if not p.kartaJavljena and p.t >= K.CRNO.mirno then
			p.kartaJavljena = true
			p.faza = "Karta" -- vreme teče dalje, bez skoka
			p.Karta:Fire()
		end
	elseif p.faza == "Izlaz" then
		local trajanje = 0.45
		local u = math.min(1, p.t / trajanje)
		e:blesak(Color3.new(), 0)
		e:trake(0)
		uRanac(s, e, u)
		e:zatamni(T.glatko((p.t - trajanje * 0.45) / K.PRELAZ))
		s:kadar(0.35, 0, p.ukupno, 0)
		if p.t >= trajanje + 0.1 then
			zavrsi(p, "Zatvoreno")
		end
	end
end

-- greška u crtanju ne sme da ostavi igrača pred jelom koja se ne otvara: otkaži, klijent javi šta je dobio
local function crtaj(dt: number)
	local greska = ""
	local ok = xpcall(korak, function(g)
		greska = tostring(g) .. "\n" .. debug.traceback()
		return nil
	end, dt)
	if not ok then
		warn("[TillDawn] OtvaranjeFX, faza " .. (if aktivna then aktivna.faza else "?") .. ": " .. greska)
		if aktivna then
			zavrsi(aktivna, "Otkazano")
		else
			ocistiSve()
		end
	end
end

------------------------------------------------------------------ javno
function P.postaviNagradu(self: Predstava, n: Nagrada.Nagrada)
	if self.faza == "Gotovo" or self.nagrada then
		return
	end
	self.nagrada = n
	if n.smePreskok ~= nil then
		self.smePreskok = n.smePreskok == true
	end
end

function P.zatvori(self: Predstava)
	if self.faza == "Karta" or self.faza == "Otkrivanje" then
		Zvuk.pusti("Zamah", 3, 0.6)
		predji(self, "Izlaz")
	elseif self.faza ~= "Izlaz" and self.faza ~= "Gotovo" then
		self:otkazi()
	end
end

function P.otkazi(self: Predstava)
	if self.faza ~= "Gotovo" then
		Zvuk.utisaj(0.2)
		zavrsi(self, "Otkazano")
	end
end

function M.pusti(zahtev: Zahtev): Predstava
	local j = zahtev.jela
	local vrsta = if K.UKUS[j.vrsta] then j.vrsta else "Tragac"
	local stara = aktivna
	local grupa: { Jela }? = nil
	if zahtev.grupa and #zahtev.grupa > 1 then
		local g: { Jela } = {}
		for _, x in zahtev.grupa do
			table.insert(g, { vrsta = if K.UKUS[x.vrsta] then x.vrsta else "Tragac", biom = x.biom, nivo = math.clamp(x.nivo, 1, 20) })
		end
		grupa = g
	end
	local red = if grupa then math.clamp(zahtev.red or 1, 1, #grupa) else 1
	local prviPut = scena == nil
	local polja: Polja = {
		Karta = Signal.novi(), Kraj = Signal.novi(), Dodir = Signal.novi(), Krenulo = Signal.novi(), cekaTap = true,
		zahtev = { jela = { vrsta = vrsta, biom = j.biom, nivo = math.clamp(j.nivo, 1, 20) }, brzo = zahtev.brzo == true, grupa = grupa, red = red },
		nagrada = nil, smePreskok = zahtev.smePreskok == true, faza = "Ulaz", t = 0, ukupno = 0, prviPut = prviPut, tapova = 0,
		odTapa = 10, odZvona = 10, smer = 1, jacina = 0, zvono = 0, odPucanja = 0, mesto = red, kutija = Zvuk.kutija(K.UKUS[vrsta].ton), tok = nil, boja = -1, kartaJavljena = false,
	}
	local p = setmetatable(polja, P)
	aktivna = p
	if stara then
		-- stara predstava je gotova, ali scena i kamera ostaju
		stara.faza = "Gotovo"
		stara.kutija:stani()
		stara.Kraj:Fire("Zatvoreno")
	end

	local s = scena or Scena.nova()
	local e = ekran or Natpis.nova()
	scena, ekran = s, e
	if grupa and red > 1 and s:broj() == #grupa then
		-- sledeća iz grupe: već je istresena i upaljena, samo dođe na red
		p.mesto = math.clamp(zahtev.mesto or red, 1, #grupa)
		p.tapova = K.TAPOVA
		p.cekaTap = false
		p.faza = "Prelaz"
		Zvuk.pusti("Zamah", 3, 0.6)
	elseif grupa and red == 1 then
		e:ocisti()
		s:staviGrupu(grupa, math.random(1, 1000))
	else
		e:ocisti()
		s:staviJelu(j.biom, vrsta, p.zahtev.jela.nivo, math.random(1, 1000))
		s:lampiceTap(0, vrsta)
	end
	if prviPut then
		e:zatamni(1)
		table.insert(veze, e.dugme.InputBegan:Connect(function(u)
			if u.UserInputType == Enum.UserInputType.Touch or u.UserInputType == Enum.UserInputType.MouseButton1 then
				dodir()
			end
		end))
		table.insert(veze, UIS.InputBegan:Connect(function(u, zauzeto)
			if not zauzeto and (u.KeyCode == Enum.KeyCode.Space or u.KeyCode == Enum.KeyCode.E or u.KeyCode == Enum.KeyCode.ButtonA) then
				dodir()
			end
		end))
		-- posle svih skripti kamere (KameraLjuljanje je na Camera + 1)
		RunService:BindToRenderStep(VEZA, Enum.RenderPriority.Last.Value, crtaj)
	end
	return p
end

function M.uToku(): boolean
	return aktivna ~= nil
end

function M.stub(centarPlaca: Vector3, retkost: string)
	Stub.iznadPlaca(centarPlaca, retkost)
end

return M
