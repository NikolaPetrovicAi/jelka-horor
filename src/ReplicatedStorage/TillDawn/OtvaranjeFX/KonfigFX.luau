--!strict
--[[
	KONFIG FX  (ModuleScript "KonfigFX" u ReplicatedStorage.TillDawn.OtvaranjeFX)

	Sve brojke predstave otvaranja jele: trajanja, tresenje, broj komada, boje, zvuk, id-jevi tekstura.
	Plan: https://claude.ai/artifact/Bs4ZLKFi92uNRMykDXPw8Z  (odluke Nikole 21. i 22.12.).
	Čist Luau (boje su {r,g,b}), da bi testovi i pregled u pretraživaču čitali iste brojke.
]]

local K = {}

export type Retkost = {
	nivo: number, -- 1..7, koliko boja lestvica prođe
	lestvica: number, -- s od početka lestvice do pucanja
	zvona: number, -- udaraca zvonca dok je nagrada crna, pa se otkrije
	mrak: number, -- samo Secret: sva svetla ugašena, šapat
	sjaj: number, -- samo Secret: crno-beli sjaj pre pucanja
	udar: number, -- 0..1 jačina tresenja kamere
	komada: number, -- koliko 3D komada poleti kad jela pukne
	iskri: number, -- čestice u boji retkosti kad se nagrada otkrije
	blesak: number, -- 0..1 koliko je blesak neproziran
	zraci: number, -- 0..1 koliko se vide zraci iza nagrade
	kugle: number, -- svetla koja kruže oko nagrade
	stub: boolean, -- stub svetla u sceni i iznad placa
	usporeno: number, -- s usporenog trenutka posle pucanja
}

local function R(t: Retkost): Retkost
	return t
end

K.RED = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" })

K.RETKOST = table.freeze({
	Common = R({ nivo = 1, lestvica = 2, zvona = 3, mrak = 0, sjaj = 0, udar = 0.18, komada = 16, iskri = 26, blesak = 0.35, zraci = 0.4, kugle = 0, stub = false, usporeno = 0 }),
	Uncommon = R({ nivo = 2, lestvica = 2.4, zvona = 3, mrak = 0, sjaj = 0, udar = 0.24, komada = 18, iskri = 36, blesak = 0.42, zraci = 0.5, kugle = 0, stub = false, usporeno = 0 }),
	Rare = R({ nivo = 3, lestvica = 3.2, zvona = 4, mrak = 0, sjaj = 0, udar = 0.38, komada = 21, iskri = 46, blesak = 0.6, zraci = 0.6, kugle = 0, stub = false, usporeno = 0 }),
	Epic = R({ nivo = 4, lestvica = 4, zvona = 4, mrak = 0, sjaj = 0, udar = 0.52, komada = 24, iskri = 58, blesak = 0.65, zraci = 0.7, kugle = 6, stub = false, usporeno = 0 }),
	Legendary = R({ nivo = 5, lestvica = 5.1, zvona = 5, mrak = 0, sjaj = 0, udar = 0.72, komada = 28, iskri = 80, blesak = 0.7, zraci = 0.85, kugle = 6, stub = true, usporeno = 0 }),
	Mythic = R({ nivo = 6, lestvica = 6.1, zvona = 6, mrak = 0, sjaj = 0, udar = 0.85, komada = 32, iskri = 90, blesak = 0.5, zraci = 0.9, kugle = 8, stub = true, usporeno = 0.9 }),
	Secret = R({ nivo = 7, lestvica = 7.9, zvona = 6, mrak = 1.4, sjaj = 1.0, udar = 1.0, komada = 36, iskri = 100, blesak = 0.6, zraci = 1, kugle = 8, stub = true, usporeno = 0.5 }),
} :: { [string]: Retkost })

-- Boje lampica na lestvici i svetla ispod nagrade (jače od boja u UI-ju, jer svetle). Common je ledeno tirkizna umesto sive
-- (siva bez sjaja izgleda prljavo). Secret su crne lampice sa belim sjajem.
K.BOJA_LAMPICE = table.freeze({
	Common = { 165, 236, 232 },
	Uncommon = { 90, 235, 100 },
	Rare = { 70, 150, 255 },
	Epic = { 185, 90, 255 },
	Legendary = { 255, 190, 40 },
	Mythic = { 255, 50, 50 },
	Secret = { 14, 14, 18 },
}) :: { [string]: { number } }
K.BOJA_SECRET_SJAJ = { 240, 242, 255 }

