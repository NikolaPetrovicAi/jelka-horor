--[[
	PODEŠAVANJA KRETANJA I KAMERE  (ModuleScript "Podesavanja" u ReplicatedStorage.Kretanje)

	Jedno mesto za sve brojeve. Klijent skripte čitaju ovu tabelu SVAKI KADAR, pa privremeni
	klizači (MeniPodesavanja, panel "Tuning" samo u Studiju / za vlasnika) menjaju ponašanje uživo.
	Kad Nikola kaže "to je to", dugme "Print values" ispiše tabelu u Output, a mi je prepišemo ovde.

	Jedinice: studovi, sekunde, stepeni (gde piše _deg).
]]

local P = {}

------------------------------------------------------------------ brzina i umor
P.BrzinaHod = 12
P.BrzinaTrk = 20
P.Ubrzanje = 40 -- studova/s na sekundu: koliko brzo WalkSpeed stiže do cilja (meko kretanje/zaustavljanje)

P.IzdrzljivostMax = 100
P.TrosenjeTrk = 12 -- po sekundi trčanja (100 -> 0 za ~8 s) — "srednje"
P.TrosenjeSkok = 6 -- po skoku
P.OporavakHod = 14 -- po sekundi kad hodaš
P.OporavakStoji = 22 -- po sekundi kad stojiš
P.OporavakPauza = 1.0 -- s posle trčanja pre nego što počne oporavak
P.IscrpljenDo = 30 -- kad padne na 0, trčanje je zaključano dok se ne vrati na ovoliko
P.IscrpljenBrzina = 0.92 -- hod je malo sporiji dok si iscrpljen
-- Nikola 4.12.: umaranje je ISTO svuda.
-- Nikola 5.12.: brzina je ISTA svuda (staza, šuma, smetovi) — sneg više ne usporava.

------------------------------------------------------------------ podloga (samo za atribut Podloga: otisci, kamera)
P.RadijusBaze = 320 -- od centra (0,0): utaban sneg baze = "Path"

------------------------------------------------------------------ sat koraka
P.KorakHod = 5.6 -- dužina jednog koraka pri 12 (≈2,1 koraka/s)
P.KorakTrk = 7.2 -- pri 20 (≈2,8 koraka/s)

------------------------------------------------------------------ kamera (srednje = Jacina 1)
P.Jacina = 1.0 -- glavni množilac ljuljanja (0 = ništa, 1 = srednje, 2 = jako)
P.ViewBobbingPodrazumevano = 0.70 -- igračev klizač View Bobbing (0..1)
P.TreceLice = 0.20 -- u trećem licu ljuljanje je ovoliko jako

P.DoleHod = 0.14 -- udarac stopala: kamera propadne (studova)
P.DoleTrk = 0.28
P.DoleSmet = 1.30 -- u smetu udarac je teži
P.DoleOpruga = 13 -- ω opruge udarca (veće = kraći, oštriji udarac)
P.TalasGore = 0.35 -- deo sinusnog talasa uz udarac (mekši ritam)
-- 6.12. granice: ma koliko se klizači pojačaju, kamera ne propada u telo
P.DoleGranica = 0.40 -- najveći pomeraj gore-dole od koraka (studova), meko zaustavljanje
P.KameraNajnize = 0.60 -- ukupno (korak + doskok + disanje) kamera nikad niže od ovoga
P.Centriranje = 1.5 -- koliko brzo se ljuljanje vraća oko nule (inače trčanje spusti kameru u proseku)

P.BocnoHod = 0.07 -- prebacivanje sa noge na nogu (studova), jedan talas na dva koraka
P.BocnoTrk = 0.12

P.RollMax_deg = 1.5 -- naginjanje u skretanju/bočnom hodu, hod
P.RollMaxTrk_deg = 2.5
P.RollSkretanje = 0.012 -- stepeni roll-a po stepenu/s skretanja
P.RollBocno_deg = 1.0 -- kad ideš bočno (A/D)
P.RollKorak_deg = 0.25 -- sitan roll uz korak

P.DoskokMin = 0.30 -- trzaj posle pada (studova)
P.DoskokMax = 0.80
P.DoskokOpruga = 9
P.DoskokPrigusenje = 0.55 -- < 1 = malo se odbije

P.Disanje = 0.02 -- mirovanje
P.DisanjeUmor = 0.06 -- posle trčanja
P.DisanjeBrzina = 0.25 -- Hz mirno
P.DisanjeBrzinaUmor = 0.6

P.FovTrk = 6 -- + stepeni pri trčanju (Camera Effects)
P.FovBrzina = 5

P.Glatkost = 8 -- koliko brzo jačina ljuljanja prati brzinu (kretanje/stajanje)

return P
