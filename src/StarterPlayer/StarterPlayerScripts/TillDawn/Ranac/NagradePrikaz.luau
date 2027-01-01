--!strict
--[[
	NAGRADE PRIKAZ  (ModuleScript "NagradePrikaz" u StarterPlayerScripts.TillDawn.Ranac) — klijent, samo izgled

	Kraj runde: red kartica sa slikama onoga što je igrač dobio (jele i novčići), bez teksta (Nikola 29.12.).
	Nije prozor: ništa se ne pritiska, kartice iskoče jedna po jedna i same nestanu.

	  NagradePrikaz.pripremi(biom)             učitaj slike jele unapred (čim je izvađena ili dobijena)
	  NagradePrikaz.pokazi(jele, novcici)      zameni ono što je trenutno na ekranu
	  NagradePrikaz.postaviMesto(okvir?)       ekran kraja runde (Runda/EkraniRunde) da svoj prazan Frame: kartice se crtaju
	                                           u njemu, po njegovoj meri. nil = opet same na ekranu; zvati PRE brisanja okvira.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local Tipovi = require(TD:WaitForChild("Osnova"):WaitForChild("Tipovi"))
local UIFormat = require(TD:WaitForChild("UI"):WaitForChild("UIFormat"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local SlikeJela = require(TD:WaitForChild("Ranac"):WaitForChild("SlikeJela"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local RanacProzor = require(script.Parent:WaitForChild("RanacProzor"))

local KARTICA, RAZMAK = 132, 12
local IVICA = 12 -- mesto da kartica preskoči svoju meru dok iskače
local TRAJE_S = 8
local RAZMAK_S = 0.18 -- između dve kartice
local CEKA_SLIKU_S = 2 -- kartica ne iskače prazna, ali ni ne čeka duže od ovoga (proba 29.12.: ram bez jele)
local ISKOCI = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local NESTANI = TweenInfo.new(0.4)

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Nagrade",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 60, -- iznad zatamnjenja pri povratku na plac
}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui

local M = {}
local trenutni: CanvasGroup? = nil
local mesto: GuiObject? = nil

-- UIScale koji već deluje na decu okvira
local function skalaOkvira(okvir: GuiObject): number
	local skala = 1
	local o: Instance? = okvir
	while o and not o:IsA("ScreenGui") do
		local u = o:FindFirstChildOfClass("UIScale")
		skala *= if u then u.Scale else 1
		o = o.Parent
	end
	return math.max(skala, 0.01)
end

local function smesti(grupa: CanvasGroup)
	local stara = grupa:FindFirstChildOfClass("UIScale")
	if stara then
		stara:Destroy()
	end
	local velicina = Vector2.new(grupa.Size.X.Offset, grupa.Size.Y.Offset)
	local okvir = mesto
	if okvir then
		grupa.Position = UDim2.fromScale(0.5, 0.5)
		grupa.Parent = okvir
		local u = Stil.napravi("UIScale", {}, grupa) :: UIScale
		local function namesti()
			local mera = okvir.AbsoluteSize / skalaOkvira(okvir)
			u.Scale = math.max(0.05, math.min(mera.X / velicina.X, mera.Y / velicina.Y))
		end
		namesti()
		local veza = okvir:GetPropertyChangedSignal("AbsoluteSize"):Connect(namesti)
		u.Destroying:Once(function()
			veza:Disconnect()
		end)
	else
		grupa.Position = UDim2.fromScale(0.5, 0.69) -- ispod velikog natpisa "Dawn breaks"
		grupa.Parent = gui
		Stil.dodajSkalu(grupa, velicina)
	end
end

function M.postaviMesto(okvir: GuiObject?)
	if mesto == okvir then
		return
	end
	mesto = okvir
	if trenutni and trenutni.Parent then
		smesti(trenutni)
	end
end

local drzi: { [string]: { ImageLabel } } = {} -- slike se drže da ih igra ne izbaci iz memorije pre kraja runde

function M.pripremi(biom: string)
	if drzi[biom] then
		return
	end
	local slike = {}
	for _, slika in { SlikeJela.pozadina(biom), SlikeJela.jela(biom) } do
		if slika ~= "" then
			table.insert(slike, Stil.napravi("ImageLabel", { Image = slika }, nil))
		end
	end
	drzi[biom] = slike
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, slike :: any)
	end)
end

local function kartica(red: number, roditelj: Instance): Frame
	local polje = Stil.napravi("Frame", {
		LayoutOrder = red,
		Size = UDim2.fromOffset(KARTICA, KARTICA),
		BackgroundTransparency = 1,
	}, roditelj) :: Frame
	local k = Stil.napravi("Frame", {
		Name = "Kartica",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, polje) :: Frame
	local skala = Stil.napravi("UIScale", { Scale = 0.3 }, k) :: UIScale
	local ucitano = false
	task.defer(function() -- kad je kartica popunjena
		pcall(ContentProvider.PreloadAsync, ContentProvider, { k } :: any)
		ucitano = true
	end)
	task.delay(0.1 + (red - 1) * RAZMAK_S, function()
		local pocetak = os.clock()
		while not ucitano and os.clock() - pocetak < CEKA_SLIKU_S do
			task.wait()
		end
		k.Visible = true
		TweenService:Create(skala, ISKOCI, { Scale = 1 }):Play()
	end)
	return k
end

local function novcici(k: Frame, iznos: number)
	Stil.napravi("ImageLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -16),
		Image = SlikeUI.id("nisa"),
	}, k)
	Stil.sjaj({ 6, -4, 120, 120 }, Stil.BOJE.fenjer, 0.45, k).ZIndex = 2
	local krug = Stil.napravi("Frame", {
		Position = UDim2.fromOffset(32, 17),
		Size = UDim2.fromOffset(68, 68),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, k)
	SlikeUI.novcic(krug)
	RanacProzor.ram(k, true)
	Stil.cist("+" .. iznos, { 8, 84, KARTICA - 16, 36 }, 34, k, { ZIndex = 5, TextColor3 = Stil.BOJE.zlato })
end

function M.pokazi(jele: { Tipovi.Jela }, iznos: number)
	if trenutni then
		trenutni:Destroy()
		trenutni = nil
	end
	local broj = #jele + (if iznos > 0 then 1 else 0)
	if broj == 0 then
		return
	end
	local velicina = Vector2.new(broj * (KARTICA + RAZMAK) - RAZMAK + 2 * IVICA, KARTICA + 2 * IVICA)
	local grupa = Stil.napravi("CanvasGroup", {
		Name = "Nagrade",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(velicina.X, velicina.Y),
		BackgroundTransparency = 1,
	}, nil) :: CanvasGroup
	smesti(grupa)
	Stil.napravi("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, RAZMAK),
	}, grupa)
	trenutni = grupa

	for i, j in jele do
		local k = kartica(i, grupa)
		RanacProzor.slikaJele(k, j.biom, j.nivo, true)
		if j.nivo > 1 then
			Stil.slovo(UIFormat.zvezdice(j.nivo), { 0, KARTICA - 42, KARTICA - 14, 32 }, 30, k, { ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Right })
		end
	end
	if iznos > 0 then
		novcici(kartica(broj, grupa), iznos)
	end

	task.delay(TRAJE_S, function()
		if trenutni ~= grupa then
			return
		end
		local t = TweenService:Create(grupa, NESTANI, { GroupTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		if trenutni == grupa then
			trenutni = nil
			grupa:Destroy()
		end
	end)
end

return M
