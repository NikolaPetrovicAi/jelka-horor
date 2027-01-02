--!strict
--[[
	TUTORIJAL – KLIJENT  (LocalScript "Tutorijal" u StarterPlayerScripts.TillDawn.Tutorijal)

	Četiri puta u sekundi pročita stanje igrača i igre, pita TutorijalLogika koji je korak na redu, pa ga pokaže:
	tekst zadatka oko sredine ekrana (Kartica) i strelica ka cilju u svetu (Strelica). Ništa ne odlučuje: napredak piše server.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))
local Remotes = require(Osnova:WaitForChild("Remotes"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KSp = require(TD:WaitForChild("Plac"):WaitForChild("KonfigSpajanja"))
local SpajanjeLogika = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local Inventar = require(Osnova:WaitForChild("Inventar"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local K = require(TD:WaitForChild("Tutorijal"):WaitForChild("KonfigTutorijala"))
local L = require(TD:WaitForChild("Tutorijal"):WaitForChild("TutorijalLogika"))
local smeProbu = require(TD:WaitForChild("Tutorijal"):WaitForChild("SmeProbu"))
local Kartica = require(script.Parent:WaitForChild("Kartica"))
local Strelica = require(script.Parent:WaitForChild("Strelica"))

local LP = Players.LocalPlayer

local pocetniProfil = ProfilKlijent.cekaj()
local proba = smeProbu(LP) -- dugme "Test tutorial" sme da ga pokrene ponovo, pa se petlja ne gasi
if not proba and pocetniProfil.tutorijal[K.KRAJ] and pocetniProfil.tutorijal[K.CUVAR] then
	return -- sve je već naučio
end

local preskocio = false
local rPreskoci = Remotes.dogadjaj("Tutorijal_Preskoci")
local kartica = Kartica.napravi(function()
	preskocio = true
	rPreskoci:FireServer()
end)
Strelica.pokreni()
LP:GetAttributeChangedSignal("TD_TutProba"):Connect(function()
	preskocio = LP:GetAttribute("TD_TutProba") ~= true -- "Stop test" vraća stari profil: bez poruke "Gotovo"
end)

local prompti: { [ProximityPrompt]: boolean } = {} -- pločice "E Open" koje su sada na ekranu
PPS.PromptShown:Connect(function(x)
	prompti[x] = true
end)
PPS.PromptHidden:Connect(function(x)
	prompti[x] = nil
end)

local prozor = false
UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	prozor = ime ~= nil
end)

------------------------------------------------------------------ uloga
local ulogaOd = os.clock()
local cucao = false
local prviPut: { [string]: number } = {} -- korak -> kad je prvi put prikazan u ovoj ulozi
LP:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
	ulogaOd = os.clock()
	cucao = false
	table.clear(prviPut)
end)
LP:GetAttributeChangedSignal("TD_Cucanj"):Connect(function()
	if LP:GetAttribute("TD_Cucanj") == true then
		cucao = true
	end
end)

------------------------------------------------------------------ svet
local function mojePoz(): Vector3?
	local koren = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	return if koren and koren:IsA("BasePart") then koren.Position else nil
end

local function najblizi(delovi: { BasePart }): (Vector3?, number)
	local ja = mojePoz()
	local naj: Vector3?, d = nil, math.huge
	if ja then
		for _, x in delovi do
			local dx = (x.Position - ja).Magnitude
			if dx < d then
				naj, d = x.Position, dx
			end
		end
	end
	return naj, d
end

local function slobodneJele(): { BasePart }
	local t: { BasePart } = {}
	local folder = workspace:FindFirstChild("TillDawn_Jele")
	for _, m in if folder then folder:GetChildren() else {} do
		local koren = m:FindFirstChild("Koren")
		local vadi = m:GetAttribute("TD_Vadi")
		if koren and koren:IsA("BasePart") and (vadi == nil or vadi == LP.UserId) then
			table.insert(t, koren)
		end
	end
	return t
end

-- Novčići u snegu: isti spisak koji crta Novcici.client
local novcici: { Vector3 } = {}
local uzeti: { [number]: boolean } = {}
Remotes.dogadjaj("Novcici_Mesta").OnClientEvent:Connect(function(nova: { Vector3 })
	novcici = table.clone(nova)
	table.clear(uzeti)
end)
Remotes.dogadjaj("Novcici_Jos").OnClientEvent:Connect(function(jos: { Vector3 })
	table.move(jos, 1, #jos, #novcici + 1, novcici)
end)
Remotes.dogadjaj("Novcici_Uzet").OnClientEvent:Connect(function(i: number)
	uzeti[i] = true
end)
local function najbliziNovcic(): Vector3?
	local ja = mojePoz()
	local naj: Vector3?, d = nil, K.NOVCICI_KRUG
	if ja then
		for i, m in novcici do
			local dx = (m - ja).Magnitude
			if dx < d and not uzeti[i] then
				naj, d = m, dx
			end
		end
	end
	return naj
end

-- Delovi mog placa kojima ime počinje sa `ime` i koji prolaze uslov.
local function naPlacu(ime: string, uslov: ((Instance) -> boolean)?): { BasePart }
	local t: { BasePart } = {}
	local placevi = workspace:FindFirstChild("TillDawn_Placevi")
	for _, plac in if placevi then placevi:GetChildren() else {} do
		local f = if plac:GetAttribute("TD_Vlasnik") == LP.UserId then plac:FindFirstChild("Skriv") else nil
		for _, x in if f then f:GetChildren() else {} do
			if string.sub(x.Name, 1, #ime) ~= ime or (uslov and not uslov(x)) then
				continue
			end
			local deo = if x:IsA("Model") then x.PrimaryPart elseif x:IsA("BasePart") then x else nil
			if deo then
				table.insert(t, deo)
			end
		end
	end
	return t
end

-- korak -> tačka iznad cilja
local function ciljKoraka(korak: string?): Vector3?
	local poz: Vector3?, iznad = nil, 0
	if korak == "Otvori" then
		poz, iznad = najblizi(naPlacu("Bina_", function(m)
			return m:GetAttribute("TD_JelaId") ~= nil
		end)), 6
	elseif korak == "Powerup" then
		poz, iznad = najblizi(naPlacu("Polica")), 2
	elseif korak == "Spoji" then
		poz, iznad = najblizi(naPlacu("Mesto_", function(m)
			return m:GetAttribute("TD_Stanje") == "Prazno"
		end)), 3
	elseif korak == "Nadji" then
		poz, iznad = najblizi(slobodneJele()), 8
	elseif korak == "Novcici" then
		poz, iznad = najbliziNovcic(), 2
	end
	return if poz then poz + Vector3.new(0, iznad, 0) else nil
end

------------------------------------------------------------------ stanje
local function uTorbi(): number
	local t = LP:GetAttribute("TD_RundaJele")
	return if type(t) == "string" and t ~= "" then #string.split(t, ",") else 0
end

local function birajPowerup(p: Tipovi.ProfilPregled): boolean
	if p.izabraniPowerup then
		return false
	end
	for id in p.powerupi do
		local x = KP.powerup(id)
		if x and x.strana == "Tragac" then
			return true
		end
	end
	return false
end

local function stanje(p: Tipovi.ProfilPregled): L.Stanje
	local uloga = RK.uloga()
	local max = LP:GetAttribute("TD_RundaMax")
	local jele: { BasePart } = if uloga == "Tragac" then slobodneJele() else {}
	local _, d = najblizi(jele)
	local od: { [string]: number } = {}
	for k, t in prviPut do
		od[k] = os.clock() - t
	end
	local novcica = LP:GetAttribute("TD_RundaNovcici")
	return {
		tutorijal = p.tutorijal,
		uloga = uloga,
		faza = RK.faza(),
		aktivan = LP:GetAttribute("TD_Stanje") == "Aktivan",
		uTorbi = uTorbi(),
		moze = #jele > 0 and type(max) == "number" and max > 0,
		bliziJele = d <= K.BLIZU_JELE,
		novcica = if type(novcica) == "number" then novcica else 0,
		imaNovcica = uloga == "Tragac" and najbliziNovcic() ~= nil,
		cucao = cucao,
		od = od,
		uUlozi = os.clock() - ulogaOd,
		jelaURancu = #p.ranac > 0,
		imaPar = p.tutorijal[KSp.KLJUC_PRVO] ~= true and Inventar.slobodnoMesto(p :: any) ~= nil and #SpajanjeLogika.ponude(p.ranac) > 0,
		birajPowerup = birajPowerup(p),
		glasao = (LP:GetAttribute("TD_Glas") or "") ~= "",
		preskace = LP:GetAttribute("TD_Preskace") == true,
	}
end

local function uredjaj(): string
	local zadnji = UIS:GetLastInputType()
	if string.sub(zadnji.Name, 1, 7) == "Gamepad" then
		return "Gamepad"
	end
	return if UIS.TouchEnabled and not UIS.KeyboardEnabled then "Dodir" else "Tastatura"
end

------------------------------------------------------------------ petlja
local prosli: string? = nil
local gotovoDo = 0
local bioKraj = pocetniProfil.tutorijal[K.KRAJ] == true

local function osvezi(p: Tipovi.ProfilPregled)
	if bioKraj and not p.tutorijal[K.KRAJ] then -- proba je počela iz početka
		bioKraj, preskocio, prosli, gotovoDo = false, false, nil, 0
	end
	if not bioKraj and p.tutorijal[K.KRAJ] then
		bioKraj = true
		gotovoDo = if preskocio then 0 else os.clock() + K.GOTOVO
	end
	local korak = if os.clock() < gotovoDo and not RK.uRundi() then "Gotovo" else L.korak(stanje(p))
	-- dok se jela otvara ili dok ga čuvar odnosi, ekran je zauzet
	local zauzet = LP:GetAttribute("TD_Otvara") == true or LP:GetAttribute("TD_Uhvacen") == true
	local prompt = next(prompti) ~= nil
	kartica.podigni(prompt)
	if zauzet then
		kartica.prikazi(nil, "", false)
		Strelica.cilj(nil)
		return
	end
	if korak and not prozor and not kartica.pokriven() then
		local naslov, opis = L.tekst(korak, uredjaj())
		kartica.prikazi(naslov, opis, L.uradjen(prosli, korak))
		prviPut[korak] = prviPut[korak] or os.clock()
	else
		kartica.prikazi(nil, "", false)
	end
	kartica.preskakanje(not bioKraj)
	prosli = korak
	Strelica.cilj(if prozor or prompt then nil else ciljKoraka(korak))
end

while true do
	local p = ProfilKlijent.pregled()
	if p then
		local gotov = p.tutorijal[K.KRAJ] and p.tutorijal[K.CUVAR]
		if not (gotov and bioKraj) or os.clock() < gotovoDo then
			osvezi(p)
		else
			kartica.prikazi(nil, "", false)
			Strelica.cilj(nil)
			if not proba then
				break
			end
		end
	end
	task.wait(0.25)
end
