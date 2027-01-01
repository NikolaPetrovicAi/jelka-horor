--!strict
--[[
	INVENTAR  (ModuleScript "Inventar" u ReplicatedStorage.TillDawn.Osnova) — čiste funkcije, šema v2

	Ranac, mesta za spajanje, powerupi, pity i skinovi u profilu skrivalice.
	Funkcije MENJAJU profil koji dobiju, zato ih server zove SAMO unutar Profili.izmeni:

	  Profili.izmeni(igrac, function(p)
	      ok, razlog = Inventar.dodajJelu(p, Inventar.novaJela(HttpService:GenerateGUID(false), "Tragac", "Sever", 1))
	  end)

	Funkcije koje počinju sa "ima"/"moze"/"gotovo"/"slobodn"/"nadji" samo čitaju.
	Ovde je samo ČUVANJE podataka; pravila spajanja, otvaranja i šanse prave niti talasa 2.

	API (razlog je engleski kratak kod za log, ne tekst za igrača):
	  Inventar.novaJela(id, biom, nivo) -> Jela?                 nil ako je nešto neispravno
	  Inventar.ispravnaJela(j: any) -> Jela?                     kopija ispravne jele ili nil

	  Ranac
	  Inventar.ranacMax(p) -> number                             30, sa Game Pass-om 60
	  Inventar.slobodnoURancu(p) -> number
	  Inventar.imaMestaURancu(p, koliko?) -> boolean
	  Inventar.nadjiJelu(p, id) -> (Jela?, number?)              jela i indeks u rancu
	  Inventar.dodajJelu(p, jela, preko?) -> (boolean, string?)  "RanacPun" | "LosaJela" | "DupliId"; preko = true: sme i u pun ranac
	  Inventar.ukloniJelu(p, id) -> Jela?

	  Mesta za spajanje (ključ "1".."10")
	  Inventar.mestoOtkljucano(p, n) -> boolean
	  Inventar.mestoSlobodno(p, n) -> boolean                    otključano i prazno
	  Inventar.slobodnoMesto(p) -> number?                       prvo slobodno
	  Inventar.otkljucajMesto(p) -> boolean                      brojMesta + 1 (do MESTA_MAX)
	  Inventar.mozeNaMesto(p, idA, idB) -> (boolean, string?)    obe u rancu, isti biom i isti nivo
	  Inventar.staviNaMesto(p, n, idA, idB, sada, trajanje) -> (boolean, string?)
	                                                             premešta 2 jele iz ranca na mesto n
	  Inventar.staviSaDrugom(p, n, mojaId, drugova, sada, trajanje) -> (boolean, string?)
	                                                             moja jela iz ranca + kopija drugove (sa NOVIM id-jem)
	  Inventar.gotovo(p, n, sada) -> boolean                     spajanje završeno (i dok je bio offline)
	  Inventar.preostalo(p, n, sada) -> number                   sekundi do kraja (0 = gotovo ili prazno)
	  Inventar.isprazniMesto(p, n) -> { Jela }?                  skine jele sa mesta (talas 2 od njih pravi novu)

	  Powerupi
	  Inventar.brojPowerupa(p, id) -> number
	  Inventar.dodajPowerup(p, id, upotrebePoKomadu, kolicina?) -> boolean
	  Inventar.upotrebiPowerup(p, id, upotrebePoKomadu) -> boolean   1 pritisak; kad se komad potroši, kreće sledeći
	  Inventar.potrosiKomad(p, id, upotrebePoKomadu) -> boolean      ceo komad (pasivni na kraju runde)
	  Inventar.izaberiPowerup(p, id?, strana?) -> boolean             nil = bez powerupa; strana "Cuvar" = izbor za čuvara

	  Pity
	  Inventar.pity(p, kljuc) -> number
	  Inventar.povecajPity(p, kljuc, za?) -> number
	  Inventar.resetujPity(p, kljuc)

	  Skinovi
	  Inventar.dodajSkin(p, id) -> boolean                       true = nov (prvi put), false = duplikat ili loš id
	  Inventar.imaSkin(p, id) -> boolean
	  Inventar.kupiSkin(p, id, slot, cena) -> (boolean, razlog?)  skine novčiće, doda skin i obuče ga; "Imas" | "NemaNovcica" | "Zahtev"
	  Inventar.obuci(p, slot, id?) -> boolean                    nil = skini
]]

local Tipovi = require(script.Parent.Tipovi)
local K = require(script.Parent.KonfigProfila)

type Profil = Tipovi.Profil
type Jela = Tipovi.Jela

local I = {}

------------------------------------------------------------------ pomoćne

local function ceoBroj(v: any, min: number, max: number): number?
	if type(v) ~= "number" or v ~= v or v ~= math.floor(v) or v < min or v > max then
		return nil
	end
	return v
end

-- id: neprazan string do ID_MAX_DUZINA znakova, bez kontrolnih znakova
function I.ispravanId(v: any): boolean
	return type(v) == "string" and #v > 0 and #v <= K.ID_MAX_DUZINA and not string.find(v, "%c")
end

