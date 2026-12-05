-- TeloPodesavanja (ModuleScript) -> ReplicatedStorage.Telo.TeloPodesavanja
-- Sve animacije su iz Roblox-ovih paketa (vlasnik Roblox) pa rade u svakoj igri bez dozvola.
-- ID-jevi su iz Roblox dokumentacije "Use animations"; proveriti u Studiju (Alat_ProveriAnimacije.luau).

local P = {}

P.PAKETI = {
	Rthro = {
		idle = {"rbxassetid://2510196951", "rbxassetid://2510197257"},
		walk = "rbxassetid://2510202577", run = "rbxassetid://2510198475",
		jump = "rbxassetid://2510197830", fall = "rbxassetid://2510195892",
		climb = "rbxassetid://2510192778",
		swim = "rbxassetid://2510199791", swimidle = "rbxassetid://2510201162",
	},
	Knight = {
		idle = {"rbxassetid://657595757", "rbxassetid://657568135"},
		walk = "rbxassetid://657552124", run = "rbxassetid://657564596",
		jump = "rbxassetid://658409194", fall = "rbxassetid://657600338",
		climb = "rbxassetid://658360781",
		swim = "rbxassetid://657560551", swimidle = "rbxassetid://657557095",
	},
	Werewolf = {
		idle = {"rbxassetid://1083195517", "rbxassetid://1083214717"},
		walk = "rbxassetid://1083178339", run = "rbxassetid://1083216690",
		jump = "rbxassetid://1083218792", fall = "rbxassetid://1083189019",
		climb = "rbxassetid://1083182000",
		swim = "rbxassetid://1083222527", swimidle = "rbxassetid://1083225406",
	},
	Elder = { -- koristi se samo za umoran hod / umoran stav
		idle = {"rbxassetid://845397899", "rbxassetid://845400520"},
		walk = "rbxassetid://845403856", run = "rbxassetid://845386501",
	},
}

P.GLAVNI_PAKET = "Werewolf" -- Nikola 5.12.: pogrbljen hod (ranije "Rthro")
P.UMORNI_PAKET = "Elder"   -- meša se kad je Umor visok
P.SEDENJE = "rbxassetid://2506281703"   -- Roblox R15 sit
P.ALAT = "rbxassetid://507768375"       -- Roblox R15 toolnone (drži alat)

-- Brzine (studova/s). HOD/TRCANJE moraju da prate nit kretanja (12 / 20).
P.HOD = 12
P.TRCANJE = 20
-- Brzina pri kojoj animacija ne kliza (meri se u Studiju; početne vrednosti su procena).
P.PRIRODNO = {walk = 18, run = 23, umorWalk = 14} -- rezerva (Rthro, 5.12.); koristi se samo dok SatKoraka/Length nisu spremni
-- AUTO: brzina animacije se računa iz dužine ciklusa (track.Length) i dužine koraka iz SatKoraka,
-- tako da jedan ciklus animacije = dva koraka sata. Radi za svaki paket bez merenja.
P.PRIRODNO_AUTO = true
P.KORAKA_U_CIKLUSU = {walk = 2, run = 2, umorWalk = 2} -- ako animacija ima samo jedan korak po ciklusu, staviti 1
P.MIN_SKALA, P.MAX_SKALA = 0.45, 1.6

-- Umor (atribut Humanoida "Umor" 0..1 iz niti kretanja): od PRAG raste težina umornog hoda.
P.UMOR_PRAG = 0.55
P.UMOR_MAX_TEZINA = 0.85

-- Sinhronizacija sa SatKoraka: gde je u animaciji (0..1) trenutak kad LEVO stopalo udara.
P.FAZA_POMAK = {walk = 0, run = 0, umorWalk = 0}
P.FAZA_SNAGA = 0.25  -- najviše ±25 % ispravke brzine da bi stopalo pratilo sat

P.PRELAZ = 8          -- brzina pretapanja težina (veće = brže)

-- Nagib u skretanju i glava
P.NAGIB_MAX = math.rad(12)
P.NAGIB_K = 0.12      -- nagib = -brzinaOkreta * (brzina/TRCANJE) * K
P.NAGIB_ZNAK = 1      -- ako se naginje na pogrešnu stranu, staviti -1
P.NAGIB_GLATKO = 7
P.GLAVA_YAW_MAX = math.rad(70)
P.GLAVA_PITCH_MAX = math.rad(50)
P.GLAVA_TEZINA = 0.8
P.GLAVA_SLANJE_HZ = 10
P.DALJINA_DETALJA = 150   -- dalje od ovoga se nagib/glava ne računaju za druge

-- Telo u prvom licu
P.PRVO_LICE_PRAG = 1.5               -- kamera bliže glavi od ovoga = prvo lice
P.PRVO_LICE_POMAK = Vector3.new(0, 0, -1.0) -- kamera napred da ramena ne prekrivaju pogled dole
P.PRVO_LICE_SAKRIJ = {UpperTorso = true} -- delovi tela sakriveni u prvom licu (grudi i ramena zaklanjaju noge)

return P
