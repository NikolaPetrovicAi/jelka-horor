--!strict
--[[
	KONFIG JELA  (ModuleScript "KonfigJela" u ReplicatedStorage.TillDawn.Osnova) — klijent i server

	Jedno mesto za 22 vrste ukletih mladica jele i 7 retkosti. Sve brojke su POČETNE;
	balans (T13) menja samo ovaj fajl. Izvor: biomi-i-jelke.md (1.12.) + razrada Till Dawn (12.–14.12.).

	Id vrste (ASCII, bez kvačica) je ISTI kao ime modela: Jela_<id> (npr. Jela_Meseceva).
	Ime za igrača je `ime` (engleski). Boje su RGB 0..255 (Color3.fromRGB(table.unpack(boja))).

	API:
	  KonfigJela.VRSTE[id] -> Vrsta            (sve vrste, ključ = id)
	  KonfigJela.REDOSLED -> { id }            (1..22, za kolekciju i UI)
	  KonfigJela.RETKOSTI[1..7] -> Retkost     (1 = Common ... 7 = Secret)
	  KonfigJela.POJASI[1..3] -> Pojas         (daljina od centra, studovi)
	  KonfigJela.vrsta(id) -> Vrsta?           (nil ako id ne postoji — koristi za proveru sa klijenta)
	  KonfigJela.retkost(id) -> Retkost?
	  KonfigJela.jeAktivna(id) -> boolean      (false = čeka kasnije ažuriranje, npr. lavirint)
	  KonfigJela.mozeSePodici(id, jeDan) -> boolean   (danju samo obične i dnevne; noću sve osim dnevnih)
	  KonfigJela.budiCuvara(id) -> boolean     (retkost >= CUVAR_OD_RETKOSTI)
	  KonfigJela.vrsteZa(biom, pojas, jeDan) -> { id }  (aktivne vrste koje mogu da se pojave tu i tad)
	  KonfigJela.pojasZaDaljinu(r) -> number?  (1..3, nil van pojaseva)
]]

export type Doba = "Uvek" | "Dan" | "Noc"
export type Biom = "Sever" | "Istok" | "Jug" | "Zapad"

export type Retkost = {
	nivo: number, -- 1..7
	id: string, -- "Obicna" ... (srpski, za kod)
	ime: string, -- engleski, za igrača
	boja: { number }, -- RGB 0..255 (okvir, sjaj)
	sansa: number, -- udeo pri pojavljivanju (0..1); Tajna = 0 (posebno pravilo)
	visina: number, -- studovi, visina mladice sa grudvom (T2 modeli)
	brzinaNosenja: number, -- množilac brzine hoda dok je nosiš sam (Humanoid atribut BrzinaMnozilac)
	buka: number, -- 0..1 koliko se jela čuje (šapat/zvonce) dok je nosiš; čuvari (T10) to množe
	svetlo: boolean, -- pravo PointLight samo za Legendarnu i više (telefon)
	tesko: boolean, -- velika: u dvoje se nosi osetno brže (vidi NOSENJE_U_DVOJE)
}

export type Vrsta = {
	id: string, -- "Meseceva" (model Jela_Meseceva)
	ime: string, -- engleski: "Moon Fir"
	opis: string, -- engleski, kratko, za kolekciju
	retkost: number, -- 1..7
	zarada: number, -- $/s u gaju (pre Keep/Bound množilaca)
	biomi: { Biom }, -- gde se pojavljuje; prazno = bilo koji (Prastara)
	pojasOd: number, -- najbliži pojas gde može da se pojavi (1..3)
	doba: Doba, -- "Uvek" | "Dan" (samo danju) | "Noc" (samo noću)
	posebnoMesto: string?, -- Biomi zona ili opis: "ZvezdanaCistina", "Bara", "Groblje", "Kapela" ...
	lavirint: boolean, -- true = samo u lavirintu (NIJE aktivna dok lavirint ne dođe). Nikola 15.12.: Kristalna,
	-- Zlatna i Dijamantska su na istoku napolju; lavirint će kasnije dobiti nove vrste. Sada nijedna nema true.
	maxPoServeru: number?, -- npr. Prastara = 1
}

export type Pojas = { nivo: number, id: string, ime: string, od: number, ["do"]: number }

local K = {}

-- Kad podigneš jelu ove retkosti ili više, njen čuvar se budi i juri je do zore (varijanta C).
K.CUVAR_OD_RETKOSTI = 3 -- Retka
-- Nošenje u dvoje: brzina = min(1, brzinaNosenja + ovo); buka * NOSENJE_U_DVOJE_BUKA
K.NOSENJE_U_DVOJE = 0.15
K.NOSENJE_U_DVOJE_BUKA = 0.7

-- Čuvar svakog bioma (razrada 12.12.). Prva proba: samo Sever / The Listener.
K.CUVARI = table.freeze({
	Sever = "The Listener",
	Zapad = "The Mourner",
	Jug = "The Logger",
	Istok = "The Foreman",
}) :: { [string]: string }