function I.ispravnaJela(j: any): Jela?
	if type(j) ~= "table" then
		return nil
	end
	local nivo = ceoBroj(j.nivo, 1, K.NIVO_MAX)
	if not I.ispravanId(j.id) or not K.JE_BIOM[j.biom] or not nivo then
		return nil
	end
	local sreca = j.sreca
	if type(sreca) ~= "number" or sreca ~= sreca or sreca <= 0 then
		sreca = nil
	end
	return {
		id = j.id,
		biom = j.biom,
		nivo = nivo,
		sreca = if sreca then math.min(sreca, K.SRECA_MAX) else nil,
		kupljena = if j.kupljena == true then true else nil,
	}
end

function I.novaJela(id: string, biom: string, nivo: number): Jela?
	return I.ispravnaJela({ id = id, biom = biom, nivo = nivo })
end

local function kljucMesta(n: number): string?
	local c = ceoBroj(n, 1, K.MESTA_MAX)
	return if c then tostring(c) else nil
end

local function idPostoji(p: Profil, id: string): boolean
	for _, j in p.ranac do
		if j.id == id then
			return true
		end
	end
	for _, m in p.mesta do
		for _, j in m.jele do
			if j.id == id then
				return true
			end
		end
	end
	return false
end

------------------------------------------------------------------ ranac

function I.ranacMax(p: { velikiRanac: boolean }): number
	return if p.velikiRanac then K.RANAC_MAX_PAS else K.RANAC_MAX
end

