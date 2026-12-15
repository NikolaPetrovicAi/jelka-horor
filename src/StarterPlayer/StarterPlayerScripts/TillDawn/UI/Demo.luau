--!strict
--[[
	DEMO  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — SAMO U STUDIJU

	Lažni podaci da se ceo UI proba pre nego što T4/T5/T7/T10 postoje. Dugme "UI demo" dole levo
	otvara spisak: dan/noć, lažni profil, Keep/Sell, čuvar, hvatanje, poruke.
	Prave jele za probu nošenja pravi server (T6 JeleSuma.stvoriProbu), ne ovaj demo.
	Sve je lokalno na klijentu (server ništa ne zna, ništa se ne čuva). U objavljenoj igri se ne pokreće.
	Kad prava tema postoji, demo je ne dira (npr. ako postoji T5 Nosenje, ne glumi nošenje).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local KonfigCiklusa = require(Osnova:WaitForChild("KonfigCiklusa"))
local Kompas = require(TD:WaitForChild("UI"):WaitForChild("Kompas"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))

local Stil = require(script.Parent:WaitForChild("Stil"))
local Stanje = require(script.Parent:WaitForChild("Stanje"))
local Poruke = require(script.Parent:WaitForChild("Poruke"))
local KeepSell = require(script.Parent:WaitForChild("KeepSell"))
local KompasPrikaz = require(script.Parent:WaitForChild("KompasPrikaz"))
local Hvatanje = require(script.Parent:WaitForChild("Hvatanje"))

local LP = Players.LocalPlayer

local M = {}

local function imaTemu(ime: string): boolean
	return TD:FindFirstChild(ime) ~= nil
end

local function lazniProfil()
	local kol = {}
	local gaj = {}
	local i = 0
	for _, id in { "Blatnjava", "Suva", "Sisarkasta", "Gljivarka", "Ukleta", "Senka" } do
		i += 1
		kol[id] = { prvi = os.time(), broj = 4 - math.min(i, 3), bound = if id == "Gljivarka" then 1 else 0 }
		gaj[tostring(i)] = { uid = "DEMO_" .. id, vrsta = id, bound = id == "Gljivarka", posadjena = os.time() }
	end
	Stanje.postaviLazni({
		pare = 12500,
		brojSlotova = 8,
		gaj = gaj,
		kolekcija = kol,
		kupljeno = {},
		oprema = {},
		opremljeno = {},
		dubina = { Sever = 2 },
		statistika = { noci = 3, uhvacen = 1, odbranjeno = 0, prodato = 2 },
		tutorijal = {},
	} :: any)
	local p = LP:GetAttribute("Pare")
	LP:SetAttribute("Pare", (if type(p) == "number" then p else 0) + 12345)
end

local demoCiklus = false
local function laznaFaza(faza: string, sekundi: number)
	demoCiklus = true
	TD:SetAttribute("Faza", faza)
	TD:SetAttribute("FazaKraj", workspace:GetServerTimeNow() + sekundi)
	if faza == "Noc" then
		local n = TD:GetAttribute("BrojNoci")
		TD:SetAttribute("BrojNoci", (if type(n) == "number" then n else 0) + 1)
	end
end

local cuvarDo = 0
local function lazniCuvar()
	cuvarDo = os.clock() + 12
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() < cuvarDo do
			local lik = LP.Character
			local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
			if koren then
				-- čuvar kruži oko igrača (60 studova), da se vidi kako strelica prati
				local a = (os.clock() - t0) * 0.5
				local cilj = koren.Position + Vector3.new(math.sin(a) * 60, 0, -math.cos(a) * 60)
				KompasPrikaz.postavi("The Listener", Kompas.svetskiUgao(koren.Position, cilj))
			end
			task.wait(0.2)
		end
		KompasPrikaz.postavi(nil, nil)
	end)
end

function M.pokreni(gui: ScreenGui)
	if not RunService:IsStudio() then
		return
	end

	-- KeepSell: demo uid se ne šalje serveru
	local pravoSlanje = KeepSell.posalji
	KeepSell.posalji = function(uid: string, izbor: string)
		if string.sub(uid, 1, 5) == "DEMO_" then
			Poruke.prikazi("Demo: you chose " .. izbor .. ".", if izbor == "Keep" then "Nagrada" else "Info", 3)
		else
			pravoSlanje(uid, izbor)
		end
	end

	-- dok T5 ne postoji, glumi čučanj / fenjer lokalno (samo atributi)
	UIDogadjaji.Crouch:Connect(function(cuci: boolean)
		if not imaTemu("Nosenje") then
			LP:SetAttribute("TD_Cucanj", cuci)
		end
	end)
	UIDogadjaji.Lantern:Connect(function(upaljen: boolean)
		if not imaTemu("Nosenje") then
			LP:SetAttribute("TD_Fenjer", upaljen)
		end
	end)

	-- lažni ciklus se sam vrti dok je uključen (dan 2 min / noć 6 min, kao KonfigCiklusa)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local kraj = TD:GetAttribute("FazaKraj")
			if demoCiklus and type(kraj) == "number" and workspace:GetServerTimeNow() >= kraj then
				if TD:GetAttribute("Faza") == "Noc" then
					laznaFaza("Dan", KonfigCiklusa.DAN_SEKUNDI)
				else
					laznaFaza("Noc", KonfigCiklusa.NOC_SEKUNDI)
				end
			end
		end
	end)

	------------------------------------------------------------------ panel
	local g = Stil.napravi("ScreenGui", { Name = "TillDawn_UIDemo", ResetOnSpawn = false, DisplayOrder = 40 }, gui.Parent) :: ScreenGui
	local otvori = Stil.dugme({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(96, 32),
		Text = "UI demo",
		TextSize = 15,
	}, g)
	local panel = Stil.ploca({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 116, 0.5, 0),
		Size = UDim2.fromOffset(210, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, g)
	Stil.napravi("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	Stil.napravi("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
	}, panel)
	Stil.dodajSkalu(g, nil, true) -- demo ostaje običan (samo Studio)

	local redni = 0
	local function stavka(tekst: string, fn: () -> ())
		redni += 1
		local d = Stil.dugme({ Size = UDim2.new(1, 0, 0, 30), Text = tekst, TextSize = 14, LayoutOrder = redni }, panel)
		d.Activated:Connect(function()
			fn()
		end)
	end
	stavka("Day (20 s left)", function()
		laznaFaza("Dan", KonfigCiklusa.SUMRAK_SEKUNDI + 5)
	end)
	stavka("Night (6 min)", function()
		laznaFaza("Noc", KonfigCiklusa.NOC_SEKUNDI)
	end)
	stavka("Fake profile + money", lazniProfil)
	stavka("Keep / Sell", function()
		KeepSell.pitaj("DEMO_" .. tostring(os.clock()), "Senka", "The Listener", 20)
	end)
	stavka("Guardian compass (12 s)", lazniCuvar)
	stavka("Caught", function()
		Hvatanje.prikazi("The Listener")
	end)
	stavka("Messages", function()
		Poruke.prikazi("Welcome to Till Dawn.", "Info")
		Poruke.prikazi("Something is listening nearby...", "Upozorenje")
		Poruke.prikazi("Alex found an Elder Fir!", "Server")
		Poruke.prikazi("Your Glowcap Fir is now Bound!", "Nagrada")
	end)
	stavka("Clear fake data", function()
		Stanje.postaviLazni(nil)
		demoCiklus = false
		cuvarDo = 0
		KompasPrikaz.postavi(nil, nil)
	end)
	otvori.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
end

return M
