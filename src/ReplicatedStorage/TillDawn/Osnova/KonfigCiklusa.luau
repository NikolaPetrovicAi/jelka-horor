--!strict
--[[
	KONFIG CIKLUSA I EKONOMIJE  (ModuleScript "KonfigCiklusa" u ReplicatedStorage.TillDawn.Osnova)

	Varijanta C „Noć lovi, dan gradi” (Nikola 12.12.): dan 2 min, noć 6 min.
	Sve brojke su početne; balans (T13) menja samo ovaj fajl.
]]

local C = {}

------------------------------------------------------------------ dan i noć (T4 Ciklus)
C.DAN_SEKUNDI = 120
C.NOC_SEKUNDI = 360
C.SUMRAK_SEKUNDI = 15 -- poslednjih N s dana: signal Sumrak (upozorenje "Night falls")
C.ZORA_SEKUNDI = 10 -- poslednjih N s noći: nebo svetli, zatim Zora (Bound)
C.PRVA_FAZA = "Dan" -- server počinje danom

------------------------------------------------------------------ gaj i pare (T7 Plac, T11 Noc)
C.POCETNE_PARE = 0
C.POCETNI_SLOTOVI = 3 -- mesta u gaju na praznom placu
C.MAX_SLOTOVA = 40
C.KEEP_MNOZILAC = 3 -- Keep: jela noćas zarađuje 3x (dok ne postane Bound ili je ne izgubiš)
C.BOUND_MNOZILAC = 1.5 -- Bound: +50% zauvek
C.PRODAJA_SEKUNDI = 300 -- Sell kod Peddlera: odmah plati zarada * ovo (bez Bound)
C.OFFLINE_MAX_SEKUNDI = 8 * 3600 -- rast dok nisi u igri, najviše 8 h
C.OFFLINE_MNOZILAC = 0.5 -- offline zarada = obična zarada * ovo (Bound jele i dalje 1.5x)
C.MAX_PARE = 1e15 -- zaštita od grešaka (nikad više od ovoga)

------------------------------------------------------------------ čuvanje (Profili)
C.AUTOSAVE_SEKUNDI = 60
C.ZAKLJUCAVANJE_ISTEK = 600 -- zaključan profil stariji od ovoga (s) smatra se napuštenim
C.ZAKLJUCAVANJE_POKUSAJA = 5 -- koliko puta čekamo drugi server pre nego što odustanemo
C.ZAKLJUCAVANJE_PAUZA = 4 -- s između pokušaja

return table.freeze(C)
