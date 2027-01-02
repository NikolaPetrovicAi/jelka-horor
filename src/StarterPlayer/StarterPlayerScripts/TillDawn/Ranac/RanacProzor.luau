--!strict
--[[
	RANAC PROZOR  (ModuleScript "RanacProzor" u StarterPlayerScripts.TillDawn.Ranac) — klijent, samo izgled

	Prozor "Backpack": levo polja sa jelama (pozadina bioma, sjaj nivoa, jela; slike iz SlikeJela), desno papir sa izabranom
	jelom, šansama i dugmadima Open / Merge / Open 3. Raspored je sa skice ekrana, ram i dugmad su isti kao Grove i Cabin.
	Šta je u rancu i šta dugmad rade odlučuje Otvaranje.client.luau (on ga pravi i puni).

	  local r = RanacProzor.napravi(gui, { izaberi, otvori, otvoriVise, spoji, zatvori })
	  r.vidljiv() ; r.pokazi(da) ; r.napuni(podaci)
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local SlikeJela = require(TD:WaitForChild("Ranac"):WaitForChild("SlikeJela"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local UIFormat = require(TD:WaitForChild("UI"):WaitForChild("UIFormat"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Znak = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ZnakStrane"))

local B = Stil.BOJE

export type Polje = { kljuc: string, biom: string, imeBioma: string, nivo: number, sreca: boolean, broj: number }
export type Red = { tekst: string, retkost: string, sansa: string }
export type Jak = { ime: string, kratko: string, slika: string, strana: string }
export type Podaci = {
	polja: { Polje },
	izabrana: string?,
	broj: number, -- jela ukupno
	najvise: number, -- koliko staje u ranac
	sanse: { Red },
	pity: { string },
	jaki: { Jak }, -- najjači powerupi izabrane jele
	lestvica: { string }, -- šansa za njih po broju zvezdica ("2.3%", "9%"...)
	vise: number, -- koliko jela otvara drugo dugme; ispod 2 dugmeta nema
	spajanje: boolean, -- izabrana jela ima par
}
export type Akcije = {
	izaberi: (kljuc: string) -> (),
	otvori: () -> (),
	otvoriVise: () -> (),
	spoji: () -> (),
	zatvori: () -> (),
}
export type Prozor = {
	vidljiv: () -> boolean,
	pokazi: (da: boolean) -> (),
	napuni: (p: Podaci) -> (),
}

local SIRINA, VISINA = 1140, 690 -- pikseli skice, kao PlacProzori
-- 3 kolone, da papir sa opisom bude širok i slova krupna (Nikola 27.12.)
local POLJE, RAZMAK, KOLONA = 150, 5, 3
local NAJMANJE_POLJA = 9 -- prazna polja do 3 reda, da se vidi da je ranac

-- Boje retkosti za tekst na papiru (iste kao u PlacProzori).
local BOJA_NA_PAPIRU = {
	Common = Color3.fromRGB(92, 102, 112),
	Uncommon = Color3.fromRGB(47, 122, 60),
	Rare = Color3.fromRGB(42, 90, 168),
	Epic = Color3.fromRGB(109, 59, 176),
	Legendary = Color3.fromRGB(160, 92, 8),
	Mythic = Color3.fromRGB(165, 30, 34),
	Secret = Color3.fromRGB(30, 28, 38),
} :: { [string]: Color3 }
local LEVO = { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = B.mastilo }

-- Stil.stani se ovde ne koristi: njegova granica se ne smanjuje sa prozorom, pa je tekst na telefonu prevelik.

local M = {}

-- ram je slika 606x318, pa se rasteže samo sredina ivica, a uglovi ostaju isti
function M.ram(roditelj: GuiObject, zlatni: boolean): ImageLabel
	return Stil.napravi("ImageLabel", {
		Name = "Ram",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Image = SlikeUI.id(if zlatni then "gl_ram_zlato" else "gl_ram"),
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(60, 60, 546, 258),
		SliceScale = 1 / 3,
		ZIndex = 4,
	}, roditelj)
end

-- Pozadina, sjaj nivoa i jela u ramu; popuni celog roditelja. Koristi i NagradePrikaz (kraj runde).
function M.slikaJele(roditelj: GuiObject, biom: string, nivo: number, zlatni: boolean): ImageLabel
	local function sloj(slika: string, red: number)
		if slika ~= "" then
			Stil.napravi("ImageLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(8, 8), -- ram ima providnu ivicu, slika ne sme da viri ispod njega
				Size = UDim2.new(1, -16, 1, -16),
				Image = slika,
				ZIndex = red,
			}, roditelj)
		end
	end
	sloj(SlikeJela.pozadina(biom), 1)
	sloj(SlikeJela.sjaj(nivo), 2)
	sloj(SlikeJela.jela(biom), 3)
	local tama = Stil.napravi("Frame", { -- da se nivo čita i preko svetle jele
		Name = "Tama",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -16, 0.34, 0),
		BackgroundColor3 = Color3.fromRGB(8, 7, 10),
		BorderSizePixel = 0,
		ZIndex = 3,
	}, roditelj)
	Stil.napravi("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.15) }, tama)
	return M.ram(roditelj, zlatni)
end

function M.napravi(gui: ScreenGui, akcije: Akcije): Prozor
	local senka = Stil.napravi("Frame", { -- na telefonu hvata i promašen dodir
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
	SlikeJela.pripremi()
	Stil.slika("grove", { 20, 10, 1100, 670 }, prozor)
	local naslov = Stil.slovo("Backpack", { 320, 60, 500, 52 }, 44, prozor)
	local pecat = Stil.dugmeSlika("pecat", { 1032, 52, 84, 84 }, "", 1, prozor, akcije.zatvori)
	pecat.ZIndex = 20
	pecat.Modal = true -- u prvom licu oslobodi miš dok je prozor otvoren

	local lista = Stil.napravi("ScrollingFrame", {
		Name = "Jele",
		Position = UDim2.fromOffset(104, 138),
		Size = UDim2.fromOffset(KOLONA * (POLJE + RAZMAK) + 10, 464),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = B.zlato,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, prozor) :: ScrollingFrame
	Stil.napravi("UIGridLayout", {
		CellSize = UDim2.fromOffset(POLJE, POLJE),
		CellPadding = UDim2.fromOffset(RAZMAK, RAZMAK),
		FillDirectionMaxCells = KOLONA,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, lista)

	local desno = Stil.napravi("Frame", {
		Name = "Izabrana",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(590, 128),
		Size = UDim2.fromOffset(456, 496),
	}, prozor) :: Frame

	local function polje(i: number, x: Polje, izabrano: boolean)
		local d = Stil.napravi("ImageButton", {
			Name = "Jela",
			LayoutOrder = i,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
		}, lista) :: ImageButton
		local ram = M.slikaJele(d, x.biom, x.nivo, izabrano)
		local mirna = Color3.fromRGB(215, 215, 215)
		ram.ImageColor3 = mirna
		Stil.slovo(UIFormat.zvezdice(x.nivo), { 0, POLJE - 43, POLJE - 14, 32 }, 29, d, { ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = B.zlato })
		if x.broj > 1 then
			Stil.slovo("x" .. x.broj, { 14, 10, 60, 32 }, 31, d, { ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = B.zlato })
		end
		if x.sreca then
			Stil.slovo("Lucky", { 14, POLJE - 66, 60, 28 }, 23, d, { ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = B.keep })
		end
		d.MouseEnter:Connect(function()
			ram.ImageColor3 = Color3.new(1, 1, 1)
		end)
		d.MouseLeave:Connect(function()
			ram.ImageColor3 = mirna
		end)
		d.Activated:Connect(function()
			akcije.izaberi(x.kljuc)
		end)
	end

	local sveSanse = false -- papir pokazuje sve šanse umesto najjačih powerupa
	local zadnji: Podaci? = nil
	local napuni: (Podaci) -> ()

	local function papir(x: Polje, p: Podaci)
		Stil.slika("papir", { -10, -4, 476, 504 }, desno)
		local s = Stil.napravi("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(26, 22),
			Size = UDim2.fromOffset(140, 140),
		}, desno) :: Frame
		M.slikaJele(s, x.biom, x.nivo, true)
		local function red(tekst: string, m: { number }, velicina: number, boja: Color3, desno_: boolean?): TextLabel
			return Stil.debelo(Stil.slovo(tekst, m, velicina, desno, {
				TextXAlignment = if desno_ then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				TextColor3 = boja,
			}, false))
		end
		red(KO.IME_JELE[x.biom] or x.biom, { 178, 26, 256, 42 }, 36, B.mastilo)
		red(UIFormat.zvezdice(x.nivo) .. (if x.sreca then ", lucky" else ""), { 178, 68, 256, 34 }, 32, B.crvenilo)
		local mesto = red(x.imeBioma, { 178, 102, 252, 62 }, 28, B.mastilo)
		mesto.TextWrapped = true
		mesto.TextYAlignment = Enum.TextYAlignment.Top

		-- red po retkosti, najviše 7: redovi su visoki koliko ima mesta iznad dugmadi (416)
		local y = 168
		red(if sveSanse then "All chances" else "Best inside", { 30, y, 270, 32 }, 30, B.mastilo)
		Stil.dugmeSlika("d_drvo", { 296, y - 6, 134, 42 }, if sveSanse then "Back" else "All chances", 22, desno, function()
			sveSanse = not sveSanse
			if zadnji then
				napuni(zadnji)
			end
		end)
		y += 37
		if not sveSanse then
			-- zašto se spaja: najjači powerupi ove jele i koliko šansa raste sa svakom zvezdicom (Nikola 1.1.2027)
			for i, j in p.jaki do
				local lx = 28 + (i - 1) * 196
				Znak.plocica(j.strana, lx + 4, y, 23, desno)
				Stil.napravi("ImageLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(lx, y + 26),
					Size = UDim2.fromOffset(52, 60),
					ScaleType = Enum.ScaleType.Fit,
					Image = j.slika,
				}, desno)
				red(j.ime, { lx + 55, y + 24, 142, 28 }, if #j.ime > 11 then 20 else 25, B.crvenilo) -- "Murder of Crows" staje u red
				local opis = red(j.kratko, { lx + 55, y + 49, 142, 44 }, 22, B.mastilo)
				opis.TextWrapped = true
				opis.TextYAlignment = Enum.TextYAlignment.Top
			end
			y += 94
			red("More stars, better chance", { 30, y, 396, 28 }, 26, B.mastilo)
			y += 29
			for n, sansa in p.lestvica do
				local ova = n == x.nivo
				local c = Stil.napravi("Frame", {
					Name = "Zvezdice" .. n,
					Position = UDim2.fromOffset(28 + (n - 1) * 101, y),
					Size = UDim2.fromOffset(97, 60),
					BackgroundColor3 = if ova then Color3.fromRGB(122, 74, 20) else Color3.fromRGB(70, 48, 30),
					BackgroundTransparency = if ova then 0 else 0.82,
					BorderSizePixel = 0,
				}, desno) :: Frame
				Stil.uglovi(c, UDim.new(0, 12))
				Stil.debelo(Stil.slovo(UIFormat.zvezdice(n), { 0, 3, 97, 22 }, 22, c, { TextColor3 = if ova then B.zlato else B.mastilo }, false))
				Stil.debelo(Stil.slovo(sansa, { 0, 24, 97, 34 }, 32, c, { TextColor3 = if ova then B.slonovaca else B.mastilo }, false))
			end
			y += 62
			if p.pity[1] then
				red(p.pity[1], { 30, y, 396, 28 }, 24, B.mastilo)
			end
		end
		local PITY = if #p.sanse <= 4 then 30 else 24
		local visina = math.min(44, math.floor((416 - y - PITY * #p.pity) / math.max(1, #p.sanse)))
		local velicina = math.min(34, visina)
		for _, r in if sveSanse then p.sanse else {} do
			local boja = BOJA_NA_PAPIRU[r.retkost] or B.mastilo
			red(r.tekst, { 30, y, 290, visina }, velicina, boja)
			red(r.sansa, { 320, y, 106, visina }, velicina, boja, true)
			y += visina
		end
		for _, t in if sveSanse then p.pity else {} do
			red(t, { 30, y, 396, PITY }, PITY - 2, B.mastilo)
			y += PITY
		end

		-- dugmad u jednom redu, u sredini papira
		local dugmad: { { any } } = { { "d_zeleno", "Open", akcije.otvori } }
		if p.spajanje then
			table.insert(dugmad, { "d_drvo", "Merge", akcije.spoji })
		end
		if p.vise >= 2 then
			table.insert(dugmad, { "d_jantar", ("Open %d newest"):format(p.vise), akcije.otvoriVise })
		end
		local sirine = if #dugmad == 3 then { 122, 122, 176 } else { 200, 200 }
		local ukupno = 0
		for i in dugmad do
			ukupno += sirine[i] + 2
		end
		local lx = 228 - ukupno / 2
		for i, d in dugmad do
			Stil.dugmeSlika(d[1], { lx, 418, sirine[i], 62 }, d[2], if #d[2] <= 6 then 32 else 25, desno, d[3])
			lx += sirine[i] + 2
		end
	end

	napuni = function(p: Podaci)
		zadnji = p
		naslov.Text = ("Backpack  %d/%d"):format(p.broj, p.najvise)
		for _, d in lista:GetChildren() do
			if d:IsA("GuiObject") then
				d:Destroy()
			end
		end
		desno:ClearAllChildren()
		local prva: Polje? = nil
		for i, x in p.polja do
			local da = x.kljuc == p.izabrana
			if da then
				prva = x
			end
			polje(i, x, da)
		end
		for i = #p.polja + 1, math.max(NAJMANJE_POLJA, math.ceil(#p.polja / KOLONA) * KOLONA) do
			Stil.slika("nisa", { 0, 0, POLJE, POLJE }, lista, { Name = "Prazno", LayoutOrder = i, ImageTransparency = 0.45 })
		end
		local redova = math.max(NAJMANJE_POLJA / KOLONA, math.ceil(#p.polja / KOLONA))
		lista.CanvasSize = UDim2.fromOffset(0, redova * (POLJE + RAZMAK))
		if prva then
			papir(prva, p)
		else
			Stil.slika("panj", { 118, 120, 220, 168 }, desno)
			Stil.slovo("No trees yet", { 0, 296, 456, 46 }, 42, desno)
			Stil.slovo("Bring some back from the woods.", { 28, 344, 400, 64 }, 30, desno, { TextColor3 = B.zlato, TextWrapped = true })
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
				lista.CanvasPosition = Vector2.zero
			end
		end,
		napuni = napuni,
	}
end

return M
