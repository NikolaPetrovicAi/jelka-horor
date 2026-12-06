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
	-- Ostali Roblox paketi (vlasnik Roblox, ID-jevi iz docs "Use animations", 5.12.) za biranje u BiracHoda
	Astronaut = {
		idle = {"rbxassetid://891621366", "rbxassetid://891633237"},
		walk = "rbxassetid://891636393", run = "rbxassetid://891636393",
		jump = "rbxassetid://891627522", fall = "rbxassetid://891617961",
		climb = "rbxassetid://891609353",
		swim = "rbxassetid://891639666", swimidle = "rbxassetid://891663592",
	},
	Bubbly = {
		idle = {"rbxassetid://910004836", "rbxassetid://910009958"},
		walk = "rbxassetid://910034870", run = "rbxassetid://910025107",
		jump = "rbxassetid://910016857", fall = "rbxassetid://910001910",
		climb = "rbxassetid://909997997",
		swim = "rbxassetid://910028158", swimidle = "rbxassetid://910030921",
	},
	Cartoony = {
		idle = {"rbxassetid://742637544", "rbxassetid://742638445"},
		walk = "rbxassetid://742640026", run = "rbxassetid://742638842",
		jump = "rbxassetid://742637942", fall = "rbxassetid://742637151",
		climb = "rbxassetid://742636889",
		swim = "rbxassetid://742639220", swimidle = "rbxassetid://742639812",
	},
	Levitation = {
		idle = {"rbxassetid://616006778", "rbxassetid://616008087"},
		walk = "rbxassetid://616013216", run = "rbxassetid://616010382",
		jump = "rbxassetid://616008936", fall = "rbxassetid://616005863",
		climb = "rbxassetid://616003713",
		swim = "rbxassetid://616011509", swimidle = "rbxassetid://616012453",
	},
	Mage = {
		idle = {"rbxassetid://707742142", "rbxassetid://707855907"},
		walk = "rbxassetid://707897309", run = "rbxassetid://707861613",
		jump = "rbxassetid://707853694", fall = "rbxassetid://707829716",
		climb = "rbxassetid://707826056",
		swim = "rbxassetid://707876443", swimidle = "rbxassetid://707894699",
	},
	Ninja = {
		idle = {"rbxassetid://656117400", "rbxassetid://656118341"},
		walk = "rbxassetid://656121766", run = "rbxassetid://656118852",
		jump = "rbxassetid://656117878", fall = "rbxassetid://656115606",
		climb = "rbxassetid://656114359",
		swim = "rbxassetid://656119721", swimidle = "rbxassetid://656121397",
	},
	Pirate = {
		idle = {"rbxassetid://750781874", "rbxassetid://750782770"},
		walk = "rbxassetid://750785693", run = "rbxassetid://750783738",
		jump = "rbxassetid://750782230", fall = "rbxassetid://750780242",
		climb = "rbxassetid://750779899",
		swim = "rbxassetid://750784579", swimidle = "rbxassetid://750785176",
	},
	Robot = {
		idle = {"rbxassetid://616088211", "rbxassetid://616089559"},
		walk = "rbxassetid://616095330", run = "rbxassetid://616091570",
		jump = "rbxassetid://616090535", fall = "rbxassetid://616087089",
		climb = "rbxassetid://616086039",
		swim = "rbxassetid://616092998", swimidle = "rbxassetid://616094091",
	},
	Stylish = {
		idle = {"rbxassetid://616136790", "rbxassetid://616138447"},
		walk = "rbxassetid://616146177", run = "rbxassetid://616140816",
		jump = "rbxassetid://616139451", fall = "rbxassetid://616134815",
		climb = "rbxassetid://616133594",
		swim = "rbxassetid://616143378", swimidle = "rbxassetid://616144772",
	},
	Superhero = {
		idle = {"rbxassetid://616111295", "rbxassetid://616113536"},
		walk = "rbxassetid://616122287", run = "rbxassetid://616117076",
		jump = "rbxassetid://616115533", fall = "rbxassetid://616108001",
		climb = "rbxassetid://616104706",
		swim = "rbxassetid://616119360", swimidle = "rbxassetid://616120861",
	},
	Toy = {
		idle = {"rbxassetid://782841498", "rbxassetid://782845736"},
		walk = "rbxassetid://782843345", run = "rbxassetid://782842708",
		jump = "rbxassetid://782847020", fall = "rbxassetid://782846423",
		climb = "rbxassetid://782843869",
		swim = "rbxassetid://782844582", swimidle = "rbxassetid://782845186",
	},
	Vampire = {
		idle = {"rbxassetid://1083445855", "rbxassetid://1083450166"},
		walk = "rbxassetid://1083473930", run = "rbxassetid://1083462077",
		jump = "rbxassetid://1083455352", fall = "rbxassetid://1083443587",
		climb = "rbxassetid://1083439238",
		swim = "rbxassetid://1083464683", swimidle = "rbxassetid://1083467779",
	},
	Zombie = {
		idle = {"rbxassetid://616158929", "rbxassetid://616160636"},
		walk = "rbxassetid://616168032", run = "rbxassetid://616163682",
		jump = "rbxassetid://616161997", fall = "rbxassetid://616157476",
		climb = "rbxassetid://616156119",
		swim = "rbxassetid://616165109", swimidle = "rbxassetid://616166655",
	},
	Elder = { -- umoran hod / umoran stav (ima i u biraču)
		idle = {"rbxassetid://845397899", "rbxassetid://845400520"},
		walk = "rbxassetid://845403856", run = "rbxassetid://845386501",
		jump = "rbxassetid://845398858", fall = "rbxassetid://845396048",
		climb = "rbxassetid://845392038",
		swim = "rbxassetid://845401742", swimidle = "rbxassetid://845403127",
	},
}

P.GLAVNI_PAKET = "Rthro" -- 5.12.: osnova ispod stalnog hoda (HororStilovi.HOD); Werewolf se nije dopao kao gotov paket
P.UMORNI_PAKET = "Elder"   -- meša se kad je Umor visok
-- Biranje hoda (samo Studio, panel BiracHoda, taster F8): atribut igrača "PaketHoda" menja glavni paket uživo.
P.ATRIBUT_PAKETA = "PaketHoda"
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
P.FAZA_POMAK = {walk = 0.09, run = 0.12, umorWalk = 0} -- 5.12. Werewolf: dodir stopala ~75 ms posle udarca sata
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
-- 6.12. Nikola želi da vidi i grudi: trup se više ne sakriva, a kamera je bliže glavi
-- (sa -1.0 je bila ispred grudi, pa se trup ne bi video ni kad nije sakriven). Klizač u Tuning (F7).
P.PRVO_LICE_POMAK = Vector3.new(0, 0, -1.40) -- kamera malo napred da se ne vidi unutrašnjost vrata
P.PRVO_LICE_SAKRIJ = {} -- delovi tela sakriveni u prvom licu (npr. {UpperTorso = true})

return P
