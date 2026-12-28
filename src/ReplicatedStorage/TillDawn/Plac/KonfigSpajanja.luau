--!strict
--[[
	KONFIG SPAJANJA  (ModuleScript "KonfigSpajanja" u ReplicatedStorage.TillDawn.Plac)

	Brojke za spajanje jela, spajanje sa drugom i ciljeve za mesta 4–10. Balans se menja SAMO ovde.
	Predlog (Nikola odobrio 22.12.): https://claude.ai/artifact/KAZoccin9evJ6Qfgssu9ng
	Tekst cilja je engleski, igrač ga vidi na tabli.
]]

local K = {}

------------------------------------------------------------------ trajanje spajanja (s), po nivou NOVE jele
-- Nikola 27.12.: igrač treba da stigne do Lv 5 za oko 45 min igre. Krug (plac + runda) traje oko 4 min, a Lv 5 traži
-- 16 jela iste vrste, pa su vremena kratka: skoro svaka jela je gotova kad se igrač vrati iz runde.
K.TRAJANJE = table.freeze({ [2] = 60, [3] = 2 * 60, [4] = 4 * 60, [5] = 6 * 60 }) :: { [number]: number }
K.TRAJANJE_VISE = 10 * 60 -- Lv 6 i više
K.TRAJANJE_PRVO = 30 -- prvo spajanje u životu, da igrač odmah shvati igru
K.KLJUC_PRVO = "PrvoSpajanje" -- profil.tutorijal

------------------------------------------------------------------ ubrzavanje (Nikola 28.12.: novčići skrate samo 25 %, celu jelu odmah završi samo Robux)
K.SKRACENJE = 0.25 -- deo čekanja koje je ostalo; jednom po jeli
K.SEKUNDI_PO_NOVCICU = 2 -- na početku: Lv 2 = 8 novčića, Lv 3 = 15, Lv 4 = 30, Lv 5 = 45 (dobra runda daje oko 50)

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
