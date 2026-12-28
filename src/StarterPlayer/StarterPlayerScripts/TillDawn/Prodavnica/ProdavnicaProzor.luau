--!strict
--[[
	PRODAVNICA PROZOR  (ModuleScript "ProdavnicaProzor" u StarterPlayerScripts.TillDawn.Prodavnica) — klijent, samo izgled

	Levo spisak, desno papir: slika, opis, izbor bioma, šanse za svaku nagradu i dugmad sa cenom.
	Šta piše i šta dugmad rade odlučuje Prodavnica.client.luau.

	  local r = ProdavnicaProzor.napravi(gui, { izaberi, biom, vrsta, kupi, zatvori })
	  r.vidljiv() ; r.pokazi(da) ; r.napuni(podaci)
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE

export type Slika = { jela: string?, biom: string, nivo: number, boja: Color3, slika: string? } -- jela = vrsta jele, inače gotova slika
export type Red = { tekst: string, retkost: string, sansa: string }
export type Dugme = { kljuc: string, tekst: string, radi: boolean }
export type Podaci = {
	stavke: { { id: string, ime: string, slika: Slika } },
	izabrana: string,
	ime: string,
	opis: string,
	slika: Slika,
	biomi: { { id: string, slika: string } }, -- {} = nema izbora
	biom: string,
	biomTekst: string,
	vrste: { { id: string, ime: string } }, -- jezičci iznad šansi, samo kad ih je više
	vrsta: string,
	sanse: { Red },
	napomene: { string },
	dugmad: { Dugme },
}
export type Akcije = {
	izaberi: (id: string) -> (),
	biom: (id: string) -> (),
	vrsta: (id: string) -> (),
	kupi: (kljuc: string) -> (),
	zatvori: () -> (),
}

local SIRINA, VISINA = 1140, 690 -- kao RanacProzor

local BOJA_NA_PAPIRU = { -- iste kao u RanacProzor
	Common = Color3.fromRGB(92, 102, 112),
	Uncommon = Color3.fromRGB(47, 122, 60),
	Rare = Color3.fromRGB(42, 90, 168),
	Epic = Color3.fromRGB(109, 59, 176),
	Legendary = Color3.fromRGB(160, 92, 8),
	Mythic = Color3.fromRGB(165, 30, 34),
	Secret = Color3.fromRGB(30, 28, 38),
} :: { [string]: Color3 }

local M = {}

local function crtaj(s: Slika, m: { number }, roditelj: Instance)
	local f = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		ZIndex = 2,
	}, roditelj) :: Frame
	if s.jela then
		SlikeUI.jela(f, s.biom, s.jela, s.nivo, s.boja)
	elseif s.slika then
		Stil.slika("", { 0, 0, m[3], m[4] }, f, { Image = s.slika, ScaleType = Enum.ScaleType.Fit })
	end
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

	local levo = Stil.napravi("Frame", {
		Name = "Stavke",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(98, 134),
		Size = UDim2.fromOffset(312, 486),
	}, prozor) :: Frame
	local papir = Stil.plocaSlika("pl_papir", 490, {
		Name = "Papir",
		Position = UDim2.fromOffset(420, 128),
		Size = UDim2.fromOffset(624, 492),
	}, prozor)
	papir.SliceScale = 0.6

	local function red(tekst: string, m: { number }, velicina: number, boja: Color3?, osobine: { [string]: any }?): TextLabel
		local o: { [string]: any } = { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = boja or B.mastilo }
		for k, v in osobine or {} do
			o[k] = v
		end
		return Stil.debelo(Stil.slovo(tekst, m, velicina, papir, o, false), 0.5)
	end
	local USRED = { TextXAlignment = Enum.TextXAlignment.Center }
	local VISE_REDOVA = { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }

	local function napuni(p: Podaci)
		levo:ClearAllChildren()
		for _, o in papir:GetChildren() do
			o:Destroy()
		end
		for i, x in p.stavke do
			local d = Stil.dugmePloca(if x.id == p.izabrana then "pl_zlatna" else "pl_koza", 64, {
				Name = x.id,
				Position = UDim2.fromOffset(0, (i - 1) * 69),
				Size = UDim2.fromOffset(312, 64),
			}, x.ime, 30, levo, function()
				akcije.izaberi(x.id)
			end)
			local t = Stil.natpisDugmeta(d)
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.Position = UDim2.fromOffset(78, 0)
			crtaj(x.slika, { 14, 5, 56, 52 }, d)
		end

		local imaSanse = #p.sanse > 0
		-- leva kolona papira (bez šansi: preko celog papira)
		local W = if imaSanse then 262 else 568
		red(p.ime, { 28, 20, W, 42 }, 38, nil, if imaSanse then nil else USRED)
		crtaj(p.slika, { 28 + W / 2 - 75, 66, 150, 140 }, papir)
		red(p.opis, { 28, 212, W, 104 }, if imaSanse then 24 else 30, B.crvenilo, VISE_REDOVA)
		if #p.biomi > 0 then
			red(p.biomTekst, { 28, 318, W, 26 }, 23, nil, { TextTruncate = Enum.TextTruncate.AtEnd })
			for i, b in p.biomi do
				local da = b.id == p.biom
				local d = Stil.napravi("ImageButton", {
					Name = b.id,
					AutoButtonColor = true,
					BackgroundColor3 = B.mastilo,
					Position = UDim2.fromOffset(28 + (i - 1) * 66, 348),
					Size = UDim2.fromOffset(62, 50),
					Image = b.slika,
					ScaleType = Enum.ScaleType.Crop,
					ImageColor3 = if da then Color3.new(1, 1, 1) else Color3.fromRGB(140, 140, 140),
				}, papir) :: ImageButton
				Stil.uglovi(d, UDim.new(0, 6))
				Stil.ivica(d, if da then B.crvenilo else B.mastilo, if da then 4 else 1, 0)
				d.Activated:Connect(function()
					akcije.biom(b.id)
				end)
			end
		end

		-- desna kolona: šanse
		if imaSanse then
			local X, DW = 310, 288
			red("Chances", { X, 20, DW, 34 }, 30)
			local y = 58
			if #p.vrste > 1 then
				local w = DW / #p.vrste
				for i, v in p.vrste do
					Stil.dugmePloca(if v.id == p.vrsta then "pl_zlatna" else "pl_koza", 36, {
						Position = UDim2.fromOffset(X + (i - 1) * w, y),
						Size = UDim2.fromOffset(w - 4, 36),
					}, v.ime, 19, papir, function()
						akcije.vrsta(v.id)
					end)
				end
				y += 42
			end
			local NAP = 20
			local ukupno = 0
			for _, t in p.napomene do
				ukupno += NAP * (if #t > 38 then 2 else 1)
			end
			local visina = math.min(38, math.floor((406 - y - ukupno) / #p.sanse))
			for _, r in p.sanse do
				local boja = BOJA_NA_PAPIRU[r.retkost] or B.mastilo
				local v = math.min(23, visina - 2)
				red(r.tekst, { X, y, 208, visina }, v, boja, { TextTruncate = Enum.TextTruncate.AtEnd })
				red(r.sansa, { X + 208, y, DW - 208, visina }, v, boja, { TextXAlignment = Enum.TextXAlignment.Right })
				y += visina
			end
			for _, t in p.napomene do
				local h = NAP * (if #t > 38 then 2 else 1)
				red(t, { X, y, DW, h }, 17, nil, VISE_REDOVA)
				y += h
			end
		end

		local n = #p.dugmad
		local w = if n > 1 then 270 else 330
		local x0 = 312 - (n * w + (n - 1) * 12) / 2
		for i, d in p.dugmad do
			local b = Stil.dugmeSlika(if d.radi then "d_zeleno" else "d_drvo", { x0 + (i - 1) * (w + 12), 410, w, 68 }, d.tekst, 29, papir, if d.radi
				then function()
					akcije.kupi(d.kljuc)
				end
				else nil)
			b.Name = d.kljuc
			if not d.radi then
				Stil.natpisDugmeta(b).TextColor3 = B.tekstSlab
			end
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
	}
end

return M
