--!strict
--[[
	KONFIG BOTA  (ModuleScript "KonfigBota" u ReplicatedStorage.TillDawn.Botovi)

	Sve brojke za botove skrivalice. Odluka (Nikola 19.12.): uvek bar 3 učesnika, botovi popune; oznaka [BOT],
	ne glume prave igrače; lakši plen od pravog igrača; bot čuvar = Listener koji sluša.
	Koliko učesnika mora biti: KonfigRunde.MIN_UCESNIKA. Samo brojke i stringovi (testovi ga učitavaju van Roblox-a).
]]

local K = {}

K.OZNAKA = "TD_Bot" -- CollectionService oznaka modela bota (klijent ih po njoj nalazi)
K.FOLDER = "TillDawn_Botovi" -- u workspace-u
K.PREDZNAK = "[BOT] " -- uvek ispred imena
K.IMENA = { "Twig", "Pinecone", "Moss", "Birch", "Acorn", "Bramble", "Thistle", "Sap", "Bark" }
-- boje: jakna, pantalone (koža je ista drvena boja za sve, da se vidi da nisu pravi igrači)
K.KOZA = { 176, 142, 104 }
K.IZGLEDI = {
	{ { 122, 46, 40 }, { 44, 42, 48 } },
	{ { 48, 84, 62 }, { 58, 48, 38 } },
	{ { 168, 118, 44 }, { 40, 46, 60 } },
}

------------------------------------------------------------------ kretanje (iste brzine kao igrač: hod 12, trk 20)
K.BRZINA_HOD = 12
K.BRZINA_TRK = 20
K.BRZINA_CUCANJ = 6.6
K.SNAGA_MAX = 100 -- izdržljivost, kao kod igrača (Kretanje.Podesavanja)
K.SNAGA_TRK = 12 -- troši u sekundi trka
K.SNAGA_ODMOR = 16 -- vraća u sekundi hoda ili stajanja
K.SNAGA_OPET = 40 -- posle iscrpljenosti trči tek od ovoliko
K.PUT_DUZINA = 110 -- studova: putanja se računa u ovolikim delovima
K.PUT_OSVEZI = 1.0 -- s, najčešće računanje putanje
K.STIGAO = 4 -- studova (vodoravno)
K.ZAGLAVLJEN_POSLE = 1.0 -- s bez pomeraja
K.ZAGLAVLJEN_POMERAJ = 1.5 -- studova
K.ODUSTANI_POSLE = 5 -- puta zaglavljen -> mozak bira drugi cilj

K.R_MIN = 450 -- botovi ne idu do same granice bioma (KonfigRunde: 380 do 1490)
K.R_MAX = 1420
K.UGAO_MAX = 36 -- stepeni od ose bioma

------------------------------------------------------------------ bot tragač
K.TRAGAC = {
	OSETI = 42, -- na ovoliko studova primeti čuvara
	REAKCIJA_MIN = 0.5, -- s kasni dok shvati (lakši plen)
	REAKCIJA_MAX = 1.3,
	PANIKA = 0.65, -- šansa da potrči (glasno) umesto da čučne
	BEG_DUZINA = 90,
	BEG_DOSTA = 85, -- čuvar je ovoliko daleko: prestane da beži
	BEG_NAJDUZE = 8, -- s
	KRIJE_MIN = 4, -- s čuči mirno
	KRIJE_MAX = 8,
	POMOC_DOMET = 130, -- ide da digne oborenog do ovoliko studova
	POMOC_CUVAR = 30, -- ne ide ako je čuvar bliže od ovoga oborenom
	POMOC_BLIZU = 5,
	POMOC_STRPLJENJE = 25, -- s pokušava da stigne do istog oborenog
	JELA_DOMET = 550, -- u rundi sa 3 učesnika ima samo 5-6 jela odjednom
	JELA_GLEDA = 1.5, -- s: dok luta, ovoliko često pogleda ima li jele
	JELA_BLIZU = 7,
	JELA_NAJVISE = 3,
	JELA_STRPLJENJE = 60, -- s za jednu jelu, pa bira drugu
	LUTA_MIN = 60, -- studova do sledećeg cilja kad nema jele
	LUTA_MAX = 180,
	TRCI_SANSA = 0.35, -- deo puta pretrči i kad ne mora (pravi buku)
	ODMOR_MIN = 1,
	ODMOR_MAX = 4,
}

------------------------------------------------------------------ bot čuvar (The Listener)
K.CUVAR = {
	GRESKA = 0.12, -- promaši mesto zvuka za ovoliki deo daljine
	GRESKA_MIN = 1,
	GRESKA_MAX = 10,
	PAMTI = 8, -- s pamti zvuk
	PAMTI_BRZINA = 12, -- studova/s: dalek zvuk pamti duže, dok ne stigne
	TRCI_OD_JACINE = 0.5, -- glasan zvuk: trči ka njemu
	TRCI_BLIZU = 45, -- i svaki zvuk bliži od ovoga
	STIGAO = 4,
	SLUSA_MIN = 2, -- s stoji i sluša kad stigne, a nema nikoga
	SLUSA_MAX = 3.5,
	PRETRAGA = 2, -- mesta oko poslednjeg zvuka koja obiđe pre nego što odustane
	PRETRAGA_MIN = 25,
	PRETRAGA_MAX = 55,
	ZGRABI_SVEZ = 0.7, -- s: hvata samo ako je zvuk ovoliko svež
	ZGRABI_BLIZU = 8, -- studova od čuvara do mesta zvuka
	DODIR = 3.5, -- nalete na nekoga i bez zvuka
	POSLE_HVATANJA = 5, -- s ne obraća pažnju na tihe zvuke, da drugar stigne da pomogne
	POSLE_TIHO = 0.5,
	POSLE_DALJINA = 130,
	-- obilazak: mapa je ogromna, pa ponekad krene otprilike ka nekom tragaču (ne tačno)
	NAGOVESTAJ_SANSA = 0.8,
	NAGOVESTAJ_SANSA_MALO = 0.3, -- runda sa 1-3 tragača: ređe pogodi gde su (Nikola 1.1.)
	NAGOVESTAJ_MIN = 30,
	NAGOVESTAJ_MAX = 90,
	OBILAZAK_NAJDUZE = 40, -- s za jedan cilj
}

return table.freeze(K)
