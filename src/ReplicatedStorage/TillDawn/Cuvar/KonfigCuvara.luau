--!strict
--[[
	KONFIG ČUVARA  (ModuleScript "KonfigCuvara" u ReplicatedStorage.TillDawn.Cuvar, nit L)

	Sve brojke za The Listener-a kao igrača. Samo brojke i stringovi (testovi ga učitavaju van Roblox-a).
	Model: ServerStorage.TillDawn.Cuvar.TheListener (uvezen iz izvoz/listener, vidi izvoz/listener/PROCITAJ.md).
]]

local K = {}

K.IME = "The Listener" -- ime u igri (engleski)
K.MODEL = "TheListener" -- ServerStorage.TillDawn.Cuvar.<MODEL>

------------------------------------------------------------------ kretanje
-- Množilac brzine (Humanoid atribut BrzinaMnozilac, čita ga KretanjeIgraca: hod 12, trk 20).
-- Čuvar je slep, pa je malo brži od tragača da bi mogao da stigne onog koga čuje.
K.BRZINA_MNOZILAC = 1.08
-- Model je ~11,8 studova, lik igrača ~5. U TREĆEM licu kamera ide malo više (visok je), ali ne kroz plafon.
K.KAMERA_VISE = 2.5
-- FBX iz Blendera ranije je dolazio okrenut 180° oko Y. Ako Listener u igri hoda unazad, promeni na 180.
K.OKRET_MODELA_STEPENI = 0

------------------------------------------------------------------ zgrabi
K.ZGRABI_DOMET = 7.5 -- studova (horizontalno, od korena čuvara do korena tragača); dugačke ruke
K.ZGRABI_VISINA = 8 -- najveća razlika u visini
K.ZGRABI_UGAO = 75 -- stepeni levo/desno od pravca gledanja
K.ZGRABI_TOLERANCIJA = 2 -- dodatnih studova na serveru (kašnjenje mreže)
K.ZGRABI_TRAJANJE = 1.2 -- s, čuvar stoji dok traje animacija uspešnog hvatanja
K.PROMASAJ_STOJI = 2 -- s, promašaj = stoji 2 s (Nikola 19.12.)
K.ZGRABI_PAUZA = 0.4 -- s, najmanji razmak između dva zahteva (posle stajanja)

------------------------------------------------------------------ pogled čuvara (klijent)
-- Čuvar vidi pravi 3D svet, ali crn; ljude, fenjere, otiske i jele ne vidi (CuvarSkriva).
K.POGLED = {
	SAT = 20.5, -- mesec nisko, bočno svetlo: vide se brda i udubljenja
	SVETLO = 3, -- Lighting.Brightness
	SVETLO_BOJA = { 120, 130, 150 },
	AMBIJENT = { 130, 140, 160 }, -- tlo se vidi i gde nema direktnog svetla
	EKSPOZICIJA = 0.5,
	KONTRAST = 0.05, -- veće od ovoga pretvara tamno tlo u čisto crno
	OSVETLJENOST = 0,
	MAGLA_GUSTINA = 0.36, -- crna magla guta tlo brže nego noćna siva, pa je ređa od noćne (0.7)
	NIJANSA = { 200, 214, 235 }, -- hladna siva preko crno-bele slike
}
-- Obrisi po pravom obliku modela (Highlight; Roblox crta najviše 255 odjednom).
-- Troše se samo na ono što je u vidnom polju; ostatak do 255 je rezerva za druge teme.
K.OBRIS_NAJVISE = 215 -- računar
K.OBRIS_NAJVISE_TELEFON = 70
K.OBRIS_RADIJUS = 300 -- studova
K.OBRIS_RADIJUS_TELEFON = 130
K.OBRIS_SITNO = 60 -- žbunje, panjevi i sitno kamenje samo do ove daljine (mesta su za drveće)
K.OBRIS_BLIZU_UVEK = 20 -- bliže od ovoga ima obris i van vidnog polja
K.OBRIS_VIDNO_VISAK = 14 -- stepeni šire od ekrana (da obris ne iskače pri okretu)
K.OBRIS_OKRET = 6 -- stepeni okreta kamere posle kojih se obrisi odmah biraju ponovo
K.OBRIS_OSVEZI_SEKUNDI = 0.25 -- koliko često se biraju obrisi i sakrivaju novi likovi
K.OBRIS_PROVIDNOST_BLIZU = 0.15
K.OBRIS_PROVIDNOST_DALEKO = 0.55
K.OBRIS_BOJA = { 170, 190, 215 } -- hladna bledoplava
-- Tlo: tanka nepravilna mreža linija koja leži na snegu (CuvarTlo).
K.TLO_RADIJUS = 75 -- studova
K.TLO_RADIJUS_TELEFON = 42
K.TLO_KORAK = 7 -- studova između linija
K.TLO_DEBLJINA = 0.07
K.TLO_IZNAD = 0.15 -- iznad snega
K.TLO_PROVIDNOST = 0.6 -- tik oko čuvara; ka ivici kruga ide u 1
K.TLO_BOJA = { 130, 150, 175 }

