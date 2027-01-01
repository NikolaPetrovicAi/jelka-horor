--!strict
--[[
	KONFIG SPAJANJA  (ModuleScript "KonfigSpajanja" u ReplicatedStorage.TillDawn.Plac)

	Brojke za spajanje jela, spajanje sa drugom i ciljeve za mesta 4–10. Balans se menja SAMO ovde.
	Predlog (Nikola odobrio 22.12.): https://claude.ai/artifact/KAZoccin9evJ6Qfgssu9ng
	Tekst cilja je engleski, igrač ga vidi na tabli.
]]

local K = {}

------------------------------------------------------------------ trajanje spajanja (s), po nivou NOVE jele
-- Nikola 27.12.: igrač treba da stigne do najbolje jele za oko 45 min igre. Krug (plac + runda) traje oko 4 min, a 4
-- zvezdice traže 8 istih jela, pa su vremena kratka: skoro svaka jela je gotova kad se igrač vrati iz runde.
K.TRAJANJE = table.freeze({ [2] = 60, [3] = 2 * 60, [4] = 4 * 60 }) :: { [number]: number }
K.TRAJANJE_PRVO = 30 -- prvo spajanje u životu, da igrač odmah shvati igru
K.KLJUC_PRVO = "PrvoSpajanje" -- profil.tutorijal

------------------------------------------------------------------ ubrzavanje (Nikola 28.12.: novčići skrate samo 25 %, celu jelu odmah završi samo Robux)
K.SKRACENJE = 0.25 -- deo čekanja koje je ostalo; jednom po jeli
K.SEKUNDI_PO_NOVCICU = 2 -- na početku: 2 zvezdice = 8 novčića, 3 = 15, 4 = 30 (dobra runda daje oko 50)

------------------------------------------------------------------ spajanje sa drugom
-- Bonus sreće nove jele, u nivoima, samo za šanse (0,5 = oko 1,2 do 2 puta veća šansa za jak powerup). Ne sabira se.
K.SRECA_DRUG = 0.5
K.DRUG_RUB = 6 -- studova preko ivice placa dok se ponuda gosta još računa

------------------------------------------------------------------ ciljevi: mesto -> cilj. Broje se svi u isto vreme, otvaraju se redom.
export type Cilj = { polje: string, broj: number, tekst: string }
K.CILJEVI = table.freeze({
	[4] = { polje = "runde", broj = 3, tekst = "Play 3 nights" },
	[5] = { polje = "spojeno", broj = 5, tekst = "Merge 5 trees" },
	[6] = { polje = "prezivljeno", broj = 10, tekst = "Survive 10 nights" },
	[7] = { polje = "najveciNivo", broj = 3, tekst = "Make a 3 star tree" },
	[8] = { polje = "spojenoDrug", broj = 5, tekst = "Merge with friends 5x" },
	[9] = { polje = "prezivljeno", broj = 25, tekst = "Survive 25 nights" },
	[10] = { polje = "najveciNivo", broj = 4, tekst = "Make a 4 star tree" },
}) :: { [number]: Cilj }

------------------------------------------------------------------ izgled placa po broju mesta (stepen 1..4)
K.STEPENI = table.freeze({ 3, 4, 7, 10 }) :: { number } -- od koliko mesta počinje stepen

return table.freeze(K)