-- Pojasi dubine za mapu 3072 × 3072 (PLAN_NITI 14.12.). Baza je do ~360.
K.POJASI = {
	{ nivo = 1, id = "Ivica", ime = "Edge", od = 400, ["do"] = 785 },
	{ nivo = 2, id = "Suma", ime = "Deep Woods", od = 785, ["do"] = 1170 },
	{ nivo = 3, id = "Duboko", ime = "The Deep", od = 1170, ["do"] = 1460 },
} :: { Pojas }

local function R(
	nivo: number,
	id: string,
	ime: string,
	boja: { number },
	sansa: number,
	visina: number,
	brzina: number,
	buka: number,
	svetlo: boolean,
	tesko: boolean
): Retkost
	return {
		nivo = nivo,
		id = id,
		ime = ime,
		boja = boja,
		sansa = sansa,
		visina = visina,
		brzinaNosenja = brzina,
		buka = buka,
		svetlo = svetlo,
		tesko = tesko,
	}
end

K.RETKOSTI = {
	R(1, "Obicna", "Common", { 170, 170, 170 }, 0.55, 2.5, 0.95, 0.15, false, false),
	R(2, "Neobicna", "Uncommon", { 80, 200, 90 }, 0.25, 3.5, 0.90, 0.25, false, false),
	R(3, "Retka", "Rare", { 70, 140, 255 }, 0.12, 4.5, 0.84, 0.40, false, false),
	R(4, "Epska", "Epic", { 170, 80, 255 }, 0.06, 6, 0.77, 0.55, false, false),
	R(5, "Legendarna", "Legendary", { 255, 190, 40 }, 0.017, 7.5, 0.70, 0.70, true, true),
	R(6, "Mitska", "Mythic", { 230, 40, 50 }, 0.003, 9, 0.62, 0.85, true, true),
	R(7, "Tajna", "Secret", { 15, 15, 20 }, 0, 10, 0.55, 1.0, true, true),
} :: { Retkost }

local function V(
	id: string,
	ime: string,
	retkost: number,
	zarada: number,
	biomi: { Biom },
	pojasOd: number,
	doba: Doba,
	opis: string,
	dodatno: { posebnoMesto: string?, lavirint: boolean?, maxPoServeru: number? }?
): Vrsta
	local d: { posebnoMesto: string?, lavirint: boolean?, maxPoServeru: number? } = dodatno
		or { posebnoMesto = nil, lavirint = nil, maxPoServeru = nil }
	return {
		id = id,
		ime = ime,
		opis = opis,
		retkost = retkost,
		zarada = zarada,
		biomi = biomi,
		pojasOd = pojasOd,
		doba = doba,
		posebnoMesto = d.posebnoMesto,
		lavirint = d.lavirint == true,
		maxPoServeru = d.maxPoServeru,
	}
end

local SVI: { Biom } = { "Sever", "Istok", "Jug", "Zapad" }

-- Redosled = redosled u kolekciji. Imena (en) su predlog; menjaju se SAMO ovde.
local LISTA: { Vrsta } = {
	-- Obične (svuda, uvek)
	V("Blatnjava", "Muddy Fir", 1, 1, SVI, 1, "Uvek", "Crooked and caked in mud."),
	V("Suva", "Withered Fir", 1, 2, SVI, 1, "Uvek", "Brown needles fall as you walk."),
	V("Snezna", "Snowcap Fir", 1, 3, SVI, 1, "Uvek", "Heavy with snow that never melts."),
	-- Neobične
	V("Sisarkasta", "Pinecone Fir", 2, 5, { "Sever" }, 1, "Uvek", "Its cones rattle when nobody touches it."),
	V("Ledena", "Frost Fir", 2, 7, { "Istok" }, 1, "Uvek", "Clear blue ice, cold to hold."),
	V("Svetlucava", "Flicker Fir", 2, 8, { "Jug" }, 1, "Uvek", "Tiny lights blink inside its branches."),
	V("Paucinasta", "Cobweb Fir", 2, 10, { "Zapad" }, 1, "Uvek", "Wrapped in white webs."),
	-- Retke
	V("Slatkis", "Sugar Fir", 3, 20, SVI, 2, "Dan", "Smells sweet. Only wakes in daylight."),
	V("Testera", "Sawtooth Fir", 3, 25, { "Jug" }, 2, "Uvek", "Its bark is sharp as a saw blade."),
	V("Kristalna", "Crystal Fir", 3, 30, { "Istok" }, 2, "Uvek", "Purple crystals bend the light."),
	V("Kostana", "Bone Fir", 3, 35, { "Zapad" }, 2, "Uvek", "Pale branches, dry as old bones.", { posebnoMesto = "Groblje" }),
	V("Gljivarka", "Glowcap Fir", 3, 40, { "Sever" }, 2, "Uvek", "Covered in softly glowing mushrooms."),
	-- Epske
	V("Srebrna", "Silver Fir", 4, 80, { "Zapad" }, 2, "Dan", "Silver needles chime in the wind."),
	V("Vostana", "Candle Fir", 4, 100, { "Zapad" }, 3, "Uvek", "Candles burn on it with no one near.", { posebnoMesto = "Kapela" }),
	V("Ukleta", "Haunted Fir", 4, 150, { "Sever", "Zapad" }, 2, "Noc", "See-through, floating just above the snow."),
	-- Legendarne
	V("Zlatna", "Golden Fir", 5, 300, { "Istok" }, 3, "Uvek", "Pure gold. It hums."),
	V("Aurora", "Aurora Fir", 5, 450, { "Jug" }, 3, "Noc", "Green and violet light ripples over it.", { posebnoMesto = "Bara" }),
	V("Meseceva", "Moon Fir", 5, 500, { "Zapad" }, 3, "Noc", "Glows with cold moonlight.", { posebnoMesto = "Groblje" }),
	V("Senka", "Shadow Fir", 5, 600, { "Sever" }, 3, "Noc", "Almost invisible. Two pale eyes in the branches."),
	-- Mitske
	V("Galaksija", "Galaxy Fir", 6, 1500, { "Sever" }, 3, "Uvek", "Stars drift slowly through its needles.", { posebnoMesto = "ZvezdanaCistina" }),
	V("Dijamantska", "Diamond Fir", 6, 2500, { "Istok" }, 3, "Uvek", "Throws sparkles everywhere."),
	-- Tajna
	V("Prastara", "Elder Fir", 7, 10000, {}, 3, "Uvek", "Very old. There is a face in the bark.", { maxPoServeru = 1 }),
}

