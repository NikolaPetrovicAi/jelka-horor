--!strict
--[[
	KONFIG PLACA  (ModuleScript "KonfigPlaca" u ReplicatedStorage.TillDawn.Plac) — nit T7

	Sve brojke tycoon placa: dugmići za kupovinu (zgrade, odbrana, svetla, zamke, radnici, oprema),
	raspored placa (slotovi gaja, mesta dugmića, spawn), Keep/Sell rok i Peddler.
	Balans (T13) menja SAMO ovaj fajl. Tekst za igrača (ime, opis) je na engleskom.

	Koordinate na placu su LOKALNE (studovi), u odnosu na centar placa na tlu:
	  -Z = napred, ka ULAZU (od 22.12. ulaz je sa strane trga), +Z = nazad (koliba, šuma).
	  Plac je 60 × 60 (ivice na ±30).
	Svi modeli koje pravi T9 imaju PIVOT u centru placa na tlu, okrenut kao plac (napred = -Z),
	pa se samo postave na CFrame placa (vidi /mnt/project-files/till_dawn/T7_plac/MODELI_ZA_T9.md).

	API:
	  KonfigPlaca.DUGMICI[id] -> Dugme           (id = engleski PascalCase, ključ u profil.kupljeno ili profil.oprema)
	  KonfigPlaca.REDOSLED -> { id }             (redosled po ceni)
	  KonfigPlaca.dugme(id) -> Dugme?
	  KonfigPlaca.MESTA_OPREME                   (mesto -> engleski naziv)
	  + brojke ispod (SLOTOVI, DUGMAD_MESTA, SPAWN, ODLUKA_*, PEDDLER_*, ISPLATA_SEKUNDI ...)
]]

export type Grupa = "Gaj" | "Odbrana" | "Svetlo" | "Zamke" | "Radnici" | "Oprema"

-- Šta dugme daje. Polja se sabiraju preko svih kupljenih dugmića (PlacLogika.efekti).
-- T7 koristi: slotovi, zaradaBonus, offlineBonus. Ostalo čitaju T11 (noć/opsada) i T5 (oprema).
export type Efekat = {
	slotovi: number?, -- + mesta u gaju
	zaradaBonus: number?, -- + udeo zarade celog gaja (0.1 = +10%)
	offlineBonus: number?, -- + udeo offline zarade (0.5 = offline isplata * 1.5)
	zid: number?, -- T11: sekunde koje čuvar gubi dok ulazi na plac
	svetlo: number?, -- T11: poluprečnik svetla baze u studovima (najveći se računa)
	upozorenje: number?, -- T11: koliko sekundi ranije vidiš čuvara koji dolazi
	zamka: number?, -- T11: koliko sekundi zamka drži čuvara
	zvono: boolean?, -- T11: zvono kad čuvar pređe liniju (zvuk svima na placu)
	krug: number?, -- T11: sekunde koje čuvar ne može da pređe krug soli oko gaja
	radnik: string?, -- T11: "Svetla" (pali svetla kad nisi na placu) itd.
	-- oprema (T5 čita iz KonfigPlaca.DUGMICI[opremljeno[mesto]].efekat):
	bukaKoraka: number?, -- množilac buke koraka (0.6 = 40% tiše)
	bukaJele: number?, -- množilac buke nošene jele
	fenjerPrivlaci: number?, -- množilac koliko fenjer privlači čuvare
	brzinaNosenja: number?, -- + brzina nošenja teških (tesko) jela
}

export type Dugme = {
	id: string,
	ime: string, -- engleski natpis na dugmetu
	opis: string, -- engleski, kratko
	grupa: Grupa,
	cena: number,
	zavisi: string?, -- dugme se pojavi tek kad je ovo kupljeno
	zamenjuje: string?, -- kad se kupi, model ovog (starijeg) dugmeta se sklanja (Stone Wall zamenjuje Fence)
	oprema: string?, -- ako je oprema: mesto ("Noge", "Jela", "Fenjer", "Sanke"); ide u profil.oprema
	efekat: Efekat,
}

local K = {}

K.MESTA_OPREME = table.freeze({
	Noge = "Boots",
	Jela = "Wrap",
	Fenjer = "Lantern",
	Sanke = "Sled",
}) :: { [string]: string }

