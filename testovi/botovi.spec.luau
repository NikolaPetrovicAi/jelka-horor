-- Unit testovi: TillDawn/Botovi (BotLogika). Pokreni: python3 testovi/pokreni_botovi.py <luau>
local K = require("./KonfigBota")
local L = require("./BotLogika")
local KR = require("./KonfigRunde")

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
local function jednako(a: any, b: any)
	if a ~= b then
		error("ocekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end

test("broj botova: popune do 3, nikad preko 10, bez igrača nijedan", function()
	jednako(L.brojBotova(0, 3, 10), 0)
	jednako(L.brojBotova(1, 3, 10), 2)
	jednako(L.brojBotova(2, 3, 10), 1)
	jednako(L.brojBotova(3, 3, 10), 0)
	jednako(L.brojBotova(10, 3, 10), 0)
end)

test("ime uvek nosi oznaku [BOT]", function()
	for i = 1, 20 do
		jednako(string.sub(L.ime(i, K), 1, 6), "[BOT] ")
	end
	assert(L.ime(1, K) ~= L.ime(2, K))
end)

test("tačke su uvek u biomu, u granicama runde", function()
	assert(K.R_MIN > KR.GRANICA_R_MIN and K.R_MAX < KR.GRANICA_R_MAX and K.UGAO_MAX < KR.UPOZORENJE_UGAO)
	for _, biom in KR.BIOMI do
		local osa = KR.OSE[biom]
		for _ = 1, 500 do
			local x, z = L.slucajna(osa, math.random, K)
			assert(L.unutra(osa, x * 0.9999 + osa[1] * 0.05, z * 0.9999 + osa[2] * 0.05, K) or math.abs(math.sqrt(x * x + z * z) - K.R_MIN) < 1)
			local a, b = L.okoTacke(osa, x, z, 60, 180, math.random, K)
			assert(L.unutra(osa, a, b, K))
		end
	end
end)

test("beg: dalje od čuvara kad ima mesta", function()
	local osa = KR.OSE.Sever
	for _ = 1, 200 do
		local x, z = L.beg(osa, 0, -900, 20, -900, 90, math.random, K)
		assert(L.unutra(osa, x, z, K))
		assert(math.sqrt((x - 20) ^ 2 + (z + 900) ^ 2) > 80)
	end
end)

test("sluh: greška raste sa daljinom, svež i bliži zvuk je važniji", function()
	for _ = 1, 200 do
		local x, z = L.greska(5, math.random, K.CUVAR)
		assert(math.sqrt(x * x + z * z) <= K.CUVAR.GRESKA_MIN + 1e-6)
		x, z = L.greska(1000, math.random, K.CUVAR)
		assert(math.sqrt(x * x + z * z) <= K.CUVAR.GRESKA_MAX + 1e-6)
	end
	local v = L.vaznost
	assert(v(0.35, 20, 0, K.CUVAR) > v(0.35, 40, 0, K.CUVAR))
	assert(v(0.35, 20, 0, K.CUVAR) > v(0.35, 20, 3, K.CUVAR))
	assert(v(0.85, 40, 0, K.CUVAR) > v(0.35, 40, 0, K.CUVAR))
	jednako(v(1, 1, K.CUVAR.PAMTI, K.CUVAR), 0)
end)

test("pomoć: ne ide ako je čuvar uz oborenog ili ga neko već diže", function()
	jednako(L.ideDaPomogne(50, 100, false, K.TRAGAC), true)
	jednako(L.ideDaPomogne(50, 10, false, K.TRAGAC), false)
	jednako(L.ideDaPomogne(50, 100, true, K.TRAGAC), false)
	jednako(L.ideDaPomogne(500, 1000, false, K.TRAGAC), false)
end)

test("izdržljivost: trči oko 8 s, pa mora da se odmori", function()
	local s, umoran, t = K.SNAGA_MAX, false, 0
	while not umoran do
		s, umoran = L.snaga(s, true, umoran, 0.1, K)
		t += 0.1
	end
	assert(t > 7 and t < 10)
	s, umoran = L.snaga(s, false, umoran, 0.5, K)
	jednako(umoran, true)
	s, umoran = L.snaga(s, false, umoran, 5, K)
	jednako(umoran, false)
end)

print(string.format("Botovi logika: %d prošlo, %d palo", prosli, pali))
if pali > 0 then
	error("testovi pali")
end
