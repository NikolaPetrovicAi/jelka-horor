--!strict
--[[
	KONFIG PRODAVNICE  (ModuleScript "KonfigProdavnice" u ReplicatedStorage.TillDawn.Prodavnica) — klijent i server

	Šta se prodaje za Robux (Nikola 28.12.: jele, Starter Pack, 2 Game Pass-a i Be The Listener).
	Predlog i cene: https://claude.ai/artifact/1tvwDMjBqQXws2roUoz7gg
	CENE NISU OVDE: igra ih čita sa Roblox-a (zavise od zemlje i Plus popusta). Broj u komentaru je cena koju treba upisati na sajtu.
	id = 0: proizvod još nije napravljen na sajtu. Igrač vidi "Soon", a u Studiju se kupovina samo odglumi.
]]

local K = {}

-- false = prodavnicu vide samo Studio i vlasnik igre. Ostaje tako do kraja zatvorenog testa.
K.UKLJUCENA = false

K.NIVO = 3 -- zvezdice svake kupljene jele; biom bira igrač (kartica jele ili izbor bioma)

------------------------------------------------------------------ proizvodi (Developer Products)
export type Proizvod = {
	id: number,
	jele: number, -- koliko jela stiže
	jednom: boolean, -- kupuje se samo jednom
	cuvar: boolean, -- Be The Listener
	zavrsi: boolean?, -- "Finish now": jela na placu je gotova odmah
	sviBiomi: boolean?, -- jele su podjednako iz sva 4 bioma (izbor bioma se ne gleda)
	novcici: number?, -- koliko novčića stiže
}
local function p(id: number, jele: number): Proizvod
	return { id = id, jele = jele, jednom = false, cuvar = false }
end
local starter = p(0, 12) -- 149 (predlog); Nikola 1.1.2027: sve 4 jele po 3 komada, mnogo jeftinije nego pojedinačno (12 x 39 = 468)
starter.jednom = true
starter.sviBiomi = true
local cuvar = p(0, 0) -- 99
cuvar.cuvar = true
local zavrsi = p(0, 0) -- 19; dugme je u prozoru jele koja raste (PlacProzori), ne u prodavnici
zavrsi.zavrsi = true
-- novčići (Nikola 1.1.2027: kupuju se u prodavnici); količine i cene su predlog, dobra runda daje oko 50, skinovi koštaju 50 do 2500 (KonfigSkinova.CENA)
local novciciMalo = p(0, 0) -- 49
novciciMalo.novcici = 300
local novciciMnogo = p(0, 0) -- 199
novciciMnogo.novcici = 1500

K.PROIZVODI = table.freeze({
	Jela1 = p(0, 1), -- cena čeka Nikolu (ranije 39, sa skinom 59); ista za sva 4 bioma
	Jela5 = p(0, 5), -- cena čeka Nikolu (ranije 159, sa skinom 249)
	Starter = starter,
	Listener = cuvar,
	Zavrsi = zavrsi,
	NovciciMalo = novciciMalo,
	NovciciMnogo = novciciMnogo,
}) :: { [string]: Proizvod }

------------------------------------------------------------------ Game Pass-ovi
K.PASOVI = table.freeze({
	VelikiRanac = 0, -- 99
	VIP = 0, -- 199
}) :: { [string]: number }

------------------------------------------------------------------ Be The Listener
K.RED_NAJVISE = 3 -- toliko igrača na serveru sme da čeka; ostali ne mogu da kupe dok se red ne smanji

------------------------------------------------------------------ spisak u prozoru, redom (engleski)
export type Stavka = {
	id: string,
	ime: string,
	kratko: string, -- na kartici na početnoj strani
	opis: string,
	kupi: { string }, -- ključevi iz PROIZVODI ili PASOVI; najviše 2 dugmeta
	natpisi: { string }, -- šta piše ispred cene
	sanse: boolean, -- ima slučajne nagrade, pa se prikazuju sve šanse
	biom: string?, -- kartica jele: uvek ovaj biom, bez izbora
	nivo: number,
	pas: boolean,
}
local function jela(biom: string, ime: string): Stavka
	return { id = "Jela" .. biom, ime = ime, kratko = "3 stars. A powerup inside!", opis = "A 3 star tree. Open it to get a powerup.", kupi = { "Jela1", "Jela5" }, natpisi = { "1 tree", "5 trees" }, sanse = true, biom = biom, nivo = K.NIVO, pas = false }
end
K.STAVKE = table.freeze({
	jela("Sever", "Blackwood Tree"), -- imena kao KonfigOtvaranja.IME_JELE
	jela("Istok", "Mine Tree"),
	jela("Jug", "Sawmill Tree"),
	jela("Zapad", "Ghost Tree"),
	{ id = "Novcici", ime = "Coins", kratko = "Buy cool skins!", opis = "Buy skins with coins! Coins also make your trees ready faster.", kupi = { "NovciciMalo", "NovciciMnogo" }, natpisi = { "300 coins", "1,500 coins" }, sanse = false, nivo = 0, pas = false },
	{ id = "Starter", ime = "Starter Pack", kratko = "12 trees! 3 of each. One time only!", opis = "12 trees with 3 stars! Tap a picture to see what is inside. One time only.", kupi = { "Starter" }, natpisi = { "12 trees" }, sanse = true, nivo = K.NIVO, pas = false },
	{ id = "Listener", ime = "Be The Listener", kratko = "Be the monster for one night.", opis = "Be The Listener in one of the next nights. After it you get three 2 star trees.", kupi = { "Listener" }, natpisi = { "1 night" }, sanse = true, nivo = 2, pas = false },
	{ id = "VelikiRanac", ime = "Big Backpack", kratko = "Carry 60 trees, not 30. Forever.", opis = "Your backpack holds 60 trees instead of 30. Forever.", kupi = { "VelikiRanac" }, natpisi = { "Forever" }, sanse = false, nivo = 0, pas = true },
	{ id = "VIP", ime = "VIP", kratko = "Golden name, badge and lantern. Forever.", opis = "Golden [VIP] name in chat, a VIP badge at camp and a golden lantern. Forever.", kupi = { "VIP" }, natpisi = { "Forever" }, sanse = false, nivo = 0, pas = true },
} :: { Stavka })

return table.freeze(K)
