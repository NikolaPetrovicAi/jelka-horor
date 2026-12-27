--!strict
--[[
	RANAC  (ModuleScript "Ranac" u ServerScriptService.TillDawn.Ranac) — samo server

	Torba za rundu: tragač izvadi do KonfigRanca.PO_RUNDI jela, a one postaju njegove (profil.ranac, do 30)
	kad svane, kad ispadne ili kad izađe iz igre. Čuvar posle runde dobije CUVAR_JELA već spojenih jela.
	Na placu ih odatle uzimaju Otvaranje i Spajanje, pa ovde nema drugog prenosa.

	API:
	  Ranac.mozeDaUzme(igrac) -> (boolean, "Pune" | "RanacPun" | nil)
	  Ranac.dodaj(igrac, { vrsta, biom }) -> boolean        jela u torbu (zove JeleSuma)
	  Ranac.torba(igrac) -> { Opis }
	  Ranac.pokreni()
	Signal: Ranac.Dodeljeno(igrac, jele: { Jela }, razlog "Zora" | "Ispao" | "Cuvar")
	Remote (SK): Ranac_Nagrada(jele, razlog, nijeStalo)
	Atributi (Player): TD_RundaJele = "Tragac,Skin" (vrste u torbi), TD_RundaMax = koliko najviše može ove runde
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Inventar = require(Osnova:WaitForChild("Inventar"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local K = require(TD:WaitForChild("Ranac"):WaitForChild("KonfigRanca"))
local Raspored = require(TD:WaitForChild("JeleSuma"):WaitForChild("Raspored"))

local TDS = SSS:WaitForChild("TillDawn")
local Profili = require(TDS:WaitForChild("Osnova"):WaitForChild("Profili"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))

export type Opis = { vrsta: string, biom: string }

local M = {}
M.Dodeljeno = Signal.novi()

local torbe: { [Player]: { Opis } } = {} -- postoji samo dok je igrač tragač u rundi
local rnd = Random.new()
local pokrenut = false

local function upisiAtribute(igrac: Player)
	local t = torbe[igrac]
	if not t then
		igrac:SetAttribute("TD_RundaJele", nil)
		igrac:SetAttribute("TD_RundaMax", nil)
		return
	end
	local vrste = {}
	for i, o in t do
		vrste[i] = o.vrsta
	end
	local p = Profili.dohvati(igrac)
	igrac:SetAttribute("TD_RundaJele", table.concat(vrste, ","))
	igrac:SetAttribute("TD_RundaMax", math.min(K.PO_RUNDI, if p then Inventar.slobodnoURancu(p) else 0))
end

function M.torba(igrac: Player): { Opis }
	local t = torbe[igrac]
	return if t then table.clone(t) else {}
end

function M.mozeDaUzme(igrac: Player): (boolean, string?)
	local t = torbe[igrac]
	local p = Profili.dohvati(igrac)
	if not t or not p then
		return false, nil
	end
	if #t >= K.PO_RUNDI then
		return false, "Pune"
	end
	if not Inventar.imaMestaURancu(p, #t + 1) then
		return false, "RanacPun"
	end
	return true, nil
end

function M.dodaj(igrac: Player, opis: Opis): boolean
	if not M.mozeDaUzme(igrac) then
		return false
	end
	table.insert(torbe[igrac], { vrsta = opis.vrsta, biom = opis.biom })
	upisiAtribute(igrac)
	return true
end

------------------------------------------------------------------ torba -> profil

local function upisi(p: Tipovi.Profil, opisi: { Opis }, nivo: number): { Tipovi.Jela }
	local dodate: { Tipovi.Jela } = {}
	for _, o in opisi do
		local j = Inventar.novaJela(HttpService:GenerateGUID(false), o.vrsta, o.biom, nivo)
		if j and Inventar.dodajJelu(p, j) then
			table.insert(dodate, j)
		end
	end
	return dodate
end

local function dodeli(igrac: Player, opisi: { Opis }, nivo: number, razlog: string)
	if #opisi == 0 then
		return
	end
	local dodate: { Tipovi.Jela } = {}
	Profili.izmeni(igrac, function(p)
		dodate = upisi(p, opisi, nivo)
	end)
	RemotesServer.posalji("Ranac_Nagrada", igrac, dodate, razlog, #opisi - #dodate)
	M.Dodeljeno:Fire(igrac, dodate, razlog)
end

-- Uzme torbu (posle ovoga je nema, pa se jele ne mogu dodeliti dva puta).
local function isprazni(igrac: Player, najvise: number): { Opis }
	local t = torbe[igrac]
	torbe[igrac] = nil
	if not t then
		return {}
	end
	while #t > najvise do
		table.remove(t)
	end
	return t
end

local function kraj(igrac: Player, razlog: string)
	if torbe[igrac] then
		local t = isprazni(igrac, if razlog == "Zora" then K.PO_RUNDI else K.UHVACEN_ZADRZI)
		upisiAtribute(igrac)
		dodeli(igrac, t, 1, razlog)
	end
end

------------------------------------------------------------------ runda

local function poveziRundu()
	local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda")) :: any
	local cuvar: Player? = nil
	local biom = ""

	Runda.Pocela:Connect(function(b: string, c: Player?, tragaci: { Player })
		cuvar, biom = c, b
		for _, p in tragaci do
			-- bot nije Instance: nema profil ni ranac
			if typeof(p) == "Instance" and p.Parent and Runda.uloga(p) == "Tragac" then
				torbe[p] = {}
				upisiAtribute(p)
				local max = p:GetAttribute("TD_RundaMax")
				if max == 0 then
					RemotesServer.poruka(p, "Your backpack is full. Open or merge trees at your grove.", "Upozorenje", 7)
				elseif type(max) == "number" and max < K.PO_RUNDI then
					-- skoro pun ranac: isti broj kao u torbi levo ("Trees 0/1")
					RemotesServer.poruka(p, ("Your backpack is almost full. It fits only %d more."):format(max), "Upozorenje", 7)
				else
					RemotesServer.poruka(p, ("Find the cursed trees. You can carry %d."):format(K.PO_RUNDI), "Info", 7)
				end
			end
		end
	end)

	Runda.Zavrsena:Connect(function(pobednik: string)
		for igrac in table.clone(torbe) do
			-- čuvar može da pobedi i sa pola uhvaćenih: ko stoji u zoru je dočekao zoru
			local stoji = Runda.uloga(igrac) == "Tragac" and igrac:GetAttribute("TD_Stanje") ~= "Pao"
			kraj(igrac, if pobednik == "Tragaci" or stoji then "Zora" else "Ispao")
		end
		local c = cuvar
		cuvar = nil
		if c and typeof(c) == "Instance" and c.Parent then
			local opisi: { Opis } = {}
			for i = 1, K.CUVAR_JELA do
				opisi[i] = {
					vrsta = Raspored.vrsta(nil, function()
						return rnd:NextNumber()
					end),
					biom = biom,
				}
			end
			dodeli(c, opisi, K.CUVAR_NIVO, "Cuvar")
		end
	end)
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	-- izlazak usred runde (i gašenje servera): jele idu u profil pre poslednjeg čuvanja
	Profili.preIzlaska(function(igrac, profil)
		upisi(profil, isprazni(igrac, K.UHVACEN_ZADRZI), 1)
	end)

	-- tragač više nije u rundi (ispao, umro, runda pukla): torba je njegova odmah
	local function prati(igrac: Player)
		igrac:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
			if igrac:GetAttribute("TD_Uloga") ~= "Tragac" then
				kraj(igrac, "Ispao")
			end
		end)
	end
	Players.PlayerAdded:Connect(prati)
	for _, p in Players:GetPlayers() do
		prati(p)
	end

	task.spawn(poveziRundu)
end

return M
