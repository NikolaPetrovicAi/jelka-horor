-- Unit testovi: KonfigPlaca, PlacLogika (nit T7). Pokreni: python3 testovi/plac_pokreni.py
local K = require("./KonfigPlaca")
local L = require("./PlacLogika")
local C = require("./KonfigCiklusa")
local KonfigJela = require("./KonfigJela")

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

local function sveKupljeno(): ({ [string]: boolean }, { [string]: boolean })
	local k, o = {}, {}
	for id, d in K.DUGMICI do
		if d.oprema then
			o[id] = true
		else
			k[id] = true
		end
	end
	return k, o
end

------------------------------------------------------------ KonfigPlaca
test("dugmići: engleski ASCII tekst, PascalCase id, uslovi postoje i jeftiniji su", function()
	for id, d in K.DUGMICI do
		assert(string.match(id, "^[A-Z][A-Za-z0-9]+$"), "id: " .. id)
		assert(#d.ime > 0 and not string.find(d.ime .. d.opis, "[\128-\255]"), "engleski ASCII: " .. id)
		assert(d.cena > 0, id)
		if d.zavisi then
			local z = K.DUGMICI[d.zavisi]
			assert(z, id .. " zavisi od nepoznatog " .. d.zavisi)
			assert(z.cena < d.cena, id .. " mora biti skuplje od uslova")
		end
		if d.oprema then
			assert(K.MESTA_OPREME[d.oprema], id .. " nepoznato mesto opreme")
		end
	end
end)

test("prvo dugme je Fence za $15 (prvi minut)", function()
	local d = L.dostupni({}, {})
	jednako(#d, 1)
	jednako(d[1], "Fence")
	jednako(K.DUGMICI.Fence.cena, 15)
end)

test("mesta za spajanje: 10, počinje sa 3 (bez dugmića nadogradnja ide preko broja)", function()
	jednako(#K.SLOTOVI, 10)
	jednako(L.brojSlotova({}), C.POCETNI_SLOTOVI)
	jednako(L.brojSlotova({}, 7), 7)
	jednako(L.brojSlotova({}, 99), 10)
	jednako(L.brojSlotova({}, 1), C.POCETNI_SLOTOVI)
	jednako(L.brojSlotova({}, 16), 10, "stari profil sa 16 mesta")
end)

test("sva dugmad se mogu kupiti nekim redom", function()
	local k, o = {}, {}
	for _ = 1, 100 do
		local d = L.dostupni(k, o)
		if #d == 0 then
			break
		end
		local id = d[1]
		if K.DUGMICI[id].oprema then
			o[id] = true
		else
			k[id] = true
		end
	end
	local broj = 0
	for _ in K.DUGMICI do
		broj += 1
	end
	local kupljeno = 0
	for _ in k do
		kupljeno += 1
	end
	for _ in o do
		kupljeno += 1
	end
	jednako(kupljeno, broj)
end)

test("dostupnih dugmića nikad više nego mesta za dugmad", function()
	-- simulacija: uvek kupi najjeftinije, proveri broj dostupnih
	local k, o = {}, {}
	for _ = 1, 100 do
		local d = L.dostupni(k, o)
		assert(#d <= #K.DUGMAD_MESTA, "dostupno " .. #d)
		if #d == 0 then
			break
		end
		if K.DUGMICI[d[1]].oprema then
			o[d[1]] = true
		else
			k[d[1]] = true
		end
	end
end)

------------------------------------------------------------ PlacLogika
test("mozeKupiti: razlozi", function()
	jednako(select(2, L.mozeKupiti("Nema", {}, {}, 1e9)), "Nepoznato")
	jednako(select(2, L.mozeKupiti("Gate", {}, {}, 1e9)), "Zakljucano")
	jednako(select(2, L.mozeKupiti("Fence", {}, {}, 14)), "NemaPara")
	jednako(L.mozeKupiti("Fence", {}, {}, 15), true)
	jednako(select(2, L.mozeKupiti("Fence", { Fence = true }, {}, 1e9)), "Kupljeno")
	jednako(L.mozeKupiti("HushWrap", { Gate = true, Fence = true }, { QuietBoots = true }, 1e9), true)
	jednako(select(2, L.mozeKupiti("QuietBoots", {}, { QuietBoots = true }, 1e9)), "Kupljeno")
	jednako(select(2, L.mozeKupiti(123, {}, {}, 1e9)), "Nepoznato")
end)

test("Stone Wall zamenjuje Fence (model i zid)", function()
	local k = { Fence = true, Gate = true, StoneWall = true }
	local v = L.vidljiviModeli(k)
	jednako(v.Fence, nil)
	jednako(v.StoneWall, true)
	jednako(L.efekti(k).zid, 4 + 8)
	jednako(L.efekti({ Fence = true }).zid, 3)
end)

test("svetlo uzima najveće, oprema ne ulazi u efekte placa", function()
	local e = L.efekti({ Lanterns = true, Bonfire = true, QuietBoots = true })
	jednako(e.svetlo, 45)
	jednako(e.bukaKoraka, nil)
end)

test("zarada sa bonusom i Keep", function()
	local gaj = {
		["1"] = { uid = "a", vrsta = "Blatnjava", bound = false, posadjena = 1 },
		["2"] = { uid = "b", vrsta = "Gljivarka", bound = false, posadjena = 2 },
	}
	jednako(L.zaradaPoSekundi(gaj, nil, {}), 41)
	jednako(L.zaradaPoSekundi(gaj, { b = true }, {}), 1 + 40 * C.KEEP_MNOZILAC)
	local bonus = L.zaradaPoSekundi(gaj, nil, { BiggerPots = true })
	assert(math.abs(bonus - 41 * 1.1) < 1e-9, tostring(bonus))
end)

test("offline isplata: 8 h najviše, bonusi", function()
	local gaj = { ["1"] = { uid = "a", vrsta = "Suva", bound = false, posadjena = 1 } }
	local osnovno = L.offlineIsplata(gaj, 100, {})
	jednako(osnovno, math.floor(2 * C.OFFLINE_MNOZILAC * 100))
	jednako(L.offlineIsplata(gaj, 1e9, {}), L.offlineIsplata(gaj, C.OFFLINE_MAX_SEKUNDI, {}))
	jednako(L.offlineIsplata(gaj, 100, { OldWoodcutter = true }), math.floor(osnovno * 1.5))
	jednako(L.offlineIsplata(gaj, -5, {}), 0)
	jednako(L.offlineIsplata({}, 1000, {}), 0)
end)

test("slobodanSlot: želja, prvi slobodan, pun gaj", function()
	local gaj = { ["1"] = { uid = "a", vrsta = "Suva", bound = false, posadjena = 1 } }
	jednako(L.slobodanSlot(gaj, 3), 2)
	jednako(L.slobodanSlot(gaj, 3, 3), 3)
	jednako(L.slobodanSlot(gaj, 3, 1), 2)
	jednako(L.slobodanSlot(gaj, 3, 9), 2)
	jednako(L.slobodanSlot(gaj, 3, 2.5), 2)
	gaj["2"] = gaj["1"]
	gaj["3"] = gaj["1"]
	jednako(L.slobodanSlot(gaj, 3), nil)
end)

test("najredjaNezasticena preskače Bound, bira retkost pa zaradu", function()
	local gaj = {
		["1"] = { uid = "a", vrsta = "Meseceva", bound = true, posadjena = 1 },
		["2"] = { uid = "b", vrsta = "Kostana", bound = false, posadjena = 2 },
		["3"] = { uid = "c", vrsta = "Gljivarka", bound = false, posadjena = 3 },
		["4"] = { uid = "d", vrsta = "Snezna", bound = false, posadjena = 4 },
	}
	local j, slot = L.najredjaNezasticena(gaj)
	jednako(j and j.uid, "c")
	jednako(slot, 3)
	jednako(L.najredjaNezasticena({}), nil)
end)

test("mesta su unutar placa, ne preklapaju se, oblik U (sredina prazna)", function()
	local pola = K.VELICINA / 2
	for n = 1, #K.SLOTOVI do
		local x, z = L.slotLokalno(n)
		assert(math.abs(x) <= pola - 5 and math.abs(z) <= pola - 5, "slot " .. n)
		assert(math.abs(x) > 15 or z > 20, "slot " .. n .. " je u sredini U-a")
		for m = n + 1, #K.SLOTOVI do
			local x2, z2 = L.slotLokalno(m)
			assert(math.sqrt((x - x2) ^ 2 + (z - z2) ^ 2) >= 10, "preblizu " .. n .. "/" .. m)
		end
	end
	local _, z1 = L.slotLokalno(1)
	assert(z1 < 0, "prvo mesto je bliže kapiji")
	local sx, sz = K.SPAWN.x, K.SPAWN.z
	assert(math.abs(sx) < pola and sz < z1, "spawn je između kapije i mesta")
end)

test("10 placeva 60 × 60 u bazi 4 × 4, kapije gledaju napolje, ne preklapaju se", function()
	jednako(#K.PLACEVI, K.BROJ_PLACEVA)
	jednako(K.BROJ_PLACEVA, 10)
	for i = 1, K.BROJ_PLACEVA do
		local x, z = L.centarPlaca(i)
		local dx, dz = L.smerPlaca(i)
		assert(math.abs(x) > 66 or math.abs(z) > 66, "plac " .. i .. " je na trgu")
		assert(math.abs(x) + K.VELICINA / 2 <= 138 and math.abs(z) + K.VELICINA / 2 <= 138, "plac " .. i .. " van ograde")
		assert(x * dx + z * dz > 0, "plac " .. i .. " kapija gleda unutra")
		-- kapija je na spoljnoj ivici baze
		local ivica = (x + dx * K.VELICINA / 2) * dx + (z + dz * K.VELICINA / 2) * dz
		jednako(ivica, 138, "plac " .. i .. " kapija nije na ivici baze")
		for j = i + 1, K.BROJ_PLACEVA do
			local x2, z2 = L.centarPlaca(j)
			assert(math.abs(x - x2) >= K.VELICINA or math.abs(z - z2) >= K.VELICINA, "preklapanje " .. i .. "/" .. j)
		end
	end
end)

print(("Testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
