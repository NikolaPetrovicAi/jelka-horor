--!strict
--[[
	RANAC – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Ranac)

	  - Levo na ekranu dok si tragač u šumi: "Trees 1/3" i po jedno polje sa slikom za svaku jelu.
	  - Na kraju runde: slike dobijenih jela i novčića (NagradePrikaz). Jele su tad već u rancu (server) i stoje na bini.
	Podaci: atributi igrača TD_RundaJele, TD_RundaMax, remote Ranac_Nagrada(jele, razlog, nijeStalo) i Novcici_Nagrada(iznos).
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
local NagradePrikaz = require(script.Parent:WaitForChild("NagradePrikaz"))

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
				NagradePrikaz.pripremi(RK.biom(), v)
			end
		end
	end
end

------------------------------------------------------------------ kraj runde: slike nagrada
-- Slike umesto teksta (Nikola 29.12.). Prozora nema: jele padnu i na binu na placu, tu se otvaraju (24.12.).
-- Jele i novčići stižu kao dva remote-a, pa se skupe i pokažu zajedno: na ekranu pobede ili, ko je ispao ranije, na placu.
local cekaJele: { Tipovi.Jela } = {}
local cekaNovcici, cekaNijeStalo = 0, 0
local ceka = 0

local function smePrikaz(): boolean
	if LP:GetAttribute("TD_Otvara") == true or LP:GetAttribute("TD_Uhvacen") == true then
		return false
	end
	return RK.faza() == "Kraj" or not RK.uRundi()
end

local function najavi()
	ceka += 1
	local moj = ceka
	task.wait(0.8) -- drugi remote i veliki natpis
	while moj == ceka and not smePrikaz() do
		task.wait(0.3)
	end
	if moj ~= ceka then
		return
	end
	local jele, novcici, nijeStalo = cekaJele, cekaNovcici, cekaNijeStalo
	cekaJele, cekaNovcici, cekaNijeStalo = {}, 0, 0
	NagradePrikaz.pokazi(jele, novcici)
	if nijeStalo > 0 then
		UIDogadjaji.Poruka:Fire(("Your backpack is full. %d left behind."):format(nijeStalo), "Upozorenje", 6)
	end
end

Remotes.dogadjaj("Ranac_Nagrada").OnClientEvent:Connect(function(jele: any, _razlog: any, nijeStalo: any)
	if type(jele) ~= "table" then
		return
	end
	for _, j in jele do
		table.insert(cekaJele, j)
		NagradePrikaz.pripremi(j.biom, j.vrsta)
	end
	cekaNijeStalo += if type(nijeStalo) == "number" then nijeStalo else 0
	najavi()
end)

Remotes.dogadjaj("Novcici_Nagrada").OnClientEvent:Connect(function(iznos: any)
	if type(iznos) == "number" and iznos > 0 then
		cekaNovcici += iznos
		najavi()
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
		if RK.faza() == "Noc" then -- ko je još otvarao jele kad je krenula noć: stare nagrade se ne mešaju sa novim
			ceka += 1
			cekaJele, cekaNovcici, cekaNijeStalo = {}, 0, 0
		end
		promena()
	end
end)
promena()
