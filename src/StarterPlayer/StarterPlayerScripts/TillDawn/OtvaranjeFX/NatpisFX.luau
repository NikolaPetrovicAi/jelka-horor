--!strict
--[[
	NATPIS FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — sve što je na ekranu, ne u svetu

	ScreenGui TillDawn_OtvaranjeFX (DisplayOrder 90): dodir preko celog ekrana, "Tap the tree!" sa 3 tačke, filmske trake dok je
	nagrada crna, blesak, zatamnjenje i natpis ispod otkrivenog modela (za koga je, retkost, ime, opis, NEW).
	Donjih 18 % ekrana ostaje prazno za dugmad teme Otvaranje. Tekst je na engleskom, slova i boje iz UI/Stil.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local FX = TD:WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local T = require(FX:WaitForChild("TokFX"))
local Nagrada = require(script.Parent:WaitForChild("NagradaFX"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Znak = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ZnakStrane"))
local Okvir = require(script.Parent:WaitForChild("OkvirFX"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))

local C = {}
C.__index = C

local TRAKA = 0.085 -- visina filmske trake (deo ekrana)

type Polja = {
	gui: ScreenGui,
	dugme: TextButton,
	crno: Frame,
	blesakF: Frame,
	gore: Frame,
	dole: Frame,
	uputstvo: TextLabel,
	tacke: { Frame },
	natpis: Frame,
	nov: TextLabel,
	ime: TextLabel,
	retkost: TextLabel,
	opis: TextLabel,
	strana: Frame, -- drži natpis "Hider" / "Listener" uz gornju ivicu, da ne pokrije powerup (Nikola 2.1.2027)
	plocica: Frame?,
	okvir: Okvir.Okvir?, -- mraz ili crne suze u gornjim uglovima
	vreme: number,
	imaNov: boolean,
}
export type Natpis = typeof(setmetatable({} :: Polja, C))

local function tekst(osobine: { [string]: any }, najvise: number, roditelj: Instance): TextLabel
	osobine.TextScaled = true
	osobine.TextStrokeColor3 = Color3.fromRGB(8, 9, 14)
	local t = Stil.tekst(osobine, roditelj)
	Stil.napravi("UITextSizeConstraint", { MaxTextSize = najvise, MinTextSize = 9 }, t)
	return t
end

-- Boja retkosti za tekst: ista kao svetlo ispod nagrade; Secret je skoro crn, pa dobija belu.
local function vidljiva(retkost: string): Color3
	local b = if retkost == "Secret" then K.BOJA_SECRET_SJAJ else K.BOJA_LAMPICE[retkost] or K.BOJA_LAMPICE.Common
	return Color3.fromRGB(b[1], b[2], b[3])
end

function C.nova(): Natpis
	local gui = Stil.napravi("ScreenGui", {
		Name = "TillDawn_OtvaranjeFX",
		DisplayOrder = 90,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, nil) :: ScreenGui

	-- Modal: u prvom licu oslobodi miš dok predstava traje
	local dugme = Stil.napravi("TextButton", {
		Name = "Tap", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Modal = true, ZIndex = 1,
	}, gui) :: TextButton

	local function okvir(ime: string, z: number, osobine: { [string]: any }): Frame
		osobine.Name = ime
		osobine.BorderSizePixel = 0
		osobine.ZIndex = z
		return Stil.napravi("Frame", osobine, gui) :: Frame
	end
	local gore = okvir("TrakaGore", 5, { Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new() })
	local dole = okvir("TrakaDole", 5, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new() })

	local natpis = okvir("Natpis", 6, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local retkost = tekst({
		Name = "Retkost", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.595), Size = UDim2.fromScale(0.7, 0.045),
		FontFace = Stil.FONT_JAK, ZIndex = 7,
	}, 34, natpis)
	local ime = tekst({
		Name = "Ime", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.685), Size = UDim2.fromScale(0.86, 0.1),
		FontFace = Stil.FONT_NASLOV, TextColor3 = Color3.fromRGB(255, 250, 240), ZIndex = 7,
	}, 72, natpis)
	local opis = tekst({
		Name = "Opis", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.735), Size = UDim2.fromScale(0.82, 0.085),
		TextColor3 = Color3.fromRGB(232, 228, 220), TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7,
	}, 26, natpis)
	Stil.napravi("UISizeConstraint", { MaxSize = Vector2.new(720, 1000) }, opis)
	local nov = tekst({
		Name = "Nov", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.66, 0.2), Size = UDim2.fromScale(0.13, 0.055),
		SizeConstraint = Enum.SizeConstraint.RelativeYY, Text = "NEW", FontFace = Stil.FONT_JAK, BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(214, 48, 40), TextColor3 = Color3.fromRGB(255, 244, 230), Rotation = -7, ZIndex = 8,
	}, 40, natpis)
	Stil.uglovi(nov, UDim.new(0.3, 0))
	local strana = okvir("Strana", 7, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.03), Size = UDim2.fromOffset(240, 50), BackgroundTransparency = 1 })
	strana.Parent = natpis
	Stil.dodajSkalu(strana)

	local uputstvo = tekst({
		Name = "Uputstvo", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.fromScale(0.6, 0.06),
		Text = "Tap the tree!", FontFace = Stil.FONT_JAK, TextTransparency = 1, ZIndex = 3,
	}, 38, gui)
	local tacke: { Frame } = {}
	for i = 1, K.TAPOVA do
		local f = okvir("Tacka" .. i, 3, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - (K.TAPOVA + 1) / 2) * 26, 0.81, 0),
			Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.fromRGB(70, 74, 84), BackgroundTransparency = 1,
		})
		Stil.uglovi(f, UDim.new(1, 0))
		table.insert(tacke, f)
	end
	local blesakF = okvir("Blesak", 10, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local crno = okvir("Crno", 11, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 5, 8), BackgroundTransparency = 1 })

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local polja: Polja = {
		gui = gui, dugme = dugme, crno = crno, blesakF = blesakF, gore = gore, dole = dole, uputstvo = uputstvo, tacke = tacke,
		natpis = natpis, nov = nov, ime = ime, retkost = retkost, opis = opis, strana = strana, plocica = nil, okvir = nil, vreme = 0, imaNov = false,
	}
	return setmetatable(polja, C)
