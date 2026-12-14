--!strict
--[[
	CIKLUS LOGIKA  (ModuleScript "CiklusLogika" u ReplicatedStorage.TillDawn.Ciklus)

	Čista logika dana i noći (bez `game`), da može da se testira van Roblox-a.
	Server (`ServerScriptService.TillDawn.Ciklus.Ciklus`) je zove u petlji sa
	`workspace:GetServerTimeNow()`; klijent koristi `trajanje` i `formatVreme`.

	Redosled događaja u jednom krugu (varijanta C, Nikola 12.12.):
	  Dan ... Sumrak (SUMRAK_SEKUNDI pre noći) -> Noc(broj) ... PredZoru (ZORA_SEKUNDI pre kraja)
	  -> Zora(broj) -> Dan
	Sumrak i PredZoru se uvek pošalju pre kraja faze, i kad se faza preskoči.
]]

export type Faza = "Dan" | "Noc"
export type ImeDogadjaja = "Sumrak" | "Noc" | "PredZoru" | "Zora" | "Dan"

export type Konfig = {
	DAN_SEKUNDI: number,
	NOC_SEKUNDI: number,
	SUMRAK_SEKUNDI: number,
	ZORA_SEKUNDI: number,
	PRVA_FAZA: string,
}

export type Stanje = {
	faza: Faza,
	kraj: number, -- vreme servera kad se faza završava
	brojNoci: number, -- broj trenutne (ili poslednje) noći; 0 pre prve noći
	upozorenjePoslato: boolean, -- Sumrak (danju) ili PredZoru (noću) već poslat
}

export type Dogadjaj = {
	ime: ImeDogadjaja,
	brojNoci: number,
	kraj: number?, -- za "Noc" i "Dan": kraj nove faze
}

local L = {}

-- Najviše faza koje jedan `korak` obradi (zaštita ako server dugo stoji).
L.MAX_FAZA_PO_KORAKU = 8

function L.trajanje(faza: Faza, k: Konfig): number
	return if faza == "Dan" then k.DAN_SEKUNDI else k.NOC_SEKUNDI
end

-- Koliko sekundi pre kraja faze ide upozorenje (Sumrak danju, PredZoru noću).
function L.upozorenje(faza: Faza, k: Konfig): number
	return if faza == "Dan" then k.SUMRAK_SEKUNDI else k.ZORA_SEKUNDI
end

function L.pocetno(k: Konfig, sada: number): Stanje
	local faza: Faza = if k.PRVA_FAZA == "Noc" then "Noc" else "Dan"
	return {
		faza = faza,
		kraj = sada + L.trajanje(faza, k),
		brojNoci = if faza == "Noc" then 1 else 0,
		upozorenjePoslato = false,
	}
end

-- Pomera stanje do trenutka `sada` i vraća događaje redom. Menja `s`.
-- Nova faza počinje tačno na kraju stare (bez klizanja), osim posle velikog zastoja.
function L.korak(s: Stanje, sada: number, k: Konfig): { Dogadjaj }
	local izlaz: { Dogadjaj } = {}
	local function dodaj(ime: ImeDogadjaja, kraj: number?)
		table.insert(izlaz, { ime = ime, brojNoci = s.brojNoci, kraj = kraj })
	end
	for _ = 1, L.MAX_FAZA_PO_KORAKU do
		if not s.upozorenjePoslato and sada >= s.kraj - L.upozorenje(s.faza, k) then
			s.upozorenjePoslato = true
			dodaj(if s.faza == "Dan" then "Sumrak" else "PredZoru")
		end
		if sada < s.kraj then
			break
		end
		-- kraj faze
		local pocetak = s.kraj
		if sada - pocetak > L.trajanje(if s.faza == "Dan" then "Noc" else "Dan", k) then
			pocetak = sada -- zastoj duži od cele faze: ne sustiži, kreni od sada
		end
		if s.faza == "Dan" then
			s.faza = "Noc"
			s.brojNoci += 1
			s.kraj = pocetak + k.NOC_SEKUNDI
			s.upozorenjePoslato = false
			dodaj("Noc", s.kraj)
		else
			dodaj("Zora")
			s.faza = "Dan"
			s.kraj = pocetak + k.DAN_SEKUNDI
			s.upozorenjePoslato = false
			dodaj("Dan", s.kraj)
		end
	end
	return izlaz
end

-- Kada sledeći put treba zvati `korak` (vreme servera).
function L.sledeciTrenutak(s: Stanje, k: Konfig): number
	if not s.upozorenjePoslato then
		return s.kraj - L.upozorenje(s.faza, k)
	end
	return s.kraj
end

-- Samo za probe: faza se završava odmah (sledeći `korak` šalje upozorenje i novu fazu).
function L.preskoci(s: Stanje, sada: number)
	s.kraj = sada
end

-- 95 -> "1:35", 7 -> "0:07"
function L.formatVreme(sekundi: number): string
	local s = math.max(0, math.ceil(sekundi))
	return string.format("%d:%02d", s // 60, s % 60)
end

return table.freeze(L)
