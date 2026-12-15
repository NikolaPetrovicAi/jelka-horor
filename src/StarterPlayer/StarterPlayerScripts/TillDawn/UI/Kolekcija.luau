--!strict
--[[
	KOLEKCIJA  (ModuleScript u StarterPlayerScripts.TillDawn.UI)

	Dugme "Collection" ispod para otvara prozor sa svih 22 vrsta (KonfigJela.REDOSLED).
	Pronađena: ime, retkost, $/s, koliko puta doneta, koliko puta Bound.
	Nepronađena: "???" + trag gde i kad (biom, noću/danju). Vrste koje čekaju kasnije ažuriranje
	(lavirint) su zaključane sa "Coming in a future update".
	Podaci: Stanje.pregled().kolekcija (server). Prozor se zatvara dugmetom X ili ponovnim klikom.
]]

local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local Ekonomija = require(Osnova:WaitForChild("Ekonomija"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))

local Stil = require(script.Parent:WaitForChild("Stil"))
local Stanje = require(script.Parent:WaitForChild("Stanje"))

local B = Stil.BOJE

local M = {}

local prozor: Frame? = nil

local function trag(v: KonfigJela.Vrsta): string
	local gde: string
	if #v.biomi == 0 then
		gde = "Somewhere deep"
	elseif #v.biomi == 1 then
		gde = (Biomi.IMENA_EN :: any)[v.biomi[1]] or v.biomi[1]
	else
		gde = "Many woods"
	end
	local kad = if v.doba == "Noc" then " · at night" elseif v.doba == "Dan" then " · by day" else ""
	return gde .. kad
end

function M.otvoren(): boolean
	return prozor ~= nil and prozor.Visible
end

function M.zatvori()
	if prozor and prozor.Visible then
		prozor.Visible = false
		UIDogadjaji.OtvorenProzor:Fire(nil)
	end
end

