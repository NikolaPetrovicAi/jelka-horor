--!strict
--[[
	POWERUPI  (ModuleScript "Powerupi" u ServerScriptService.TillDawn.Powerupi) — powerupi u rundi, samo server

	Na početku runde svako ponese jedan powerup za svoju ulogu (izbor iz kolibe: profil.izabraniPowerup / izabraniCuvar).
	Aktivni: igrač pritisne dugme (remote Powerup_Upotrebi), server proveri sve i pusti efekat (EfektiTragaca, EfektiCuvara).
	  Pritisak troši jednu upotrebu iz profila TEK kad efekat uspe. U rundi najviše onoliko koliko ima ostalo na jednom komadu.
	Pasivni: radi celu rundu, jedna upotreba se troši kad se runda završi za tog igrača (zora, ispao, izašao).
	Niko ne dobija poruku da je neko upotrebio powerup. Botovi ih nemaju. Brojke: KonfigEfekata, spisak: KonfigPowerupa.

	API:
	  Powerupi.pokreni()
	  Powerupi.upotrebi(igrac, smer: any) -> boolean
	  Powerupi.stanje(igrac) -> PowerupLogika.Stanje?
	Signal: Powerupi.Upotrebljen(igrac, id)          (statistika, ciljevi)
	Atributi igrača (čita samo njegovo dugme): TD_PU (id), TD_PU_Ostalo, TD_PU_Do, TD_PU_Spreman (GetServerTimeNow)

	Studio: igrac:SetAttribute("TD_ProbaPowerup", "<id>") sa servera -> dobije taj powerup odmah, bez profila i bez trošenja.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Inventar = require(Osnova:WaitForChild("Inventar"))
local Deljeno = TD:WaitForChild("Powerupi")
local KP = require(Deljeno:WaitForChild("KonfigPowerupa"))
local K = require(Deljeno:WaitForChild("KonfigEfekata"))
local L = require(Deljeno:WaitForChild("PowerupLogika"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local TDS = SSS:WaitForChild("TillDawn")
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Profili = require(TDS:WaitForChild("Osnova"):WaitForChild("Profili"))
local Buka = require(TDS:WaitForChild("Buka"):WaitForChild("Buka"))
local Skrivanje = require(TDS:WaitForChild("Skrivanje"):WaitForChild("Skrivanje"))
local Cuvar = require(TDS:WaitForChild("Cuvar"):WaitForChild("Cuvar"))
local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda"))
local Radnje = require(script.Parent:WaitForChild("Radnje"))
local Tragaci = require(script.Parent:WaitForChild("EfektiTragaca"))
local Cuvari = require(script.Parent:WaitForChild("EfektiCuvara"))

local M = {}
M.Upotrebljen = Signal.novi()

type Nosi = L.Stanje & { strana: string, proba: boolean, uToku: boolean }
local nosi: { [Player]: Nosi } = {}

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function pasivni(id: string): any
	return Tragaci.pasivni[id] or Cuvari.pasivni[id]
end

local function atributi(igrac: Player, n: Nosi?)
	igrac:SetAttribute("TD_PU", if n then n.id else nil)
	igrac:SetAttribute("TD_PU_Ostalo", if n then n.ostalo else nil)
	igrac:SetAttribute("TD_PU_Do", if n then n.do_ else nil)
	igrac:SetAttribute("TD_PU_Spreman", if n then n.spreman else nil)
end

local function potrosi(igrac: Player, n: Nosi)
	if n.proba then
		return
	end
	local p = KP.powerup(n.id) :: KP.Powerup
	Profili.izmeni(igrac, function(prof: any)
		Inventar.upotrebiPowerup(prof, n.id, p.upotrebe)
	end)
end

------------------------------------------------------------------ početak i kraj za jednog igrača
local function daj(igrac: Player, id: string, ostalo: number, proba: boolean)
	local p = KP.powerup(id) :: KP.Powerup
	local C = K.EFEKTI[id] or {}
	local n: Nosi = {
		id = id,
		pasivni = p.pasivni,
		ostalo = math.min(ostalo, C.najvise or math.huge),
		do_ = 0,
		spreman = 0,
		strana = p.strana,
		proba = proba,
		uToku = false,
	}
	nosi[igrac] = n
	if p.pasivni then
		local e = pasivni(id)
		if e then
			e.pocni(igrac)
		end
	end
	atributi(igrac, n)
end

-- Runda je gotova za ovog igrača. Neiskorišćeni pritisci ostaju, pasivni se troši.
local function zavrsi(igrac: Player)
	local n = nosi[igrac]
	if not n then
		return
	end
	nosi[igrac] = nil
	Radnje.prekiniVlasnika(igrac)
	if n.pasivni then
		local e = pasivni(n.id)
		if e then
			e.zavrsi(igrac)
		end
		potrosi(igrac, n)
	end
	if n.id == "LongReach" then
		Cuvar.sledeciDomet(igrac, 1)
	end
	atributi(igrac, nil)
end

local function pocetak(igrac: Player, strana: string)
	zavrsi(igrac)
	local prof: any = Profili.dohvati(igrac)
	if not prof then
		return
	end
	local id = if strana == "Cuvar" then prof.izabraniCuvar else prof.izabraniPowerup
	local p = KP.powerup(id)
	local s = p and prof.powerupi[p.id]
	if p and s and p.strana == strana and s.upotrebe > 0 then
		daj(igrac, p.id, s.upotrebe, false)
	end
end

local function krajRunde()
	for igrac in table.clone(nosi) do
		zavrsi(igrac)
	end
	Radnje.prekiniSve()
	Tragaci.ocisti()
	Cuvari.ocisti()
end

------------------------------------------------------------------ upotreba
local function sme(igrac: Player, n: Nosi): boolean
	if not n.proba then
		local f = Runda.faza()
		if (f ~= "Noc" and f ~= "Svitanje") or Runda.uloga(igrac) ~= n.strana then
			return false
		end
	end
	local lik = igrac.Character
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or not Radnje.koren(igrac) then
		return false
	end
	if n.strana == "Cuvar" then
		if lik and lik:GetAttribute("TD_Juri") == true then
			return false
		end
		local d = igrac:GetAttribute("TD_CuvarStojiDo")
		return Cuvar.jeCuvar(igrac) and not (type(d) == "number" and d > sada()) -- omamljen ili promašio: čeka
	end
	return igrac:GetAttribute("TD_Stanje") == "Aktivan"
end

function M.upotrebi(igrac: Player, vSmer: any): boolean
	local n = nosi[igrac]
	if not n or n.uToku or not sme(igrac, n) then
		return false
	end
	local t = sada()
	if t < n.do_ and Cuvari.opet[n.id] then
		n.do_ = t
		Cuvari.opet[n.id](igrac)
		n.spreman = t + (K.EFEKTI[n.id].hladjenje or K.HLADJENJE)
		atributi(igrac, n)
		return true
	end
	if L.razlog(n, t) then
		return false
	end
	-- Long Reach čeka hvatanje, nema šta da se pritisne dok čeka
	if n.id == "LongReach" and igrac:GetAttribute("TD_CuvarDomet") ~= nil then
		return false
	end
	local efekat = Tragaci.efekti[n.id] or Cuvari.efekti[n.id]
	if not efekat then
		return false
	end
	local pogled = (Radnje.koren(igrac) :: BasePart).CFrame.LookVector
	local jeV = typeof(vSmer) == "Vector3"
	local x, z = L.smer(if jeV then vSmer.X else nil, if jeV then vSmer.Z else nil, pogled.X, pogled.Z)

	n.uToku = true
	local ok, razlog = pcall(efekat, igrac, Vector3.new(x, 0, z))
	n.uToku = false
	if not ok then
		warn(("[TillDawn Powerupi] %s: %s"):format(n.id, tostring(razlog)))
		return false
	end
	if razlog then
		RemotesServer.poruka(igrac, razlog, "Info", 3)
		return false
	end
	if nosi[igrac] ~= n then
		return false -- runda se završila dok je efekat kretao
	end
	local C = K.EFEKTI[n.id]
	n.ostalo -= 1
	n.do_ = t + (C.traje or 0)
	n.spreman = n.do_ + (C.hladjenje or K.HLADJENJE)
	potrosi(igrac, n)
	atributi(igrac, n)
	M.Upotrebljen:Fire(igrac, n.id)
	return true
end

function M.stanje(igrac: Player): L.Stanje?
	return nosi[igrac]
end

-- Last Breath (Skrivanje.izmakni)
local function izmakni(igrac: Player, _cuvar: Player?): boolean
	local n = nosi[igrac]
	if not n or n.id ~= "LastBreath" or n.ostalo <= 0 or not Tragaci.izmakni(igrac) then
		return false
	end
	n.ostalo = 0
	atributi(igrac, n)
	return true
end

------------------------------------------------------------------ igrači
local function prati(igrac: Player)
	igrac:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
		local n = nosi[igrac]
		if n and not n.proba and igrac:GetAttribute("TD_Uloga") ~= n.strana then
			zavrsi(igrac)
		end
	end)
	igrac:GetAttributeChangedSignal("TD_Stanje"):Connect(function()
		if igrac:GetAttribute("TD_Stanje") ~= "Aktivan" then
			Radnje.prekiniVlasnika(igrac) -- oboren: njegovi efekti prestaju
		end
	end)
	if RunService:IsStudio() then
		igrac:GetAttributeChangedSignal("TD_ProbaPowerup"):Connect(function()
			local id = igrac:GetAttribute("TD_ProbaPowerup")
			zavrsi(igrac)
			if KP.powerup(id) then
				daj(igrac, id :: any, 99, true)
			end
		end)
	end
end

local pokrenut = false
function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	Buka.filter = function(poz: Vector3, jacina: number, izvor: Player?, vrsta: string?): (Vector3?, number, Player?)
		local p, j, i = Tragaci.filter(poz, jacina, izvor, vrsta)
		if p then
			j = Cuvari.poboljsajSluh(p, j, vrsta)
		end
		return p, j, i
	end
	Skrivanje.izmakni = izmakni

	RemotesServer.slusaj("Powerup_Upotrebi", M.upotrebi :: any, { poSekundi = 4, rafal = 4 })

	for _, p in Players:GetPlayers() do
		prati(p)
	end
	Players.PlayerAdded:Connect(prati)
	Players.PlayerRemoving:Connect(function(p)
		zavrsi(p)
		Radnje.prekiniVlasnika(p)
	end)
	-- izašao usred runde: pasivni se troši pre poslednjeg čuvanja
	Profili.preIzlaska(function(igrac: Player, prof: any)
		local n = nosi[igrac]
		if n and n.pasivni and not n.proba then
			nosi[igrac] = nil
			local e = pasivni(n.id)
			if e then
				e.zavrsi(igrac)
			end
			Inventar.upotrebiPowerup(prof, n.id, (KP.powerup(n.id) :: KP.Powerup).upotrebe)
		end
	end)

	Runda.Pocela:Connect(function(_biom: string, cuvar: Player?, tragaci: { Player })
		krajRunde()
		if cuvar and not Ucesnici.jeBot(cuvar) then
			pocetak(cuvar, "Cuvar")
		end
		for _, p in tragaci do
			if not Ucesnici.jeBot(p) then
				pocetak(p, "Tragac")
			end
		end
	end)
	Runda.Zavrsena:Connect(krajRunde)
	Runda.FazaPromenjena:Connect(function(faza: string)
		if faza == "Plac" then
			krajRunde() -- i kad runda pukne usred noći
		end
	end)

	local proteklo = 0
	RunService.Heartbeat:Connect(function(dt: number)
		proteklo += dt
		if proteklo < K.OTKUCAJ then
			return
		end
		proteklo = 0
		Cuvari.otkucaj(sada()) -- prvo: tragovi mirisa se snime pre nego što ih radnja pošalje
		Radnje.otkucaj()
	end)
end

return M