K.TALAS_TRAJANJE = 0.9 -- s, talas brzo nestane
K.TALAS_RAST = 0.35 -- s do punog poluprečnika
K.TALAS_MIN = 2.5 -- studova poluprečnik za najtiši zvuk
K.TALAS_MAX = 14 -- za najglasniji
K.TALAS_SEGMENATA = 18
K.TALAS_NAJVISE = 10 -- istovremeno
K.TALAS_BOJA = { 225, 235, 255 }

-- Prvo lice (CuvarKamera). Uživo se menja dugmetom "Listener camera" / tasterom V dok si čuvar (Studio i vlasnik).
K.KAMERA = {
	VISINA = 0.3, -- studova iznad kosti glave
	NAPRED = 0.9, -- studova ispred glave (manje = vidi svoje lice iznutra)
	FOV = 6, -- stepeni šireg ugla stalno
	-- okret glave: lagan nagib koji se sam ispravi
	PRAG = 25, -- stepeni/s: mirnije od ovoga ne naginje
	PUN = 380, -- stepeni/s: od ovoga pun nagib
	UGLADI = 0.09, -- s
	OPRUGA = 8, -- veće = brže se nagne i ispravi
	PRIGUSENJE = 0.8, -- manje od 1 = malo prebaci pri ispravljanju
	NAGIB = 5, -- stepeni
	FOV_OKRET = 3, -- stepeni
	-- dug vrat: oči pri okretu idu u luku i kasne
	VRAT = 0.8, -- 0 = kruto
	VRAT_KASNI = 0.14, -- s
	GLAVA_LJULJA = 0.6, -- koliko ljuljanja glave iz animacije ide u kameru
	KORAK = 0.28, -- studova, propadanje pri udarcu stopala
	KORAK_NAGIB = 0.8, -- stepeni levo-desno uz korak
	DAH = 0.07, -- studova
	DAH_NAGIB = 0.5, -- stepeni
	DAH_BRZINA = 0.22, -- udaha u sekundi
	TRZAJ = 2.2, -- stepeni, glava se trzne uvom ka zvuku koji čuje
	MANJE_TRESENJA = 0.25, -- množilac kad igrač uključi manje tresenja
}
-- U prvom licu vidi svoje telo i plašt; ostali delovi modela (glava, rogovi, šlem...) su sakriveni.
K.PRVO_LICE_VIDI = { Listener_Telo = true, Listener_Plast = true }
-- Treće lice: model čuvara (skin) u boji preko sive slike (CuvarBoja).
K.SKIN_BOJA = {
	AMBIJENT = { 125, 128, 140 },
	SVETLO = { 215, 215, 225 },
	SMER = { -0.5, -0.8, -0.4 }, -- pravac svetla u svetu
	PRELAZ = 0.2, -- s, bledenje kad ga nešto zakloni
	TACKE = { -3, 0, 3 }, -- visine (od sredine modela) na kojima se proverava da li je zaklonjen
}

------------------------------------------------------------------ pomoć bez powerupa (PomocCuvara, Nikola 25.12.)
K.SLUSA_POSLE = 2 -- s mirnog stajanja do pojačanog sluha
K.SLUSA_MNOZILAC = 2.5 -- trk ~300 studova, hod ~120, čučanj ~14
K.SLUSA_BRZINA = 1.5 -- studova/s: sporije od ovoga = stoji
-- Trag ("You sense someone out there."): stiže čim se juriš otključa, nikad dok ne može da juri (Nikola 2.1.).
-- Ako ga ne iskoristi, stiže opet na svakih TRAG_PAUZA; protiv manje tragača ređe, protiv više češće (Nikola 28.12.).
K.TRAG_PAUZA = 20 -- s između dva znaka kad je u rundi jedan tragač
K.TRAG_PO_TRAGACU = 1.5 -- s manje za svakog sledećeg
K.TRAG_NAJMANJE = 8
-- Malo tragača na početku runde (Nikola 1.1.: čuvar je protiv 2 skoro uvek pobeđivao): mnogo ređi znak, i dok se
-- najbliži tragač šunja, vreme do sledećeg znaka teče sporije, pa može da pobegne i nastavi. Od 4 važi formula gore.
K.TRAG_MALO = { 40, 35, 28 } :: { number } -- s, za 1, 2 i 3 tragača
K.TRAG_SUNJANJE = 0.5 -- 1 = šunjanje ne pomaže, 0 = vreme stoji
K.TRAG_TISINA = 3 -- s: ako je upravo nešto čuo, znak sačeka da se ne preklope...
K.TRAG_KASNI = 6 -- ...ali najviše ovoliko
K.TRAG_MIN = 20 -- studova od tragača (nikad tačno na njemu)
K.TRAG_MAX = 40
-- Znak (pucanje jele, trag): krug na ekranu koji se vidi i izdaleka; ako je iza leđa, stoji uz ivicu ekrana.
K.ZNAK_TRAJANJE = { Pucanje = 2, Trag = 3 } :: { [string]: number }
K.ZNAK_POLUPRECNIK = { Pucanje = 14, Trag = 40 } :: { [string]: number } -- studova; Trag = koliko je nesiguran
K.ZNAK_PIKSELA = 26 -- najmanji poluprečnik na ekranu
K.ZNAK_IVICA = 70 -- piksela od ivice ekrana
K.TALAS_PIKSELA = 8 -- običan talas izdaleka nije manji od ovoga

