--!strict
--[[
	KONFIG PRODAVNICE  (ModuleScript "KonfigProdavnice" u ReplicatedStorage.TillDawn.Prodavnica) — klijent i server

	Šta se prodaje za Robux (Nikola 28.12.: jele, Starter Pack, 2 Game Pass-a i Be The Listener).
	Predlog i cene: https://claude.ai/artifact/1tvwDMjBqQXws2roUoz7gg
	CENE: igra ih čita sa Roblox-a (zavise od zemlje i Plus popusta). K.PREDLOG_CENA je cena koju treba upisati na sajtu;
	igra je koristi samo u Studiju dok proizvod ne postoji.
	id = 0: proizvod još nije napravljen na sajtu. Igrač vidi "Soon", a u Studiju se kupovina samo odglumi.
]]

local K = {}

-- false = prodavnicu vide samo Studio i vlasnik igre. Ostaje tako do kraja zatvorenog testa.
K.UKLJUCENA = false

K.NIVO = 4 -- zvezdice svake kupljene jele: uvek najviše moguće (Nikola 2.1.2027; = KonfigProfila.NIVO_MAX, test proverava); biom bira igrač (kartica jele ili izbor bioma)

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
local starter = p(0, 12) -- Nikola 1.1.2027: sve 4 jele po 3 komada, mnogo jeftinije nego pojedinačno
starter.jednom = true
starter.sviBiomi = true
local cuvar = p(0, 0)
cuvar.cuvar = true
local zavrsi = p(0, 0) -- dugme je u prozoru jele koja raste (PlacProzori), ne u prodavnici
zavrsi.zavrsi = true
-- novčići: 4 paketa, što skuplji to više novčića za isti Robux (Nikola 2.1.2027, test proverava).
-- Količine i cene su predlog; dobra runda daje oko 50, skinovi koštaju 50 do 2500 (KonfigSkinova.CENA)
local novcici1 = p(0, 0)
novcici1.novcici = 300
local novcici2 = p(0, 0)
novcici2.novcici = 800
local novcici3 = p(0, 0)
novcici3.novcici = 2000
local novcici4 = p(0, 0)
novcici4.novcici = 6000

K.PROIZVODI = table.freeze({
	Jela1 = p(0, 1), -- ista cena za sva 4 bioma
	Jela5 = p(0, 5),
	Starter = starter,
	Listener = cuvar,
	Zavrsi = zavrsi,
	Novcici1 = novcici1,
	Novcici2 = novcici2,
	Novcici3 = novcici3,
	Novcici4 = novcici4,
}) :: { [string]: Proizvod }

------------------------------------------------------------------ Game Pass-ovi
K.PASOVI = table.freeze({
	VelikiRanac = 0,
	VIP = 0,
}) :: { [string]: number }

------------------------------------------------------------------ predlog cena u Robuxima (Claude; Nikola nije potvrdio)
K.PREDLOG_CENA = table.freeze({
	Jela1 = 79, Jela5 = 299, Starter = 249,
	Novcici1 = 49, Novcici2 = 99, Novcici3 = 199, Novcici4 = 499,
	Listener = 99, VelikiRanac = 99, VIP = 199, Zavrsi = 19,
}) :: { [string]: number }

------------------------------------------------------------------ Be The Listener
K.RED_NAJVISE = 3 -- toliko igrača na serveru sme da čeka; ostali ne mogu da kupe dok se red ne smanji

------------------------------------------------------------------ spisak u prozoru, redom kojim stoji (Nikola 2.1.2027); igrač vidi engleski
export type Stavka = {
	id: string,
	ime: string,
	kratko: string, -- na kartici na početnoj strani
	opis: string,
	kupi: { string }, -- ključevi iz PROIZVODI ili PASOVI; najviše 2 dugmeta (novčići 4, svaki paket ima svoju pločicu na početnoj strani)
	natpisi: { string }, -- šta piše ispred cene
	sanse: boolean, -- ima slučajne nagrade, pa se prikazuju sve šanse
	biom: string?, -- kartica jele: uvek ovaj biom, bez izbora
	nivo: number,
	pas: boolean,
}
local function jela(biom: string, ime: string): Stavka
	return { id = "Jela" .. biom, ime = ime, kratko = ("Full %d stars! Powerup inside!"):format(K.NIVO), opis = ("A tree with all %d stars. Open it to get a powerup."):format(K.NIVO), kupi = { "Jela1", "Jela5" }, natpisi = { "1 tree", "5 trees" }, sanse = true, biom = biom, nivo = K.NIVO, pas = false }
end
K.STAVKE = table.freeze({
	{ id = "Starter", ime = "Starter Pack", kratko = "12 trees! 3 of each. Only one time!", opis = ("12 trees with all %d stars! Tap a picture to see what is inside. One time only."):format(K.NIVO), kupi = { "Starter" }, natpisi = { "12 trees" }, sanse = true, nivo = K.NIVO, pas = false },
	jela("Sever", "Blackwood Tree"), -- imena kao KonfigOtvaranja.IME_JELE
	jela("Istok", "Mine Tree"),
	jela("Jug", "Sawmill Tree"),
	jela("Zapad", "Ghost Tree"),
	{ id = "Novcici", ime = "Coins", kratko = "Buy cool skins!", opis = "", kupi = { "Novcici1", "Novcici2", "Novcici3", "Novcici4" }, natpisi = { "300", "800", "2,000", "6,000" }, sanse = false, nivo = 0, pas = false },
	{ id = "Listener", ime = "Be The Listener", kratko = "Be the monster for one night.", opis = "Be The Listener in one of the next nights. After it you get three 2 star trees.", kupi = { "Listener" }, natpisi = { "1 night" }, sanse = true, nivo = 2, pas = false },
	{ id = "VelikiRanac", ime = "Big Backpack", kratko = "Carry 60 trees, not 30. Forever.", opis = "Your backpack holds 60 trees instead of 30. Forever.", kupi = { "VelikiRanac" }, natpisi = { "Forever" }, sanse = false, nivo = 0, pas = true },
	{ id = "VIP", ime = "VIP", kratko = "Golden name, badge and lantern. Forever.", opis = "Golden [VIP] name in chat, a VIP badge at camp and a golden lantern. Forever.", kupi = { "VIP" }, natpisi = { "Forever" }, sanse = false, nivo = 0, pas = true },
} :: { Stavka })

return table.freeze(K)
