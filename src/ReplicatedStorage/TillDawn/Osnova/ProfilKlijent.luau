--!strict
--[[
	PROFIL KLIJENT  (ModuleScript "ProfilKlijent" u ReplicatedStorage.TillDawn.Osnova) — samo klijent

	Poslednji pregled profila koji je server poslao (Remotes "Profil_Stanje"). Samo za prikaz (UI):
	klijent NIKAD ne odlučuje o parama, jelama ni kupovini.

	  local ProfilKlijent = require(RS.TillDawn.Osnova.ProfilKlijent)
	  ProfilKlijent.pregled() -> ProfilPregled?       -- nil dok server ne pošalje
	  ProfilKlijent.cekaj() -> ProfilPregled           -- čeka prvi pregled
	  ProfilKlijent.Promenjen:Connect(function(pregled) ... end)
]]

local Tipovi = require(script.Parent.Tipovi)
local Signal = require(script.Parent.Signal)
local Remotes = require(script.Parent.Remotes)

type ProfilPregled = Tipovi.ProfilPregled

local M = {}
M.Promenjen = Signal.novi()

local poslednji: ProfilPregled? = nil
local pokrenut = false

local function primi(p: any)
	if type(p) ~= "table" then
		return
	end
	poslednji = p :: ProfilPregled
	M.Promenjen:Fire(p)
end

local function pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	Remotes.dogadjaj("Profil_Stanje").OnClientEvent:Connect(primi)
	task.spawn(function()
		if poslednji == nil then
			local ok, p = pcall(function()
				return Remotes.funkcija("Profil_Zahtev"):InvokeServer()
			end)
			if ok and poslednji == nil then
				primi(p)
			end
		end
	end)
end

function M.pregled(): ProfilPregled?
	pokreni()
	return poslednji
end

function M.cekaj(): ProfilPregled
	pokreni()
	while poslednji == nil do
		M.Promenjen:Wait()
	end
	return poslednji :: ProfilPregled
end

return M
