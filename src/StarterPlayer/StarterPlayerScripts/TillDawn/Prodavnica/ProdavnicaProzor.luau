--!strict
--[[
	PRODAVNICA PROZOR  (ModuleScript "ProdavnicaProzor" u StarterPlayerScripts.TillDawn.Prodavnica) — klijent, samo izgled

	Izgled po Nikolinom predlogu od 1.1.2027:
	Početna strana: kartice 2 u redu (Starter Pack preko celog reda), lista se pomera. Svaka kartica je scena za sebe:
	slika bioma, velika 3D jela ili skin koji se njiše i svetli (Model3D), stakleno dugme sa belim okvirom.
	Strana jedne stavke: ista scena preko celog prozora, desno staklena tabla sa šansama, dole staklena dugmad sa cenom.
	Šta piše i šta dugmad rade odlučuje Prodavnica.client.luau.

	  local r = ProdavnicaProzor.napravi(gui, { izaberi, nazad, biom, kupi, zatvori })
	  r.vidljiv() ; r.pokazi(da) ; r.napuni(podaci) ; r.napuniPocetnu(kartice)
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local Model3D = require(script.Parent:WaitForChild("Model3D"))

local B = Stil.BOJE

-- jela = jela iz `biom`; skin = id skina; slika = rezerva dok 3D modela nema
export type Slika = { jela: boolean?, skin: string?, zlatniFenjer: boolean?, dole: number?, biom: string, nivo: number, boja: Color3, slika: string? }
export type Red = { tekst: string, retkost: string, sansa: string }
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
export type Kartica = { id: string, ime: string, kratko: string, pozadina: string, slike: { Slika }, cena: string, radi: boolean, traka: boolean }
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
local BOJA_RETKOSTI = { -- svetle, za tamno staklo
	Common = Color3.fromRGB(214, 220, 226),
	Uncommon = Color3.fromRGB(128, 226, 142),
	Rare = Color3.fromRGB(118, 182, 255),
	Epic = Color3.fromRGB(204, 150, 255),
	Legendary = Color3.fromRGB(255, 196, 84),
	Mythic = Color3.fromRGB(255, 112, 112),
	Secret = Color3.fromRGB(255, 255, 255),
} :: { [string]: Color3 }

local LEVO = { TextXAlignment = Enum.TextXAlignment.Left }
local LEVO_GORE = { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true }

local M = {}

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

-- slika bioma sa zaobljenim uglovima: tamnija levo (tekst) i dole, ivica u boji jele
local function scena(slika: string, boja: Color3, m: { number }, ugao: number, roditelj: Instance): ImageLabel
	local f = Stil.napravi("ImageLabel", {
		BackgroundColor3 = TAMNO,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		Image = slika,
		ImageColor3 = Color3.fromRGB(235, 235, 240),
		ScaleType = Enum.ScaleType.Crop,
		ClipsDescendants = true,
	}, roditelj) :: ImageLabel
	Stil.uglovi(f, UDim.new(0, ugao))
	for _, r in { { 0, 0.3, 1 }, { 90, 1, 0.6 } } do
		local s = Stil.napravi("Frame", { BackgroundColor3 = TAMNO, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, f) :: Frame
		Stil.uglovi(s, UDim.new(0, ugao))
		preliv(s, r[1], r[2], r[3])
	end
	Stil.ivica(f, boja:Lerp(BELA, 0.15), 3, 0.1)
	return f
end

-- stakleno dugme: providno, svetliji gornji rub, beli okvir. fn = nil: ne može da se klikne
local function staklo(tekst: string, m: { number }, velicina: number, roditelj: Instance, fn: (() -> ())?, izabrano: boolean?): ImageButton
	local mirno = if izabrano then 0.5 elseif fn then 0.76 else 0.88
	local d = Stil.napravi("ImageButton", {
		AutoButtonColor = false,
		BackgroundColor3 = BELA,
		BackgroundTransparency = mirno,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		ZIndex = 6,
	}, roditelj) :: ImageButton
	local r = UDim.new(0, math.min(14, math.floor(m[4] / 3.5)))
	Stil.uglovi(d, r)
	local okvir = Stil.ivica(d, BELA, if fn then 2.5 else 1.5, if fn then 0 else 0.45)
	local odsjaj = Stil.napravi("Frame", {
		BackgroundColor3 = BELA,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 3),
		Size = UDim2.new(1, -8, 0.46, 0),
	}, d) :: Frame
	Stil.uglovi(odsjaj, r)
	preliv(odsjaj, 90, 0.55, 0.96)
	local t = Stil.stani(Stil.cist(tekst, { 10, 2, m[3] - 20, m[4] - 4 }, velicina, d, { Name = "Natpis", ZIndex = 2 }))
	t.TextColor3 = if fn then BELA else B.tekstSlab
	if fn then
		d.MouseEnter:Connect(function()
			d.BackgroundTransparency = mirno - 0.18
			okvir.Thickness = 3.5
		end)
		d.MouseLeave:Connect(function()
			d.BackgroundTransparency = mirno
			okvir.Thickness = 2.5
		end)
		d.Activated:Connect(fn)
	end
	return d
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
	Stil.slika("grove", { 20, 10, 1100, 670 }, prozor)
	Stil.slovo("Shop", { 320, 60, 500, 52 }, 44, prozor)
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
		local d = scena(k.pozadina, k.slike[1].boja, m, 16, pocetna)
		d.Name = k.id
		-- providno dugme preko cele kartice, ispod staklenog dugmeta
		local preko = Stil.napravi("TextButton", { Name = "Klik", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, d) :: TextButton
		preko.Activated:Connect(klik)
		local n = #k.slike
		local mw = if n > 1 then 190 else 256
		for i, s in k.slike do
			crtaj(s, { w - 6 - (n - i + 1) * mw, 5, mw, h - 10 }, d, red * 0.37 + i * 0.21)
		end
		local W = if k.traka then 330 else 220
		local ime = Stil.cist(k.ime, { 20, 16, W, 42 }, if k.traka then 42 else 34, d, LEVO)
		ime.ZIndex = 6
		Stil.stani(ime)
		local kratko = Stil.cist(k.kratko, { 20, 62, if k.traka then W else 200, 96 }, 27, d, LEVO_GORE)
		kratko.ZIndex = 6
		local b = staklo(k.cena, { 20, h - 70, if k.traka then 220 else 176, 54 }, 30, d, if k.radi then klik else nil)
		b.Name = "Cena"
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

		local s = scena(p.pozadina, p.slika.boja, { 0, 0, 946, 486 }, 18, strana)
		local imaSanse = #p.sanse > 0
		local L = if imaSanse then 456 else 910 -- leva polovina: ime, opis, model, biomi
		crtaj(p.slika, { 18, 92, L - 18, if #p.biomi > 0 then 306 else 380 }, s, 0)
		staklo("Back", { 16, 14, 104, 44 }, 25, s, akcije.nazad).Name = "Nazad"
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
					ImageColor3 = if da then BELA else Color3.fromRGB(150, 150, 150),
					ZIndex = 6,
				}, s) :: ImageButton
				Stil.uglovi(d, UDim.new(0, 10))
				Stil.ivica(d, BELA, if da then 4 else 1.5, if da then 0 else 0.45)
				d.Activated:Connect(function()
					akcije.biom(b.id)
				end)
			end
		end

		-- desno: staklena tabla sa šansama
		local X, DW = 478, 452
		if imaSanse then
			local tabla = Stil.napravi("Frame", {
				Name = "Sanse",
				BackgroundColor3 = TAMNO,
				BackgroundTransparency = 0.32,
				Position = UDim2.fromOffset(X, 16),
				Size = UDim2.fromOffset(DW, 384),
				ZIndex = 6,
			}, s) :: Frame
			Stil.uglovi(tabla, UDim.new(0, 16))
			Stil.ivica(tabla, BELA, 2, 0.1)
			local function red(tekst: string, m: { number }, velicina: number, boja: Color3, osobine: { [string]: any }, gde: Instance?)
				local t = Stil.stani(Stil.slovo(tekst, m, velicina, gde or tabla, osobine))
				t.TextColor3 = boja
				t.ZIndex = 2
			end
			red("Chances", { 20, 8, 200, 36 }, 32, BELA, LEVO)
			local y = 48
			local NAP = 21
			local dno = 384 - 10 - NAP * #p.napomene
			-- jela ima 13 nagrada: redovi ostaju čitljivi, lista se pomera
			local visina = math.max(30, math.min(52, math.floor((dno - 4 - y) / #p.sanse)))
			local lista = Stil.napravi("ScrollingFrame", {
				Name = "Lista",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(0, y),
				Size = UDim2.fromOffset(DW - 6, dno - 4 - y),
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = B.slonovaca,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				CanvasSize = UDim2.fromOffset(0, visina * #p.sanse),
				ZIndex = 2,
			}, tabla) :: ScrollingFrame
			y = 0
			for i, r in p.sanse do
				local boja = BOJA_RETKOSTI[r.retkost] or BELA
				if i % 2 == 1 then
					local traka = Stil.napravi("Frame", {
						BackgroundColor3 = BELA,
						BackgroundTransparency = 0.91,
						BorderSizePixel = 0,
						Position = UDim2.fromOffset(12, y),
						Size = UDim2.fromOffset(DW - 32, visina),
					}, lista)
					Stil.uglovi(traka, UDim.new(0, 6))
				end
				local v = math.min(30, visina - 1)
				red(r.tekst, { 22, y, 300, visina }, v, boja, LEVO, lista)
				red(r.sansa, { DW - 130, y, 100, visina }, v, boja, { TextXAlignment = Enum.TextXAlignment.Right }, lista)
				y += visina
			end
			for i, t in p.napomene do
				red(t, { 20, dno + (i - 1) * NAP, DW - 40, NAP }, 18, B.slonovaca, LEVO)
			end
		end

		local n = #p.dugmad
		local w = (DW - (n - 1) * 12) / math.max(1, n)
		for i, d in p.dugmad do
			local b = staklo(d.tekst, { X + (i - 1) * (w + 12), 412, w, 58 }, 31, s, if d.radi
				then function()
					akcije.kupi(d.kljuc)
				end
				else nil)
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
		end,
		napuni = napuni,
		napuniPocetnu = napuniPocetnu,
	}
end

return M
