--!strict
--[[
	RASPORED  (ModuleScript "Raspored" u ReplicatedStorage.TillDawn.JeleSuma)

	Čiste funkcije za jele u šumi (bez `game`), da mogu da se testiraju van Roblox-a
	(testovi/jelesuma.spec.luau). Server (JeleSuma) ih koristi za izbor vrste i mesta.

	Slučajnost se prosleđuje kao funkcija `rng() -> [0, 1)` (na serveru Random:NextNumber).

	API:
	  Raspored.tezineVrsta(biom, pojas, jeDan, opcije?) -> { { id, tezina } }
	      opcije = { zona: string?, brojPoVrsti: { [id]: number }? }
	  Raspored.izaberiVrstu(biom, pojas, jeDan, rng, opcije?) -> string?
	  Raspored.tackaUPojasu(biom, pojas, rng) -> (x, z)        (slučajna tačka u sektoru bioma, ravnomerno po površini)
	  Raspored.tackaUMestu(mesto, rng) -> (x, z)
	  Raspored.ciljaniBroj(pojas, jeDan, brojIgraca) -> number
	  Raspored.dovoljnoDaleko(x, z, tacke: { Vector-like {x,z} }, minRazmak) -> boolean
	  Raspored.pripadaDobu(id, jeDan) -> boolean                (može da stoji u šumi u ovo doba)
	  Raspored.planLanca(biom, pojasVrha, jeDan, rng, opcije?) -> (vrhId?, { id })
	      LANAC: vrh se bira kao i inače (retkosti ostaju retke), a ispred njega idu jeftinije vrste,
	      od najjeftinije ka vrhu (rastuća zarada). Server postavi vrh pa ide KA CENTRU i stavlja
	      jeftinije, tako da sa svake jele igrač vidi sledeću bolju (dublje u šumi).
	  Raspored.sledecaTacka(x, z, rng, smer?) -> (x, z)         (smer 1 = dalje od centra, -1 = ka centru)
	  Raspored.pojasVrha(rng) -> number
]]

local KonfigJela = require(script.Parent.Parent.Osnova.KonfigJela)
local K = require(script.Parent.KonfigSuma)

local Raspored = {}

export type Tezina = { id: string, tezina: number }
export type Opcije = { zona: string?, brojPoVrsti: { [string]: number }? }
export type Tacka = { x: number, z: number }

-- Da li vrsta sme da stoji u šumi u ovo doba (dnevne nestanu u sumrak, noćne u zoru).
function Raspored.pripadaDobu(id: string, jeDan: boolean): boolean
	local v = KonfigJela.vrsta(id)
	if not v or v.lavirint then
		return false
	end
	if v.doba == "Dan" then
		return jeDan
	elseif v.doba == "Noc" then
		return not jeDan
	end
	return true
end

-- Težine svih vrsta koje mogu da niknu ovde. Težina retkosti se deli na sve njene vrste
-- u spisku, da broj vrsti iste retkosti ne menja koliko je ta retkost česta.
function Raspored.tezineVrsta(biom: string, pojas: number, jeDan: boolean, opcije: Opcije?): { Tezina }
	local zona = opcije and opcije.zona
	local broj = opcije and opcije.brojPoVrsti
	local kandidati = KonfigJela.vrsteZa(biom, pojas, jeDan)

	-- Prastara (Tajna) nema biom: vrsteZa je vraća svuda gde je pojas dovoljno dubok.
	local izabrani: { string } = {}
	local poRetkosti: { [number]: number } = {}
	for _, id in kandidati do
		local v = KonfigJela.VRSTE[id]
		local ok = true
		if v.posebnoMesto and K.MESTA[v.posebnoMesto] and zona ~= v.posebnoMesto then
			ok = false -- raste samo u svojoj zoni
		end
		if v.maxPoServeru and broj and (broj[id] or 0) >= v.maxPoServeru then
			ok = false
		end
		if v.retkost == 7 and pojas < K.TAJNA_POJAS then
			ok = false
		end
		if ok then
			table.insert(izabrani, id)
			poRetkosti[v.retkost] = (poRetkosti[v.retkost] or 0) + 1
		end
	end

	local izlaz: { Tezina } = {}
	local dubina = K.BONUS_DUBINE[pojas] or 1
	for _, id in izabrani do
		local v = KonfigJela.VRSTE[id]
		local r = KonfigJela.RETKOSTI[v.retkost]
		local t
		if v.retkost == 7 then
			t = K.SANSA_TAJNA
		else
			t = r.sansa * dubina ^ (r.nivo - 1)
			if not jeDan then
				t *= K.BONUS_NOCI ^ (r.nivo - 1)
			end
			t /= poRetkosti[v.retkost]
		end
		if zona and v.posebnoMesto == zona then
			t *= K.MESTO_BONUS
		end
		if t > 0 then
			table.insert(izlaz, { id = id, tezina = t })
		end
	end
	return izlaz
end

