-- Unit testovi: TillDawn/Zvuk (ZvukLogika, KonfigZvuka) + proba klijenta na lažnom Robloxu. python3 testovi/pokreni_zvuk.py <luau>
local P = require("./lazni_zvuk")
local K = require("./KonfigZvuka")
local L = require("./ZvukLogika")
local prosli, pali = 0, 0
local function test(ime: string, fn: () -> ())
	local ok, g = pcall(fn)
	if ok then prosli += 1 else pali += 1; print("PAO: " .. ime .. "\n   " .. tostring(g)) end
end
local function blizu(a: number, b: number) if math.abs(a - b) > 0.011 then error("ocekivano " .. b .. ", dobijeno " .. a, 2) end end
local function ulaz(t: any): any
	local u = { faza = "Noc", uloga = "Tragac", pao = false, biom = "Sever", odCentra = 900, otvaranje = false } :: any
	for k, v in t do u[k] = v end
	return u
end

test("strah raste kad je Listener bliže", function()
	local s, z = L.strah(nil, K); assert(s == 0 and z == 0)
	s, z = L.strah(130, K); assert(s == 0 and z == 0)
	s, z = L.strah(80, K); blizu(s, 0.5); assert(z == 0)
	s, z = L.strah(10, K); assert(s == 1 and z == 1)
end)
test("noć: šuma bioma i kutija, šuma utihne kad je blizu", function()
	local d, b = L.ciljevi(ulaz({}), K), L.ciljevi(ulaz({ daljina = 10 }), K)
	assert(d.Suma_Sever > b.Suma_Sever and d.Runda1 > 0 and d.Runda2 == 0 and b.Runda3 > 0 and not d.Plac)
end)
test("Listener ne čuje muziku straha", function()
	local c = L.ciljevi(ulaz({ uloga = "Cuvar", daljina = 5 }), K)
	assert(c.Suma_Sever > 0 and not c.Runda1 and not c.Runda2 and not c.Runda3)
end)
test("svitanje: pesma umesto kutije, srce ostaje; treće zvono odzvoni samo ako su tragači pobedili", function()
	local c = L.ciljevi(ulaz({ faza = "Svitanje", daljina = 60 }), K)
	assert(c.Svitanje > 0 and not c.Runda1 and c.Runda2 > 0)
	assert(L.ciljevi(ulaz({ faza = "Kraj", pobednik = "Tragaci" }), K).Svitanje)
	assert(not L.ciljevi(ulaz({ faza = "Kraj", pobednik = "Cuvar" }), K).Svitanje)
end)
test("plac: muzika na placu, samo vatra na trgu, tiše dok se otvara jela", function()
	local p, t = L.ciljevi(ulaz({ uloga = "Plac", odCentra = 110 }), K), L.ciljevi(ulaz({ uloga = "Plac", odCentra = 10 }), K)
	assert(p.Plac > 0 and p.Trg == 0 and t.Plac == 0 and t.Trg > 0 and not p.Runda1)
	assert(L.ciljevi(ulaz({ uloga = "Plac", odCentra = 110, otvaranje = true }), K).Plac < p.Plac * 0.2)
end)
test("korak stigne do cilja i ne preskoči ga", function()
	local v = 0
	for _ = 1, 200 do v = L.korak(v, 0.8, 0.05, K); assert(v <= 0.8) end
	assert(v == 0.8)
end)
test("brojJela", function() assert(L.brojJela(nil) == 0 and L.brojJela("") == 0 and L.brojJela("Tragac,Skin") == 2) end)
test("regije u konfigu = izvoz/zvuk_igre/regije.txt", function()
	local n = 0
	for ime, od, d in string.gmatch(P.regije, "(%w+) = ([%d%.]+), ([%d%.]+)") do
		n += 1; blizu(K.REGIJE[ime][1], tonumber(od) :: number); blizu(K.REGIJE[ime][2], tonumber(d) :: number)
	end
	local m = 0; for _ in K.REGIJE do m += 1 end
	assert(n == 12 and m == 12)
end)

