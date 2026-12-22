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
-- f:Invoke("v2", plr)        -> sažetak šeme v2 (verzija, ranac, mesta, powerupi, skinovi + nasleđena polja)
-- f:Invoke("v2Primer", plr)  -> doda 2 jele na mesto 1 (60 s), 1 jelu u ranac, powerup, skin, pity, brojacCuvar+1
if game:GetService("RunService"):IsStudio() then
	local Osnova = game:GetService("ReplicatedStorage"):WaitForChild("TillDawn"):WaitForChild("Osnova")
	local Inventar = require(Osnova:WaitForChild("Inventar"))
	local HttpService = game:GetService("HttpService")
	local function prebroj(t: { [any]: any }): number
		local n = 0
		for _ in t do
			n += 1
		end
		return n
	end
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
		elseif op == "v2" then
			local p = Profili.dohvati(igrac)
			if not p then
				return nil
			end
			local m1 = p.mesta["1"]
			return {
				verzija = p.verzija,
				ranac = #p.ranac,
				brojMesta = p.brojMesta,
				mesta = prebroj(p.mesta),
				mesto1Preostalo = if m1 then math.max(0, m1.kraj - os.time()) else nil,
				powerupi = prebroj(p.powerupi),
				izabraniPowerup = p.izabraniPowerup,
				skinovi = prebroj(p.skinovi.posedovani),
				pity = prebroj(p.pity),
				brojacCuvar = p.brojacCuvar,
				pare = p.pare,
				gaj = prebroj(p.gaj),
				kolekcija = prebroj(p.kolekcija),
				kupljeno = prebroj(p.kupljeno),
				prviUlazak = p.prviUlazak,
			}
		elseif op == "v2Primer" then
			local rezultat = {}
			Profili.izmeni(igrac, function(p)
				local sada = os.time()
				local a = Inventar.novaJela(HttpService:GenerateGUID(false), "Tragac", "Sever", 1)
				local b = Inventar.novaJela(HttpService:GenerateGUID(false), "Tragac", "Jug", 1)
				local c = Inventar.novaJela(HttpService:GenerateGUID(false), "Skin", "Zapad", 2)
				if a and b and c then
					Inventar.dodajJelu(p, a)
					Inventar.dodajJelu(p, b)
					Inventar.dodajJelu(p, c)
					local n = Inventar.slobodnoMesto(p)
					rezultat.mesto = if n then select(1, Inventar.staviNaMesto(p, n, a.id, b.id, sada, 60)) else false
				end
				rezultat.powerup = Inventar.dodajPowerup(p, "TestPowerup", 3)
				Inventar.izaberiPowerup(p, "TestPowerup")
				Inventar.dodajSkin(p, "TestLantern")
				rezultat.skin = Inventar.obuci(p, "Fenjer", "TestLantern")
				Inventar.povecajPity(p, "Skin_Legendary")
				p.brojacCuvar += 1
			end)
			return rezultat
		end
		return nil
	end
	f.Parent = game:GetService("ServerStorage")
end
