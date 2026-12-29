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

K.NIVO = 3 -- nivo svake kupljene jele

------------------------------------------------------------------ proizvodi (Developer Products)
export type Proizvod = {
	id: number,
	jele: { string }, -- vrste jela; svaka po `komada`
	komada: number,
	jednom: boolean, -- kupuje se samo jednom
	cuvar: boolean, -- Be The Listener
	zavrsi: boolean?, -- "Finish now": jela na placu je gotova odmah
}
local function p(id: number, jele: { string }, komada: number): Proizvod
	return { id = id, jele = jele, komada = komada, jednom = false, cuvar = false }
end
local starter = p(0, { "Tragac", "Cuvar", "Skin" }, 1) -- 79
starter.jednom = true
local cuvar = p(0, {}, 0) -- 99
cuvar.cuvar = true
local zavrsi = p(0, {}, 0) -- 19; dugme je u prozoru jele koja raste (PlacProzori), ne u prodavnici
zavrsi.zavrsi = true

K.PROIZVODI = table.freeze({
	Tragac1 = p(0, { "Tragac" }, 1), -- 39
	Tragac5 = p(0, { "Tragac" }, 5), -- 159
	Cuvar1 = p(0, { "Cuvar" }, 1), -- 39
	Cuvar5 = p(0, { "Cuvar" }, 5), -- 159
	Skin1 = p(0, { "Skin" }, 1), -- 59
	Skin5 = p(0, { "Skin" }, 5), -- 249
	Starter = starter,
	Listener = cuvar,
	Zavrsi = zavrsi,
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
	boja: string, -- ploča kartice (Stil: pl_...)
	opis: string,
	kupi: { string }, -- ključevi iz PROIZVODI ili PASOVI; najviše 2 dugmeta
	natpisi: { string }, -- šta piše ispred cene
	sanse: { string }, -- vrste jela čije se šanse prikazuju; {} = nema slučajnosti
	nivo: number,
	pas: boolean,
}
K.STAVKE = table.freeze({
	{ id = "Tragac", ime = "Seeker Fir", kratko = "Lv 3. A powerup for hiding.", boja = "pl_zlatna", opis = "A Lv 3 fir with a powerup for hiding.", kupi = { "Tragac1", "Tragac5" }, natpisi = { "1 fir", "5 firs" }, sanse = { "Tragac" }, nivo = K.NIVO, pas = false },
	{ id = "Cuvar", ime = "Listener Fir", kratko = "Lv 3. A powerup for The Listener.", boja = "pl_crvena", opis = "A Lv 3 fir with a powerup for The Listener.", kupi = { "Cuvar1", "Cuvar5" }, natpisi = { "1 fir", "5 firs" }, sanse = { "Cuvar" }, nivo = K.NIVO, pas = false },
	{ id = "Skin", ime = "Wardrobe Fir", kratko = "Lv 3. A new skin.", boja = "pl_plava", opis = "A Lv 3 fir with a skin. A skin you already own counts double toward your guarantee.", kupi = { "Skin1", "Skin5" }, natpisi = { "1 fir", "5 firs" }, sanse = { "Skin" }, nivo = K.NIVO, pas = false },
	{ id = "Starter", ime = "Starter Pack", kratko = "One Lv 3 fir of each kind. One time only!", boja = "pl_koza", opis = "One Lv 3 fir of each kind. One time only.", kupi = { "Starter" }, natpisi = { "3 firs" }, sanse = { "Tragac", "Cuvar", "Skin" }, nivo = K.NIVO, pas = false },
	{ id = "Listener", ime = "Be The Listener", kratko = "Be the monster for one night.", boja = "pl_tamna", opis = "Be The Listener in one of the next nights. After it you get 3 random Lv 2 firs.", kupi = { "Listener" }, natpisi = { "1 night" }, sanse = { "Tragac", "Cuvar", "Skin" }, nivo = 2, pas = false },
	{ id = "VelikiRanac", ime = "Big Backpack", kratko = "Carry 60 firs, not 30. Forever.", boja = "pl_koza", opis = "Your backpack holds 60 firs instead of 30. Forever.", kupi = { "VelikiRanac" }, natpisi = { "Forever" }, sanse = {}, nivo = 0, pas = true },
	{ id = "VIP", ime = "VIP", kratko = "Golden name, badge and lantern. Forever.", boja = "pl_zlatna", opis = "Golden [VIP] name in chat, a VIP badge at camp and a golden lantern. Forever.", kupi = { "VIP" }, natpisi = { "Forever" }, sanse = {}, nivo = 0, pas = true },
} :: { Stavka })

return table.freeze(K)
