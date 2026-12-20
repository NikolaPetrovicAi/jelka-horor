--!strict
--[[
	PLAC LOGIKA  (ModuleScript "PlacLogika" u ReplicatedStorage.TillDawn.Plac) — nit T7, čiste funkcije

	Bez `game`: radi i u testovima (testovi/plac.spec.luau). Server (Plac) odlučuje, klijent (UI) prikazuje.

	API:
	  PlacLogika.efekti(kupljeno) -> Efekat                     zbir efekata kupljenih dugmića (svetlo = najveće)
	  PlacLogika.brojSlotova(kupljeno, trenutno?) -> number     3..#SLOTOVI (10); bez dugmića = trenutno (nadogradnja), sa dugmićima iz kupljenog
	  PlacLogika.jeKupljeno(dugme, kupljeno, oprema) -> boolean
	  PlacLogika.dostupni(kupljeno, oprema) -> { id }           mogu da se kupe sad (uslov ispunjen), po ceni
	  PlacLogika.mozeKupiti(id, kupljeno, oprema, pare) -> (boolean, razlog?)
	  PlacLogika.vidljiviModeli(kupljeno) -> { [id]: true }     kupljeno minus ono što je zamenjeno
	  PlacLogika.zaradaPoSekundi(gaj, keepUid?, kupljeno) -> $/s
	  PlacLogika.offlineIsplata(gaj, sekundi, kupljeno) -> $
	  PlacLogika.slobodanSlot(gaj, brojSlotova, zeljeni?) -> number?
	  PlacLogika.najredjaNezasticena(gaj) -> (JelaUGaju?, slot?)
	  PlacLogika.slotLokalno(n) -> (x, z)                       lokalna pozicija slota na placu
	  PlacLogika.centarPlaca(broj) -> (x, z);  PlacLogika.smerPlaca(broj) -> (dx, dz)  (kapija gleda u smeru dx, dz)
]]

local Osnova = script.Parent.Parent.Osnova
local K = require(script.Parent.KonfigPlaca)
local C = require(Osnova.KonfigCiklusa)
local KonfigJela = require(Osnova.KonfigJela)
local Ekonomija = require(Osnova.Ekonomija)
local Tipovi = require(Osnova.Tipovi)

type JelaUGaju = Tipovi.JelaUGaju
type Efekat = K.Efekat
type Dugme = K.Dugme

local L = {}

function L.jeKupljeno(d: Dugme, kupljeno: { [string]: boolean }, oprema: { [string]: boolean }): boolean
	if d.oprema then
		return oprema[d.id] == true
	end
	return kupljeno[d.id] == true
end

function L.efekti(kupljeno: { [string]: boolean }): Efekat
	local e: Efekat = {}
	for _, id in K.REDOSLED do
		local d = K.DUGMICI[id]
		if kupljeno[id] and not d.oprema then
			local f = d.efekat
			if f.slotovi then
				e.slotovi = (e.slotovi or 0) + f.slotovi
			end
			if f.zaradaBonus then
				e.zaradaBonus = (e.zaradaBonus or 0) + f.zaradaBonus
			end
			if f.offlineBonus then
				e.offlineBonus = (e.offlineBonus or 0) + f.offlineBonus
			end
			if f.zid then
				e.zid = (e.zid or 0) + f.zid
			end
			if f.svetlo then
				e.svetlo = math.max(e.svetlo or 0, f.svetlo)
			end
			if f.upozorenje then
				e.upozorenje = (e.upozorenje or 0) + f.upozorenje
			end
			if f.zamka then
				e.zamka = (e.zamka or 0) + f.zamka
			end
			if f.zvono then
				e.zvono = true
			end
			if f.krug then
				e.krug = (e.krug or 0) + f.krug
			end
			if f.radnik then
				e.radnik = f.radnik
			end
		end
	end
	-- zamenjeno dugme (Fence pod Stone Wall) više ne daje zid
	for id in kupljeno do
		local d = K.DUGMICI[id]
		if d and d.zamenjuje and kupljeno[d.zamenjuje] then
			local stari = K.DUGMICI[d.zamenjuje]
			if stari and stari.efekat.zid and e.zid then
				e.zid -= stari.efekat.zid
			end
		end
	end
	return e
end

