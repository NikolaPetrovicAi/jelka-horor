--!strict
-- HororStilovi (ModuleScript) -> ReplicatedStorage.Telo.HororStilovi
-- Proceduralni horor sloj preko osnovnog hoda (HororHod.client.luau ga primenjuje na sve likove u blizini).
-- Uglovi su u stepenima. Ovo je PROBA osećaja; izabrani stil kasnije pravimo kao pravu animaciju u Blenderu.

export type Stil = {
	ime: string,            -- naziv u panelu (engleski, vidi ga samo Nikola u Studiju)
	osnova: string,         -- paket ispod sloja (TeloPodesavanja.PAKETI)
	pogrb: number,          -- struk napred
	vrat: number,           -- glava gore (+) / dole (-) posle pogrbljenja
	rameNapred: number,     -- ruke napred
	rameUnutra: number,     -- ruke uz telo (+) / od tela (-)
	lakat: number,          -- savijen lakat
	zamahRuku: number,      -- 0..1 koliko ostaje zamaha ruku iz animacije
	drhtanje: number,       -- amplituda drhtanja (ramena, vrat)
	drhtanjeHz: number,
	disanje: number,        -- amplituda disanja (struk)
	disanjeHz: number,
	ljuljanje: number,      -- bočno ljuljanje tela uz korak
	sepanje: number,        -- 0..1 propadanje na desnu nogu
	trk: number,            -- koliko sloja ostaje u trku (0..1)
}

local M = {}

-- "Nijedan" = bez sloja (nema ga u tabeli)

local STILOVI: {[string]: Stil} = {
	Oprezan = {
		ime = "Cautious (sneaking)", osnova = "Rthro",
		pogrb = 14, vrat = 8, rameNapred = 10, rameUnutra = -6, lakat = 25, zamahRuku = 0.35,
		drhtanje = 0, drhtanjeHz = 0, disanje = 1.2, disanjeHz = 0.35,
		ljuljanje = 2, sepanje = 0, trk = 0.4,
	} :: Stil,
	Uplasen = {
		ime = "Scared", osnova = "Rthro",
		pogrb = 10, vrat = -4, rameNapred = 35, rameUnutra = 14, lakat = 75, zamahRuku = 0.15,
		drhtanje = 1.4, drhtanjeHz = 9, disanje = 2.2, disanjeHz = 0.9,
		ljuljanje = 1, sepanje = 0, trk = 0.6,
	} :: Stil,
	Pogrbljen = {
		ime = "Hunched (sick)", osnova = "Rthro",
		pogrb = 28, vrat = 14, rameNapred = 16, rameUnutra = 4, lakat = 12, zamahRuku = 0.4,
		drhtanje = 0.3, drhtanjeHz = 5, disanje = 2.5, disanjeHz = 0.45,
		ljuljanje = 5, sepanje = 0, trk = 0.5,
	} :: Stil,
	Sepav = {
		ime = "Limping (hurt)", osnova = "Rthro",
		pogrb = 12, vrat = 6, rameNapred = 6, rameUnutra = 0, lakat = 15, zamahRuku = 0.5,
		drhtanje = 0, drhtanjeHz = 0, disanje = 1.8, disanjeHz = 0.6,
		ljuljanje = 4, sepanje = 1, trk = 0.6,
	} :: Stil,
}
M.STILOVI = STILOVI
M.REDOSLED = {"Nijedan", "Oprezan", "Uplasen", "Pogrbljen", "Sepav"}

M.PODRAZUMEVANI = "Nijedan" -- stil za sve dok Nikola ne izabere

-- Atributi igrača za probu u Studiju (panel BiracHoda): stil i klizači (množioci 0..2)
M.ATR_STIL = "HororStil"
M.KLIZACI = {
	{atr = "HororJacina", ime = "Strength"},
	{atr = "HororPogrb", ime = "Hunch"},
	{atr = "HororRuke", ime = "Arms tucked"},
	{atr = "HororDrhtanje", ime = "Trembling"},
	{atr = "HororLjuljanje", ime = "Sway / limp"},
}

-- Smer osa (ako se u testu nešto savija na pogrešnu stranu, okrenuti znak)
M.ZNAK = {pogrb = -1, vrat = 1, rameNapred = 1, rameUnutra = 1, lakat = 1}

M.PROPAD_SEPANJE = 0.18 -- studova koliko telo propadne na lošoj nozi
M.PRELAZ = 4            -- brzina pretapanja između stilova

return M
