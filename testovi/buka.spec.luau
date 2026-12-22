-- Unit testovi: TillDawn/Buka (BukaLogika + KonfigBuke). Pokreni: python3 testovi/pokreni_buka.py <luau>
local K = require("./KonfigBuke")
local L = require("./BukaLogika")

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
local function da(v: boolean, poruka: string)
	if not v then
		error(poruka, 2)
	end
end

test("stoji = tišina", function()
	da(L.jacinaKoraka(0, false, K) == 0, "stoji")
	da(L.jacinaKoraka(1, true, K) == 0, "stoji čučeći")
end)

test("trk > hod > čučanj", function()
	local trk = L.jacinaKoraka(20, false, K)
	local hod = L.jacinaKoraka(12, false, K)
	local cuc = L.jacinaKoraka(6.6, true, K)
	da(trk > hod and hod > cuc, ("trk %g hod %g cucanj %g"):format(trk, hod, cuc))
	da(math.abs(trk - K.BUKA_TRK) < 1e-9, "trk = BUKA_TRK")
	da(math.abs(hod - K.BUKA_HOD) < 1e-9, "hod = BUKA_HOD")
end)

test("varalica: javi čučanj a trči -> glasno kao trk", function()
	da(L.jacinaKoraka(20, true, K) == L.jacinaKoraka(20, false, K), "čučanj ne važi pri trku")
end)

test("spor hod nikad tiši od čučnja", function()
	for b = 2, 12 do
		da(L.jacinaKoraka(b, false, K) >= K.BUKA_CUCANJ, "brzina " .. b)
	end
end)

test("čučeći prođe pored čuvara (6 studova) neprimećen, trčeći ga privuče sa 60", function()
	local cuc = L.jacinaKoraka(6.6, true, K)
	da(not L.cuje(0, 0, 0, 6, 0, 0, cuc, K), "čučanj se čuje sa 6")
	local trk = L.jacinaKoraka(20, false, K)
	da(L.cuje(0, 0, 0, 60, 0, 0, trk, K), "trk se ne čuje sa 60")
	da(L.cuje(0, 0, 0, 100, 0, 0, trk, K), "trk se ne čuje sa 100")
	local hod = L.jacinaKoraka(12, false, K)
	da(L.cuje(0, 0, 0, 30, 0, 0, hod, K), "hod se ne čuje sa 30")
	da(not L.cuje(0, 0, 0, 80, 0, 0, hod, K), "hod se čuje sa 80")
end)

test("dužina koraka raste sa brzinom", function()
	da(L.duzinaKoraka(6, true, K) < L.duzinaKoraka(12, false, K), "čučanj kraći")
	da(L.duzinaKoraka(12, false, K) < L.duzinaKoraka(20, false, K), "trk duži")
end)

test("granje: čučanj tiši, ali se čuje; stajanje tišina", function()
	da(L.jacinaGranja(0.5, false, K) == 0, "stoji")
	local c = L.jacinaGranja(6, true, K)
	local h = L.jacinaGranja(12, false, K)
	local t = L.jacinaGranja(20, false, K)
	da(c > 0 and c < h and h < t, ("%g %g %g"):format(c, h, t))
	da(c > L.jacinaKoraka(6, true, K), "granje glasnije od čučnja")
end)

test("uGranju po vrsti i skali", function()
	da(L.uGranju(3, 0, "Mlada", 1, K), "Mlada 3")
	da(not L.uGranju(6, 0, "Mlada", 1, K), "Mlada 6")
	da(L.uGranju(6, 0, "Mlada", 1.5, K), "Mlada skala 1.5")
	da(not L.uGranju(1, 0, "KamenV", 1, K), "kamen nije granje")
end)

print(("buka: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
