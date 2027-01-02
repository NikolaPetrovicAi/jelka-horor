--!strict
--[[
	TUTORIJAL LOGIKA  (ModuleScript "TutorijalLogika" u ReplicatedStorage.TillDawn.Tutorijal) — čiste funkcije

	Test: python3 testovi/pokreni_tutorijal.py <luau>

	  L.korak(stanje) -> string?          koji korak igrač sada vidi (ključ u KonfigTutorijala.TEKST), nil = ništa
	  L.uradjen(stari, novi) -> boolean    prelaz znači da je igrač uradio stari korak (kvačica)
	  L.jeNov(profil) -> boolean           nikad nije igrao ni otvarao jele
	  L.prvaRunda(tutorijal) -> boolean    još nije odigrao prvu rundu kao tragač (ne sme da bude Listener)
	  L.poklonZaPar(ranac) -> { Opis }     koje jele fale da igrač ima bar jedan par
	  L.tekst(korak, uredjaj) -> (naslov, opis)
]]

local K = require(script.Parent.KonfigTutorijala)

type Zastavice = { [string]: boolean }
export type Stanje = {
	tutorijal: Zastavice,
	uloga: string, -- "Plac" | "Tragac" | "Cuvar"
	faza: string, -- "Plac" | "Glasanje" | "Noc" | "Svitanje" | "Kraj"
	aktivan: boolean, -- nije oboren
	uTorbi: number, -- jela izvađeno u ovoj rundi
	moze: boolean, -- ima mesta u torbi i ima jela u šumi
	bliziJele: boolean,
	novcica: number, -- nađeno u snegu u ovoj rundi
	imaNovcica: boolean, -- ima ih dovoljno blizu
	cucao: boolean, -- čučnuo bar jednom u ovoj rundi
	od: { [string]: number }, -- korak -> s otkad je prvi put prikazan u ovoj rundi (nil = još nije)
	uUlozi: number, -- s od početka uloge
	jelaURancu: boolean,
	imaPar: boolean, -- par u rancu i slobodno mesto
	birajPowerup: boolean, -- ima powerup za skrivanje, a nijedan nije izabran
	glasao: boolean,
	preskace: boolean, -- ne ide u sledeću rundu
}
type Jela = { biom: string, nivo: number }
export type Opis = { biom: string, nivo: number }

local L = {}

local function cuvar(s: Stanje): string?
	if s.tutorijal[K.CUVAR] then
		return nil
	end
	local i = (s.uUlozi - K.CUVAR_OD) / K.CUVAR_SAVET
	if i < 0 or i >= 3 then
		return nil
	end
	return if i < 1 then "CuvarSlusaj" elseif i < 2 then "CuvarTalasi" else "CuvarZgrabi"
end

local function traje(s: Stanje, korak: string): boolean
	return (s.od[korak] or 0) < (K.TRAJE :: any)[korak]
end

local function tragac(s: Stanje): string?
	if s.tutorijal[K.RUNDA] or not s.aktivan or (s.faza ~= "Noc" and s.faza ~= "Svitanje") then
		return nil -- oborenom igraču govori ekran Skrivanja
	end
	if s.uTorbi == 0 and s.moze then
		return if s.bliziJele then "Izvadi" else "Nadji"
	end
	if s.uTorbi == 0 and s.uUlozi < K.POSLE_ULOGE then
		return nil -- jele iz prvog talasa se još stvaraju
	end
	if s.uTorbi > 0 then
		if s.novcica < K.NOVCICA and s.imaNovcica and traje(s, "Novcici") then
			return "Novcici"
		end
		if s.novcica > 0 and traje(s, "Zasto") then
			return "Zasto"
		end
	end
	if not s.cucao and traje(s, "Cucni") then
		return "Cucni"
	end
	return if traje(s, "Prezivi") then "Prezivi" else nil
end

local function plac(s: Stanje): string?
	local t = s.tutorijal
	if t[K.RUNDA] then
		-- posle prve runde: prvo spajanje, dok par još nije otvoren
		return if s.imaPar then "Spoji" else nil
	end
	if s.uUlozi < K.POSLE_ULOGE then
		return nil -- tek se vratio iz runde: server još upisuje da je prva runda gotova
	end
	if not t[K.PRVO_OTVARANJE] and s.jelaURancu then
		return "Otvori"
	end
	if s.preskace then
		return nil
	end
	if s.faza == "Glasanje" and not s.glasao then
		return "Glasaj"
	end
	if s.birajPowerup then
		return "Powerup"
	end
	return if s.faza == "Plac" or s.faza == "Glasanje" then "Cekaj" else "CekaNoc"
end

function L.korak(s: Stanje): string?
	if s.uloga == "Cuvar" then
		return cuvar(s)
	end
	if s.tutorijal[K.KRAJ] or not s.tutorijal[K.POKLON] then
		return nil
	end
	return if s.uloga == "Tragac" then tragac(s) else plac(s)
end

local PRELAZI: { [string]: { [string]: boolean } } = {
	Otvori = { Powerup = true, Glasaj = true, Cekaj = true, CekaNoc = true },
	Powerup = { Cekaj = true, CekaNoc = true },
	Glasaj = { Cekaj = true, Powerup = true },
	Izvadi = { Novcici = true, Zasto = true, Cucni = true, Prezivi = true },
	Nadji = { Izvadi = true },
	Novcici = { Zasto = true },
	Cucni = { Prezivi = true },
	Spoji = { Gotovo = true },
}
function L.uradjen(stari: string?, novi: string?): boolean
	local t = if stari then PRELAZI[stari] else nil
	return t ~= nil and novi ~= nil and t[novi] == true
end

function L.jeNov(p: { statistika: { runde: number }, ranac: { any }, tutorijal: Zastavice }): boolean
	return p.statistika.runde == 0 and #p.ranac == 0 and next(p.tutorijal) == nil
end

function L.prvaRunda(t: Zastavice): boolean
	return t[K.POKLON] == true and not t[K.RUNDA] and not t[K.KRAJ]
end

function L.poklonZaPar(ranac: { Jela }): { Opis }
	local broj: { [string]: number } = {}
	local najbolja: Jela? = nil
	for _, j in ranac do
		local k = j.biom .. "|" .. j.nivo
		broj[k] = (broj[k] or 0) + 1
		if broj[k] >= 2 then
			return {}
		end
		if j.nivo == 1 and not najbolja then
			najbolja = j
		end
	end
	local uzor: Opis = if najbolja
		then { biom = najbolja.biom, nivo = 1 }
		else { biom = "Sever", nivo = 1 }
	return if najbolja then { uzor } else { uzor, table.clone(uzor) }
end

function L.tekst(korak: string, uredjaj: string): (string, string)
	local t = K.TEKST[korak]
	if not t then
		return "", ""
	end
	local tasteri = (K.TASTERI :: any)[uredjaj] or K.TASTERI.Tastatura
	return t.naslov, (string.gsub(t.opis, "{(%w+)}", tasteri))
end

return table.freeze(L)