local lista: { Dugme } = {
	-------------------------------------------------------------- prvi minut (Fence $15 je iz razrade)
	{ id = "Fence", ime = "Fence", opis = "A wooden fence around your grove.", grupa = "Odbrana", cena = 15, efekat = { zid = 3 } },
	{ id = "GroveSlot1", ime = "Grove Slot +2", opis = "Room for 2 more firs.", grupa = "Gaj", cena = 40, zavisi = "Fence", efekat = { slotovi = 2 } },
	{ id = "Lanterns", ime = "Lanterns", opis = "Four lanterns. Light slows the things that come at night.", grupa = "Svetlo", cena = 60, zavisi = "Fence", efekat = { svetlo = 30 } },
	{ id = "Gate", ime = "Gate", opis = "A gate that creaks shut behind you.", grupa = "Odbrana", cena = 120, zavisi = "Fence", efekat = { zid = 4 } },
	{ id = "BellLine", ime = "Bell Line", opis = "Bells on a rope. They ring when something crosses.", grupa = "Zamke", cena = 200, zavisi = "Gate", efekat = { zvono = true } },
	{ id = "GroveSlot2", ime = "Grove Slot +2", opis = "Room for 2 more firs.", grupa = "Gaj", cena = 350, zavisi = "GroveSlot1", efekat = { slotovi = 2 } },
	{ id = "QuietBoots", ime = "Quiet Boots", opis = "Soft soles. Your steps are much quieter.", grupa = "Oprema", cena = 500, zavisi = "Gate", oprema = "Noge", efekat = { bukaKoraka = 0.6 } },
	{ id = "BiggerPots", ime = "Bigger Pots", opis = "Every fir in your grove earns 10% more.", grupa = "Gaj", cena = 800, zavisi = "GroveSlot2", efekat = { zaradaBonus = 0.1 } },
	{ id = "Bonfire", ime = "Bonfire", opis = "A big fire in the middle of your base.", grupa = "Svetlo", cena = 1200, zavisi = "Lanterns", efekat = { svetlo = 45 } },
	{ id = "BearTrap", ime = "Bear Trap", opis = "Holds whatever steps in it for a few seconds.", grupa = "Zamke", cena = 1500, zavisi = "BellLine", efekat = { zamka = 4 } },
	{ id = "StoneWall", ime = "Stone Wall", opis = "A stone wall instead of the fence.", grupa = "Odbrana", cena = 2500, zavisi = "Gate", zamenjuje = "Fence", efekat = { zid = 8 } },
	{ id = "HushWrap", ime = "Hush Wrap", opis = "Wrap the fir you carry. It whispers quieter.", grupa = "Oprema", cena = 3000, zavisi = "QuietBoots", oprema = "Jela", efekat = { bukaJele = 0.6 } },
	{ id = "GroveSlot3", ime = "Grove Slot +3", opis = "Room for 3 more firs.", grupa = "Gaj", cena = 4000, zavisi = "BiggerPots", efekat = { slotovi = 3 } },
	{ id = "Watchtower", ime = "Watchtower", opis = "See what is coming from the woods sooner.", grupa = "Odbrana", cena = 6000, zavisi = "StoneWall", efekat = { upozorenje = 15 } },
	{ id = "HoodedLantern", ime = "Hooded Lantern", opis = "A lantern that does not draw them in.", grupa = "Oprema", cena = 8000, zavisi = "HushWrap", oprema = "Fenjer", efekat = { fenjerPrivlaci = 0.5 } },
	{ id = "SaltCircle", ime = "Salt Circle", opis = "A ring of salt around your grove.", grupa = "Zamke", cena = 10000, zavisi = "BearTrap", efekat = { krug = 6 } },
	{ id = "Floodlight", ime = "Floodlight", opis = "A strong light on a pole.", grupa = "Svetlo", cena = 15000, zavisi = "Bonfire", efekat = { svetlo = 70 } },
	{ id = "Greenhouse", ime = "Greenhouse", opis = "3 more slots under glass. Firs earn 15% more.", grupa = "Gaj", cena = 25000, zavisi = "GroveSlot3", efekat = { slotovi = 3, zaradaBonus = 0.15 } },
	{ id = "OldWoodcutter", ime = "Old Woodcutter", opis = "Tends your grove while you are away.", grupa = "Radnici", cena = 40000, zavisi = "Greenhouse", efekat = { offlineBonus = 0.5 } },
	{ id = "Sled", ime = "Sled", opis = "Pull big firs faster.", grupa = "Oprema", cena = 50000, zavisi = "HoodedLantern", oprema = "Sanke", efekat = { brzinaNosenja = 0.1 } },
	{ id = "GroveSlot4", ime = "Grove Slot +3", opis = "Room for 3 more firs.", grupa = "Gaj", cena = 80000, zavisi = "Greenhouse", efekat = { slotovi = 3 } },
	{ id = "NightWatchman", ime = "Night Watchman", opis = "Keeps your lights on when you are not home.", grupa = "Radnici", cena = 120000, zavisi = "Watchtower", efekat = { radnik = "Svetla", upozorenje = 5 } },
	{ id = "GreenhouseWing", ime = "Greenhouse Wing", opis = "More glass. Firs earn 15% more.", grupa = "Gaj", cena = 250000, zavisi = "GroveSlot4", efekat = { zaradaBonus = 0.15 } },
}

