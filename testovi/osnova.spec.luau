-- Unit testovi: KonfigJela, KonfigCiklusa, KonfigProfila, Inventar, Ekonomija, ProfilSema. Pokreni: python3 testovi/pokreni.py
local KonfigJela = require("./KonfigJela")
local K = require("./KonfigProfila")
local Inventar = require("./Inventar")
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

------------------------------------------------------------ šema v2 (skrivalica)
local function brojKljuceva(t: any): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- DataStore (JSON) prima samo čiste nizove 1..n ili tabele sa string ključevima.
local function zaDataStore(t: any, put: string)
	if type(t) ~= "table" then
		assert(type(t) ~= "function" and type(t) ~= "userdata", put .. ": nedozvoljen tip")
		if type(t) == "number" then
			assert(t == t and t ~= math.huge and t ~= -math.huge, put .. ": NaN/inf")
		end
		return
	end
	local n = #t
	local brojevi, stringovi = 0, 0
	for k, v in t do
		if type(k) == "number" then
			brojevi += 1
			assert(k >= 1 and k <= n and k == math.floor(k), put .. ": rupa u nizu")
		else
			assert(type(k) == "string", put .. ": ključ nije string")
			stringovi += 1
		end
		zaDataStore(v, put .. "." .. tostring(k))
	end
	assert(brojevi == 0 or stringovi == 0, put .. ": mešani ključevi")
end

local function jela(id: string, nivo: number?, biom: string?): any
	return { id = id, biom = biom or "Sever", nivo = nivo or 1 }
end

-- Pravi profil v1 kakav je Till Dawn tycoon sačuvao (test profil 14.–20.12.).
local function stariProfilV1(): any
	return {
		verzija = 1,
		pare = 4321.5,
		ukupnoZaradjeno = 9000,
		brojSlotova = 6,
		gaj = {
			["1"] = { uid = "g1", vrsta = "Meseceva", bound = true, posadjena = 100 },
			["4"] = { uid = "g4", vrsta = "Suva", bound = false, posadjena = 200 },
		},
		kolekcija = { Meseceva = { prvi = 100, broj = 3, bound = 1 }, Suva = { prvi = 200, broj = 1, bound = 0 } },
		kupljeno = { Fence = true, Lamp = true },
		oprema = { QuietBoots = true },
		opremljeno = { Noge = "QuietBoots" },
		dubina = { Sever = 2, Istok = 1 },
		statistika = { noci = 7, uhvacen = 2, odbranjeno = 4, prodato = 5 },
		poslednjiIzlazak = 1700,
		prviUlazak = 50,
		tutorijal = { PrvaJela = true },
		ranac = { jela("varalica") }, -- ne sme da postoji u v1; korak migracije ga briše
	}
end

