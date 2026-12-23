--!strict
--[[
	EFEKTI TRAGAČA  (ModuleScript "EfektiTragaca" u ServerScriptService.TillDawn.Powerupi) — samo server

	E.efekti[id](igrac, smer) -> string?       nil = uspelo; string = razlog za igrača (engleski), upotreba se ne troši
	E.pasivni[id] = { pocni(igrac), zavrsi(igrac) }
	E.filter(pozicija, jacina, izvor, vrsta)   Buka.filter: šta powerupi rade sa zvukom tragača
]]

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Deljeno = TD:WaitForChild("Powerupi")
local K = require(Deljeno:WaitForChild("KonfigEfekata"))
local L = require(Deljeno:WaitForChild("PowerupLogika"))
local KB = require(TD:WaitForChild("Buka"):WaitForChild("KonfigBuke"))
local Players = game:GetService("Players")

local TDS = SSS:WaitForChild("TillDawn")
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Buka = require(TDS:WaitForChild("Buka"):WaitForChild("Buka"))
local Cuvar = require(TDS:WaitForChild("Cuvar"):WaitForChild("Cuvar"))
local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local Radnje = require(script.Parent:WaitForChild("Radnje"))

local E = {}

local rng = Random.new()

-- stanje koje čita filter buke
local modifikatori: { [Player]: L.Modifikatori } = {}
local tisine: { [Player]: boolean } = {} -- Dead Air: ko nosi krug tišine
local laznjaci: { [Player]: Player } = {} -- Not Me: čiji zvuk ide sa kog tragača

local function modi(igrac: Player): L.Modifikatori
	local m = modifikatori[igrac]
	if not m then
		m = {}
		modifikatori[igrac] = m
	end
	return m
end

function E.ocisti()
	table.clear(modifikatori)
	table.clear(tisine)
	table.clear(laznjaci)
end

------------------------------------------------------------------ prikaz: samo tragači (čuvar ne sme da sazna)
local function tragacima(efekat: string, podaci: { [string]: any })
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("TD_Uloga") == "Tragac" then
			RemotesServer.posalji("Powerup_Efekat", p, efekat, podaci)
		end
	end
end

local function korakZvuk(igrac: Player, glasnoca: number?)
	local lik = igrac.Character
	if lik and lik:GetAttribute("TD_KorakZvuk") ~= glasnoca then
		lik:SetAttribute("TD_KorakZvuk", glasnoca)
	end
end

------------------------------------------------------------------ zvuk
function E.uTisini(poz: Vector3): boolean
	for nosilac in tisine do
		local k = Radnje.koren(nosilac)
		if k and (k.Position - poz).Magnitude <= K.EFEKTI.DeadAir.krug then
			return true
		end
	end
	return false
end

function E.filter(poz: Vector3, jacina: number, izvor: Player?, vrsta: string?): (Vector3?, number, Player?)
	if vrsta == "Powerup" then
		return poz, jacina, izvor
	end
	if E.uTisini(poz) then
		return nil, 0, izvor
	end
	if not izvor then
		return poz, jacina, izvor
	end
	local m = modifikatori[izvor]
	local j: number? = jacina
	if m then
		j = L.jacina(vrsta, jacina, m, KB)
		if not j then
			return nil, 0, izvor
		end
	end
	local meta = laznjaci[izvor]
	if meta then
		if not Radnje.aktivan(meta) then
			local drugi = Radnje.tragaci(izvor)
			if #drugi == 0 then
				return poz, j :: number, izvor
			end
			meta = drugi[rng:NextInteger(1, #drugi)]
			laznjaci[izvor] = meta
		end
		local k = Radnje.koren(meta) :: BasePart
		return k.Position - Vector3.new(0, 2.5, 0), j :: number, meta
	end
	return poz, j :: number, izvor
end

------------------------------------------------------------------ pasivni
E.pasivni = {
	QuietHands = {
		pocni = function(igrac: Player)
			modi(igrac).tiheRuke = true
			igrac:SetAttribute("TD_TiheRuke", true) -- klijenti ne puštaju šuškanje dok vadi
		end,
		zavrsi = function(igrac: Player)
			modi(igrac).tiheRuke = nil
			igrac:SetAttribute("TD_TiheRuke", nil)
		end,
	},
	LightFeet = {
		pocni = function(igrac: Player)
			modi(igrac).lakeNoge = true
		end,
		zavrsi = function(igrac: Player)
			modi(igrac).lakeNoge = nil
		end,
	},
	LastBreath = { pocni = function(_: Player) end, zavrsi = function(_: Player) end }, -- radi u izmakni
} :: { [string]: { pocni: (Player) -> (), zavrsi: (Player) -> () } }

-- Last Breath: true = izmakao čuvaru.
function E.izmakni(igrac: Player): boolean
	local k = Radnje.koren(igrac)
	if not k then
		return false
	end
	local odakle = k.Position
	local C = K.EFEKTI.LastBreath
	if not Runda.premesti(igrac, odakle, C.daljina) then
		return false
	end
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.bezTrka,
		korak = function()
			Radnje.brzina(igrac, "LastBreath", nil, true)
		end,
		kraj = function()
			Radnje.brzina(igrac, "LastBreath", nil, nil)
		end,
	})
	RemotesServer.posaljiSvima("Powerup_Efekat", "Dah", { poz = odakle }) -- i čuvar vidi da mu je iskliznuo
	return true