-- levo = kolona gore levo (Hud.levo, već ima UIScale), dugme ide ispod para
function M.pokreni(gui: ScreenGui, levo: Frame?)
	local dugme = Stil.dugme({
		Name = "KolekcijaDugme",
		LayoutOrder = 2,
		Position = UDim2.fromOffset(12, 74),
		Size = UDim2.fromOffset(150, 36),
		Text = "Collection",
		TextSize = 18,
	}, levo or gui)
	if not levo then
		Stil.dodajSkalu(dugme)
	end

	-- prozor je zadat u procentima ekrana; slova i kartice se množe sa Stil.faktor() (skala ekrana * uvećanje)
	-- i preračunavaju kad se promeni veličina UI-ja (klizač "Text size") ili ekrana
	local function f(n: number): number
		return math.floor(n * Stil.faktor() + 0.5)
	end
	local veze: { () -> () } = {}
	local function vezi(fn: () -> ())
		table.insert(veze, fn)
		fn()
	end

	local p = Stil.ploca({
		Name = "Kolekcija",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.86, 0, 0.84, 0),
		BackgroundTransparency = 0.08,
		Visible = false,
		ZIndex = 10,
	}, gui)
	local ogranicenje = Stil.napravi("UISizeConstraint", {}, p) :: UISizeConstraint
	vezi(function()
		ogranicenje.MaxSize = Vector2.new(f(760), f(560))
	end)
	prozor = p

	local naslov = Stil.tekst({
		FontFace = Stil.FONT_NASLOV,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Collection",
		ZIndex = 11,
	}, p)
	vezi(function()
		naslov.Position = UDim2.fromOffset(16, f(6))
		naslov.Size = UDim2.new(1, -f(70), 0, f(32))
		naslov.TextSize = f(28)
	end)
	local zatvori = Stil.dugme({
		AnchorPoint = Vector2.new(1, 0),
		Text = "X",
		ZIndex = 11,
	}, p)
	vezi(function()
		zatvori.Position = UDim2.new(1, -10, 0, f(6))
		zatvori.Size = UDim2.fromOffset(f(38), f(38))
		zatvori.TextSize = f(20)
	end)

	local lista = Stil.napravi("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 11,
	}, p) :: ScrollingFrame
	local mreza = Stil.napravi("UIGridLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, lista) :: UIGridLayout
	vezi(function()
		lista.Position = UDim2.fromOffset(12, f(50))
		lista.Size = UDim2.new(1, -24, 1, -f(50) - 12)
		mreza.CellSize = UDim2.fromOffset(f(160), f(112))
		mreza.CellPadding = UDim2.fromOffset(f(8), f(8))
	end)

	type Kartica = { okvir: Frame, ime: TextLabel, retkost: TextLabel, info: TextLabel, broj: TextLabel, traka: Frame }
	local kartice: { [string]: Kartica } = {}

	for i, id in KonfigJela.REDOSLED do
		local v = KonfigJela.vrsta(id) :: KonfigJela.Vrsta
		local r = KonfigJela.RETKOSTI[v.retkost]
		local k = Stil.napravi("Frame", {
			Name = id,
			LayoutOrder = i,
			BackgroundColor3 = B.pozadina2,
			BackgroundTransparency = 0.1,
			ZIndex = 12,
		}, lista) :: Frame
		Stil.uglovi(k, UDim.new(0, 8))
		Stil.ivica(k, Stil.bojaRetkosti(r.boja), 1.5, 0.5)
		local traka = Stil.napravi("Frame", {
			Size = UDim2.new(1, 0, 0, 5),
			BackgroundColor3 = Stil.bojaRetkosti(r.boja),
			BorderSizePixel = 0,
			ZIndex = 13,
		}, k) :: Frame
		Stil.uglovi(traka, UDim.new(0, 3))
		local function red(y: number, h: number, vel: number, font: Font?): TextLabel
			local t = Stil.tekst({
				FontFace = font or Stil.FONT,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 13,
			}, k)
			vezi(function()
				t.Position = UDim2.fromOffset(f(8), f(y))
				t.Size = UDim2.new(1, -f(16), 0, f(h))
				t.TextSize = f(vel)
			end)
			return t
		end
		kartice[id] = {
			okvir = k,
			traka = traka,
			ime = red(10, 24, 20, Stil.FONT_NASLOV),
			retkost = red(34, 18, 15),
			info = red(54, 34, 14),
			broj = red(88, 18, 14, Stil.FONT_JAK),
		}
	end

	local function osvezi()
		local pr = Stanje.pregled()
		local kol = if pr then pr.kolekcija else {}
		local nadjeno, ukupno = 0, 0
		for id, k in kartice do
			local v = KonfigJela.vrsta(id) :: KonfigJela.Vrsta
			local r = KonfigJela.RETKOSTI[v.retkost]
			local unos = kol[id]
			local aktivna = KonfigJela.jeAktivna(id)
			if aktivna then
				ukupno += 1
			end
			k.retkost.Text = r.ime
			k.retkost.TextColor3 = Stil.bojaRetkostiTekst(r.boja)
			if unos and unos.broj > 0 then
				nadjeno += if aktivna then 1 else 0
				k.okvir.BackgroundTransparency = 0.1
				k.ime.Text = v.ime
				k.ime.TextColor3 = B.tekst
				k.info.Text = Ekonomija.formatPara(v.zarada) .. "/s · " .. v.opis
				k.info.TextColor3 = B.tekstSlab
				k.broj.Text = "Brought " .. tostring(unos.broj) .. (if unos.bound > 0 then "  ·  Bound " .. tostring(unos.bound) else "")
				k.broj.TextColor3 = if unos.bound > 0 then B.pare else B.tekst
			elseif not aktivna then
				k.okvir.BackgroundTransparency = 0.5
				k.ime.Text = "???"
				k.ime.TextColor3 = B.tekstSlab
				k.info.Text = "Coming in a future update"
				k.info.TextColor3 = B.tekstSlab
				k.broj.Text = ""
			else
				k.okvir.BackgroundTransparency = 0.3
				k.ime.Text = "???"
				k.ime.TextColor3 = B.tekstSlab
				k.info.Text = trag(v)
				k.info.TextColor3 = B.tekstSlab
				k.broj.Text = "Not found yet"
				k.broj.TextColor3 = B.tekstSlab
			end
		end
		naslov.Text = "Collection  " .. tostring(nadjeno) .. " / " .. tostring(ukupno)
	end

	dugme.Activated:Connect(function()
		if p.Visible then
			M.zatvori()
		else
			osvezi()
			p.Visible = true
			UIDogadjaji.OtvorenProzor:Fire("Kolekcija")
		end
	end)
	zatvori.Activated:Connect(M.zatvori)
	Stil.Promenjeno:Connect(function()
		for _, fn in veze do
			fn()
		end
	end)
	Stanje.Promenjen:Connect(function()
		if p.Visible then
			osvezi()
		end
	end)
	osvezi()
end

return M
