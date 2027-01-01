--!strict
--[[
	PROFIL ŠEMA  (ModuleScript "ProfilSema" u ReplicatedStorage.TillDawn.Osnova) — čiste funkcije

	Novi profil, migracija starih verzija i popravka loših podataka (posle učitavanja iz DataStore-a).
	Koristi je server (Profili). Klijent je ne treba.

	API:
	  ProfilSema.VERZIJA
	  ProfilSema.novi(sada) -> Profil
	  ProfilSema.migriraj(podaci: any, sada) -> Profil   (nil/loše -> novi; starija verzija -> nova; popravlja tipove)
	  ProfilSema.pregled(profil) -> ProfilPregled         (kopija za klijenta)

	Kad menjaš šemu: povećaj VERZIJA, dodaj korak u KORACI_MIGRACIJE, dodaj test u testovi/osnova.spec.luau.

	Verzije:
	  1  Till Dawn tycoon (14.12.): pare, gaj, kolekcija, kupljeno, oprema...
	  2  skrivalica (21.12.): ranac, mesta za spajanje, powerupi, izabrani powerup, pity, skinovi,
	     brojacCuvar, statistika runde/pobede/uhvatio, novcici (25.12., kreću od 0). Polja iz v1 ostaju (NASLEĐENO), ništa se ne briše.
	  3  4 jele umesto 12 (1.1.2027): jela više nema vrstu, samo biom i nivo 1..4; jedan pity za celu jelu.
]]

local Tipovi = require(script.Parent.Tipovi)
local KonfigJela = require(script.Parent.KonfigJela)
local C = require(script.Parent.KonfigCiklusa)
local K = require(script.Parent.KonfigProfila)
local Inventar = require(script.Parent.Inventar)

type Profil = Tipovi.Profil

local S = {}

S.VERZIJA = 3

function S.novi(sada: number): Profil
	return {
		verzija = S.VERZIJA,
		ranac = {},
		brojMesta = K.MESTA_POCETNO,
		mesta = {},
		powerupi = {},
		izabraniPowerup = nil,
		izabraniCuvar = nil,
		pity = {},
		skinovi = { posedovani = {}, obuceni = {} },
		novcici = 0,
		brojacCuvar = 0,
		kupovine = {},
		starterKupljen = false,
		velikiRanac = false,
		cuvarZeton = 0,
		zavrsenja = 0,
		prodavnicaBiom = K.BIOMI[1],
		pare = C.POCETNE_PARE,
		ukupnoZaradjeno = 0,
		brojSlotova = C.POCETNI_SLOTOVI,
		gaj = {},
		kolekcija = {},
		kupljeno = {},
		oprema = {},
		opremljeno = {},
		dubina = {},
		statistika = { runde = 0, pobede = 0, uhvacen = 0, uhvatio = 0, noci = 0, odbranjeno = 0, prodato = 0, prezivljeno = 0, spojeno = 0, spojenoDrug = 0, najveciNivo = 0 },
		poslednjiIzlazak = 0,
		prviUlazak = sada,
		tutorijal = {},
	}
end

