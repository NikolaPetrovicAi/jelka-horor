--!strict
--[[
	KONFIG EFEKATA  (ModuleScript "KonfigEfekata" u ReplicatedStorage.TillDawn.Powerupi) — klijent i server

	Sve brojke efekata 24 powerupa. Imena i opisi su u KonfigPowerupa, kod efekata u ServerScriptService.TillDawn.Powerupi.
	Šta je u odobrenoj listi (20.12.) a šta moja početna vrednost: "(lista)" = piše u listi, ostalo se slobodno menja.
	Samo brojevi i stringovi (testovi ga učitavaju van Roblox-a).
]]

local K = {}

K.OTKUCAJ = 0.1 -- s, koliko često server osvežava efekte
K.HLADJENJE = 3 -- s posle kraja efekta do sledećeg pritiska, ako powerup nema svoje

-- traje = s efekta (0 = odmah gotovo), hladjenje = s posle toga, najvise = pritisaka po rundi
K.EFEKTI = {
	------------------------------------------------------------------ tragač
	QuietHands = {},
	PineconeDecoy = { traje = 6, daljina = 15, jacina = 0.6, korak = 0.45, let = 0.6, rasipanje = 3 }, -- 15 i 6 s (lista)
	LostPath = { traje = 0, najvise = 1, jacina = 0.95, odCuvara = 200 }, -- jednom po rundi (lista)
	MinersEar = { traje = 8, hladjenje = 10 }, -- (lista)
	NotMe = { traje = 8, hladjenje = 15 }, -- (lista)
	DeadAir = { traje = 10, hladjenje = 20, krug = 20 }, -- (lista)
	QuickFeet = { traje = 5, hladjenje = 5, brzina = 1.35 }, -- 5 s (lista)
	JingleCurse = { traje = 6, hladjenje = 5, brzina = 0.88, jacina = 0.6 }, -- 6 s (lista)
	DeafeningBell = { traje = 2, hladjenje = 20, krug = 40, omama = 3, jacina = 1, svakih = 0.5, domet = 3000 }, -- 40, 3 s, 2 s (lista)
	LightFeet = {},
	GraveWhisper = { traje = 8, hladjenje = 5, krug = 250 }, -- 8 s (lista); bilo 60: tu skoro nikad nema jele. Najviše KonfigSuma.MODEL_DALJINA
	LastBreath = { najvise = 1, daljina = 50, bezTrka = 10 }, -- (lista)

	------------------------------------------------------------------ čuvar
	LongReach = { domet = 1.5, hladjenje = 2 }, -- +50% (lista); traje do sledećeg hvatanja
	CrowWatch = { traje = 0, hladjenje = 5, krug = 15, jacina = 0.9, domet = 300, pauza = 4 }, -- 15 (lista)
	OpenEyes = { traje = 5, hladjenje = 30, bezTrka = 5 }, -- (lista)
	Snare = { traje = 0, hladjenje = 5, krug = 3, brzina = 0.5, usporen = 3, jacina = 0.95, domet = 300 }, -- 3 s (lista)
	EchoPulse = { traje = 2, hladjenje = 10, krug = 40, jacina = 0.35, svakih = 0.4, minBrzina = 0.8 }, -- 2 s, 40 (lista)
	Burrow = { traje = 8, hladjenje = 15, brzina = 1.6, zgrabiPosle = 0.6 }, -- 8 s (lista)
	Rush = { traje = 5, hladjenje = 5, brzina = 1.35 }, -- 5 s (lista)
	Scent = { traje = 8, hladjenje = 5, pamti = 10, svakih = 0.5, krug = 250, prekid = 25 }, -- 8 i 10 s (lista)
	MurderOfCrows = { traje = 10, hladjenje = 20, vrana = 6, poluprecnik = 60, krug = 30, jacina = 0.8, domet = 300, pauza = 1.2, minBrzina = 0.8 }, -- 6, 60, 10 s (lista)
	ListenClose = { krug = 15, jacina = 0.13 }, -- 15 (lista); 0.13 * 140 = 18 studova
	GraspingRoots = { traje = 0, hladjenje = 10, zamki = 3, poluprecnik = 12, krug = 3.5, brzina = 0.5, usporen = 3, jacina = 0.95, domet = 300 }, -- 3 zamke, 3 s (lista)
	PhantomTwin = { traje = 10, hladjenje = 30, ispred = 60 }, -- 10 s (lista)
} :: { [string]: { [string]: number } }

------------------------------------------------------------------ zvuk
-- Sintetički atlas izvoz/powerupi_zvuk/powerupi_atlas.ogg (alati/powerupi_zvuk_atlas.py). Prazno = bez tih zvukova.
K.ZVUK_ID = ""
K.REGIJE = {
	Graktanje = { 0.05, 0.75 },
	Lanac = { 0.95, 2.35 },
	Grana = { 2.55, 3.45 },
	Udar = { 3.65, 4.85 },
	Zvecak = { 5.05, 5.45 },
	Dah = { 5.65, 6.85 },
} :: { [string]: { number } }

return table.freeze(K)
