--!strict
-- HororStilovi (ModuleScript) -> ReplicatedStorage.Telo.HororStilovi
-- JEDAN stalni hod igrača: proceduralni sloj preko osnovne animacije (TeloPodesavanja.GLAVNI_PAKET).
-- HororHod.client.luau ga primenjuje na sve likove u blizini. U Studiju se vrednosti podešavaju
-- klizačima (panel BiracHoda, F8) preko atributa igrača "Hod_<kljuc>"; kad Nikola bude zadovoljan,
-- brojevi iz Output-a se upisuju ovde u M.HOD. Uglovi su u stepenima.
-- Posebne poze (npr. povređen, drži se za ruku) dolaze kasnije, odvojeno.

local M = {}

M.HOD = {
	pogrb = 18,       -- struk napred
	vrat = 10,        -- glava gore (+) da gleda napred posle pogrbljenja
	rameNapred = 8,   -- ruke napred
	rameUnutra = 4,   -- ruke uz telo (+) / od tela (-)
	lakat = 20,       -- savijen lakat (stalni dodatak)
	lakatAnim = 100,  -- % savijanja lakta iz animacije koji ostaje (hod, trk, mirovanje)
	zamahRuku = 50,   -- % zamaha ruku koji ostaje iz animacije
	drhtanje = 0,     -- drhtanje ramena i glave
	drhtanjeHz = 8,
	disanje = 1.5,    -- disanje (struk gore-dole)
	disanjeHz = 0.4,
	ljuljanje = 2.5,  -- bočno ljuljanje uz korak
	sepanje = 0,      -- % propadanja na desnu nogu
	trk = 50,         -- % sloja koji ostaje u trku
}

-- Klizači u panelu (natpisi na engleskom)
M.KLIZACI = {
	{k = "pogrb", ime = "Hunch", korak = 4, min = -10, max = 60, jed = "°"},
	{k = "vrat", ime = "Head up", korak = 4, min = -30, max = 40, jed = "°"},
	{k = "zamahRuku", ime = "Arm swing", korak = 10, min = 0, max = 100, jed = "%"},
	{k = "rameNapred", ime = "Arms forward", korak = 5, min = -20, max = 80, jed = "°"},
	{k = "rameUnutra", ime = "Arms in", korak = 4, min = -20, max = 30, jed = "°"},
	{k = "lakat", ime = "Elbows bent", korak = 10, min = 0, max = 110, jed = "°"},
	{k = "lakatAnim", ime = "Elbow motion", korak = 10, min = 0, max = 100, jed = "%"},
	{k = "ljuljanje", ime = "Side sway", korak = 1, min = 0, max = 12, jed = "°"},
	{k = "disanje", ime = "Breathing", korak = 0.5, min = 0, max = 6, jed = "°"},
	{k = "drhtanje", ime = "Trembling", korak = 0.5, min = 0, max = 5, jed = "°"},
	{k = "sepanje", ime = "Limp", korak = 20, min = 0, max = 100, jed = "%"},
	{k = "trk", ime = "Keep when running", korak = 10, min = 0, max = 100, jed = "%"},
}

M.ATR_PREFIKS = "Hod_"   -- atribut igrača "Hod_pogrb" itd. (samo proba u Studiju)
M.ATR_UKLJUCEN = "HodSloj" -- false = bez sloja (za poređenje)

-- Smer osa (ako se u testu nešto savija na pogrešnu stranu, okrenuti znak)
M.ZNAK = {pogrb = -1, vrat = 1, rameNapred = 1, rameUnutra = 1, lakat = 1}

M.PROPAD_SEPANJE = 0.18 -- studova koliko telo propadne na lošoj nozi
M.PRELAZ = 6            -- brzina pretapanja kad se vrednosti promene

return M
