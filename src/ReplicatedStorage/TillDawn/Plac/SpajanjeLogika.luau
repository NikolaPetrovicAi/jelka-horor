--!strict
--[[
	SPAJANJE LOGIKA  (ModuleScript "SpajanjeLogika" u ReplicatedStorage.TillDawn.Plac) — čiste funkcije

	Server (Spajanje) odlučuje, klijent istim funkcijama prikazuje. Test: python3 testovi/spajanje.py <luau>

	  L.trajanje(nivoNove, prvo) -> s
	  L.cena(ostalo) -> novčića                               za skraćenje čekanja (KonfigSpajanja.SKRACENJE)
	  L.ubrzaj(ostalo) -> (plati, novoOstalo)                 jednom po jeli (Mesto.skraceno); novčići ne mogu da je završe
	  L.zavrsi(mesto, sada) -> boolean                        MENJA mesto: gotova odmah (samo Robux); false = nema šta da se završi
	  L.nova(jele, drug) -> { vrsta, biom, nivo, sreca? }      jela koja nastaje; biom = prva stavljena jela
	  L.mozeDaRaste(nivo) -> boolean                           false = jela je već najviši nivo
	  L.ponude(ranac) -> { Ponuda }                            parovi za izbor: po jedna za svaki mogući biom nove jele
	  L.sviParovi(ranac, najvise) -> { { a, b } }              "Merge all pairs": najviši nivoi prvi, isti biom sa istim
	  L.brojMesta(statistika) -> number                        3 + ispunjeni ciljevi redom
	  L.naBinu(ranac, stoje) -> { [1..3]: id }                 koje jele iz ranca stoje na bini
	  L.napredak(statistika, mesto) -> (ima, treba)
	  L.stepen(brojMesta) -> 1..4
	  L.vreme(sekundi) -> "0:42" | "42:10" | "2:31:07"
	  L.uTekst(jela) -> string;  L.izTeksta(string) -> OpisJele?      atribut TD_Jela: "vrsta|biom|nivo|sreca"
]]

local Osnova = script.Parent.Parent.Osnova
local K = require(script.Parent.KonfigSpajanja)
local KP = require(Osnova.KonfigProfila)
local Tipovi = require(Osnova.Tipovi)

type Jela = Tipovi.Jela
export type OpisJele = { vrsta: string, biom: string, nivo: number, sreca: number?, kupljena: boolean? }
export type Ponuda = { a: Jela, b: Jela, nova: OpisJele }

local L = {}

function L.trajanje(nivoNove: number, prvo: boolean): number
	if prvo then
		return K.TRAJANJE_PRVO
	end
	return K.TRAJANJE[nivoNove] or K.TRAJANJE_VISE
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
		vrsta = a.vrsta,
		biom = a.biom,
		nivo = a.nivo + 1,
		sreca = if sreca > 0 then sreca else nil,
		kupljena = if a.kupljena or b.kupljena then true else nil,
	}
end

------------------------------------------------------------------ parovi

-- ranac -> "vrsta|nivo" -> biom -> { Jela }
type PoBiomu = { [string]: { Jela } }
type Grupa = { vrsta: string, nivo: number, biomi: PoBiomu, broj: number }
local function grupisi(ranac: { Jela }): { Grupa }
	local poKljucu: { [string]: Grupa } = {}
	local lista: { Grupa } = {}
	for _, j in ranac do
		if L.mozeDaRaste(j.nivo) then
			local k = j.vrsta .. "|" .. j.nivo
			local g = poKljucu[k]
			if not g then
				g = { vrsta = j.vrsta, nivo = j.nivo, biomi = {}, broj = 0 }
				poKljucu[k] = g
				table.insert(lista, g)
			end
			g.biomi[j.biom] = g.biomi[j.biom] or {}
			table.insert(g.biomi[j.biom], j)
			g.broj += 1
		end
	end
	table.sort(lista, function(a: Grupa, b: Grupa): boolean
		if a.nivo ~= b.nivo then
			return a.nivo > b.nivo
		end
		return a.vrsta < b.vrsta
	end)
	return lista
end

function L.ponude(ranac: { Jela }): { Ponuda }
	local izlaz: { Ponuda } = {}
	for _, g in grupisi(ranac) do
		if g.broj < 2 then
			continue
		end
		for _, biom in KP.BIOMI do
			local moje = g.biomi[biom]
			if not moje then
				continue
			end
			local a = moje[1]
			local b: Jela? = moje[2]
			if not b then
				-- nema para iz istog bioma: uzmi iz bioma kog ima najviše
				local najvise = 0
				for _, drugi in KP.BIOMI do
					local t = g.biomi[drugi]
					if drugi ~= biom and t and #t > najvise then
						najvise = #t
						b = t[1]
					end
				end
			end
			if b then
				table.insert(izlaz, { a = a, b = b, nova = L.nova({ a, b }) })
			end
		end
	end
	return izlaz
end

function L.sviParovi(ranac: { Jela }, najvise: number): { { a: string, b: string } }
	local izlaz: { { a: string, b: string } } = {}
	for _, g in grupisi(ranac) do
		local ostaci: { Jela } = {}
		for _, biom in KP.BIOMI do
			local t: { Jela } = g.biomi[biom] or {}
			for i = 1, #t - 1, 2 do
				table.insert(izlaz, { a = t[i].id, b = t[i + 1].id })
			end
			if #t % 2 == 1 then
				table.insert(ostaci, t[#t])
			end
		end
		for i = 1, #ostaci - 1, 2 do
			table.insert(izlaz, { a = ostaci[i].id, b = ostaci[i + 1].id })
		end
	end
	while #izlaz > math.max(0, najvise) do
		table.remove(izlaz)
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
	return ("%s|%s|%d|%s"):format(j.vrsta, j.biom, j.nivo, tostring(j.sreca or 0))
end

function L.izTeksta(t: any): OpisJele?
	if type(t) ~= "string" then
		return nil
	end
	local d = string.split(t, "|")
	local nivo, sreca = tonumber(d[3]), tonumber(d[4])
	if not KP.JE_VRSTA[d[1]] or not KP.JE_BIOM[d[2]] or not nivo then
		return nil
	end
	return { vrsta = d[1], biom = d[2], nivo = nivo, sreca = if sreca and sreca > 0 then sreca else nil }
end

return table.freeze(L)