-- Koraci migracije: KORACI_MIGRACIJE[n] prevodi podatke iz verzije n u n+1.
-- Posle koraka, migriraj() ionako popravlja i dopunjuje sva polja, pa korak radi samo ono
-- što popravka ne može da pogodi sama (promena značenja polja).
local KORACI_MIGRACIJE: { [number]: (any) -> any } = {
	-- 1 -> 2: skrivalica. Nova polja kreću prazna (novi() ih dopuni); stara ostaju netaknuta.
	-- Polja v2 koja su možda tu od ranije (ne bi trebalo) se brišu da ne bi bila pogrešno pročitana.
	[1] = function(d: any): any
		for _, ime in { "ranac", "brojMesta", "mesta", "powerupi", "izabraniPowerup", "pity", "skinovi", "brojacCuvar" } do
			d[ime] = nil
		end
		return d
	end,
	-- 2 -> 3: vrsta jele se briše (biom ostaje), sve iznad 4 zvezdice postaje 4. Par koji bi se spojio u više od 4
	-- vraća se u ranac (kraj = -1 popraviSkrivalicu čita kao loše mesto), da se dve najbolje jele ne stope u jednu.
	-- Pity: za isto pravilo ostaje veći od dva stara brojača (tragač, čuvar).
	[2] = function(d: any): any
		local function jela(j: any)
			if type(j) == "table" then
				j.vrsta = nil
				if type(j.nivo) == "number" and j.nivo > K.NIVO_MAX then
					j.nivo = K.NIVO_MAX
				end
			end
		end
		for _, j in if type(d.ranac) == "table" then d.ranac else {} do
			jela(j)
		end
		for _, m in if type(d.mesta) == "table" then d.mesta else {} do
			if type(m) == "table" and type(m.jele) == "table" then
				for _, j in m.jele do
					jela(j)
					if type(j) == "table" and j.nivo == K.NIVO_MAX then
						m.kraj = -1
					end
				end
			end
		end
		if type(d.pity) == "table" then
			local novi: { [string]: number } = {}
			for k, n in d.pity do
				local ostatak = if type(k) == "string" then string.match(k, "^Powerup_%a-_(.+)$") else nil
				if ostatak and type(n) == "number" and n == n then
					local kljuc = "Jela_" .. ostatak
					novi[kljuc] = math.max(novi[kljuc] or 0, n)
				end
			end
			d.pity = novi
		end
		return d
	end,
}

local function broj(v: any, podrazumevano: number, min: number?, max: number?): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return podrazumevano
	end
	if min and v < min then
		return min
	end
	if max and v > max then
		return max
	end
	return v
end

local function mapaBool(v: any): { [string]: boolean }
	local izlaz = {}
	if type(v) == "table" then
		for k, x in v do
			if type(k) == "string" and x == true then
				izlaz[k] = true
			end
		end
	end
	return izlaz
end

local function mapaString(v: any): { [string]: string }
	local izlaz = {}
	if type(v) == "table" then
		for k, x in v do
			if type(k) == "string" and type(x) == "string" then
				izlaz[k] = x
			end
		end
	end
	return izlaz
end