function L.brojSlotova(kupljeno: { [string]: boolean }, trenutno: number?): number
	local max = math.min(C.MAX_SLOTOVA, #K.SLOTOVI)
	if not K.DUGMAD_UKLJUCENA then
		return math.clamp(math.floor(trenutno or C.POCETNI_SLOTOVI), C.POCETNI_SLOTOVI, max)
	end
	return math.clamp(C.POCETNI_SLOTOVI + (L.efekti(kupljeno).slotovi or 0), C.POCETNI_SLOTOVI, max)
end

function L.dostupni(kupljeno: { [string]: boolean }, oprema: { [string]: boolean }): { string }
	local izlaz = {}
	for _, id in K.REDOSLED do
		local d = K.DUGMICI[id]
		if not L.jeKupljeno(d, kupljeno, oprema) and (d.zavisi == nil or kupljeno[d.zavisi] == true or oprema[d.zavisi] == true) then
			table.insert(izlaz, id)
		end
	end
	return izlaz
end

-- razlog: "Nepoznato" | "Kupljeno" | "Zakljucano" | "NemaPara"
function L.mozeKupiti(id: any, kupljeno: { [string]: boolean }, oprema: { [string]: boolean }, pare: number): (boolean, string?)
	local d = K.dugme(id)
	if not d then
		return false, "Nepoznato"
	end
	if L.jeKupljeno(d, kupljeno, oprema) then
		return false, "Kupljeno"
	end
	if d.zavisi and not (kupljeno[d.zavisi] or oprema[d.zavisi]) then
		return false, "Zakljucano"
	end
	if pare < d.cena then
		return false, "NemaPara"
	end
	return true, nil
end

function L.vidljiviModeli(kupljeno: { [string]: boolean }): { [string]: boolean }
	local v: { [string]: boolean } = {}
	for id in kupljeno do
		local d = K.DUGMICI[id]
		if d and not d.oprema then
			v[id] = true
		end
	end
	for id in kupljeno do
		local d = K.DUGMICI[id]
		if d and d.zamenjuje then
			v[d.zamenjuje] = nil
		end
	end
	return v
end

function L.zaradaPoSekundi(gaj: { [string]: JelaUGaju }, keepUid: { [string]: boolean }?, kupljeno: { [string]: boolean }): number
	return Ekonomija.zaradaGaja(gaj, keepUid) * (1 + (L.efekti(kupljeno).zaradaBonus or 0))
end

function L.offlineIsplata(gaj: { [string]: JelaUGaju }, sekundi: number, kupljeno: { [string]: boolean }): number
	local e = L.efekti(kupljeno)
	return math.floor(Ekonomija.offlineZarada(gaj, sekundi) * (1 + (e.zaradaBonus or 0)) * (1 + (e.offlineBonus or 0)))
end

function L.slobodanSlot(gaj: { [string]: JelaUGaju }, brojSlotova: number, zeljeni: number?): number?
	if zeljeni and zeljeni >= 1 and zeljeni <= brojSlotova and zeljeni == math.floor(zeljeni) and gaj[tostring(zeljeni)] == nil then
		return zeljeni
	end
	for n = 1, brojSlotova do
		if gaj[tostring(n)] == nil then
			return n
		end
	end
	return nil
end

-- Najređa jela koja još nije Bound (T11: nju noću traži čuvar). Isto -> veća zarada -> ranije posađena.
function L.najredjaNezasticena(gaj: { [string]: JelaUGaju }): (JelaUGaju?, number?)
	local najbolja: JelaUGaju? = nil
	local najboljiSlot: number? = nil
	local nr, nz, np = -1, -1, math.huge
	for slot, j in gaj do
		local v = KonfigJela.vrsta(j.vrsta)
		if v and not j.bound then
			local bolja = v.retkost > nr
				or (v.retkost == nr and v.zarada > nz)
				or (v.retkost == nr and v.zarada == nz and j.posadjena < np)
			if bolja then
				najbolja, najboljiSlot = j, tonumber(slot)
				nr, nz, np = v.retkost, v.zarada, j.posadjena
			end
		end
	end
	return najbolja, najboljiSlot
end

function L.slotLokalno(n: number): (number, number)
	local s = K.SLOTOVI[n]
	assert(s, "PlacLogika: nema slota " .. tostring(n))
	return s[1], s[2]
end

function L.centarPlaca(broj: number): (number, number)
	local p = K.PLACEVI[broj]
	assert(p, "PlacLogika: nema placa " .. tostring(broj))
	return p.x, p.z
end

function L.smerPlaca(broj: number): (number, number)
	local p = K.PLACEVI[broj]
	assert(p, "PlacLogika: nema placa " .. tostring(broj))
	local s = K.SMEROVI[p.smer]
	return s[1], s[2]
end

return table.freeze(L)
