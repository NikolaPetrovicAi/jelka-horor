--!strict
--[[
	POWERUP TEGLA  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Powerupi)

	Izgled dugmeta za powerup u rundi: ista tegla kao u kolibi (prsten = retkost), powerup stoji u njoj.
	  Spreman   svetli u boji retkosti i diše
	  Traje     tegla je puna svetla koje curi do dna, sekunde na etiketi
	  Hladi     ikonica je tamna i puni se odozdo, veliki broj = sekunde
	  Prazno    sve tamno
	Crveni pečat = koliko pritisaka je ostalo. Papir pored tegle = šta powerup radi.
	Ovde se samo crta; stanje šalje Powerupi.client. Sve mere su u pikselima tegle 150x175.

	  T.napravi(roditelj, naDodir, fn) -> tegla
	  tegla.postavi(p)                  drugi powerup
	  tegla.crtaj(prikaz, ostalo, taster)
	  tegla.odbij()                     pritisak koji ne može: kratko se zatrese
	  tegla.papir(da)
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local L = require(TD:WaitForChild("Powerupi"):WaitForChild("PowerupLogika"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local BELA = Color3.new(1, 1, 1)
local TAMNA = Color3.fromRGB(62, 66, 80) -- ikonica dok se hladi
local UGASENA = Color3.fromRGB(120, 122, 132) -- cela tegla kad je prazna

local T = {}

T.VELICINA = 0.78 -- tegla prema merama iz kolibe
local IKONA = { 27, 30, 96, 82 }
local SVETLO_VRH, SVETLO_VISINA = 35, 76 -- staklo iznad etikete

local ja = Players.LocalPlayer

export type Tegla = {
	postavi: (p: KP.Powerup) -> (),
	crtaj: (x: L.Prikaz, ostalo: number, taster: string) -> (),
	odbij: () -> (),
	papir: (da: boolean) -> (),
}

local function bojaRetkosti(r: string): Color3
	return if r == "Secret" then Color3.fromRGB(205, 195, 230) else KS.BOJA_RETKOSTI[r] or B.fenjer
end

-- Slovo popuni visinu svog mesta, a smanji se ako je predugačko. (Stil.stani ovde ne valja: UITextSizeConstraint
-- ne prati UIScale, pa su slova na velikom ekranu premala.)
local function stani(t: TextLabel): TextLabel
	t.TextScaled = true
	return t
end

function T.napravi(roditelj: Instance, naDodir: boolean, fn: () -> ()): Tegla
	-- telefon: desno iznad skoka i Run (palac); računar: donji desni ugao
	local mesto = Stil.napravi("Frame", {
		Name = "Mesto",
		AnchorPoint = if naDodir then Vector2.new(1, 0.5) else Vector2.new(1, 1),
		Position = if naDodir then UDim2.new(1, -14, 0.38, 0) else UDim2.new(1, -26, 1, -34),
		Size = UDim2.fromOffset(150 * T.VELICINA, 175 * T.VELICINA),
		BackgroundTransparency = 1,
	}, roditelj) :: Frame
	Stil.dodajSkalu(mesto)

	local g = Stil.napravi("ImageButton", {
		Name = "Upotrebi",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(150, 175),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
	}, mesto) :: ImageButton
	local skala = Stil.napravi("UIScale", { Scale = T.VELICINA }, g) :: UIScale

	local sjaj = Stil.sjaj({ -65, -46, 280, 280 }, BELA, 1, g)

	-- svetlo u tegli dok efekat traje: okvir se spušta, seče ga dno stakla
	local nivo = Stil.napravi("Frame", {
		Name = "Svetlo",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(18, SVETLO_VRH + SVETLO_VISINA),
		Size = UDim2.fromOffset(114, SVETLO_VISINA),
		BorderSizePixel = 0,
		Visible = false,
	}, g) :: Frame
	Stil.uglovi(nivo, UDim.new(0, 8))
	Stil.napravi("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new(0.15, 0.6),
	}, nivo)
	local povrsina = Stil.slika("fx_crta", { 0, 0, 114, 8 }, g, { AnchorPoint = Vector2.new(0, 0.5), Visible = false, ZIndex = 2 })

	local tamna = Stil.slika("", IKONA, g, { Name = "Tamna", ScaleType = Enum.ScaleType.Fit, ImageColor3 = TAMNA, ZIndex = 2 })
	-- svetla ikonica u okviru koji raste odozdo
	local klip = Stil.napravi("Frame", {
		Name = "Punjenje",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(IKONA[1], IKONA[2] + IKONA[4]),
		Size = UDim2.fromOffset(IKONA[3], IKONA[4]),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
	}, g) :: Frame
	local ikona = Stil.slika("", { 0, 0, IKONA[3], IKONA[4] }, klip, { Name = "Ikona", ScaleType = Enum.ScaleType.Fit })
	ikona.AnchorPoint = Vector2.new(0, 1)
	ikona.Position = UDim2.fromScale(0, 1)

	local staklo = Stil.slika("", { 0, 0, 150, 175 }, g, { Name = "Staklo", ZIndex = 4 })
	local ime = stani(Stil.slovo("", { 20, 111, 110, 22 }, 19, g, { ZIndex = 5, TextColor3 = B.mastilo }, false))
	local dole = stani(Stil.slovo("", { 20, 131, 110, 23 }, 21, g, { ZIndex = 5, TextColor3 = B.crvenilo }, false))
	local broj = Stil.slovo("", { 15, 40, 120, 66 }, 58, g, { Name = "Sekunde", ZIndex = 5, TextColor3 = Color3.fromRGB(255, 250, 240), Visible = false })

	local pecat = Stil.slika("znacka", { 104, -8, 56, 56 }, g, { ZIndex = 6 })
	local pecatBroj = stani(Stil.slovo("", { 10, 11, 36, 32 }, 29, pecat))
	local dirka = Stil.slika("nisa", { -40, 112, 46, 50 }, g, { Name = "Taster", ZIndex = 6, Visible = false })
	local dirkaTekst = stani(Stil.slovo("", { 6, 6, 34, 37 }, 28, dirka))

	-- papir: na telefonu levo od tegle, na računaru iznad nje (levo dole je sveća); dodir ga skloni
	local list = Stil.napravi("ImageButton", {
		Name = "Papir",
		AnchorPoint = if naDodir then Vector2.new(1, 0.5) else Vector2.new(1, 1),
		Position = if naDodir then UDim2.new(0, -8, 0.5, 0) else UDim2.new(1, 12, 0, -16),
		Size = UDim2.fromOffset(270, 134),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Visible = false,
	}, mesto) :: ImageButton
	-- slika je uspravna, pa leži na boku (ekser desno)
	Stil.slika("papir", { 0, 0, 134, 270 }, list, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = 90,
	})
	local listIme = Stil.slovo("", { 16, 14, 222, 30 }, 25, list, { ZIndex = 2, TextColor3 = B.crvenilo }, false)
	local listOpis = Stil.slovo("", { 16, 44, 222, 74 }, 18, list, { ZIndex = 2, TextColor3 = B.mastilo, TextWrapped = true }, false)

	------------------------------------------------------------------ pokreti
	local vrsta, boja = "", BELA
	local opet = false -- Burrow: pritisak dok traje vraća gore
	local radi: { [string]: Tween } = {}
	local function pokret(ime_: string, o: Instance, info: TweenInfo, cilj: { [string]: any })
		local stari = radi[ime_]
		if stari then
			stari:Cancel()
		end
		local t = TweenService:Create(o, info, cilj)
		radi[ime_] = t
		t:Play()
	end
	local function skok(od: number)
		skala.Scale = T.VELICINA * od
		pokret("skala", skala, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = T.VELICINA })
	end
	-- disanje sjaja između dve providnosti; a = b miruje
	local function disi(a: number, b: number, sekundi: number)
		sjaj.ImageTransparency = a
		pokret("sjaj", sjaj, TweenInfo.new(sekundi, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = b })
	end

	local x: any = {}
	function x.papir(da: boolean)
		list.Visible = da
	end
	list.Activated:Connect(function()
		x.papir(false)
	end)

	function x.odbij()
		if ja:GetAttribute("TD_ManjeTresenja") == true then
			return
		end
		g.Position = UDim2.new(0.5, 5, 0.5, 0)
		pokret("mesto", g, TweenInfo.new(0.35, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) })
	end

	function x.postavi(p: KP.Powerup)
		boja = bojaRetkosti(p.retkost)
		vrsta = ""
		opet = p.id == "Burrow"
		tamna.Image = SlikeUI.powerup(p.id)
		ikona.Image = SlikeUI.powerup(p.id)
		staklo.Image = SlikeUI.id("j_" .. p.retkost)
		sjaj.ImageColor3 = boja
		nivo.BackgroundColor3 = boja
		povrsina.ImageColor3 = boja:Lerp(BELA, 0.6)
		ime.Text = p.ime
		listIme.Text = p.ime
		listOpis.Text = p.opis
	end

	local function novaVrsta(v: string)
		local stara = vrsta
		vrsta = v
		nivo.Visible = v == "Traje"
		povrsina.Visible = v == "Traje"
		broj.Visible = v == "Hladi"
		local b = if v == "Prazno" then UGASENA else BELA
		staklo.ImageColor3 = b
		pecat.ImageColor3 = b
		if v == "Traje" or v == "Ceka" then
			disi(0, 0.2, 0.45)
			skok(1.16)
		elseif v == "Spreman" then
			disi(0, 0.45, 1.1)
			if stara == "Hladi" then
				skok(1.12)
			end
		elseif v == "Stalno" then
			disi(0.45, 0.65, 1.8)
		else
			disi(1, 1, 1)
		end
	end

	function x.crtaj(s: L.Prikaz, ostalo: number, taster: string)
		if s.vrsta ~= vrsta then
			novaVrsta(s.vrsta)
		end
		local puno = if s.vrsta == "Hladi" then s.deo elseif s.vrsta == "Prazno" then 0 else 1
		klip.Size = UDim2.fromOffset(IKONA[3], IKONA[4] * puno)
		if s.vrsta == "Traje" then
			local h = SVETLO_VISINA * s.deo
			nivo.Size = UDim2.fromOffset(114, h)
			povrsina.Position = UDim2.fromOffset(18, SVETLO_VRH + SVETLO_VISINA - h)
			dole.Text = if opet then ("Come up  %d"):format(math.ceil(s.sekundi)) else ("%.1f s"):format(s.sekundi)
		elseif s.vrsta == "Hladi" then
			broj.Text = tostring(math.ceil(s.sekundi))
			dole.Text = "Recharging"
		elseif s.vrsta == "Stalno" then
			dole.Text = "Always on"
		elseif s.vrsta == "Ceka" then
			dole.Text = "Next grab"
		elseif s.vrsta == "Prazno" then
			dole.Text = "Used up"
		else
			dole.Text = "Ready"
		end
		pecat.Visible = s.vrsta ~= "Stalno" and ostalo > 0
		pecatBroj.Text = tostring(ostalo)
		dirka.Visible = taster ~= "" and (s.vrsta == "Spreman" or (opet and s.vrsta == "Traje"))
		dirkaTekst.Text = taster
	end

	g.MouseButton1Down:Connect(function()
		pokret("skala", skala, TweenInfo.new(0.08), { Scale = T.VELICINA * 0.93 })
	end)
	g.MouseButton1Up:Connect(function()
		pokret("skala", skala, TweenInfo.new(0.15), { Scale = T.VELICINA })
	end)
	g.MouseLeave:Connect(function()
		pokret("skala", skala, TweenInfo.new(0.15), { Scale = T.VELICINA })
	end)
	g.Activated:Connect(fn)
	return x
end

return T