-- Polja šeme v2. Pravilo: nijedna ispravna jela se ne gubi. Jela sa mesta koje više nije
-- otključano ili je pokvareno vraća se u ranac; ranac sme privremeno preći granicu samo tada
-- (igrač ne može da doda novu dok ne napravi mesta), pa ništa ne nestaje.
local function popraviSkrivalicu(p: Profil, d: any)
	p.brojMesta = math.floor(broj(d.brojMesta, K.MESTA_POCETNO, K.MESTA_POCETNO, K.MESTA_MAX))
	p.novcici = math.floor(broj(d.novcici, 0, 0, K.NOVCICA_MAX))
	p.brojacCuvar = math.floor(broj(d.brojacCuvar, 0, 0, 1e6))

	p.starterKupljen = d.starterKupljen == true
	p.velikiRanac = d.velikiRanac == true
	p.cuvarZeton = broj(d.cuvarZeton, 0, 0)
	p.zavrsenja = math.floor(broj(d.zavrsenja, 0, 0))
	if type(d.prodavnicaBiom) == "string" and K.JE_BIOM[d.prodavnicaBiom] then
		p.prodavnicaBiom = d.prodavnicaBiom
	end
	if type(d.kupovine) == "table" then
		for id, t in d.kupovine do
			if type(id) == "string" and type(t) == "number" then
				p.kupovine[id] = t
			end
		end
	end

	local videniId: { [string]: boolean } = {}
	local function uzmi(j: any): Tipovi.Jela?
		local ok = Inventar.ispravnaJela(j)
		if ok and not videniId[ok.id] then
			videniId[ok.id] = true
			return ok
		end
		return nil
	end

	local naVracanje: { Tipovi.Jela } = {}
	if type(d.mesta) == "table" then
		for kljuc, m in d.mesta do
			local n = tonumber(kljuc)
			local otkljucano = n ~= nil and n == math.floor(n) and n >= 1 and n <= p.brojMesta
			if type(m) == "table" and type(m.jele) == "table" then
				local jele: { Tipovi.Jela } = {}
				for _, j in m.jele do
					local ok = uzmi(j)
					if ok then
						table.insert(jele, ok)
					end
				end
				local kraj = broj(m.kraj, -1)
				if otkljucano and #jele == K.JELA_PO_MESTU and kraj >= 0 then
					p.mesta[tostring(n)] = { jele = jele, pocetak = broj(m.pocetak, kraj, 0, kraj), kraj = kraj, drug = if m.drug == true then true else nil, skraceno = if m.skraceno == true then true else nil }
				else
					if m.drug == true then
						table.remove(jele, 2) -- drugova kopija se ne vraća u ranac
					end
					for _, j in jele do
						table.insert(naVracanje, j)
					end
				end
			end
		end
	end

	if type(d.ranac) == "table" then
		for _, j in d.ranac do
			local ok = uzmi(j)
			if ok and #p.ranac < Inventar.ranacMax(p) then
				table.insert(p.ranac, ok)
			elseif ok then
				table.insert(naVracanje, ok)
			end
		end
	end
	for _, j in naVracanje do
		table.insert(p.ranac, j)
	end

	if type(d.powerupi) == "table" then
		for id, s in d.powerupi do
			if Inventar.ispravanId(id) and type(s) == "table" then
				local komada = math.floor(broj(s.broj, 0, 0, K.POWERUP_MAX_STAK))
				if komada >= 1 then
					p.powerupi[id] = {
						broj = komada,
						upotrebe = math.floor(broj(s.upotrebe, 1, 1, K.POWERUP_MAX_UPOTREBA)),
					}
				end
			end
		end
	end
	if type(d.izabraniPowerup) == "string" and p.powerupi[d.izabraniPowerup] then
		p.izabraniPowerup = d.izabraniPowerup
	end
	if type(d.izabraniCuvar) == "string" and p.powerupi[d.izabraniCuvar] then
		p.izabraniCuvar = d.izabraniCuvar
	end

	if type(d.pity) == "table" then
		for k, n in d.pity do
			local v = math.floor(broj(n, 0, 0, 1e6))
			if Inventar.ispravanId(k) and v > 0 then
				p.pity[k] = v
			end
		end
	end

	if type(d.skinovi) == "table" then
		if type(d.skinovi.posedovani) == "table" then
			for id, n in d.skinovi.posedovani do
				-- stari oblik { id = true } se prima kao 1
				local v = if n == true then 1 else math.floor(broj(n, 0, 0, 1e6))
				if Inventar.ispravanId(id) and v >= 1 then
					p.skinovi.posedovani[id] = v
				end
			end
		end
		if type(d.skinovi.obuceni) == "table" then
			for slot, id in d.skinovi.obuceni do
				if K.JE_SKIN_SLOT[slot] and type(id) == "string" and p.skinovi.posedovani[id] then
					p.skinovi.obuceni[slot] = id
				end
			end
		end
	end
end

