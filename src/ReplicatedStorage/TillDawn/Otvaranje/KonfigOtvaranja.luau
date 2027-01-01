--!strict
--[[
	KONFIG OTVARANJA  (ModuleScript "KonfigOtvaranja" u ReplicatedStorage.TillDawn.Otvaranje)

	Sve brojke za otvaranje jela: šanse, koliko nivo jele povećava sreću, pity, objave.
	BALANS SE MENJA SAMO OVDE. Plan: https://claude.ai/artifact/Bs4ZLKFi92uNRMykDXPw8Z
	Pity i šanse koje igrač vidi računaju se iz ovih istih brojki (OtvaranjeLogika), pa prikaz nikad ne laže.
]]

local K = {}

K.RETKOSTI = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" })
local rang: { [string]: number } = {}
for i, r in K.RETKOSTI do
	rang[r] = i
end
K.RANG = table.freeze(rang)

K.NAJVISE_ODJEDNOM = 3 -- "Open 3"

------------------------------------------------------------------ osnovne težine (jela nivoa 1)
-- Jela jednog bioma nosi sav njegov loot: 3 powerupa za skrivanje, 3 za Listener-a i skinove (Nikola 1.1.2027).
-- UDEO = koliko od 100 jela da koju grupu, isto na svim nivoima (nivo menja samo retkost unutar grupe).
-- Odnos je isti kao ranije u šumi, kad su to bile tri posebne jele.
K.UDEO = table.freeze({ Tragac = 40, Cuvar = 35, Skin = 25 })
-- Powerupi jedne strane, po zvezdicama jele (red 1 = jedna zvezdica): { slab, srednji, jak }, zbir reda je 100.
-- Nikola 1.1.2027: spajanje mora da daje DOSTA veću šansu za jake powerupe. Svako spajanje (2 jele -> 1) bar duplo
-- diže šansu za jak powerup, pa se uvek više isplati spojiti nego otvoriti obe; slabih na 4 zvezdice skoro da nema.
-- Peti red je samo za bonus od druga (4 zvezdice + 0,5 = na pola puta do njega).
local OBICAN = { { 72, 25, 3 }, { 50, 38, 12 }, { 25, 45, 30 }, { 5, 33, 62 }, { 2, 23, 75 } }
K.TEZINE_POWERUP = table.freeze({
	Sever = { retkosti = { "Common", "Rare", "Legendary" }, poNivou = OBICAN },
	Jug = { retkosti = { "Common", "Rare", "Legendary" }, poNivou = OBICAN },
	Istok = {
		retkosti = { "Uncommon", "Epic", "Mythic" },
		poNivou = { { 72.5, 26, 1.5 }, { 54, 40, 6 }, { 34, 50, 16 }, { 12, 53, 35 }, { 6, 44, 50 } },
	},
	Zapad = {
		retkosti = { "Uncommon", "Epic", "Secret" },
		poNivou = { { 73, 26.5, 0.5 }, { 58, 40, 2 }, { 39, 55, 6 }, { 15, 70, 15 }, { 9, 66, 25 } },
	},
} :: { [string]: { retkosti: { string }, poNivou: { { number } } } })

-- Skinovi: komplet bioma + 2 Secret skina. Predlog skinova (55/25/12/6/1,7/0,3, Secret 1/2000);
-- Epic više nema skin (jakne izbačene 22.12.), pa je njegovih 6% prešlo u Rare.
K.TEZINE_SKIN = table.freeze({
	Common = 55,
	Uncommon = 25,
	Rare = 18,
	Legendary = 1.65,
	Mythic = 0.3,
	Secret = 0.05,
} :: { [string]: number })

-- SAMO SKINOVI: svaki nivo iznad 1 množi težinu retkosti ovim brojem (pa se sve svede na 100%).
K.MNOZILAC_NIVOA = table.freeze({
	Common = 1,
	Uncommon = 1.1,
	Rare = 1.5,
	Legendary = 3,
	Mythic = 3,
	Secret = 3,
} :: { [string]: number })
K.NIVO_MAX_SRECA = 5 -- 4 zvezdice + bonus od druga; iznad ovoga sreća više ne raste

------------------------------------------------------------------ pity
-- "najmanje ova retkost najkasnije u N-tom otvaranju". Secret nema pity (samo čista sreća).
-- Pity za najređe je po biomu, da se ne skuplja u lakšem biomu pa potroši u težem.
export type Pity = { retkost: string, prag: number, poBiomu: boolean }
local RARE: Pity = { retkost = "Rare", prag = 10, poBiomu = false }
local LEGENDARY: Pity = { retkost = "Legendary", prag = 60, poBiomu = true }
K.PITY = table.freeze({
	Sever = { RARE, LEGENDARY },
	Jug = { RARE, LEGENDARY },
	Istok = { RARE, { retkost = "Mythic", prag = 100, poBiomu = true } }, -- najređi powerup je Mythic
	Zapad = { RARE, LEGENDARY }, -- najređi powerup je Secret, pa garancija daje retki skin
} :: { [string]: { Pity } })
K.PITY_DUPLIKAT = 2 -- skin koji već imaš puni pity duplo

------------------------------------------------------------------ objave
K.OBJAVA_OD = "Legendary" -- od ove retkosti vidi ceo server (četa + stub svetla)
K.OBJAVA_SVI_SERVERI_OD = "Secret" -- od ove retkosti vide SVI serveri (Nikola 22.12.)
K.OBJAVA_NAJKASNIJE = 60 -- s; ako klijent ne javi da je karta viđena
K.TEMA_PORUKA = "TillDawn_RetkoOtvaranje" -- MessagingService

------------------------------------------------------------------ preskakanje (Skip Animation)
K.PRESKOK_TEK_VIDJENO_OD = "Legendary" -- ove retkosti mogu da se preskoče tek kad su jednom viđene

------------------------------------------------------------------ jela bioma: ime (engleski) i boja
-- Boja je ista svuda gde se jela vidi: karta bioma na glasanju, sjaj jele, prozori. Boja samog sjaja: KonfigFX.BOJA_BIOMA.
K.IME_JELE = table.freeze({
	Sever = "Blackwood Tree",
	Istok = "Mine Tree",
	Jug = "Sawmill Tree",
	Zapad = "Ghost Tree",
} :: { [string]: string })
K.BOJA_JELE = table.freeze({
	Sever = Color3.fromRGB(90, 200, 255),
	Istok = Color3.fromRGB(255, 160, 60),
	Jug = Color3.fromRGB(145, 225, 85),
	Zapad = Color3.fromRGB(195, 125, 255),
} :: { [string]: Color3 })

return table.freeze(K)
