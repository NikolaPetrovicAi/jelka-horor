--!strict
--[[
	POMOĆ ČUVARU  (ModuleScript "PomocCuvara" u ServerScriptService.TillDawn.Cuvar) — samo server

	Kako The Listener nalazi igrače bez powerupa (Nikola 25.12.: sve tri). Važi i za bota i za pravog igrača.
	  1. Slušanje: stoji SLUSA_POSLE s -> čuje SLUSA_MNOZILAC puta dalje, dok ne krene. Igrač atribut TD_Slusa = true.
	     Zvuk sa zadatim dometom (vrana, pucanje jele) se ne množi.
	  2. Pucanje jele: tema JeleSuma prijavi Buka "Pucanje" kad jela izađe iz zemlje (KonfigSuma.PUCANJE_DOMET).
	  3. Trag: čim se juriš otključa (Nikola 2.1.: dok ne može da juri, ništa ne oseća), pa dok ga ne iskoristi na svakih
	     CuvarLogika.tragPauza s (manje tragača = duže) znak blizu najbližeg tragača, nikad tačno na njemu.
	     Runda sa 1-3 tragača: dok se najbliži šunja (TD_Cucanj), vreme do znaka teče sporije.
	     Powerupi tragača (Dead Air, Not Me) važe i ovde, preko Buka.filter.
	Brojke: KonfigCuvara (SLUSA_*, TRAG_*), pravila: CuvarLogika (pomocNova, pomocKorak, tragPauza, tragOko).

	  PomocCuvara.pokreni()
	  Signal: PomocCuvara.Trag(cuvar, pozicija)     bot čuvar ga sluša; pravi igrač dobija remote Cuvar_Znak
]]

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local TDS = SSS:WaitForChild("TillDawn")
local Signal = require(TD:WaitForChild("Osnova"):WaitForChild("Signal"))
local K = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local L = require(TD:WaitForChild("Cuvar"):WaitForChild("CuvarLogika"))
local KB = require(TD:WaitForChild("Buka"):WaitForChild("KonfigBuke"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Buka = require(TDS:WaitForChild("Buka"):WaitForChild("Buka"))
local Cuvar = require(script.Parent:WaitForChild("Cuvar"))

local M = {}
M.Trag = Signal.novi()

type Stanje = { p: L.Pomoc, poz: Vector3? }
local stanja: { [Player]: Stanje } = {}
local rng = Random.new()

local function rnd(): number
	return rng:NextNumber()
end

local function koren(p: Player): BasePart?
	local lik = p.Character
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function noc(): boolean
	local f = workspace:GetAttribute("TD_Runda_Faza")
	return f == "Noc" or f == "Svitanje"
end

type Meta = { p: Player, poz: Vector3, d: number }

-- Tragači na nogama, najbliži prvi.
local function najblizi(cuvar: Player, ja: Vector3): { Meta }
	local lista: { Meta } = {}
	for _, p in Ucesnici.svi() do
		if p ~= cuvar and p:GetAttribute("TD_Uloga") == "Tragac" and p:GetAttribute("TD_Stanje") == "Aktivan" then
			local k = koren(p)
			if k then
				table.insert(lista, { p = p, poz = k.Position, d = (k.Position - ja).Magnitude })
			end
		end
	end
	table.sort(lista, function(a: { d: number }, b: { d: number }): boolean
		return a.d < b.d
	end)
	return lista
end

-- Mesto blizu najbližeg tragača na nogama; nil = nema nikoga koga bi mogao da oseti.
local function mestoTraga(lista: { Meta }): Vector3?
	local filter = Buka.filter
	for _, x in lista do
		local poz: Vector3? = x.poz
		if filter then
			poz = filter(x.poz, 1, x.p, "Trag")
		end
		if poz then
			local tx, tz = L.tragOko(poz.X, poz.Z, rnd, K)
			return Vector3.new(tx, poz.Y, tz)
		end
	end
	return nil
end

local function korak(dt: number)
	local sada = os.clock()
	local ukupno = workspace:GetAttribute("TD_Runda_Ukupno")
	local naPocetku = if type(ukupno) == "number" then ukupno else 0
	local tragaca = 0
	for _, p in Ucesnici.svi() do
		if p:GetAttribute("TD_Uloga") == "Tragac" then
			tragaca += 1
		end
	end
	for p in stanja do
		if not Cuvar.jeCuvar(p) then
			stanja[p] = nil
			p:SetAttribute("TD_Slusa", nil)
		end
	end
	for _, p in Ucesnici.svi() do
		if not Cuvar.jeCuvar(p) then
			continue
		end
		local s: Stanje = stanja[p] or { p = L.pomocNova(sada), poz = nil }
		stanja[p] = s
		local k = koren(p)
		if not k then
			s.poz = nil
			continue
		end
		local poz = k.Position
		local brzina = if s.poz then (poz - s.poz).Magnitude / dt else math.huge
		s.poz = poz
		-- omamljen, promašio pod zemljom ili juri: to nije slušanje
		local doKad = p:GetAttribute("TD_CuvarStojiDo")
		local lik = p.Character
		local ometen = (type(doKad) == "number" and workspace:GetServerTimeNow() < doKad)
			or (lik ~= nil and (lik:GetAttribute("TD_PodZemljom") == true or lik:GetAttribute("TD_Juri") == true))
		local spremno = p:GetAttribute("TD_JuriSpremno")
		local mozeJuris = noc()
			and type(spremno) == "number"
			and workspace:GetServerTimeNow() >= spremno
			and not (lik ~= nil and lik:GetAttribute("TD_Juri") == true)
		local lista = najblizi(p, poz)
		local prvi = lista[1]
		-- čučanj važi samo ako zaista ide sporo (isto kao u Buka)
		local sunjaSe = prvi ~= nil and prvi.p:GetAttribute("TD_Cucanj") == true and Buka.brzina(prvi.p) <= KB.CUCANJ_MAX_BRZINA
		L.tragUspori(s.p, dt, sunjaSe, K, naPocetku)
		local slusa, vremeZaTrag = L.pomocKorak(s.p, brzina, ometen, sada, K, tragaca, naPocetku, mozeJuris)
		if (p:GetAttribute("TD_Slusa") == true) ~= slusa then
			p:SetAttribute("TD_Slusa", if slusa then true else nil)
		end
		if vremeZaTrag then
			local mesto = mestoTraga(lista)
			if mesto then
				s.p.tragOd = sada
				s.p.javljeno = true
				M.Trag:Fire(p, mesto)
				if not Ucesnici.jeBot(p) then
					RemotesServer.posalji("Cuvar_Znak", p, "Trag", mesto)
				end
			end
		end
	end
end

local pokrenut = false
function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	Buka.sluh = function(cuvar: Player): number
		local s = stanja[cuvar]
		return if s and s.p.slusa then K.SLUSA_MNOZILAC else 1
	end
	Buka.Zvuk:Connect(function(poz: Vector3, jacina: number, izvor: Player?, domet: number?)
		for p, s in stanja do
			local k = koren(p)
			if izvor ~= p and k and Buka.cuje(p, k.Position, poz, jacina, domet) then
				s.p.tisinaOd = os.clock()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		stanja[p] = nil
	end)
	Ucesnici.BotUklonjen:Connect(function(p)
		stanja[p] = nil
	end)

	local akum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		akum += dt
		if akum >= 0.1 then
			local proteklo = akum
			akum = 0
			korak(proteklo)
		end
	end)
end

return M
