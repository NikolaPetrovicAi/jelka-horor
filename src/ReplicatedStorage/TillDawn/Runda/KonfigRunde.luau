--!strict
--[[
	KONFIG RUNDE  (ModuleScript "KonfigRunde" u ReplicatedStorage.TillDawn.Runda) – nit R

	Brojke za rundu skrivalice. Balans menja samo ovaj fajl.
	Odluke (Nikola 19.–20.12.): nema ciklusa dan/noć; runda počne odjednom noću, traje 3 min,
	zadnjih 30 s sviće; kad svane svi se vrate na svoje placeve i tamo je dan.
	10 igrača, 1 čuvar, glasanje između 2 random bioma (od 4).

	Koordinate: centar (0,0), sever = -Z, istok = +X (isto kao ReplicatedStorage.Biomi).
]]

local K = {}

------------------------------------------------------------------ trajanja (sekunde)
K.PLAC_SEKUNDI = 40 -- dan na placu između rundi: spajanje, otvaranje, izbor powerupa (Nikola 22.12.)
K.GLASANJE_SEKUNDI = 15 -- glasanje za biom (ekran na placu)
K.NOC_SEKUNDI = 180 -- cela runda u šumi, UKLJUČUJUĆI svitanje
K.SVITANJE_SEKUNDI = 30 -- zadnjih N s runde sviće
K.KRAJ_SEKUNDI = 7 -- ekran pobede u šumi (spisak igrača i slike nagrada), pa svi nazad na plac
K.PRELAZ_SEKUNDI = 0.6 -- zatamnjenje pre prebacivanja (klijent ga prikazuje)

------------------------------------------------------------------ igrači
K.MAX_IGRACA = 10
-- Uvek bar MIN_UCESNIKA u rundi: ako je pravih igrača manje, ostalo popune botovi (tema Botovi).
K.MIN_UCESNIKA = 3
K.MIN_PRAVIH = 1 -- runda čeka bar ovoliko pravih igrača
-- Šansa za čuvara: težina = 1 + TEZINA_PO_RUNDI * (runde zaredom bez čuvara). Može 2x zaredom (težina 1).
K.TEZINA_PO_RUNDI = 1
-- Kad čuvar pobeđuje u zoru (Nikola 27.12.): od POLA_OD tragača naviše dovoljna je bar polovina, ispod toga svi.
K.POLA_OD = 4

------------------------------------------------------------------ biomi i prostor
K.BIOMI = { "Sever", "Istok", "Jug", "Zapad" }
-- smer ose bioma (x, z) od centra mape
K.OSE = {
	Sever = { 0, -1 },
	Istok = { 1, 0 },
	Jug = { 0, 1 },
	Zapad = { -1, 0 },
} :: { [string]: { number } }

-- Granice bioma tokom runde (sektor od 90° oko ose; vidljiva granica na tlu ima šum ±40–80 studova).
K.GRANICA_R_MIN = 380 -- bliže centru = baza (vraća se nazad)
K.GRANICA_R_MAX = 1490 -- dalje = ivica mape
K.GRANICA_UGAO = 46 -- stepeni od ose bioma; preko = vraćanje
K.UPOZORENJE_UGAO = 40 -- od ovog ugla je pojas uz granicu (tu server ne prebacuje igrače)
K.UPOZORENJE_R = 40 -- isti pojas: N studova pre GRANICA_R_MIN/MAX
K.GRANICA_PROVERA = 0.4 -- s između provera na serveru

-- Ledena barijera na granici (Nikola 24.12.: bez teksta, pojavi se kad igrač priđe). Crta je klijent (Barijera.client).
K.BARIJERA_UNUTRA = 4 -- studova unutar granice; igrač stane na njoj pre nego što ga server vrati
K.BARIJERA_KOMAD = 8 -- dužina jednog komada (prati teren)
K.BARIJERA_VISINA = 20 -- koliko viri iz tla
K.BARIJERA_VIDI_OD = 45 -- s ove daljine počinje da se nazire
K.BARIJERA_PUNA = 12 -- ovde je potpuno vidljiva

-- Baza (igrači koji nisu u rundi ne izlaze iz nje): kvadrat ±BAZA_POLA oko centra.
K.BAZA_POLA = 175

-- Tačke ulaska: čuvar na sredini bioma, tragači raštrkani.
K.CUVAR_R = 930
K.TRAGAC_R_MIN = 470
K.TRAGAC_R_MAX = 1380
K.TRAGAC_UGAO = 34 -- najviše stepeni od ose
K.RAZMAK_OD_CUVARA = 320 -- tragač najmanje ovoliko od čuvara
K.RAZMAK_TRAGACA = 90 -- tragači međusobno
K.PRIJATELJ_RAZMAK = { 8, 14 } -- Roblox prijatelji (tragači) se stvore jedan pored drugog, ovoliko studova
K.PRIJATELJ_POKUSAJA = 120 -- posle ovoga prijatelj dobije običnu tačku
K.POKUSAJA = 400 -- pokušaja po tački pre popuštanja razmaka

return table.freeze(K)
