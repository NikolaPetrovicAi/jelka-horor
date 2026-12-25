--!strict
--[[
	KONFIG SPAJANJA  (ModuleScript "KonfigSpajanja" u ReplicatedStorage.TillDawn.Plac)

	Brojke za spajanje jela, spajanje sa drugom i ciljeve za mesta 4–10. Balans se menja SAMO ovde.
	Predlog (Nikola odobrio 22.12.): https://claude.ai/artifact/KAZoccin9evJ6Qfgssu9ng
	Tekst cilja je engleski, igrač ga vidi na tabli.
]]

local K = {}

------------------------------------------------------------------ trajanje spajanja (s), po nivou NOVE jele
K.TRAJANJE = table.freeze({ [2] = 10 * 60, [3] = 60 * 60, [4] = 3 * 3600 }) :: { [number]: number }
K.TRAJANJE_VISE = 8 * 3600 -- Lv 5 i više
K.TRAJANJE_PRVO = 30 -- prvo spajanje u životu, da igrač odmah shvati igru
K.KLJUC_PRVO = "PrvoSpajanje" -- profil.tutorijal

------------------------------------------------------------------ ubrzavanje novčićima (Nikola 25.12.: platiš vreme koje je ostalo)
K.SEKUNDI_PO_NOVCICU = 30 -- Lv 2 = 20 novčića, Lv 3 = 120, Lv 4 = 360, Lv 5 = 960

------------------------------------------------------------------ spajanje sa drugom
-- Bonus sreće nove jele, u nivoima, samo za šanse (0,5 = oko 1,7 puta veća šansa za najređe). Ne sabira se.
K.SRECA_DRUG = 0.5
K.DRUG_RUB = 6 -- studova preko ivice placa dok se ponuda gosta još računa

------------------------------------------------------------------ ciljevi: mesto -> cilj. Broje se svi u isto vreme, otvaraju se redom.
export type Cilj = { polje: string, broj: number, tekst: string }
K.CILJEVI = table.freeze({
	[4] = { polje = "runde", broj = 3, tekst = "Play 3 nights" },
	[5] = { polje = "spojeno", broj = 5, tekst = "Merge 5 firs" },
	[6] = { polje = "prezivljeno", broj = 10, tekst = "Survive 10 nights" },
	[7] = { polje = "najveciNivo", broj = 3, tekst = "Make a Lv 3 fir" },
	[8] = { polje = "spojenoDrug", broj = 5, tekst = "Merge with friends 5x" },
	[9] = { polje = "prezivljeno", broj = 25, tekst = "Survive 25 nights" },
	[10] = { polje = "najveciNivo", broj = 5, tekst = "Make a Lv 5 fir" },
}) :: { [number]: Cilj }

------------------------------------------------------------------ izgled placa po broju mesta (stepen 1..4)
K.STEPENI = table.freeze({ 3, 4, 7, 10 }) :: { number } -- od koliko mesta počinje stepen

return table.freeze(K)
