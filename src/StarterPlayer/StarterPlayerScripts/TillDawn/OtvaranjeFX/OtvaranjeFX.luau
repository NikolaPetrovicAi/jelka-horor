--!strict
--[[
	OTVARANJE FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — predstava otvaranja jele

	Zove je tema Otvaranje (server, šanse, dugmad i pity su tamo). Ovde je samo ono što se vidi i čuje:
	jela sleti na panj -> 3 tapa -> lampice kroz boje retkosti -> jela pukne -> karta -> slavlje.

	local p = OtvaranjeFX.pusti({ jela = { vrsta = "Tragac", biom = "Sever", nivo = 1 }, brzo = false, smePreskok = true })
	p:postaviNagradu({ tip = "Powerup", id = "...", retkost = "Epic", ime = "...", opis = "...", nov = true })
	p.Karta:Connect(...)   karta je mirna na ekranu, pokaži dugmad
	p:zatvori()            karta ode u ranac, kamera se vrati
	p:otkazi()             odmah sve očisti (sme uvek, i više puta)
	p.Kraj:Connect(razlog) "Zatvoreno" | "Otkazano"
	Više jela odjednom: pusti({ jela = jele[i], grupa = jele, red = i }) redom za i = 1..n. Za red 1 sve jele stoje jedna pored
	druge i tapovi tresu sve; posle trećeg tapa puca samo prva, ostale miruju. Za red > 1 (preko stare predstave) kamera pređe na
	sledeću i ona odmah kreće kroz boje, bez novih tapova.
	p.Dodir:Connect(...)   igrač je tapnuo dok karta stoji
	OtvaranjeFX.uToku() -> boolean
	OtvaranjeFX.stub(centarPlaca, retkost)

	Nagrada je izvučena na serveru; boja lampica je uvek iskrena (nikad ne prođe pa se vrati).
	pusti ne čeka (nema yield) i sme dok stara predstava stoji: scena ostaje, menja se samo jela.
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
local Karta = require(script.Parent:WaitForChild("KartaFX"))
local Zvuk = require(script.Parent:WaitForChild("ZvukFX"))
local Stub = require(script.Parent:WaitForChild("StubFX"))

local igrac = Players.LocalPlayer
local VEZA = "TD_OtvaranjeFX"

type Jela = { vrsta: string, biom: string, nivo: number }
export type Zahtev = { jela: Jela, brzo: boolean?, smePreskok: boolean?, grupa: { Jela }?, red: number? }
type Faza = string -- "Ulaz" | "Tapovi" | "Prelaz" | "Lestvica" | "Otkrivanje" | "Karta" | "Izlaz" | "Gotovo"

local P = {}
P.__index = P
type Polja = {
	Karta: Signal.Signal,
	Kraj: Signal.Signal,
	Dodir: Signal.Signal,
	zahtev: Zahtev,
	nagrada: Karta.Nagrada?,
	smePreskok: boolean,
	faza: Faza,
	t: number, -- s u trenutnoj fazi
	ukupno: number,
	prviPut: boolean, -- ulaz iz igre (zatamnjenje), ne preko stare predstave
	tapova: number,
	odTapa: number,
	kutija: Zvuk.Kutija,
	tok: T.Tok?,
	boja: number, -- nivo boje na lestvici
	sama: boolean, -- igrač nije tapnuo 2 s, pa se otvara sama
	kartaJavljena: boolean,
	pocetak: Vector2,
}
export type Predstava = typeof(setmetatable({} :: Polja, P))

local M = {}

-- zajedničko za sve predstave zaredom
local scena: Scena.Scena? = nil
local ekran: Karta.Karta? = nil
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
	s:tapni(p.tapova)
	local grupa = p.zahtev.grupa
	if grupa then
		for i, j in grupa do
			s:izaberi(i)
			s:lampiceTap(p.tapova / K.TAPOVA, j.vrsta, j.nivo)
		end
		s:izaberi(1)
	else
		s:lampiceTap(p.tapova / K.TAPOVA, p.zahtev.jela.vrsta, p.zahtev.jela.nivo)
	end
	Zvuk.pusti("Tap" .. p.tapova, (p.tapova - 1) * 1.5 + K.UKUS[p.zahtev.jela.vrsta].ton * 0.4)
	Zvuk.pusti("Nota", 4 + p.tapova * 2 + K.UKUS[p.zahtev.jela.vrsta].ton, 0.9)
end

local function pukni(p: Predstava)
	local s, e, n, tok = scena, ekran, p.nagrada, p.tok
	if not s or not e or not n or not tok then
		return
	end
	local r = K.RETKOST[n.retkost] or K.RETKOST.Common
	local boja = bojaNivoa(r.nivo)
	p.pocetak = s:jelaNaEkranu()
	p.kutija:stani()
	s:pukni(p.zahtev.jela.biom, p.zahtev.jela.vrsta, n.retkost, boja)
	Zvuk.pusti("Pucanje", if p.zahtev.jela.vrsta == "Cuvar" then -4 else 0, 0.7 + 0.3 * r.udar)
	Zvuk.pusti("Zamah", 0, 0.8)
	if p.zahtev.jela.vrsta == "Cuvar" then
		Zvuk.pusti("DubokUdar", 0, 0.9)
	else
		Zvuk.pusti("Zvoncici", 0, 0.5 + 0.3 * r.udar)
	end
	if n.retkost == "Legendary" then
		Zvuk.pusti("Fanfara")
	elseif n.retkost == "Mythic" then
		Zvuk.pusti("FanfaraMitska")
	elseif n.retkost == "Secret" then
		Zvuk.pusti("DubokoZvono")
	end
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
	local s = scena
	if s and p.zahtev.grupa then
		if p.zahtev.red == 1 then
			-- tapovi su gotovi: ostale jele se smire i čekaju svoj red
			for i = 2, s:broj() do
				s:izaberi(i)
				s:pomeriJelu(0, 0, 0, 0)
			end
			s:izaberi(1)
			s:naRedu(1)
		end
	end
	p.boja = -1
	e:popuni(n, p.zahtev.jela.vrsta)
	predji(p, "Lestvica")
end

local function dodir()
	local p = aktivna
	if not p then
		return
	end
	if p.faza == "Tapovi" or p.faza == "Ulaz" then
		if not p.zahtev.brzo then
			tapni(p)
		end
	elseif p.faza == "Lestvica" and p.t > 0.25 and mozeDaPreskoci(p) then
		pukni(p)
	elseif p.faza == "Karta" then
		p.Dodir:Fire()
	end
end

------------------------------------------------------------------ crtanje po fazama
local function crtajJelu(p: Predstava, s: Scena.Scena, visina: number, stepeni: number, pomeraj: number?)
	local t = p.ukupno + (pomeraj or 0) -- u grupi se svaka trese malo drugačije
	local a = math.rad(stepeni)
	local trzaj = math.exp(-p.odTapa * 6) * math.sin(p.odTapa * 32) * math.rad(9)
	local skok = if p.odTapa < 0.3 then 0.32 * math.sin(p.odTapa / 0.3 * math.pi) else 0
	s:pomeriJelu(visina + skok, T.sum(t, 4) * a, math.sin(t * 0.5) * 0.12, T.sum(t, 5) * a + trzaj * (if p.tapova % 2 == 0 then -1 else 1))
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
		s:kadar(0.9, 0, p.ukupno)
		return
	end
	s:lampiceBoja(if crna then nil else boja, crna, (t - od) / K.TALAS_LAMPICA)
	s:bojaObrisa(boja, 0)
	s:bojaSjaja(boja)
	s:dize(if tisina then 0 else n)
	if n >= 4 and n < 7 then
		s:kruzi(6, boja, p.ukupno, T.glatko((t - tok.koraci[4].od) / 0.5))
	elseif n == 7 then
		s:kruzi(#s.kugle, boja, p.ukupno, 1)
	end
	-- boja se upali jače pa smiri; u tišini pre pucanja sve malo utone
	local puls = 1 + 0.9 * math.exp(-(t - od) * 5)
	s:svetlo(boja, (1.3 + 0.35 * n) * puls * (if tisina then 0.55 else 1), 0, if n == 6 then 0.35 else 0, if n == 7 then 1 else 0)
	crtajJelu(p, s, 0, if tisina then 0.3 else K.TRES_JELE[n] * jac)
	s:kadar(t / tok.pukne, if tisina then 0 else K.TRES_KAMERE[n] * jac * (1 + K.TRES_SKOK * math.exp(-(t - od) * 6)) * tresenje(), p.ukupno)
	p.kutija:korak(p.ukupno, K.DOBA_LESTVICA[n], n - 1, if tisina then 0 else 0.55 + 0.06 * n)
	if tisina then
		p.kutija:stani()
	end
end

-- posle pucanja: t od pucanja, stoji dok se ne zatvori
local function korakKarte(p: Predstava, s: Scena.Scena, e: Karta.Karta, t: number, dt: number)
	local n = p.nagrada :: Karta.Nagrada
	local tok = p.tok :: T.Tok
	local r = K.RETKOST[n.retkost] or K.RETKOST.Common
	local boja, crna = bojaNivoa(r.nivo)
	local tk = T.usporeno(t, r.usporeno)
	s:pomeriKomade(tk)
	local slavi = T.glatko(t / 0.4) * (0.55 + 0.45 * math.exp(-t * 0.25))
	if r.stub then
		s:stubSvetla(n.retkost, slavi)
	end
	if r.kugle > 0 then
		s:kruzi(r.kugle, boja, p.ukupno, T.glatko(t / 0.5))
	end
	local crveno = if n.retkost == "Mythic" then 0.35 + 0.65 * T.glatko(t / 0.5) * T.glatko((7 - t) / 2) else 0
	s:svetlo(boja, 1.4 + 3 * r.udar * math.exp(-t * 1.6) + 0.25 * r.nivo, 0, crveno, if crna then T.glatko((3.2 - t) / 1.6) else 0)
	s:kadar(1 - 0.5 * T.glatko(t / 1.2), r.udar * K.TRES_PUCANJE * math.exp(-t * K.TRES_PUCANJE_GASI) * tresenje(), p.ukupno)
	-- jedan blesak koji samo opada, bez treperenja
	e:blesak(if crna then Scena.SJAJ else boja:Lerp(Color3.new(1, 1, 1), 0.35), r.blesak * math.exp(-t * 4.2) * (if t < 1.5 then 1 else 0))
	e:nacrtaj(t, tok.karta - tok.pukne, r.spinova, r.zraci, p.pocetak)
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
	local z = p.zahtev
	s:vodiKameru(p.faza == "Ulaz" or p.faza == "Tapovi", dt)
	local ukusBoja = rgb(K.UKUS[z.jela.vrsta].lampica)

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
			-- sama se otvara: Open all odmah, inače posle 2 s bez tapa; "Skip animation" ide pravo na kartu
			local razmak = if z.brzo then K.BRZO_RAZMAK elseif p.sama then K.AUTO_RAZMAK else K.AUTO_POSLE
			if p.tapova < K.TAPOVA then
				if igrac:GetAttribute("TD_PreskociAnimaciju") == true and mozeDaPreskoci(p) then
					p.tapova = K.TAPOVA
					pocniLestvicu(p)
					pukni(p)
					return
				end
				if p.odTapa >= razmak then
					p.sama = true
					tapni(p)
				end
			elseif p.odTapa >= K.POSLE_TAPA * (if z.brzo then K.BRZO else 1) then
				if p.nagrada then
					pocniLestvicu(p)
				elseif p.t > K.CEKAJ_SERVER then
					zavrsi(p, "Otkazano")
					return
				end
			end
		end
		s:svetlo(ukusBoja, 0.5 + 0.5 * p.tapova + 1.2 * math.exp(-p.odTapa * 5) * math.min(1, p.tapova), 0, 0, 0)
		if z.grupa then
			for i = s:broj(), 1, -1 do
				s:izaberi(i)
				crtajJelu(p, s, pad(math.clamp((p.ukupno - (i - 1) * 0.09) / K.ULAZ, 0, 1)), 0.4 + 0.35 * p.tapova, (i - 1) * 2.3)
			end
		else
			crtajJelu(p, s, pad(u), 0.4 + 0.35 * p.tapova)
		end
		s:kadar(0, (K.TRES_TAP[p.tapova] or 0) * math.exp(-p.odTapa * K.TRES_TAP_GASI) * tresenje(), p.ukupno)
		e:tapovi(p.tapova, if z.brzo or p.tapova >= K.TAPOVA then 0 else T.glatko((p.ukupno - 0.5) / 0.3), p.ukupno)
		p.kutija:korak(p.ukupno, K.DOBA_TAPOVI, p.tapova, 0.45)
	elseif p.faza == "Prelaz" then
		-- karta prethodne ode u ranac, kamera pređe na sledeću jelu
		e:zatamni(0)
		s:svetlo(ukusBoja, 0.5 + 0.5 * K.TAPOVA, 0, 0, 0)
		crtajJelu(p, s, 0, 0.4 + 0.35 * K.TAPOVA)
		if p.t < 0.45 then
			e:odlazak(p.t / 0.45)
		else
			e:ocisti()
		end
		s:kadar(0, 0, p.ukupno)
		if p.t >= K.GRUPA.prelaz then
			if p.nagrada then
				e:ocisti()
				p.kutija:kreni(p.ukupno)
				pocniLestvicu(p)
				if igrac:GetAttribute("TD_PreskociAnimaciju") == true and mozeDaPreskoci(p) then
					pukni(p)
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
	elseif p.faza == "Otkrivanje" or p.faza == "Karta" then
		e:zatamni(0)
		e:tapovi(0, 0, 0)
		korakKarte(p, s, e, p.t, dt)
		local tok = p.tok :: T.Tok
		if not p.kartaJavljena and p.t >= tok.karta - tok.pukne then
			p.kartaJavljena = true
			p.faza = "Karta" -- vreme teče dalje, bez skoka
			p.Karta:Fire()
		end
	elseif p.faza == "Izlaz" then
		local trajanje = 0.45
		e:odlazak(math.min(1, p.t / trajanje))
		e:zatamni(T.glatko((p.t - trajanje * 0.45) / K.PRELAZ))
		s:kadar(0.5, 0, p.ukupno)
		if p.t >= trajanje + 0.1 then
			zavrsi(p, "Zatvoreno")
		end
	end
end

------------------------------------------------------------------ javno
function P.postaviNagradu(self: Predstava, n: Karta.Nagrada)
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
		Karta = Signal.novi(), Kraj = Signal.novi(), Dodir = Signal.novi(),
		zahtev = { jela = { vrsta = vrsta, biom = j.biom, nivo = math.clamp(j.nivo, 1, 20) }, brzo = zahtev.brzo == true, grupa = grupa, red = red },
		nagrada = nil, smePreskok = zahtev.smePreskok == true, faza = "Ulaz", t = 0, ukupno = 0, prviPut = prviPut, tapova = 0,
		odTapa = 10, sama = false, kutija = Zvuk.kutija(K.UKUS[vrsta].ton), tok = nil, boja = -1, kartaJavljena = false,
		pocetak = Vector2.new(0.5, 0.5),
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
	local e = ekran or Karta.nova()
	scena, ekran = s, e
	if grupa and red > 1 and s:broj() == #grupa then
		-- sledeća iz grupe: već je istresena i upaljena, samo dođe na red
		s:naRedu(red)
		p.tapova = K.TAPOVA
		p.faza = "Prelaz"
		Zvuk.pusti("Zamah", 3, 0.6)
	elseif grupa and red == 1 then
		e:ocisti()
		s:staviGrupu(grupa, math.random(1, 1000))
	else
		e:ocisti()
		s:staviJelu(j.biom, vrsta, p.zahtev.jela.nivo, math.random(1, 1000))
		s:lampiceTap(0, vrsta, 1)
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
		RunService:BindToRenderStep(VEZA, Enum.RenderPriority.Last.Value, korak)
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
