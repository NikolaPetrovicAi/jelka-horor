--!strict
--[[
	SPAJANJE LOGIKA  (ModuleScript "SpajanjeLogika" u ReplicatedStorage.TillDawn.Plac) — čiste funkcije

	Server (Spajanje) odlučuje, klijent istim funkcijama prikazuje. Test: python3 testovi/spajanje.py <luau>

	  L.trajanje(nivoNove, prvo) -> s
	  L.cena(ostalo) -> novčića                               za skraćenje čekanja (KonfigSpajanja.SKRACENJE)
	  L.ubrzaj(ostalo) -> (plati, novoOstalo)                 jednom po jeli (Mesto.skraceno); novčići ne mogu da je završe
	  L.zavrsi(mesto, sada) -> boolean                        MENJA mesto: gotova odmah (samo Robux); false = nema šta da se završi
	  L.nova(jele, drug) -> { biom, nivo, sreca? }             jela koja nastaje (spajaju se samo dve iste)
	  L.mozeDaRaste(nivo) -> boolean                           false = jela je već najviši nivo
	  L.ponude(ranac) -> { Ponuda }                            parovi: po jedan za svake dve iste jele, najviši nivo prvi
	  L.sviParovi(ranac, najvise) -> { { a, b } }              "Merge all pairs": najviši nivoi prvi
	  L.brojMesta(statistika) -> number                        3 + ispunjeni ciljevi redom
	  L.naBinu(ranac, stoje) -> { [1..3]: id }                 koje jele iz ranca stoje na bini
	  L.napredak(statistika, mesto) -> (ima, treba)
	  L.stepen(brojMesta) -> 1..4
	  L.vreme(sekundi) -> "0:42" | "42:10" | "2:31:07"
	  L.uTekst(jela) -> string;  L.izTeksta(string) -> OpisJele?      atribut TD_Jela: "biom|nivo|sreca"
]]

local Osnova = script.Parent.Parent.Osnova
local K = require(script.Parent.KonfigSpajanja)
local KP = require(Osnova.KonfigProfila)
local Tipovi = require(Osnova.Tipovi)

type Jela = Tipovi.Jela
export type OpisJele = { biom: string, nivo: number, sreca: number?, kupljena: boolean? }
export type Ponuda = { a: Jela, b: Jela, nova: OpisJele }

local L = {}

function L.trajanje(nivoNove: number, prvo: boolean): number
	if prvo then
		return K.TRAJANJE_PRVO
	end
	return K.TRAJANJE[nivoNove] or K.TRAJANJE[KP.NIVO_MAX]
end

function L.cena(ostalo: number): number
	return math.max(0, math.ceil(ostalo * K.SKRACENJE / K.SEKUNDI_PO_NOVCICU))
end

function L.ubrzaj(ostalo: number): (number, number)
	return L.cena(ostalo), ostalo * (1 - K.SKRACENJE)
end

-- i početak se pomeri, da traka i mesec skoče do kraja
function L.zavrsi(m: Tipovi.Mesto?, sada: number): boolean
	if not m or m.kraj <= sada then
		return false
	end
	m.pocetak = math.max(0, m.pocetak - (m.kraj - sada))
	m.kraj = sada
	return true
end

function L.mozeDaRaste(nivo: number): boolean
	return nivo < KP.NIVO_MAX
end

function L.nova(jele: { Jela }, drug: boolean?): OpisJele
	local a, b = jele[1], jele[2]
	local sreca = math.max(a.sreca or 0, b.sreca or 0, if drug then K.SRECA_DRUG else 0)
	return {
		biom = a.biom,
		nivo = math.min(a.nivo + 1, KP.NIVO_MAX),
		sreca = if sreca > 0 then sreca else nil,
		kupljena = if a.kupljena or b.kupljena then true else nil,
	}
end

------------------------------------------------------------------ parovi