end

------------------------------------------------------------------ na pritisak
E.efekti = {} :: { [string]: (Player, Vector3) -> string? }
local F = E.efekti

function F.PineconeDecoy(igrac: Player, smer: Vector3): string?
	local k = Radnje.koren(igrac) :: BasePart
	local C = K.EFEKTI.PineconeDecoy
	local cilj = k.Position + smer * C.daljina
	-- zid ispred: padne ispred zida
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { igrac.Character :: Instance }
	params.RespectCanCollide = true
	local zid = workspace:Raycast(k.Position, smer * C.daljina, params)
	if zid then
		cilj = zid.Position - smer
	end
	local mesto = Radnje.naTlu(cilj.X, cilj.Z, cilj.Y) or cilj
	-- i čuvaru: on ne vidi šišarku, ali čuje korake kao prave (klijent mu pusti samo zvuk)
	RemotesServer.posaljiSvima("Powerup_Efekat", "Sisarka", { od = k.Position, poz = mesto, let = C.let, traje = C.traje, korak = C.korak })
	local prvi = workspace:GetServerTimeNow() + C.let
	Radnje.pokreni({
		traje = C.let + C.traje,
		svakih = C.korak,
		korak = function(t: number)
			if t < prvi then
				return
			end
			local r = C.rasipanje
			Buka.prijavi(mesto + Vector3.new(rng:NextNumber(-r, r), 0.5, rng:NextNumber(-r, r)), C.jacina, nil, "Powerup")
		end,
	})
	return nil
end

function F.LostPath(igrac: Player): string?
	local k = Radnje.koren(igrac) :: BasePart
	local odakle = k.Position
	local C = K.EFEKTI.LostPath
	if not Runda.premesti(igrac, nil, C.odCuvara) then
		return "The path won't open here."
	end
	Buka.prijavi(odakle, C.jacina, nil, "Powerup")
	RemotesServer.posaljiSvima("Powerup_Efekat", "Grana", { poz = odakle })
	return nil
end

function F.MinersEar(igrac: Player): string?
	local C = K.EFEKTI.MinersEar
	local cuvar = Runda.cuvar() or Cuvar.cuvari()[1]
	if not cuvar or not Radnje.koren(cuvar) then
		return "There is no Listener out there."
	end
	RemotesServer.posalji("Powerup_Efekat", igrac, "VidiCuvara", { traje = C.traje, lik = cuvar.Character })
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.traje,
		svakih = 0.1,
		korak = function()
			local kc = Radnje.koren(cuvar)
			if kc then
				RemotesServer.posalji("Powerup_Pozicije", igrac, "Cuvar", { kc.Position })
			end
		end,
		kraj = function()
			RemotesServer.posalji("Powerup_Efekat", igrac, "VidiCuvara", { traje = 0 })
		end,
	})
	return nil
end

