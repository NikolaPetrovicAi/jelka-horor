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
	trajanje: number, -- s od 3. tapa do mirne karte
	otkrivanje: number, -- s od pucanja do mirne karte (deo trajanja)
	mrak: number, -- samo Secret: sva svetla ugašena, šapat
	sjaj: number, -- samo Secret: crno-beli sjaj pre pucanja
	udar: number, -- 0..1 jačina tresenja kamere kad pukne
	komada: number, -- koliko 3D komada poleti
	iskri: number, -- čestice u boji retkosti
	blesak: number, -- 0..1 koliko je blesak neproziran
	zraci: number, -- 0..1 koliko se vide zraci iza karte
	kugle: number, -- svetla koja kruže oko karte
	stub: boolean, -- stub svetla u sceni i iznad placa
	usporeno: number, -- s usporenog trenutka posle pucanja
	spinova: number, -- koliko puta se karta okrene
}

local function R(t: Retkost): Retkost
	return t
end

K.RED = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" })

K.RETKOST = table.freeze({
	Common = R({ nivo = 1, trajanje = 3, otkrivanje = 1.0, mrak = 0, sjaj = 0, udar = 0.18, komada = 16, iskri = 0, blesak = 0.35, zraci = 0, kugle = 0, stub = false, usporeno = 0, spinova = 1 }),
	Uncommon = R({ nivo = 2, trajanje = 3.5, otkrivanje = 1.1, mrak = 0, sjaj = 0, udar = 0.24, komada = 18, iskri = 24, blesak = 0.42, zraci = 0, kugle = 0, stub = false, usporeno = 0, spinova = 1 }),
	Rare = R({ nivo = 3, trajanje = 4.5, otkrivanje = 1.3, mrak = 0, sjaj = 0, udar = 0.38, komada = 21, iskri = 36, blesak = 0.6, zraci = 0.35, kugle = 0, stub = false, usporeno = 0, spinova = 1 }),
	Epic = R({ nivo = 4, trajanje = 5.5, otkrivanje = 1.5, mrak = 0, sjaj = 0, udar = 0.52, komada = 24, iskri = 48, blesak = 0.65, zraci = 0.5, kugle = 6, stub = false, usporeno = 0, spinova = 2 }),
	Legendary = R({ nivo = 5, trajanje = 7, otkrivanje = 1.9, mrak = 0, sjaj = 0, udar = 0.72, komada = 28, iskri = 70, blesak = 0.7, zraci = 0.75, kugle = 6, stub = true, usporeno = 0, spinova = 2 }),
	Mythic = R({ nivo = 6, trajanje = 8.5, otkrivanje = 2.4, mrak = 0, sjaj = 0, udar = 0.85, komada = 32, iskri = 80, blesak = 0.5, zraci = 0.85, kugle = 8, stub = true, usporeno = 0.9, spinova = 2 }),
	Secret = R({ nivo = 7, trajanje = 10, otkrivanje = 2.1, mrak = 1.4, sjaj = 1.0, udar = 1.0, komada = 36, iskri = 90, blesak = 0.6, zraci = 1, kugle = 8, stub = true, usporeno = 0.5, spinova = 3 }),
} :: { [string]: Retkost })

