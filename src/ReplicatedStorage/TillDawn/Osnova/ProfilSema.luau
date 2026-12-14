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
]]

local Tipovi = require(script.Parent.Tipovi)
local KonfigJela = require(script.Parent.KonfigJela)
local C = require(script.Parent.KonfigCiklusa)

type Profil = Tipovi.Profil

local S = {}

S.VERZIJA = 1

function S.novi(sada: number): Profil
	return {
		verzija = S.VERZIJA,
		pare = C.POCETNE_PARE,
		ukupnoZaradjeno = 0,
		brojSlotova = C.POCETNI_SLOTOVI,
		gaj = {},
		kolekcija = {},
		kupljeno = {},
		oprema = {},
		opremljeno = {},
		dubina = {},
		statistika = { noci = 0, uhvacen = 0, odbranjeno = 0, prodato = 0 },
		poslednjiIzlazak = 0,
		prviUlazak = sada,
		tutorijal = {},
	}
end

-- Koraci migracije: KORACI_MIGRACIJE[n] prevodi podatke iz verzije n u n+1.
local KORACI_MIGRACIJE: { [number]: (any) -> any } = {}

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
			noci = math.floor(broj(st.noci, 0, 0)),
			uhvacen = math.floor(broj(st.uhvacen, 0, 0)),
			odbranjeno = math.floor(broj(st.odbranjeno, 0, 0)),
			prodato = math.floor(broj(st.prodato, 0, 0)),
		}
	end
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
