--!strict
--[[
	PRODAVNICA PROZOR  (ModuleScript "ProdavnicaProzor" u StarterPlayerScripts.TillDawn.Prodavnica) — klijent, samo izgled

	Izgled po Nikolinom predlogu od 1.1.2027:
	Početna strana (raspored Nikola 2.1.2027): Starter Pack (ceo red, poklon) / 4 jele 2 u redu / Coins (ceo red, 4 paketa) /
	Be The Listener + Big Backpack / VIP (ceo red, zlatan). Lista se pomera. Obična kartica je scena za sebe:
	slika bioma, velika 3D jela ili skin koji se njiše i svetli (Model3D), zraci, čestice bioma i šareno debelo dugme (Efekti).
	Strana jedne stavke: ista scena preko celog prozora, desno tabla sa šansama u bojama retkosti, dole dugmad sa cenom.
	Nikola 1.1.2027: bez staklenih dugmadi; šarenije i zanimljivije deci.
	Šta piše i šta dugmad rade odlučuje Prodavnica.client.luau.

	  local r = ProdavnicaProzor.napravi(gui, { izaberi, nazad, biom, kupi, zatvori })
	  r.vidljiv() ; r.pokazi(da) ; r.napuni(podaci) ; r.napuniPocetnu(kartice)
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Znak = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ZnakStrane"))

local Model3D = require(script.Parent:WaitForChild("Model3D"))
local Efekti = require(script.Parent:WaitForChild("Efekti"))

local B = Stil.BOJE

-- jela = jela iz `biom`; skin = id skina; slika = rezerva dok 3D modela nema
export type Slika = { jela: boolean?, skin: string?, zlatniFenjer: boolean?, dole: number?, biom: string, nivo: number, boja: Color3, slika: string? }
export type Red = { tekst: string, retkost: string, sansa: string, slika: string, strana: string? }
export type Dugme = { kljuc: string, tekst: string, radi: boolean }
export type Podaci = {
	ime: string,
	opis: string,
	slika: Slika,
	pozadina: string,
	biomi: { { id: string, slika: string } }, -- {} = nema izbora
	biom: string,
	biomTekst: string,
	sanse: { Red },
	napomene: { string },
	dugmad: { Dugme },
}
export type Kartica = { id: string, ime: string, kratko: string, pozadina: string, slike: { Slika }, cena: string, radi: boolean,
	vrsta: string, -- "Obicna" (pola reda) | "Starter" | "Novcici" | "VIP" (ceo red, svaka ima svoj izgled)
	puta: number?, -- Starter: koliko komada svake jele sa slike
	nalepnica: string?, -- Starter: tekst na zvezdi
	paketi: { Paket }?, -- Novcici
	stavke: { string }?, -- VIP: šta sve dobija
}
export type Paket = { kljuc: string, broj: string, cena: string, radi: boolean, visak: number, najbolji: boolean }
export type Akcije = {
	nazad: () -> (),
	izaberi: (id: string) -> (),
	biom: (id: string) -> (),
	kupi: (kljuc: string) -> (),
	zatvori: () -> (),
}

local SIRINA, VISINA = 1140, 690 -- kao RanacProzor

local BELA = Color3.new(1, 1, 1)
local TAMNO = Color3.fromRGB(8, 9, 16)
local BOJA_RETKOSTI = { -- pločica iza svake nagrade
	Common = Color3.fromRGB(128, 146, 166),
	Uncommon = Color3.fromRGB(52, 178, 74),
	Rare = Color3.fromRGB(36, 128, 240),
	Epic = Color3.fromRGB(156, 70, 235),
	Legendary = Color3.fromRGB(250, 150, 20),
	Mythic = Color3.fromRGB(236, 44, 70),
	Secret = Color3.fromRGB(255, 255, 255),
} :: { [string]: Color3 }

local DUGME = {
	zeleno = Color3.fromRGB(70, 205, 60),
	narandzasto = Color3.fromRGB(255, 150, 25),
	plavo = Color3.fromRGB(45, 150, 255),
	zlatno = Color3.fromRGB(255, 196, 30),
	sivo = Color3.fromRGB(120, 124, 134),
}
local CRNA = Color3.new()

local LEVO = { TextXAlignment = Enum.TextXAlignment.Left }
local LEVO_GORE = { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true }

local M = {}

-- piramida novčića sa `redova` redova; novčić na vrhu se okreće oko svoje ose (slika se sužava i širi)
local function gomila(m: { number }, redova: number, roditelj: GuiObject)
	local d = math.min(72, m[3] / (0.74 * (redova - 1) + 1), m[4] / (0.42 * (redova - 1) + 1))
	local cx, dno = m[1] + m[3] / 2, m[2] + m[4] - d / 2
	for r = redova, 1, -1 do -- r = koliko ih je u redu; donji red je ispred
		for i = 1, r do
			local n = SlikeUI.novcic(roditelj, 3 + r)
			n.AnchorPoint = Vector2.new(0.5, 0.5)
			n.Position = UDim2.fromOffset(cx + (i - (r + 1) / 2) * d * 0.74, dno - (redova - r) * d * 0.42)
			n.Size = UDim2.fromOffset(d, d)
			if r == 1 then
				Efekti.dodaj(n, function(t)
					n.Size = UDim2.fromOffset(d * math.max(0.12, math.abs(math.cos(t * 1.6))), d)
				end)
			end
		end
	end
end

-- 3D model, a ako ga nema, stara slika
local function crtaj(s: Slika, m: { number }, roditelj: GuiObject, faza: number)
	if Model3D.napravi(roditelj, m, s, faza) then
		return
	end
	local f = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		ZIndex = 2,
	}, roditelj) :: Frame
	if s.jela then
		SlikeUI.jela(f, s.biom, s.nivo, s.boja)
	elseif s.slika then
		Stil.slika("", { 0, 0, m[3], m[4] }, f, { Image = s.slika, ScaleType = Enum.ScaleType.Fit })
	end
