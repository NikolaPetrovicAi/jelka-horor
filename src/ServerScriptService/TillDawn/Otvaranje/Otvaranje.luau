--!strict
--[[
	OTVARANJE  (ModuleScript "Otvaranje" u ServerScriptService.TillDawn.Otvaranje)

	Server otvara jele: proveri zahtev, IZVUČE nagradu i upiše je u profil PRE animacije. Klijent samo
	prikazuje poznat ishod, pa nagrada ne može da se izgubi ni da se namesti sa klijenta.

	  Otvaranje.otvori(igrac, { jelaId, ... }) -> Odgovor   1 do 3 jele iz ranca, najređa poslednja
	      razlog: "Zahtev" | "Runda" | "NemaJele" | "Pun" (999 istih powerupa)
	  Otvaranje.Otvoreno(igrac, rezultat)                    signal po jeli (statistika, Analytics)
	  Otvaranje.Vidjeno(igrac, jelaId)                       karta je na ekranu (Plac skida jelu sa bine)
	  Otvaranje.pokreni()

	Objava (Legendary i ređe) ide tek kad klijent javi da je karta na ekranu (Otvaranje_Vidjeno), da četa
	ne oda nagradu pre animacije; ako ne javi, posle OBJAVA_NAJKASNIJE ili kad igrač izađe.
	Legendary i Mythic vidi ovaj server, Secret vide SVI serveri (MessagingService).

	Samo Studio: remote Otvaranje_ProbaStudio(biom, retkost) da jelu iz koje sigurno ispada ta retkost
	(ako je taj biom nema, jelu iz prvog koji je ima; "Bilo" = 3 jele tog bioma).
]]

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local OsnovaRS = TD:WaitForChild("Osnova")
local Inventar = require(OsnovaRS:WaitForChild("Inventar"))
local KonfigProfila = require(OsnovaRS:WaitForChild("KonfigProfila"))
local Provera = require(OsnovaRS:WaitForChild("Provera"))
local Signal = require(OsnovaRS:WaitForChild("Signal"))
local Tipovi = require(OsnovaRS:WaitForChild("Tipovi"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local L = require(TD:WaitForChild("Otvaranje"):WaitForChild("OtvaranjeLogika"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))

local OsnovaS = SSS:WaitForChild("TillDawn"):WaitForChild("Osnova")
local Profili = require(OsnovaS:WaitForChild("Profili"))
local RemotesServer = require(OsnovaS:WaitForChild("RemotesServer"))

type Rezultat = L.Rezultat
type Odgovor = L.Odgovor

local M = {}
M.Otvoreno = Signal.novi()
M.Vidjeno = Signal.novi()

local rng = Random.new()
local pokrenut = false
local forsirano: { [string]: string } = {} -- samo Studio: jelaId -> retkost

------------------------------------------------------------------ objave

type Ceka = { ime: string, retkost: string, tip: string, id: string }
local cekaju: { [Player]: { [string]: Ceka } } = {}

local function objaviOvde(igracIme: string, userId: number, retkost: string, ime: string, plac: number?, drugiServer: boolean)
	RemotesServer.posaljiSvima("Otvaranje_Objava", {
		igrac = igracIme,
		userId = userId,
		retkost = retkost,
		ime = ime,
		plac = plac,
		drugiServer = drugiServer,
	})
end

local function objaviSvima(igrac: Player, c: Ceka)
	local poruka = { s = game.JobId, n = igrac.DisplayName, u = igrac.UserId, t = c.tip, i = c.id }
	task.spawn(function()
		for pokusaj = 1, 3 do
			local ok, greska = pcall(function()
				MessagingService:PublishAsync(KO.TEMA_PORUKA, poruka)
			end)
			if ok then
				return
			end
			warn("[TillDawn] Otvaranje: objava svim serverima nije uspela: " .. tostring(greska))
			task.wait(pokusaj * 2)
		end
	end)
end

local function objavi(igrac: Player, jelaId: string)
	local moje = cekaju[igrac]
	local c = moje and moje[jelaId]
	if not c then
		return
	end
	moje[jelaId] = nil
	local plac = igrac:GetAttribute("TD_Plac")
	objaviOvde(igrac.DisplayName, igrac.UserId, c.retkost, c.ime, if type(plac) == "number" then plac else nil, false)
	if L.barem(c.retkost, KO.OBJAVA_SVI_SERVERI_OD) then
		objaviSvima(igrac, c)
	end
end

local function zakaziObjavu(igrac: Player, r: Rezultat)
	if not L.barem(r.retkost, KO.OBJAVA_OD) then
		return
	end
	local moje = cekaju[igrac]
	if not moje then
		moje = {}
		cekaju[igrac] = moje
	end
	moje[r.jelaId] = { ime = r.ime, retkost = r.retkost, tip = r.tip, id = r.id }
	task.delay(KO.OBJAVA_NAJKASNIJE, objavi, igrac, r.jelaId)
end

-- Poruke sa drugih servera: ime nagrade i retkost uzimamo iz svog konfiga, ne iz poruke.
local red: { () -> () } = {}
local redRadi = false
local function uRed(fn: () -> ())
	if #red >= 10 then
		return
	end
	table.insert(red, fn)
	if redRadi then
		return
	end
	redRadi = true
	task.spawn(function()
		while #red > 0 do
			local f = table.remove(red, 1) :: () -> ()
			f()
			task.wait(3)
		end
		redRadi = false
	end)
end

local function primiObjavu(poruka: any)
	local d = poruka and poruka.Data
	if type(d) ~= "table" or d.s == game.JobId then
		return
	end
	local ime = Provera.string(d.n, 40)
	local userId = Provera.ceoBroj(d.u)
	local nagrada: any = if d.t == "Skin" then KS.skin(d.i) else KP.powerup(d.i)
	if not ime or not userId or not nagrada or not L.barem(nagrada.retkost, KO.OBJAVA_SVI_SERVERI_OD) then
		return
	end
	uRed(function()
		objaviOvde(ime, userId, nagrada.retkost, nagrada.ime, nil, true)
	end)
end

------------------------------------------------------------------ otvaranje

local function odbij(razlog: string): Odgovor
	return { ok = false, razlog = razlog, rezultati = {} }
end

local function uRundi(igrac: Player): boolean
	local u = igrac:GetAttribute("TD_Uloga")
	return u == "Tragac" or u == "Cuvar"
end

local function izvuci(jela: Tipovi.Jela, pity: { [string]: number }): (L.Ishod?, boolean)
	local f = forsirano[jela.id]
	if f then
		forsirano[jela.id] = nil
		for _, i in L.ishodi(jela.biom, jela.nivo) do
			if i.retkost == f then
				return i, false
			end
		end
	end
	return L.izvuci(jela, pity, rng:NextNumber())
end

-- Jedna jela: sve ili ništa (jela se skida tek kad je sigurno da nagrada može da se upiše).
local function otvoriJednu(p: Tipovi.Profil, id: string): (Rezultat?, string?)
	local jela = Inventar.nadjiJelu(p, id)
	if not jela then
		return nil, "NemaJele"
	end
	local ishod, pityPogodak = izvuci(jela, p.pity)
	if not ishod then
		return nil, "NemaJele"
	end
	local nov: boolean
	if ishod.tip == "Skin" then
		nov = not Inventar.imaSkin(p, ishod.id)
		Inventar.dodajSkin(p, ishod.id)
	else
		local konfig = KP.powerup(ishod.id)
		nov = Inventar.brojPowerupa(p, ishod.id) == 0
		if not konfig or not Inventar.dodajPowerup(p, ishod.id, konfig.upotrebe) then
			return nil, "Pun"
		end
	end
	Inventar.ukloniJelu(p, id)
	L.upisiPity(p.pity, jela, ishod.retkost, ishod.tip == "Skin" and not nov)
	return {
		jelaId = jela.id,
		jela = { biom = jela.biom, nivo = jela.nivo },
		tip = ishod.tip,
		id = ishod.id,
		ime = ishod.ime,
		opis = ishod.opis,
		retkost = ishod.retkost,
		slot = ishod.slot,
		nov = nov,
		pityPogodak = pityPogodak,
		pity = L.stanjePity(p.pity, jela.biom),
	},
		nil
end

local function proveriIds(ids: any): { string }?
	if type(ids) ~= "table" then
		return nil
	end
	local izlaz: { string } = {}
	local videni: { [string]: boolean } = {}
	for i = 1, KO.NAJVISE_ODJEDNOM + 1 do
		local v = ids[i]
		if v == nil then
			break
		end
		local id = Provera.string(v, KonfigProfila.ID_MAX_DUZINA)
		if not id or videni[id] or i > KO.NAJVISE_ODJEDNOM then
			return nil
		end
		videni[id] = true
		table.insert(izlaz, id)
	end
	return if #izlaz > 0 then izlaz else nil
end

function M.otvori(igrac: Player, ids: any): Odgovor
	local lista = proveriIds(ids)
	if not lista then
		return odbij("Zahtev")
	end
	if uRundi(igrac) then
		return odbij("Runda")
	end
	local rezultati: { Rezultat } = {}
	local razlog: string? = nil
	Profili.izmeni(igrac, function(p)
		for _, id in lista do
			local r, zasto = otvoriJednu(p, id)
			if r then
				table.insert(rezultati, r)
			else
				razlog = zasto
			end
		end
	end)
	if #rezultati == 0 then
		return odbij(razlog or "NemaJele")
	end
	local retko = false
	for _, r in rezultati do
		zakaziObjavu(igrac, r)
		retko = retko or L.barem(r.retkost, KO.OBJAVA_OD)
		M.Otvoreno:Fire(igrac, r)
	end
	if retko then
		task.spawn(Profili.sacuvajSada, igrac) -- najređe nagrade ne čekaju autosave
	end
	L.najredjePoslednje(rezultati)
	return { ok = true, razlog = nil, rezultati = rezultati }
end

------------------------------------------------------------------ viđeno (Skip Animation za retke tek posle prvog puta)

-- retkosti koje je igrač stvarno dobio, a karta još nije potvrđena
local nevidjeno: { [Player]: { [string]: string } } = {}
M.Otvoreno:Connect(function(igrac: Player, r: Rezultat)
	local t = nevidjeno[igrac]
	if not t then
		t = {}
		nevidjeno[igrac] = t
	end
	t[r.jelaId] = r.retkost
end)

local function vidjeno(igrac: Player, jelaId: any)
	local id = Provera.string(jelaId, KonfigProfila.ID_MAX_DUZINA)
	local t = nevidjeno[igrac]
	local retkost = id and t and t[id]
	if not id or not t or not retkost then
		return
	end
	t[id] = nil
	local kljuc = L.kljucVidjeno(retkost)
	local p = Profili.dohvati(igrac)
	if p and not (p.tutorijal.Otvaranje_Prvo and p.tutorijal[kljuc]) then
		Profili.izmeni(igrac, function(q)
			q.tutorijal.Otvaranje_Prvo = true
			q.tutorijal[kljuc] = true
		end)
	end
	M.Vidjeno:Fire(igrac, id)
	objavi(igrac, id)
end

------------------------------------------------------------------ Studio proba

local function biomSa(retkost: string, prvo: string): string?
	local redom = { prvo, table.unpack(KonfigProfila.BIOMI) }
	for _, b in redom do
		for _, i in L.ishodi(b, 1) do
			if i.retkost == retkost then
				return b
			end
		end
	end
	return nil
end

local function proba(igrac: Player, biom_: any, retkost: any)
	if not RunService:IsStudio() then
		return
	end
	local biom = Provera.izbor(biom_, KonfigProfila.BIOMI :: any)
	if not biom then
		return
	end
	local sigurna = if type(retkost) == "string" then biomSa(retkost, biom) else nil
	Profili.izmeni(igrac, function(p)
		for _ = 1, if sigurna then 1 else 3 do
			local j = Inventar.novaJela(HttpService:GenerateGUID(false), sigurna or biom, if sigurna then 1 else rng:NextInteger(1, KonfigProfila.NIVO_MAX))
			if j and Inventar.dodajJelu(p, j) and sigurna then
				forsirano[j.id] = retkost
			end
		end
	end)
end

------------------------------------------------------------------ pokretanje

-- Predstava (klijent) prikazuje pravi 3D model skina, a ServerStorage ne vidi: kopija bez skripti ide u ReplicatedStorage.
local function kopirajSkinove()
	local td = ServerStorage:FindFirstChild("TillDawn")
	local izvor = td and td:FindFirstChild("Skinovi")
	local cilj = TD:WaitForChild("OtvaranjeFX")
	if not izvor or cilj:FindFirstChild("Skinovi") then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "Skinovi"
	for _, d in izvor:GetDescendants() do
		if d:IsA("Model") and KS.skin(d.Name) and not f:FindFirstChild(d.Name) then
			-- otisci imaju poseban model za prikaz (izvoz/otisci_prikaz); bez njega ide sam skin
			local prikaz = izvor:FindFirstChild("Prikaz_" .. d.Name, true)
			local k = (if prikaz and prikaz:IsA("Model") then prikaz else d):Clone()
			k.Name = d.Name
			for _, x in k:GetDescendants() do
				if x:IsA("LuaSourceContainer") then
					x:Destroy()
				end
			end
			k.Parent = f
		end
	end
	f.Parent = cilj
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	kopirajSkinove()
	RemotesServer.odgovaraj("Otvaranje_Otvori", M.otvori, { poSekundi = 2, rafal = 4 })
	RemotesServer.slusaj("Otvaranje_Vidjeno", vidjeno, { poSekundi = 4, rafal = 8 })
	RemotesServer.slusaj("Otvaranje_ProbaStudio", proba)

	Players.PlayerRemoving:Connect(function(igrac)
		local moje = cekaju[igrac]
		if moje then
			for id in table.clone(moje) do
				objavi(igrac, id)
			end
		end
		cekaju[igrac] = nil
		nevidjeno[igrac] = nil
	end)

	task.spawn(function()
		for pokusaj = 1, 5 do
			local ok, greska = pcall(function()
				MessagingService:SubscribeAsync(KO.TEMA_PORUKA, primiObjavu)
			end)
			if ok then
				return
			end
			warn("[TillDawn] Otvaranje: pretplata na objave nije uspela: " .. tostring(greska))
			task.wait(pokusaj * 5)
		end
	end)
end

return M
