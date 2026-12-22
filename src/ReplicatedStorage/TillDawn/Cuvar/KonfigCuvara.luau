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
-- Model je ~11,8 studova, lik igrača ~5. Kamera čuvara ide malo više (nije na visini očiju modela,
-- da linije oko njega ne budu daleko ispod).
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
K.OBRIS_RADIJUS = 70 -- studova: koliko daleko vidi obrise mape
K.OBRIS_NAJVISE_DELOVA = 26 -- najviše delova sa obrisom (telefon)
K.OBRIS_NAJMANJA_VELICINA = 2.5 -- manji delovi se ne crtaju
K.OBRIS_NAJVECA_VELICINA = 60 -- veći (ploče terena) se ne crtaju
K.OBRIS_OSVEZI_SEKUNDI = 0.5 -- koliko često se bira koji delovi se crtaju
K.OBRIS_PROVIDNOST_BLIZU = 0.35
K.OBRIS_PROVIDNOST_DALEKO = 0.92
K.OBRIS_DEBLJINA = 1 -- piksela
K.OBRIS_BOJA = { 120, 140, 160 } -- hladna siva
K.KRUG_OKO_SEBE = 10 -- studova: slab krug oko nogu (da zna gde je tlo)

K.TALAS_TRAJANJE = 0.9 -- s, talas brzo nestane
K.TALAS_RAST = 0.35 -- s do punog poluprečnika
K.TALAS_MIN = 2.5 -- studova poluprečnik za najtiši zvuk
K.TALAS_MAX = 14 -- za najglasniji
K.TALAS_SEGMENATA = 18
K.TALAS_NAJVISE = 10 -- istovremeno
K.TALAS_BOJA = { 225, 235, 255 }

K.PAO_BOJA = { 255, 190, 150 } -- tragač koji puzi (čuvar ga stalno vidi)

------------------------------------------------------------------ animacije
-- Id-jevi posle Publish u Animation Editoru ("rbxassetid://..."). Prazno = ta animacija se ne pušta.
-- prirodna = brzina (studova/s) pri kojoj noge ne klize; skripta radi AdjustSpeed(brzina / prirodna).
K.ANIMACIJE = {
	Osluskivanje = { id = "", petlja = true, prirodna = 0 },
	Hod = { id = "", petlja = true, prirodna = 2.0 },
	Sunjanje = { id = "", petlja = true, prirodna = 1.0 },
	Trk = { id = "", petlja = true, prirodna = 6.9 },
	Hvatanje = { id = "", petlja = false, prirodna = 0 },
	OkretKaZvuku_Desno = { id = "", petlja = false, prirodna = 0 },
	OkretKaZvuku_Levo = { id = "", petlja = false, prirodna = 0 },
	PokrivaUsi = { id = "", petlja = false, prirodna = 0 },
	Nosenje = { id = "", petlja = true, prirodna = 1.8 },
	TrkSaJelom = { id = "", petlja = true, prirodna = 6.7 },
	BekstvoOdSvetla = { id = "", petlja = false, prirodna = 0 },
}
K.ANIM_STOJI_ISPOD = 0.6 -- studova/s: ispod ovoga = Osluskivanje
K.ANIM_TRK_OD = 9 -- studova/s: od ovoga Trk, ispod Hod (Listener je visok, hod igrača 12 = njegov trk)
K.ANIM_BRZINA_MIN = 0.6 -- AdjustSpeed granice (da ne izgleda smešno)
K.ANIM_BRZINA_MAX = 2.6

return K