end

local function preliv(o: Instance, ugao: number, od: number, do_: number)
	Stil.napravi("UIGradient", { Rotation = ugao, Transparency = NumberSequence.new(od, do_) }, o)
end

-- čestice i boje okvira po stavci
local function cesticeZa(s: Slika): string
	if s.zlatniFenjer then
		return "Zlato"
	elseif s.dole then
		return "Zar"
	end
	return s.biom
end

-- prazna kartica i njena pozadina. Pozadina je CanvasGroup jer samo on seče zakrenute slike (zraci, pahulje) na ivici.
local function podloga(m: { number }, ugao: number, boja: Color3, roditelj: Instance): (Frame, CanvasGroup)
	local f = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(m[1] + m[3] / 2, m[2] + m[4] / 2),
		Size = UDim2.fromOffset(m[3], m[4]),
	}, roditelj) :: Frame
	local r = UDim.new(0, ugao)
	Stil.uglovi(f, r)
	local g = Stil.napravi("CanvasGroup", { Name = "Pozadina", BackgroundColor3 = boja, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 0 }, f) :: CanvasGroup
	Stil.uglovi(g, r)
	return f, g
end

-- šarena pozornica: slika bioma u jarkoj boji, zraci, čestice, okvir čije boje kruže
local function scena(slika: string, s: Slika, m: { number }, ugao: number, zraci: { { number } }, broj: number, duga: boolean, roditelj: Instance): Frame
	local w, h = m[3], m[4]
	local f, g = podloga(m, ugao, s.boja, roditelj)
	Stil.slika("", { 0, 0, w, h }, g, { Image = slika, ScaleType = Enum.ScaleType.Crop, ImageColor3 = BELA })
	-- boja jele preko slike: levo jača i tamnija (tekst), desno skoro ništa
	local boja = Stil.napravi("Frame", { BackgroundColor3 = BELA, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, g)
	Stil.napravi("UIGradient", {
		Rotation = 12,
		Color = ColorSequence.new(s.boja:Lerp(CRNA, 0.62), s.boja),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.45, 0.6), NumberSequenceKeypoint.new(1, 0.85) }),
	}, boja)
	for _, z in zraci do
		Efekti.zraci(g, z[1], z[2], z[3], s.boja)
	end
	Efekti.cestice(g, w, h, cesticeZa(s), broj)
	local ivica = Stil.ivica(f, BELA, 5, 0)
	Efekti.okvir(ivica, if duga then Efekti.SARENO else { s.boja, BELA, s.boja, s.boja:Lerp(CRNA, 0.25) }, f)
	return f
end

