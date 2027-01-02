-- Unit testovi: TillDawn/Cuvar (CuvarLogika). Pokreni: python3 testovi/pokreni_cuvar.py <luau>
local K = require("./KonfigCuvara")
local L = require("./CuvarLogika")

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
		error((poruka or "") .. " ocekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end

-- čuvar u (0,0,0) gleda ka -Z
local C = { x = 0, y = 0, z = 0, lookX = 0, lookZ = -1 }

test("zgrabi: najbliži ispred u dometu", function()
	local i = L.izaberiMetu(C, {
		{ x = 0, y = 0, z = -6, aktivan = true },
		{ x = 0, y = 0, z = -3, aktivan = true },
	}, K)
	jednako(i, 2)
end)

test("zgrabi: iza leđa ne", function()
	jednako(L.izaberiMetu(C, { { x = 0, y = 0, z = 4, aktivan = true } }, K), nil)
end)

test("zgrabi: pod nogama (< 2) i iza leđa da", function()
	jednako(L.izaberiMetu(C, { { x = 0, y = 0, z = 1.5, aktivan = true } }, K), 1)
end)

test("zgrabi: van dometa ne (sa tolerancijom)", function()
	local d = K.ZGRABI_DOMET + K.ZGRABI_TOLERANCIJA + 0.5
	jednako(L.izaberiMetu(C, { { x = 0, y = 0, z = -d, aktivan = true } }, K), nil)
	jednako(L.izaberiMetu(C, { { x = 0, y = 0, z = -(K.ZGRABI_DOMET + 1), aktivan = true } }, K), 1)
end)

test("zgrabi: oboren (nije aktivan) se ne hvata", function()
	jednako(L.izaberiMetu(C, { { x = 0, y = 0, z = -3, aktivan = false } }, K), nil)
end)

test("zgrabi: previsoko ne", function()
	jednako(L.izaberiMetu(C, { { x = 0, y = K.ZGRABI_VISINA + 1, z = -3, aktivan = true } }, K), nil)
end)

test("zgrabi: sa strane van ugla ne", function()
	jednako(L.izaberiMetu(C, { { x = 5, y = 0, z = 0.5, aktivan = true } }, K), nil)
	jednako(L.izaberiMetu(C, { { x = 4, y = 0, z = -4, aktivan = true } }, K), 1) -- 45°
end)

test("animacija: stoji, hod, trk, šunjanje", function()
	jednako((L.animacija(0, false, K)), "Osluskivanje")
	jednako((L.animacija(5, false, K)), "Hod")
	jednako((L.animacija(13, false, K)), "Trk")
	jednako((L.animacija(6, true, K)), "Sunjanje")
	local _, b = L.animacija(100, false, K)
	jednako(b, K.ANIM_BRZINA_MAX)
end)

test("talas: raste, bledi, nestane", function()
	local r1, p1 = L.talasPoluprecnik(1, 0.05, K)
	local r2, p2 = L.talasPoluprecnik(1, K.TALAS_RAST, K)
	assert(r1 and r2 and p1 and p2)
	assert(r2 > r1, "raste")
	assert(math.abs(r2 - K.TALAS_MAX) < 1e-6, "pun poluprečnik")
	assert(p2 > p1, "bledi")
	jednako((L.talasPoluprecnik(1, K.TALAS_TRAJANJE, K)), nil)
	local rt = L.talasPoluprecnik(0, K.TALAS_RAST, K)
	assert(rt and math.abs(rt - K.TALAS_MIN) < 1e-6, "tih = mali")
end)

test("obris: bliže jasnije", function()
	assert(L.providnostObrisa(0, 100, K) < L.providnostObrisa(50, 100, K))
	assert(math.abs(L.providnostObrisa(100, 100, K) - 1) < 1e-9, "na granici nestane")
end)

test("obrisi: najbliži, granica je prvi izostavljeni", function()
	local lista = { { d = 30 }, { d = 10 }, { d = 200 }, { d = 20 } }
	jednako(L.izaberiObrise(lista, 2, 100), 30)
	jednako(#lista, 2)
	jednako(lista[1].d, 10)
	jednako(lista[2].d, 20)
	local malo = { { d = 5 }, { d = 150 } }
	jednako(L.izaberiObrise(malo, 10, 100), 100)
	jednako(#malo, 1)
	jednako(L.izaberiObrise({}, 10, 100), 100)
end)

test("obrisi: samo u vidnom polju", function()
	local pola = math.rad(50)
	assert(L.uVidnomPolju(0, -50, 0, -1, pola, 3), "ispred")
	assert(not L.uVidnomPolju(0, 50, 0, -1, pola, 3), "iza")
	assert(not L.uVidnomPolju(50, -10, 0, -1, pola, 3), "sa strane")
	assert(L.uVidnomPolju(50, -40, 0, -1, pola, 8), "krošnja viri u ekran")
	assert(L.uVidnomPolju(0, 50, 0, -0.1, pola, 3), "gleda dole")
end)

test("tlo: čvor stalan, u svom polju; ivica nestaje", function()
	for ix = -30, 30, 7 do
		for iz = -30, 30, 5 do
			local x, z = L.cvorTla(ix, iz, 7)
			local x2, z2 = L.cvorTla(ix, iz, 7)
			assert(x == x2 and z == z2)
			assert(x >= ix * 7 and x <= (ix + 1) * 7 and z >= iz * 7 and z <= (iz + 1) * 7)
		end
	end
	assert(math.abs(L.providnostTla(75, 75, K) - 1) < 1e-9)
	jednako(L.providnostTla(0, 75, K), K.TLO_PROVIDNOST)
end)

test("okret glave: mirno ne naginje, okret nagne pa se sam ispravi", function()
	local O = K.KAMERA
	jednako(L.okretCilj(O.PRAG, O), 0)
	jednako(L.okretCilj(O.PUN * 2, O), 1)
	jednako(L.okretCilj(-O.PUN, O), -1)
	for _, dt in { 1 / 240, 1 / 60, 1 / 15, 0.1 } do
		local x, v, naj, najmanje, t = 0, 0, 0, 0, 0
		while t < 2 do
			x, v = L.opruga(x, v, if t < 0.3 then 1 else 0, O.OPRUGA, O.PRIGUSENJE, dt)
			naj, najmanje = math.max(naj, x), math.min(najmanje, x)
			t += dt
		end
		assert(naj > 0.5 and naj <= 1.05, "nagne se: " .. naj)
		assert(najmanje > -0.1, "ne ljulja se nazad: " .. najmanje)
		assert(math.abs(x) < 0.01, "ispravi se: " .. x)
	end
end)

test("korak: propadne i vrati se bez skoka", function()
	assert(math.abs(L.udarKoraka(0)) < 1e-9 and math.abs(L.udarKoraka(1)) < 1e-9)
	assert(math.abs(L.udarKoraka(0.12) - 1) < 1e-9)
	local pre = 0
	for i = 1, 100 do
		local u = L.udarKoraka(i / 100)
		assert(u >= 0 and u <= 1 and math.abs(u - pre) < 0.15)
		pre = u
	end
end)

test("sečenje kod kamere", function()
	local a, b = L.preseciKodKamere(-5, -10, 0.1)
	jednako(a, 0)
	jednako(b, 1)
	jednako((L.preseciKodKamere(5, 10, 0.1)), nil)
	local t1, t2 = L.preseciKodKamere(-10, 10, 0.1)
	jednako(t1, 0)
	assert(t2 and math.abs(t2 - 0.495) < 1e-9)
	local u1, u2 = L.preseciKodKamere(10, -10, 0.1)
	assert(u1 and math.abs(u1 - 0.505) < 1e-9)
	jednako(u2, 1)
end)

test("slušanje: tek posle 2 s mira, prestaje čim krene ili je ometen", function()
	local p = L.pomocNova(0)
	jednako((L.pomocKorak(p, 0, false, 0, K, 1, 0, false)), false)
	jednako((L.pomocKorak(p, 0.3, false, K.SLUSA_POSLE - 0.1, K, 1, 0, false)), false)
	jednako((L.pomocKorak(p, 0, false, K.SLUSA_POSLE, K, 1, 0, false)), true)
	jednako((L.pomocKorak(p, 12, false, K.SLUSA_POSLE + 0.1, K, 1, 0, false)), false)
	jednako((L.pomocKorak(p, 0, false, 5, K, 1, 0, false)), false)
	jednako((L.pomocKorak(p, 0, true, 8, K, 1, 0, false)), false)
	jednako((L.pomocKorak(p, 0, false, 9, K, 1, 0, false)), false)
	jednako((L.pomocKorak(p, 0, false, 9 + K.SLUSA_POSLE, K, 1, 0, false)), true)
end)

test("trag: na svakih tragPauza s; svež zvuk ga odloži najviše TRAG_KASNI", function()
	local pauza = L.tragPauza(3, K)
	local function trag(tisinaOd: number, sada: number): boolean
		local p = L.pomocNova(0)
		p.tisinaOd = tisinaOd
		p.javljeno = true
		local _, t = L.pomocKorak(p, 12, false, sada, K, 3, 0, true)
		return t
	end
	jednako(trag(0, pauza - 0.1), false)
	jednako(trag(0, pauza), true)
	jednako(trag(pauza - 1, pauza), false)
	jednako(trag(pauza - 1, pauza - 1 + K.TRAG_TISINA), true)
	jednako(trag(pauza + K.TRAG_KASNI, pauza + K.TRAG_KASNI), true)
end)

test("trag: manje tragača = duže čekanje, do najmanjeg", function()
	jednako(L.tragPauza(1, K), K.TRAG_PAUZA)
	assert(L.tragPauza(2, K) > L.tragPauza(5, K) and L.tragPauza(5, K) > L.tragPauza(9, K))
	jednako(L.tragPauza(50, K), K.TRAG_NAJMANJE)
end)

test("malo tragača na početku runde: ređi znak i juriš, šunjanje ih još odloži", function()
	for n = 1, 3 do
		jednako(L.tragPauza(1, K, n), K.TRAG_MALO[n])
		jednako(L.juriHladjenje(1, K.JURI, n), K.JURI.HLADJENJE_MALO[n])
		assert(L.tragPauza(n, K, n) > L.tragPauza(n, K) and L.juriHladjenje(n, K.JURI, n) > L.juriHladjenje(n, K.JURI))
	end
	-- runda sa 5 u kojoj je ostalo dvoje nije "malo igrača"
	jednako(L.tragPauza(2, K, 5), L.tragPauza(2, K))
	jednako(L.juriHladjenje(2, K.JURI, 5), L.juriHladjenje(2, K.JURI))
	assert(L.juriPrvi(K.JURI, 2) > L.juriPrvi(K.JURI, 5))
	local p = L.pomocNova(0)
	L.tragUspori(p, 10, true, K, 2)
	jednako(p.tragOd, 10 * (1 - K.TRAG_SUNJANJE))
	L.tragUspori(p, 10, false, K, 2)
	L.tragUspori(p, 10, true, K, 5)
	jednako(p.tragOd, 10 * (1 - K.TRAG_SUNJANJE))
end)

test("juriš nije spreman tek pred sam kraj runde", function()
	local J = K.JURI
	jednako(L.juriSpremno(20, 55, 180, J), 75)
	jednako(L.juriSpremno(120, 55, 180, J), 180 - J.POSLEDNJI)
	jednako(L.juriSpremno(140, 55, 180, J), 195) -- posle kraja: ne dobija još jedan
	jednako(L.juriSpremno(150, 20, 180, J), 170) -- već je u poslednjim sekundama
	jednako(L.juriSpremno(1000, 55, 0, J), 1055) -- proba bez runde
end)

test("trag stiže tek kad se juriš otključa, i to odmah", function()
	local p = L.pomocNova(0)
	local function trag(sada: number, moze: boolean): boolean
		local _, t = L.pomocKorak(p, 12, false, sada, K, 2, 2, moze)
		return t
	end
	jednako(trag(100, false), false)
	p.tisinaOd = 101 -- i kad je upravo nešto čuo
	jednako(trag(101, true), true)
	p.tragOd, p.javljeno = 101, true
	jednako(trag(102, true), false)
	jednako(trag(101 + L.tragPauza(2, K, 2), true), true) -- nije ga iskoristio: opet posle pauze
	jednako(trag(200, false), false)
	jednako(trag(201, true), true) -- sledeće otključavanje
end)

test("trag nikad nije tačno na tragaču", function()
	for _ = 1, 200 do
		local x, z = L.tragOko(100, -50, math.random, K)
		local d = math.sqrt((x - 100) ^ 2 + (z + 50) ^ 2)
		assert(d >= K.TRAG_MIN - 1e-6 and d <= K.TRAG_MAX + 1e-6, "daljina " .. d)
	end
end)

test("znak van vidnog polja stoji uz ivicu", function()
	local x, y = L.uzIvicu(500, 300, false, 1000, 600, 70)
	assert(x == 500 and y == 300)
	x, y = L.uzIvicu(9000, 300, false, 1000, 600, 70)
	assert(math.abs(x - 930) < 1e-6 and math.abs(y - 300) < 1e-6)
	x, y = L.uzIvicu(450, 300, true, 1000, 600, 70) -- iza, malo levo
	assert(math.abs(x - 70) < 1e-6, "levo " .. x)
	x, y = L.uzIvicu(500, 300, true, 1000, 600, 70) -- tačno iza
	assert(y == 530, "dole " .. y)
end)

test("juriš: trajanje, hlađenje i ubrzanje", function()
	local J = K.JURI
	jednako(L.juriTrajanje(50, J), J.NAJKRACE)
	jednako(L.juriTrajanje(5000, J), J.NAJDUZE)
	jednako(L.juriHladjenje(1, J), J.HLADJENJE)
	assert(L.juriHladjenje(9, J) < L.juriHladjenje(2, J) and L.juriHladjenje(50, J) == J.HLADJENJE_NAJMANJE)
	jednako(L.juriDeo(-1), 0)
	jednako(L.juriDeo(2), 1)
	local pre = 0
	for i = 1, 100 do
		local d = L.juriDeo(i / 100)
		assert(d > pre and d - pre < 0.02, "skok na " .. i)
		pre = d
	end
	assert(math.abs(L.juriDeo(0.5) - 0.5) < 1e-9)
end)

test("putanja juriša ne ide kroz brdo i drži krajeve", function()
	local v = L.uglacaj({ 0, 0, 0, 30, 0, 0, 5 })
	assert(v[1] == 0 and v[7] == 5)
	assert(v[4] >= 20, "vrh " .. v[4])
end)

test("mapa: gore je dalje od baze, desno u smeru kazaljke, i nazad ista tačka", function()
	local OSE = { Sever = { 0, -1 }, Istok = { 1, 0 }, Jug = { 0, 1 }, Zapad = { -1, 0 } }
	local u, v = L.naMapu(OSE.Sever, 300, -1000, K.MAPA) -- severoistok
	assert(u > 0.5 and v < 0.5)
	u = L.naMapu(OSE.Istok, 1000, 300, K.MAPA) -- istok pa ka jugu
	assert(u > 0.5)
	for biom, osa in OSE do
		local x0, z0 = osa[1] * 900 + 120, osa[2] * 900 - 75
		jednako(L.osaBioma(x0, z0, OSE), biom)
		local a, b = L.naMapu(osa, x0, z0, K.MAPA)
		local x, z = L.saMape(osa, a, b, K.MAPA)
		assert(math.abs(x - x0) < 1e-6 and math.abs(z - z0) < 1e-6, biom)
	end
end)

print(("Cuvar: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
