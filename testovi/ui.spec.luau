-- Unit testovi: TillDawn/UI čisti moduli (Kompas, UIFormat). Pokreni: python3 testovi/pokreni_ui.py
local Kompas = require("./Kompas")
local UIFormat = require("./UIFormat")
local Ekonomija = require("./Ekonomija")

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
local function blizu(a: number, b: number, poruka: string?)
	if math.abs(a - b) > 1e-6 then
		error((poruka or "") .. " očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end

------------------------------------------------------------ Kompas
test("svetski ugao: sever -Z = 0, istok +X = 90, jug +Z = 180, zapad -X = 270", function()
	local o = { X = 0, Z = 0 }
	blizu(Kompas.svetskiUgao(o, { X = 0, Z = -10 }), 0)
	blizu(Kompas.svetskiUgao(o, { X = 10, Z = 0 }), 90)
	blizu(Kompas.svetskiUgao(o, { X = 0, Z = 10 }), 180)
	blizu(Kompas.svetskiUgao(o, { X = -10, Z = 0 }), 270)
	blizu(Kompas.svetskiUgao({ X = 5, Z = 5 }, { X = 15, Z = -5 }), 45)
	blizu(Kompas.svetskiUgao(o, o), 0, "ista tačka")
end)

test("na ekranu: u odnosu na pogled kamere, + desno, - levo", function()
	-- kamera gleda na sever (-Z)
	blizu(Kompas.naEkranu(0, 0, -1), 0)
	blizu(Kompas.naEkranu(90, 0, -1), 90)
	blizu(Kompas.naEkranu(270, 0, -1), -90)
	blizu(math.abs(Kompas.naEkranu(180, 0, -1)), 180)
	-- kamera gleda na istok (+X): čuvar na severu je levo
	blizu(Kompas.naEkranu(0, 1, 0), -90)
	-- preko 0/360
	blizu(Kompas.naEkranu(350, 0, -1), -10)
	blizu(Kompas.naEkranu(10, 0.17364817766, -0.98480775301), 0, "kamera na 10°")
end)

test("normalizacija i opis smera", function()
	blizu(Kompas.normalizuj360(-30), 330)
	blizu(Kompas.normalizuj360(720), 0)
	blizu(Kompas.normalizuj180(270), -90)
	jednako(Kompas.opisSmera(0), "ahead")
	jednako(Kompas.opisSmera(170), "behind you")
	jednako(Kompas.opisSmera(-170), "behind you")
	jednako(Kompas.opisSmera(90), "to your right")
	jednako(Kompas.opisSmera(-60), "to your left")
end)

------------------------------------------------------------ UIFormat
test("novčići sa zarezima", function()
	jednako(UIFormat.novcici(0), "0")
	jednako(UIFormat.novcici(960), "960")
	jednako(UIFormat.novcici(1250.7), "1,250")
	jednako(UIFormat.novcici(1234567), "1,234,567")
end)

test("vreme", function()
	jednako(UIFormat.vreme(0), "0:00")
	jednako(UIFormat.vreme(5), "0:05")
	jednako(UIFormat.vreme(65), "1:05")
	jednako(UIFormat.vreme(359.2), "6:00")
	jednako(UIFormat.vreme(-3), "0:00")
	jednako(UIFormat.vreme(0 / 0), "0:00")
end)

test("faza: tekst i stanje", function()
	local t, s = UIFormat.faza("Dan", 83, 15, 10)
	jednako(t, "Night falls in 1:23")
	jednako(s, "Dan")
	t, s = UIFormat.faza("Dan", 12, 15, 10)
	jednako(s, "Sumrak")
	t, s = UIFormat.faza("Noc", 250, 15, 10)
	jednako(t, "Dawn in 4:10")
	jednako(s, "Noc")
	t, s = UIFormat.faza("Noc", 4, 15, 10)
	jednako(s, "PredZoru")
end)

test("po sekundi", function()
	jednako(UIFormat.poSekundi(12, Ekonomija.formatPara), "+$12/s")
	jednako(UIFormat.poSekundi(1500, Ekonomija.formatPara), "+$1.5K/s")
end)

print(string.format("UI testovi: %d prošlo, %d palo", prosli, pali))
if pali > 0 then
	error("testovi pali")
end
