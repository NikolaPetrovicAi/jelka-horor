--!strict
--[[
	PORUKE  (ModuleScript u StarterPlayerScripts.TillDawn.UI)

	Poruke na ekranu ispod tajmera (najviše 3 odjednom, najnovija gore).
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
local redni = 0
local aktivne: { Frame } = {}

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
	local roditelj = lista
	if not roditelj or type(tekst) ~= "string" or tekst == "" then
		return
	end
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
		BackgroundTransparency = 1,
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
	if roditelj then
		task.spawn(drziIspodRunde, gui, roditelj)
	end
end

return M