function I.slobodnoURancu(p: Profil): number
	return math.max(0, I.ranacMax(p) - #p.ranac)
end

function I.imaMestaURancu(p: Profil, koliko: number?): boolean
	return I.slobodnoURancu(p) >= (koliko or 1)
end

function I.nadjiJelu(p: Profil, id: string): (Jela?, number?)
	for i, j in p.ranac do
		if j.id == id then
			return j, i
		end
	end
	return nil, nil
end

function I.dodajJelu(p: Profil, jela: Jela, preko: boolean?): (boolean, string?)
	local j = I.ispravnaJela(jela)
	if not j then
		return false, "LosaJela"
	end
	if not preko and not I.imaMestaURancu(p) then
		return false, "RanacPun"
	end
	if idPostoji(p, j.id) then
		return false, "DupliId"
	end
	table.insert(p.ranac, j)
	return true, nil
end

function I.ukloniJelu(p: Profil, id: string): Jela?
	local j, i = I.nadjiJelu(p, id)
	if j and i then
		table.remove(p.ranac, i)
	end
	return j
end

------------------------------------------------------------------ mesta za spajanje

function I.mestoOtkljucano(p: Profil, n: number): boolean
	return ceoBroj(n, 1, p.brojMesta) ~= nil
end

function I.mestoSlobodno(p: Profil, n: number): boolean
	local k = kljucMesta(n)
	return k ~= nil and I.mestoOtkljucano(p, n) and p.mesta[k] == nil
end

function I.slobodnoMesto(p: Profil): number?
	for n = 1, p.brojMesta do
		if p.mesta[tostring(n)] == nil then
			return n
		end
	end
	return nil
end

function I.otkljucajMesto(p: Profil): boolean
	if p.brojMesta >= K.MESTA_MAX then
		return false
	end
	p.brojMesta += 1
	return true
end

function I.mozeNaMesto(p: Profil, idA: string, idB: string): (boolean, string?)
	if idA == idB then
		return false, "IstaJela"
	end
	local a = I.nadjiJelu(p, idA)
	local b = I.nadjiJelu(p, idB)
	if not a or not b then
		return false, "NemaJele"
	end
	if a.biom ~= b.biom then
		return false, "RazniBiomi"
	end
	if a.nivo ~= b.nivo then
		return false, "RazniNivoi"
	end
	return true, nil
end

function I.staviNaMesto(p: Profil, n: number, idA: string, idB: string, sada: number, trajanje: number): (boolean, string?)
	if not I.mestoSlobodno(p, n) then
		return false, "MestoZauzeto"
	end
	if type(trajanje) ~= "number" or trajanje ~= trajanje or trajanje < 0 or trajanje == math.huge then
		return false, "LoseTrajanje"
	end
	local ok, razlog = I.mozeNaMesto(p, idA, idB)
	if not ok then
		return false, razlog
	end
	local a = I.ukloniJelu(p, idA) :: Jela
	local b = I.ukloniJelu(p, idB) :: Jela
	p.mesta[tostring(n)] = { jele = { a, b }, pocetak = sada, kraj = sada + trajanje }
	return true, nil
end

function I.staviSaDrugom(p: Profil, n: number, mojaId: string, drugova: Jela, sada: number, trajanje: number): (boolean, string?)
	if not I.mestoSlobodno(p, n) then
		return false, "MestoZauzeto"
	end
	if type(trajanje) ~= "number" or trajanje ~= trajanje or trajanje < 0 or trajanje == math.huge then
		return false, "LoseTrajanje"
	end
	local a = I.nadjiJelu(p, mojaId)
	local b = I.ispravnaJela(drugova)
	if not a or not b then
		return false, "NemaJele"
	end
	if idPostoji(p, b.id) then
		return false, "DupliId"
	end
	if a.biom ~= b.biom then
		return false, "RazniBiomi"
	end
	if a.nivo ~= b.nivo then
		return false, "RazniNivoi"
	end
	I.ukloniJelu(p, mojaId)
	p.mesta[tostring(n)] = { jele = { a, b }, pocetak = sada, kraj = sada + trajanje, drug = true }
	return true, nil
end

function I.gotovo(p: Profil, n: number, sada: number): boolean
	local k = kljucMesta(n)
	local m = if k then p.mesta[k] else nil
	return m ~= nil and sada >= m.kraj
end

function I.preostalo(p: Profil, n: number, sada: number): number
	local k = kljucMesta(n)
	local m = if k then p.mesta[k] else nil
	return if m then math.max(0, m.kraj - sada) else 0
end

function I.isprazniMesto(p: Profil, n: number): { Jela }?
	local k = kljucMesta(n)
	local m = if k then p.mesta[k] else nil
	if not k or not m then
		return nil
	end
	p.mesta[k] = nil
	return m.jele
end

------------------------------------------------------------------ powerupi

local function ispravneUpotrebe(v: any): number?
	return ceoBroj(v, 1, K.POWERUP_MAX_UPOTREBA)
end

function I.brojPowerupa(p: Profil, id: string): number
	local s = p.powerupi[id]
	return if s then s.broj else 0
end

function I.dodajPowerup(p: Profil, id: string, upotrebePoKomadu: number, kolicina: number?): boolean
	local kol = ceoBroj(kolicina or 1, 1, K.POWERUP_MAX_STAK)
	local upotrebe = ispravneUpotrebe(upotrebePoKomadu)
	if not I.ispravanId(id) or not kol or not upotrebe then
		return false
	end
	local s = p.powerupi[id]
	if s then
		if s.broj + kol > K.POWERUP_MAX_STAK then
			return false
		end
		s.broj += kol
	else
		p.powerupi[id] = { broj = kol, upotrebe = upotrebe }
	end
	return true
end

function I.potrosiKomad(p: Profil, id: string, upotrebePoKomadu: number): boolean
	local s = p.powerupi[id]
	if not s then
		return false
	end
	s.broj -= 1
	if s.broj <= 0 then
		p.powerupi[id] = nil
		if p.izabraniPowerup == id then
			p.izabraniPowerup = nil
		end
		if p.izabraniCuvar == id then
			p.izabraniCuvar = nil
		end
	else
		s.upotrebe = ispravneUpotrebe(upotrebePoKomadu) or 1
	end
	return true
end

function I.upotrebiPowerup(p: Profil, id: string, upotrebePoKomadu: number): boolean
	local s = p.powerupi[id]
	if not s then
		return false
	end
	s.upotrebe -= 1
	if s.upotrebe <= 0 then
		I.potrosiKomad(p, id, upotrebePoKomadu)
	end
	return true
end

function I.izaberiPowerup(p: Profil, id: string?, strana: string?): boolean
	if id ~= nil and not p.powerupi[id] then
		return false
	end
	if strana == "Cuvar" then
		p.izabraniCuvar = id
	else
		p.izabraniPowerup = id
	end
	return true
end

------------------------------------------------------------------ pity

function I.pity(p: Profil, kljuc: string): number
	return p.pity[kljuc] or 0
end

function I.povecajPity(p: Profil, kljuc: string, za: number?): number
	if not I.ispravanId(kljuc) then
		return 0
	end
	local n = (p.pity[kljuc] or 0) + (ceoBroj(za or 1, 0, 1e6) or 0)
	p.pity[kljuc] = n
	return n
end

function I.resetujPity(p: Profil, kljuc: string)
	p.pity[kljuc] = nil
end

------------------------------------------------------------------ skinovi

function I.imaSkin(p: Profil, id: string): boolean
	return (p.skinovi.posedovani[id] or 0) > 0
end

function I.dodajSkin(p: Profil, id: string): boolean
	if not I.ispravanId(id) then
		return false
	end
	local n = p.skinovi.posedovani[id] or 0
	p.skinovi.posedovani[id] = n + 1
	return n == 0
end

function I.kupiSkin(p: Profil, id: string, slot: string, cena: number): (boolean, string?)
	if not (cena > 0) or not K.JE_SKIN_SLOT[slot] or not I.ispravanId(id) then
		return false, "Zahtev"
	end
	if I.imaSkin(p, id) then
		return false, "Imas" -- dupli klik ne naplaćuje dva puta
	end
	if p.novcici < cena then
		return false, "NemaNovcica"
	end
	p.novcici -= cena
	I.dodajSkin(p, id)
	return I.obuci(p, slot, id), nil
end

function I.obuci(p: Profil, slot: string, id: string?): boolean
	if not K.JE_SKIN_SLOT[slot] then
		return false
	end
	if id == nil then
		p.skinovi.obuceni[slot] = nil
		return true
	end
	if not I.imaSkin(p, id) then
		return false
	end
	p.skinovi.obuceni[slot] = id
	return true
end

return table.freeze(I)