local function izaberi(lista: { Tezina }, rng: () -> number): string?
	local ukupno = 0
	for _, t in lista do
		ukupno += t.tezina
	end
	if ukupno <= 0 then
		return nil
	end
	local u = rng() * ukupno
	for _, t in lista do
		u -= t.tezina
		if u < 0 then
			return t.id
		end
	end
	return lista[#lista].id
end

-- Plan lanca: vrh (prirodna šansa) + do LANAC_MAX-1 jeftinijih vrsta, rastuće po zaradi.
-- Jeftinije su vrste koje bi mogle da niknu u pojasu vrha (provera pojasa za svaku je na serveru).
function Raspored.planLanca(biom: string, pojasVrha: number, jeDan: boolean, rng: () -> number, opcije: Opcije?): (string?, { string })
	local vrh = Raspored.izaberiVrstu(biom, pojasVrha, jeDan, rng, opcije)
	if not vrh then
		return nil, {}
	end
	local zv = KonfigJela.VRSTE[vrh].zarada
	local jeftinije: { string } = {}
	for _, t in Raspored.tezineVrsta(biom, pojasVrha, jeDan, opcije) do
		local v = KonfigJela.VRSTE[t.id]
		if v.zarada < zv and v.posebnoMesto == nil and v.maxPoServeru == nil then
			table.insert(jeftinije, t.id)
		end
	end
	-- slučajan podskup, dužina 1..LANAC_MAX-1 (ili koliko ima)
	local zeljeno = 1 + math.floor(rng() * (K.LANAC_MAX - 1))
	while #jeftinije > zeljeno do
		table.remove(jeftinije, 1 + math.floor(rng() * #jeftinije))
	end
	table.sort(jeftinije, function(a: string, b: string): boolean
		return KonfigJela.VRSTE[a].zarada < KonfigJela.VRSTE[b].zarada
	end)
	return vrh, jeftinije
end

function Raspored.sledecaTacka(x: number, z: number, rng: () -> number, smer: number?): (number, number)
	local r = math.sqrt(x * x + z * z)
	local ux, uz = 0, -1
	if r > 1 then
		ux, uz = x / r, z / r
	end
	local a = math.rad((rng() * 2 - 1) * K.LANAC_SKRETANJE)
	local c, s = math.cos(a), math.sin(a)
	local dx, dz = ux * c - uz * s, ux * s + uz * c
	local d = (K.LANAC_KORAK[1] + rng() * (K.LANAC_KORAK[2] - K.LANAC_KORAK[1])) * (smer or 1)
	return x + dx * d, z + dz * d
end

function Raspored.pojasVrha(rng: () -> number): number
	local u = rng()
	for i, p in K.LANAC_POJAS_VRHA do
		u -= p
		if u < 0 then
			return i
		end
	end
	return #K.LANAC_POJAS_VRHA
end

function Raspored.izaberiVrstu(biom: string, pojas: number, jeDan: boolean, rng: () -> number, opcije: Opcije?): string?
	return izaberi(Raspored.tezineVrsta(biom, pojas, jeDan, opcije), rng)
end

-- Slučajna tačka u sektoru bioma i prstenu pojasa, ravnomerno po površini.
-- Koordinate kao u Biomi: sever = -Z, istok = +X.
function Raspored.tackaUPojasu(biom: string, pojas: number, rng: () -> number): (number, number)
	local p = KonfigJela.POJASI[pojas]
	assert(p, "Raspored.tackaUPojasu: nema pojasa " .. tostring(pojas))
	local ugao = math.rad((K.UGAO_BIOMA[biom] or 0) + (rng() * 2 - 1) * K.POLA_SEKTORA)
	local r = math.sqrt(p.od * p.od + rng() * (p["do"] * p["do"] - p.od * p.od))
	return r * math.sin(ugao), -r * math.cos(ugao)
end

function Raspored.tackaUMestu(mesto: { x: number, z: number, r: number }, rng: () -> number): (number, number)
	local a = rng() * 2 * math.pi
	local r = mesto.r * math.sqrt(rng())
	return mesto.x + r * math.cos(a), mesto.z + r * math.sin(a)
end

function Raspored.ciljaniBroj(pojas: number, jeDan: boolean, brojIgraca: number): number
	local n = K.BROJ_PO_POJASU[pojas] or 0
	if not jeDan then
		n *= K.NOC_MNOZILAC_BROJA
	end
	local m = math.min(K.MAX_MNOZILAC_IGRACA, 1 + math.max(0, brojIgraca - 1) * K.PO_IGRACU)
	return math.floor(n * m + 0.5)
end

function Raspored.dovoljnoDaleko(x: number, z: number, tacke: { Tacka }, minRazmak: number): boolean
	local m2 = minRazmak * minRazmak
	for _, t in tacke do
		local dx, dz = t.x - x, t.z - z
		if dx * dx + dz * dz < m2 then
			return false
		end
	end
	return true
end

return table.freeze(Raspored)
