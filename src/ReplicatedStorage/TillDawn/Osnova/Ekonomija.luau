--!strict
--[[
	EKONOMIJA  (ModuleScript "Ekonomija" u ReplicatedStorage.TillDawn.Osnova) — čiste funkcije, bez stanja

	Računa pare iz konfiga. Koristi je server (T7 Plac, T11 Noc) da plati, a klijent (T8 UI) da prikaže.
	Server je JEDINI koji menja pare (Profili.dodajPare / oduzmiPare).

	API:
	  Ekonomija.zaradaJele(jela, keep?) -> $/s          (jela = Tipovi.JelaUGaju; keep = noćas izabran Keep)
	  Ekonomija.zaradaGaja(gaj, keepUid?) -> $/s        (keepUid = { [uid]=true } jele sa Keep)
	  Ekonomija.offlineZarada(gaj, sekundi) -> $        (sekundi se seče na OFFLINE_MAX_SEKUNDI)
	  Ekonomija.cenaProdaje(vrstaId) -> $               (Sell kod Peddlera)
	  Ekonomija.formatPara(n) -> "$1.2K" itd.           (engleski zapis za UI)
]]

local KonfigJela = require(script.Parent.KonfigJela)
local C = require(script.Parent.KonfigCiklusa)
local Tipovi = require(script.Parent.Tipovi)

type JelaUGaju = Tipovi.JelaUGaju

local E = {}

function E.zaradaJele(jela: JelaUGaju, keep: boolean?): number
	local v = KonfigJela.vrsta(jela.vrsta)
	if not v then
		return 0
	end
	local z = v.zarada
	if jela.bound then
		z *= C.BOUND_MNOZILAC
	elseif keep then
		z *= C.KEEP_MNOZILAC
	end
	return z
end

function E.zaradaGaja(gaj: { [string]: JelaUGaju }, keepUid: { [string]: boolean }?): number
	local ukupno = 0
	for _, jela in gaj do
		ukupno += E.zaradaJele(jela, keepUid ~= nil and keepUid[jela.uid] == true)
	end
	return ukupno
end

function E.offlineZarada(gaj: { [string]: JelaUGaju }, sekundi: number): number
	if sekundi ~= sekundi or sekundi <= 0 then
		return 0
	end
	local s = math.min(sekundi, C.OFFLINE_MAX_SEKUNDI)
	return math.floor(E.zaradaGaja(gaj) * C.OFFLINE_MNOZILAC * s)
end

function E.cenaProdaje(vrstaId: string): number
	local v = KonfigJela.vrsta(vrstaId)
	if not v then
		return 0
	end
	return v.zarada * C.PRODAJA_SEKUNDI
end

local SUFIKSI = { "", "K", "M", "B", "T", "Qa" }

function E.formatPara(n: number): string
	if n ~= n then
		return "$0"
	end
	local znak = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		return znak .. "$" .. tostring(math.floor(n))
	end
	local i = 1
	while n >= 1000 and i < #SUFIKSI do
		n /= 1000
		i += 1
	end
	local tekst = if n >= 100 then string.format("%d", math.floor(n)) else string.format("%.1f", math.floor(n * 10) / 10)
	tekst = string.gsub(tekst, "%.0$", "")
	return znak .. "$" .. tekst .. SUFIKSI[i]
end

return table.freeze(E)