function S.migriraj(podaci: any, sada: number): Profil
	if type(podaci) ~= "table" then
		return S.novi(sada)
	end
	local d = podaci
	local ver = broj(d.verzija, 1, 1)
	while ver < S.VERZIJA do
		local korak = KORACI_MIGRACIJE[ver]
		if korak then
			d = korak(d)
		end
		ver += 1
	end

	local p = S.novi(broj(d.prviUlazak, sada, 0))
	p.pare = broj(d.pare, C.POCETNE_PARE, 0, C.MAX_PARE)
	p.ukupnoZaradjeno = broj(d.ukupnoZaradjeno, 0, 0, C.MAX_PARE)
	p.brojSlotova = math.floor(broj(d.brojSlotova, C.POCETNI_SLOTOVI, C.POCETNI_SLOTOVI, C.MAX_SLOTOVA))
	p.poslednjiIzlazak = broj(d.poslednjiIzlazak, 0, 0)

	-- gaj: samo poznate vrste i postojeći slotovi; dupli uid se izbacuje
	local videniUid: { [string]: boolean } = {}
	if type(d.gaj) == "table" then
		for slot, j in d.gaj do
			local n = tonumber(slot)
			if
				n
				and n >= 1
				and n <= p.brojSlotova
				and n == math.floor(n)
				and type(j) == "table"
				and KonfigJela.vrsta(j.vrsta)
				and type(j.uid) == "string"
				and not videniUid[j.uid]
			then
				videniUid[j.uid] = true
				p.gaj[tostring(n)] = {
					uid = j.uid,
					vrsta = j.vrsta,
					bound = j.bound == true,
					posadjena = broj(j.posadjena, sada, 0),
					mutacija = if type(j.mutacija) == "string" then j.mutacija else nil,
				}
			end
		end
	end

	if type(d.kolekcija) == "table" then
		for id, u in d.kolekcija do
			if KonfigJela.vrsta(id) and type(u) == "table" then
				p.kolekcija[id] = {
					prvi = broj(u.prvi, sada, 0),
					broj = math.floor(broj(u.broj, 1, 0)),
					bound = math.floor(broj(u.bound, 0, 0)),
				}
			end
		end
	end

	p.kupljeno = mapaBool(d.kupljeno)
	p.oprema = mapaBool(d.oprema)
	p.opremljeno = mapaString(d.opremljeno)
	p.tutorijal = mapaBool(d.tutorijal)

	if type(d.dubina) == "table" then
		for biom, n in d.dubina do
			if type(biom) == "string" then
				p.dubina[biom] = math.floor(broj(n, 0, 0, #KonfigJela.POJASI))
			end
		end
	end

	if type(d.statistika) == "table" then
		local st = d.statistika
		p.statistika = {
			runde = math.floor(broj(st.runde, 0, 0)),
			pobede = math.floor(broj(st.pobede, 0, 0)),
			uhvacen = math.floor(broj(st.uhvacen, 0, 0)),
			uhvatio = math.floor(broj(st.uhvatio, 0, 0)),
			noci = math.floor(broj(st.noci, 0, 0)),
			odbranjeno = math.floor(broj(st.odbranjeno, 0, 0)),
			prodato = math.floor(broj(st.prodato, 0, 0)),
			prezivljeno = math.floor(broj(st.prezivljeno, 0, 0)),
			spojeno = math.floor(broj(st.spojeno, 0, 0)),
			spojenoDrug = math.floor(broj(st.spojenoDrug, 0, 0)),
			najveciNivo = math.floor(broj(st.najveciNivo, 0, 0, K.NIVO_MAX)),
		}
	end

	popraviSkrivalicu(p, d)
	return p
end

local function dubokaKopija(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local k = {}
	for a, b in t do
		k[a] = dubokaKopija(b)
	end
	return k
end

function S.pregled(p: Profil): Tipovi.ProfilPregled
	return dubokaKopija({
		ranac = p.ranac,
		brojMesta = p.brojMesta,
		mesta = p.mesta,
		powerupi = p.powerupi,
		izabraniPowerup = p.izabraniPowerup,
		izabraniCuvar = p.izabraniCuvar,
		pity = p.pity,
		skinovi = p.skinovi,
		novcici = p.novcici,
		starterKupljen = p.starterKupljen,
		velikiRanac = p.velikiRanac,
		cuvarZeton = p.cuvarZeton,
		zavrsenja = p.zavrsenja,
		pare = p.pare,
		brojSlotova = p.brojSlotova,
		gaj = p.gaj,
		kolekcija = p.kolekcija,
		kupljeno = p.kupljeno,
		oprema = p.oprema,
		opremljeno = p.opremljeno,
		dubina = p.dubina,
		statistika = p.statistika,
		tutorijal = p.tutorijal,
	})
end

return table.freeze(S)
