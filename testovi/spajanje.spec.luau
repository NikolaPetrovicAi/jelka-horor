-- Unit testovi: SpajanjeLogika, spajanje sa drugom u Inventaru i nova polja profila. Pokreće ih testovi/spajanje.py
local K = require("./KonfigSpajanja")
local L = require("./SpajanjeLogika")
local I = require("./Inventar")
local S = require("./ProfilSema")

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
		error("očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end
local function jela(id: string, vrsta: string, biom: string, nivo: number, sreca: number?): any
	return { id = id, vrsta = vrsta, biom = biom, nivo = nivo, sreca = sreca }
end

test("trajanje: 1, 2, 4, 6 min, više 10 min, prvo 30 s", function()
	jednako(L.trajanje(2, false), 60)
	jednako(L.trajanje(3, false), 120)
	jednako(L.trajanje(4, false), 240)
	jednako(L.trajanje(5, false), 360)
	jednako(L.trajanje(9, false), 600)
	jednako(L.trajanje(2, true), 30)
end)

test("nova jela: biom prve, nivo + 1, sreća od druga se ne sabira", function()
	local a, b = jela("a", "Tragac", "Sever", 2), jela("b", "Tragac", "Jug", 2)
	local n = L.nova({ a, b })
	jednako(n.biom, "Sever")
	jednako(n.nivo, 3)
	jednako(n.sreca, nil)
	jednako(L.nova({ a, b }, true).sreca, K.SRECA_DRUG)
	a.sreca = K.SRECA_DRUG
	jednako(L.nova({ a, b }, true).sreca, K.SRECA_DRUG)
	jednako(L.nova({ b, a }).sreca, K.SRECA_DRUG)
end)

test("ponude: po jedna za svaki biom, samo ista vrsta i nivo", function()
	local r = { jela("1", "Tragac", "Sever", 1), jela("2", "Tragac", "Jug", 1), jela("3", "Cuvar", "Sever", 1), jela("4", "Tragac", "Sever", 2) }
	local p = L.ponude(r)
	jednako(#p, 2)
	for _, x in p do
		jednako(x.a.vrsta, x.b.vrsta)
		jednako(x.a.nivo, x.b.nivo)
		assert(x.a.id ~= x.b.id)
		jednako(x.nova.biom, x.a.biom)
	end
	jednako(#L.ponude({}), 0)
end)

test("sviParovi: svaka jela najviše jednom, prvo isti biom, najviši nivo prvi, granica", function()
	local r = {}
	for i = 1, 5 do
		table.insert(r, jela("s" .. i, "Tragac", "Sever", 1))
	end
	for i = 1, 3 do
		table.insert(r, jela("j" .. i, "Tragac", "Jug", 1))
	end
	table.insert(r, jela("x1", "Skin", "Zapad", 3))
	table.insert(r, jela("x2", "Skin", "Istok", 3))
	local p = L.sviParovi(r, 10)
	jednako(#p, 5)
	jednako(string.sub(p[1].a, 1, 1), "x")
	local bilo = {}
	for _, x in p do
		for _, id in { x.a, x.b } do
			assert(not bilo[id], id)
			bilo[id] = true
		end
	end
	jednako(#L.sviParovi(r, 2), 2)
	jednako(#L.sviParovi(r, 0), 0)
end)

test("ciljevi: otvaraju se redom, broje se svi", function()
	local s: any = S.novi(1).statistika
	jednako(L.brojMesta(s), 3)
	s.spojeno = 5
	jednako(L.brojMesta(s), 3)
	s.runde = 3
	jednako(L.brojMesta(s), 5)
	s.prezivljeno = 25
	jednako(L.brojMesta(s), 6)
	s.najveciNivo = 5
	jednako(L.brojMesta(s), 7)
	s.spojenoDrug = 5
	jednako(L.brojMesta(s), 10)
	for n = 4, 10 do
		assert(not string.find(K.CILJEVI[n].tekst, "[\128-\255]"))
	end
	local ima, treba = L.napredak({ runde = 99 }, 4)
	jednako(ima, 3)
	jednako(treba, 3)
end)

test("stepeni placa: 3 / 4-6 / 7-9 / 10", function()
	local ocekivano = { [3] = 1, [4] = 2, [6] = 2, [7] = 3, [9] = 3, [10] = 4 }
	for n, s in ocekivano do
		jednako(L.stepen(n), s)
	end
end)

test("tekst: vreme i jela tamo i nazad", function()
	jednako(L.vreme(0), "0:00")
	jednako(L.vreme(41.2), "0:42")
	jednako(L.vreme(2530), "42:10")
	jednako(L.vreme(9067), "2:31:07")
	local o = L.izTeksta(L.uTekst({ vrsta = "Skin", biom = "Zapad", nivo = 4, sreca = 0.5 })) :: any
	jednako(o.vrsta .. o.biom .. o.nivo .. o.sreca, "SkinZapad40.5")
	jednako((L.izTeksta("Skin|Zapad|1|0") :: any).sreca, nil)
	jednako(L.izTeksta("Nesto|Zapad|1|0"), nil)
	jednako(L.izTeksta(nil), nil)
	jednako(L.izTeksta(""), nil)
end)

test("spajanje sa drugom i nova polja prežive čuvanje", function()
	local p = S.novi(1)
	assert(I.dodajJelu(p, jela("a", "Tragac", "Sever", 1)))
	jednako(select(2, I.staviSaDrugom(p, 1, "a", jela("b", "Cuvar", "Sever", 1), 100, 10)), "RazneVrste")
	jednako(select(2, I.staviSaDrugom(p, 1, "a", jela("b", "Tragac", "Sever", 2), 100, 10)), "RazniNivoi")
	jednako(select(2, I.staviSaDrugom(p, 1, "a", jela("a", "Tragac", "Sever", 1), 100, 10)), "DupliId")
	jednako(#p.ranac, 1)
	assert(I.staviSaDrugom(p, 1, "a", jela("b", "Tragac", "Jug", 1, 0.5), 100, 10))
	jednako(#p.ranac, 0)
	p.statistika.prezivljeno = 7
	p.statistika.spojenoDrug = 2
	local q = S.migriraj(p, 200)
	jednako(q.mesta["1"].drug, true)
	jednako(q.mesta["1"].jele[2].sreca, 0.5)
	jednako(q.statistika.prezivljeno, 7)
	jednako(q.statistika.spojenoDrug, 2)
end)

test("novčići: cena ubrzavanja i čuvanje", function()
	jednako(L.cena(60), 8)
	jednako(L.cena(360), 45)
	jednako(L.cena(0.5), 1)
	jednako(L.cena(-3), 0)
	local plati, ostalo = L.ubrzaj(60)
	jednako(plati, 8)
	jednako(ostalo, 45)
	local m: any = { jele = {}, pocetak = 100, kraj = 160 }
	jednako(L.zavrsi(m, 120), true)
	jednako(m.kraj, 120)
	jednako(m.kraj - m.pocetak, 60)
	jednako(L.zavrsi(m, 120), false)
	jednako(L.zavrsi(nil, 120), false)
	local p = S.novi(1)
	p.zavrsenja = 2
	jednako(S.migriraj(p, 2).zavrsenja, 2)
	jednako(S.pregled(p).zavrsenja, 2)
	jednako(p.novcici, 0)
	p.novcici = 48
	jednako(S.migriraj(p, 2).novcici, 48)
	jednako(S.pregled(p).novcici, 48)
	for _, lose in { -5, 0 / 0, "x" } :: { any } do
		p.novcici = lose
		jednako(S.migriraj(p, 2).novcici, 0)
	end
end)

test("izbor powerupa posebno za tragača i čuvara", function()
	local p = S.novi(1)
	assert(I.dodajPowerup(p, "A", 1))
	assert(I.dodajPowerup(p, "B", 1))
	assert(I.izaberiPowerup(p, "A"))
	assert(I.izaberiPowerup(p, "B", "Cuvar"))
	jednako(I.izaberiPowerup(p, "Nema", "Cuvar"), false)
	jednako(p.izabraniPowerup, "A")
	local q = S.migriraj(p, 2)
	jednako(q.izabraniCuvar, "B")
	I.potrosiKomad(q, "B", 1)
	jednako(q.izabraniCuvar, nil)
	jednako(q.izabraniPowerup, "A")
end)

print(("Spajanje: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
