--!strict
--[[
	PORUKE  (ModuleScript u StarterPlayerScripts.TillDawn.UI)

	Poruke na ekranu ispod tajmera (najviše 3 odjednom, najnovija gore).
	Dok je otvoren veliki prozor (koliba, Grove, Shop, ranac) poruka ide preko dna prozora, na tamnoj pločici:
	inače bi bila iza njega i "Not enough coins" se ne bi videlo.
	Izvori: remote "Poruka" (tekst, vrsta, trajanje?) sa servera i UIDogadjaji.Poruka (lokalno).
	Vrste: "Info" | "Upozorenje" | "Server" | "Nagrada" (Remotes.VRSTE_PORUKA). Tekst je engleski (šalje ga server).
]]

local TweenService = game:GetService("TweenService")

local Stil = require(script.Parent:WaitForChild("Stil"))

local M = {}

local MAX = 3
local PODRAZUMEVANO_TRAJANJE = 4
-- čist tekst bez podloge; vrsta se vidi po boji slova
local BOJA: { [string]: Color3 } = {
	Info = Stil.BOJE.slonovaca,
	Upozorenje = Color3.fromRGB(255, 142, 104),
	Server = Color3.fromRGB(176, 200, 255),
	Nagrada = Color3.fromRGB(255, 214, 110),
}

local lista: Frame? = nil
local listaProzor: Frame? = nil -- preko otvorenog prozora
local PROZORI = { "TillDawn_Plac", "TillDawn_Prodavnica", "TillDawn_Otvaranje" } -- svaki ima dete "Prozor"
local redni = 0
local aktivne: { Frame } = {}

local function prozorOtvoren(): boolean
	local gui = (listaProzor :: Frame).Parent :: Instance
	for _, ime in PROZORI do
		local g = (gui.Parent :: Instance):FindFirstChild(ime)
		local f = g and g:FindFirstChild("Prozor")
		if f and f:IsA("GuiObject") and f.Visible then
			return true
		end
	end
	return false
end

local function ukloni(f: Frame)
	local i = table.find(aktivne, f)
	if not i then
		return
	end
	table.remove(aktivne, i)
	local grupa = f:FindFirstChildOfClass("CanvasGroup")
	if grupa then
		local tw = TweenService:Create(grupa, TweenInfo.new(0.35), { GroupTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
	end
	f:Destroy()
end

function M.prikazi(tekst: string, vrsta: string?, trajanje: number?)
	if not lista or type(tekst) ~= "string" or tekst == "" then
		return
	end
	local prekoProzora = prozorOtvoren()
	local roditelj = if prekoProzora then listaProzor else lista
	tekst = string.sub(tekst, 1, 200)
	local v = if type(vrsta) == "string" and Stil.BOJA_PORUKE[vrsta] then vrsta else "Info"
	local t = if type(trajanje) == "number" and trajanje == trajanje then math.clamp(trajanje, 1.5, 15) else PODRAZUMEVANO_TRAJANJE

	redni += 1
	local okvir = Stil.napravi("Frame", {
		Name = "Poruka",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = -redni, -- najnovija gore
	}, roditelj) :: Frame
	local grupa = Stil.napravi("CanvasGroup", {
		BackgroundColor3 = Color3.fromRGB(12, 10, 14),
		BackgroundTransparency = if prekoProzora then 0.15 else 1,
		GroupTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, okvir) :: CanvasGroup
	Stil.napravi("UIPadding", { -- mesto za ivicu slova, CanvasGroup seče
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 3),
	}, grupa)
	if prekoProzora then
		Stil.uglovi(grupa, UDim.new(0, 10))
	end
	Stil.cist(tekst, { 0, 0, 0, 0 }, 20, grupa, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextColor3 = BOJA[v] or BOJA.Info,
	})

	table.insert(aktivne, okvir)
	while #aktivne > MAX do
		task.spawn(ukloni, aktivne[1])
	end
	TweenService:Create(grupa, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
	task.delay(t, ukloni, okvir)
end

-- Kolona gore u sredini stoji ispod HUD-a runde (sat, uloga, dugme za preskakanje), ma koliki on bio.
-- AbsolutePosition je u istom sistemu za oba ScreenGui-ja, i sa i bez IgnoreGuiInset.
local function drziIspodRunde(gui: ScreenGui, kolona: Frame)
	local runda = (gui.Parent :: Instance):WaitForChild("TillDawn_Runda")
	local vrh = runda:WaitForChild("Vrh") :: Frame
	local function namesti()
		local dno = vrh.AbsolutePosition.Y + vrh.AbsoluteSize.Y - gui.AbsolutePosition.Y
		local p = kolona.Position
		kolona.Position = UDim2.new(p.X.Scale, p.X.Offset, 0, math.max(8, math.ceil(dno) + 6))
	end
	vrh:GetPropertyChangedSignal("AbsolutePosition"):Connect(namesti)
	vrh:GetPropertyChangedSignal("AbsoluteSize"):Connect(namesti)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(namesti)
	namesti()
end

-- roditelj = kolona gore u sredini (Hud.sredina, već ima UIScale), ispod tajmera
function M.pokreni(gui: ScreenGui, roditelj: Frame?)
	local l = Stil.napravi("Frame", {
		Name = "Poruke",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.fromOffset(400, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, roditelj or gui) :: Frame
	Stil.napravi("UIListLayout", {
		Padding = UDim.new(0, 1),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, l)
	if not roditelj then
		Stil.dodajSkalu(l)
	end
	lista = l

	local g2 = Stil.napravi("ScreenGui", {
		Name = "TillDawn_PorukeProzor",
		DisplayOrder = 95, -- iznad prozora (40, ranac 91), ispod hvatanja (100)
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	}, gui.Parent) :: ScreenGui
	local dole = Stil.napravi("Frame", {
		Name = "Lista",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(400, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, g2) :: Frame
	Stil.napravi("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, dole)
	Stil.dodajSkalu(dole)
	listaProzor = dole
	if roditelj then
		task.spawn(drziIspodRunde, gui, roditelj)
	end
end

return M
