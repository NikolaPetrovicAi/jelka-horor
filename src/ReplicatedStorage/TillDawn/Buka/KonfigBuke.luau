--!strict
--[[
	KONFIG BUKE  (ModuleScript "KonfigBuke" u ReplicatedStorage.TillDawn.Buka) — klijent i server

	Brojke za buku tragača (nit B, skrivalica 21.12.). Server računa buku iz PREĐENOG PUTA lika
	(ne veruje klijentu), klijent iste brojke koristi samo za prikaz (merač buke, znak granja).
	Sve su početne; balans menja samo ovaj fajl. Samo brojevi i stringovi (testovi ga učitavaju van Roblox-a).

	Jačina je 0..1. Čuvar čuje zvuk do DOMET_SLUHA * jacina studova.
]]

local K = {}

------------------------------------------------------------------ koraci
K.BRZINA_HOD = 12 -- isto kao Kretanje.Podesavanja.BrzinaHod
K.BRZINA_TRK = 20 -- isto kao Kretanje.Podesavanja.BrzinaTrk
K.MIN_BRZINA = 1.5 -- sporije od ovoga = stoji (nema koraka)
K.CUCANJ_MAX_BRZINA = 8.5 -- čučanj važi samo dok ide ovoliko sporo (12 * 0.55 = 6.6 + tolerancija)

K.BUKA_CUCANJ = 0.04 -- skoro ništa: čuje se samo izbliza
K.BUKA_SPORO = 0.15 -- hod pola brzine (palac na telefonu)
K.BUKA_HOD = 0.35
K.BUKA_TRK = 0.85
K.BUKA_PUZANJE = 0.06 -- oboren igrač koji puzi (čuvar ga ionako vidi)

K.KORAK_CUCANJ = 3.6 -- dužina koraka (studova) za brojanje koraka
K.KORAK_HOD = 5.5 -- isto kao Kretanje.Podesavanja.KorakHod
K.KORAK_TRK = 7.7
K.KORAK_PUZANJE = 2.5
K.MIN_BRZINA_PUZANJE = 0.5

K.DOSKOK_PAD = 7 -- pad sa visine veće od ovoliko studova pravi buku doskoka
K.BUKA_DOSKOK = 0.6

------------------------------------------------------------------ sluh čuvara
K.DOMET_SLUHA = 140 -- studova pri jačini 1 (trk 0.85 -> ~119, hod 0.35 -> 49, čučanj 0.04 -> 5,6)

------------------------------------------------------------------ granje
-- Vrste prirode (atribut "Vrsta" modela u workspace.Mapa.Objekti, vidi DetaljiOkoIgraca.PrirodaPolja)
-- čije granje/žbun pravi buku kad prođeš kroz njih: poluprečnik granja u visini tela pri skali 1.
-- Mlada/Obicna iz GranjeSavija (domet donjeg granja), žbunje iz PrirodaPolja.R.
K.GRANJE_VRSTE = {
	Mlada = 4.0,
	Obicna = 7.5,
	Suva = 3.2,
	ZbunS = 2.4,
	ZbunK = 1.5,
	ZbunSuvi = 1.5,
} :: { [string]: number }
K.GRANJE_LIK = 1.2 -- poluprečnik lika
K.GRANJE_PAUZA = 0.9 -- s između dva šuškanja istog igrača dok ide kroz granje
K.GRANJE_CUCANJ = 0.3 -- jačina šuškanja: čučanj kroz granje se ipak čuje
K.GRANJE_HOD = 0.55
K.GRANJE_TRK = 0.8
K.GRANJE_MIN_BRZINA = 2 -- stojiš u granju = tišina

------------------------------------------------------------------ server
K.UZORAK_SEKUNDI = 0.1 -- koliko često server meri pomeraj
K.TELEPORT_PRAG = 40 -- pomeraj veći od ovoga za jedan uzorak = teleport, ne broji se
K.GLATKOST = 0.5 -- 0..1, koliko nova brzina menja staru (uzorci su kratki)

return table.freeze(K)
