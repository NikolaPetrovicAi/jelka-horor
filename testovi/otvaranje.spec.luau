-- Unit testovi za otvaranje jela. Pokreni: python3 testovi/otvaranje.py
local KO = require("./KonfigOtvaranja")
local L = require("./OtvaranjeLogika")
local KP = require("./KonfigPowerupa")

local prosli, pali = 0, 0
local function test(ime: string, fn: () -> ())
	local ok, greska = pcall(fn)
	if ok then
		prosli += 1
	else
		pali += 1
		print("PAO: " .. ime .. "\n   " .. tostring(greska))
	end
end
local function jednako(a: any, b: any, poruka: string?)
	if a ~= b then
		error((poruka or "") .. " očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end

local BIOMI = { "Sever", "Istok", "Jug", "Zapad" }

local function sansa(biom: string, nivo: number, id: string): number
	for _, i in L.ishodi(biom, nivo) do
		if i.id == id then
			return i.sansa
		end
	end
	error("nema " .. id)
end

test("24 powerupa, jedinstveni id-jevi, engleski ASCII tekst", function()
	jednako(#KP.POWERUPI, 24)
	local videni = {}
	for _, p in KP.POWERUPI do
		assert(not videni[p.id], "dupli id " .. p.id)
		videni[p.id] = true
		assert(p.upotrebe >= 1 and p.upotrebe <= 5, p.id)
		assert(not string.find(p.ime .. p.opis, "[\128-\255]"), "nije ASCII: " .. p.id)
	end
end)

test("svaka jela: šanse su 100%, svih 6 powerupa i 7 skinova, udeo grupa isti na svakom nivou", function()
	for _, b in BIOMI do
		for nivo = 1, 20 do
			local l = L.ishodi(b, nivo)
			jednako(#l, 13, b)
			local zbir, skin = 0, 0
			for _, i in l do
				assert(i.sansa > 0, i.id)
				zbir += i.sansa
				skin += if i.tip == "Skin" then i.sansa else 0
			end
			assert(math.abs(zbir - 100) < 1e-6, b .. " zbir " .. zbir)
			assert(math.abs(skin - KO.UDEO.Skin) < 1e-6, b .. " skin " .. skin)
			local poRetkosti = 0
			for _, x in L.poRetkosti(l) do
				poRetkosti += x.sansa
			end
			assert(math.abs(poRetkosti - 100) < 1e-6)
		end
	end
	jednako(#L.ishodi("Mars", 1), 0)
end)

test("nivo 1 daje brojke iz konfiga puta udeo", function()
	jednako(L.procenat(sansa("Sever", 1, "LostPath")), "1.2%")
	jednako(L.procenat(sansa("Zapad", 1, "LastBreath")), "0.2%")
	jednako(L.procenat(sansa("Jug", 1, "Rush")), "25%")
end)

test("spajanje se uvek isplati: jak powerup bar duplo češći, slab sve ređi", function()
	for _, b in BIOMI do
		local t = KO.TEZINE_POWERUP[b]
		jednako(#t.poNivou, KO.NIVO_MAX_SRECA)
		for n, r in t.poNivou do
			assert(math.abs(r[1] + r[2] + r[3] - 100) < 1e-9, b .. n)
		end
		local jaki = L.jaki(b)
		jednako(#jaki, 2)
		jednako(jaki[1].strana, "Tragac")
		jednako(jaki[2].strana, "Cuvar")
		for n = 1, 3 do
			for _, p in jaki do
				assert(sansa(b, n + 1, p.id) >= 2 * sansa(b, n, p.id), ("%s nivo %d"):format(b, n))
			end
			assert(t.poNivou[n + 1][1] < t.poNivou[n][1], "slab " .. b .. n)
			assert(L.putaBolje(b, n, n + 1) >= 2)
			local pola = L.sansaJakih(b, n + 0.5) -- bonus od druga je između dve zvezdice
			assert(pola > L.sansaJakih(b, n) and pola < L.sansaJakih(b, n + 1))
		end
		assert(L.sansaJakih(b, 4.5) > L.sansaJakih(b, 4))
	end
	jednako(L.putaBolje("Sever", 1, 2), 4)
	jednako(L.kratko(L.sansaJakih("Sever", 1)), "2.2%")
	jednako(L.kratko(L.sansaJakih("Sever", 2)), "9%")
	jednako(L.kratko(L.sansaJakih("Sever", 4)), "46%")
	jednako(#L.jaki("Mars"), 0)
end)

test("izvlačenje prati šanse", function()
	local broj: { [string]: number } = {}
	local N = 100000
	for i = 0, N - 1 do
		local ishod = L.izvuci({ biom = "Sever", nivo = 1 }, {}, i / N)
		assert(ishod)
		broj[ishod.id] = (broj[ishod.id] or 0) + 1
	end
	for _, i in L.ishodi("Sever", 1) do
		assert(math.abs((broj[i.id] or 0) - i.sansa / 100 * N) <= 1, i.id)
	end
end)

test("ivice r: 0 i 1 daju ishod", function()
	for _, b in BIOMI do
		for _, r in { 0, 0.999999999, 1 } do
			assert(L.izvuci({ biom = b, nivo = 3 }, {}, r))
			assert(L.izvuci({ biom = b, nivo = 3 }, { Jela_Rare = 99 }, r))
		end
	end
end)

test("pity: Rare najkasnije u 10. otvaranju, i kad je sreća najgora, kroz sve biome", function()
	local pity = {}
	for n = 1, 10 do
		local jela = { biom = BIOMI[n % 4 + 1], nivo = 1 }
		jednako(L.stanjePity(pity, jela.biom)[1].preostalo, 11 - n)
		local ishod, pogodak = L.izvuci(jela, pity, 0)
		assert(ishod)
		jednako(L.barem(ishod.retkost, "Rare"), n == 10)
		jednako(pogodak, n == 10)
		L.upisiPity(pity, jela, ishod.retkost, false)
	end
	jednako(L.stanjePity(pity, "Sever")[1].preostalo, 10, "resetovan")
end)

test("pity: pravila po biomu, retkost iz pravila stvarno postoji u jeli", function()
	local function opis(b: string): string
		local t = {}
		for _, p in L.pravila(b) do
			table.insert(t, p.kljuc)
			local ima = false
			for _, i in L.ishodi(b, 1) do
				ima = ima or (L.barem(i.retkost, p.retkost) and i.retkost ~= "Secret")
			end
			assert(ima, p.kljuc)
		end
		return table.concat(t, ",")
	end
	jednako(opis("Sever"), "Jela_Rare,Jela_Sever_Legendary")
	jednako(opis("Istok"), "Jela_Rare,Jela_Istok_Mythic")
	jednako(opis("Zapad"), "Jela_Rare,Jela_Zapad_Legendary")
end)

test("pity: najgora sreća ipak stigne do Legendary i Mythic; Secret nema garanciju", function()
	local function doRetkosti(b: string, cilj: string): number
		local jela = { biom = b, nivo = 1 }
		local pity = {}
		for n = 1, 500 do
			local ishod = L.izvuci(jela, pity, 0)
			assert(ishod)
			L.upisiPity(pity, jela, ishod.retkost, false)
			if L.barem(ishod.retkost, cilj) then
				return n
			end
		end
		return -1
	end
	jednako(doRetkosti("Sever", "Legendary"), 60)
	jednako(doRetkosti("Jug", "Legendary"), 60)
	jednako(doRetkosti("Zapad", "Legendary"), 60)
	jednako(doRetkosti("Istok", "Mythic"), 100)
	jednako(doRetkosti("Zapad", "Secret"), -1)
end)

test("pity ne menja šansu za Secret i ravnomerno bira među dovoljno retkim", function()
	local N, secret, broj = 200000, 0, {} :: { [string]: number }
	for i = 0, N - 1 do
		local ishod, pogodak = L.izvuci({ biom = "Zapad", nivo = 1 }, { Jela_Zapad_Legendary = 59 }, (i + 0.5) / N)
		assert(ishod and L.barem(ishod.retkost, "Legendary"))
		if ishod.retkost == "Secret" then
			secret += 1
			jednako(pogodak, false)
		else
			broj[ishod.retkost] = (broj[ishod.retkost] or 0) + 1
		end
	end
	local pravo = 0
	for _, i in L.ishodi("Zapad", 1) do
		pravo += if i.retkost == "Secret" then i.sansa / 100 else 0
	end
	assert(math.abs(secret / N - pravo) < 0.0002, "Secret " .. secret / N)
	assert(math.abs(broj.Legendary / broj.Mythic - 1.65 / 0.3) < 0.1, "odnos " .. broj.Legendary / broj.Mythic)
end)

test("duplikat skina puni pity duplo", function()
	local pity = {}
	L.upisiPity(pity, { biom = "Sever", nivo = 1 }, "Common", true)
	jednako(pity.Jela_Rare, 2)
	jednako(pity.Jela_Sever_Legendary, 2)
	L.upisiPity(pity, { biom = "Sever", nivo = 1 }, "Common", false)
	jednako(pity.Jela_Rare, 3)
end)

test("najređa poslednja", function()
	local r = { { retkost = "Mythic" }, { retkost = "Common" }, { retkost = "Rare" } }
	L.najredjePoslednje(r)
	jednako(r[1].retkost, "Common")
	jednako(r[3].retkost, "Mythic")
end)

test("preskakanje", function()
	jednako(L.smePreskok({}, "Common"), false, "prvo otvaranje")
	jednako(L.smePreskok({ Otvaranje_Prvo = true }, "Epic"), true)
	jednako(L.smePreskok({ Otvaranje_Prvo = true }, "Legendary"), false)
	jednako(L.smePreskok({ Otvaranje_Prvo = true, Otvaranje_Vidjeno_Legendary = true }, "Legendary"), true)
end)

test("procenat", function()
	jednako(L.procenat(72), "72%")
	jednako(L.procenat(1.65), "1.65%")
	jednako(L.procenat(10), "10%")
	jednako(L.procenat(0.025), "0.025%")
end)

print(("Testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