-- Boje lampica na lestvici (jače od boja na karti, jer svetle). Secret su crne lampice sa belim sjajem.
K.BOJA_LAMPICE = table.freeze({
	Common = { 205, 208, 216 },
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
K.AUTO_POSLE = 2 -- s bez tapa, pa se jela otvara sama
K.AUTO_RAZMAK = 0.45 -- s između tapova kad ide sama
K.BRZO_RAZMAK = 0.26 -- isto to za Open all
K.POSLE_TAPA = 0.4 -- s od 3. tapa do početka lestvice
K.CEKAJ_SERVER = 10 -- s čekanja na nagradu, pa se predstava otkaže
K.ULAZ = 0.75 -- s: jela sleti na panj
K.PRELAZ = 0.28 -- s: zatamnjenje pri ulasku i izlasku

------------------------------------------------------------------ lestvica
-- Koliko traje svaka boja PRE nego što se upali sledeća. Isto za sve retkosti (trajanje ne odaje ishod);
-- na pravoj boji lestvica ostane do kraja. Nijedna nije kraća od 1/3 s (najviše 3 promene u sekundi).
K.KORAK = { 0.95, 0.85, 0.78, 0.7, 0.62, 0.55 }
K.TISINA = 0.3 -- s mira pre pucanja
K.BRZO = 0.65 -- Open all: kraće, samo ispod Legendary
K.NAJKRACI_KORAK = 1 / 3
K.TALAS_LAMPICA = 0.28 -- s da nova boja pređe od dna do vrha
-- tresenje jele (stepeni) i kamere (studovi) po boji na kojoj je lestvica, ne po ishodu
K.TRES_JELE = { 1.2, 1.9, 2.8, 3.8, 5.0, 6.4, 8.0 }
K.TRES_KAMERE = { 0.02, 0.04, 0.065, 0.1, 0.145, 0.195, 0.25 }
K.TRES_SKOK = 1.4 -- koliko se tresenje pojača kad se upali nova boja (pa se smiri)
K.TRES_TAP = { 0.16, 0.27, 0.4 } -- udar kamere na 1., 2. i 3. tap (studovi)
K.TRES_TAP_GASI = 6.5 -- veće = kraće
K.TRES_PUCANJE = 0.85 -- studovi × udar retkosti
K.TRES_PUCANJE_GASI = 2.6
K.TRES_PO_NIVOU_JELE = 0.12 -- spojena jela se trese jače od početka
K.MANJE_TRESENJA = 0.04 -- množilac kad je TD_ManjeTresenja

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

export type Ukus = { lampica: { number }, svetlo: { number }, ambijent: { number }, magla: { number }, ton: number, vrh: string, ime: string }
-- Ukus po vrsti jele (interna imena vrsta iz KonfigProfila)
K.UKUS = table.freeze({
	Tragac = { lampica = { 255, 196, 110 }, svetlo = { 255, 186, 110 }, ambijent = { 58, 62, 82 }, magla = { 30, 36, 54 }, ton = 0, vrh = "Seeker", ime = "Seeker Fir" },
	Cuvar = { lampica = { 150, 205, 235 }, svetlo = { 130, 175, 230 }, ambijent = { 44, 56, 78 }, magla = { 18, 28, 44 }, ton = -7, vrh = "Listener", ime = "Listener Fir" },
	Skin = { lampica = { 255, 208, 70 }, svetlo = { 255, 205, 130 }, ambijent = { 62, 60, 78 }, magla = { 34, 32, 52 }, ton = 3, vrh = "Wardrobe", ime = "Wardrobe Fir" },
} :: { [string]: Ukus })
K.BOJA_VRSTE = table.freeze({ Tragac = { 255, 190, 30 }, Cuvar = { 255, 28, 40 }, Skin = { 20, 225, 255 } }) :: { [string]: { number } }
-- jele v2 po biomu: boja iglica (grančice i komadi kad pukne) i tačka na kojoj stoji vrh (jele_runda.json)
K.BOJA_IGLICA = table.freeze({ Sever = { 44, 44, 58 }, Istok = { 104, 52, 128 }, Jug = { 158, 78, 34 }, Zapad = { 214, 204, 184 } }) :: { [string]: { number } }
K.VRH_TACKA = table.freeze({ Sever = { 0.05, 2.94, 0.005 }, Istok = { 0.06, 2.94, 0.034 }, Jug = { 0.01, 2.94, 0.066 }, Zapad = { -0.041, 2.94, 0.039 } }) :: { [string]: { number } }

------------------------------------------------------------------ komadi kad jela pukne
-- "Kristal" su komadi sjaja: svetle u boji retkosti
K.KOMADI = {
	svuda = { "Grana_1", "Grana_2", "Grana_3", "Sneg_1", "Sneg_2", "Zemlja_1", "Grana_1", "Grana_2", "Sneg_3", "Kristal", "Iver_1", "Zemlja_2", "Kristal", "Iver_2" },
	Sever = { "Sisarka", "Sneg_1" },
	Istok = { "Kristal", "Zemlja_1" },
	Jug = { "Iver_1", "Iver_2" },
	Zapad = { "Kost", "Sisarka" },
	Tragac = { "Kristal" },
	Cuvar = { "Kost" },
	Skin = { "Kristal" },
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
	Karta_Podloga = "rbxassetid://75496654272451",
	Karta_Ivica = "rbxassetid://72434166518888",
	Karta_Ledja = "rbxassetid://124253910780909",
} :: { [string]: string }

------------------------------------------------------------------ stub iznad placa
K.STUB = { visina = 260, sirina = 15, trajanje = 8, nebo = 5 }

return table.freeze(K)