-- debelo šareno dugme kao igračka: tamna donja ivica, svetao vrh, odsjaj koji prelazi. fn = nil: ne može da se klikne
local function dugme(tekst: string, m: { number }, velicina: number, roditelj: Instance, fn: (() -> ())?, boja: Color3): ImageButton
	boja = if fn then boja else DUGME.sivo
	local DNO = if m[4] > 50 then 7 else 5
	local d = Stil.napravi("ImageButton", {
		AutoButtonColor = false,
		BackgroundColor3 = boja:Lerp(CRNA, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(m[1] + m[3] / 2, m[2] + m[4] / 2),
		Size = UDim2.fromOffset(m[3], m[4]),
		ZIndex = 6,
	}, roditelj) :: ImageButton
	local r = UDim.new(0, math.floor(m[4] / 3))
	Stil.uglovi(d, r)
	Stil.ivica(d, Color3.fromRGB(28, 16, 22), 3, 0)
	local lice = Stil.napravi("Frame", { Name = "Lice", BackgroundColor3 = BELA, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -DNO) }, d) :: Frame
	Stil.uglovi(lice, r)
	Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(boja:Lerp(BELA, 0.38), boja) }, lice)
	local vrh = Stil.napravi("Frame", {
		BackgroundColor3 = BELA,
		BackgroundTransparency = 0.68,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0.36, 0),
	}, lice)
	Stil.uglovi(vrh, r)
	local t = Stil.stani(Stil.cist(tekst, { 10, 1, m[3] - 20, m[4] - DNO - 2 }, velicina, lice, { Name = "Natpis", ZIndex = 3 }))
	t.TextColor3 = if fn then BELA else Color3.fromRGB(215, 215, 220)
	if fn then
		Efekti.odsjaj(lice, r)
		local function gore()
			lice.Position = UDim2.new()
		end
		d.MouseEnter:Connect(function()
			Efekti.narasti(d, 1.07)
		end)
		d.MouseLeave:Connect(function()
			gore()
			Efekti.narasti(d, 1)
		end)
		d.MouseButton1Down:Connect(function()
			lice.Position = UDim2.fromOffset(0, DNO - 2)
		end)
		d.MouseButton1Up:Connect(gore)
		d.Activated:Connect(function()
			local sg = d:FindFirstAncestorOfClass("ScreenGui")
			if sg then
				local p = d.AbsolutePosition + d.AbsoluteSize / 2 - sg.AbsolutePosition
				Efekti.prasak(sg, p.X, p.Y)
			end
			fn()
		end)
	end
	return d
end

-- zlatne zvezdice jele
local function zvezdice(broj: number, x: number, y: number, velicina: number, roditelj: Instance)
	for i = 1, broj do
		local z = Stil.napravi("TextLabel", {
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			Position = UDim2.fromOffset(x + (i - 1) * velicina, y),
			Size = UDim2.fromOffset(velicina, velicina),
			Text = "★",
			TextColor3 = Color3.fromRGB(255, 214, 40),
			TextScaled = true,
			ZIndex = 6,
		}, roditelj) :: TextLabel
		Stil.napravi("UIStroke", { Color = Color3.fromRGB(110, 52, 0), Thickness = 2 }, z)
	end
end

-- isti sadržaj se ne crta ponovo (3D modeli bi trepnuli, lista bi skočila na vrh)
local function otisak(x: any): string
	if type(x) ~= "table" then
		return tostring(x)
	end
	local k: { string } = {}
	for i, v in x do
		table.insert(k, `{i}={otisak(v)}`)
	end
	table.sort(k)
	return "{" .. table.concat(k, ";") .. "}"
end

