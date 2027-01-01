--!strict
--[[
	OTVARANJE LOGIKA  (ModuleScript "OtvaranjeLogika" u ReplicatedStorage.TillDawn.Otvaranje) — čiste funkcije

	Šanse, izvlačenje i pity. Server izvlači, klijent istim funkcijama prikazuje šanse i pity traku.

	  L.ishodi(biom, nivo) -> { Ishod }                   svi mogući ishodi, sansa u % (zbir 100), od najčešćeg
	  L.poRetkosti(ishodi) -> { { retkost, sansa } }     isto, sabrano po retkosti
	  L.jaki(biom) -> { Powerup }                        najjači powerup za skrivanje, pa najjači za Listener-a
	  L.sansaJakih(biom, nivo) -> number                 % da iz jele ispadne jedan od ta dva
	  L.putaBolje(biom, od, do_) -> number               koliko puta je ta šansa veća (ceo broj, za "4x")
	  L.kratko(sansa) -> string                          "47%", "4.5%", "0.4%" (L.procenat je tačniji)
	  L.nivoSrece(jela) -> number                        nivo + jela.sreca (bonus od spajanja sa drugom), za L.ishodi
	  L.izvuci(jela, pity, r) -> (Ishod?, boolean)        r = nasumičan broj [0,1); true = pity je odlučio
	  L.pravila(biom) -> { Pravilo }               pity pravila koja važe za tu jelu
	  L.upisiPity(pity, jela, retkost, duplikat)          posle otvaranja (menja tabelu pity)
	  L.stanjePity(pity, biom) -> { StanjePity }   za traku: "Rare or better in 6 opens"
	  L.barem(retkost, prag) -> boolean
	  L.najredjePoslednje(rezultati)                      sortira na mestu (stabilno)
	  L.smePreskok(tutorijal, retkost) -> boolean
	  L.procenat(sansa) -> string                         "72%", "0.05%"
]]

local KO = require(script.Parent.KonfigOtvaranja)
local KP = require(script.Parent.Parent.Powerupi.KonfigPowerupa)
local KS = require(script.Parent.Parent.Skinovi.KonfigSkinova)

export type Ishod = {
	tip: string, -- "Powerup" | "Skin"
	id: string,
	ime: string,
	opis: string,
	retkost: string,
	slot: string?, -- samo skin
	sansa: number, -- %
}
export type Pravilo = { kljuc: string, retkost: string, prag: number }
export type StanjePity = { retkost: string, prag: number, preostalo: number }
-- jedna nagrada u odgovoru servera
export type Rezultat = {
	jelaId: string,
	jela: { biom: string, nivo: number },
	tip: string,
	id: string,
	ime: string,
	opis: string,
	retkost: string,
	slot: string?,
	nov: boolean, -- prvi put dobijen
	pityPogodak: boolean, -- pity je odlučio
	pity: { StanjePity }, -- stanje posle ovog otvaranja (za jelu istog bioma)
}
export type Odgovor = { ok: boolean, razlog: string?, rezultati: { Rezultat } }
type Jela = { biom: string, nivo: number, sreca: number? }
type PityMapa = { [string]: number }

local L = {}

function L.barem(retkost: string, prag: string): boolean
	return (KO.RANG[retkost] or 0) >= (KO.RANG[prag] or math.huge)
end

local function tezinaNivoa(osnova: number, retkost: string, nivo: number): number
	local n = math.clamp(nivo, 1, KO.NIVO_MAX_SRECA)
	return osnova * (KO.MNOZILAC_NIVOA[retkost] or 1) ^ (n - 1)
end

-- zbir grupe = udeo (od 100)
local function svedi(lista: { Ishod }, udeo: number)
	local zbir = 0
	for _, i in lista do
		zbir += i.sansa
	end
	for _, i in lista do
		i.sansa = i.sansa / zbir * udeo
	end
end

-- Nivo koji se koristi SAMO za šanse: spajanje sa drugom daje jeli bonus sreće (jela.sreca).
function L.nivoSrece(jela: Jela): number
	return jela.nivo + (jela.sreca or 0)
end

