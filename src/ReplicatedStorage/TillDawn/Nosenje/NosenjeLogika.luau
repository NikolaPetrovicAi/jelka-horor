--!strict
--[[
	NOŠENJE LOGIKA  (ModuleScript "NosenjeLogika" u ReplicatedStorage.TillDawn.Nosenje)

	Čiste funkcije (bez `game`) za brzinu, buku i fenjer. Koriste ih server (Nosenje) i testovi
	(testovi/nosenje.spec.luau). Brojke dolaze iz KonfigJela (po retkosti) i KonfigNosenja (k).

	  NosenjeLogika.brzina(vrstaId?, uDvoje, cuci, k) -> množilac brzine (Humanoid.BrzinaMnozilac)
	  NosenjeLogika.bukaKoraka(brzinaHor, cuci, k) -> 0..1
	  NosenjeLogika.bukaJele(vrstaId?, uDvoje, cuci, k) -> 0..1
	  NosenjeLogika.buka(brzinaHor, vrstaId?, uDvoje, cuci, k) -> 0..1 (koraci i jela zajedno)
	  NosenjeLogika.fenjer(upaljen, nosi, k) -> 0..1
	  NosenjeLogika.drzanjePodizanja(vrstaId, k) -> sekundi držanja dugmeta
]]

local KonfigJela = require(script.Parent.Parent.Osnova.KonfigJela)

-- Samo polja koja trebaju ovde (KonfigNosenja ih ima sve).
export type K = {
	read BUKA_STOJI: number,
	read BUKA_HOD: number,
	read BUKA_TRK: number,
	read BUKA_CUCANJ: number,
	read BUKA_JELA_CUCANJ: number,
	read BRZINA_HOD: number,
	read BRZINA_TRK: number,
	read CUCANJ_BRZINA: number,
	read FENJER_JACINA_RUKA: number,
	read FENJER_JACINA_POJAS: number,
	read DRZANJE_PODIZANJA: { number },
}

local L = {}

function L.brzina(vrstaId: string?, uDvoje: boolean, cuci: boolean, k: K): number
	local m = 1
	local r = if vrstaId then KonfigJela.retkost(vrstaId) else nil
	if r then
		m = r.brzinaNosenja
		if uDvoje then
			m = math.min(1, m + KonfigJela.NOSENJE_U_DVOJE)
		end
	end
	if cuci then
		m *= k.CUCANJ_BRZINA
	end
	return m
end

-- Koraci po horizontalnoj brzini: stoji -> hod -> trk (linearno između).
function L.bukaKoraka(brzinaHor: number, cuci: boolean, k: K): number
	local b
	if brzinaHor < 0.5 then
		b = k.BUKA_STOJI
	elseif brzinaHor <= k.BRZINA_HOD then
		local t = brzinaHor / k.BRZINA_HOD
		b = k.BUKA_STOJI + (k.BUKA_HOD - k.BUKA_STOJI) * t
	else
		local t = math.clamp((brzinaHor - k.BRZINA_HOD) / math.max(k.BRZINA_TRK - k.BRZINA_HOD, 1), 0, 1)
		b = k.BUKA_HOD + (k.BUKA_TRK - k.BUKA_HOD) * t
	end
	if cuci then
		b *= k.BUKA_CUCANJ
	end
	return math.clamp(b, 0, 1)
end

function L.bukaJele(vrstaId: string?, uDvoje: boolean, cuci: boolean, k: K): number
	local r = if vrstaId then KonfigJela.retkost(vrstaId) else nil
	if not r then
		return 0
	end
	local b = r.buka
	if uDvoje then
		b *= KonfigJela.NOSENJE_U_DVOJE_BUKA
	end
	if cuci then
		b *= k.BUKA_JELA_CUCANJ
	end
	return math.clamp(b, 0, 1)
end

-- Dva izvora zvuka: verovatnoća da se čuje bar jedan (nikad preko 1, glasniji uvek prevlada).
function L.buka(brzinaHor: number, vrstaId: string?, uDvoje: boolean, cuci: boolean, k: K): number
	local a = L.bukaKoraka(brzinaHor, cuci, k)
	local b = L.bukaJele(vrstaId, uDvoje, cuci, k)
	return 1 - (1 - a) * (1 - b)
end

function L.fenjer(upaljen: boolean, nosi: boolean, k: K): number
	if not upaljen then
		return 0
	end
	return if nosi then k.FENJER_JACINA_POJAS else k.FENJER_JACINA_RUKA
end

function L.drzanjePodizanja(vrstaId: string, k: K): number
	local v = KonfigJela.vrsta(vrstaId)
	local n = if v then v.retkost else 1
	return k.DRZANJE_PODIZANJA[n] or k.DRZANJE_PODIZANJA[#k.DRZANJE_PODIZANJA]
end

return table.freeze(L)
