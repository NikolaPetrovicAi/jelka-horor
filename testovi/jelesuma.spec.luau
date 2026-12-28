-- Unit testovi: jele u rundi (KonfigSuma, Raspored) + Biomi.samoTest. Pokreni: python3 testovi/pokreni_jelesuma.py
local K = require("./KonfigSuma")
local Raspored = require("./Raspored")
local Biomi = require("./Biomi")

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

-- deterministički rng (LCG), da testovi uvek daju isto
local function noviRng(seme: number): () -> number
	local s = seme
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end
local function zbir(t: { number }): number
	local z = 0
	for _, x in t do
		z += x
	end
	return z
end

test("Biomi.samoTest: Luau isto kao Python referenca", function()
	local tacno, ukupno = Biomi.samoTest()
	jednako(tacno, ukupno, "samoTest")
end)

test("9 tragača = 36 + 18 + 18 + 14 = 86 jela; malo igrača = bar 48", function()
	local t = Raspored.talasi(9)
	jednako(#t, 4)
	jednako(t[1], 36)
	jednako(t[2], 18)
	jednako(t[3], 18)
	jednako(t[4], 14)
	jednako(K.NAJMANJE, 48)
	for n = 0, 12 do
		assert(zbir(Raspored.talasi(n)) >= K.NAJMANJE, "najmanje, tragača " .. n)
	end
	jednako(zbir(Raspored.talasi(1)), K.NAJMANJE)
end)

test("mesta: zbir jela tačan, zone po talasu, oko 40 % u paru", function()
	local rng = noviRng(4)
	for talas = 1, #K.TALASI do
		for broj = 1, 20 do
			local po = { 0, 0, 0 }
			local uParu = 0
			for _, m in Raspored.mesta(broj, talas, rng) do
				po[m.zona] += m.broj
				if m.broj == 2 then
					uParu += 2
				end
			end
			jednako(zbir(po), broj, "zbir")
			for zona, u in K.TALASI[talas].zone do
				assert(math.abs(po[zona] - broj * u) < 1.0001, ("talas %d broj %d zona %d: %d"):format(talas, broj, zona, po[zona]))
			end
			assert(math.abs(uParu - broj * K.UDEO_U_PARU) <= 2, "parovi " .. uParu .. "/" .. broj)
		end
	end
end)

test("vrste u rundi od 86: oko 40 / 35 / 25, skin češći duboko", function()
	local rng = noviRng(8)
	local b = { Tragac = 0, Cuvar = 0, Skin = 0 }
	local n = 0
	for _ = 1, 600 do
		for talas, broj in Raspored.talasi(9) do
			for _, m in Raspored.mesta(broj, talas, rng) do
				for _ = 1, m.broj do
					b[Raspored.vrsta(m.zona, rng)] += 1
					n += 1
				end
			end
		end
	end
	print(("  vrste: Tragac %.1f%%  Cuvar %.1f%%  Skin %.1f%%"):format(b.Tragac / n * 100, b.Cuvar / n * 100, b.Skin / n * 100))
	assert(math.abs(b.Tragac / n - 0.4) < 0.03, "Tragac")
	assert(math.abs(b.Cuvar / n - 0.35) < 0.03, "Cuvar")
	assert(math.abs(b.Skin / n - 0.25) < 0.03, "Skin")
	assert(K.SKIN_PO_ZONI[3] > K.SKIN_PO_ZONI[1])
end)

test("tačke: u svom prstenu, bar 120 studova od ulaza, većinom u svom biomu", function()
	local rng = noviRng(3)
	for biom in K.UGAO_BIOMA do
		for zona = 1, 3 do
			local uBiomu = 0
			for _ = 1, 400 do
				local x, z = Raspored.tacka(biom, zona, rng)
				local r = math.sqrt(x * x + z * z)
				assert(r >= K.ZONE[zona][1] - 0.01 and r <= K.ZONE[zona][2] + 0.01, "r " .. r)
				assert(r >= 380 + 120 - 0.01, "preblizu ulaza")
				if Biomi.biom(x, z) == biom then
					uBiomu += 1
				end
			end
			assert(uBiomu > 260, ("%s zona %d: u biomu samo %d/400"):format(biom, zona, uBiomu))
		end
	end
end)

test("kodIgraca: 60-110 studova od igrača i u zoni bioma", function()
	local rng = noviRng(5)
	jednako(Raspored.zona("Sever", 0, -600), 1)
	jednako(Raspored.zona("Zapad", -1200, 100), 3)
	jednako(Raspored.zona("Jug", 100, 900), 2)
	jednako(Raspored.zona("Jug", 0, -900), nil)
	jednako(Raspored.zona("Istok", 100, 0), nil) -- plac
	local nadjeno = 0
	for _ = 1, 400 do
		local x, z, zona = Raspored.kodIgraca("Jug", 0, 520, rng)
		if x and z then
			nadjeno += 1
			local d = math.sqrt(x * x + (z - 520) ^ 2)
			assert(d >= 59.9 and d <= 110.1, "d " .. d)
			jednako(zona, Raspored.zona("Jug", x, z))
		end
	end
	assert(nadjeno > 100, "nadjeno " .. nadjeno)
end)

test("86 jela staje na razmak od 60 studova", function()
	local rng = noviRng(12)
	local tacke = {}
	for talas, broj in Raspored.talasi(9) do
		for _, m in Raspored.mesta(broj, talas, rng) do
			local nadjeno = false
			for _ = 1, K.POKUSAJA do
				local x, z = Raspored.tacka("Zapad", m.zona, rng)
				if Raspored.dovoljnoDaleko(x, z, tacke, K.MIN_RAZMAK) then
					table.insert(tacke, { x = x, z = z })
					nadjeno = true
					break
				end
			end
			assert(nadjeno, "nema mesta")
		end
	end
end)

print(("JeleSuma testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
