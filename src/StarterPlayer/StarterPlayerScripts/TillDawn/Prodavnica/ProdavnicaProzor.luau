--!strict
--[[
	PRODAVNICA PROZOR  (ModuleScript "ProdavnicaProzor" u StarterPlayerScripts.TillDawn.Prodavnica) — klijent, samo izgled

	Izgled po Nikolinom predlogu od 1.1.2027:
	Početna strana: kartice 2 u redu (Starter Pack preko celog reda), lista se pomera. Svaka kartica je scena za sebe:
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

local Model3D = require(script.Parent:WaitForChild("Model3D"))
local Efekti = require(script.Parent:WaitForChild("Efekti"))

local B = Stil.BOJE

-- jela = jela iz `biom`; novcic = novčići koji se okreću; skin = id skina; slika = rezerva dok 3D modela nema
export type Slika = { jela: boolean?, novcic: boolean?, skin: string?, zlatniFenjer: boolean?, dole: number?, biom: string, nivo: number, boja: Color3, slika: string? }
export type Red = { tekst: string, retkost: string, sansa: string, slika: string }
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
export type Kartica = { id: string, ime: string, kratko: string, pozadina: string, slike: { Slika }, cena: string, radi: boolean, traka: boolean, puta: number? } -- puta = koliko komada svake jele sa slike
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
	sivo = Color3.fromRGB(120, 124, 134),
}
local CRNA = Color3.new()

local LEVO = { TextXAlignment = Enum.TextXAlignment.Left }
local LEVO_GORE = { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true }

local M = {}

-- tri novčića koji se okreću oko svoje ose (slika se sužava i širi)
local function novcici(m: { number }, roditelj: GuiObject, faza: number)
	local d = math.min(m[3] * 0.62, m[4] * 0.55)
	local cx, cy = m[1] + m[3] / 2, m[2] + m[4] / 2
	for i, x in { { -0.5, 0.28, 0.8 }, { 0.5, 0.3, 0.8 }, { 0, -0.16, 1.1 } } do
		local n = SlikeUI.novcic(roditelj, 2 + i)
		local w = d * x[3]
		n.AnchorPoint = Vector2.new(0.5, 0.5)
		n.Position = UDim2.fromOffset(cx + x[1] * d, cy + x[2] * d)
		n.Size = UDim2.fromOffset(w, w)
		Efekti.dodaj(n, function(t)
			n.Size = UDim2.fromOffset(w * math.max(0.12, math.abs(math.cos(t * 1.3 + faza + i * 0.9))), w)
		end)
	end
end

-- 3D model, a ako ga nema, stara slika
local function crtaj(s: Slika, m: { number }, roditelj: GuiObject, faza: number)
	if s.novcic then
		novcici(m, roditelj, faza)
		return
	end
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
	if s.zlatniFenjer or s.novcic then
		return "Zlato"
	elseif s.dole then
		return "Zar"
	end
	return s.biom
end

-- šarena pozornica: slika bioma u jarkoj boji, zraci, čestice, okvir čije boje kruže.
-- Pozadina je CanvasGroup jer samo on seče zakrenute slike (zraci, pahulje) na ivici kartice.
local function scena(slika: string, s: Slika, m: { number }, ugao: number, zraci: { { number } }, broj: number, duga: boolean, roditelj: Instance): Frame
	local w, h = m[3], m[4]
	local f = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(m[1] + w / 2, m[2] + h / 2),
		Size = UDim2.fromOffset(w, h),
	}, roditelj) :: Frame
	local r = UDim.new(0, ugao)
	Stil.uglovi(f, r)
	local g = Stil.napravi("CanvasGroup", { Name = "Pozadina", BackgroundColor3 = s.boja, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 0 }, f) :: CanvasGroup
	Stil.uglovi(g, r)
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

	-- m = mesto kartice u listi; cela kartica je dugme
	local function kartica(k: Kartica, m: { number }, red: number)
		local function klik()
			akcije.izaberi(k.id)
		end
		local w, h = m[3], m[4]
		local n = #k.slike
		local mw = if n > 3 then 142 elseif n > 1 then 190 else 256
		local zraci = {}
		for i = 1, n do
			table.insert(zraci, { w - 6 - (n - i + 0.5) * mw, h / 2, h * 1.7 })
		end
		local d = scena(k.pozadina, k.slike[1], m, 20, zraci, if k.traka then 20 else 13, k.traka, pocetna)
		d.Name = k.id
		-- providno dugme preko cele kartice, ispod dugmeta sa cenom
		local preko = Stil.napravi("TextButton", { Name = "Klik", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, d) :: TextButton
		preko.Activated:Connect(klik)
		preko.MouseEnter:Connect(function()
			Efekti.narasti(d, 1.015)
		end)
		preko.MouseLeave:Connect(function()
			Efekti.narasti(d, 1)
		end)
		for i, s in k.slike do
			crtaj(s, { w - 6 - (n - i + 1) * mw, 5, mw, h - 10 }, d, red * 0.37 + i * 0.21)
			if k.puta then
				local x = Stil.cist(`x{k.puta}`, { w - 6 - (n - i) * mw - 62, h - 52, 56, 42 }, 38, d)
				x.ZIndex = 6
				x.TextColor3 = BELA
			end
		end
		Efekti.iskrice(d, { w - 6 - n * mw, 5, n * mw, h - 10 }, n * 2 + 2, k.slike[1].boja:Lerp(BELA, 0.5))
		local W = if k.traka then (if n > 1 then 340 else 560) else 226
		local ime = Stil.cist(k.ime, { 20, 14, W, 46 }, if k.traka then 46 else 37, d, LEVO)
		ime.ZIndex = 6
		Stil.napravi("UIGradient", { Rotation = 90, Color = ColorSequence.new(BELA, k.slike[1].boja:Lerp(BELA, 0.35)) }, ime)
		ime.TextColor3 = BELA
		Stil.stani(ime)
		local kratko = Stil.cist(k.kratko, { 20, 62, if k.traka then W else 206, 62 }, 26, d, LEVO_GORE)
		kratko.ZIndex = 6
		kratko.TextColor3 = BELA
		if k.slike[1].jela and not k.traka then
			zvezdice(k.slike[1].nivo, 20, 132, 38, d)
		end
		local b = dugme(k.cena, { 20, h - 74, if k.traka then 220 else 184, 60 }, 34, d, if k.radi then klik else nil, DUGME.zeleno)
		b.Name = "Cena"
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
		local W, H, TRAKA, RAZMAK = 467, 274, 186, 12
		local y, kol = 6, 0
		for i, k in kartice do
			if i == #kartice and i > 1 and kol == 0 then
				k.traka = true -- poslednja bi ostala sama u redu: ide preko celog
			end
			if k.traka then
				kartica(k, { 6, y, W * 2 + RAZMAK, TRAKA }, i)
				y += TRAKA + RAZMAK
			else
				kartica(k, { 6 + kol * (W + RAZMAK), y, W, H }, i)
				if kol == 1 then
					y += H + RAZMAK
				end
				kol = 1 - kol
			end
		end
		pocetna.CanvasSize = UDim2.fromOffset(0, if kol == 1 then y + H + 6 else y - RAZMAK + 6)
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
		crtaj(p.slika, { 18, 92, L - 18, if p.slika.novcic then 310 else mh }, s, 0)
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
			local KOL, PW, PH, SLOVA = 3, 137, 130, 21
			if Stil.telefon() then -- mali ekran: 2 u redu, krupnija slova
				KOL, PW, PH, SLOVA = 2, 208, 144, 31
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
				Stil.slika("fx_sjaj", { PW / 2 - 52, -12, 104, 104 }, f, { ImageTransparency = 0.45, ZIndex = 2 })
				Stil.slika("Slika", { PW / 2 - 39, 3, 78, 78 }, f, { Image = r.slika, ScaleType = Enum.ScaleType.Fit, ZIndex = 3 })
				red(r.tekst, { 5, 79, PW - 10, SLOVA + 3 }, SLOVA, BELA, {}, f)
				red(r.sansa, { 5, 80 + SLOVA, PW - 10, PH - 82 - SLOVA }, SLOVA + 3, Color3.fromRGB(255, 232, 110), {}, f)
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