local dugmici: { [string]: Dugme } = {}
local redosled: { string } = {}
for _, d in lista do
	local postoji = dugmici[d.id]
	assert(postoji == nil, "KonfigPlaca: dupli id " .. d.id)
	dugmici[d.id] = d
	table.insert(redosled, d.id)
end
table.sort(redosled, function(a, b)
	return dugmici[a].cena < dugmici[b].cena
end)

K.DUGMICI = table.freeze(dugmici)
K.REDOSLED = table.freeze(redosled)

function K.dugme(id: any): Dugme?
	if type(id) ~= "string" then
		return nil
	end
	return dugmici[id]
end

------------------------------------------------------------------ uključeno u novoj igri (skrivalica, Nikola 20.12.)
-- Plac iz Till Dawn se koristi u novoj igri samo kao: dodela placa, spawn kod kapije i mesta za spajanje jela.
-- Dugmići za kupovinu, zarada $/s, offline zarada i Keep/Sell su ISKLJUČENI dok se ne odluči šta ostaje.
K.DUGMAD_UKLJUCENA = false -- dugmići za kupovinu i modeli kupljenog (Fence, Lanterns ...)
K.ZARADA_UKLJUCENA = false -- isplata gaja $/s i offline zarada
K.STARI_GAJ = false -- jele iz profil.gaj na placu i sadnja (Till Dawn); podaci ostaju u profilu netaknuti
K.ODLUKE_UKLJUCENE = false -- Keep/Sell posle sadnje retke jele

------------------------------------------------------------------ placevi (baza 4 × 4, 10 igrača; plan trga v3, 20.12.)
-- Polja 60 × 60, ulice 12, trg u sredini (x i z od -66 do 66), ograda baze na ±138.
-- smer = gde gleda ulaz placa (ka trgu, Nikola 22.12.): Sever = -Z, Istok = +X, Jug = +Z, Zapad = -X.
-- Ugaoni placevi (108, 108) i (-108, -108) gledaju na ulicu koja vodi do trga.
-- Uglovi (108, -108) i (-108, 108) nisu placevi.
K.BROJ_PLACEVA = 10
K.VELICINA = 60 -- plac je VELICINA × VELICINA
K.PLACEVI = table.freeze({
	{ x = 36, z = -108, smer = "Jug" },
	{ x = 108, z = -36, smer = "Zapad" },
	{ x = 108, z = 36, smer = "Zapad" },
	{ x = 108, z = 108, smer = "Sever" },
	{ x = 36, z = 108, smer = "Sever" },
	{ x = -36, z = 108, smer = "Sever" },
	{ x = -108, z = 36, smer = "Istok" },
	{ x = -108, z = -36, smer = "Istok" },
	{ x = -108, z = -108, smer = "Jug" },
	{ x = -36, z = -108, smer = "Jug" },
}) :: { { x: number, z: number, smer: string } }
K.SMEROVI = table.freeze({
	Sever = { 0, -1 },
	Istok = { 1, 0 },
	Jug = { 0, 1 },
	Zapad = { -1, 0 },
}) :: { [string]: { number } }

