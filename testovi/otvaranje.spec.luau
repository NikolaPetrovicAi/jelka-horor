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

local VRSTE = { "Tragac", "Cuvar", "Skin" }
local BIOMI = { "Sever", "Istok", "Jug", "Zapad" }

local function najredji(vrsta: string, biom: string, nivo: number): number
	local l = L.ishodi(vrsta, biom, nivo)
	return l[#l].sansa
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

test("svaka jela: šanse su 100% i svaka nagrada ima šansu", function()
	for _, v in VRSTE do
		for _, b in BIOMI do
			for nivo = 1, 20 do
				local l = L.ishodi(v, b, nivo)
				jednako(#l, if v == "Skin" then 7 else 3, v .. b)
				local zbir = 0
				for _, i in l do
					assert(i.sansa > 0, i.id)
					zbir += i.sansa
				end
				assert(math.abs(zbir - 100) < 1e-6, v .. b .. " zbir " .. zbir)
			end
		end
	end
end)

test("nivo 1 daje tačno brojke iz konfiga", function()
	jednako(L.procenat(najredji("Tragac", "Sever", 1)), "3%")
	jednako(L.procenat(najredji("Tragac", "Zapad", 1)), "0.5%")
	jednako(L.ishodi("Cuvar", "Jug", 1)[1].id, "Rush")
end)

test("viši nivo nikad nije lošiji; prva dva spajanja daju više nego 2 jele odvojeno", function()
	for _, v in VRSTE do
		for _, b in BIOMI do
			for n = 1, KO.NIVO_MAX_SRECA - 1 do
				assert(najredji(v, b, n + 1) > najredji(v, b, n), v .. b .. n)
			end
			for n = 1, 2 do
				local dve = 1 - (1 - najredji(v, b, n) / 100) ^ 2
				assert(najredji(v, b, n + 1) / 100 > dve, ("%s %s nivo %d"):format(v, b, n))
			end
		end
	end
end)

test("izvlačenje prati šanse", function()
	local jela = { vrsta = "Tragac", biom = "Sever", nivo = 1 }
	local broj: { [string]: number } = {}
	local N = 10000
	for i = 0, N - 1 do
		local ishod = L.izvuci(jela, {}, i / N)
		assert(ishod)
		broj[ishod.retkost] = (broj[ishod.retkost] or 0) + 1
	end
	assert(math.abs(broj.Common - 7200) <= 1 and math.abs(broj.Rare - 2500) <= 1 and math.abs(broj.Legendary - 300) <= 1)
end)

test("ivice r: 0 i 1 daju ishod", function()
	for _, v in VRSTE do
		for _, b in BIOMI do
			for _, r in { 0, 0.999999999, 1 } do
				assert(L.izvuci({ vrsta = v, biom = b, nivo = 3 }, {}, r))
			end
		end
	end
end)

test("pity: Rare najkasnije u 10. otvaranju, i kad je sreća najgora", function()
	for _, v in { "Tragac", "Cuvar" } do
		for _, b in BIOMI do
			local jela = { vrsta = v, biom = b, nivo = 1 }
			local pity = {}
			for n = 1, 10 do
				jednako(L.stanjePity(pity, v, b)[1].preostalo, 11 - n)
				local ishod, pogodak = L.izvuci(jela, pity, 0)
				assert(ishod)
				jednako(L.barem(ishod.retkost, "Rare"), n == 10, b .. n)
				jednako(pogodak, n == 10)
				L.upisiPity(pity, jela, ishod.retkost, false)
			end
			jednako(L.stanjePity(pity, v, b)[1].preostalo, 10, "resetovan")
		end
	end
end)

test("pity: pravila po biomu, Secret nema garanciju", function()
	local function opis(v: string, b: string): string
		local t = {}
		for _, p in L.pravila(v, b) do
			table.insert(t, p.kljuc)
		end
		return table.concat(t, ",")
	end
	jednako(opis("Tragac", "Sever"), "Powerup_Tragac_Rare,Powerup_Tragac_Sever_Legendary")
	jednako(opis("Cuvar", "Istok"), "Powerup_Cuvar_Rare,Powerup_Cuvar_Istok_Mythic")
	jednako(opis("Tragac", "Zapad"), "Powerup_Tragac_Rare")
	jednako(opis("Skin", "Jug"), "Skin_Legendary,Skin_Mythic")
end)

test("pity: najgora sreća ipak stigne do Legendary i Mythic", function()
	local function doRetkosti(v: string, b: string, cilj: string): number
		local jela = { vrsta = v, biom = b, nivo = 1 }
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
	jednako(doRetkosti("Tragac", "Sever", "Legendary"), 60)
	jednako(doRetkosti("Tragac", "Istok", "Mythic"), 100)
	jednako(doRetkosti("Skin", "Sever", "Legendary"), 40)
	jednako(doRetkosti("Skin", "Sever", "Mythic"), 150)
	jednako(doRetkosti("Tragac", "Zapad", "Secret"), -1)
end)

test("duplikat skina puni pity duplo, powerup ne", function()
	local pity = {}
	L.upisiPity(pity, { vrsta = "Skin", biom = "Sever", nivo = 1 }, "Common", true)
	jednako(pity.Skin_Legendary, 2)
	L.upisiPity(pity, { vrsta = "Tragac", biom = "Sever", nivo = 1 }, "Common", true)
	jednako(pity.Powerup_Tragac_Rare, 1)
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
