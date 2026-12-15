-- Unit testovi: JeleSuma (KonfigSuma, Raspored) + Biomi.samoTest. Pokreni: python3 testovi/pokreni_jelesuma.py
local KonfigJela = require("./KonfigJela")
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

local function brojanje(biom, pojas, jeDan, n, opcije)
	local rng = noviRng(7)
	local b: { [string]: number } = {}
	for _ = 1, n do
		local id = Raspored.izaberiVrstu(biom, pojas, jeDan, rng, opcije)
		if id then
			b[id] = (b[id] or 0) + 1
		end
	end
	return b
end

test("Biomi.samoTest: Luau isto kao Python referenca", function()
	local tacno, ukupno = Biomi.samoTest()
	jednako(tacno, ukupno, "samoTest")
end)

test("sever danju: samo vrste severa i svih bioma, bez noćnih", function()
	for pojas = 1, 3 do
		for _, t in Raspored.tezineVrsta("Sever", pojas, true) do
			local v = KonfigJela.VRSTE[t.id]
			assert(#v.biomi == 0 or table.find(v.biomi, "Sever"), t.id .. " nije sa severa")
			assert(v.doba ~= "Noc", t.id .. " je noćna")
			assert(not v.lavirint, t.id .. " je iz lavirinta")
		end
	end
end)

test("sever noću: Shadow Fir samo u Duboko, Haunted od Šume, bez Sugar Fir", function()
	local function ima(pojas, id)
		for _, t in Raspored.tezineVrsta("Sever", pojas, false) do
			if t.id == id then
				return true
			end
		end
		return false
	end
	assert(not ima(2, "Senka") and ima(3, "Senka"), "Senka")
	assert(not ima(1, "Ukleta") and ima(2, "Ukleta"), "Ukleta")
	assert(not ima(3, "Slatkis"), "Slatkis noću")
end)

test("Galaxy Fir samo na Zvezdanoj čistini", function()
	for _, t in Raspored.tezineVrsta("Sever", 3, false) do
		assert(t.id ~= "Galaksija", "Galaksija van čistine")
	end
	local ima = false
	for _, t in Raspored.tezineVrsta("Sever", 3, false, { zona = "ZvezdanaCistina" }) do
		ima = ima or t.id == "Galaksija"
	end
	assert(ima, "Galaksija na čistini")
end)

test("Elder Fir: samo Duboko, i ne kad već postoji jedna", function()
	local function ima(pojas, opc)
		for _, t in Raspored.tezineVrsta("Sever", pojas, true, opc) do
			if t.id == "Prastara" then
				return true
			end
		end
		return false
	end
	assert(not ima(2, nil), "pojas 2")
	assert(ima(3, nil), "pojas 3")
	assert(not ima(3, { brojPoVrsti = { Prastara = 1 } }), "max 1")
end)

test("udeo običnih u Ivici danju = 0.55 / (0.55 + 0.25), dublje noću manje običnih", function()
	local n = 20000
	local b = brojanje("Sever", 1, true, n)
	local obicne = (b.Blatnjava or 0) + (b.Suva or 0) + (b.Snezna or 0)
	local udeo = obicne / n
	assert(udeo > 0.66 and udeo < 0.72, "udeo običnih " .. udeo)
	local b3 = brojanje("Sever", 3, false, n)
	local obicne3 = (b3.Blatnjava or 0) + (b3.Suva or 0) + (b3.Snezna or 0)
	assert(obicne3 < obicne, "dublje noću manje običnih")
end)

test("tačke u pojasu su u sektoru i prstenu, i većinom u biomu", function()
	local rng = noviRng(3)
	for pojas = 1, 3 do
		local p = KonfigJela.POJASI[pojas]
		local uBiomu = 0
		for _ = 1, 400 do
			local x, z = Raspored.tackaUPojasu("Sever", pojas, rng)
			local r = math.sqrt(x * x + z * z)
			assert(r >= p.od - 0.01 and r <= p["do"] + 0.01, "r " .. r)
			assert(z < 0, "sever je -Z")
			assert(KonfigJela.pojasZaDaljinu(r) == pojas or r >= p["do"] - 0.01, "pojas")
			local _, wS = Biomi.tezine(x, z)
			if wS >= K.MIN_TEZINA_BIOMA then
				uBiomu += 1
			end
		end
		assert(uBiomu > 300, "premalo tačaka u biomu (" .. uBiomu .. "/400) pojas " .. pojas)
	end
end)

test("Zvezdana čistina je u Biomi zoni ZvezdanaCistina i u pojasu 3", function()
	local m = K.MESTA.ZvezdanaCistina
	local rng = noviRng(11)
	for _ = 1, 50 do
		local x, z = Raspored.tackaUMestu(m, rng)
		jednako(Biomi.uTacki(x, z).zona, "ZvezdanaCistina", "zona")
		jednako(KonfigJela.pojasZaDaljinu(math.sqrt(x * x + z * z)), m.pojas, "pojas")
	end
end)

test("ciljani broj: noć i igrači povećavaju, ima gornju granicu", function()
	jednako(Raspored.ciljaniBroj(1, true, 1), K.BROJ_PO_POJASU[1])
	assert(Raspored.ciljaniBroj(1, false, 1) > Raspored.ciljaniBroj(1, true, 1), "noć")
	assert(Raspored.ciljaniBroj(1, true, 4) > Raspored.ciljaniBroj(1, true, 1), "igrači")
	jednako(Raspored.ciljaniBroj(1, true, 100), math.floor(K.BROJ_PO_POJASU[1] * K.MAX_MNOZILAC_IGRACA + 0.5))
end)

test("dovoljnoDaleko i pripadaDobu", function()
	local t = { { x = 0, z = 0 } }
	assert(not Raspored.dovoljnoDaleko(10, 0, t, 40), "blizu")
	assert(Raspored.dovoljnoDaleko(50, 0, t, 40), "daleko")
	assert(Raspored.pripadaDobu("Slatkis", true) and not Raspored.pripadaDobu("Slatkis", false), "dnevna")
	assert(Raspored.pripadaDobu("Senka", false) and not Raspored.pripadaDobu("Senka", true), "noćna")
	assert(Raspored.pripadaDobu("Kristalna", false), "istok, uvek (Nikola 15.12.: nije više lavirint)")
	assert(not Raspored.pripadaDobu("Nepostoji", true), "nepostojeća")
end)

test("konfig po retkosti ima 7 vrednosti", function()
	for _, ime in { "CESTICE", "SVETLO_DOMET", "SAPAT_DALJINA", "SAPAT_GLASNOCA" } do
		jednako(#(K :: any)[ime], 7, ime)
	end
	jednako(#K.BROJ_PO_POJASU, #KonfigJela.POJASI, "pojasi")
end)

print(("JeleSuma testovi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
