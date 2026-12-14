-- Unit testovi: CiklusLogika, SvetloFaze (nit T4). Pokreni: python3 testovi/ciklus.py
local L = require("./CiklusLogika")
local SF = require("./SvetloFaze")
local K = require("./KonfigCiklusa")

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
local function imena(d: { L.Dogadjaj }): string
	local t = {}
	for _, x in d do
		table.insert(t, x.ime)
	end
	return table.concat(t, ",")
end

local T0 = 1000

------------------------------------------------------------ CiklusLogika
test("počinje danom, noć 0", function()
	local s = L.pocetno(K, T0)
	jednako(s.faza, "Dan")
	jednako(s.kraj, T0 + K.DAN_SEKUNDI)
	jednako(s.brojNoci, 0)
end)

test("ceo krug: Sumrak, Noc, PredZoru, Zora, Dan u pravo vreme", function()
	local s = L.pocetno(K, T0)
	jednako(imena(L.korak(s, T0 + 1, K)), "")
	jednako(imena(L.korak(s, T0 + K.DAN_SEKUNDI - K.SUMRAK_SEKUNDI - 0.01, K)), "")
	jednako(imena(L.korak(s, T0 + K.DAN_SEKUNDI - K.SUMRAK_SEKUNDI, K)), "Sumrak")
	jednako(imena(L.korak(s, T0 + K.DAN_SEKUNDI - 1, K)), "", "Sumrak samo jednom")
	local d = L.korak(s, T0 + K.DAN_SEKUNDI, K)
	jednako(imena(d), "Noc")
	jednako(d[1].brojNoci, 1)
	jednako(d[1].kraj, T0 + K.DAN_SEKUNDI + K.NOC_SEKUNDI)
	local krajNoci = T0 + K.DAN_SEKUNDI + K.NOC_SEKUNDI
	jednako(imena(L.korak(s, krajNoci - K.ZORA_SEKUNDI, K)), "PredZoru")
	d = L.korak(s, krajNoci + 0.2, K)
	jednako(imena(d), "Zora,Dan", "Zora pre Dana")
	jednako(d[1].brojNoci, 1)
	jednako(d[2].kraj, krajNoci + K.DAN_SEKUNDI, "nema klizanja")
	jednako(s.faza, "Dan")
end)

test("druga noć ima broj 2", function()
	local s = L.pocetno(K, T0)
	local t = T0 + K.DAN_SEKUNDI + K.NOC_SEKUNDI + K.DAN_SEKUNDI
	L.korak(s, T0 + K.DAN_SEKUNDI, K)
	L.korak(s, T0 + K.DAN_SEKUNDI + K.NOC_SEKUNDI, K)
	local d = L.korak(s, t, K)
	jednako(imena(d), "Sumrak,Noc")
	jednako(d[2].brojNoci, 2)
end)

test("preskoci danju šalje Sumrak pa Noc", function()
	local s = L.pocetno(K, T0)
	L.preskoci(s, T0 + 5)
	local d = L.korak(s, T0 + 5, K)
	jednako(imena(d), "Sumrak,Noc")
	jednako(d[2].kraj, T0 + 5 + K.NOC_SEKUNDI)
end)

test("preskoci noću šalje PredZoru, Zora, Dan", function()
	local s = L.pocetno(K, T0)
	L.korak(s, T0 + K.DAN_SEKUNDI, K)
	L.preskoci(s, T0 + K.DAN_SEKUNDI + 30)
	jednako(imena(L.korak(s, T0 + K.DAN_SEKUNDI + 30, K)), "PredZoru,Zora,Dan")
end)

test("veliki zastoj: ne sustiže sve faze, kreće od sada", function()
	local s = L.pocetno(K, T0)
	local sada = T0 + 100000
	local d = L.korak(s, sada, K)
	jednako(imena(d), "Sumrak,Noc")
	jednako(s.kraj, sada + K.NOC_SEKUNDI)
end)

test("sledeciTrenutak: prvo upozorenje, pa kraj", function()
	local s = L.pocetno(K, T0)
	jednako(L.sledeciTrenutak(s, K), T0 + K.DAN_SEKUNDI - K.SUMRAK_SEKUNDI)
	L.korak(s, T0 + K.DAN_SEKUNDI - K.SUMRAK_SEKUNDI, K)
	jednako(L.sledeciTrenutak(s, K), T0 + K.DAN_SEKUNDI)
end)