K.VRSTE = {} :: { [string]: Vrsta }
K.REDOSLED = {} :: { string }
for _, v in LISTA do
	assert(K.VRSTE[v.id] == nil, "KonfigJela: dupli id " .. v.id)
	K.VRSTE[v.id] = v
	table.insert(K.REDOSLED, v.id)
end
table.freeze(K.VRSTE)
table.freeze(K.REDOSLED)

function K.vrsta(id: any): Vrsta?
	if type(id) ~= "string" then
		return nil
	end
	return K.VRSTE[id]
end

function K.retkost(id: any): Retkost?
	local v = K.vrsta(id)
	return if v then K.RETKOSTI[v.retkost] else nil
end

function K.jeAktivna(id: any): boolean
	local v = K.vrsta(id)
	return v ~= nil and not v.lavirint
end

-- Danju se mogu podići samo obične i one koje postoje samo danju; ostale "spavaju".
-- Noću se mogu podići sve osim dnevnih (one nestanu u sumrak).
function K.mozeSePodici(id: any, jeDan: boolean): boolean
	local v = K.vrsta(id)
	if not v or v.lavirint then
		return false
	end
	if jeDan then
		return v.doba == "Dan" or (v.retkost == 1 and v.doba == "Uvek")
	end
	return v.doba ~= "Dan"
end

function K.budiCuvara(id: any): boolean
	local v = K.vrsta(id)
	return v ~= nil and v.retkost >= K.CUVAR_OD_RETKOSTI
end

-- Ime čuvara koji juri ovu jelu. Za vrste iz više bioma (i Prastaru) prosledi biom gde je nađena.
function K.cuvarZa(id: any, biomGdeJeNadjena: string?): string?
	local v = K.vrsta(id)
	if not v then
		return nil
	end
	local biom = biomGdeJeNadjena
	if biom == nil or (#v.biomi > 0 and table.find(v.biomi, biom :: Biom) == nil) then
		biom = v.biomi[1]
	end
	return if biom then K.CUVARI[biom] else nil
end

function K.pojasZaDaljinu(r: number): number?
	for _, p in K.POJASI do
		if r >= p.od and r < p["do"] then
			return p.nivo
		end
	end
	return nil
end

-- Aktivne vrste koje mogu da se pojave u biomu/pojasu u ovo doba (bez provere maxPoServeru).
-- Danju: "Uvek" i "Dan" (spavaju, ali se vide); noću: "Uvek" i "Noc".
function K.vrsteZa(biom: string, pojas: number, jeDan: boolean): { string }
	local izlaz = {}
	for _, id in K.REDOSLED do
		local v = K.VRSTE[id]
		local uBiomu = #v.biomi == 0 or table.find(v.biomi, biom :: Biom) ~= nil
		local doba = v.doba == "Uvek" or (jeDan and v.doba == "Dan") or (not jeDan and v.doba == "Noc")
		if uBiomu and doba and pojas >= v.pojasOd and not v.lavirint then
			table.insert(izlaz, id)
		end
	end
	return izlaz
end

return table.freeze(K)
