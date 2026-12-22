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
-- Iz jele jednog bioma ispadaju tačno 3 powerupa. Težina po retkosti; zbir po biomu je 100, pa je težina = %.
-- Sever/Jug: Common, Rare, Legendary. Istok: Uncommon, Epic, Mythic. Zapad: Uncommon, Epic, Secret.
K.TEZINE_POWERUP = table.freeze({
	Sever = table.freeze({ Common = 72, Rare = 25, Legendary = 3 }),
	Jug = table.freeze({ Common = 72, Rare = 25, Legendary = 3 }),
	Istok = table.freeze({ Uncommon = 72.5, Epic = 26, Mythic = 1.5 }),
	Zapad = table.freeze({ Uncommon = 73, Epic = 26.5, Secret = 0.5 }),
} :: { [string]: { [string]: number } })

-- Skin jela: komplet bioma + 2 Secret skina. Predlog skinova (55/25/12/6/1,7/0,3, Secret 1/2000);
-- Epic više nema skin (jakne izbačene 22.12.), pa je njegovih 6% prešlo u Rare.
K.TEZINE_SKIN = table.freeze({
	Common = 55,
	Uncommon = 25,
	Rare = 18,
	Legendary = 1.65,
	Mythic = 0.3,
	Secret = 0.05,
} :: { [string]: number })

-- Svaki nivo iznad 1 množi težinu retkosti ovim brojem (pa se sve svede na 100%).
-- Najređe ×3: jedna spojena jela ima veću šansu za najređe nego dve obične zajedno, pa se čekanje isplati.
K.MNOZILAC_NIVOA = table.freeze({
	Common = 1,
	Uncommon = 1.1,
	Rare = 1.5,
	Epic = 1.6,
	Legendary = 3,
	Mythic = 3,
	Secret = 3,
} :: { [string]: number })
K.NIVO_MAX_SRECA = 8 -- iznad ovog nivoa sreća više ne raste

------------------------------------------------------------------ pity
-- "najmanje ova retkost najkasnije u N-tom otvaranju". Secret nema pity (samo čista sreća).
-- Pity za najređe je po biomu, da se ne skuplja u lakšem biomu pa potroši u težem.
export type Pity = { retkost: string, prag: number, poBiomu: boolean }
K.PITY_POWERUP = table.freeze({
	{ retkost = "Rare", prag = 10, poBiomu = false },
	{ retkost = "Legendary", prag = 60, poBiomu = true },
	{ retkost = "Mythic", prag = 100, poBiomu = true },
} :: { Pity })
K.PITY_SKIN = table.freeze({
	{ retkost = "Legendary", prag = 40, poBiomu = false },
	{ retkost = "Mythic", prag = 150, poBiomu = false },
} :: { Pity })
K.PITY_DUPLIKAT = 2 -- skin koji već imaš puni pity duplo

------------------------------------------------------------------ objave
K.OBJAVA_OD = "Legendary" -- od ove retkosti vidi ceo server (četa + stub svetla)
K.OBJAVA_SVI_SERVERI_OD = "Secret" -- od ove retkosti vide SVI serveri (Nikola 22.12.)
K.OBJAVA_NAJKASNIJE = 60 -- s; ako klijent ne javi da je karta viđena
K.TEMA_PORUKA = "TillDawn_RetkoOtvaranje" -- MessagingService

------------------------------------------------------------------ preskakanje (Skip Animation)
K.PRESKOK_TEK_VIDJENO_OD = "Legendary" -- ove retkosti mogu da se preskoče tek kad su jednom viđene

------------------------------------------------------------------ tekst (engleski). Imena jela su predlog (runda_jele_v1)
K.IME_JELE = table.freeze({
	Tragac = "Seeker Fir",
	Cuvar = "Listener Fir",
	Skin = "Wardrobe Fir",
} :: { [string]: string })
K.OPIS_JELE = table.freeze({
	Tragac = "Powerups for hiding",
	Cuvar = "Powerups for The Listener",
	Skin = "Skins",
} :: { [string]: string })
K.BOJA_JELE = table.freeze({
	Tragac = Color3.fromRGB(255, 196, 70),
	Cuvar = Color3.fromRGB(235, 55, 60),
	Skin = Color3.fromRGB(70, 225, 215),
} :: { [string]: Color3 })

return table.freeze(K)