function F.NotMe(igrac: Player): string?
	local drugi = Radnje.tragaci(igrac)
	if #drugi == 0 then
		return "There is no one else to blame."
	end
	laznjaci[igrac] = drugi[rng:NextInteger(1, #drugi)]
	korakZvuk(igrac, 0)
	Radnje.pokreni({
		vlasnik = igrac,
		traje = K.EFEKTI.NotMe.traje,
		kraj = function()
			laznjaci[igrac] = nil
			korakZvuk(igrac, nil)
		end,
	})
	return nil
end

function F.DeadAir(igrac: Player): string?
	local C = K.EFEKTI.DeadAir
	tisine[igrac] = true
	local utisani: { [Player]: boolean } = {}
	tragacima("Tisina", { ko = igrac.UserId, krug = C.krug, traje = C.traje })
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.traje,
		svakih = 0.2,
		korak = function()
			for _, p in Radnje.tragaci() do
				local kp = Radnje.koren(p) :: BasePart
				local unutra = E.uTisini(kp.Position)
				if unutra then
					utisani[p] = true
					korakZvuk(p, 0)
				elseif utisani[p] then
					utisani[p] = nil
					korakZvuk(p, if laznjaci[p] then 0 else nil)
				end
			end
		end,
		kraj = function()
			tisine[igrac] = nil
			for p in utisani do
				korakZvuk(p, if laznjaci[p] then 0 else nil)
			end
			tragacima("Tisina", { ko = igrac.UserId, krug = 0, traje = 0 })
		end,
	})
	return nil
end

function F.QuickFeet(igrac: Player): string?
	local C = K.EFEKTI.QuickFeet
	modi(igrac).brzeNoge = true
	Radnje.brzina(igrac, "QuickFeet", C.brzina, nil)
	korakZvuk(igrac, 0.7)
	RemotesServer.posalji("Powerup_Efekat", igrac, "BrzeNoge", { traje = C.traje })
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.traje,
		kraj = function()
			modi(igrac).brzeNoge = nil
			Radnje.brzina(igrac, "QuickFeet", nil, nil)
			korakZvuk(igrac, nil)
		end,
	})
	return nil
end

function F.JingleCurse(igrac: Player): string?
	local C = K.EFEKTI.JingleCurse
	local ja = (Radnje.koren(igrac) :: BasePart).Position
	local meta: Player? = nil
	local najblize = math.huge
	for _, p in Radnje.tragaci(igrac) do
		local d = ((Radnje.koren(p) :: BasePart).Position - ja).Magnitude
		if d < najblize then
			meta, najblize = p, d
		end
	end
	if not meta then
		return "There is no one else to curse."
	end
	local m = meta :: Player
	modi(m).zvecka = C.jacina
	Radnje.brzina(m, "JingleCurse", C.brzina, nil)
	tragacima("Zvecka", { lik = Ucesnici.zaSlanje(m), traje = C.traje, bot = Ucesnici.jeBot(m) })
	Radnje.pokreni({
		traje = C.traje,
		kraj = function()
			modi(m).zvecka = nil
			Radnje.brzina(m, "JingleCurse", nil, nil)
		end,
	})
	return nil
end

function F.DeafeningBell(igrac: Player): string?
	local C = K.EFEKTI.DeafeningBell
	local ja = (Radnje.koren(igrac) :: BasePart).Position
	for _, c in Cuvar.cuvari() do
		local kc = Radnje.koren(c)
		if kc and (kc.Position - ja).Magnitude <= C.krug and c:GetAttribute("TD_Dvojnik") ~= true then
			Cuvar.omami(c, C.omama)
			RemotesServer.posalji("Powerup_Efekat", c, "Omama", { traje = C.omama })
		end
	end
	RemotesServer.posaljiSvima("Powerup_Efekat", "Zvono", { poz = ja, krug = C.krug })
	Radnje.pokreni({
		traje = C.traje,
		svakih = C.svakih,
		korak = function()
			local k = Radnje.koren(igrac)
			if k and Radnje.aktivan(igrac) then
				Buka.prijavi(k.Position, C.jacina, igrac, "Powerup", C.domet)
			end
		end,
	})
	return nil
end

function F.GraveWhisper(igrac: Player): string?
	local C = K.EFEKTI.GraveWhisper
	RemotesServer.posalji("Powerup_Efekat", igrac, "VidiJele", { traje = C.traje, krug = C.krug })
	Radnje.pokreni({ vlasnik = igrac, traje = C.traje })
	return nil
end

return E
