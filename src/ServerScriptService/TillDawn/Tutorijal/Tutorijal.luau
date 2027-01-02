--!strict
--[[
	TUTORIJAL  (ModuleScript "Tutorijal" u ServerScriptService.TillDawn.Tutorijal) — samo server

	Nov igrač uči dok igra pravu rundu. Server pamti dokle je stigao (profil.tutorijal) i deli poklone,
	karticu i strelicu crta klijent (StarterPlayerScripts.TillDawn.Tutorijal). Redosled: TutorijalLogika.
	  1) prvi ulazak: jedna jela za otvaranje, da ima šta da radi pre prve noći;
	  2) prva runda: uvek je tragač, nikad Listener (Runda pita TutorijalLogika.prvaRunda);
	  3) posle nje: ako nema par, dobije jelu koja mu fali, pa nauči spajanje;
	  4) prvo spajanje: novčići i kraj.
	Ko je igrao pre tutorijala ne vidi ništa. Klijent sme samo da preskoči (Tutorijal_Preskoci), bez nagrade.

	Proba (samo Studio i vlasnik igre): Tutorijal_Proba(true) = prazan profil koji se ne čuva, tutorijal od početka;
	Tutorijal_Proba(false) = vrati pravi profil. Radi samo na placu. Atribut igrača TD_TutProba = proba traje.

	  Tutorijal.pokreni()
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Inventar = require(TD:WaitForChild("Osnova"):WaitForChild("Inventar"))
local KonfigProfila = require(TD:WaitForChild("Osnova"):WaitForChild("KonfigProfila"))
local Tipovi = require(TD:WaitForChild("Osnova"):WaitForChild("Tipovi"))
local KSp = require(TD:WaitForChild("Plac"):WaitForChild("KonfigSpajanja"))
local K = require(TD:WaitForChild("Tutorijal"):WaitForChild("KonfigTutorijala"))
local L = require(TD:WaitForChild("Tutorijal"):WaitForChild("TutorijalLogika"))
local smeProbu = require(TD:WaitForChild("Tutorijal"):WaitForChild("SmeProbu"))

local TDS = SSS:WaitForChild("TillDawn")
local Profili = require(TDS:WaitForChild("Osnova"):WaitForChild("Profili"))
local Novcici = require(TDS:WaitForChild("Novcici"):WaitForChild("Novcici"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))

type Profil = Tipovi.Profil

local M = {}

local rnd = Random.new()
local pokrenut = false
local uloge: { [Player]: string } = {} -- poslednja uloga
local ulogaOd: { [Player]: number } = {} -- os.clock() poslednje promene uloge
local dobioNovcice: { [Player]: boolean } = {} -- u ovoj rundi
local izasao: { [Player]: boolean } = {} -- sam je izašao iz ove runde (Leave round): ne računa se

local function dodaj(p: Profil, o: L.Opis): boolean
	local j = Inventar.novaJela(HttpService:GenerateGUID(false), o.biom, o.nivo)
	return j ~= nil and Inventar.dodajJelu(p, j)
end

local function zavrsi(p: Profil)
	p.tutorijal[K.RUNDA] = true
	p.tutorijal[K.CUVAR] = true
	p.tutorijal[K.KRAJ] = true
end