------------------------------------------------------------------ tapovi
K.TAPOVA = 3
-- Jela se NIKAD ne otvara sama: čeka 3 tapa koliko god treba (Nikola 23.12.).
K.POSLE_TAPA = 0.4 -- s od 3. tapa do početka lestvice
K.CEKAJ_SERVER = 10 -- s čekanja na nagradu posle 3. tapa, pa se predstava otkaže
K.ULAZ = 0.75 -- s: jela sleti na panj
K.PRELAZ = 0.28 -- s: zatamnjenje pri ulasku i izlasku

-- Naboj 0..1: koliko jela i sve oko nje svetli, u boji sjaja jele (Nikola 27.12.: svaki klik primetno jače, treći baš jako).
-- tap = pre prvog, pa posle 1., 2. i 3. tapa; skok = kratak višak na sam klik; lestvica = početak i rast po boji; ceka = jela u grupi koja čeka red
K.NABOJ = { tap = { 0.08, 0.34, 0.62, 1 }, skok = 0.3, gasi = 5, lestvica = 0.42, poBoji = 0.07, ceka = 0.3 }

------------------------------------------------------------------ lestvica
-- Koliko traje svaka boja PRE nego što se upali sledeća. Isto za sve retkosti (trajanje ne odaje ishod);
-- na pravoj boji lestvica ostane do kraja. Nijedna nije kraća od 1/3 s (najviše 3 promene u sekundi).
K.KORAK = { 0.95, 0.85, 0.78, 0.7, 0.62, 0.55 }
K.TISINA = 0.3 -- s mira pre pucanja
K.BRZO = 0.65 -- brzo: kraće, samo ispod Legendary
K.NAJKRACI_KORAK = 1 / 3
K.TALAS_LAMPICA = 0.28 -- s da nova boja pređe od dna do vrha
-- tresenje jele (stepeni) i kamere (studovi) po boji na kojoj je lestvica, ne po ishodu
K.TRES_JELE = { 1.5, 2.3, 3.4, 4.6, 6.0, 7.6, 9.4 }
K.TRES_KAMERE = { 0.025, 0.05, 0.08, 0.12, 0.17, 0.225, 0.29 }
K.TRES_SKOK = 1.4 -- koliko se tresenje pojača kad se upali nova boja (pa se smiri)
K.TRES_TAP = { 0.24, 0.38, 0.55 } -- udar kamere na 1., 2. i 3. tap (studovi)
K.TRES_TAP_GASI = 6.5 -- veće = kraće
K.TRES_PUCANJE = 1.0 -- studovi × udar retkosti
K.TRES_PUCANJE_GASI = 2.6
-- Trzaj na svaku notu zvonca: jela se naglo nagne levo pa desno, a kamera se cimne za njom.
-- jela = stepeni, kamera = studovi; po boji lestvice. miruje = jačina dok se čekaju tapovi (raste sa svakim tapom).
K.TRZAJ = { jela = { 8, 9.5, 11, 12.5, 14, 15.5, 17 }, kamera = { 0.2, 0.25, 0.3, 0.36, 0.43, 0.5, 0.58 }, miruje = { 0.16, 0.45, 0.7, 0.9 }, skok = 0.2, brzina = 25, gasi = 7.5 }
K.TRES_PO_NIVOU_JELE = 0.12 -- spojena jela se trese jače od početka
K.MANJE_TRESENJA = 0.04 -- množilac kad je TD_ManjeTresenja

