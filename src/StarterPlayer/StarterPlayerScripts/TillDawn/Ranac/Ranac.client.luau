--!strict
--[[
	RANAC – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Ranac)

	  - Levo na ekranu dok si tragač u šumi: "Trees 1/3" i po jedno polje za svaku jelu (boja i slovo vrste).
	  - Posle runde, kad si opet na placu: kratka poruka. Jele su tad već u rancu (server, tema Ranac) i stoje na bini.
	Podaci: atributi igrača TD_RundaJele, TD_RundaMax i remote Ranac_Nagrada(jele, razlog, nijeStalo).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local Tipovi = require(TD:WaitForChild("Osnova"):WaitForChild("Tipovi"))
local K = require(TD:WaitForChild("Ranac"):WaitForChild("KonfigRanca"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Skripte = script.Parent.Parent
local Stil = require(Skripte:WaitForChild("UI"):WaitForChild("Stil"))
local Hud = require(Skripte:WaitForChild("UI"):WaitForChild("Hud"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local SLOVO = { Tragac = "S", Cuvar = "L", Skin = "W" } :: { [string]: string } -- prvo slovo engleskog imena jele

------------------------------------------------------------------ levo: "Trees 1/3"
while not Hud.levo do
	task.wait(0.2)
end
local panel = Stil.ploca({
	Name = "Torba",
	LayoutOrder = 6,
	Size = UDim2.fromOffset(150, 74),
	Visible = false,
}, Hud.levo)
local broj = Stil.tekst({
	Position = UDim2.fromOffset(12, 4),
	Size = UDim2.new(1, -20, 0, 24),
	FontFace = Stil.FONT_JAK,
	TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
local polja: { TextLabel } = {}
for i = 1, K.PO_RUNDI do
	local p = Stil.tekst({
		Position = UDim2.fromOffset(12 + (i - 1) * 42, 32),
		Size = UDim2.fromOffset(36, 34),
		BackgroundTransparency = 0.4,
		BackgroundColor3 = B.pozadina2,
		FontFace = Stil.FONT_JAK,
		TextSize = 20,
	}, panel)
	Stil.uglovi(p, UDim.new(0, 6))
	Stil.ivica(p)
	polja[i] = p
end

local function osveziTorbu()
	local vidi = RK.uloga() == "Tragac" and (RK.faza() == "Noc" or RK.faza() == "Svitanje")
	panel.Visible = vidi
	if not vidi then
		return
	end
	local tekst = LP:GetAttribute("TD_RundaJele")
	local vrste = if type(tekst) == "string" and tekst ~= "" then string.split(tekst, ",") else {}
	local max = LP:GetAttribute("TD_RundaMax")
	local m = if type(max) == "number" then max else K.PO_RUNDI
	broj.Text = if m == 0 then "Backpack full" else ("Trees %d/%d"):format(#vrste, m)
	broj.TextColor3 = if #vrste >= m then B.fenjer else B.tekst
	for i, p in polja do
		local v = vrste[i]
		p.Visible = i <= m
		p.Text = if v then SLOVO[v] or "?" else ""
		p.BackgroundColor3 = if v then KO.BOJA_JELE[v] or B.fenjer else B.pozadina2
		p.BackgroundTransparency = if v then 0 else 0.4
		p.TextColor3 = B.pozadina
	end
end

------------------------------------------------------------------ posle runde
-- Prozora više nema: jele padnu na binu u sredini placa i tu se otvaraju (Nikola 24.12.; PlacSvet, BinaMamac).
local TEKST = {
	Zora = "You made it till dawn! Your trees are on your stage.",
	Ispao = "You kept your trees. They are on your stage.",
	Cuvar = "The Listener's share is on your stage.",
} :: { [string]: string }

local function pokazi(jele: { Tipovi.Jela }, razlog: string, nijeStalo: number)
	if #jele > 0 then
		UIDogadjaji.Poruka:Fire(TEKST[razlog] or "Your trees are on your stage.", "Nagrada", 5)
	end
	if nijeStalo > 0 then
		UIDogadjaji.Poruka:Fire(("Your backpack is full. %d left behind."):format(nijeStalo), "Upozorenje", 6)
	end
end

local ceka = 0
Remotes.dogadjaj("Ranac_Nagrada").OnClientEvent:Connect(function(jele: any, razlog: any, nijeStalo: any)
	if type(jele) ~= "table" or type(razlog) ~= "string" then
		return
	end
	ceka += 1
	local moj = ceka
	-- stiže još u šumi (ekran pobede, zatamnjenje): sačekaj da igrač bude na placu
	repeat
		task.wait(0.3)
	until moj ~= ceka or (not RK.uRundi() and LP:GetAttribute("TD_Uhvacen") ~= true)
	task.wait(1.5)
	if moj == ceka and not RK.uRundi() then
		pokazi(jele, razlog, if type(nijeStalo) == "number" then nijeStalo else 0)
	end
end)

------------------------------------------------------------------ veze
local function promena()
	osveziTorbu()
end
for _, ime in { "TD_RundaJele", "TD_RundaMax", "TD_Uloga" } do
	LP:GetAttributeChangedSignal(ime):Connect(promena)
end
RK.Promena:Connect(function(ime: any)
	if ime == "TD_Runda_Faza" then
		promena()
	end
end)
promena()
