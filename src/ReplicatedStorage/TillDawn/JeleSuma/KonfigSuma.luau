--!strict
--[[
	KONFIG SUMA  (ModuleScript "KonfigSuma" u ReplicatedStorage.TillDawn.JeleSuma) — klijent i server

	Brojke za jele u šumi (nit T6): koliko ih ima, gde smeju da niknu, koliko su retke po dubini
	i noću, kad se vraćaju, kako sijaju i šapuću. Sve su POČETNE; balans (T13) menja samo ovaj fajl.
	Vrste, retkosti, pojasi i doba su u Osnova.KonfigJela (ne ponavljaju se ovde).
]]

local K = {}

-- Biomi u kojima se jele pojavljuju. Prva proba ("Proba Crne šume"): samo Sever.
-- Kasnije: { "Sever", "Zapad", "Jug", "Istok" }.
K.AKTIVNI_BIOMI = { "Sever" } :: { string }

-- Pravac bioma od centra mape: ugao u stepenima, 0 = sever (-Z), 90 = istok (+X), 180 = jug, 270 = zapad.
K.UGAO_BIOMA = table.freeze({ Sever = 0, Istok = 90, Jug = 180, Zapad = 270 }) :: { [string]: number }
-- Pola širine sektora gde se traži mesto (biom je 90°, rubove proverava i Biomi.tezine).
K.POLA_SEKTORA = 42
-- Tačka važi samo ako je težina bioma bar ovolika (bez jela u pojasu prelaza između bioma).
K.MIN_TEZINA_BIOMA = 0.85

-- Koliko jela stoji u JEDNOM biomu po pojasu (1 Ivica, 2 Suma, 3 Duboko), danju.
-- Zbir je cilj za ceo biom; jele niču u LANCIMA (vidi ispod), pa se po pojasima raspodele same.
K.BROJ_PO_POJASU = { 120, 80, 50 } :: { number } -- 16.12. Nikola: "i dalje malo", najviše blizu baze (bilo 36/40/34)
-- Noću ih ima više (noć je vreme lova).
K.NOC_MNOZILAC_BROJA = 1.3
-- Za svakog igrača preko prvog +8 %, najviše x1.6.
K.PO_IGRACU = 0.08
K.MAX_MNOZILAC_IGRACA = 1.6

-- Posebna mesta (zone iz modula Biomi). Vrsta sa posebnoMesto ovde raste SAMO u toj zoni,
-- a zona ima svoje mesto(a) za jelu pored običnih. Posebna mesta kojih nema ovde
-- (Groblje, Kapela za Zapad) se za sada ne poštuju: ta vrsta raste bilo gde u svom biomu.
export type Mesto = { biom: string, x: number, z: number, r: number, pojas: number, broj: number }
K.MESTA = table.freeze({
	ZvezdanaCistina = { biom = "Sever", x = 0, z = -1306, r = 55, pojas = 3, broj = 1 },
}) :: { [string]: Mesto }
-- U posebnom mestu jela te zone ima veću šansu (inače bi Galaxy Fir praktično nikad ne nikla).
K.MESTO_BONUS = 12

-- Šansa po retkosti dolazi iz KonfigJela.RETKOSTI[n].sansa, pa se množi:
--   BONUS_DUBINE[pojas] ^ (nivo - 1)   dublje = ređe jele češće
--   BONUS_NOCI ^ (nivo - 1)            noću isto
K.BONUS_DUBINE = { 1, 1.3, 1.7 } :: { number }
K.BONUS_NOCI = 1.25
-- Tajna (Elder Fir) ima sansa 0 u KonfigJela; ovde je njena šansa po pojavljivanju, samo Duboko.
K.SANSA_TAJNA = 0.0005
K.TAJNA_POJAS = 3

-- LANCI (15.12. Nikola: sa svake jele mora da se vidi sledeća BOLJA jela).
-- Vrh lanca se bira prirodnom šansom (retke ostaju retke), pa se od njega ka centru stave
-- jeftinije vrste. Idući od centra ka dubini, svaka sledeća jela je vrednija (KonfigJela zarada)
-- i vidi se sa prethodne: zrak od očiju igrača kod prethodne do krošnje sledeće ne sme da udari
-- drvo, kamen, brdo ni građevinu.
K.LANAC_KORAK = { 35, 65 } :: { number } -- studova između dve jele u lancu (noću je magla gusta)
K.LANAC_SKRETANJE = 40 -- stepeni levo/desno od pravca "dalje od centra"
K.LANAC_MAX = 7 -- najviše jela u jednom lancu
K.LANAC_POJAS_VRHA = { 0.5, 0.3, 0.2 } :: { number } -- u kom pojasu je vrh lanca (16.12. više blizu baze)
K.VISINA_OCIJU = 5 -- odakle igrač gleda (iznad tla kod prethodne jele)
K.VIDLJIVO_VISINA = 0.7 -- do kog dela visine sledeće jele mora da se vidi (0..1)

