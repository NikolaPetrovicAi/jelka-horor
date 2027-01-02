--!strict
--[[
	SPAJANJE  (ModuleScript "Spajanje" u ServerScriptService.TillDawn.Plac) — samo server

	Sve što igrač radi na svom placu između rundi. Klijent šalje zahtev, server proverava i menja profil:
	  Plac_Spoji(mesto, idA, idB)      2 jele iz ranca na slobodno mesto; tajmer je kraj = os.time() + trajanje (radi i offline)
	  Plac_SpojiSve()                  popuni sva slobodna mesta parovima iz ranca
	  Plac_Ubrzaj(mesto)               novčići skrate 25 % čekanja, jednom po jeli; celu završi samo Robux (Prodavnica_Zavrsi)
	  Plac_Uzmi(mesto, otvori)         gotova jela u ranac; otvori = true sme i kad je ranac pun ili preko granice (klijent je odmah otvara)
	  Plac_DrugStavi / Plac_DrugPotvrdi   spajanje sa drugom na panjevima kod ulaza
	  Plac_Powerup(strana, id | "")    powerup za sledeću rundu, posebno za tragača i za čuvara
	Van runde. Otvaranje jela je tema Otvaranje, skinovi Skinovi.

	  Spajanje.pokreni()
	  Spajanje.Spojeno(igrac, nova: OpisJele, saDrugom)        signal kad igrač pokupi gotovu jelu
	  Spajanje.MestoOtvoreno(igrac, mesto)                     ispunjen cilj

	Ciljevi (KonfigSpajanja.CILJEVI): ovaj modul posle runde puni statistiku runde / pobede / prezivljeno
	(Runda.Pocela, Runda.Zavrsena), a spojeno / spojenoDrug / najveciNivo kad se jela pokupi.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Inventar = require(Osnova:WaitForChild("Inventar"))
local KonfigProfila = require(Osnova:WaitForChild("KonfigProfila"))
local Provera = require(Osnova:WaitForChild("Provera"))
local Signal = require(Osnova:WaitForChild("Signal"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local KPlac = require(TD:WaitForChild("Plac"):WaitForChild("KonfigPlaca"))
local K = require(TD:WaitForChild("Plac"):WaitForChild("KonfigSpajanja"))
local L = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))

local TDS = SSS:WaitForChild("TillDawn")
local Profili = require(TDS:WaitForChild("Osnova"):WaitForChild("Profili"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Plac = require(script.Parent:WaitForChild("Plac"))
local Prikaz = require(script.Parent:WaitForChild("PlacPrikaz"))

type Profil = Tipovi.Profil
type Jela = Tipovi.Jela

local M = {}
M.Spojeno = Signal.novi()
M.MestoOtvoreno = Signal.novi()

local pokrenut = false

local function uRundi(igrac: Player): boolean
	local u = igrac:GetAttribute("TD_Uloga")
	return u == "Tragac" or u == "Cuvar"
end

local function poruka(igrac: Player, tekst: string, vrsta: string)
	RemotesServer.poruka(igrac, tekst, vrsta, 4)
end

------------------------------------------------------------------ mesta i ciljevi

-- Otvori mesta čiji su ciljevi ispunjeni. Zove se posle svake promene statistike i kad igrač dobije plac.
local function proveriCiljeve(igrac: Player)
	local p = Profili.dohvati(igrac)
	if not p or L.brojMesta(p.statistika) <= p.brojMesta then
		return
	end
	local od = p.brojMesta + 1
	Profili.izmeni(igrac, function(q)
		while q.brojMesta < L.brojMesta(q.statistika) and Inventar.otkljucajMesto(q) do
		end
	end)
	for n = od, p.brojMesta do
		poruka(igrac, `{K.CILJEVI[n].tekst}: done! Merge spot {n} is open.`, "Nagrada")
		M.MestoOtvoreno:Fire(igrac, n)
	end
end

------------------------------------------------------------------ spajanje

-- Spajanja započeta pre skraćenja vremena (27.12.) ne čekaju duže nego nova. Zove se kad igrač dobije plac.
local function skratiStara(igrac: Player)
	local p = Profili.dohvati(igrac)
	if not p or next(p.mesta) == nil then
		return
	end
	Profili.izmeni(igrac, function(q)
		for _, m in q.mesta do
			m.kraj = math.min(m.kraj, m.pocetak + L.trajanje(m.jele[1].nivo + 1, false))
		end
	end)
end

-- Trajanje sledećeg spajanja; prvo u životu je kratko (zove se unutar izmeni i odmah ga troši).
local function uzmiTrajanje(p: Profil, nivo: number): number
	local prvo = p.tutorijal[K.KLJUC_PRVO] ~= true
	p.tutorijal[K.KLJUC_PRVO] = true
	return L.trajanje(nivo + 1, prvo)
end

local function spojiJedan(p: Profil, n: number, idA: string, idB: string): (boolean, string?)
	if not Inventar.mestoSlobodno(p, n) then
		return false, "MestoZauzeto"
	end
	local ok, razlog = Inventar.mozeNaMesto(p, idA, idB)
	if not ok then
		return false, razlog
	end
	local a = Inventar.nadjiJelu(p, idA) :: Jela
	if not L.mozeDaRaste(a.nivo) then
		return false, "NajviseNivo"
	end
	return Inventar.staviNaMesto(p, n, idA, idB, os.time(), uzmiTrajanje(p, a.nivo))
end

function M.spoji(igrac: Player, mesto: any, idA: any, idB: any): (boolean, string?)
	local n = Provera.ceoBroj(mesto, 1, KonfigProfila.MESTA_MAX)
	local a = Provera.string(idA, KonfigProfila.ID_MAX_DUZINA)
	local b = Provera.string(idB, KonfigProfila.ID_MAX_DUZINA)
	if not n or not a or not b then
		return false, "Zahtev"
	end
	if uRundi(igrac) then
		return false, "Runda"
	end
	local ok, razlog = false, nil :: string?
	Profili.izmeni(igrac, function(p)
		ok, razlog = spojiJedan(p, n, a, b)
	end)
	return ok, razlog
end

function M.spojiSve(igrac: Player): (number, string?)
	if uRundi(igrac) then
		return 0, "Runda"
	end
	local koliko = 0
	Profili.izmeni(igrac, function(p)
		for _, par in L.sviParovi(p.ranac, p.brojMesta) do
			local n = Inventar.slobodnoMesto(p)
			if not n then
				break
			end
			if spojiJedan(p, n, par.a, par.b) then
				koliko += 1
			end
		end
	end)
	return koliko, nil
end

function M.ubrzaj(igrac: Player, mesto: any): (boolean, string?)
	local n = Provera.ceoBroj(mesto, 1, KonfigProfila.MESTA_MAX)
	if not n then
		return false, "Zahtev"
	end
	if uRundi(igrac) then
		return false, "Runda"
	end
	local ok, razlog = false, nil :: string?
	Profili.izmeni(igrac, function(p)
		local m = p.mesta[tostring(n)]
		local sada = os.time()
		if not m or m.kraj <= sada then
			return -- već gotova (dupli klik): ništa se ne naplaćuje
		end
		if m.skraceno then
			razlog = "VecSkraceno"
			return
		end
		-- os.time() je zaokružen naniže: sekunda manje, da cena nikad ne bude veća od one na dugmetu
		local plati, ostalo = L.ubrzaj(math.max(1, m.kraj - sada - 1))
		if p.novcici < plati then
			razlog = "NemaNovcica"
			return
		end
		p.novcici -= plati
		m.skraceno = true
		local noviKraj = sada + math.ceil(ostalo)
		m.pocetak = math.max(0, m.pocetak - (m.kraj - noviKraj)) -- da i traka u prozoru skoči napred
		m.kraj = noviKraj
		ok = true
	end)
	return ok, razlog
end

function M.uzmi(igrac: Player, mesto: any, otvori: any): (Jela?, string?)
	local n = Provera.ceoBroj(mesto, 1, KonfigProfila.MESTA_MAX)
	if not n then
		return nil, "Zahtev"
	end
	if uRundi(igrac) then
		return nil, "Runda"
	end
	local nova: Jela? = nil
	local razlog: string? = nil
	local saDrugom = false
	Profili.izmeni(igrac, function(p)
		if not Inventar.gotovo(p, n, os.time()) then
			razlog = "NijeGotovo"
			return
		end
		-- "Open" uvek sme, jer se jela odmah otvara. Ranac ume da bude i nekoliko preko granice (jele iz runde
		-- uvek stanu), pa ovde nema brojanja. Ne može da se gomila: u panj su ušle dve jele, izlazi jedna.
		if otvori ~= true and not Inventar.imaMestaURancu(p) then
			razlog = "RanacPun"
			return
		end
		local m = p.mesta[tostring(n)]
		local o = L.nova(m.jele, m.drug)
		saDrugom = m.drug == true
		local j: Jela = { id = HttpService:GenerateGUID(false), biom = o.biom, nivo = o.nivo, sreca = o.sreca, kupljena = o.kupljena }
		Inventar.isprazniMesto(p, n)
		table.insert(p.ranac, j)
		p.statistika.spojeno += 1
		if saDrugom then
			p.statistika.spojenoDrug += 1
		end
		p.statistika.najveciNivo = math.max(p.statistika.najveciNivo, o.nivo)
		nova = table.clone(j)
	end)
	if nova then
		M.Spojeno:Fire(igrac, nova, saDrugom)
		proveriCiljeve(igrac)
	end
	return nova, razlog
end

------------------------------------------------------------------ spajanje sa drugom

type Ponuda = { igrac: Player, jelaId: string, potvrdio: boolean }
local ponude: { [Player]: { [number]: Ponuda } } = {} -- vlasnik placa -> 1 = vlasnikova, 2 = gostova

local function ponudjena(p: Ponuda?): Jela?
	local profil = p and Profili.dohvati(p.igrac)
	if not p or not profil then
		return nil
	end
	local j = Inventar.nadjiJelu(profil, p.jelaId)
	return j
end

local function prikaziDrug(vlasnik: Player)
	local plac = Plac.placIgraca(vlasnik)
	if not plac then
		return
	end
	local t = ponude[vlasnik] or {}
	for i = 1, 2 do
		local x = t[i]
		Prikaz.postaviDrug(plac, i, ponudjena(x), if x then x.igrac.DisplayName else nil, x ~= nil and x.potvrdio)
	end
end

local function naPlacu(igrac: Player, plac: Model): boolean
	local koren = igrac.Character and igrac.Character:FindFirstChild("HumanoidRootPart")
	if not koren or not koren:IsA("BasePart") then
		return false
	end
	local l = plac:GetPivot():PointToObjectSpace(koren.Position)
	local r = KPlac.VELICINA / 2 + K.DRUG_RUB
	return math.abs(l.X) <= r and math.abs(l.Z) <= r
end

-- Izmena ponude skida obe potvrde: niko ne potvrđuje jelu koju nije video.
local function promeniPonudu(vlasnik: Player, i: number, nova: Ponuda?)
	local t = ponude[vlasnik] or {}
	ponude[vlasnik] = t
	t[i] = nova :: any
	for _, x in t do
		x.potvrdio = false
	end
	prikaziDrug(vlasnik)
end

local function vlasnikPoId(id: any): Player?
	local n = Provera.ceoBroj(id)
	return if n then Players:GetPlayerByUserId(n) else nil
end

local function drugStavi(igrac: Player, vlasnikId: any, jelaId: any)
	local vlasnik = vlasnikPoId(vlasnikId)
	local id = Provera.string(jelaId, KonfigProfila.ID_MAX_DUZINA)
	local plac = vlasnik and Plac.placIgraca(vlasnik)
	if not vlasnik or not id or not plac or uRundi(igrac) then
		return
	end
	local i = if igrac == vlasnik then 1 else 2
	local stara = ponude[vlasnik] and ponude[vlasnik][i]
	if stara and stara.igrac ~= igrac then
		poruka(igrac, "Someone else is already merging here.", "Info")
		return
	end
	if id == "" then
		if stara then
			promeniPonudu(vlasnik, i, nil)
		end
		return
	end
	local profil = Profili.dohvati(igrac)
	local j = profil and Inventar.nadjiJelu(profil, id)
	if not j or not naPlacu(igrac, plac) then
		return
	end
	if j.kupljena then -- Roblox: plaćene slučajne nagrade ne idu drugom igraču
		poruka(igrac, "Shop trees can only merge with your own trees.", "Info")
		return
	end
	if not L.mozeDaRaste(j.nivo) then
		poruka(igrac, "This tree already has 4 stars.", "Info")
		return
	end
	promeniPonudu(vlasnik, i, { igrac = igrac, jelaId = id, potvrdio = false })
end

local function spojiSaDrugom(vlasnik: Player, a: Ponuda, b: Ponuda)
	local pa, pb = Profili.dohvati(a.igrac), Profili.dohvati(b.igrac)
	local ja, jb = ponudjena(a), ponudjena(b)
	if not pa or not pb or not ja or not jb then
		promeniPonudu(vlasnik, if ja then 2 else 1, nil)
		return
	end
	local function obojici(tekst: string)
		poruka(a.igrac, tekst, "Info")
		poruka(b.igrac, tekst, "Info")
		a.potvrdio, b.potvrdio = false, false
		prikaziDrug(vlasnik)
	end
	if ja.biom ~= jb.biom or ja.nivo ~= jb.nivo then
		obojici("Both trees must be the same.")
		return
	end
	local ma, mb = Inventar.slobodnoMesto(pa), Inventar.slobodnoMesto(pb)
	if not ma or not mb then
		obojici(`{(if ma then b else a).igrac.DisplayName} needs a free merge spot.`)
		return
	end
	-- sve je provereno i ništa ne čeka (bez yield-a), pa se obe strane upišu ili nijedna
	local sada = os.time()
	local function upisi(ko: Player, mesto: number, moja: Jela, drugova: Jela)
		local kopija = table.clone(drugova)
		kopija.id = HttpService:GenerateGUID(false)
		Profili.izmeni(ko, function(p)
			local ok, razlog = Inventar.staviSaDrugom(p, mesto, moja.id, kopija, sada, uzmiTrajanje(p, moja.nivo))
			if not ok then
				warn("[TillDawn] Spajanje sa drugom: " .. tostring(razlog))
			end
		end)
		task.spawn(Profili.sacuvajSada, ko)
	end
	local ca, cb = table.clone(ja), table.clone(jb)
	upisi(a.igrac, ma, ca, cb)
	upisi(b.igrac, mb, cb, ca)
	ponude[vlasnik] = nil
	prikaziDrug(vlasnik)
	for _, ko in { a.igrac, b.igrac } do
		poruka(ko, `Merged with {(if ko == a.igrac then b else a).igrac.DisplayName}! A lucky {ca.nivo + 1} star tree is growing in your grove.`, "Nagrada")
	end
end

local function drugPotvrdi(igrac: Player, vlasnikId: any, potvrda: any)
	local vlasnik = vlasnikPoId(vlasnikId)
	local t = vlasnik and ponude[vlasnik]
	if not vlasnik or not t or type(potvrda) ~= "boolean" or uRundi(igrac) then
		return
	end
	local a, b = t[1], t[2]
	-- potvrda važi samo dok su obe jele na panjevima
	if not a or not b or (a.igrac ~= igrac and b.igrac ~= igrac) then
		return
	end
	local moja = if a.igrac == igrac then a else b
	moja.potvrdio = potvrda
	if a.potvrdio and b.potvrdio then
		spojiSaDrugom(vlasnik, a, b)
	else
		prikaziDrug(vlasnik)
	end
end

-- Skini ponude onih koji su otišli sa placa, u rundu ili više nemaju tu jelu.
local function ocistiPonude()
	for vlasnik, t in table.clone(ponude) do
		local plac = Plac.placIgraca(vlasnik)
		if not plac then
			ponude[vlasnik] = nil
			continue
		end
		for i, x in table.clone(t) do
			if not x.igrac.Parent or uRundi(x.igrac) or not ponudjena(x) or not naPlacu(x.igrac, plac) then
				promeniPonudu(vlasnik, i, nil)
			end
		end
	end
end

------------------------------------------------------------------ powerup za rundu

local function izaberiPowerup(igrac: Player, strana: any, id: any)
	local s = Provera.izbor(strana, { "Tragac", "Cuvar" })
	local x = Provera.string(id, KonfigProfila.ID_MAX_DUZINA)
	if not s or not x or uRundi(igrac) then
		return
	end
	if x ~= "" then
		local konfig = KP.powerup(x)
		if not konfig or konfig.strana ~= s then
			return
		end
	end
	Profili.izmeni(igrac, function(p)
		Inventar.izaberiPowerup(p, if x == "" then nil else x, s)
	end)
end

------------------------------------------------------------------ prikaz placa i bina

-- Bina: na 3 mesta stoje jele iz ranca i čekaju da ih vlasnik otvori (L.naBinu).
-- Dok se jela otvara (već nije u rancu), prikazuje se na svom mestu umesto one koja je sledeća.
type NaBini = { [number]: { id: string, jela: L.OpisJele } }
local naBini: { [Player]: NaBini } = {} -- otvaraju se
local stoje: { [Player]: { [number]: string } } = {} -- mesto -> id jele iz ranca
local bileNa: { [Player]: { [string]: number } } = {} -- id -> mesto, i za jelu koja je upravo otišla iz ranca

local function prikaziBinu(igrac: Player)
	local plac = Plac.placIgraca(igrac)
	local p = Profili.dohvati(igrac)
	if not plac or not p then
		return
	end
	local jele: { [number]: Prikaz.NaBini } = {}
	for i, id in stoje[igrac] or {} do
		local j = Inventar.nadjiJelu(p, id)
		if j then
			jele[i] = { id = id, jela = j, otvara = false }
		end
	end
	for i, x in naBini[igrac] or {} do
		jele[i] = { id = x.id, jela = x.jela, otvara = true }
	end
	Prikaz.postaviBinu(plac, jele)
end

local function rasporediBinu(igrac: Player, p: Profil)
	local pre = stoje[igrac] or {}
	local novo = L.naBinu(p.ranac, pre)
	local mesta: { [string]: number } = {}
	for _, t in { pre, novo } do
		for i, id in t do
			mesta[id] = i
		end
	end
	stoje[igrac], bileNa[igrac] = novo, mesta
	prikaziBinu(igrac)
end

local function skiniSaBine(igrac: Player, id: string)
	for i, x in naBini[igrac] or {} do
		if x.id == id then
			naBini[igrac][i] = nil
			prikaziBinu(igrac)
			return
		end
	end
end

local zakazano: { [Player]: boolean } = {}
local function osvezi(igrac: Player)
	if zakazano[igrac] then
		return
	end
	zakazano[igrac] = true
	task.defer(function()
		zakazano[igrac] = nil
		local plac = Plac.placIgraca(igrac)
		local p = Profili.dohvati(igrac)
		if plac and p then
			Prikaz.osvezi(plac, igrac.DisplayName, p)
			rasporediBinu(igrac, p)
		end
	end)
end

local function poveziOtvaranje()
	local Otvaranje = require(TDS:WaitForChild("Otvaranje"):WaitForChild("Otvaranje")) :: any
	local stigle: { [Player]: { any } } = {} -- sve jele jednog otvaranja stignu u istom frejmu
	Otvaranje.Otvoreno:Connect(function(igrac: Player, r: any)
		if stigle[igrac] then
			table.insert(stigle[igrac], r)
			return
		end
		stigle[igrac] = { r }
		task.defer(function()
			local sve = stigle[igrac]
			stigle[igrac] = nil
			if not igrac.Parent then
				return
			end
			local t: NaBini = {}
			local bez: { any } = {}
			for _, x in sve do
				local i = (bileNa[igrac] or {})[x.jelaId]
				if i and not t[i] then
					t[i] = { id = x.jelaId, jela = x.jela }
				else
					table.insert(bez, x) -- otvorena iz prozora, nije stajala na bini
				end
			end
			for _, x in bez do
				for _, i in if #sve == 1 then { 2, 1, 3 } else { 1, 2, 3 } do
					if not t[i] then
						t[i] = { id = x.jelaId, jela = x.jela }
						break
					end
				end
			end
			for _, x in sve do
				task.delay(60, skiniSaBine, igrac, x.jelaId) -- ako klijent ne javi da je karta viđena
			end
			naBini[igrac] = t
			prikaziBinu(igrac)
		end)
	end)
	Otvaranje.Vidjeno:Connect(skiniSaBine)
end

------------------------------------------------------------------ statistika runde

local function poveziRundu()
	local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda")) :: any
	local cuvar: Player? = nil
	local ucesnici: { Player } = {}
	Runda.Pocela:Connect(function(_, c: Player?, tragaci: { Player })
		cuvar = c
		ucesnici = table.clone(tragaci)
		if c then
			table.insert(ucesnici, c)
		end
	end)
	-- ko sam izađe iz runde, ta runda mu se ne broji (ni runde ni pobede)
	if Runda.Preskocio then
		Runda.Preskocio:Connect(function(igrac: Player)
			local i = table.find(ucesnici, igrac)
			if i then
				table.remove(ucesnici, i)
			end
		end)
	end
	Runda.Zavrsena:Connect(function(pobednik: string)
		for _, igrac in ucesnici do
			local jeCuvar = igrac == cuvar
			-- ispao tragač više nema ulogu, pa je uloga na kraju = preživeo (i kad čuvar pobedi sa pola uhvaćenih, ako stoji)
			local stanje = igrac:GetAttribute("TD_Stanje")
			local preziveo = not jeCuvar and Runda.uloga(igrac) == "Tragac" and stanje ~= "Ispao" and (pobednik == "Tragaci" or stanje ~= "Pao")
			Profili.izmeni(igrac, function(p)
				p.statistika.runde += 1
				if pobednik == (if jeCuvar then "Cuvar" else "Tragaci") then
					p.statistika.pobede += 1
				end
				if preziveo then
					p.statistika.prezivljeno += 1
				end
			end)
			proveriCiljeve(igrac)
		end
		ucesnici = {}
		cuvar = nil
	end)
end

------------------------------------------------------------------ pokretanje

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	RemotesServer.odgovaraj("Plac_Spoji", M.spoji, { poSekundi = 4, rafal = 8 })
	RemotesServer.odgovaraj("Plac_SpojiSve", M.spojiSve, { poSekundi = 1, rafal = 3 })
	RemotesServer.odgovaraj("Plac_Ubrzaj", M.ubrzaj, { poSekundi = 3, rafal = 6 })
	RemotesServer.odgovaraj("Plac_Uzmi", M.uzmi, { poSekundi = 4, rafal = 10 })
	RemotesServer.slusaj("Plac_DrugStavi", drugStavi, { poSekundi = 3, rafal = 6 })
	RemotesServer.slusaj("Plac_DrugPotvrdi", drugPotvrdi, { poSekundi = 3, rafal = 6 })
	RemotesServer.slusaj("Plac_Powerup", izaberiPowerup, { poSekundi = 4, rafal = 8 })

	Profili.Promenjen:Connect(osvezi)
	-- jele iz runde odmah zauzimaju binu, i kad na njoj stoje starije
	task.spawn(function()
		local Ranac = require(TDS:WaitForChild("Ranac"):WaitForChild("Ranac")) :: any
		Ranac.Dodeljeno:Connect(function(igrac: Player, jele: { Jela })
			if #jele > 0 then
				stoje[igrac] = nil
				osvezi(igrac)
			end
		end)
	end)
	local function dodeljen(igrac: Player)
		skratiStara(igrac)
		proveriCiljeve(igrac)
		osvezi(igrac)
	end
	Plac.Dodeljen:Connect(dodeljen)
	for _, igrac in Players:GetPlayers() do
		if Plac.placIgraca(igrac) then
			dodeljen(igrac)
		end
	end

	Players.PlayerRemoving:Connect(function(igrac)
		ponude[igrac] = nil
		naBini[igrac], stoje[igrac], bileNa[igrac] = nil, nil, nil
		for vlasnik, t in table.clone(ponude) do
			if t[2] and t[2].igrac == igrac then
				promeniPonudu(vlasnik, 2, nil)
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			ocistiPonude()
			for igrac in table.clone(naBini) do
				if uRundi(igrac) then
					naBini[igrac] = nil
					prikaziBinu(igrac)
				end
			end
		end
	end)
	task.spawn(poveziOtvaranje)
	task.spawn(poveziRundu)
end

return M
