--!strict
--[[
	RANAC – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Ranac)

	  - Levo na ekranu dok si tragač u šumi: "Trees 1/3" i po jedno polje sa slikom za svaku jelu.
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
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Skripte = script.Parent.Parent
local Stil = require(Skripte:WaitForChild("UI"):WaitForChild("Stil"))
local Hud = require(Skripte:WaitForChild("UI"):WaitForChild("Hud"))

local B = Stil.BOJE
local LP = Players.LocalPlayer

------------------------------------------------------------------ levo: "Trees 1/3"
while not Hud.levo do
	task.wait(0.2)
end
local panel = Stil.napravi("Frame", {
	Name = "Torba",
	LayoutOrder = 6,
	Size = UDim2.fromOffset(186, 98),
	BackgroundTransparency = 1,
	Visible = false,
}, Hud.levo) :: Frame
Stil.napravi("UIScale", { Scale = if Stil.telefon() then 0.78 else 1 }, panel)
local broj = Stil.cist("", { 3, 2, 180, 30 }, 23, panel, { TextXAlignment = Enum.TextXAlignment.Left })
type Polje = { okvir: ImageLabel, jela: Frame, vrsta: string }
local polja: { Polje } = {}
for i = 1, K.PO_RUNDI do
	local okvir = Stil.slika("nisa", { (i - 1) * 58, 36, 55, 60 }, panel)
	local jela = Stil.napravi("Frame", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundTransparency = 1,
	}, okvir) :: Frame
	polja[i] = { okvir = okvir, jela = jela, vrsta = "" }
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
	broj.TextColor3 = if #vrste >= m then B.zlato else B.slonovaca
	for i, p in polja do
		local v = vrste[i] or ""
		p.okvir.Visible = i <= m
		p.okvir.Image = SlikeUI.id(if v ~= "" then "nisa_zlato" else "nisa")
		local kljuc = if v ~= "" then v .. RK.biom() else ""
		if kljuc ~= p.vrsta then
			p.vrsta = kljuc
			p.jela:ClearAllChildren()
			if v ~= "" then
				SlikeUI.jela(p.jela, RK.biom(), v, 1, KO.BOJA_JELE[v] or B.fenjer)
			end
		end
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