-- Razmak i mesto
K.MIN_RAZMAK = 18 -- između dve jele u šumi (bilo 40, pa 28)
K.IGRAC_RAZMAK = 45 -- nova jela ne nikne bliže igraču (da ne iskoči pred očima); ne važi za prvo punjenje
K.MIN_NORMALA_Y = 0.8 -- strmije od ~37° ne
K.SLOBODNO_POLUPRECNIK = 2.2 -- oko mesta ne sme biti drvo, kamen, građevina (sferni zrak odozgo)
-- 16.12. proba: jele su nicale u velikim jelama i ispod grana (drveće nema koliziju). Zrak sada
-- kreće visoko i hvata i delove BEZ kolizije: ni deblo, ni krošnja iznad jele.
K.SLOBODNO_VISINA = 140
K.UPUSTI_U_TLO = 0.25 -- grudva malo ukopana u sneg
K.POKUSAJA_PO_JELI = 24

-- Tempo
K.PROVERA_SEKUNDI = 2 -- koliko često server proverava šumu
K.MAX_NOVIH_PO_PROVERI = 12 -- novih jela po proveri (posle prvog punjenja; jedan lanac je do LANAC_MAX)
K.PONOVO_NIKNE = { 20, 60 } :: { number } -- sekundi dok na mestu uzete jele ne nikne nova (min, max)
K.VRATI_POSLE_SEKUNDI = 40 -- ispuštena (ostavljena) jela se toliko čeka, pa se vraća na novo mesto
K.POMERENA_STUDOVA = 6 -- jela dalje od svog mesta = pomerena (neko ju je nosio)
K.PALA_ISPOD_Y = -200 -- propala kroz mapu -> odmah nazad

-- Lebdi iznad snega (studovi), po vrsti
K.LEBDI = table.freeze({ Ukleta = 1.2 }) :: { [string]: number }
-- model sa atributom Lebdi = true (T2), a nije u LEBDI
K.LEBDI_PODRAZUMEVANO = 1.2

-- Obris u boji retkosti (iz Highlight-a "Obris" u T2 modelu). Roblox crta najviše 255 Highlight-a i broji
-- i ugašene, pa ga klijent pravi samo za najbližih MAX_OBRISA (ostatak ostaje za druge teme).
-- Obris se vidi i danju (izviđanje), i kad jela spava.
K.MAX_OBRISA = 28
K.OBRIS_DALJINA = 220

-- Sjaj (klijent). Za retkost < SJAJ_OD_RETKOSTI nema čestica.
K.SJAJ_OD_RETKOSTI = 2
K.SJAJ_DALJINA = 140 -- dalje od ovoga efekti se skidaju (telefon)
K.MAX_SJAJA = 12 -- najviše toliko najbližih jela sija istovremeno
-- Čestice po retkosti (1..7): koliko u sekundi; izlaze iz dela "_Iglice" (ili "_Sjaj").
-- Svetlo: PointLight koji model već ima (T2 ga stavlja u _Sjaj za Legendarnu+) pali se samo blizu;
-- ako ga nema, a KonfigJela retkost.svetlo = true, klijent ga napravi.
K.CESTICE = { 0, 1.5, 2.5, 4, 6, 8, 10 } :: { number }
K.SVETLO_DOMET = { 0, 0, 0, 0, 10, 12, 14 } :: { number }
K.SVETLO_JACINA = 0.8
-- "_Sjaj" deo modela: providnost kad je jela budna / kad spava (danju retke spavaju)
K.SJAJ_BUDNA = 0.55
K.SJAJ_SPAVA = 0.92

-- Šapat (klijent, 3D zvuk). Zvuci: SoundService.TillDawn_Sapat (folder sa Sound-ovima; Sound može
-- imati atribut "Regije" = "od-do;od-do" u sekundama, kao atlas koraka). Bez foldera nema šapata.
K.SAPAT_OD_RETKOSTI = 2
K.SAPAT_DALJINA = { 0, 28, 36, 46, 58, 70, 85 } :: { number } -- RollOffMaxDistance po retkosti
K.SAPAT_GLASNOCA = { 0, 0.35, 0.45, 0.55, 0.65, 0.75, 0.85 } :: { number }
K.SAPAT_PAUZA = { 5, 11 } :: { number } -- sekundi između dva šapata iste jele (min, max)
K.MAX_SAPATA = 3 -- najviše toliko najbližih jela šapuće u isto vreme
K.SAPAT_TON = { 0.85, 1.1 } :: { number } -- PlaybackSpeed (min, max)

return table.freeze(K)
