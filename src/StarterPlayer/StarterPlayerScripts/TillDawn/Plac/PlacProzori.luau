--!strict
--[[
	PLAC PROZORI  (ModuleScript "PlacProzori" u StarterPlayerScripts.TillDawn.Plac) — klijent

	Prozori placa, svi rade i preko dugmadi levo na ekranu (na telefonu ne mora da se hoda):
	  gaj(n?)      "Your grove": svih 10 mesta, tajmeri, "Merge all pairs"; sa n = odmah izbor para za prazno mesto n
	  uzmi(n)      gotova jela: "Open now" / "To backpack"; jela koja još raste: novčići skrate 25 %, Robux je završi
	  koliba(tab)  "Powerups" (po jedan za skrivanje i za Listener-a) i "Skins"
	  drug(id)     spajanje sa drugom na placu vlasnika id
	Izgled je sa odobrene skice (23.12.): Grove je kameni ram sa nišama, Cabin je ormar sa teglama. Sve mere su
	pikseli skice (tabla 1140x690), a ceo prozor se skalira na ekran. Slike: SlikeUI.
	Samo šalje zahteve; server (Spajanje, Skinovi) proverava i menja profil. Tekst je engleski.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))
local KonfigProfila = require(Osnova:WaitForChild("KonfigProfila"))
local Remotes = require(Osnova:WaitForChild("Remotes"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local KSp = require(TD:WaitForChild("Plac"):WaitForChild("KonfigSpajanja"))
local L = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local KProd = require(TD:WaitForChild("Prodavnica"):WaitForChild("KonfigProdavnice"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local OL = require(TD:WaitForChild("Otvaranje"):WaitForChild("OtvaranjeLogika"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local UIFormat = require(TD:WaitForChild("UI"):WaitForChild("UIFormat"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local PlacSvet = require(script.Parent:WaitForChild("PlacSvet"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local IME = "Plac" -- UIDogadjaji.OtvorenProzor

local M = {}

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end
local function imeJele(o: L.OpisJele): string
	return (KO.IME_JELE[o.biom] or o.biom) .. "  " .. UIFormat.zvezdice(o.nivo)
end
local function poruka(tekst: string, vrsta: string)
	UIDogadjaji.Poruka:Fire(tekst, vrsta, 4)
end

------------------------------------------------------------------ okvir: jedan prozor za sve

local SIRINA, VISINA = 1140, 690
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Plac",
	DisplayOrder = 40,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LP:WaitForChild("PlayerGui")) :: ScreenGui
local senka = Stil.napravi("Frame", { -- pozadina iza prozora, i na telefonu hvata promašen dodir
	Name = "Senka",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(9, 8, 16),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Active = true,
	Visible = false,
}, gui) :: Frame
local prozor = Stil.napravi("Frame", {
	Name = "Prozor",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(SIRINA, VISINA),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 2,
}, gui) :: Frame
Stil.skalaProzora(prozor, Vector2.new(SIRINA, VISINA))
local sadrzaj = Stil.napravi("Frame", {
	Name = "Sadrzaj",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
}, prozor) :: Frame
local zatvoriDugme = Stil.dugmeSlika("pecat", { 1032, 52, 84, 84 }, "", 1, prozor) -- crveni voštani pečat
zatvoriDugme.ZIndex = 20
zatvoriDugme.Modal = true -- u prvom licu oslobodi miš dok je prozor otvoren

type Prikaz = () -> () -- puni prozor iz poslednjeg profila
type Odbrojavanje = {
	natpis: TextLabel,
	linija: Frame,
	pocetak: number,
	kraj: number,
	cena: ((number) -> boolean)?, -- (ostalo) osveži cenu; true = prozor treba ponovo nacrtati
}
local prikaz: Prikaz? = nil
local tajmeri: { Odbrojavanje } = {}
local klizaci: { [string]: ScrollingFrame } = {}
local ceka = false -- zahtev je na putu do servera

local function ocisti()
	table.clear(tajmeri)
	table.clear(klizaci)
	sadrzaj:ClearAllChildren()
end

local function osvezi()
	if prikaz and prozor.Visible then
		local mesta: { [string]: Vector2 } = {}
		for ime, k in klizaci do
			mesta[ime] = k.CanvasPosition
		end
		ocisti()
		prikaz()
		for ime, k in klizaci do
			k.CanvasPosition = mesta[ime] or Vector2.zero
		end
	end
end

local function zatvori()
	if prozor.Visible then
		prozor.Visible = false
		senka.Visible = false
		prikaz = nil
		PlacSvet.dugmad(true)
		UIDogadjaji.OtvorenProzor:Fire(nil)
	end
end

local function otvori(p: Prikaz)
	if RK.uRundi() then
		return
	end
	local bio = prozor.Visible
	prikaz = p
	prozor.Visible = true
	senka.Visible = true
	table.clear(klizaci) -- nov prozor počinje od vrha
	PlacSvet.dugmad(false)
	if not bio then
		UIDogadjaji.OtvorenProzor:Fire(IME)
	end
	osvezi()
end

local function grupa(m: { number }, roditelj: Instance?): Frame
	return Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
	}, roditelj)
end

-- Ram Grove prozora sa naslovom.
local function okvirGaja(naslov: string)
	Stil.slika("grove", { 20, 10, 1100, 670 }, sadrzaj)
	Stil.slovo(naslov, { 320, 60, 500, 52 }, 46, sadrzaj)
	zatvoriDugme.Position = UDim2.fromOffset(1032, 52)
end

local function jelaSlika(o: L.OpisJele, m: { number }, roditelj: Instance)
	SlikeUI.jela(grupa(m, roditelj), o.biom, o.nivo, KO.BOJA_JELE[o.biom] or B.zlato)
end

-- duzina = ukupna dužina sadržaja; zadata unapred da položaj ostane isti i posle osvežavanja
local function klizac(ime: string, m: { number }, vodoravno: boolean, razmak: number, duzina: number): ScrollingFrame
	local k = Stil.napravi("ScrollingFrame", {
		Name = ime,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = B.zlato,
		CanvasSize = if vodoravno then UDim2.fromOffset(duzina, 0) else UDim2.fromOffset(0, duzina),
		ScrollingDirection = if vodoravno then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y,
	}, sadrzaj) :: ScrollingFrame
	Stil.napravi("UIListLayout", {
		Padding = UDim.new(0, razmak),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if vodoravno then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
	}, k)
	klizaci[ime] = k
	return k
end

-- Poruka kad u prozoru nema ničega.
local function prazno(gore: string, dole: string)
	Stil.slika("panj", { 460, 210, 220, 168 }, sadrzaj)
	Stil.slovo(gore, { 220, 392, 700, 48 }, 42, sadrzaj)
	Stil.slovo(dole, { 220, 444, 700, 32 }, 26, sadrzaj, { TextColor3 = B.zlato })
end

------------------------------------------------------------------ zahtevi serveru

local RAZLOZI = {
	Runda = "You can't do that during a round.",
	RanacPun = "Your backpack is full. Open or merge some trees first.",
	MestoZauzeto = "That stump is taken.",
	NemaJele = "That tree is no longer in your backpack.",
	NajviseNivo = "This tree already has all its stars.",
	NijeGotovo = "It's still growing.",
	NemaNovcica = "Not enough coins. Find some in the snow at night.",
	VecSkraceno = "Coins work once per tree.",
	Imas = "You already have this skin.",
	Zabranjeno = "This is not available for your account.",
	Uskoro = "Coming soon.",
	Proba = "Finish the test tutorial first.",
} :: { [string]: string }

local function zovi(ime: string, ...: any): (any, string?)
	if ceka then
		return nil, nil
	end
	ceka = true
	local argumenti = table.pack(...)
	local ok, a, b = pcall(function()
		return Remotes.funkcija(ime):InvokeServer(table.unpack(argumenti, 1, argumenti.n))
	end)
	ceka = false
	if not ok then
		a, b = nil, "Greska"
	end
	if type(b) == "string" then
		poruka(RAZLOZI[b] or "Something went wrong. Please try again.", "Upozorenje")
	end
	return a, b
end

local function spojiSve()
	local n, razlog = zovi("Plac_SpojiSve")
	if type(n) == "number" and not razlog then
		poruka(if n > 0 then ("%d %s growing."):format(n, if n == 1 then "tree is" else "trees are") else "No pairs to merge, or no free stump.", "Info")
	end
end

local function uzmi(n: number, odmahOtvori: boolean)
	local jela = zovi("Plac_Uzmi", n, odmahOtvori)
	if type(jela) ~= "table" then
		return
	end
	zatvori()
	if odmahOtvori then
		UIDogadjaji.OtvoriJele:Fire({ jela })
	else
		poruka(imeJele(jela) .. " is in your backpack.", "Nagrada")
	end
end

------------------------------------------------------------------ gaj

-- Novčić i broj u jednom redu, zajedno u sredini pravougaonika m.
local function cenaRed(n: number, m: { number }, velicina: number, roditelj: Instance): TextLabel
	local f = grupa(m, roditelj)
	f.ZIndex = 3
	Stil.napravi("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, math.floor(velicina * 0.25)),
	}, f)
	local ikona = Stil.napravi("Frame", { BackgroundTransparency = 1, LayoutOrder = 1, Size = UDim2.fromOffset(m[4], m[4]) }, f)
	SlikeUI.novcic(ikona, 3)
	return Stil.slovo(UIFormat.novcici(n), { 0, 0, 0, m[4] }, velicina, f, {
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 3,
	})
end

local function ubrzaj(n: number)
	if zovi("Plac_Ubrzaj", n) == true then
		osvezi()
	end
end

-- "Finish now" za Robux: vidi ga samo ko vidi prodavnicu (TD_Shop). Cena stiže sa Roblox-a.
local cenaRobux: number? = nil
local traziRobux = false
local function traziCenuRobux()
	local id = KProd.PROIZVODI.Zavrsi.id
	if id == 0 or cenaRobux or traziRobux then
		return
	end
	traziRobux = true
	task.spawn(function()
		local ok, info = pcall(function()
			return (MarketplaceService :: any):GetProductInfoAsync(id, Enum.InfoType.Product)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			cenaRobux = info.PriceInRobux
			osvezi()
		end
		traziRobux = false
	end)
end

local function zavrsiRobux(n: number)
	if zovi("Prodavnica_Zavrsi", n) == true then
		osvezi()
	end
end

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function kratkoTrajanje(s: number): string
	return if s >= 3600 and s % 3600 == 0 then (s // 3600) .. "h" else L.vreme(s)
end

------------------------------------------------------------------ zašto se spaja (Nikola 1.1.2027): šta jače ispada i koliko češće

local ZELENA = Color3.fromRGB(150, 232, 120)

local function slikaPowerupa(id: string, m: { number }, roditelj: Instance)
	Stil.slika("Pow_" .. id, m, roditelj, { ScaleType = Enum.ScaleType.Fit, ZIndex = 3 })
end

local function puta(stara: L.OpisJele, nova: L.OpisJele): string
	return ("%dx"):format(OL.putaBolje(nova.biom, OL.nivoSrece(stara), OL.nivoSrece(nova)))
end

-- Red ispod para: "4x more often:" i dva najjača powerupa te jele sa kratkim opisom.
local function redJakih(stara: L.OpisJele, nova: L.OpisJele, y: number, roditelj: Instance)
	local LEVO = { TextXAlignment = Enum.TextXAlignment.Left }
	Stil.slovo(puta(stara, nova), { 44, y, 84, 62 }, 56, roditelj, { TextColor3 = ZELENA })
	Stil.slovo("better chance", { 130, y + 3, 170, 30 }, 27, roditelj, LEVO)
	Stil.slovo("for the best", { 130, y + 31, 170, 30 }, 27, roditelj, LEVO)
	for i, x in OL.jaki(nova.biom) do
		local lx = 300 + (i - 1) * 286
		slikaPowerupa(x.id, { lx, y - 2, 66, 66 }, roditelj)
		Stil.slovo(x.ime, { lx + 72, y + 2, 214, 32 }, 28, roditelj, LEVO).TextColor3 = B.zlato
		Stil.slovo(KP.KRATKO[x.id], { lx + 72, y + 33, 214, 28 }, 23, roditelj, LEVO)
	end
end

-- Isto, preko dna velike slike jele (raste / gotova je).
local function trakaJakih(stara: L.OpisJele, nova: L.OpisJele)
	local f = Stil.napravi("Frame", {
		Name = "Jaki",
		Position = UDim2.fromOffset(170, 478),
		Size = UDim2.fromOffset(390, 118),
		BackgroundColor3 = Color3.fromRGB(12, 10, 14),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, sadrzaj) :: Frame
	Stil.uglovi(f, UDim.new(0, 18))
	Stil.slovo(puta(stara, nova) .. " better chance", { 0, 6, 390, 36 }, 32, f, { TextColor3 = ZELENA })
	for i, x in OL.jaki(nova.biom) do
		local lx = 8 + (i - 1) * 190
		slikaPowerupa(x.id, { lx, 46, 62, 62 }, f)
		Stil.slovo(x.ime, { lx + 64, 48, 122, 58 }, 25, f, { TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextColor3 = B.zlato })
	end
end

local RED_PARA = 260
local function prikaziParove(mesto: number): Prikaz
	return function()
		okvirGaja("Pick a pair")
		local p = ProfilKlijent.pregled()
		local ponude = if p then L.ponude(p.ranac) else {}
		if #ponude == 0 then
			prazno("No pairs yet", "You need 2 of the same tree with the same stars.")
			return
		end
		local prvo = p ~= nil and p.tutorijal[KSp.KLJUC_PRVO] ~= true
		local lista = klizac("Parovi", { 105, 136, 945, 480 }, false, 4, #ponude * (RED_PARA + 4))
		for i, x in ponude do
			local boja = KO.BOJA_JELE[x.nova.biom] or B.zlato
			local f = grupa({ 0, 0, 930, RED_PARA }, lista)
			f.LayoutOrder = i
			Stil.slika("red", { 0, 0, 930, RED_PARA }, f)
			jelaSlika(x.a, { 50, 0, 150, 166 }, f)
			Stil.slovo("x2", { 196, 62, 80, 56 }, 52, f)
			Stil.slovo(UIFormat.zvezdice(x.a.nivo), { 60, 150, 150, 30 }, 27, f, { TextColor3 = boja })
			local strela = Stil.slika("strelica", { 288, 48, 150, 90 }, f)
			TweenService:Create(
				strela,
				TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Position = UDim2.fromOffset(297, 48) }
			):Play()
			Stil.sjaj({ 427, -6, 200, 196 }, boja, 0.45, f)
			jelaSlika(x.nova, { 450, -2, 154, 170 }, f)
			Stil.slovo(UIFormat.zvezdice(x.nova.nivo), { 452, 150, 150, 30 }, 27, f, { TextColor3 = boja })
			Stil.slovo(kratkoTrajanje(L.trajanje(x.nova.nivo, prvo)), { 596, 68, 116, 48 }, 36, f)
			Stil.dugmeSlika("d_zeleno", { 706, 48, 190, 90 }, "Merge", 38, f, function()
				if zovi("Plac_Spoji", mesto, x.a.id, x.b.id) == true then
					zatvori()
				end
			end)
			redJakih(x.a, x.nova, 182, f)
		end
	end
end

local CW, CH = 182, 222
local function kartica(n: number, p: Tipovi.ProfilPregled, roditelj: Instance)
	local k = grupa({ 110 + (n - 1) % 5 * (CW + 3), 136 + (n - 1) // 5 * (CH + 2), CW, CH }, roditelj)
	local m = p.mesta[tostring(n)]
	if n > p.brojMesta then
		local ima, treba = L.napredak(p.statistika, n)
		Stil.slika("zaklj", { 0, 0, CW, CH }, k)
		Stil.stani(Stil.slovo(KSp.CILJEVI[n].tekst, { 13, 112, CW - 26, 50 }, 25, k, { TextWrapped = true }))
		Stil.slovo(("%d / %d"):format(ima, treba), { 0, 162, CW, 30 }, 28, k, { TextColor3 = Color3.fromRGB(207, 224, 242) })
		Stil.linija({ 31, 199, 120, 6 }, ima / math.max(1, treba), Color3.fromRGB(169, 205, 240), k)
		return
	end
	if not m then
		-- cela niša je dugme
		Stil.dugmeSlika("nisa", { 0, 0, CW, CH }, "", 1, k, function()
			otvori(prikaziParove(n))
		end)
		Stil.slika("panj", { 10, 30, 162, 124 }, k, { ZIndex = 2 })
		Stil.slovo("Merge", { 0, 164, CW, 38 }, 34, k, { ZIndex = 2 })
		return
	end
	local nova = L.nova(m.jele, m.drug)
	local boja = KO.BOJA_JELE[nova.biom] or B.zlato
	local nivo = UIFormat.zvezdice(nova.nivo)
	local UGAO = { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2 }
	if sada() >= m.kraj then
		-- dodir jele otvara veliki prikaz (na telefonu su dugmad u niši mala)
		Stil.dugmeSlika("nisa_zlato", { 0, 0, CW, CH }, "", 1, k, function()
			M.uzmi(n)
		end)
		Stil.sjaj({ 0, 0, CW, 180 }, B.zlato, 0.35, k)
		jelaSlika(nova, { 14, -4, CW - 28, 178 }, k) -- jela puni nišu (Nikola 27.12.: bile su premale)
		Stil.slovo(nivo, { 15, 12, 120, 28 }, 26, k, UGAO).TextColor3 = B.zlato
		Stil.dugmeSlika("d_zeleno", { 9, 160, 112, 54 }, "Open", 30, k, function()
			uzmi(n, true)
		end)
		-- u ranac: ranac kao slika; ceo natpis je u velikom prikazu (dodir jele)
		local uRanac = Stil.dugmeSlika("nisa", { 119, 160, 54, 54 }, "", 1, k, function()
			uzmi(n, false)
		end)
		Stil.slika("Skin_HollowLogPack", { 8, 7, 38, 38 }, uRanac, { ScaleType = Enum.ScaleType.Fit, ZIndex = 2 })
		return
	end
	-- raste: dodir otvara veliki prikaz sa ubrzavanjem (tamo se plaća, ne ovde slučajnim dodirom)
	Stil.dugmeSlika("nisa", { 0, 0, CW, CH }, "", 1, k, function()
		M.uzmi(n)
	end)
	Stil.sjaj({ 0, 0, CW, 170 }, boja, 0.55, k)
	jelaSlika(nova, { 18, -4, CW - 36, 158 }, k)
	Stil.slovo(nivo, { 15, 12, 120, 28 }, 26, k, UGAO).TextColor3 = boja
	Stil.slika("d_drvo", { 20, 172, CW - 40, 44 }, k, { ZIndex = 2 })
	local cenaNatpis: TextLabel? = nil
	if m.skraceno then
		Stil.slovo("Growing", { 20, 178, CW - 40, 31 }, 26, k, { ZIndex = 3 })
	else
		cenaNatpis = cenaRed(L.cena(m.kraj - sada()), { 20, 178, CW - 40, 31 }, 26, k)
	end
	table.insert(tajmeri, {
		cena = function(ostalo: number): boolean
			if cenaNatpis then
				cenaNatpis.Text = UIFormat.novcici(L.cena(ostalo))
			end
			return false
		end,
		natpis = Stil.slovo(L.vreme(m.kraj - sada()), { 0, 134, CW, 32 }, 30, k, { ZIndex = 2 }),
		linija = Stil.linija({ 31, 166, 120, 6 }, 1 - (m.kraj - sada()) / math.max(1, m.kraj - m.pocetak), boja, k),
		pocetak = m.pocetak,
		kraj = m.kraj,
	})
end

local function prikaziGaj()
	okvirGaja("Your grove")
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	for n = 1, KonfigProfila.MESTA_MAX do
		kartica(n, p, sadrzaj)
	end
	if #L.sviParovi(p.ranac, 1) > 0 then
		Stil.dugmeSlika("d_jantar", { 390, 586, 360, 80 }, "Merge all pairs", 35, sadrzaj, spojiSve)
	end
end

function M.gaj(mesto: number?)
	local p = ProfilKlijent.pregled()
	if mesto and p and p.mesta[tostring(mesto)] == nil then
		otvori(prikaziParove(mesto))
	else
		otvori(prikaziGaj)
	end
end

-- Ranac "Merge": igrač je već izabrao jelu, pa dve takve odmah idu na prvi slobodan panj.
-- Kad su svi zauzeti, otvori ceo Grove (tu se vidi šta raste).
function M.spoji(biom: string, nivo: number)
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	local mesto: number? = nil
	for n = 1, p.brojMesta do
		if p.mesta[tostring(n)] == nil then
			mesto = n
			break
		end
	end
	if not mesto then
		poruka("All your stumps are taken.", "Info")
		otvori(prikaziGaj)
		return
	end
	for _, x in L.ponude(p.ranac) do
		if x.a.biom == biom and x.a.nivo == nivo then
			if zovi("Plac_Spoji", mesto, x.a.id, x.b.id) == true then
				poruka(("%s is growing. %s better chance for strong powerups!"):format(imeJele(x.nova), puta(x.a, x.nova)), "Nagrada")
			end
			return
		end
	end
end

-- Jela koja još raste: koliko fali, novčići jednom skrate 25 %, a celu odmah završi samo Robux.
local function prikaziRast(n: number, p: Tipovi.ProfilPregled, m: Tipovi.Mesto)
	okvirGaja("Your tree is growing")
	local nova = L.nova(m.jele, m.drug)
	local boja = KO.BOJA_JELE[nova.biom] or B.zlato
	local ostalo = m.kraj - sada()
	Stil.slika("nisa", { 150, 145, 430, 470 }, sadrzaj)
	Stil.sjaj({ 165, 170, 400, 420 }, boja, 0.5, sadrzaj)
	jelaSlika(nova, { 210, 158, 310, 330 }, sadrzaj)
	trakaJakih(m.jele[1], nova)
	Stil.slovo(KO.IME_JELE[nova.biom] or nova.biom, { 600, 150, 400, 52 }, 46, sadrzaj, { TextColor3 = boja })
	Stil.slovo(UIFormat.zvezdice(nova.nivo) .. (if nova.sreca then "  lucky" else ""), { 600, 202, 400, 38 }, 32, sadrzaj)
	local natpis = Stil.slovo(L.vreme(ostalo), { 600, 246, 400, 66 }, 62, sadrzaj)
	local linija = Stil.linija({ 660, 318, 280, 8 }, 1 - ostalo / math.max(1, m.kraj - m.pocetak), boja, sadrzaj)

	local imam = p.novcici
	local dovoljno = imam >= L.cena(ostalo)
	local cenaNatpis: TextLabel? = nil
	local skrati: TextLabel? = nil
	local posto = math.floor(KSp.SKRACENJE * 100 + 0.5)
	local function skratiTekst(sad: number): string
		return ("Cuts %s off the wait"):format(L.vreme(sad * KSp.SKRACENJE))
	end
	if m.skraceno then
		Stil.slovo("Coins already sped it up", { 600, 372, 400, 40 }, 33, sadrzaj)
		Stil.slovo("Coins work once per tree.", { 600, 414, 400, 32 }, 25, sadrzaj, { TextColor3 = B.zlato })
	else
		local d = Stil.dugmeSlika(if dovoljno then "d_zeleno" else "d_drvo", { 640, 332, 320, 112 }, "", 1, sadrzaj, function()
			if imam >= L.cena(m.kraj - sada()) then
				ubrzaj(n)
			else
				poruka("Not enough coins. Find them in the snow at night.", "Info")
			end
		end)
		Stil.slovo(("Speed up %d%%"):format(posto), { 0, 20, 320, 38 }, 32, d, { ZIndex = 3 })
		cenaNatpis = cenaRed(L.cena(ostalo), { 0, 57, 320, 32 }, 28, d)
		if dovoljno then
			skrati = Stil.slovo(skratiTekst(ostalo), { 600, 444, 400, 30 }, 25, sadrzaj, { TextColor3 = B.zlato })
		else
			Stil.slovo("Find coins in the snow at night", { 600, 444, 400, 30 }, 25, sadrzaj, { TextColor3 = B.zlato })
		end
	end
	if p.zavrsenja > 0 or (LP:GetAttribute("TD_Shop") == true and LP:GetAttribute("TD_ShopSreca") == true) then
		traziCenuRobux()
		local proba = KProd.PROIZVODI.Zavrsi.id == 0
		local cena = if p.zavrsenja > 0 then "Paid" elseif proba then (if RunService:IsStudio() then "Robux test" else "Coming soon") elseif cenaRobux then utf8.char(0xE002) .. cenaRobux else "..."
		local d = Stil.dugmeSlika("d_jantar", { 640, 476, 320, 92 }, "", 1, sadrzaj, function()
			zavrsiRobux(n)
		end)
		Stil.slovo("Finish now", { 0, 13, 320, 34 }, 29, d, { ZIndex = 3 })
		Stil.slovo(cena, { 0, 45, 320, 30 }, 25, d, { ZIndex = 3 })
	end
	Stil.slovo("You have", { 640, 568, 150, 32 }, 26, sadrzaj, { TextXAlignment = Enum.TextXAlignment.Right })
	cenaRed(imam, { 796, 568, 130, 32 }, 28, sadrzaj)
	table.insert(tajmeri, {
		natpis = natpis,
		linija = linija,
		pocetak = m.pocetak,
		kraj = m.kraj,
		cena = function(sad: number): boolean
			local cena = L.cena(sad)
			if cenaNatpis then
				cenaNatpis.Text = UIFormat.novcici(cena)
			end
			if skrati then
				skrati.Text = skratiTekst(sad)
			end
			return cenaNatpis ~= nil and not dovoljno and imam >= cena -- čekanje se skratilo: sad ima dovoljno
		end,
	})
end

function M.uzmi(n: number)
	otvori(function()
		local p = ProfilKlijent.pregled()
		local m = p and p.mesta[tostring(n)]
		if not m then
			zatvori()
			return
		end
		if sada() < m.kraj then
			prikaziRast(n, p :: Tipovi.ProfilPregled, m)
			return
		end
		okvirGaja("Your tree is ready")
		local nova = L.nova(m.jele, m.drug)
		local boja = KO.BOJA_JELE[nova.biom] or B.zlato
		Stil.slika("nisa_zlato", { 150, 145, 430, 470 }, sadrzaj)
		Stil.sjaj({ 165, 170, 400, 420 }, boja, 0.35, sadrzaj)
		jelaSlika(nova, { 210, 158, 310, 330 }, sadrzaj)
		trakaJakih(m.jele[1], nova)
		Stil.slovo(KO.IME_JELE[nova.biom] or nova.biom, { 600, 170, 400, 52 }, 46, sadrzaj, { TextColor3 = boja })
		Stil.slovo(UIFormat.zvezdice(nova.nivo) .. (if nova.sreca then "  lucky" else ""), { 600, 226, 400, 42 }, 36, sadrzaj)
		Stil.slovo(imeBioma(nova.biom), { 600, 270, 400, 34 }, 27, sadrzaj, { TextColor3 = B.zlato })
		Stil.dugmeSlika("d_zeleno", { 640, 335, 320, 140 }, "Open", 58, sadrzaj, function()
			uzmi(n, true)
		end)
		Stil.dugmeSlika("d_drvo", { 660, 490, 280, 88 }, "To backpack", 36, sadrzaj, function()
			uzmi(n, false)
		end)
	end)
end

------------------------------------------------------------------ koliba: ormar sa teglama

-- Boje retkosti tamnije od KS.BOJA_RETKOSTI, za tekst na papiru.
local BOJA_NA_PAPIRU = {
	Common = Color3.fromRGB(92, 102, 112),
	Uncommon = Color3.fromRGB(47, 122, 60),
	Rare = Color3.fromRGB(42, 90, 168),
	Epic = Color3.fromRGB(109, 59, 176),
	Legendary = Color3.fromRGB(160, 92, 8),
	Mythic = Color3.fromRGB(165, 30, 34),
	Secret = Color3.fromRGB(30, 28, 38),
} :: { [string]: Color3 }

type Predmet = {
	id: string,
	ime: string,
	retkost: string,
	slika: string,
	opis: string,
	uzet: boolean,
	uzmi: string, -- tekst dugmeta kad nije uzet
	jeste: string, -- tekst dugmeta kad jeste
	akcija: () -> (),
	cena: number?, -- skin koji igrač još nema: cena u novčićima
}
local otvorena: { [string]: string } = {} -- tab -> id tegle čiji je papir otvoren

local prikaziPowerupe: Prikaz
local prikaziSkinove: Prikaz

local ETIKETA = { 18, 111, 114, 44 }
local imeStil = { ZIndex = 4, TextColor3 = B.mastilo, TextWrapped = true }
local function tegla(x: Predmet, red: number, tab: string, roditelj: Instance)
	local g = Stil.napravi("ImageButton", {
		LayoutOrder = red,
		Size = UDim2.fromOffset(150, 175),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
	}, roditelj) :: ImageButton
	if x.uzet then
		local s = Stil.sjaj({ -26, -10, 202, 200 }, Color3.fromRGB(255, 175, 80), 0.3, g)
		TweenService:Create(
			s,
			TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ ImageTransparency = 0.55 }
		):Play()
	end
	Stil.napravi("ImageLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(33, 34),
		Size = UDim2.fromOffset(84, 74),
		ScaleType = Enum.ScaleType.Fit,
		Image = x.slika,
		ZIndex = 2,
	}, g)
	Stil.slika("j_" .. x.retkost, { 0, 0, 150, 175 }, g, { ZIndex = 3 })
	-- ime u dva reda da bude čitljivo i na telefonu; retkost kaže prsten tegle i papir
	Stil.debelo(Stil.stani(Stil.slovo(x.ime, ETIKETA, 23, g, imeStil, false)))
	if x.cena then
		local c = Stil.napravi("Frame", {
			Name = "Cena",
			Position = UDim2.fromOffset(22, 2),
			Size = UDim2.fromOffset(106, 32),
			BackgroundColor3 = Color3.fromRGB(12, 10, 14),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, g)
		Stil.uglovi(c, UDim.new(0, 12))
		cenaRed(x.cena, { 0, 3, 106, 26 }, 25, c)
	end
	if x.uzet then
		Stil.slika("fx_kvacica", { 4, 30, 44, 44 }, g, { ZIndex = 5 })
	end
	g.Activated:Connect(function()
		otvorena[tab] = x.id
		osvezi()
	end)
end

local function polica(ime: string, y: number, tekst: string, boja: Color3, tab: string, predmeti: { Predmet }, kadNema: string, x0: number) -- levo od x0 stoje dugmad sekcija
	Stil.slovo(tekst, { 118, y - 3, 640, 32 }, 30, sadrzaj, { TextColor3 = boja, TextXAlignment = Enum.TextXAlignment.Left })
	if #predmeti == 0 then
		Stil.slovo(kadNema, { x0 + 14, y + 80, 764 - x0, 40 }, 32, sadrzaj, { TextColor3 = B.tekstSlab })
		return
	end
	local k = klizac(ime, { x0, y + 24, 796 - x0, 181 }, true, 14, 22 + #predmeti * 164)
	Stil.napravi("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 4) }, k)
	for i, x in predmeti do
		tegla(x, i, tab, k)
	end
end

local function mojiNovcici(): number
	local p = ProfilKlijent.pregled()
	return if p then p.novcici else 0
end

local function papir(x: Predmet)
	local f = grupa({ 794, 146, 268, 476 }, sadrzaj) -- preko ivica ormara, da slova budu krupna
	f.ZIndex = 3
	f.Rotation = 1
	Stil.slika("papir", { 0, 0, 268, 476 }, f)
	Stil.napravi("ImageLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(34, 36),
		Size = UDim2.fromOffset(200, 180),
		ScaleType = Enum.ScaleType.Fit,
		Image = x.slika,
	}, f)
	Stil.debelo(Stil.stani(Stil.slovo(x.ime, { 28, 226, 212, 42 }, 35, f, { TextColor3 = B.mastilo }, false)), 0.9)
	Stil.debelo(Stil.slovo(x.retkost, { 16, 266, 236, 30 }, 28, f, { TextColor3 = BOJA_NA_PAPIRU[x.retkost] }, false))
	Stil.debelo(Stil.stani(Stil.slovo(x.opis, { 24, 298, 220, 34 }, 28, f, { TextColor3 = B.mastilo, TextWrapped = true }, false)))
	if x.cena then
		-- kupovina: dugme je cena, zeleno kad igrač ima dovoljno
		local dovoljno = mojiNovcici() >= x.cena
		local d = Stil.dugmeSlika(if dovoljno then "d_zeleno" else "d_drvo", { 30, 376, 208, 84 }, "", 1, f, x.akcija)
		Stil.slovo("Buy", { 0, 10, 208, 34 }, 31, d, { ZIndex = 3 })
		cenaRed(x.cena, { 0, 43, 208, 30 }, 28, d)
		return
	end
	Stil.dugmeSlika(if x.uzet then "d_zeleno" else "d_drvo", { 30, 384, 208, 72 }, if x.uzet then x.jeste else x.uzmi, 34, f, x.akcija)
end

local function zaglavljeKolibe(tab: string)
	-- na telefonu levi gornji ugao pokrivaju Roblox dugmad (meni, chat, mikrofon): kartice idu udesno
	local tel = Stil.telefon()
	local natpis = if tel then { 744, 300 } else { 560, 420 }
	Stil.slika("natpis", { natpis[1], 0, natpis[2], 110 }, sadrzaj)
	Stil.slovo("Your cabin", { natpis[1], 42, natpis[2], 44 }, 38, sadrzaj)
	for i, t in { { "Powerupi", "Powerups" }, { "Skinovi", "Skins" } } do
		local da = t[1] == tab
		local d = Stil.dugmeSlika(if da then "tab_da" else "tab_ne", { (if tel then 326 else 56) + (i - 1) * 202, 42, 200, 76 }, t[2], 31, sadrzaj, function()
			otvori(if t[1] == "Skinovi" then prikaziSkinove else prikaziPowerupe)
		end)
		local n = d:FindFirstChild("Natpis") :: TextLabel
		n.TextColor3 = if da then B.slonovaca else Color3.fromRGB(181, 170, 164)
	end
	zatvoriDugme.Position = UDim2.fromOffset(1044, 74)
end

local function ormar(tab: string, police: { { Predmet } })
	zaglavljeKolibe(tab)
	Stil.slika("orman", { 20, 84, 1100, 600 }, sadrzaj)
	-- papir: tegla koju je igrač dodirnuo, inače izabrana, inače prva
	local prva: Predmet? = nil
	local izabrana: Predmet? = nil
	local dodirnuta: Predmet? = nil
	for _, lista in police do
		for _, x in lista do
			prva = prva or x
			if x.uzet then
				izabrana = izabrana or x
			end
			if x.id == otvorena[tab] then
				dodirnuta = x
			end
		end
	end
	local x = dodirnuta or izabrana or prva
	if x then
		papir(x)
	end
end

local ROZE = Color3.fromRGB(240, 144, 138)

-- Skinovi po sekcijama (Nikola 1.1.2027): na polici stoje samo predmeti jedne vrste, levo su dugmad vrsta.
type Sekcija = { id: string, ime: string }
local SEKCIJE: { [string]: { [string]: { Sekcija } } } = {
	Skinovi = { -- id = slot skina
		Gore = { { id = "Otisci", ime = "Footprints" }, { id = "Ranac", ime = "Backpacks" }, { id = "Fenjer", ime = "Lanterns" } },
		Dole = { { id = "ListenerTelo", ime = "Skins" }, { id = "ListenerCulo", ime = "Senses" } },
	},
}
local izabranaSekcija: { [string]: string } = {} -- tab + polica -> id sekcije

local function prviZaPapir(lista: { Predmet }): string?
	for _, x in lista do
		if x.uzet then
			return x.id
		end
	end
	return if lista[1] then lista[1].id else nil
end

-- cela koliba: skupi(polica, sekcija) vraća predmete na toj polici
local function kolibaPoSekcijama(tab: string, skupi: (string, string) -> { Predmet })
	local police = { Gore = {}, Dole = {} } :: { [string]: { [string]: { Predmet } } }
	local otvorene: { [string]: string } = {}
	for ime, sekcije in SEKCIJE[tab] do
		local saIzabranim: string? = nil
		local puna: string? = nil
		for _, sek in sekcije do
			local lista = skupi(ime, sek.id)
			police[ime][sek.id] = lista
			if #lista > 0 then
				puna = puna or sek.id
			end
			for _, x in lista do
				if x.uzet then
					saIzabranim = saIzabranim or sek.id
				end
			end
		end
		-- dok igrač ne izabere sekciju, otvorena je ona sa izabranim predmetom, inače prva u kojoj ima nešto
		local sada = izabranaSekcija[tab .. ime] or saIzabranim or puna or sekcije[1].id
		if puna then
			izabranaSekcija[tab .. ime] = sada -- ostaje ista i kad igrač skine predmet
		end
		otvorene[ime] = sada
	end
	ormar(tab, { police.Gore[otvorene.Gore], police.Dole[otvorene.Dole] })
	for ime, sekcije in SEKCIJE[tab] do
		local y = if ime == "Gore" then 184 else 389
		local naslov = if ime == "Gore" then "When you hide" else "When you are the Listener"
		local boja = if ime == "Gore" then B.zlato else ROZE
		polica(ime .. "_" .. otvorene[ime], y, naslov, boja, tab, police[ime][otvorene[ime]], "Coming soon", 290)
		for i, sek in sekcije do
			local lista = police[ime][sek.id]
			local da = sek.id == otvorene[ime]
			local d = Stil.dugmeSlika(if da then "tab_da" else "tab_ne", { 116, y + 29 + (i - 1) * 55, 164, 52 }, sek.ime, 29, sadrzaj, function()
				izabranaSekcija[tab .. ime] = sek.id
				otvorena[tab] = prviZaPapir(lista) :: any -- papir desno odmah pokaže predmet iz nove sekcije
				osvezi()
			end)
			local n = d:FindFirstChild("Natpis") :: TextLabel
			n.TextColor3 = if da then B.zlato elseif #lista > 0 then B.slonovaca else Color3.fromRGB(135, 126, 121)
			for _, x in lista do
				if x.uzet then -- ovde je ono što igrač nosi
					Stil.slika("fx_kvacica", { 138, -6, 32, 32 }, d, { ZIndex = 3 })
					break
				end
			end
		end
	end
end

-- Powerupi kao kartice (Nikola 1.1.2027: pregledniji izbor, drugačije od skinova): jedna strana odjednom,
-- na kartici slika, ime, čemu služi i koliko upotreba ima. Dodir = uzmi, ponovni dodir = ostavi.
local stranaPowerupa = "Tragac"

prikaziPowerupe = function()
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	zaglavljeKolibe("Powerupi")
	Stil.slika("pl_tabla", { 20, 84, 1100, 596 }, sadrzaj)
	for i, t in { { "Tragac", "When you hide" }, { "Cuvar", "When you are the Listener" } } do
		local da = stranaPowerupa == t[1]
		local d = Stil.dugmePloca(if da then "pl_zlatna" else "pl_tamna", 70, {
			Position = UDim2.fromOffset(if i == 1 then 70 else 580, 128),
			Size = UDim2.fromOffset(490, 70),
		}, t[2], 31, sadrzaj, function()
			stranaPowerupa = t[1]
			osvezi()
		end)
		if not da then
			Stil.natpisDugmeta(d).TextColor3 = Color3.fromRGB(181, 170, 164)
		end
		if (if i == 1 then p.izabraniPowerup else p.izabraniCuvar) then
			Stil.slika("fx_kvacica", { 444, 17, 34, 34 }, d, { ZIndex = 3 }) -- za ovu stranu je već nešto izabrano
		end
	end

	local strana = stranaPowerupa
	local izabran = if strana == "Tragac" then p.izabraniPowerup else p.izabraniCuvar
	local ima = {}
	for _, x in KP.POWERUPI do
		if x.strana == strana and p.powerupi[x.id] then
			table.insert(ima, x)
		end
	end
	if #ima == 0 then
		prazno("No powerups yet", "Open trees to get some")
		return
	end
	local redova = math.ceil(#ima / 2)
	local k = Stil.napravi("ScrollingFrame", {
		Name = "Kartice",
		Position = UDim2.fromOffset(62, 204),
		Size = UDim2.fromOffset(1018, 434),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = B.zlato,
		CanvasSize = UDim2.fromOffset(0, 8 + redova * 106),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, sadrzaj) :: ScrollingFrame
	klizaci["Kartice_" .. strana] = k
	Stil.napravi("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8) }, k)
	Stil.napravi("UIGridLayout", {
		CellSize = UDim2.fromOffset(495, 98),
		CellPadding = UDim2.fromOffset(10, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, k)
	for i, x in ima do
		local stak = p.powerupi[x.id]
		local da = izabran == x.id
		local g = Stil.dugmePloca(if da then "pl_zlatna" else "pl_papir", 98, { Name = x.id, LayoutOrder = i }, "", 1, k, function()
			Remotes.dogadjaj("Plac_Powerup"):FireServer(strana, if da then "" else x.id)
		end)
		Stil.napravi("ImageLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(18, 9),
			Size = UDim2.fromOffset(80, 80),
			ScaleType = Enum.ScaleType.Fit,
			Image = SlikeUI.powerup(x.id),
		}, g)
		local function red(tekst: string, y: number, visina: number, velicina: number, naPapiru: Color3)
			local t = Stil.slovo(tekst, { 112, y, 306, visina }, velicina, g, {
				TextColor3 = if da then B.slonovaca else naPapiru,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, da)
			if not da then
				Stil.debelo(t)
			end
		end
		red(x.ime, 12, 38, 34, BOJA_NA_PAPIRU[x.retkost])
		red(KP.KRATKO[x.id] or x.opis, 50, 34, 28, B.mastilo)
		local pecat = Stil.slika("znacka", { 426, 22, 54, 54 }, g)
		Stil.slovo(tostring(stak.upotrebe + (stak.broj - 1) * x.upotrebe), { 0, 0, 54, 52 }, 30, pecat)
		if da then
			Stil.slika("fx_kvacica", { -8, -8, 44, 44 }, g, { ZIndex = 3 })
		end
	end
end

prikaziSkinove = function()
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	-- svi skinovi koji se prodaju, i oni koje igrač već ima (Nikola 1.1.2027: kupuju se novčićima)
	kolibaPoSekcijama("Skinovi", function(_ime: string, slot: string): { Predmet }
		local izlaz: { Predmet } = {}
		for _, x in KS.SKINOVI do
			local ima = (p.skinovi.posedovani[x.id] or 0) > 0
			local cena = if ima then nil else KS.cena(x)
			if x.slot == slot and (ima or cena) then
				local jeste = p.skinovi.obuceni[slot] == x.id
				local slika = SlikeUI.skin(x.id)
				table.insert(izlaz, {
					id = x.id,
					ime = x.ime,
					retkost = x.retkost,
					slika = if slika ~= "" then slika else SlikeUI.powerup(x.id), -- čula su među powerup slikama
					opis = KS.IME_SLOTA[slot] or slot,
					uzet = jeste,
					uzmi = "Wear",
					jeste = "Wearing",
					cena = cena,
					akcija = function()
						if cena then
							if zovi("Skin_Kupi", x.id) == true then
								otvorena.Skinovi = x.id
								poruka(x.ime .. " is yours!", "Nagrada")
							end
							return
						end
						Remotes.dogadjaj("Skin_Obuci"):FireServer(slot, if jeste then "" else x.id)
					end,
				})
			end
		end
		return izlaz
	end)
	Stil.slovo("You have", { 500, 181, 130, 32 }, 27, sadrzaj, { TextXAlignment = Enum.TextXAlignment.Right })
	cenaRed(p.novcici, { 636, 181, 140, 32 }, 30, sadrzaj)
end

function M.koliba(tab: string)
	otvori(if tab == "Skinovi" then prikaziSkinove else prikaziPowerupe)
end

------------------------------------------------------------------ spajanje sa drugom

local drugVlasnik: number? = nil

local function panjDruga(i: number): Instance?
	local placevi = workspace:FindFirstChild("TillDawn_Placevi")
	for _, plac in if placevi then placevi:GetChildren() else {} do
		if plac:GetAttribute("TD_Vlasnik") == drugVlasnik then
			local f = plac:FindFirstChild("Skriv")
			return if f then f:FindFirstChild("Drug_" .. i) else nil
		end
	end
	return nil
end

local function opisPanja(m: Instance?): string
	local o = if m then L.izTeksta(m:GetAttribute("TD_Jela")) else nil
	if not m or not o then
		return "no tree yet"
	end
	return imeJele(o) .. (if m:GetAttribute("TD_Potvrdio") == true then "  (ready)" else "")
end

-- Niša jednog igrača: ime gore, jela koju je stavio (ili prazan panj).
local function nisaDruga(x: number, ime: string, m: Instance?)
	local o = if m then L.izTeksta(m:GetAttribute("TD_Jela")) else nil
	local spreman = m ~= nil and o ~= nil and m:GetAttribute("TD_Potvrdio") == true
	Stil.slika(if spreman then "nisa_zlato" else "nisa", { x, 128, 232, 236 }, sadrzaj)
	Stil.slovo(ime, { x + 14, 142, 204, 30 }, 25, sadrzaj, { TextTruncate = Enum.TextTruncate.AtEnd })
	if o then
		local boja = KO.BOJA_JELE[o.biom] or B.zlato
		Stil.sjaj({ x + 20, 160, 192, 170 }, boja, 0.5, sadrzaj)
		jelaSlika(o, { x + 36, 174, 160, 142 }, sadrzaj)
		Stil.slovo(if spreman then "Ready" else UIFormat.zvezdice(o.nivo), { x, 318, 232, 30 }, 26, sadrzaj, { TextColor3 = if spreman then B.zlato else boja })
	else
		Stil.slika("panj", { x + 36, 190, 160, 122 }, sadrzaj)
		Stil.slovo("No tree yet", { x, 318, 232, 30 }, 24, sadrzaj, { TextColor3 = B.tekstSlab })
	end
end

local function prikaziDruga()
	okvirGaja("Merge with a friend")
	local id = drugVlasnik
	local p = ProfilKlijent.pregled()
	if not p or not id then
		return
	end
	local moj = id == LP.UserId
	local ja, on = panjDruga(if moj then 1 else 2), panjDruga(if moj then 2 else 1)
	local stavio = ja ~= nil and ja:GetAttribute("TD_Jela") ~= nil and ja:GetAttribute("TD_Ime") == LP.DisplayName
	local potvrdio = stavio and (ja :: Instance):GetAttribute("TD_Potvrdio") == true
	local imeDruga = on and on:GetAttribute("TD_Ime")
	nisaDruga(130, "You", ja)
	Stil.slovo("+", { 362, 206, 60, 80 }, 64, sadrzaj)
	nisaDruga(422, if type(imeDruga) == "string" then imeDruga else "Friend", on)
	Stil.slovo("Same tree, same stars. You both get 1 stronger, luckier tree.", { 676, 140, 340, 70 }, 25, sadrzaj, { TextWrapped = true })
	if stavio then
		Stil.dugmeSlika(if potvrdio then "d_jantar" else "d_zeleno", { 726, 216, 240, 84 }, if potvrdio then "Waiting..." else "Merge", 36, sadrzaj, function()
			Remotes.dogadjaj("Plac_DrugPotvrdi"):FireServer(id, not potvrdio)
		end)
		Stil.dugmeSlika("d_drvo", { 746, 304, 200, 58 }, "Take back", 27, sadrzaj, function()
			Remotes.dogadjaj("Plac_DrugStavi"):FireServer(id, "")
		end)
	end
	-- jele iz ranca, grupisane; prvo one koje odgovaraju drugovoj
	local njegova = if on then L.izTeksta(on:GetAttribute("TD_Jela")) else nil
	local videno: { [string]: number } = {}
	type Grupa = { jela: Tipovi.Jela, odgovara: boolean }
	local grupe: { Grupa } = {}
	for _, j in p.ranac do
		if j.kupljena then
			continue -- jela iz prodavnice se ne spaja sa drugom
		end
		local k = L.uTekst(j)
		if not videno[k] then
			table.insert(grupe, { jela = j, odgovara = njegova == nil or (njegova.biom == j.biom and njegova.nivo == j.nivo) })
		end
		videno[k] = (videno[k] or 0) + 1
	end
	table.sort(grupe, function(a: Grupa, b: Grupa): boolean
		if a.odgovara ~= b.odgovara then
			return a.odgovara
		end
		if a.jela.nivo ~= b.jela.nivo then
			return a.jela.nivo > b.jela.nivo
		end
		return L.uTekst(a.jela) < L.uTekst(b.jela)
	end)
	if #grupe == 0 then
		Stil.slovo("Your backpack is empty", { 220, 440, 700, 48 }, 40, sadrzaj)
		Stil.slovo("Bring some trees back from the woods.", { 220, 490, 700, 34 }, 26, sadrzaj, { TextColor3 = B.zlato })
		return
	end
	Stil.slovo("Place a tree from your backpack", { 130, 372, 880, 32 }, 27, sadrzaj, { TextColor3 = B.zlato })
	local lista = klizac("Ranac", { 116, 406, 908, 216 }, true, 4, #grupe * (CW + 4))
	for i, g in grupe do
		local j = g.jela
		local boja = if g.odgovara then KO.BOJA_JELE[j.biom] or B.zlato else B.tekstSlab
		local d = Stil.dugmeSlika("nisa", { 0, 0, CW, 206 }, "", 1, lista, if g.odgovara
			then function()
				Remotes.dogadjaj("Plac_DrugStavi"):FireServer(id, j.id)
			end
			else nil)
		d.LayoutOrder = i
		jelaSlika(j, { 18, 2, CW - 36, 172 }, d)
		Stil.slovo(UIFormat.zvezdice(j.nivo), { 16, 12, 120, 28 }, 26, d, { TextColor3 = boja, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
		Stil.slovo("x" .. videno[L.uTekst(j)], { 0, 162, CW, 34 }, 30, d, { ZIndex = 4 })
		if not g.odgovara then
			-- ne odgovara drugovoj jeli: potamni celu nišu
			local t = Stil.napravi("Frame", {
				Size = UDim2.new(1, -16, 1, -16),
				Position = UDim2.fromOffset(8, 8),
				BackgroundColor3 = Color3.fromRGB(12, 10, 14),
				BackgroundTransparency = 0.4,
				BorderSizePixel = 0,
				ZIndex = 5,
			}, d)
			Stil.uglovi(t, UDim.new(0, 26))
			Stil.slovo("Doesn't match", { 0, 84, CW, 30 }, 24, d, { ZIndex = 6 })
		end
	end
end

function M.drug(vlasnikUserId: number)
	drugVlasnik = vlasnikUserId
	otvori(prikaziDruga)
end

------------------------------------------------------------------ veze

zatvoriDugme.Activated:Connect(zatvori)
ProfilKlijent.Promenjen:Connect(osvezi)
UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	if ime ~= nil and ime ~= IME and prozor.Visible then
		prozor.Visible = false
		senka.Visible = false
		prikaz = nil
		PlacSvet.dugmad(true)
	end
end)
UIDogadjaji.TraziProzor:Connect(function(ime: any, biom: any, nivo: any)
	if ime == "Spajanje" and type(biom) == "string" and type(nivo) == "number" then
		M.spoji(biom, nivo)
	end
end)
LP:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
	if RK.uRundi() then
		zatvori()
	end
end)

-- koliko gotovih jela čeka (za dugme levo)
function M.gotovih(): number
	local p = ProfilKlijent.pregled()
	local n = 0
	if p then
		for _, m in p.mesta do
			if sada() >= m.kraj then
				n += 1
			end
		end
	end
	return n
end

task.spawn(function()
	local staro = ""
	while true do
		task.wait(0.5)
		if not prozor.Visible then
			continue
		end
		local gotovo = false
		for _, t in tajmeri do
			local ostalo = t.kraj - sada()
			t.natpis.Text = L.vreme(ostalo)
			t.linija.Size = UDim2.fromScale(math.clamp(1 - ostalo / math.max(1, t.kraj - t.pocetak), 0, 1), 1)
			gotovo = gotovo or ostalo <= 0 or (t.cena ~= nil and t.cena(ostalo))
		end
		if gotovo then
			osvezi()
		elseif prikaz == prikaziDruga then
			-- stanje panjeva stiže preko atributa, ne preko profila
			local a, b = panjDruga(1), panjDruga(2)
			local novo = opisPanja(a) .. opisPanja(b) .. tostring(a and a:GetAttribute("TD_Ime")) .. tostring(b and b:GetAttribute("TD_Ime"))
			if novo ~= staro then
				staro = novo
				osvezi()
			end
		end
	end
end)

return M