------------------------------------------------------------------ juriš preko mape (Jurnjava, Nikola 27.12.)
-- Čuvar otvori mapu, izabere mesto i brzo projuri dotle iz prvog lica, kroz drveće. Nevidljiv je i ne hvata dok juri.
K.JURI = {
	BRZINA = 230, -- studova/s
	NAJKRACE = 1.4, -- s
	NAJDUZE = 6, -- s, i preko cele mape
	PRIPREMA = 0.35, -- s od izbora do polaska
	HVATA_POSLE = 1, -- s po dolasku dok ne sme da hvata
	HLADJENJE = 35, -- s posle dolaska, kad je u rundi jedan tragač
	HLADJENJE_PO_TRAGACU = 2.5, -- s manje za svakog sledećeg: protiv više igrača juri češće
	HLADJENJE_NAJMANJE = 15,
	HLADJENJE_MALO = { 60, 55, 50 }, -- s kad je na početku runde bio 1, 2 ili 3 tragača (Nikola 1.1., ojačano 2.1.)
	POSLEDNJI = 35, -- s pre kraja runde: juriš koji bi bio spreman kasnije od ovoga, spreman je već tad (Nikola 2.1.)
	PRVI = 10, -- s od početka noći do prvog juriša
	PRVI_MALO = 25, -- isto, za rundu sa 1-3 tragača
	NAJBLIZE = 40, -- studova: bliže od ovoga nema smisla
	KORAK = 16, -- studova između tačaka putanje (visina tla)
	IZNAD = 7, -- studova: oči iznad tla
	MESTO_KRUG = 40, -- studova oko izabranog mesta gde traži slobodno tlo
	CUJE_SE = 150, -- studova: tragači čuju kad stigne
	FOV = 26, -- stepeni šire u punoj brzini
	BOT_OD = 110, -- studova: bot čuvar juri ka zvuku daljem od ovoga
}
-- Slika mape bioma (SlikeUI "Mapa_<biom>", alati/mapa_cuvara.py): gore = dalje od baze. Studovi koje pokriva.
K.MAPA = {
	POLA = 1180, -- levo i desno od ose bioma
	OD = 190, -- daljina od centra na donjoj ivici
	DO = 1560, -- na gornjoj
	PAMTI = 20, -- s koliko dugo znak (pucanje jele, trag) stoji na mapi
	PAMTI_ZVUK = 8, -- s običan zvuk
	ALARM = 8, -- s koliko okvir mini mape svetli crveno kad čuvar nešto oseti (Nikola 1.1.)
	ZVUKOVA = 24, -- najviše običnih zvukova odjednom
}

K.PAO_BOJA = { 255, 190, 150 } -- tragač koji puzi (čuvar ga stalno vidi)

------------------------------------------------------------------ animacije
-- Id-jevi posle Publish u Animation Editoru ("rbxassetid://..."). Prazno = ta animacija se ne pušta.
-- prirodna = brzina (studova/s) pri kojoj noge ne klize; skripta radi AdjustSpeed(brzina / prirodna).
K.ANIMACIJE = {
	Osluskivanje = { id = "rbxassetid://124517833574269", petlja = true, prirodna = 0 },
	Hod = { id = "rbxassetid://97413861457016", petlja = true, prirodna = 2.0 },
	Sunjanje = { id = "rbxassetid://111245696279636", petlja = true, prirodna = 1.0 },
	Trk = { id = "rbxassetid://106743982990262", petlja = true, prirodna = 6.9 },
	Hvatanje = { id = "rbxassetid://85761089963031", petlja = false, prirodna = 0 },
	OkretKaZvuku_Desno = { id = "rbxassetid://73202142996982", petlja = false, prirodna = 0 },
	OkretKaZvuku_Levo = { id = "rbxassetid://77913372237155", petlja = false, prirodna = 0 },
	PokrivaUsi = { id = "rbxassetid://82385615710381", petlja = false, prirodna = 0 },
	Nosenje = { id = "rbxassetid://101390997816153", petlja = true, prirodna = 1.8 },
	TrkSaJelom = { id = "rbxassetid://94830405630950", petlja = true, prirodna = 6.7 },
	BekstvoOdSvetla = { id = "rbxassetid://84817218655213", petlja = false, prirodna = 0 },
}
K.ANIM_STOJI_ISPOD = 0.6 -- studova/s: ispod ovoga = Osluskivanje
K.ANIM_TRK_OD = 9 -- studova/s: od ovoga Trk, ispod Hod (Listener je visok, hod igrača 12 = njegov trk)
K.ANIM_BRZINA_MIN = 0.6 -- AdjustSpeed granice (da ne izgleda smešno)
K.ANIM_BRZINA_MAX = 2.6

return K