------------------------------------------------------------------ klijent: cela runda
P.pokreni()
local function svira(ime: string): number local s = P.petlja(ime); return if s.IsPlaying then s.Volume else 0 end
test("plac svira, runda ćuti", function() P.idi(6); blizu(svira("Plac"), K.GLASNOCA.Plac); assert(svira("Runda1") == 0) end)
test("dugme koje otvori prozor zazvoni jednom", function()
	P.ocisti(); local d = P.dugme(); d.Activated:Fire(); P.ui.OtvorenProzor:Fire("Ranac"); P.idi(0.1)
	assert(P.broj("otvori") == 1 and P.broj("klik") == 0)
	d.Activated:Fire(); P.idi(0.1); assert(P.broj("klik") == 1)
end)
test("otvaranje jele: muzika tiha dok scena stoji, tapkanje bez klika", function()
	P.scena(true); P.idi(12); blizu(svira("Plac"), K.GLASNOCA.Plac * K.OTVARANJE_STISAJ)
	P.ocisti(); P.dugme().Activated:Fire(); P.idi(0.1); assert(P.broj("klik") == 0)
	P.scena(false); P.idi(8); blizu(svira("Plac"), K.GLASNOCA.Plac)
end)
test("glasanje otkucava 5 puta", function() P.ocisti(); P.faza("Glasanje", 15); P.idi(15); assert(P.broj("otkucaj") == 5, P.broj("otkucaj")) end)
test("noć: zvono, srce u istom taktu, žice kad priđe, klik sa Listenera", function()
	P.ocisti(); P.uloga("Tragac"); P.faza("Noc", 150); P.listener(400); P.idi(8)
	assert(P.broj("pocetak") == 1 and svira("Runda1") > 0.8 and svira("Runda2") == 0 and svira("Plac") == 0)
	assert(P.petlja("Runda2").IsPlaying and P.petlja("Runda3").IsPlaying, "slojevi krecu zajedno")
	P.listener(15); P.idi(8); assert(svira("Runda3") > 0.8, "zice " .. svira("Runda3") .. " " .. P.petlja("Runda3").Volume)
	blizu(P.petlja("Runda2").TimePosition, P.petlja("Runda1").TimePosition)
	P.idi(20); assert(P.klikova() >= 1, "klik")
	P.podZemlju(true); P.idi(12); assert(svira("Runda3") == 0, "zemlja " .. svira("Runda3")); local n = P.klikova(); P.idi(20); assert(P.klikova() == n)
	P.podZemlju(false)
end)
test("jela u torbi, pad, dizanje", function()
	P.ocisti(); P.lp:SetAttribute("TD_RundaJele", "Tragac"); P.idi(0.2); assert(P.broj("nagrada") == 1)
	P.lp:SetAttribute("TD_Stanje", "Pao"); P.idi(0.2); assert(P.broj("uhvacen") == 1); P.lp:SetAttribute("TD_Stanje", "Aktivan")
end)
test("svitanje prati sat, pobeda, pa plac", function()
	P.ocisti(); P.listener(400); P.faza("Svitanje", 30); P.idi(29); blizu(P.petlja("Svitanje").TimePosition / 29, 1)
	P.pobednik("Tragaci"); P.faza("Kraj", 5); P.idi(1); assert(P.broj("pobeda") == 1 and svira("Svitanje") > 0.5)
	P.uloga("Plac"); P.faza("Plac", 40); P.idi(12); assert(svira("Svitanje") == 0 and svira("Suma_Sever") == 0 and svira("Plac") > 0.4)
end)
test("ispao pa izgubio = jedan poraz", function()
	P.ocisti(); P.uloga("Tragac"); P.faza("Noc", 150); P.idi(1); P.remote.Hvatanje:Fire("The Listener"); P.pobednik("Cuvar"); P.faza("Kraj", 5); P.idi(1)
	assert(P.broj("poraz") == 1)
end)
test("klizač Music i tuđi zvuk ide u Sounds", function()
	P.lp:SetAttribute("TD_GlasMuzike", 25); blizu(P.grupa("TillDawn_Muzika").Volume, 0.25); assert(P.grupa("TillDawn_Zvuci").Volume == 1)
	local s = P.tudji(); assert(s.SoundGroup == P.grupa("TillDawn_Zvuci"))
end)
print(prosli .. " prošlo, " .. pali .. " palo")
if pali > 0 then error("testovi zvuka pali") end