test("formatVreme", function()
	jednako(L.formatVreme(95), "1:35")
	jednako(L.formatVreme(7), "0:07")
	jednako(L.formatVreme(0.2), "0:01")
	jednako(L.formatVreme(-3), "0:00")
	jednako(L.formatVreme(360), "6:00")
end)

------------------------------------------------------------ SvetloFaze
local function blizu(a: number, b: number, poruka: string?)
	if math.abs(a - b) > 1e-6 then
		error((poruka or "") .. " očekivano " .. b .. ", dobijeno " .. a, 2)
	end
end

test("svi preseti imaju ista polja i ispravne vrednosti", function()
	local polja = SF.PRESETI.Noc :: any
	for ime, p in SF.PRESETI :: any do
		for k, v in polja do
			assert(p[k] ~= nil, ime .. " nema " .. k)
			assert(type(p[k]) == type(v), ime .. "." .. k)
		end
		assert(p.MaglaGustina >= 0 and p.MaglaGustina <= 1, ime)
		assert(p.Mrak >= 0 and p.Mrak <= 1, ime)
	end
	jednako(SF.PRESETI.Noc.MaglaGustina, 0.7, "odobrena magla iz Faze 2")
end)

test("uzorak: sredina dana je Dan, sredina noći je Noc", function()
	local od, do_, _ = SF.uzorak("Dan", K.DAN_SEKUNDI / 2, K)
	jednako(od .. do_, "DanDan")
	od, do_ = SF.uzorak("Noc", K.NOC_SEKUNDI / 2, K)
	jednako(od .. do_, "NocNoc")
end)

test("prelazi: početak dana iz Zore, kraj dana u Sumrak, kraj noći u Zoru", function()
	local od, do_, t = SF.uzorak("Dan", K.DAN_SEKUNDI, K)
	jednako(od .. do_, "ZoraDan")
	blizu(t, 0)
	od, do_, t = SF.uzorak("Dan", 0, K)
	jednako(od .. do_, "DanSumrak")
	blizu(t, 1)
	od, do_, t = SF.uzorak("Noc", K.NOC_SEKUNDI, K)
	jednako(od .. do_, "SumrakNoc")
	blizu(t, 0)
	od, do_, t = SF.uzorak("Noc", 0, K)
	jednako(od .. do_, "NocZora")
	blizu(t, 1)
end)

test("mesaj na pola", function()
	local p = SF.mesaj(SF.PRESETI.Dan, SF.PRESETI.Noc, 0.5)
	blizu(p.MaglaGustina, (0.36 + 0.7) / 2)
	blizu(p.Ambient[1], (92 + 18) / 2)
	local q = SF.mesaj(SF.PRESETI.Dan, SF.PRESETI.Noc, 2)
	blizu(q.MaglaGustina, 0.7, "t se ograničava na 1")
end)

test("sat: bez skokova na granicama faza i uvek 0..24", function()
	-- kraj dana == početak noći
	blizu(SF.sat("Dan", 0, K), SF.sat("Noc", K.NOC_SEKUNDI, K), "dan->noć")
	-- kraj noći (6:36) == početak dana
	blizu(SF.sat("Noc", 0, K), SF.sat("Dan", K.DAN_SEKUNDI, K), "noć->dan")
	for i = 0, K.NOC_SEKUNDI do
		local s = SF.sat("Noc", i, K)
		assert(s >= 0 and s < 24, "noc " .. i)
	end
	for i = 0, K.DAN_SEKUNDI do
		local s = SF.sat("Dan", i, K)
		assert(s >= 6 and s < 19, "dan " .. i)
	end
	-- sredina noći oko ponoći (mesec gore)
	local ponoc = SF.sat("Noc", K.NOC_SEKUNDI / 2, K)
	assert(ponoc < 2 or ponoc > 22, "sredina noći " .. ponoc)
end)

print(string.format("Ciklus testovi: %d prošlo, %d palo", prosli, pali))
if pali > 0 then
	error("testovi pali")
end