------------------------------------------------------------------ nagrada: crna silueta, pa otkrivanje
-- prvo = s od pucanja do prvog zvonca (model izlazi iz panja), razmak = između zvona, tisina = muk pre otkrivanja,
-- mirno = s od otkrivanja do dugmadi; visina = sredina modela iznad panja; blize = koliko kamera priđe na svako zvonce
K.CRNO = { prvo = 0.75, razmak = 0.46, tisina = 0.42, mirno = 0.9, visina = 2.3, velicina = 2.9, blize = 0.14, trzaj = 0.3, okret = 13, ljuska = 1.05 }
-- boja svetlećih delova na modelima nagrada (izvoz/otvaranje_fx/nagrade.json)
K.NAGRADA_SJAJ = table.freeze({
	LostPath = { 120, 255, 150 },
	MinersEar = { 255, 226, 150 },
	NotMe = { 185, 90, 255 },
	DeadAir = { 150, 220, 255 },
	QuickFeet = { 150, 235, 255 },
	JingleCurse = { 200, 80, 255 },
	DeafeningBell = { 255, 150, 40 },
	LightFeet = { 190, 240, 255 },
	GraveWhisper = { 110, 255, 140 },
	LastBreath = { 205, 235, 255 },
	CrowWatch = { 255, 40, 40 },
	OpenEyes = { 255, 60, 50 },
	EchoPulse = { 175, 100, 255 },
	Burrow = { 255, 240, 225 },
	Rush = { 255, 45, 45 },
	Scent = { 255, 140, 40 },
	MurderOfCrows = { 255, 40, 40 },
	ListenClose = { 255, 70, 60 },
	GraspingRoots = { 140, 255, 90 },
	PhantomTwin = { 185, 90, 255 },
	StarfallSense = { 255, 235, 150 },
	EchoCrystalSense = { 200, 110, 255 },
	SawmillSense = { 255, 140, 50 },
	CandlelightSense = { 255, 200, 100 },
}) :: { [string]: { number } }

------------------------------------------------------------------ lampice
K.LAMPICA_OSNOVNO = 16
K.LAMPICA_PO_NIVOU = 5
K.LAMPICA_NAJVISE = 34

------------------------------------------------------------------ kamera i scena (studovi)
K.SCENA = { 0, 1200, 7000 } -- daleko od mape, postoji samo kod ovog igrača
K.PANJ_VISINA = 2.11
K.KAMERA = { fov = 46, daljina = 9.7, visina = 1.0, spusti = 0.3, blize = 1.2, sredina = 1.75 } -- blize: koliko priđe tokom lestvice; spusti: jela stoji malo iznad sredine, jer su dole dugmad
K.JELA_OKRET = -38 -- stepeni: lice, kristali i testera na modelima gledaju 38° u stranu, ovim se okrenu kameri
-- više jela odjednom: razmak na panjevima, širina panja, s do sledeće jele, brzina kamere, najdalja kamera
K.GRUPA = { razmak = 4.6, razmakUzak = 3.2, panj = 0.66, prelaz = 0.8, kamera = 5, najdalje = 20 }
K.VELICINA_PO_NIVOU = 0.08 -- jela na panju (u šumi je +15 %, ovde manje da stane u kadar)

-- jela na placu raste sa svakom zvezdicom: 4 zvezdice = duplo viša od prve (bina i otvaranje rastu manje, tamo je tesno)
K.RAST_NA_PLACU = 1 / 3

export type Ukus = { lampica: { number }, svetlo: { number }, ambijent: { number }, magla: { number }, ton: number }
-- Ukus predstave po jeli (biomu); ton = polutonovi melodije
K.UKUS = table.freeze({
	Sever = { lampica = { 150, 205, 235 }, svetlo = { 130, 175, 230 }, ambijent = { 44, 56, 78 }, magla = { 18, 28, 44 }, ton = 0 },
	Istok = { lampica = { 255, 196, 110 }, svetlo = { 255, 186, 110 }, ambijent = { 58, 62, 82 }, magla = { 30, 36, 54 }, ton = -3 },
	Jug = { lampica = { 205, 240, 120 }, svetlo = { 185, 225, 125 }, ambijent = { 54, 64, 66 }, magla = { 24, 36, 38 }, ton = 3 },
	Zapad = { lampica = { 215, 170, 255 }, svetlo = { 185, 145, 240 }, ambijent = { 58, 52, 80 }, magla = { 32, 24, 50 }, ton = -7 },
} :: { [string]: Ukus })
-- Sjaj jele: jedna jaka boja po biomu, da se jele razlikuju i izdaleka (ista je na karti glasanja; prozori: KonfigOtvaranja.BOJA_JELE)
K.BOJA_BIOMA = table.freeze({ Sever = { 60, 200, 255 }, Istok = { 255, 140, 30 }, Jug = { 130, 230, 60 }, Zapad = { 190, 95, 255 } }) :: { [string]: { number } }
-- Materijal Neon posvetli boju (narandžasta ispadne žuta), zato je za njega tamnija i zasićenija
K.BOJA_NEONA = table.freeze({ Sever = { 45, 165, 255 }, Istok = { 250, 100, 10 }, Jug = { 80, 205, 30 }, Zapad = { 145, 60, 245 } }) :: { [string]: { number } }
-- jele v2 po biomu: boja iglica (grančice i komadi kad pukne)
K.BOJA_IGLICA = table.freeze({ Sever = { 44, 44, 58 }, Istok = { 104, 52, 128 }, Jug = { 158, 78, 34 }, Zapad = { 214, 204, 184 } }) :: { [string]: { number } }
-- blago svetlo od gore, iza igrača: boja jele, posvetljena da se tamne iglice vide
K.BOJA_SVETLA = table.freeze({ Sever = { 140, 156, 232 }, Istok = { 190, 120, 245 }, Jug = { 255, 158, 92 }, Zapad = { 246, 234, 208 } }) :: { [string]: { number } }

