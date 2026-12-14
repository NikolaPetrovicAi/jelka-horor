--!strict
--[[
	PLAC KLIJENT  (ModuleScript "PlacKlijent" u ReplicatedStorage.TillDawn.Plac) — nit T7, samo klijent

	Veza između klijentske skripte placa (T7) i UI-ja (T8):
	  PlacKlijent.PeddlerOtvoren:Connect(function() ... end)   -- igrač je kod Peddlera pritisnuo "Sell":
	                                                            -- T8 otvara listu jela iz ProfilKlijent.pregled().gaj
	                                                            -- i šalje Remotes "Plac_Prodaj"(uid)
	  PlacKlijent.rezervniUI() -> boolean                      -- true dok T8 UI ne postoji (ReplicatedStorage.TillDawn.UI):
	                                                            -- tada T7 sam pokazuje jednostavne prozore Keep/Sell i Peddler
]]

local Signal = require(script.Parent.Parent.Osnova.Signal)

local M = {}

M.PeddlerOtvoren = Signal.novi()

function M.rezervniUI(): boolean
	return script.Parent.Parent:FindFirstChild("UI") == nil
end

return M