end

function C.popuni(self: Natpis, n: Nagrada.Nagrada)
	self.retkost.Text = string.upper(n.retkost)
	self.retkost.TextColor3 = vidljiva(n.retkost)
	self.ime.Text = n.ime
	self.opis.Text = n.opis
	self.imaNov = n.nov == true
	if self.plocica then
		self.plocica:Destroy()
		self.plocica = nil
	end
	if self.okvir then
		self.okvir:unisti()
		self.okvir = nil
	end
	local p = KP.powerup(n.id)
	if p then
		local f = Znak.natpis(p.strana, 50, self.strana, 7)
		Znak.providnost(f, 1)
		self.plocica = f
		self.okvir = Okvir.nov(p.strana, self.natpis)
	end
end

-- filmske trake dok je nagrada crna, u 0..1
function C.trake(self: Natpis, u: number)
	self.gore.Size = UDim2.fromScale(1, TRAKA * u)
	self.dole.Size = UDim2.fromScale(1, TRAKA * u)
end

-- t = s od otkrivanja; ime tresne na mesto, pa retkost i opis
function C.nacrtaj(self: Natpis, t: number)
	self.vreme = t
	self.natpis.Visible = t > 0.1
	if t <= 0.1 then
		return
	end
	local a = T.glatko((t - 0.1) / 0.16)
	local v = 1 + 0.9 * (1 - T.odskok((t - 0.1) / 0.32))
	self.ime.Size = UDim2.fromScale(0.86 * math.min(1.1, v), 0.1 * v)
	self.ime.TextTransparency = 1 - a
	self.ime.TextStrokeTransparency = 1 - 0.65 * a
	local b = T.glatko((t - 0.32) / 0.2)
	self.retkost.TextTransparency = 1 - b
	self.retkost.TextStrokeTransparency = 1 - 0.65 * b
	self.retkost.Position = UDim2.fromScale(0.5, 0.575 + 0.02 * (1 - b))
	if self.plocica then
		Znak.providnost(self.plocica, 1 - b)
	end
	if self.okvir then
		self.okvir:nacrtaj(t, 1)
	end
	local c = T.glatko((t - 0.5) / 0.3)
	self.opis.TextTransparency = 1 - c
	self.opis.TextStrokeTransparency = 1 - 0.6 * c
	local d = T.odskok((t - 0.6) / 0.3)
	self.nov.Visible = self.imaNov and t > 0.6
	self.nov.Size = UDim2.fromScale(0.13 * d, 0.055 * d)
	self.nov.Rotation = -7 + 2 * math.sin(t * 2)
end

-- natpis nestane dok model leti u ranac, u 0..1
function C.odlazak(self: Natpis, u: number)
	local p = math.clamp(u * 2.2, 0, 1)
	for _, x in { self.ime, self.retkost, self.opis } do
		x.TextTransparency = math.max(x.TextTransparency, p)
		x.TextStrokeTransparency = math.max(x.TextStrokeTransparency, p)
	end
	if self.plocica and p > 0 then
		Znak.providnost(self.plocica, p)
	end
	if self.okvir then
		self.okvir:nacrtaj(self.vreme, 1 - p)
	end
	self.nov.Visible = false
end

function C.tapovi(self: Natpis, broj: number, vidljivo: number, t: number)
	self.uputstvo.TextTransparency = 1 - vidljivo * (0.8 + 0.2 * math.sin(t * 4))
	self.uputstvo.TextStrokeTransparency = 1 - 0.5 * vidljivo
	for i, f in self.tacke do
		f.BackgroundTransparency = 1 - vidljivo
		f.BackgroundColor3 = if i <= broj then Color3.fromRGB(255, 200, 110) else Color3.fromRGB(70, 74, 84)
	end
end

function C.blesak(self: Natpis, boja: Color3, jacina: number)
	self.blesakF.BackgroundColor3 = boja
	self.blesakF.BackgroundTransparency = 1 - jacina
end

function C.zatamni(self: Natpis, jacina: number)
	self.crno.BackgroundTransparency = 1 - jacina
end

function C.ocisti(self: Natpis)
	self.natpis.Visible = false
	self.blesakF.BackgroundTransparency = 1
	self:trake(0)
	self:tapovi(0, 0, 0)
end

function C.unisti(self: Natpis)
	self.gui:Destroy()
end

return table.freeze({ nova = C.nova })
