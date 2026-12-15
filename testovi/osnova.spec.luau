-- Unit testovi: KonfigJela, KonfigCiklusa, Ekonomija, ProfilSema. Pokreni: python3 testovi/pokreni.py
local KonfigJela = require("./KonfigJela")
local C = require("./KonfigCiklusa")
local Ekonomija = require("./Ekonomija")
local ProfilSema = require("./ProfilSema")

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

------------------------------------------------------------ KonfigJela
test("22 vrste, jedinstveni id-jevi, 7 retkosti", function()
	jednako(#KonfigJela.REDOSLED, 22)
	jednako(#KonfigJela.RETKOSTI, 7)
	local broj = 0
	for _ in KonfigJela.VRSTE do
		broj += 1
	end
	jednako(broj, 22)
end)

test("svaka vrsta ima ispravna polja", function()
	local biomi = { Sever = true, Istok = true, Jug = true, Zapad = true }
	for _, id in KonfigJela.REDOSLED do
		local v = KonfigJela.VRSTE[id]
		assert(string.match(id, "^[A-Z][a-z]+$"), "id mora biti ASCII PascalCase: " .. id)
		assert(#v.ime > 0 and not string.find(v.ime, "[\128-\255]"), "ime mora biti engleski ASCII: " .. id)
		assert(v.retkost >= 1 and v.retkost <= 7, id)
		assert(v.zarada > 0, id)
		assert(v.pojasOd >= 1 and v.pojasOd <= 3, id)
		assert(v.doba == "Uvek" or v.doba == "Dan" or v.doba == "Noc", id)
		for _, b in v.biomi do
			assert(biomi[b], id .. " nepoznat biom " .. b)
		end
	end
end)

test("zarada raste sa retkošću (nijedna niža retkost ne zarađuje više od više)", function()
	local maxPo = {}
	local minPo = {}
	for _, id in KonfigJela.REDOSLED do
		local v = KonfigJela.VRSTE[id]
		maxPo[v.retkost] = math.max(maxPo[v.retkost] or 0, v.zarada)
		minPo[v.retkost] = math.min(minPo[v.retkost] or math.huge, v.zarada)
	end
	for r = 1, 6 do
		assert(maxPo[r] < minPo[r + 1], "retkost " .. r .. " vs " .. (r + 1))
	end
end)

test("retkosti: šanse ~1, brzina pada, buka raste, visina 2–10", function()
	local zbir = 0
	for i, r in KonfigJela.RETKOSTI do
		jednako(r.nivo, i)
		zbir += r.sansa
		assert(r.visina >= 2 and r.visina <= 10)
		if i > 1 then
			local pre = KonfigJela.RETKOSTI[i - 1]
			assert(r.brzinaNosenja < pre.brzinaNosenja, "brzina " .. i)
			assert(r.buka > pre.buka, "buka " .. i)
		end
	end
	assert(math.abs(zbir - 1) < 1e-9, "zbir šansi " .. zbir)
end)

test("nepoznat id je bezbedan", function()
	jednako(KonfigJela.vrsta("Nema"), nil)
	jednako(KonfigJela.vrsta(5), nil)
	jednako(KonfigJela.vrsta(nil), nil)
	jednako(KonfigJela.mozeSePodici("Nema", false), false)
	jednako(KonfigJela.budiCuvara({}), false)
	jednako(KonfigJela.jeAktivna("Nema"), false)
end)

test("dan/noć: ko se može podići", function()
	jednako(KonfigJela.mozeSePodici("Blatnjava", true), true) -- obična danju
	jednako(KonfigJela.mozeSePodici("Blatnjava", false), true)
	jednako(KonfigJela.mozeSePodici("Slatkis", true), true) -- samo danju
	jednako(KonfigJela.mozeSePodici("Slatkis", false), false)
	jednako(KonfigJela.mozeSePodici("Gljivarka", true), false) -- spava danju
	jednako(KonfigJela.mozeSePodici("Gljivarka", false), true)
	jednako(KonfigJela.mozeSePodici("Meseceva", true), false) -- samo noću
	jednako(KonfigJela.mozeSePodici("Meseceva", false), true)
	jednako(KonfigJela.mozeSePodici("Zlatna", false), true) -- istok, napolju (Nikola 15.12.)
	jednako(KonfigJela.mozeSePodici("Zlatna", true), false) -- spava danju
end)

test("čuvar se budi od Retke naviše; čuvar po biomu", function()
	jednako(KonfigJela.budiCuvara("Sisarkasta"), false)
	jednako(KonfigJela.budiCuvara("Gljivarka"), true)
	jednako(KonfigJela.cuvarZa("Gljivarka"), "The Listener")
	jednako(KonfigJela.cuvarZa("Ukleta", "Zapad"), "The Mourner")
	jednako(KonfigJela.cuvarZa("Ukleta", "Jug"), "The Listener") -- nije iz tog bioma -> prvi biom vrste
	jednako(KonfigJela.cuvarZa("Prastara", "Jug"), "The Logger")
	jednako(KonfigJela.cuvarZa("Prastara"), nil)
end)

test("pojasi i vrsteZa", function()
	jednako(KonfigJela.pojasZaDaljinu(100), nil)
	jednako(KonfigJela.pojasZaDaljinu(400), 1)
	jednako(KonfigJela.pojasZaDaljinu(900), 2)
	jednako(KonfigJela.pojasZaDaljinu(1459), 3)
	jednako(KonfigJela.pojasZaDaljinu(1500), nil)
	local ivicaDan = KonfigJela.vrsteZa("Sever", 1, true)
	assert(table.find(ivicaDan, "Blatnjava") and table.find(ivicaDan, "Sisarkasta"))
	assert(not table.find(ivicaDan, "Paucinasta"), "zapadna vrsta na severu")
	local dubokoNoc = KonfigJela.vrsteZa("Sever", 3, false)
	assert(table.find(dubokoNoc, "Senka") and table.find(dubokoNoc, "Galaksija") and table.find(dubokoNoc, "Prastara"))
	assert(not table.find(dubokoNoc, "Slatkis"), "dnevna noću")
	local istokDuboko = KonfigJela.vrsteZa("Istok", 3, false)
	assert(table.find(istokDuboko, "Zlatna") and table.find(istokDuboko, "Dijamantska"), "istok duboko")
	assert(table.find(KonfigJela.vrsteZa("Istok", 2, false), "Kristalna"), "istok šuma")
	for _, id in KonfigJela.REDOSLED do
		assert(KonfigJela.jeAktivna(id), id .. " nije aktivna")
	end
end)

test("konfig je zaključan", function()
	assert(not pcall(function()
		(KonfigJela :: any).CUVAR_OD_RETKOSTI = 1
	end))
	assert(not pcall(function()
		(C :: any).DAN_SEKUNDI = 1
	end))
end)

test("ciklus: dan 2 min, noć 6 min", function()
	jednako(C.DAN_SEKUNDI, 120)
	jednako(C.NOC_SEKUNDI, 360)
end)

------------------------------------------------------------ Ekonomija
local function jela(vrsta: string, bound: boolean?): any
	return { uid = vrsta .. tostring(bound), vrsta = vrsta, bound = bound == true, posadjena = 0 }
end

test("zarada jele: obična, Keep, Bound", function()
	jednako(Ekonomija.zaradaJele(jela("Meseceva")), 500)
	jednako(Ekonomija.zaradaJele(jela("Meseceva"), true), 1500)
	jednako(Ekonomija.zaradaJele(jela("Meseceva", true)), 750)
	jednako(Ekonomija.zaradaJele(jela("Meseceva", true), true), 750) -- Bound se ne množi sa Keep
	jednako(Ekonomija.zaradaJele(jela("Nema")), 0)
end)

test("zarada gaja i offline", function()
	local g = { ["1"] = jela("Blatnjava"), ["2"] = jela("Snezna", true) }
	jednako(Ekonomija.zaradaGaja(g), 1 + 4.5)
	jednako(Ekonomija.zaradaGaja(g, { [g["1"].uid] = true }), 3 + 4.5)
	jednako(Ekonomija.offlineZarada(g, 100), math.floor(5.5 * C.OFFLINE_MNOZILAC * 100))
	jednako(Ekonomija.offlineZarada(g, 10 * 24 * 3600), math.floor(5.5 * C.OFFLINE_MNOZILAC * C.OFFLINE_MAX_SEKUNDI))
	jednako(Ekonomija.offlineZarada(g, -5), 0)
	jednako(Ekonomija.offlineZarada(g, 0 / 0), 0)
end)

test("cena prodaje i format para", function()
	jednako(Ekonomija.cenaProdaje("Blatnjava"), C.PRODAJA_SEKUNDI)
	jednako(Ekonomija.cenaProdaje("Nema"), 0)
	jednako(Ekonomija.formatPara(0), "$0")
	jednako(Ekonomija.formatPara(999.9), "$999")
	jednako(Ekonomija.formatPara(1000), "$1K")
	jednako(Ekonomija.formatPara(1250), "$1.2K")
	jednako(Ekonomija.formatPara(2500000), "$2.5M")
	jednako(Ekonomija.formatPara(123456789), "$123M")
	jednako(Ekonomija.formatPara(-1500), "-$1.5K")
end)

------------------------------------------------------------ ProfilSema
test("novi profil", function()
	local p = ProfilSema.novi(1000)
	jednako(p.verzija, ProfilSema.VERZIJA)
	jednako(p.pare, C.POCETNE_PARE)
	jednako(p.brojSlotova, C.POCETNI_SLOTOVI)
	jednako(p.prviUlazak, 1000)
	jednako(next(p.gaj), nil)
end)

test("migriraj: nil i smeće daju novi profil", function()
	jednako(ProfilSema.migriraj(nil, 5).prviUlazak, 5)
	jednako(ProfilSema.migriraj("x", 5).pare, C.POCETNE_PARE)
	jednako(ProfilSema.migriraj(42, 5).brojSlotova, C.POCETNI_SLOTOVI)
end)

test("migriraj: čuva ispravne podatke (kružni test)", function()
	local p = ProfilSema.novi(10)
	p.pare = 12345
	p.brojSlotova = 5
	p.gaj["1"] = { uid = "a", vrsta = "Meseceva", bound = true, posadjena = 50 }
	p.gaj["5"] = { uid = "b", vrsta = "Blatnjava", bound = false, posadjena = 60 }
	p.kolekcija.Meseceva = { prvi = 50, broj = 2, bound = 1 }
	p.kupljeno.Fence = true
	p.oprema.QuietBoots = true
	p.opremljeno.Noge = "QuietBoots"
	p.dubina.Sever = 2
	p.statistika.noci = 3
	p.tutorijal.PrvaJela = true
	p.poslednjiIzlazak = 99
	local m = ProfilSema.migriraj(p, 1000)
	jednako(m.pare, 12345)
	jednako(m.brojSlotova, 5)
	jednako(m.gaj["1"].vrsta, "Meseceva")
	jednako(m.gaj["1"].bound, true)
	jednako(m.gaj["5"].uid, "b")
	jednako(m.kolekcija.Meseceva.broj, 2)
	jednako(m.kupljeno.Fence, true)
	jednako(m.oprema.QuietBoots, true)
	jednako(m.opremljeno.Noge, "QuietBoots")
	jednako(m.dubina.Sever, 2)
	jednako(m.statistika.noci, 3)
	jednako(m.tutorijal.PrvaJela, true)
	jednako(m.poslednjiIzlazak, 99)
	jednako(m.prviUlazak, 10)
	assert(m ~= p and m.gaj ~= p.gaj, "mora biti kopija")
end)

test("migriraj: popravlja loše podatke", function()
	local m = ProfilSema.migriraj({
		pare = 0 / 0,
		brojSlotova = 9999,
		gaj = {
			["1"] = { uid = "a", vrsta = "Nepostojeca", bound = true },
			["2"] = { uid = "b", vrsta = "Suva", bound = "da" },
			["3"] = { uid = "b", vrsta = "Suva" }, -- dupli uid
			["1.5"] = { uid = "c", vrsta = "Suva" },
			["999"] = { uid = "d", vrsta = "Suva" },
			x = { uid = "e", vrsta = "Suva" },
		},
		kolekcija = { Suva = { prvi = 1, broj = -3 }, Lazna = { prvi = 1, broj = 1 } },
		kupljeno = { Fence = true, Wall = "yes", [5] = true },
		dubina = { Sever = 99 },
		statistika = { noci = "x" },
	}, 7)
	jednako(m.pare, C.POCETNE_PARE)
	jednako(m.brojSlotova, C.MAX_SLOTOVA)
	jednako(m.gaj["1"], nil)
	local preziveo = m.gaj["2"] or m.gaj["3"] -- dupli uid: ostaje tačno jedna (redosled nije bitan)
	jednako(preziveo.bound, false)
	local broj = 0
	for _ in m.gaj do
		broj += 1
	end
	jednako(broj, 1, "samo jedna ispravna jela")
	jednako(m.kolekcija.Suva.broj, 0)
	jednako(m.kolekcija.Lazna, nil)
	jednako(m.kupljeno.Fence, true)
	jednako(m.kupljeno.Wall, nil)
	jednako(m.dubina.Sever, 3)
	jednako(m.statistika.noci, 0)
	jednako(ProfilSema.migriraj({ pare = -50 }, 1).pare, 0)
	jednako(ProfilSema.migriraj({ pare = math.huge }, 1).pare, C.POCETNE_PARE)
end)

test("pregled za klijenta je kopija bez internih polja", function()
	local p = ProfilSema.novi(1)
	p.gaj["1"] = { uid = "a", vrsta = "Suva", bound = false, posadjena = 1 }
	local pr = ProfilSema.pregled(p) :: any
	jednako(pr.pare, p.pare)
	jednako(pr.gaj["1"].vrsta, "Suva")
	jednako(pr.poslednjiIzlazak, nil)
	jednako(pr.verzija, nil)
	pr.gaj["1"].vrsta = "Hak"
	jednako(p.gaj["1"].vrsta, "Suva")
end)

print(("Testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
