--[[
	OSNOVA  (Script "Osnova" u ServerScriptService.TillDawn.Osnova)

	Pokreće osnovu Till Dawn: pravi sve remote-ove (ReplicatedStorage.TillDawn.Remotes) i
	sistem profila (DataStore). Ostale niti NE treba da menjaju ovu skriptu; svoje module pokreću
	sopstvenim <Tema>.server.luau (vidi docs/API_UGOVOR.md).
]]

local RemotesServer = require(script.Parent:WaitForChild("RemotesServer"))
local Profili = require(script.Parent:WaitForChild("Profili"))

RemotesServer.pokreni()
Profili.pokreni()

-- Ciklus (T4) postavlja ove atribute; dok T4 ne postoji, bar postoji početno stanje za UI.
local td = game:GetService("ReplicatedStorage"):WaitForChild("TillDawn")
if td:GetAttribute("Faza") == nil then
	td:SetAttribute("Faza", "Dan")
	td:SetAttribute("FazaKraj", 0)
	td:SetAttribute("BrojNoci", 0)
end