test("v2: konfig", function()
	jednako(K.RANAC_MAX, 30)
	jednako(K.MESTA_POCETNO, 3)
	jednako(K.MESTA_MAX, 10)
	jednako(K.NIVO_MAX, 4)
	jednako(#K.BIOMI, 4)
	assert(table.isfrozen(K) and table.isfrozen(K.BIOMI) and table.isfrozen(K.JE_SKIN_SLOT), "konfig zaključan")
end)

test("v2: novi profil ima polja skrivalice", function()
	local p = ProfilSema.novi(1)
	jednako(ProfilSema.VERZIJA, 3)
	jednako(#p.ranac, 0)
	jednako(p.brojMesta, K.MESTA_POCETNO)
	jednako(next(p.mesta), nil)
	jednako(next(p.powerupi), nil)
	jednako(p.izabraniPowerup, nil)
	jednako(next(p.pity), nil)
	jednako(next(p.skinovi.posedovani), nil)
	jednako(next(p.skinovi.obuceni), nil)
	jednako(p.brojacCuvar, 0)
	jednako(p.statistika.runde, 0)
	jednako(p.statistika.pobede, 0)
	jednako(p.statistika.uhvatio, 0)
	zaDataStore(p, "novi")
end)

test("v2: stari v1 profil se preseli bez gubitka", function()
	local m = ProfilSema.migriraj(stariProfilV1(), 5000)
	jednako(m.verzija, 3)
	jednako(m.pare, 4321.5)
	jednako(m.ukupnoZaradjeno, 9000)
	jednako(m.brojSlotova, 6)
	jednako(m.gaj["1"].uid, "g1")
	jednako(m.gaj["1"].bound, true)
	jednako(m.gaj["4"].vrsta, "Suva")
	jednako(m.kolekcija.Meseceva.broj, 3)
	jednako(m.kolekcija.Suva.prvi, 200)
	jednako(m.kupljeno.Lamp, true)
	jednako(m.oprema.QuietBoots, true)
	jednako(m.opremljeno.Noge, "QuietBoots")
	jednako(m.dubina.Istok, 1)
	jednako(m.statistika.noci, 7)
	jednako(m.statistika.uhvacen, 2)
	jednako(m.statistika.odbranjeno, 4)
	jednako(m.statistika.prodato, 5)
	jednako(m.poslednjiIzlazak, 1700)
	jednako(m.prviUlazak, 50)
	jednako(m.tutorijal.PrvaJela, true)
	-- nova polja prazna
	jednako(#m.ranac, 0, "ranac iz v1 se ne prima")
	jednako(m.brojMesta, K.MESTA_POCETNO)
	jednako(m.brojacCuvar, 0)
	jednako(m.statistika.runde, 0)
	zaDataStore(m, "v1->v2")
	-- druga migracija (posle čuvanja) ne menja ništa
	local m2 = ProfilSema.migriraj(m, 9999)
	jednako(m2.pare, m.pare)
	jednako(m2.gaj["4"].uid, "g4")
	jednako(m2.prviUlazak, 50)
end)

test("v2: kružni test svih novih polja", function()
	local p = ProfilSema.novi(10)
	p.brojMesta = 5
	table.insert(p.ranac, jela("a", 2, "Jug"))
	table.insert(p.ranac, jela("b", 1, "Zapad"))
	p.mesta["2"] = { jele = { jela("c"), jela("d") }, pocetak = 100, kraj = 400 }
	p.mesta["5"] = { jele = { jela("e", 3), jela("f", 3) }, pocetak = 0, kraj = 50 }
	p.powerupi.SilentStep = { broj = 3, upotrebe = 1 }
	p.powerupi.CrowCall = { broj = 1, upotrebe = 4 }
	p.izabraniPowerup = "CrowCall"
	p.pity.Powerup_Legendary = 12
	p.skinovi.posedovani.NorthLantern = 2
	p.skinovi.obuceni.Fenjer = "NorthLantern"
	p.brojacCuvar = 4
	p.statistika.runde = 9
	p.statistika.pobede = 3
	p.statistika.uhvatio = 6
	zaDataStore(p, "kružni")
	local m = ProfilSema.migriraj(p, 1000)
	jednako(m.brojMesta, 5)
	jednako(#m.ranac, 2)
	jednako(m.ranac[1].biom, "Jug")
	jednako(m.ranac[1].nivo, 2)
	jednako(m.ranac[2].biom, "Zapad")
	jednako(m.mesta["2"].kraj, 400)
	jednako(m.mesta["2"].pocetak, 100)
	jednako(m.mesta["2"].jele[2].id, "d")
	jednako(m.mesta["5"].jele[1].nivo, 3)
	jednako(m.powerupi.SilentStep.broj, 3)
	jednako(m.powerupi.CrowCall.upotrebe, 4)
	jednako(m.izabraniPowerup, "CrowCall")
	jednako(m.pity.Powerup_Legendary, 12)
	jednako(m.skinovi.posedovani.NorthLantern, 2)
	jednako(m.skinovi.obuceni.Fenjer, "NorthLantern")
	jednako(m.brojacCuvar, 4)
	jednako(m.statistika.runde, 9)
	jednako(m.statistika.pobede, 3)
	jednako(m.statistika.uhvatio, 6)
	assert(m.ranac ~= p.ranac and m.ranac[1] ~= p.ranac[1] and m.mesta["2"] ~= p.mesta["2"], "mora biti kopija")
end)

test("v2: popravka loših podataka, nijedna ispravna jela se ne gubi", function()
	local ranac = {}
	for i = 1, 29 do
		table.insert(ranac, jela("r" .. i))
	end
	table.insert(ranac, jela("r1")) -- dupli id
	table.insert(ranac, jela("x", 5)) -- preko 4 zvezdice
	table.insert(ranac, { id = "y", biom = "Mesec", nivo = 1 }) -- nepoznat biom
	table.insert(ranac, jela("z", 1.5)) -- nivo nije ceo broj
	table.insert(ranac, jela("")) -- prazan id
	local m = ProfilSema.migriraj({
		verzija = 3,
		brojMesta = 4,
		ranac = ranac,
		mesta = {
			["1"] = { jele = { jela("m1a"), jela("m1b") }, pocetak = 5, kraj = 10 }, -- ispravno
			["2"] = { jele = { jela("m2a") }, kraj = 10 }, -- samo 1 jela -> nazad u ranac
			["9"] = { jele = { jela("m9a"), jela("m9b") }, kraj = 10 }, -- nije otključano -> u ranac
			["3"] = { jele = { jela("m3a"), jela("m3b") }, kraj = "sutra" }, -- loš kraj -> u ranac
			["1.5"] = "smeće",
		},
		powerupi = {
			Dobar = { broj = 2, upotrebe = 3 },
			Nula = { broj = 0, upotrebe = 1 },
			LosaUpotreba = { broj = 1, upotrebe = -4 },
			[7] = { broj = 1, upotrebe = 1 },
		},
		izabraniPowerup = "Nula",
		pity = { A = 3, B = -2, C = 0 / 0 },
		skinovi = {
			posedovani = { S1 = true, S2 = 2, S3 = 0 },
			obuceni = { Fenjer = "S1", Otisci = "S3", Kapa = "S2", Jakna = "S1" },
		},
		brojacCuvar = -5,
		statistika = { runde = "x", pobede = 2 },
	}, 1)
	jednako(m.brojMesta, 4)
	jednako(m.mesta["1"].kraj, 10)
	jednako(m.mesta["2"], nil)
	jednako(m.mesta["3"], nil)
	jednako(m.mesta["9"], nil)
	jednako(brojKljuceva(m.mesta), 1)
	-- 29 iz ranca + m2a + m9a, m9b + m3a, m3b = 34 (sme preko 30 samo kad se vraća sa mesta)
	jednako(#m.ranac, 34)
	local ids = {}
	for _, j in m.ranac do
		assert(not ids[j.id], "dupli id " .. j.id)
		ids[j.id] = true
	end
	assert(ids.m2a and ids.m9a and ids.m9b and ids.m3a and ids.m3b, "jele sa mesta vraćene")
	assert(not ids.x and not ids.y and not ids.z, "loše jele izbačene")
	jednako(Inventar.imaMestaURancu(m), false)
	jednako(m.powerupi.Dobar.broj, 2)
	jednako(m.powerupi.Nula, nil)
	jednako(m.powerupi.LosaUpotreba.upotrebe, 1)
	jednako(brojKljuceva(m.powerupi), 2)
	jednako(m.izabraniPowerup, nil)
	jednako(m.pity.A, 3)
	jednako(m.pity.B, nil)
	jednako(m.pity.C, nil)
	jednako(m.skinovi.posedovani.S1, 1)
	jednako(m.skinovi.posedovani.S2, 2)
	jednako(m.skinovi.posedovani.S3, nil)
	jednako(m.skinovi.obuceni.Fenjer, "S1")
	jednako(m.skinovi.obuceni.Otisci, nil)
	jednako(m.skinovi.obuceni.Jakna, nil, "nema slota Jakna (izbačen 22.12.)")
	jednako(m.skinovi.obuceni.Kapa, nil)
	jednako(m.brojacCuvar, 0)
	jednako(m.statistika.runde, 0)
	jednako(m.statistika.pobede, 2)
	jednako(ProfilSema.migriraj({ verzija = 3, brojMesta = 99 }, 1).brojMesta, K.MESTA_MAX)
	jednako(ProfilSema.migriraj({ verzija = 3, brojMesta = 0 }, 1).brojMesta, K.MESTA_POCETNO)
	zaDataStore(m, "popravka")
end)

test("v3: 12 jela postaje 4, ništa se ne gubi", function()
	local function stara(id: string, vrsta: string, biom: string, nivo: number): any
		return { id = id, vrsta = vrsta, biom = biom, nivo = nivo }
	end
	local m = ProfilSema.migriraj({
		verzija = 2,
		ranac = { stara("a", "Tragac", "Sever", 1), stara("b", "Skin", "Sever", 1), stara("c", "Cuvar", "Jug", 7) },
		mesta = {
			["1"] = { jele = { stara("d", "Cuvar", "Jug", 2), stara("e", "Cuvar", "Zapad", 2) }, pocetak = 5, kraj = 90 },
			["2"] = { jele = { stara("f", "Skin", "Istok", 4), stara("g", "Skin", "Istok", 4) }, pocetak = 5, kraj = 90 },
		},
		pity = { Powerup_Tragac_Rare = 3, Powerup_Cuvar_Rare = 7, Powerup_Tragac_Sever_Legendary = 40, Skin_Mythic = 99 },
	}, 1)
	jednako(m.verzija, 3)
	jednako(#m.ranac, 5)
	for _, j in m.ranac do
		jednako((j :: any).vrsta, nil)
		assert(j.nivo <= 4)
	end
	jednako(Inventar.mozeNaMesto(m, "a", "b"), true, "iste jele se sad spajaju")
	jednako(m.mesta["1"].kraj, 90, "započeto spajanje se završava")
	jednako(m.mesta["2"], nil, "par od 4 zvezdice se vraća u ranac")
	jednako(m.pity.Jela_Rare, 7)
	jednako(m.pity.Jela_Sever_Legendary, 40)
	jednako(brojKljuceva(m.pity), 2)
	zaDataStore(m, "v2->v3")
	local m2 = ProfilSema.migriraj(m, 2)
	jednako(#m2.ranac, 5)
	jednako(m2.pity.Jela_Rare, 7)
end)

test("v2: ranac", function()
	local p = ProfilSema.novi(1)
	jednako(Inventar.novaJela("a", "Zmaj", 1), nil)
	jednako(Inventar.novaJela("a", "Sever", 0), nil)
	jednako(Inventar.novaJela("a", "Sever", K.NIVO_MAX + 1), nil)
	jednako(Inventar.novaJela(string.rep("a", K.ID_MAX_DUZINA + 1), "Sever", 1), nil)
	local ok, razlog = Inventar.dodajJelu(p, jela("los", 1, "Zmaj"))
	jednako(ok, false)
	jednako(razlog, "LosaJela")
	for i = 1, K.RANAC_MAX do
		jednako(Inventar.dodajJelu(p, Inventar.novaJela("j" .. i, "Istok", 1) :: any), true)
	end
	jednako(Inventar.slobodnoURancu(p), 0)
	ok, razlog = Inventar.dodajJelu(p, jela("visak"))
	jednako(ok, false)
	jednako(razlog, "RanacPun")
	local j = Inventar.ukloniJelu(p, "j5")
	jednako((j :: any).id, "j5")
	jednako(Inventar.ukloniJelu(p, "j5"), nil)
	jednako(#p.ranac, K.RANAC_MAX - 1)
	ok, razlog = Inventar.dodajJelu(p, jela("j6"))
	jednako(razlog, "DupliId")
	jednako(Inventar.dodajJelu(p, jela("j5")), true)
	local nadjena, i = Inventar.nadjiJelu(p, "j5")
	jednako((nadjena :: any).id, "j5")
	jednako(i, K.RANAC_MAX)
	-- dodata jela je kopija (spoljna tabela ne menja ranac)
	local spolja = jela("kopija")
	Inventar.ukloniJelu(p, "j1")
	Inventar.dodajJelu(p, spolja)
	spolja.nivo = 99
	jednako((Inventar.nadjiJelu(p, "kopija") :: any).nivo, 1)
end)

test("v2: mesta za spajanje (offline gotovo)", function()
	local p = ProfilSema.novi(1)
	Inventar.dodajJelu(p, jela("a", 2))
	Inventar.dodajJelu(p, jela("b", 2))
	Inventar.dodajJelu(p, jela("c", 1))
	Inventar.dodajJelu(p, jela("d", 2, "Jug"))
	jednako(Inventar.slobodnoMesto(p), 1)
	jednako(Inventar.mestoSlobodno(p, 4), false, "mesto 4 nije otključano")
	jednako(Inventar.mestoSlobodno(p, 0), false)
	local ok, razlog = Inventar.mozeNaMesto(p, "a", "c")
	jednako(razlog, "RazniNivoi")
	ok, razlog = Inventar.mozeNaMesto(p, "a", "d")
	jednako(razlog, "RazniBiomi")
	ok, razlog = Inventar.mozeNaMesto(p, "a", "a")
	jednako(razlog, "IstaJela")
	ok, razlog = Inventar.mozeNaMesto(p, "a", "nema")
	jednako(razlog, "NemaJele")
	ok, razlog = Inventar.staviNaMesto(p, 2, "a", "b", 1000, 600)
	jednako(ok, true)
	jednako(#p.ranac, 2)
	jednako(Inventar.nadjiJelu(p, "a"), nil)
	jednako(Inventar.mestoSlobodno(p, 2), false)
	jednako(Inventar.slobodnoMesto(p), 1)
	ok, razlog = Inventar.staviNaMesto(p, 2, "c", "d", 1000, 1)
	jednako(razlog, "MestoZauzeto")
	jednako(Inventar.gotovo(p, 2, 1599), false)
	jednako(Inventar.preostalo(p, 2, 1599), 1)
	-- igrač izašao i vratio se posle sat vremena: gotovo bez ikakvog tajmera na serveru
	local sacuvan = ProfilSema.migriraj(p, 1700)
	jednako(Inventar.gotovo(sacuvan, 2, 1000 + 3600), true)
	jednako(Inventar.preostalo(sacuvan, 2, 5000), 0)
	jednako(Inventar.gotovo(sacuvan, 1, 99999), false, "prazno mesto nije gotovo")
	local skinute = Inventar.isprazniMesto(sacuvan, 2) :: any
	jednako(#skinute, 2)
	jednako(skinute[1].id, "a")
	jednako(Inventar.isprazniMesto(sacuvan, 2), nil)
	jednako(Inventar.mestoSlobodno(sacuvan, 2), true)
	-- nadogradnja 3 -> 10
	for _ = K.MESTA_POCETNO + 1, K.MESTA_MAX do
		jednako(Inventar.otkljucajMesto(p), true)
	end
	jednako(p.brojMesta, K.MESTA_MAX)
	jednako(Inventar.otkljucajMesto(p), false)
	jednako(Inventar.mestoSlobodno(p, 10), true)
	ok, razlog = Inventar.staviNaMesto(p, 3, "c", "c", 0, 0 / 0)
	jednako(razlog, "LoseTrajanje")
end)

test("v2: powerupi (stak, upotrebe, izbor za rundu)", function()
	local p = ProfilSema.novi(1)
	jednako(Inventar.dodajPowerup(p, "Pet", 3, 2), true) -- 2 komada po 3 upotrebe
	jednako(Inventar.dodajPowerup(p, "Pet", 3), true)
	jednako(Inventar.brojPowerupa(p, "Pet"), 3)
	jednako(Inventar.dodajPowerup(p, "Los", 0), false)
	jednako(Inventar.dodajPowerup(p, "Los", 1, 0), false)
	jednako(Inventar.dodajPowerup(p, "", 1), false)
	jednako(Inventar.dodajPowerup(p, "Pet", 3, K.POWERUP_MAX_STAK), false, "preko max staka")
	jednako(Inventar.izaberiPowerup(p, "Nema"), false)
	jednako(Inventar.izaberiPowerup(p, "Pet"), true)
	jednako(p.izabraniPowerup, "Pet")
	-- 3 pritiska troše 1 komad
	Inventar.upotrebiPowerup(p, "Pet", 3)
	Inventar.upotrebiPowerup(p, "Pet", 3)
	jednako(Inventar.brojPowerupa(p, "Pet"), 3)
	jednako(p.powerupi.Pet.upotrebe, 1)
	Inventar.upotrebiPowerup(p, "Pet", 3)
	jednako(Inventar.brojPowerupa(p, "Pet"), 2)
	jednako(p.powerupi.Pet.upotrebe, 3)
	-- pasivni: ceo komad na kraju runde
	jednako(Inventar.potrosiKomad(p, "Pet", 3), true)
	jednako(Inventar.brojPowerupa(p, "Pet"), 1)
	jednako(Inventar.potrosiKomad(p, "Pet", 3), true)
	jednako(Inventar.brojPowerupa(p, "Pet"), 0)
	jednako(p.powerupi.Pet, nil)
	jednako(p.izabraniPowerup, nil, "izbor se skida kad nestane")
	jednako(Inventar.upotrebiPowerup(p, "Pet", 3), false)
	jednako(Inventar.izaberiPowerup(p, nil), true)
end)

test("v2: kupovina skina novčićima", function()
	local p = ProfilSema.novi(0)
	p.novcici = 120
	local ok, razlog = Inventar.kupiSkin(p, "CrowTracks", "Otisci", 50)
	jednako(ok, true)
	jednako(p.novcici, 70)
	jednako(p.skinovi.obuceni.Otisci, "CrowTracks")
	ok, razlog = Inventar.kupiSkin(p, "CrowTracks", "Otisci", 50)
	jednako(ok, false)
	jednako(razlog, "Imas")
	ok, razlog = Inventar.kupiSkin(p, "BirchBarkPack", "Ranac", 150)
	jednako(razlog, "NemaNovcica")
	for _, cena in { 0, -5, 0 / 0 } do
		ok, razlog = Inventar.kupiSkin(p, "BirchBarkPack", "Ranac", cena)
		jednako(razlog, "Zahtev")
	end
	ok, razlog = Inventar.kupiSkin(p, "BirchBarkPack", "Kapa", 10)
	jednako(razlog, "Zahtev")
	jednako(p.novcici, 70)
	jednako(Inventar.imaSkin(p, "BirchBarkPack"), false)
end)

test("v2: pity i skinovi", function()
	local p = ProfilSema.novi(1)
	jednako(Inventar.pity(p, "Skin_Mythic"), 0)
	jednako(Inventar.povecajPity(p, "Skin_Mythic"), 1)
	jednako(Inventar.povecajPity(p, "Skin_Mythic", 2), 3, "duplikat puni duplo")
	Inventar.resetujPity(p, "Skin_Mythic")
	jednako(Inventar.pity(p, "Skin_Mythic"), 0)
	jednako(Inventar.obuci(p, "Fenjer", "NorthLantern"), false, "ne poseduje")
	jednako(Inventar.dodajSkin(p, "NorthLantern"), true)
	jednako(Inventar.dodajSkin(p, "NorthLantern"), false, "duplikat")
	jednako(p.skinovi.posedovani.NorthLantern, 2)
	jednako(Inventar.imaSkin(p, "NorthLantern"), true)
	jednako(Inventar.obuci(p, "Kapa", "NorthLantern"), false, "nema slota Kapa (izbačen 21.12.)")
	jednako(Inventar.obuci(p, "Fenjer", "NorthLantern"), true)
	jednako(p.skinovi.obuceni.Fenjer, "NorthLantern")
	jednako(Inventar.obuci(p, "Fenjer", nil), true)
	jednako(p.skinovi.obuceni.Fenjer, nil)
end)

test("v2: pregled za klijenta ima nova polja, bez brojacCuvar, kopija", function()
	local p = ProfilSema.novi(1)
	Inventar.dodajJelu(p, jela("a"))
	p.brojacCuvar = 3
	Inventar.dodajPowerup(p, "Pet", 1)
	local pr = ProfilSema.pregled(p) :: any
	jednako(pr.ranac[1].id, "a")
	jednako(pr.brojMesta, K.MESTA_POCETNO)
	jednako(pr.powerupi.Pet.broj, 1)
	jednako(pr.brojacCuvar, nil)
	pr.ranac[1].nivo = 9
	jednako(p.ranac[1].nivo, 1)
end)

print(("Testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
