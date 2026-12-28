--!strict
--[[
	PROFILI  (ModuleScript "Profili" u ServerScriptService.TillDawn.Osnova) — podaci igrača, samo server

	Učitava profil iz DataStore-a sa zaključavanjem sesije (session lock), čuva ga na svakih
	AUTOSAVE_SEKUNDI, pri izlasku i pri gašenju servera (BindToClose).
	Profil menja SAMO server i SAMO preko ovog modula (izmeni / dodajPare / oduzmiPare),
	da bi se znalo šta treba sačuvati i poslati klijentu.

	Format u DataStore-u "TillDawn_Profili_v1", ključ "p_<UserId>":
	  { profil = Tipovi.Profil, zakljucano = { server = JobId, vreme = os.time() }? }

	API:
	  Profili.pokreni()
	  Profili.dohvati(igrac) -> Profil?               -- SAMO ČITANJE (ne menjaj tabelu direktno!)
	  Profili.cekaj(igrac, maxSekundi?) -> Profil?    -- čeka učitavanje (podr. 30 s)
	  Profili.izmeni(igrac, fn(profil)) -> boolean    -- jedina dozvoljena izmena; fn ne sme da čeka (yield)
	  Profili.dodajPare(igrac, iznos, razlog) -> boolean
	  Profili.oduzmiPare(igrac, iznos, razlog) -> boolean   -- false ako nema dovoljno (ništa se ne menja)
	  Profili.offlineSekundi(igrac) -> number         -- koliko je bio odsutan pre ovog ulaska (0 za novog)
	  Profili.preIzlaska(fn(igrac, profil))           -- poziva se sinhrono pre poslednjeg čuvanja (bez yield-a)
	  Profili.sacuvajSada(igrac) -> boolean           -- odmah sačuvaj (čeka); true = zapisano (kupovina za Robux)
	  Profili.uProbi(igrac) -> boolean                -- igra sa probnim profilom (vidi proba)
	  Profili.proba(igrac, da) -> boolean             -- da: igra sa praznim profilom koji se NE čuva; ne: vrati pravi
	  Signali: Profili.Ucitan(igrac, profil), Profili.Promenjen(igrac, profil),
	           Profili.PareSePromenile(igrac, nove, razlika, razlog)

	Igrač (atributi, server ih postavlja): TD_Ucitan = true kad je profil spreman, Novcici = broj
	(valuta skrivalice), Pare = broj (nasleđeno). leaderstats.Coins = novcici.

	U Studiju: bez "Enable Studio Access to API Services" radi sa privremenim profilom (ne čuva se).
	Isto kad je workspace atribut TD_BezCuvanja = true (samo Studio).
	Kad DataStore ne radi na pravom serveru, igrač dobija poruku i biva izbačen (bolje nego da
	prepišemo njegov napredak praznim profilom).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DSS = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Osnova = RS:WaitForChild("TillDawn"):WaitForChild("Osnova")
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local ProfilSema = require(Osnova:WaitForChild("ProfilSema"))
local C = require(Osnova:WaitForChild("KonfigCiklusa"))
local Signal = require(Osnova:WaitForChild("Signal"))
local RemotesServer = require(script.Parent:WaitForChild("RemotesServer"))

type Profil = Tipovi.Profil

local IME_STORA = "TillDawn_Profili_v1"

type Stanje = {
	profil: Profil,
	offline: number,
	bezCuvanja: boolean, -- Studio bez DataStore-a: ništa se ne čuva
	izgubljen: boolean, -- drugi server je preuzeo zaključavanje: više ne pišemo
	otpusten: boolean, -- profil otključan (izlazak): autosave koji kasni više ne sme da ga zaključa
	slanjeZakazano: boolean,
	pravi: Profil?, -- dok traje proba: pravi profil čeka ovde i samo on se čuva
}

local M = {}

M.Ucitan = Signal.novi()
M.Promenjen = Signal.novi()
M.PareSePromenile = Signal.novi()

local stanja: { [Player]: Stanje } = {}
local preIzlaskaFn: { (Player, Profil) -> () } = {}
local store: DataStore? = nil
local pokrenut = false
local gasiSe = false

local function kljuc(igrac: Player): string
	return "p_" .. igrac.UserId
end

local function jobId(): string
	return if game.JobId ~= "" then game.JobId else "studio"
end

------------------------------------------------------------------ klijent i atributi

local function osveziPrikaz(igrac: Player, p: Profil)
	igrac:SetAttribute("Pare", p.pare)
	igrac:SetAttribute("Novcici", p.novcici)
	local ls = igrac:FindFirstChild("leaderstats")
	local coins = ls and ls:FindFirstChild("Coins") :: NumberValue?
	if coins then
		coins.Value = p.novcici
	end
end

local function zakaziSlanje(igrac: Player)
	local s = stanja[igrac]
	if not s or s.slanjeZakazano then
		return
	end
	s.slanjeZakazano = true
	task.delay(0.25, function()
		local s2 = stanja[igrac]
		if s2 and igrac.Parent then
			s2.slanjeZakazano = false
			RemotesServer.posalji("Profil_Stanje", igrac, ProfilSema.pregled(s2.profil))
		end
	end)
end

------------------------------------------------------------------ DataStore

local function pokusaj(opis: string, fn: () -> ()): boolean
	for i = 1, 3 do
		local ok, greska = pcall(fn)
		if ok then
			return true
		end
		warn(("[TillDawn] DataStore %s, pokušaj %d: %s"):format(opis, i, tostring(greska)))
		task.wait(i * 2)
	end
	return false
end

type Ucitavanje = "ok" | "zakljucano" | "greska"

local function ucitajIzStora(igrac: Player): (Ucitavanje, any)
	local ds = store :: DataStore
	for _ = 1, C.ZAKLJUCAVANJE_POKUSAJA do
		local status: Ucitavanje = "greska"
		local podaci: any = nil
		local ok = pokusaj("učitavanje " .. igrac.UserId, function()
			ds:UpdateAsync(kljuc(igrac), function(stari: any)
				local sada = os.time()
				if type(stari) == "table" and type(stari.zakljucano) == "table" then
					local z = stari.zakljucano
					local tudj = z.server ~= jobId()
					local svez = type(z.vreme) == "number" and sada - z.vreme < C.ZAKLJUCAVANJE_ISTEK
					if tudj and svez then
						status = "zakljucano"
						return nil -- ništa ne pišemo
					end
				end
				status = "ok"
				podaci = if type(stari) == "table" then stari.profil else nil
				return { profil = podaci, zakljucano = { server = jobId(), vreme = sada } }
			end, { igrac.UserId })
		end)
		if not ok then
			return "greska", nil
		end
		if status == "ok" then
			return "ok", podaci
		end
		task.wait(C.ZAKLJUCAVANJE_PAUZA)
		if not igrac.Parent then
			return "greska", nil
		end
	end
	return "zakljucano", nil
end

-- otkljucaj = true pri izlasku i gašenju servera
-- vraća true kad je profil stvarno zapisan (ili kad se u Studiju namerno ne čuva)
local function sacuvajUStore(igrac: Player, s: Stanje, otkljucaj: boolean): boolean
	if s.bezCuvanja then
		return true
	end
	if s.izgubljen or not store then
		return false
	end
	local ds = store :: DataStore
	local profil = s.pravi or s.profil
	if otkljucaj then
		s.otpusten = true
		profil.poslednjiIzlazak = os.time()
	elseif s.otpusten then
		return false
	end
	local kopija = ProfilSema.migriraj(profil, os.time()) -- čista kopija, bez referenci na živu tabelu
	local zapisano = false
	local ok = pokusaj("čuvanje " .. igrac.UserId, function()
		ds:UpdateAsync(kljuc(igrac), function(stari: any)
			zapisano = false
			if not otkljucaj and s.otpusten then
				return nil -- izlazak je u međuvremenu otključao profil
			end
			if type(stari) == "table" and type(stari.zakljucano) == "table" and stari.zakljucano.server ~= jobId() then
				s.izgubljen = true -- drugi server ga je preuzeo (npr. posle isteka); ne prepisujemo
				return nil
			end
			zapisano = true
			return {
				profil = kopija,
				zakljucano = if otkljucaj then nil else { server = jobId(), vreme = os.time() },
			}
		end, { igrac.UserId })
	end)
	if s.izgubljen then
		warn(("[TillDawn] profil %d je otvoren na drugom serveru; ovaj server ga više ne čuva"):format(igrac.UserId))
	end
	return ok and zapisano
end

------------------------------------------------------------------ ulazak i izlazak

local function napraviLeaderstats(igrac: Player)
	if igrac:FindFirstChild("leaderstats") then
		return
	end
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Coins"
	coins.Parent = ls
	ls.Parent = igrac
end

local function igracUsao(igrac: Player)
	if stanja[igrac] then
		return
	end
	local sada = os.time()
	local profil: Profil
	local bezCuvanja = false

	if not store then
		if RunService:IsStudio() then
			warn("[TillDawn] DataStore nije dostupan u Studiju: privremeni profil (ništa se ne čuva).")
			profil = ProfilSema.novi(sada)
			bezCuvanja = true
		else
			igrac:Kick("Could not load your save. Please rejoin in a minute.")
			return
		end
	else
		local status, podaci = ucitajIzStora(igrac)
		if not igrac.Parent then
			-- izašao dok smo učitavali: otključaj ako smo zaključali
			if status == "ok" then
				local privremeno: Stanje = {
					profil = ProfilSema.migriraj(podaci, sada),
					offline = 0,
					bezCuvanja = false,
					izgubljen = false,
					otpusten = false,
					slanjeZakazano = false,
				}
				sacuvajUStore(igrac, privremeno, true)
			end
			return
		end
		if status == "zakljucano" then
			igrac:Kick("Your save is still open on another server. Please rejoin in a minute.")
			return
		elseif status == "greska" then
			if RunService:IsStudio() then
				warn("[TillDawn] DataStore greška u Studiju: privremeni profil (ništa se ne čuva).")
				profil = ProfilSema.novi(sada)
				bezCuvanja = true
			else
				igrac:Kick("Could not load your save. Please rejoin in a minute.")
				return
			end
		else
			profil = ProfilSema.migriraj(podaci, sada)
		end
	end

	local offline = if profil.poslednjiIzlazak > 0 then math.max(0, sada - profil.poslednjiIzlazak) else 0
	local s: Stanje = {
		profil = profil,
		offline = offline,
		bezCuvanja = bezCuvanja,
		izgubljen = false,
		otpusten = false,
		slanjeZakazano = false,
	}
	stanja[igrac] = s
	napraviLeaderstats(igrac)
	osveziPrikaz(igrac, profil)
	igrac:SetAttribute("TD_Ucitan", true)
	RemotesServer.posalji("Profil_Stanje", igrac, ProfilSema.pregled(profil))
	M.Ucitan:Fire(igrac, profil)
end

local function igracIzasao(igrac: Player)
	local s = stanja[igrac]
	if not s then
		return
	end
	for _, fn in preIzlaskaFn do
		local ok, greska = pcall(fn, igrac, s.profil)
		if not ok then
			warn("[TillDawn] preIzlaska: " .. tostring(greska))
		end
	end
	sacuvajUStore(igrac, s, true)
	stanja[igrac] = nil
end

------------------------------------------------------------------ API

function M.dohvati(igrac: Player): Profil?
	local s = stanja[igrac]
	return if s then s.profil else nil
end

function M.cekaj(igrac: Player, maxSekundi: number?): Profil?
	local kraj = os.clock() + (maxSekundi or 30)
	while igrac.Parent and os.clock() < kraj do
		local s = stanja[igrac]
		if s then
			return s.profil
		end
		task.wait(0.1)
	end
	return M.dohvati(igrac)
end

function M.izmeni(igrac: Player, fn: (Profil) -> ()): boolean
	local s = stanja[igrac]
	if not s then
		return false
	end
	local starePare = s.profil.pare
	fn(s.profil)
	local p = s.profil
	if p.pare ~= p.pare or p.pare < 0 then
		warn("[TillDawn] izmeni: pare su postale neispravne, vraćam " .. tostring(starePare))
		p.pare = starePare
	end
	p.pare = math.min(p.pare, C.MAX_PARE)
	osveziPrikaz(igrac, p)
	zakaziSlanje(igrac)
	M.Promenjen:Fire(igrac, p)
	return true
end

function M.dodajPare(igrac: Player, iznos: number, razlog: string): boolean
	if type(iznos) ~= "number" or iznos ~= iznos or iznos < 0 or iznos == math.huge then
		return false
	end
	local s = stanja[igrac]
	if not s then
		return false
	end
	M.izmeni(igrac, function(p)
		p.pare += iznos
		p.ukupnoZaradjeno = math.min(p.ukupnoZaradjeno + iznos, C.MAX_PARE)
	end)
	M.PareSePromenile:Fire(igrac, s.profil.pare, iznos, razlog)
	return true
end

function M.oduzmiPare(igrac: Player, iznos: number, razlog: string): boolean
	if type(iznos) ~= "number" or iznos ~= iznos or iznos < 0 or iznos == math.huge then
		return false
	end
	local s = stanja[igrac]
	if not s or s.profil.pare < iznos then
		return false
	end
	M.izmeni(igrac, function(p)
		p.pare -= iznos
	end)
	M.PareSePromenile:Fire(igrac, s.profil.pare, -iznos, razlog)
	return true
end

function M.offlineSekundi(igrac: Player): number
	local s = stanja[igrac]
	return if s then s.offline else 0
end

function M.preIzlaska(fn: (Player, Profil) -> ())
	table.insert(preIzlaskaFn, fn)
end

function M.proba(igrac: Player, da: boolean): boolean
	local s = stanja[igrac]
	if not s or (s.pravi ~= nil) == da then
		return false
	end
	if da then
		s.pravi = s.profil
		s.profil = ProfilSema.novi(os.time())
	else
		s.profil = s.pravi :: Profil
		s.pravi = nil
	end
	return M.izmeni(igrac, function() end) -- prikaz, klijent i plac čitaju nov profil
end

function M.uProbi(igrac: Player): boolean
	local s = stanja[igrac]
	return s ~= nil and s.pravi ~= nil
end

function M.sacuvajSada(igrac: Player): boolean
	local s = stanja[igrac]
	return s ~= nil and sacuvajUStore(igrac, s, false)
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	local ok, ds = pcall(DSS.GetDataStore, DSS, IME_STORA)
	store = if ok then ds else nil
	-- Samo Studio: workspace atribut TD_BezCuvanja = true (postavi pre Play-a) -> privremeni profil,
	-- ništa se ne čuva i pravi profil se ne zaključava (probe koje bi ostavile test podatke).
	if RunService:IsStudio() and workspace:GetAttribute("TD_BezCuvanja") == true then
		warn("[TillDawn] TD_BezCuvanja: privremeni profili, ništa se ne čuva.")
		store = nil
	end

	RemotesServer.odgovaraj("Profil_Zahtev", function(igrac: Player)
		local s = stanja[igrac]
		return if s then ProfilSema.pregled(s.profil) else nil
	end, { poSekundi = 1, rafal = 3, trebaProfil = false })

	Players.PlayerAdded:Connect(igracUsao)
	for _, igrac in Players:GetPlayers() do
		task.spawn(igracUsao, igrac)
	end
	Players.PlayerRemoving:Connect(function(igrac)
		if not gasiSe then
			igracIzasao(igrac)
		end
	end)

	-- autosave: igrači raspoređeni kroz period da ne udare DataStore odjednom
	task.spawn(function()
		while not gasiSe do
			local lista = {}
			for igrac in stanja do
				table.insert(lista, igrac)
			end
			local razmak = if #lista > 0 then C.AUTOSAVE_SEKUNDI / #lista else C.AUTOSAVE_SEKUNDI
			if #lista == 0 then
				task.wait(razmak)
			end
			for _, igrac in lista do
				task.wait(razmak)
				local s = stanja[igrac]
				if gasiSe then
					break
				end
				if s and igrac.Parent then
					sacuvajUStore(igrac, s, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		gasiSe = true
		local preostalo = 0
		for igrac in stanja do
			preostalo += 1
			task.spawn(function()
				igracIzasao(igrac)
				preostalo -= 1
			end)
		end
		local kraj = os.clock() + 25
		while preostalo > 0 and os.clock() < kraj do
			task.wait(0.1)
		end
	end)
end

return M