------------------------------------------------------------------ raspored na placu (lokalno, vidi gore)
-- 10 mesta za spajanje u obliku slova U (plan 22.12.: https://claude.ai/artifact/KAZoccin9evJ6Qfgssu9ng).
-- Otvor U-a gleda ka ulazu (trgu). Plan je gledan sa ulaza ka kolibi, pa je +X ovde levo od igrača koji ulazi:
-- mesto 1 levo, 2 desno, 3 levo ... 9 i 10 pored kolibe.
K.SLOTOVI = table.freeze({
	{ 21, -12, 90 },
	{ -21, -12, -90 },
	{ 21, -2, 90 },
	{ -21, -2, -90 },
	{ 21, 8, 90 },
	{ -21, 8, -90 },
	{ 21, 18, 90 },
	{ -21, 18, -90 },
	{ 13.5, 24, 30 },
	{ -13.5, 24, -30 },
}) :: { { number } } -- [n] = { x, z, okret } lokalno; okret (stepeni) = lice jele i tabla gledaju ka sredini placa
K.BINA = table.freeze({ x = 0, z = 1, r = 7 }) -- otvaranje 1 ili 3 jele
K.BINA_JELE = table.freeze({ 4.6, 0, -4.6 }) :: { number } -- x tri jele na bini (razmak kao KonfigFX.GRUPA)
K.KOLIBA = table.freeze({ x = 0, z = 25 }) -- Plac_Koliba od stepena KOLIBA_OD, do tada Plac_Sto_Ogledalo
K.KOLIBA_OD = 3
K.OGLEDALO = table.freeze({ x = 3.2, z = 24 }) -- dugme "Skins"
K.POLICA = table.freeze({ x = -3.2, z = 24 }) -- dugme "Powerups"
K.PANJEVI_DRUG = table.freeze({ { 17, -23 }, { 13, -23 } }) :: { { number } } -- 1 = vlasnik, 2 = gost
-- na kojoj visini od tla stoji jela
K.VISINA_PANJ = 1.3
K.VISINA_PANJ_DRUG = 1.1
K.VISINA_BINA = 0.75 -- pod bine
K.VISINA_BINA_JELE = 0.9 -- vrh tri niska panja na bini, na njima stoje jele
K.BINA_JELE_Z = 0.3 -- ti panjevi su malo iza centra bine
K.JELA_SKALA = 1.6 -- jele na placu su veće nego u šumi

-- Mesta za dugmiće koji se trenutno mogu kupiti (popunjavaju se redom, najjeftiniji prvi).
K.DUGMAD_MESTA = table.freeze({
	{ -21, -30 },
	{ -7, -30 },
	{ 7, -30 },
	{ 21, -30 },
	{ -35, -30 },
	{ 35, -30 },
	{ -14, -20 },
	{ 14, -20 },
}) :: { { number } }
K.DUGME_DOMET = 12 -- Plac_Kupi preko remote-a: igrač mora biti bliže od ovoga dugmetu

-- Gde se igrač pojavi: na ulazu, licem ka svojim jelama (+Z).
K.SPAWN = table.freeze({ x = 0, y = 3, z = -16 }) -- dovoljno od ulaza da kamera (12,5 iza lika) ne gleda kroz tablu sa imenom

------------------------------------------------------------------ zarada i odluke
K.ISPLATA_SEKUNDI = 2 -- koliko često gaj isplaćuje (igrač ima atribut TD_Zarada = $/s za glatko brojanje)
K.ODLUKA_SEKUNDI = 20 -- Keep/Sell rok posle sadnje retke jele
K.ODLUKA_PODRAZUMEVANO = "Keep" -- ako igrač ne odgovori na vreme
K.KUPOVINA_SAMO_DANJU = false -- T13 može da uključi ("dan gradi")

------------------------------------------------------------------ Peddler (trgovac u bazi)
-- Ako na mapi postoji deo/model "TD_Peddler" koristi se on; inače privremeni štand na ovom mestu (svet).
-- Nikola 22.12.: Peddler se sklanja sa trga (stara igra). Bez njega ni Sell (Plac_Prodaj) ne radi.
K.PEDDLER_UKLJUCEN = false
K.PEDDLER_POZICIJA = table.freeze({ x = 30, z = 30 })
K.PEDDLER_DOMET = 16 -- Plac_Prodaj: igrač mora biti ovoliko blizu Peddlera
K.BOUND_SE_PRODAJE = true -- Bound jela može da se proda (UI treba da pita "Are you sure?")

return table.freeze(K)
