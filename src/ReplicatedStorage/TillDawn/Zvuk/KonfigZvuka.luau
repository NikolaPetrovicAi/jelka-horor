--!strict
--[[
	KONFIG ZVUKA  (ModuleScript "KonfigZvuka" u ReplicatedStorage.TillDawn.Zvuk)

	Sve brojke i id-jevi zvučne slike igre (šuma, muzika runde, svitanje, plac, trg, udarci, dugmad, klik Listenera).
	Zvuke pravi alati/zvuk_igre.py (sintetički, bez tuđih snimaka; melodija Silent Night, 1818) -> izvoz/zvuk_igre.
	Nikola izabrao 23.12.: runda B (slomljena kutija), plac A (muzička kutija), Listener klikće.
]]

local K = {}

------------------------------------------------------------------ id-jevi ("rbxassetid://..."); prazno = taj zvuk ćuti
K.ID = table.freeze({
	Suma_Sever = "rbxassetid://136561717020254",
	Suma_Istok = "rbxassetid://138698726411542",
	Suma_Jug = "rbxassetid://115094784233482",
	Suma_Zapad = "rbxassetid://84486256328904",
	Runda1 = "rbxassetid://92105253836326", -- uvek u rundi: dubok ton + slomljena kutija
	Runda2 = "rbxassetid://129253873669100", -- bliže: srce
	Runda3 = "rbxassetid://90225422987594", -- tik iza: žice
	Plac = "rbxassetid://124745332380239",
	Trg = "rbxassetid://113227994732751",
	Svitanje = "rbxassetid://79890983585692", -- 34 s; treće zvono je tačno na 30. sekundi
	Klik = "rbxassetid://87604556064807", -- mono, 3 niza po 3 s
	Udarci = "rbxassetid://135475283785712", -- atlas, vidi REGIJE
}) :: { [string]: string }

------------------------------------------------------------------ glasnoća kad svira punom snagom
K.GLASNOCA = table.freeze({
	Suma_Sever = 0.5,
	Suma_Istok = 0.6,
	Suma_Jug = 0.5,
	Suma_Zapad = 0.5,
	Runda1 = 0.9,
	Runda2 = 0.9,
	Runda3 = 0.9,
	Plac = 0.45,
	Trg = 0.5,
	Svitanje = 0.8,
	Klik = 1,
	Udarci = 0.8,
}) :: { [string]: number }

-- Muzika ide na klizač Music, sve ostalo (i zvuci drugih tema) na klizač Sounds.
K.MUZIKA = table.freeze({ Runda1 = true, Runda2 = true, Runda3 = true, Plac = true, Svitanje = true }) :: { [string]: boolean }

------------------------------------------------------------------ napetost po daljini Listenera (studovi)
K.SRCE_OD = 120 -- srce se tek čuje
K.SRCE_DO = 40 -- srce najjače
K.ZICE_OD = 50
K.ZICE_DO = 20
K.SUMA_UTIHNE = 0.55 -- koliko šuma utihne kad je tik uz tebe
K.CUVAR_SUMA = 0.5 -- Listener čuje samo tih vetar (lovi po zvuku), bez muzike straha
K.CUVAR_SVITANJE = 0.6
K.PAO_STRAH = 0.4 -- oborenog više ne juri

------------------------------------------------------------------ prelazi (s do ~63% razlike)
K.PRELAZ_GORE = 0.7
K.PRELAZ_DOLE = 1.4

------------------------------------------------------------------ trg: krug oko centra bez pesme, samo vatra
K.TRG_R = 45
K.PLAC_R = 75

------------------------------------------------------------------ otvaranje jele: muzika placa se stiša
K.OTVARANJE_STISAJ = 0.12
K.OTVARANJE_DRZI = 2.5 -- s posle poslednjeg zvuka predstave

------------------------------------------------------------------ Listener klikće: tragač čuje sa koje strane dolazi
K.KLIK_REGIJE = table.freeze({ { 0, 3 }, { 3, 6 }, { 6, 9 } }) :: { { number } }
K.KLIK_RAZMAK = NumberRange.new(8, 14) -- s između nizova
K.KLIK_DOMET = NumberRange.new(12, 130) -- puna jačina do, ne čuje se preko

------------------------------------------------------------------ atlas kratkih zvukova (izvoz/zvuk_igre/regije.txt)
K.REGIJE = table.freeze({
	pocetak = { 0.050, 6.550 },
	uhvacen = { 6.670, 11.170 },
	pobeda = { 11.290, 16.290 },
	poraz = { 16.410, 22.410 },
	klik = { 22.530, 22.780 },
	otvori = { 22.900, 23.900 },
	zatvori = { 24.020, 25.020 },
	glas = { 25.140, 26.540 },
	greska = { 26.660, 27.160 },
	otkucaj = { 27.280, 27.780 },
	nagrada = { 27.900, 29.900 },
	spojeno = { 30.020, 32.220 },
}) :: { [string]: { number } }
-- Kad dugme i ono što dugme uradi zazvone u istom kadru, čuje se samo jači po redu.
K.PREDNOST = table.freeze({ klik = 1, zatvori = 2, otvori = 3, otkucaj = 4, glas = 5, greska = 6, nagrada = 7, spojeno = 8 }) :: { [string]: number }
K.OTKUCAJA = 5 -- poslednjih N sekundi glasanja

return table.freeze(K)
