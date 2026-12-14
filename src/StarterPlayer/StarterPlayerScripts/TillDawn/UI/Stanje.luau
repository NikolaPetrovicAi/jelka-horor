--!strict
--[[
	STANJE  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — jedan izvor podataka za ceo UI

	Pravi podaci: ProfilKlijent (server) + atributi. Demo (samo Studio) može da ubaci lažni pregled
	sa Stanje.postaviLazni(pregled); UI ne zna razliku.
]]

local RS = game:GetService("ReplicatedStorage")
local Osnova = RS:WaitForChild("TillDawn"):WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))

type ProfilPregled = Tipovi.ProfilPregled

local M = {}
M.Promenjen = Signal.novi() -- (pregled: ProfilPregled)

local pravi: ProfilPregled? = nil
local lazni: ProfilPregled? = nil

function M.pregled(): ProfilPregled?
	return lazni or pravi
end

function M.jeLazno(): boolean
	return lazni ~= nil
end

function M.postaviLazni(p: ProfilPregled?)
	lazni = p
	local sad = M.pregled()
	if sad then
		M.Promenjen:Fire(sad)
	end
end

function M.pokreni()
	ProfilKlijent.Promenjen:Connect(function(p: ProfilPregled)
		pravi = p
		if not lazni then
			M.Promenjen:Fire(p)
		end
	end)
	task.spawn(function()
		local p = ProfilKlijent.pregled()
		if p and not pravi then
			pravi = p
			if not lazni then
				M.Promenjen:Fire(p)
			end
		end
	end)
end

return M