-- težina powerupa date retkosti; između dve zvezdice (bonus od druga) ide pravom linijom
local function tezinaPowerupa(biom: string, retkost: string, nivo: number): number?
	local t = KO.TEZINE_POWERUP[biom]
	local i = t and table.find(t.retkosti, retkost)
	if not i then
		return nil
	end
	local n = math.clamp(nivo, 1, KO.NIVO_MAX_SRECA)
	local dole = math.floor(n)
	local a = t.poNivou[dole][i]
	local b = t.poNivou[math.min(dole + 1, #t.poNivou)][i]
	return a + (b - a) * (n - dole)
end

local function powerupi(strana: string, biom: string, nivo: number): { Ishod }
	local lista: { Ishod } = {}
	for _, p in KP.POWERUPI do
		local t = if p.strana == strana and p.biom == biom then tezinaPowerupa(biom, p.retkost, nivo) else nil
		if t then
			table.insert(lista, {
				tip = "Powerup",
				id = p.id,
				ime = p.ime,
				opis = p.opis,
				retkost = p.retkost,
				slot = nil,
				sansa = t,
			})
		end
	end
	return lista
end

local function skinovi(biom: string, nivo: number): { Ishod }
	-- težina retkosti se deli na skinove te retkosti (Secret ima dva)
	local poRetkosti: { [string]: number } = {}
	local moguci = {}
	for _, s in KS.SKINOVI do
		if (s.komplet == biom or s.komplet == "Secret") and KO.TEZINE_SKIN[s.retkost] then
			table.insert(moguci, s)
			poRetkosti[s.retkost] = (poRetkosti[s.retkost] or 0) + 1
		end
	end
	local lista: { Ishod } = {}
	for _, s in moguci do
		table.insert(lista, {
			tip = "Skin",
			id = s.id,
			ime = s.ime,
			opis = KS.IME_SLOTA[s.slot] or s.slot,
			retkost = s.retkost,
			slot = s.slot,
			sansa = tezinaNivoa(KO.TEZINE_SKIN[s.retkost], s.retkost, nivo) / poRetkosti[s.retkost],
		})
	end
	return lista
end

function L.ishodi(biom: string, nivo: number): { Ishod }
	if not KO.TEZINE_POWERUP[biom] then
		return {}
	end
	local lista: { Ishod } = {}
	for _, g in {
		{ lista = powerupi("Tragac", biom, nivo), udeo = KO.UDEO.Tragac },
		{ lista = powerupi("Cuvar", biom, nivo), udeo = KO.UDEO.Cuvar },
		{ lista = skinovi(biom, nivo), udeo = KO.UDEO.Skin },
	} do
		svedi(g.lista, g.udeo)
		table.move(g.lista, 1, #g.lista, #lista + 1, lista)
	end
	table.sort(lista, function(a: Ishod, b: Ishod): boolean
		if a.retkost ~= b.retkost then
			return KO.RANG[a.retkost] < KO.RANG[b.retkost]
		end
		return a.id < b.id
	end)
	return lista
end

-- Za prozore: šanse sabrane po retkosti, od najčešće.
function L.poRetkosti(ishodi: { Ishod }): { { retkost: string, sansa: number } }
	local izlaz: { { retkost: string, sansa: number } } = {}
	for _, i in ishodi do
		local zadnja = izlaz[#izlaz]
		if zadnja and zadnja.retkost == i.retkost then
			zadnja.sansa += i.sansa
		else
			table.insert(izlaz, { retkost = i.retkost, sansa = i.sansa })
		end
	end
	return izlaz
end

------------------------------------------------------------------ jaki powerupi: zašto se spaja

function L.jaki(biom: string): { KP.Powerup }
	local izlaz: { KP.Powerup } = {}
	local t = KO.TEZINE_POWERUP[biom]
	for _, strana in { "Tragac", "Cuvar" } do
		for _, p in KP.POWERUPI do
			if t and p.biom == biom and p.strana == strana and p.retkost == t.retkosti[#t.retkosti] then
				table.insert(izlaz, p)
			end
		end
	end
	return izlaz
end

function L.sansaJakih(biom: string, nivo: number): number
	local zbir = 0
	local jaki = L.jaki(biom)
	for _, i in L.ishodi(biom, nivo) do
		for _, p in jaki do
			zbir += if i.tip == "Powerup" and i.id == p.id then i.sansa else 0
		end
	end
	return zbir
end

function L.putaBolje(biom: string, od: number, do_: number): number
	return math.floor(L.sansaJakih(biom, do_) / L.sansaJakih(biom, od) + 0.5)
end

function L.kratko(sansa: number): string
	if sansa >= 9.95 then
		return ("%.0f%%"):format(sansa)
	end
	return (string.gsub(("%.1f"):format(sansa), "%.0$", "")) .. "%"
end

------------------------------------------------------------------ pity

function L.pravila(biom: string): { Pravilo }
	local izlaz: { Pravilo } = {}
	for _, p in KO.PITY[biom] or {} do
		table.insert(izlaz, {
			kljuc = "Jela_" .. (if p.poBiomu then biom .. "_" else "") .. p.retkost,
			retkost = p.retkost,
			prag = p.prag,
		})
	end
	return izlaz
end

-- ishod i mesto unutar njega [0,1), ravnomerno i nezavisno od ishoda (da pity ne traži drugi slučajan broj)
local function izaberi(moguci: { Ishod }, r: number): (Ishod, number)
	local zbir = 0
	for _, i in moguci do
		zbir += i.sansa
	end
	local cilj = math.clamp(r, 0, 1) * zbir
	for _, i in moguci do
		if cilj < i.sansa then
			return i, cilj / i.sansa
		end
		cilj -= i.sansa
	end
	return moguci[#moguci], 0
end

function L.izvuci(jela: Jela, pity: PityMapa, r: number): (Ishod?, boolean)
	local lista = L.ishodi(jela.biom, L.nivoSrece(jela))
	if #lista == 0 then
		return nil, false
	end
	local ishod, ostatak = izaberi(lista, r)
	-- najjači pity koji je na redu
	local najmanje: string? = nil
	for _, p in L.pravila(jela.biom) do
		if (pity[p.kljuc] or 0) + 1 >= p.prag and (najmanje == nil or L.barem(p.retkost, najmanje)) then
			najmanje = p.retkost
		end
	end
	if not najmanje or L.barem(ishod.retkost, najmanje) then
		return ishod, false -- sreća je već dala dovoljno (i Secret ostaje na svojoj šansi)
	end
	local moguci: { Ishod } = {}
	for _, i in lista do
		if L.barem(i.retkost, najmanje) and i.retkost ~= "Secret" then
			table.insert(moguci, i)
		end
	end
	if #moguci == 0 then
		return ishod, false
	end
	return izaberi(moguci, ostatak), true
end

-- duplikat = skin koji igrač već ima
function L.upisiPity(pity: PityMapa, jela: Jela, retkost: string, duplikat: boolean)
	local za = if duplikat then KO.PITY_DUPLIKAT else 1
	for _, p in L.pravila(jela.biom) do
		if L.barem(retkost, p.retkost) then
			pity[p.kljuc] = nil
		else
			pity[p.kljuc] = (pity[p.kljuc] or 0) + za
		end
	end
end

function L.stanjePity(pity: PityMapa, biom: string): { StanjePity }
	local izlaz: { StanjePity } = {}
	for _, p in L.pravila(biom) do
		table.insert(izlaz, {
			retkost = p.retkost,
			prag = p.prag,
			preostalo = math.max(1, p.prag - (pity[p.kljuc] or 0)),
		})
	end
	return izlaz
end

------------------------------------------------------------------ ostalo

function L.najredjePoslednje(rezultati: { any })
	local redosled: { [any]: number } = {}
	for i, x in rezultati do
		redosled[x] = i
	end
	table.sort(rezultati, function(a: any, b: any): boolean
		local ra, rb = KO.RANG[a.retkost] or 0, KO.RANG[b.retkost] or 0
		if ra ~= rb then
			return ra < rb
		end
		return redosled[a] < redosled[b]
	end)
end

-- profil.tutorijal pamti šta je igrač već video: Otvaranje_Prvo, Otvaranje_Vidjeno_<retkost>
function L.kljucVidjeno(retkost: string): string
	return "Otvaranje_Vidjeno_" .. retkost
end

function L.smePreskok(tutorijal: { [string]: boolean }, retkost: string): boolean
	if not tutorijal.Otvaranje_Prvo then
		return false
	end
	return not L.barem(retkost, KO.PRESKOK_TEK_VIDJENO_OD) or tutorijal[L.kljucVidjeno(retkost)] == true
end

function L.procenat(sansa: number): string
	local s = if sansa >= 10 then ("%.0f"):format(sansa) elseif sansa >= 1 then ("%.2f"):format(sansa) else ("%.3f"):format(sansa)
	if string.find(s, "%.") then
		s = string.gsub(string.gsub(s, "0+$", ""), "%.$", "")
	end
	return s .. "%"
end

return table.freeze(L)
