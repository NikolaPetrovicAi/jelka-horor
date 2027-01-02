--!strict
--[[
	OKVIR FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — ukras gornjih uglova ekrana kad se vidi za koga je nagrada

	Nikola 2.1.2027: "mraz i crne suze", ali blago, malo mesta na ekranu, animirano. Samo dva gornja ugla; sredina je prazna.
	  Hider:    mraz raste iz ugla, grana sa ledenicama i kuglicama spusti se i njiše, iskre trepere, par pahulja.
	  Listener: crne suze polako cure, kap se otkine i izbledi, slab crven sjaj diše iza njih.
	Mere su u pikselima Stil-a (kraća strana ekrana ~500). Sve zavisi samo od t, ništa se ne pravi u toku animacije.

	  O.nov(strana, roditelj) -> Okvir      strana: "Tragac" | "Cuvar"
	  okvir:nacrtaj(t, v)                   t = s od otkrivanja, v = 0..1 koliko se vidi
]]

local RS = game:GetService("ReplicatedStorage")
local T = require(RS:WaitForChild("TillDawn"):WaitForChild("OtvaranjeFX"):WaitForChild("TokFX"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local O = {}
O.__index = O

O.SIRINA = 210
O.VISINA = 150
local VELICINA = 1.35 -- Nikola 2.1.2027: malo više mesta nego u prvoj verziji
local POCETAK = 0.25 -- s posle otkrivanja

local MRAZ = Vector2.new(512, 384) -- prava veličina slike; negativan isečak je ogledalo za desni ugao
local SUZE = { -- x od ivice, širina, dužina, kad krene, kap pada svakih toliko s (0 = ne pada)
	{ 14, 38, 104, 0, 3.4 },
	{ 45, 27, 54, 0.35, 0 },
	{ 75, 33, 80, 0.15, 4.6 },
	{ 106, 22, 38, 0.5, 0 },
	{ 134, 25, 50, 0.3, 0 },
}
local SUZA = Vector2.new(48, 120)
local PAD = 0.9 -- s, koliko kap pada
local ISKRE = { { 30, 74, 20 }, { 84, 52, 14 }, { 148, 58, 18 }, { 16, 118, 12 }, { 182, 18, 13 } }
local PAHULJE = 6

type Deo = { g: GuiObject, prati: (t: number, v: number, g: any) -> () }
type Polja = { delovi: { Deo }, uglovi: { Frame } }
export type Okvir = typeof(setmetatable({} :: Polja, O))

-- x se meri od ivice ekrana ka sredini, pa je desni ugao ogledalo levog
local function mesto(desno: boolean, x: number, y: number): UDim2
	return UDim2.fromOffset(if desno then O.SIRINA - x else x, y)
end

function O.nov(strana: string, roditelj: Instance): Okvir
	local self = setmetatable({ delovi = {}, uglovi = {} } :: Polja, O)
	for i = 1, 2 do
		local desno = i == 2
		local smer = if desno then -1 else 1
		local spolja = Stil.napravi("Frame", {
			Name = "Ugao" .. i,
			AnchorPoint = Vector2.new(if desno then 1 else 0, 0),
			Position = UDim2.fromScale(if desno then 1 else 0, 0),
			Size = UDim2.fromOffset(O.SIRINA, O.VISINA),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, roditelj) :: Frame
		Stil.dodajSkalu(spolja)
		table.insert(self.uglovi, spolja)
		local ugao = Stil.napravi("Frame", {
			Name = "Sadrzaj",
			AnchorPoint = spolja.AnchorPoint,
			Position = spolja.Position,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, spolja) :: Frame
		Stil.napravi("UIScale", { Scale = VELICINA }, ugao)
		local function slika(ime: string, sidro: Vector2, z: number, prati: (number, number, any) -> ()): ImageLabel
			local s = Stil.slika(ime, { 0, 0, 0, 0 }, ugao, { AnchorPoint = sidro, ZIndex = z, ImageTransparency = 1 })
			table.insert(self.delovi, { g = s, prati = prati })
			return s
		end
		local SREDINA = Vector2.new(0.5, 0.5)

		if strana == "Tragac" then
			local mraz = slika("mraz_ugao", Vector2.new(if desno then 1 else 0, 0), 1, function(t, v, g)
				local rast = T.glatko(t / 1.3)
				g.Size = UDim2.fromOffset(200 * (0.45 + 0.55 * rast), 150 * (0.45 + 0.55 * rast))
				g.ImageTransparency = 1 - v * rast * (0.72 + 0.08 * math.sin(t * 1.6 + i))
			end)
			mraz.Position = mesto(desno, 0, 0)
			if desno then
				mraz.ImageRectOffset = Vector2.new(MRAZ.X, 0)
				mraz.ImageRectSize = Vector2.new(-MRAZ.X, MRAZ.Y)
			end
			slika("grana", SREDINA, 2, function(t, v, g)
				local dole = T.odskok((t - 0.2) / 0.5)
				g.Position = mesto(desno, 76, 30 - 90 * (1 - dole))
				g.Rotation = smer * (-9 + (1.2 + 5 * math.exp(-t * 1.5)) * math.sin(t * 2.2 + i))
				g.ImageTransparency = 1 - v * T.glatko((t - 0.2) / 0.2)
			end).Size = UDim2.fromOffset(184, 59)
			for n, m in ISKRE do
				slika("iskra", SREDINA, 3, function(t, v, g)
					local sjaj = math.max(0, math.sin(t * 1.9 + n * 2.3 + i * 1.1)) ^ 4 * T.glatko((t - 0.6) / 0.6)
					g.Size = UDim2.fromOffset(m[3] * (0.4 + 0.8 * sjaj), m[3] * (0.4 + 0.8 * sjaj))
					g.Rotation = smer * 25 * sjaj
					g.ImageTransparency = 1 - v * sjaj
				end).Position = mesto(desno, m[1], m[2])
			end
			for n = 1, PAHULJE do
				local vel = 2.5 + n % 3
				local f = Stil.napravi("Frame", {
					Name = "Pahulja", AnchorPoint = SREDINA, Size = UDim2.fromOffset(vel, vel), BorderSizePixel = 0, ZIndex = 3,
					BackgroundColor3 = Color3.fromRGB(235, 247, 255), BackgroundTransparency = 1,
				}, ugao) :: Frame
				Stil.uglovi(f, UDim.new(1, 0))
				table.insert(self.delovi, { g = f, prati = function(t, v, g)
					local u = (t * (0.16 + 0.03 * (n % 3)) + n / PAHULJE) % 1
					g.Position = mesto(desno, 14 + 27 * n + 7 * math.sin(t * 1.3 + n * 2), 24 + 116 * u)
					g.BackgroundTransparency = 1 - v * 0.85 * math.sin(math.pi * u) * T.glatko((t - 0.5) / 0.6)
				end })
			end
		else
			local sjaj = slika("fx_sjaj", SREDINA, 1, function(t, v, g)
				g.ImageTransparency = 1 - v * T.glatko(t / 0.9) * (0.78 + 0.1 * math.sin(t * 1.7))
			end)
			sjaj.ImageColor3 = Color3.fromRGB(226, 22, 30)
			sjaj.Position = mesto(desno, 30, 0)
			sjaj.Size = UDim2.fromOffset(400, 260)
			for n, m in SUZE do
				local sirina, duzina, korak = m[2], m[3], m[5]
				local pocetak = m[4] + 0.2 * (i - 1)
				local pomak = 1.7 + 0.8 * i -- prva kap tek kad je suza narasla, levo i desno ne padaju zajedno
				-- kraj suze: raste, zastane, pa se posle otkinute kapi malo povuče
				local function kraj(t: number): number
					local d = duzina * (0.25 + 0.75 * T.glatko((t - pocetak) / 2.2)) + 3 * math.sin(t * 0.9 + n * 1.7)
					if korak > 0 and t > pomak then
						d -= 14 * (1 - T.glatko(((t - pomak) % korak) / (korak * 0.8)))
					end
					return d
				end
				local s = slika("suza", Vector2.new(0.5, 0), 2, function(t, v, g)
					g.Size = UDim2.fromOffset(sirina, math.max(8, kraj(t)))
					g.ImageTransparency = 1 - v * T.glatko((t - pocetak) / 0.25)
				end)
				s.Position = mesto(desno, m[1], -4)
				s.ScaleType = Enum.ScaleType.Slice
				s.SliceCenter = Rect.new(SUZA.X, 64, SUZA.X, 144) -- rasteže se samo vrat, kap ostaje okrugla
				s.SliceScale = sirina / (2 * SUZA.X)
				if korak > 0 then
					slika("kap", SREDINA, 2, function(t, v, g)
						local u = ((t - pomak) % korak) / PAD
						local pada = t > pomak and u < 1
						g.Visible = pada
						if pada then
							g.Position = mesto(desno, m[1], duzina - 12 + 74 * u * u)
							g.ImageTransparency = 1 - v * (1 - T.glatko((u - 0.45) / 0.55))
						end
					end).Size = UDim2.fromOffset(sirina * 0.5, sirina * 0.69)
				end
			end
		end
	end
	self:nacrtaj(0, 0)
	return self
end

function O.nacrtaj(self: Okvir, t: number, v: number)
	local s = math.max(0, t - POCETAK)
	local vidi = if t < POCETAK then 0 else math.clamp(v, 0, 1)
	for _, u in self.uglovi do
		u.Visible = vidi > 0
	end
	for _, d in self.delovi do
		d.prati(s, vidi, d.g)
	end
end

function O.unisti(self: Okvir)
	for _, u in self.uglovi do
		u:Destroy()
	end
	table.clear(self.delovi)
	table.clear(self.uglovi)
end

return table.freeze({ nov = O.nov })