local function ucitan(igrac: Player)
	local p = Profili.dohvati(igrac)
	if not p or p.tutorijal[K.POKLON] or p.tutorijal[K.KRAJ] then
		return
	end
	local nov = L.jeNov(p :: any)
	Profili.izmeni(igrac, function(q)
		if nov then
			q.tutorijal[K.POKLON] = true
			dodaj(q, { biom = KonfigProfila.BIOMI[rnd:NextInteger(1, #KonfigProfila.BIOMI)], nivo = 1 })
		else
			zavrsi(q) -- igrao je pre tutorijala
		end
	end)
end

local function prvaRundaGotova(igrac: Player)
	local p = Profili.dohvati(igrac)
	if not p or not L.prvaRunda(p.tutorijal) then
		return
	end
	local poklona = 0
	Profili.izmeni(igrac, function(q)
		q.tutorijal[K.RUNDA] = true
		if q.tutorijal[KSp.KLJUC_PRVO] then
			return
		end
		for _, o in L.poklonZaPar(q.ranac :: any) do
			if dodaj(q, o) then
				poklona += 1
			end
		end
	end)
	if poklona > 0 then
		RemotesServer.poruka(igrac, if poklona == 1 then "A gift: 1 more tree. Now you have a pair." else "A gift: 2 trees that are the same.", "Nagrada", 7)
	end
end

local function ulogaPromenjena(igrac: Player)
	local nova = igrac:GetAttribute("TD_Uloga")
	local bila = uloge[igrac]
	uloge[igrac] = if type(nova) == "string" then nova else "Plac"
	ulogaOd[igrac] = os.clock()
	dobioNovcice[igrac] = nil
	if nova ~= "Plac" then
		izasao[igrac] = nil
		return
	end
	if bila == "Cuvar" then
		local p = Profili.dohvati(igrac)
		if p and not p.tutorijal[K.CUVAR] then
			Profili.izmeni(igrac, function(q)
				q.tutorijal[K.CUVAR] = true
			end)
		end
	elseif bila == "Tragac" and not izasao[igrac] then
		-- posle Ranca: jele iz runde moraju prvo da stignu u profil
		task.delay(1, function()
			if igrac.Parent then
				prvaRundaGotova(igrac)
			end
		end)
	end
end

-- Prva jela u torbi: novčići blizu, da nov igrač odmah nauči da ih skuplja (Nikola 2.1.).
local function jelaUTorbi(igrac: Player)
	local jele = igrac:GetAttribute("TD_RundaJele")
	local p = Profili.dohvati(igrac)
	if not p or jele == nil or jele == "" or dobioNovcice[igrac] or uloge[igrac] ~= "Tragac" or not L.prvaRunda(p.tutorijal) then
		return
	end
	dobioNovcice[igrac] = true
	Novcici.dodajBlizu(igrac)
end

-- Prvo spajanje posle prve runde je kraj tutorijala.
local function promenjen(igrac: Player, p: Profil)
	local t = p.tutorijal
	if not t[KSp.KLJUC_PRVO] or not t[K.RUNDA] or t[K.KRAJ] then
		return
	end
	t[K.KRAJ] = true -- odmah, da se nagrada ne da dva puta
	task.defer(function()
		Profili.izmeni(igrac, function(q)
			q.novcici += K.NAGRADA_NOVCICA
		end)
	end)
end

local function preskoci(igrac: Player)
	local p = Profili.dohvati(igrac)
	if p and p.tutorijal[K.POKLON] and not p.tutorijal[K.KRAJ] then
		Profili.izmeni(igrac, zavrsi)
	end
end

local function proba(igrac: Player, da: any)
	if type(da) ~= "boolean" or not smeProbu(igrac) then
		return
	end
	-- iz runde nagrade stižu tek po povratku; do tada ne sme da se zameni profil
	if uloge[igrac] ~= "Plac" or os.clock() - (ulogaOd[igrac] or 0) < K.POSLE_ULOGE then
		RemotesServer.poruka(igrac, "Wait a moment, then try again.", "Upozorenje", 4)
		return
	end
	if not Profili.proba(igrac, da) then
		return
	end
	igrac:SetAttribute("TD_TutProba", if da then true else nil)
	if da then
		ucitan(igrac)
	end
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	RemotesServer.slusaj("Tutorijal_Preskoci", preskoci, { poSekundi = 1, rafal = 2 })
	RemotesServer.slusaj("Tutorijal_Proba", proba, { poSekundi = 1, rafal = 2 })
	Profili.Promenjen:Connect(promenjen)
	Profili.Ucitan:Connect(ucitan)

	local function prati(igrac: Player)
		ulogaPromenjena(igrac)
		igrac:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
			ulogaPromenjena(igrac)
		end)
		igrac:GetAttributeChangedSignal("TD_RundaJele"):Connect(function()
			jelaUTorbi(igrac)
		end)
		ucitan(igrac) -- ako je profil stigao pre ove skripte
	end
	Players.PlayerAdded:Connect(prati)
	for _, igrac in Players:GetPlayers() do
		prati(igrac)
	end
	Players.PlayerRemoving:Connect(function(igrac)
		uloge[igrac], ulogaOd[igrac], izasao[igrac], dobioNovcice[igrac] = nil, nil, nil, nil
	end)

	task.spawn(function()
		local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda")) :: any
		Runda.Preskocio:Connect(function(igrac: Player)
			izasao[igrac] = true
		end)
	end)
end

return M
