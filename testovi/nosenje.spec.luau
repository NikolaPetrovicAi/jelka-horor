-- Unit testovi: TillDawn/Nosenje (NosenjeLogika). Pokreni: python3 testovi/pokreni_nosenje.py <luau>
local KonfigJela = require("./KonfigJela")
local L = require("./NosenjeLogika")

-- Iste brojke kao KonfigNosenja (on koristi Vector3/Color3 pa se ne učitava van Roblox-a).
local K = {
	BUKA_STOJI = 0.03,
	BUKA_HOD = 0.35,
	BUKA_TRK = 0.85,
	BUKA_CUCANJ = 0.35,
	BUKA_JELA_CUCANJ = 0.8,
	BRZINA_HOD = 12,
	BRZINA_TRK = 20,
	CUCANJ_BRZINA = 0.55,
	FENJER_JACINA_RUKA = 1,
	FENJER_JACINA_POJAS = 0.5,
	DRZANJE_PODIZANJA = { 0.35, 0.5, 0.7, 0.9, 1.2, 1.5, 2.0 },
}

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
local function blizu(a: number, b: number, poruka: string?)
	if math.abs(a - b) > 1e-9 then
		error((poruka or "") .. " očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end

test("bez jele i bez čučnja brzina je 1", function()
	blizu(L.brzina(nil, false, false, K), 1)
	blizu(L.brzina("nepostoji", false, false, K), 1)
end)

test("brzina sam = brzinaNosenja retkosti, ređa je sporija", function()
	local preth = 2
	for _, id in KonfigJela.REDOSLED do
		local r = KonfigJela.retkost(id)
		assert(r)
		blizu(L.brzina(id, false, false, K), r.brzinaNosenja, id)
	end
	for n = 1, 7 do
		local b = KonfigJela.RETKOSTI[n].brzinaNosenja
		assert(b < preth and b > 0, "retkost " .. n)
		preth = b
	end
end)

test("u dvoje brže, ali najviše 1", function()
	for _, id in KonfigJela.REDOSLED do
		local sam = L.brzina(id, false, false, K)
		local dvoje = L.brzina(id, true, false, K)
		assert(dvoje > sam or dvoje == 1, id)
		assert(dvoje <= 1, id)
		blizu(dvoje, math.min(1, sam + KonfigJela.NOSENJE_U_DVOJE), id)
	end
end)

test("čučanj množi brzinu", function()
	blizu(L.brzina(nil, false, true, K), 0.55)
	blizu(L.brzina("Senka", false, true, K), 0.70 * 0.55)
end)

test("buka koraka raste sa brzinom, čučanj je tiši", function()
	blizu(L.bukaKoraka(0, false, K), 0.03)
	blizu(L.bukaKoraka(12, false, K), 0.35)
	blizu(L.bukaKoraka(20, false, K), 0.85)
	blizu(L.bukaKoraka(100, false, K), 0.85)
	assert(L.bukaKoraka(6, false, K) < L.bukaKoraka(12, false, K))
	assert(L.bukaKoraka(16, false, K) > 0.35 and L.bukaKoraka(16, false, K) < 0.85)
	blizu(L.bukaKoraka(12, true, K), 0.35 * 0.35)
end)

test("buka jele po retkosti, u dvoje i čučanj tiše", function()
	blizu(L.bukaJele(nil, false, false, K), 0)
	blizu(L.bukaJele("Blatnjava", false, false, K), 0.15)
	blizu(L.bukaJele("Prastara", false, false, K), 1)
	blizu(L.bukaJele("Prastara", true, false, K), 0.7)
	blizu(L.bukaJele("Prastara", true, true, K), 0.7 * 0.8)
end)

test("ukupna buka: 0..1, nikad tiša od glasnijeg izvora", function()
	for _, id in KonfigJela.REDOSLED do
		for _, brz in { 0, 6, 12, 20, 40 } do
			for _, cuci in { false, true } do
				for _, dvoje in { false, true } do
					local b = L.buka(brz, id, dvoje, cuci, K)
					assert(b >= 0 and b <= 1, id)
					assert(b >= L.bukaKoraka(brz, cuci, K) - 1e-9, id)
					assert(b >= L.bukaJele(id, dvoje, cuci, K) - 1e-9, id)
				end
			end
		end
	end
	assert(L.buka(0, "Senka", false, true, K) < L.buka(20, "Senka", false, false, K), "čučanj u mestu tiši od trka")
end)

test("fenjer: ugašen 0, u ruci 1, na pojasu slabiji", function()
	blizu(L.fenjer(false, false, K), 0)
	blizu(L.fenjer(false, true, K), 0)
	blizu(L.fenjer(true, false, K), 1)
	blizu(L.fenjer(true, true, K), 0.5)
end)

test("držanje dugmeta duže za ređu jelu", function()
	blizu(L.drzanjePodizanja("Blatnjava", K), 0.35)
	blizu(L.drzanjePodizanja("Prastara", K), 2.0)
	assert(L.drzanjePodizanja("Senka", K) > L.drzanjePodizanja("Gljivarka", K))
end)

print(("nosenje.spec: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