function M.napravi(gui: ScreenGui, akcije: Akcije)
	local senka = Stil.napravi("Frame", {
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
	Stil.klikPored(senka, prozor, akcije.zatvori)
	Stil.slika("grove", { 20, 10, 1100, 670 }, prozor)
	local naslov = Stil.cist("Shop", { 320, 58, 500, 56 }, 50, prozor)
	naslov.TextColor3 = BELA
	Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 244, 150), Color3.fromRGB(255, 150, 40)) }, naslov)
	local mesta = {}
	for i = 0, 7 do -- levo odozdo na gore
		table.insert(mesta, { 66, 590 - i * 56 })
	end
	for i = 0, 3 do
		table.insert(mesta, { 128 + i * 52, 112 })
	end
	for i = 0, 3 do
		table.insert(mesta, { 858 + i * 50, 112 })
	end
	for i = 0, 7 do
		table.insert(mesta, { 1076, 198 + i * 56 })
	end
	for i = 0, 15 do
		table.insert(mesta, { 1010 - i * 58, 648 })
	end
	Efekti.lampice(prozor, mesta)
	local pecat = Stil.dugmeSlika("pecat", { 1032, 52, 84, 84 }, "", 1, prozor, akcije.zatvori)
	pecat.ZIndex = 20
	pecat.Modal = true -- u prvom licu oslobodi miš dok je prozor otvoren

	local pocetna = Stil.napravi("ScrollingFrame", {
		Name = "Pocetna",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(92, 130),
		Size = UDim2.fromOffset(964, 494),
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = B.slonovaca,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
	}, prozor) :: ScrollingFrame
	local strana = Stil.napravi("Frame", {
		Name = "Strana",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(98, 134),
		Size = UDim2.fromOffset(946, 486),
		Visible = false,
	}, prozor) :: Frame

	-- providno dugme preko cele kartice, ispod dugmeta sa cenom
	local function klikPreko(d: Frame, fn: () -> ())
		local preko = Stil.napravi("TextButton", { Name = "Klik", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, d) :: TextButton
		preko.Activated:Connect(fn)
		preko.MouseEnter:Connect(function()
			Efekti.narasti(d, 1.015)
		end)
		preko.MouseLeave:Connect(function()
			Efekti.narasti(d, 1)
		end)
	end
	local function natpis(tekst: string, m: { number }, velicina: number, o: Instance, osobine: { [string]: any }?): TextLabel
		local t = Stil.stani(Stil.cist(tekst, m, velicina, o, osobine))
		t.ZIndex = 6
		t.TextColor3 = BELA
		return t
	end
	local function uBoji(t: TextLabel, gore: Color3, dole: Color3)
		Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(gore, dole) }, t)
	end

	-- m = mesto kartice u listi; cela kartica je dugme. siroka = sama u redu
	local function kartica(k: Kartica, m: { number }, red: number, siroka: boolean)
		local function klik()
			akcije.izaberi(k.id)
		end
		local w, h, mw = m[3], m[4], 256
		local d = scena(k.pozadina, k.slike[1], m, 20, { { w - 6 - mw / 2, h / 2, h * 1.7 } }, 13, false, pocetna)
		d.Name = k.id
		klikPreko(d, klik)
		crtaj(k.slike[1], { w - 6 - mw, 5, mw, h - 10 }, d, red * 0.37)
		Efekti.iskrice(d, { w - 6 - mw, 5, mw, h - 10 }, 4, k.slike[1].boja:Lerp(BELA, 0.5))
		local W = if siroka then 560 else 226
		uBoji(natpis(k.ime, { 20, 14, W, 46 }, 37, d, LEVO), BELA, k.slike[1].boja:Lerp(BELA, 0.35))
		natpis(k.kratko, { 20, 62, W - 20, 62 }, 26, d, LEVO_GORE)
		if k.slike[1].jela then
			zvezdice(k.slike[1].nivo, 20, 132, 38, d)
		end
		dugme(k.cena, { 20, h - 74, 184, 60 }, 34, d, if k.radi then klik else nil, DUGME.zeleno).Name = "Cena"
	end

	-- STARTER PACK: umotan poklon. Crveno-bele pruge koje klize, a svaka jela izlazi iz svoje kugle
	local function karticaStarter(k: Kartica, m: { number })
		local function klik()
			akcije.izaberi(k.id)
		end
		local w, h = m[3], m[4]
		local CRVENO, ZLATNO = Color3.fromRGB(214, 22, 44), Color3.fromRGB(255, 206, 60)
		local d, g = podloga(m, 26, CRVENO, pocetna)
		d.Name = k.id
		local PRUGA = 52
		local pruge = Stil.napravi("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, g) :: Frame
		for i = -2, math.ceil(w / PRUGA / 2) + 2 do
			Stil.napravi("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(255, 120, 120),
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(i * PRUGA * 2, h / 2),
				Rotation = 28,
				Size = UDim2.fromOffset(PRUGA * 0.88, h * 1.7),
			}, pruge)
		end
		Efekti.dodaj(pruge, function(t)
			pruge.Position = UDim2.fromOffset((t * 24) % (PRUGA * 2), 0)
		end)
		-- levo tamnije, da se slova čitaju
		local tamno = Stil.napravi("Frame", { BackgroundColor3 = Color3.fromRGB(110, 0, 22), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, g)
		preliv(tamno, 0, 0.12, 1)
		Efekti.zraci(g, 668, h / 2 + 20, 860, ZLATNO)
		Efekti.cestice(g, w, h, "Sever", 22)
		Efekti.okvir(Stil.ivica(d, BELA, 8, 0), { ZLATNO, BELA, ZLATNO, Color3.fromRGB(240, 120, 20) }, d)
		klikPreko(d, klik)

		local n = #k.slike
		local korak = (w - 384) / n
		for i, s in k.slike do
			local cx, cy, D = 378 + (i - 0.5) * korak, h - 98, 134
			local kugla = Stil.slika("", { cx - D / 2, cy - D / 2, D, D }, d, { Image = SlikeUI.id("Glas_" .. s.biom), ScaleType = Enum.ScaleType.Crop, ZIndex = 1 })
			Stil.uglovi(kugla, UDim.new(0.5, 0))
			Stil.ivica(kugla, ZLATNO, 6, 0)
			crtaj(s, { cx - 84, 8, 168, h - 46 }, d, i * 0.21)
			uBoji(natpis(`x{k.puta or 1}`, { cx - 40, h - 66, 80, 56 }, 50, d), BELA, s.boja:Lerp(BELA, 0.3))
		end
		Efekti.iskrice(d, { 384, 5, w - 390, h - 10 }, 12, ZLATNO)

		uBoji(natpis(k.ime, { 24, 14, 346, 70 }, 64, d, LEVO), Color3.fromRGB(255, 250, 200), ZLATNO)
		natpis(k.kratko, { 24, 88, 330, 76 }, 32, d, LEVO_GORE)
		zvezdice(k.slike[1].nivo, 24, 170, 46, d)
		dugme(k.cena, { 24, h - 98, 218, 80 }, 46, d, if k.radi then klik else nil, DUGME.zeleno).Name = "Cena"
		-- žuta zvezda sa popustom
		local z = Stil.napravi("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Position = UDim2.fromOffset(310, h - 76), Size = UDim2.fromOffset(104, 104), ZIndex = 7 }, d) :: Frame
		for i = 0, 2 do
			local u = Stil.napravi("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 226, 30), BorderSizePixel = 0, Position = UDim2.fromScale(0.5, 0.5), Rotation = i * 30, Size = UDim2.fromScale(0.84, 0.84) }, z)
			Stil.uglovi(u, UDim.new(0, 6))
		end
		local zt = Stil.slovo(k.nalepnica or "", { 8, 12, 88, 80 }, 34, z, { TextWrapped = true, ZIndex = 3 })
		zt.TextColor3 = BELA
		Efekti.dodaj(z, function(t)
			z.Rotation = -10 + 6 * math.sin(t * 2.2)
			local v = 104 * (1 + 0.05 * math.sin(t * 4.4))
			z.Size = UDim2.fromOffset(v, v)
		end)
	end

	-- COINS: riznica. 4 paketa, gomila raste sa cenom; najisplativiji ima dugin okvir
	local function karticaNovcici(k: Kartica, m: { number })
		local w, h = m[3], m[4]
		local ZLATNO = Color3.fromRGB(255, 206, 60)
		local d, g = podloga(m, 26, Color3.fromRGB(0, 120, 130), pocetna)
		d.Name = k.id
		local sloj = Stil.napravi("Frame", { BackgroundColor3 = BELA, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, g)
		Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(0, 66, 104), Color3.fromRGB(0, 176, 150)) }, sloj)
		Efekti.zraci(g, w / 2, h, 1100, Color3.fromRGB(60, 230, 190))
		Efekti.cestice(g, w, h, "Zlato", 18)
		Efekti.okvir(Stil.ivica(d, BELA, 6, 0), { ZLATNO, BELA, ZLATNO, Color3.fromRGB(230, 130, 20) }, d)
		uBoji(natpis(k.ime, { 24, 8, 170, 58 }, 54, d, LEVO), Color3.fromRGB(255, 250, 200), ZLATNO)
		natpis(k.kratko, { 200, 20, 400, 40 }, 32, d, LEVO)

		local p = k.paketi or {}
		local RAZ = 14
		local pw = (w - 32 - (#p - 1) * RAZ) / math.max(1, #p)
		for i, x in p do
			local y = 80
			local function klik()
				akcije.kupi(x.kljuc)
			end
			local c = Stil.napravi("Frame", {
				Name = x.kljuc,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = BELA,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(16 + (i - 1) * (pw + RAZ) + pw / 2, (y + h - 16) / 2),
				Size = UDim2.fromOffset(pw, h - 16 - y),
				ZIndex = 6,
			}, d) :: Frame
			Stil.uglovi(c, UDim.new(0, 18))
			local boje = if x.najbolji then { Color3.fromRGB(190, 60, 235), Color3.fromRGB(70, 20, 130) } else { Color3.fromRGB(30, 92, 168), Color3.fromRGB(12, 36, 84) }
			Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(boje[1], boje[2]) }, c)
			local ivica = Stil.ivica(c, if x.najbolji then BELA else ZLATNO, if x.najbolji then 6 else 3, 0)
			if x.najbolji then
				Efekti.okvir(ivica, Efekti.SARENO, c)
				Efekti.odsjaj(c, UDim.new(0, 18))
			end
			Stil.slika("fx_sjaj", { pw / 2 - 110, -40, 220, 220 }, c, { ImageColor3 = ZLATNO, ImageTransparency = 0.35, ZIndex = 2 })
			gomila({ 10, 22, pw - 20, 104 }, i + 1, c)
			if x.radi then
				klikPreko(c, klik)
			end
			uBoji(natpis(x.broj, { 8, 124, pw - 16, 52 }, 50, c), Color3.fromRGB(255, 250, 200), ZLATNO)
			dugme(x.cena, { 14, h - 16 - y - 70, pw - 28, 58 }, 34, c, if x.radi then klik else nil, DUGME.zeleno).Name = "Cena"
			if x.visak > 0 then
				local nal = Stil.napravi("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = if x.najbolji then Color3.fromRGB(255, 60, 70) else Color3.fromRGB(255, 130, 20),
					Position = UDim2.fromOffset(pw / 2, 2),
					Size = UDim2.fromOffset(if x.najbolji then pw - 6 else 138, 40),
					ZIndex = 8,
				}, c) :: Frame
				Stil.uglovi(nal, UDim.new(0, 14))
				Stil.ivica(nal, BELA, 3, 0)
				natpis(if x.najbolji then `BEST VALUE +{x.visak}%` else `+{x.visak}%`, { 6, 1, if x.najbolji then pw - 18 else 126, 38 }, 30, nal)
				if x.najbolji then
					Efekti.dodaj(nal, function(t)
						nal.Rotation = 2.5 * math.sin(t * 3)
					end)
				end
			end
		end
	end

	-- VIP: kraljevski. Tamno ljubičast prošiven somot, zlato i kruna
	local function karticaVIP(k: Kartica, m: { number })
		local function klik()
			akcije.izaberi(k.id)
		end
		local w, h = m[3], m[4]
		local ZLATNO, TAMNO_ZLATNO = Color3.fromRGB(255, 214, 80), Color3.fromRGB(214, 130, 10)
		local d, g = podloga(m, 26, Color3.fromRGB(38, 8, 62), pocetna)
		d.Name = k.id
		local sloj = Stil.napravi("Frame", { BackgroundColor3 = BELA, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, g)
		Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(104, 24, 150), Color3.fromRGB(26, 4, 46)) }, sloj)
		local ROMB = 66
		for r = 0, math.ceil(h / ROMB * 2) do
			for c = 0, math.ceil(w / ROMB) do
				local x, y = (c + (r % 2) / 2) * ROMB, r * ROMB / 2
				local dugmence = Stil.napravi("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = ZLATNO, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(7, 7), BackgroundTransparency = 0.25, ZIndex = 1 }, g)
				Stil.uglovi(dugmence, UDim.new(0.5, 0))
			end
		end
		for i = -math.ceil(h / ROMB), math.ceil((w + h) / ROMB) do -- šavovi
			for _, smer in { 1, -1 } do
				Stil.napravi("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(12, 0, 24), BackgroundTransparency = 0.5, BorderSizePixel = 0, Position = UDim2.fromOffset(i * ROMB + (if smer == 1 then h / 2 else -h / 2), h / 2), Rotation = 45 * smer, Size = UDim2.fromOffset(h * 1.5, 3) }, g)
			end
		end
		Efekti.zraci(g, w - 138, h / 2, 560, ZLATNO)
		Efekti.cestice(g, w, h, "Zlato", 26)
		Efekti.okvir(Stil.ivica(d, BELA, 8, 0), { ZLATNO, BELA, TAMNO_ZLATNO, ZLATNO, TAMNO_ZLATNO }, d)
		klikPreko(d, klik)

		local kruna = Stil.napravi("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Position = UDim2.fromOffset(70, 76), Size = UDim2.fromOffset(92, 92), Text = "👑", TextScaled = true, ZIndex = 6 }, d) :: TextLabel
		Efekti.dodaj(kruna, function(t)
			kruna.Rotation = -8 + 7 * math.sin(t * 2)
		end)
		local ime = natpis(k.ime, { 122, 8, 220, 136 }, 128, d, LEVO)
		local sjaj = Stil.napravi("UIGradient", { Rotation = 20, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ZLATNO),
			ColorSequenceKeypoint.new(0.42, TAMNO_ZLATNO),
			ColorSequenceKeypoint.new(0.5, BELA),
			ColorSequenceKeypoint.new(0.58, TAMNO_ZLATNO),
			ColorSequenceKeypoint.new(1, ZLATNO),
		}) }, ime) :: UIGradient
		Efekti.dodaj(ime, function(t)
			sjaj.Offset = Vector2.new(-0.8 + (t % 2.6) / 2.6 * 1.6, 0)
		end)
		dugme(k.cena, { 24, h - 92, 290, 74 }, 44, d, if k.radi then klik else nil, DUGME.zlatno).Name = "Cena"

		local st = k.stavke or {}
		local sh = (h - 76) / math.max(1, #st)
		for i, tekst in st do
			local p = Stil.napravi("Frame", { BackgroundColor3 = Color3.fromRGB(16, 2, 30), BackgroundTransparency = 0.25, Position = UDim2.fromOffset(352, 18 + (i - 1) * sh), Size = UDim2.fromOffset(330, sh - 10), ZIndex = 6 }, d) :: Frame
			Stil.uglovi(p, UDim.new(0, 14))
			Stil.ivica(p, ZLATNO, 2.5, 0)
			zvezdice(1, 10, (sh - 10 - 34) / 2, 34, p)
			natpis(tekst, { 52, 2, 268, sh - 14 }, 32, p, LEVO).TextColor3 = if i == 1 then ZLATNO else BELA
		end
		natpis("Forever!", { 352, h - 52, 330, 40 }, 34, d).TextColor3 = ZLATNO
		crtaj(k.slike[1], { w - 262, 6, 248, h - 12 }, d, 0)
		Efekti.iskrice(d, { w - 262, 6, 248, h - 12 }, 7, ZLATNO)
	end

	-- kartice iskaču jedna za drugom kad se prodavnica otvori
	local function iskoci()
		local i = 0
		for _, o in pocetna:GetChildren() do
			if o:IsA("Frame") then
				Efekti.skok(o, math.min(i, 6) * 0.06)
				i += 1
			end
		end
	end

	local staraPocetna, staraStrana = "", ""
	local function napuniPocetnu(kartice: { Kartica })
		pocetna.Visible = true
		strana.Visible = false
		local o = otisak(kartice)
		if o == staraPocetna then
			return
		end
		staraPocetna = o
		pocetna:ClearAllChildren()
		local W, H, RAZMAK, OBICNA = 467, 274, 14, 186
		local CELA = W * 2 + RAZMAK
		local y, i = 8, 1
		while i <= #kartice do
			local k = kartice[i]
			local sledeca = kartice[i + 1]
			local visina = H
			if k.vrsta == "Starter" then
				visina = 356
				karticaStarter(k, { 8, y, CELA, visina })
			elseif k.vrsta == "Novcici" then
				visina = 344
				karticaNovcici(k, { 8, y, CELA, visina })
			elseif k.vrsta == "VIP" then
				visina = 262
				karticaVIP(k, { 8, y, CELA, visina })
			elseif sledeca and sledeca.vrsta == "Obicna" then
				kartica(k, { 8, y, W, H }, i, false)
				kartica(sledeca, { 8 + W + RAZMAK, y, W, H }, i + 1, false)
				i += 1
			else -- ostala bi sama u redu
				visina = OBICNA
				kartica(k, { 8, y, CELA, visina }, i, true)
			end
			y += visina + RAZMAK
			i += 1
		end
		pocetna.CanvasSize = UDim2.fromOffset(0, y - RAZMAK + 8)
	end

	local function napuni(p: Podaci)
		pocetna.Visible = false
		strana.Visible = true
		local o = otisak(p)
		if o == staraStrana then
			return
		end
		staraStrana = o
		strana:ClearAllChildren()

		local imaSanse = #p.sanse > 0
		local L = if imaSanse then 456 else 910 -- leva polovina: ime, opis, model, biomi
		local mh = if #p.biomi > 0 then 306 else 372
		local s = scena(p.pozadina, p.slika, { 0, 0, 946, 486 }, 20, { { L / 2 + 9, 92 + mh / 2, 620 } }, 26, false, strana)
		crtaj(p.slika, { 18, 92, L - 18, mh }, s, 0)
		Efekti.iskrice(s, { 60, 92, L - 100, mh }, 7, p.slika.boja:Lerp(BELA, 0.5))
		dugme("Back", { 16, 14, 108, 46 }, 27, s, akcije.nazad, DUGME.plavo).Name = "Nazad"
		if p.slika.jela then
			zvezdice(p.slika.nivo, 24, 122, 42, s)
		end
		local function pisi(tekst: string, m: { number }, velicina: number, osobine: { [string]: any }): TextLabel
			local t = Stil.stani(Stil.cist(tekst, m, velicina, s, osobine))
			t.ZIndex = 6
			return t
		end
		pisi(p.ime, { 136, 12, L - 136, 48 }, 42, LEVO)
		pisi(p.opis, { 20, 64, L - 20, 54 }, 25, LEVO_GORE)
		if #p.biomi > 0 then
			pisi(p.biomTekst, { 20, 378, L - 20, 28 }, 24, LEVO)
			local w = (L - 20 - 3 * 10) / 4
			for i, b in p.biomi do
				local da = b.id == p.biom
				local d = Stil.napravi("ImageButton", {
					Name = b.id,
					AutoButtonColor = true,
					BackgroundColor3 = TAMNO,
					Position = UDim2.fromOffset(20 + (i - 1) * (w + 10), 412),
					Size = UDim2.fromOffset(w, 58),
					Image = b.slika,
					ScaleType = Enum.ScaleType.Crop,
					ImageColor3 = if da then BELA else Color3.fromRGB(190, 190, 190),
					ZIndex = 6,
				}, s) :: ImageButton
				Stil.uglovi(d, UDim.new(0, 10))
				Stil.ivica(d, BELA, if da then 4 else 1.5, if da then 0 else 0.45)
				d.Activated:Connect(function()
					akcije.biom(b.id)
				end)
			end
		end

		-- desno: tabla sa šansama
		local X, DW = 478, 452
		if imaSanse then
			local tabla = Stil.napravi("Frame", {
				Name = "Sanse",
				BackgroundColor3 = p.slika.boja:Lerp(CRNA, 0.78),
				BackgroundTransparency = 0.12,
				Position = UDim2.fromOffset(X, 16),
				Size = UDim2.fromOffset(DW, 384),
				ZIndex = 6,
			}, s) :: Frame
			Stil.uglovi(tabla, UDim.new(0, 16))
			Stil.ivica(tabla, p.slika.boja:Lerp(BELA, 0.45), 4, 0)
			local function red(tekst: string, m: { number }, velicina: number, boja: Color3, osobine: { [string]: any }, gde: Instance?)
				local t = Stil.stani(Stil.slovo(tekst, m, velicina, gde or tabla, osobine))
				t.TextColor3 = boja
				t.ZIndex = 4
			end
			red("Chances", { 20, 7, 300, 38 }, 36, Color3.fromRGB(255, 226, 90), LEVO)
			red("Chances are rounded.", { DW - 210, 14, 190, 24 }, 18, B.slonovaca, { TextXAlignment = Enum.TextXAlignment.Right })
			-- nagrade kao pločice sa slikom, 3 u redu (Nikola 1.1.2027: da se vidi šta se dobija); lista se pomera
			local NAP = 21
			local dno = 384 - 10 - NAP * #p.napomene
			local KOL, PW, PH, SLOVA = 3, 137, 142, 21
			if Stil.telefon() then -- mali ekran: 2 u redu, krupnija slova
				KOL, PW, PH, SLOVA = 2, 208, 156, 31
			end
			local lista = Stil.napravi("ScrollingFrame", {
				Name = "Lista",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(6, 48),
				Size = UDim2.fromOffset(DW - 12, dno - 4 - 48),
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = B.slonovaca,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				CanvasSize = UDim2.fromOffset(0, math.ceil(#p.sanse / KOL) * (PH + 6) + 4),
				ZIndex = 2,
			}, tabla) :: ScrollingFrame
			for i, r in p.sanse do
				local boja = BOJA_RETKOSTI[r.retkost] or BELA
				local f = Stil.napravi("Frame", {
					Name = r.tekst,
					BackgroundColor3 = BELA,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(4 + (i - 1) % KOL * (PW + 5), 4 + (i - 1) // KOL * (PH + 6)),
					Size = UDim2.fromOffset(PW, PH),
				}, lista) :: Frame
				local ugao = UDim.new(0, 12)
				Stil.uglovi(f, ugao)
				Stil.ivica(f, boja:Lerp(BELA, 0.45), 2, 0)
				local g = Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(boja:Lerp(BELA, 0.15), boja:Lerp(CRNA, 0.45)) }, f) :: UIGradient
				if r.retkost == "Secret" then -- duga koja teče
					local k = {}
					for j = 0, 5 do
						table.insert(k, ColorSequenceKeypoint.new(j / 5, Color3.fromHSV(j / 5, 0.75, 0.9)))
					end
					g.Color = ColorSequence.new(k)
					g.Rotation = 30
					Efekti.dodaj(f, function(t)
						g.Offset = Vector2.new(0.35 * math.sin(t * 1.5), 0)
					end)
				elseif r.retkost == "Mythic" or r.retkost == "Legendary" then
					Efekti.odsjaj(f, ugao)
				end
				Stil.slika("fx_sjaj", { PW / 2 - 52, 2, 104, 104 }, f, { ImageTransparency = 0.45, ZIndex = 2 })
				if not r.strana then
					Stil.slika("Slika", { PW / 2 - 34, 24, 68, 68 }, f, { Image = r.slika, ScaleType = Enum.ScaleType.Fit, ZIndex = 3 })
				else
					Znak.powerup(r.strana, r.slika, { PW / 2 - 34, 24, 68, 68 }, f, 3)
					Znak.rec(r.strana, { 0, 3, PW, 22 }, 21, f, false, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = BELA, ZIndex = 4 })
				end
				red(r.tekst, { 5, 91, PW - 10, SLOVA + 3 }, SLOVA, BELA, {}, f)
				red(r.sansa, { 5, 92 + SLOVA, PW - 10, PH - 94 - SLOVA }, SLOVA + 3, Color3.fromRGB(255, 232, 110), {}, f)
			end
			for i, t in p.napomene do
				red(t, { 20, dno + (i - 1) * NAP, DW - 40, NAP }, 18, B.slonovaca, LEVO)
			end
		end

		local n = #p.dugmad
		local w = (DW - (n - 1) * 12) / math.max(1, n)
		for i, d in p.dugmad do
			local b = dugme(d.tekst, { X + (i - 1) * (w + 12), 410, w, 62 }, 33, s, if d.radi
				then function()
					akcije.kupi(d.kljuc)
				end
				else nil, if i == 1 then DUGME.zeleno else DUGME.narandzasto)
			b.Name = d.kljuc
		end
	end

	return {
		vidljiv = function(): boolean
			return prozor.Visible
		end,
		pokazi = function(da: boolean)
			prozor.Visible = da
			senka.Visible = da
			if da then
				task.defer(iskoci) -- kartice se crtaju odmah posle ovoga
			end
		end,
		napuni = napuni,
		napuniPocetnu = napuniPocetnu,
	}
end

return M