-- Iste jele (isti biom i nivo) iz ranca; najviši nivo prvi, pa redom po KP.BIOMI. Jela na najvišem nivou se ne spaja.
local function grupisi(ranac: { Jela }): { { Jela } }
	local lista: { { Jela } } = {}
	for nivo = KP.NIVO_MAX - 1, 1, -1 do
		for _, biom in KP.BIOMI do
			local iste: { Jela } = {}
			for _, j in ranac do
				if j.biom == biom and j.nivo == nivo then
					table.insert(iste, j)
				end
			end
			if #iste >= 2 then
				table.insert(lista, iste)
			end
		end
	end
	return lista
end

function L.ponude(ranac: { Jela }): { Ponuda }
	local izlaz: { Ponuda } = {}
	for _, iste in grupisi(ranac) do
		table.insert(izlaz, { a = iste[1], b = iste[2], nova = L.nova({ iste[1], iste[2] }) })
	end
	return izlaz
end

function L.sviParovi(ranac: { Jela }, najvise: number): { { a: string, b: string } }
	local izlaz: { { a: string, b: string } } = {}
	for _, iste in grupisi(ranac) do
		for i = 1, #iste - 1, 2 do
			if #izlaz >= najvise then
				return izlaz
			end
			table.insert(izlaz, { a = iste[i].id, b = iste[i + 1].id })
		end
	end
	return izlaz
end

------------------------------------------------------------------ bina

-- Jela koja već stoji ostaje na svom mestu; prazna mesta (prvo sredina) pune najnovije jele iz ranca.
local RED_BINE = { 2, 1, 3 }
function L.naBinu(ranac: { Jela }, stoje: { [number]: string }): { [number]: string }
	local uRancu: { [string]: boolean } = {}
	for _, j in ranac do
		uRancu[j.id] = true
	end
	local izlaz: { [number]: string } = {}
	local zauzete: { [string]: boolean } = {}
	for _, i in RED_BINE do
		local id = stoje[i]
		if id and uRancu[id] and not zauzete[id] then
			izlaz[i] = id
			zauzete[id] = true
		end
	end
	local n = #ranac
	for _, i in RED_BINE do
		while not izlaz[i] and n > 0 do
			local id = ranac[n].id
			n -= 1
			if not zauzete[id] then
				izlaz[i] = id
				zauzete[id] = true
			end
		end
	end
	return izlaz
end

------------------------------------------------------------------ ciljevi i izgled

function L.napredak(statistika: any, mesto: number): (number, number)
	local c = K.CILJEVI[mesto]
	if not c then
		return 0, 0
	end
	local v = statistika[c.polje]
	return math.min(if type(v) == "number" then v else 0, c.broj), c.broj
end

function L.brojMesta(statistika: any): number
	local n = KP.MESTA_POCETNO
	while n < KP.MESTA_MAX do
		local ima, treba = L.napredak(statistika, n + 1)
		if treba == 0 or ima < treba then
			break
		end
		n += 1
	end
	return n
end

function L.stepen(brojMesta: number): number
	local s = 1
	for i, od in K.STEPENI do
		if brojMesta >= od then
			s = i
		end
	end
	return s
end

------------------------------------------------------------------ tekst

function L.vreme(sekundi: number): string
	local s = math.max(0, math.ceil(sekundi))
	local h, m = s // 3600, s % 3600 // 60
	if h > 0 then
		return ("%d:%02d:%02d"):format(h, m, s % 60)
	end
	return ("%d:%02d"):format(m, s % 60)
end

function L.uTekst(j: OpisJele): string
	return ("%s|%d|%s"):format(j.biom, j.nivo, tostring(j.sreca or 0))
end

function L.izTeksta(t: any): OpisJele?
	if type(t) ~= "string" then
		return nil
	end
	local d = string.split(t, "|")
	local nivo, sreca = tonumber(d[2]), tonumber(d[3])
	if not KP.JE_BIOM[d[1]] or not nivo then
		return nil
	end
	return { biom = d[1], nivo = nivo, sreca = if sreca and sreca > 0 then sreca else nil }
end

return table.freeze(L)
