--!strict
--[[
	KONFIG PLACA  (ModuleScript "KonfigPlaca" u ReplicatedStorage.TillDawn.Plac) — nit T7

	Sve brojke tycoon placa: dugmići za kupovinu (zgrade, odbrana, svetla, zamke, radnici, oprema),
	raspored placa (slotovi gaja, mesta dugmića, spawn), Keep/Sell rok i Peddler.
	Balans (T13) menja SAMO ovaj fajl. Tekst za igrača (ime, opis) je na engleskom.

	Koordinate na placu su LOKALNE (studovi), u odnosu na centar placa na tlu:
	  -Z = napred, ka KAPIJI (kapija gleda OD centra mape, ka šumi), +Z = nazad (gaj), +X = desno.
	  Plac je 110 × 110 (ivice na ±55).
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

------------------------------------------------------------------ placevi
K.BROJ_PLACEVA = 8
K.VELICINA = 110 -- plac je VELICINA × VELICINA
-- Ako na mapi nema Plac_N (blokaut), centar se računa: poluprečnik i ugao (od severa, u smeru kazaljke).
K.POLUPRECNIK = 200
K.UGAO_PRVOG = 22.5
K.UGAO_KORAK = 45

------------------------------------------------------------------ raspored na placu (lokalno, vidi gore)
-- Gaj u obliku slova U (Nikola 15.12.): leva kolona, zadnji red i desna kolona mreže 8 × 5, sredina prazna.
-- Otvor U-a gleda ka kapiji. Redosled: leva kolona od kapije ka nazad, zadnji red sleva nadesno, desna kolona od nazad ka kapiji.
-- 16 mesta = najviše slotova (3 na početku + 13 iz dugmića Grove Slot/Greenhouse).
K.SLOT_X0 = -38.5 -- leva kolona
K.SLOT_DX = 11 -- razmak u redu
K.SLOT_Z0 = 6 -- prvi (najbliži kapiji) red
K.SLOT_DZ = 10 -- razmak između redova
K.SLOT_KOLONA = 8
K.SLOT_REDOVA = 5
local slotovi: { { number } } = {}
do
	local xL = K.SLOT_X0
	local xD = K.SLOT_X0 + (K.SLOT_KOLONA - 1) * K.SLOT_DX
	local zZadnji = K.SLOT_Z0 + (K.SLOT_REDOVA - 1) * K.SLOT_DZ
	for red = 0, K.SLOT_REDOVA - 1 do
		table.insert(slotovi, { xL, K.SLOT_Z0 + red * K.SLOT_DZ })
	end
	for kol = 1, K.SLOT_KOLONA - 2 do
		table.insert(slotovi, { K.SLOT_X0 + kol * K.SLOT_DX, zZadnji })
	end
	for red = K.SLOT_REDOVA - 1, 0, -1 do
		table.insert(slotovi, { xD, K.SLOT_Z0 + red * K.SLOT_DZ })
	end
end
K.SLOTOVI = table.freeze(slotovi) -- [n] = { x, z } lokalno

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

-- Gde se igrač pojavi (unutra, kod kapije, gleda ka kapiji i šumi).
K.SPAWN = table.freeze({ x = 0, y = 3, z = -42 })

------------------------------------------------------------------ zarada i odluke
K.ISPLATA_SEKUNDI = 2 -- koliko često gaj isplaćuje (igrač ima atribut TD_Zarada = $/s za glatko brojanje)
K.ODLUKA_SEKUNDI = 20 -- Keep/Sell rok posle sadnje retke jele
K.ODLUKA_PODRAZUMEVANO = "Keep" -- ako igrač ne odgovori na vreme
K.KUPOVINA_SAMO_DANJU = false -- T13 može da uključi ("dan gradi")

------------------------------------------------------------------ Peddler (trgovac u bazi)
-- Ako na mapi postoji deo/model "TD_Peddler" koristi se on; inače privremeni štand na ovom mestu (svet).
K.PEDDLER_POZICIJA = table.freeze({ x = 30, z = 30 })
K.PEDDLER_DOMET = 16 -- Plac_Prodaj: igrač mora biti ovoliko blizu Peddlera
K.BOUND_SE_PRODAJE = true -- Bound jela može da se proda (UI treba da pita "Are you sure?")

return table.freeze(K)