------------------------------------------------------------------ komadi kad jela pukne
-- "Kristal" su komadi sjaja: svetle u boji retkosti
K.KOMADI = {
	svuda = { "Grana_1", "Grana_2", "Grana_3", "Sneg_1", "Sneg_2", "Zemlja_1", "Grana_1", "Grana_2", "Sneg_3", "Kristal", "Iver_1", "Zemlja_2", "Kristal", "Iver_2" },
	Sever = { "Sisarka", "Sneg_1" },
	Istok = { "Kristal", "Zemlja_1" },
	Jug = { "Iver_1", "Iver_2" },
	Zapad = { "Kost", "Sisarka" },
} :: { [string]: { string } }
K.GRAVITACIJA = 17
K.OTPOR = 0.9

------------------------------------------------------------------ zvuk
-- Muzička kutija svira iskrivljen početak "Jingle Bells" (1857, javno dobro): polutonovi od C i trajanje u dobima.
K.MELODIJA = {
	{ 4, 1 }, { 4, 1 }, { 4, 2 }, { 4, 1 }, { 4, 1 }, { 4, 2 }, { 4, 1 }, { 7, 1 }, { 0, 1.5 }, { 2, 0.5 }, { 4, 3 },
	{ 5, 1 }, { 5, 1 }, { 5, 1.5 }, { 5, 0.5 }, { 5, 1 }, { 4, 1 }, { 4, 1 }, { 4, 1 }, { 2, 1 }, { 2, 1 }, { 4, 1 }, { 2, 2 }, { 7, 2 },
}
K.ISKRIVLJENO = { 0, -0.18, 0.1, 0, -0.35, 0.05, 0.22, 0, -0.12, 0.3, -0.45 } -- polutonovi, redom po notama
K.DOBA_TAPOVI = 0.42 -- s po dobi dok se tapka
K.DOBA_LESTVICA = { 0.3, 0.27, 0.24, 0.21, 0.185, 0.16, 0.16 }
K.ZVUK_ID = "rbxassetid://88471637161918" -- rbxassetid atlasa (izvoz/otvaranje_fx/zvuk/otvaranje_atlas.ogg); prazno = bez zvuka
K.ZVUK_GLASNOCA = 0.6
K.REGIJE = table.freeze({
	Nota = { 0.050, 2.450 },
	Tap1 = { 2.570, 3.120 },
	Tap2 = { 3.240, 3.790 },
	Tap3 = { 3.910, 4.460 },
	Zvoncici = { 4.580, 6.180 },
	Pucanje = { 6.300, 8.100 },
	Zamah = { 8.220, 8.770 },
	Fanfara = { 8.890, 14.690 },
	FanfaraMitska = { 14.810, 20.610 },
	DubokoZvono = { 20.730, 27.230 },
	Sapat = { 27.350, 29.950 },
	DubokUdar = { 30.070, 31.370 },
}) :: { [string]: { number } }

------------------------------------------------------------------ teksture (izvoz/otvaranje_fx/teksture)
-- Prazno = privremena Roblox tekstura ili običan okvir, da sve radi i pre uvoza.
K.TEKSTURE = {
	Cest_Grancica = "rbxassetid://134579434939243",
	Cest_Pahulja = "rbxassetid://112283263159268",
	Cest_Dim = "rbxassetid://113566901119410",
	Cest_Sjaj = "rbxassetid://71843009079798",
	Zrak_Stub = "rbxassetid://95968023436654",
	Zraci = "rbxassetid://88565355894042",
} :: { [string]: string }

------------------------------------------------------------------ stub iznad placa
K.STUB = { visina = 260, sirina = 15, trajanje = 8, nebo = 5 }

return table.freeze(K)
