--!strict
--[[
	CIKLUS  (ModuleScript "Ciklus" u ServerScriptService.TillDawn.Ciklus)  – nit T4

	Dan i noć za Till Dawn, varijanta C (dan 2 min, noć 6 min; brojke u Osnova.KonfigCiklusa).
	Server je jedini sat. Klijenti čitaju atribute na ReplicatedStorage.TillDawn:
	  Faza      "Dan" | "Noc"
	  FazaKraj  workspace:GetServerTimeNow() kad se faza završava
	  BrojNoci  broj trenutne (ili poslednje) noći
	Svetlo i maglu menja klijent (StarterPlayerScripts.TillDawn.Ciklus.Svetlo) iz tih atributa.

	API (docs/API_UGOVOR.md, sekcija 5, T4):
	  Ciklus.faza() -> "Dan" | "Noc"      Ciklus.jeDan() -> boolean
	  Ciklus.preostalo() -> sekundi        Ciklus.brojNoci() -> number
	  Signali: Sumrak(), Noc(brojNoci), PredZoru(), Zora(brojNoci), Dan()
	    Zora se okida DOK je faza još "Noc" (T11 tu dodeljuje Bound), tek posle nje počinje Dan.
	    Slušaoci rade u task.spawn: do prvog yield-a vide "Noc", posle mogu videti "Dan".
	  Ciklus.preskoci()  samo u Studiju: odmah sledeća faza.
	    Iz Studija u toku Play: ReplicatedStorage.TillDawn atribut Ciklus_Preskoci = true
	    (server ga vraća na false), ili u Command Bar-u (Server):
	    require(game.ServerScriptService.TillDawn.Ciklus.Ciklus).preskoci()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = ReplicatedStorage:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local K = require(Osnova:WaitForChild("KonfigCiklusa"))
local Logika = require(TD:WaitForChild("Ciklus"):WaitForChild("CiklusLogika"))

type Faza = Logika.Faza

local Ciklus = {}

Ciklus.Sumrak = Signal.novi()
Ciklus.Noc = Signal.novi()
Ciklus.PredZoru = Signal.novi()
Ciklus.Zora = Signal.novi()
Ciklus.Dan = Signal.novi()

local function sada(): number
	return workspace:GetServerTimeNow()
end

-- interno stanje (napred) i javno stanje (ono što vide API i atributi)
local stanje: Logika.Stanje = Logika.pocetno(K, sada())
local javno = { faza = stanje.faza :: Faza, kraj = stanje.kraj, brojNoci = stanje.brojNoci }
local pokrenut = false

function Ciklus.faza(): Faza
	return javno.faza
end

function Ciklus.jeDan(): boolean
	return javno.faza == "Dan"
end

function Ciklus.preostalo(): number
	return math.max(0, javno.kraj - sada())
end

function Ciklus.brojNoci(): number
	return javno.brojNoci
end

local function upisiAtribute()
	TD:SetAttribute("Faza", javno.faza)
	TD:SetAttribute("FazaKraj", javno.kraj)
	TD:SetAttribute("BrojNoci", javno.brojNoci)
end

local function obradi()
	for _, d in Logika.korak(stanje, sada(), K) do
		if d.ime == "Sumrak" then
			Ciklus.Sumrak:Fire()
		elseif d.ime == "PredZoru" then
			Ciklus.PredZoru:Fire()
		elseif d.ime == "Zora" then
			Ciklus.Zora:Fire(d.brojNoci)
		elseif d.ime == "Noc" or d.ime == "Dan" then
			javno.faza = d.ime :: Faza
			javno.kraj = d.kraj or stanje.kraj
			javno.brojNoci = d.brojNoci
			upisiAtribute()
			if d.ime == "Noc" then
				Ciklus.Noc:Fire(d.brojNoci)
			else
				Ciklus.Dan:Fire()
			end
		end
	end
end

function Ciklus.preskoci()
	if not RunService:IsStudio() then
		warn("[Ciklus] preskoci() radi samo u Studiju")
		return
	end
	if not pokrenut then
		return
	end
	Logika.preskoci(stanje, sada())
	obradi()
end

function Ciklus.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	stanje = Logika.pocetno(K, sada())
	javno = { faza = stanje.faza, kraj = stanje.kraj, brojNoci = stanje.brojNoci }
	upisiAtribute()
	if javno.faza == "Noc" then
		Ciklus.Noc:Fire(javno.brojNoci)
	else
		Ciklus.Dan:Fire()
	end

	if RunService:IsStudio() then
		TD:SetAttribute("Ciklus_Preskoci", false)
		TD:GetAttributeChangedSignal("Ciklus_Preskoci"):Connect(function()
			if TD:GetAttribute("Ciklus_Preskoci") == true then
				TD:SetAttribute("Ciklus_Preskoci", false)
				Ciklus.preskoci()
			end
		end)
	end

	task.spawn(function()
		while true do
			obradi()
			-- najviše 0,5 s čekanja (jeftino), da preskoci i zastoji ne kasne
			task.wait(math.clamp(Logika.sledeciTrenutak(stanje, K) - sada(), 0.03, 0.5))
		end
	end)
end

return Ciklus
