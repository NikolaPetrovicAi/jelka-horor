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

-- Samo u Studiju: test kuka za probe preko Command Bar-a / MCP-a (pravi server nema ovo).
-- local f = game.ServerStorage.TillDawn_TestProfil
-- f:Invoke("stanje", plr)  -> { pare, offline, ucitan }
-- f:Invoke("dodajPare", plr, 777) / f:Invoke("oduzmiPare", plr, 777) / f:Invoke("sacuvaj", plr)
if game:GetService("RunService"):IsStudio() then
	local f = Instance.new("BindableFunction")
	f.Name = "TillDawn_TestProfil"
	f.OnInvoke = function(op: string, igrac: Player, iznos: number?)
		if op == "stanje" then
			local p = Profili.dohvati(igrac)
			return { pare = p and p.pare, offline = Profili.offlineSekundi(igrac), ucitan = p ~= nil }
		elseif op == "dodajPare" then
			return Profili.dodajPare(igrac, iznos or 0, "Test")
		elseif op == "oduzmiPare" then
			return Profili.oduzmiPare(igrac, iznos or 0, "Test")
		elseif op == "sacuvaj" then
			Profili.sacuvajSada(igrac)
			return true
		end
		return nil
	end
	f.Parent = game:GetService("ServerStorage")
end
