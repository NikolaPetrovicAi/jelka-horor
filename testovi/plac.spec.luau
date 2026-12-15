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

test("svi slotovi zajedno daju tačno 16 (oblik U)", function()
	local k = sveKupljeno()
	jednako(#K.SLOTOVI, 16)
	jednako(L.brojSlotova(k), #K.SLOTOVI)
	jednako(L.brojSlotova({}), C.POCETNI_SLOTOVI)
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

test("slotovi su unutar placa i ne preklapaju se", function()
	local videno = {}
	local pola = K.VELICINA / 2
	for n = 1, #K.SLOTOVI do
		local x, z = L.slotLokalno(n)
		assert(math.abs(x) < pola - 4 and math.abs(z) < pola - 4, "slot " .. n)
		assert(z > 0, "gaj je u zadnjoj polovini")
		local kljuc = x .. "," .. z
		assert(not videno[kljuc], "preklapanje " .. n)
		videno[kljuc] = true
	end
	-- oblik U: sredina prazna, prva 3 mesta u levoj koloni, poslednje u desnoj koloni kod kapije
	local x1, z1 = L.slotLokalno(1)
	local x16, z16 = L.slotLokalno(16)
	jednako(x1, K.SLOT_X0)
	jednako(z1, K.SLOT_Z0)
	jednako(z16, K.SLOT_Z0)
	assert(x16 > 30, "desna kolona")
	for n = 1, #K.SLOTOVI do
		local x, z = L.slotLokalno(n)
		local ivica = math.abs(x) > 38 or z >= K.SLOT_Z0 + 4 * K.SLOT_DZ
		assert(ivica, "slot " .. n .. " je u sredini")
	end
	-- najveća jela (visina) ne sme da bude šira od razmaka
	assert(KonfigJela.RETKOSTI[7].visina <= K.SLOT_DX, "razmak")
end)

test("centri placeva: r200, prvi na 22.5°", function()
	local x, z = L.centarPlaca(1)
	assert(math.abs(math.sqrt(x * x + z * z) - 200) < 1e-6)
	assert(x > 0 and z < 0, "prvi plac je severoistočno")
	local x3, z3 = L.centarPlaca(3)
	assert(x3 > 0 and z3 > 0, "treći je jugoistočno")
end)

print(("Testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
