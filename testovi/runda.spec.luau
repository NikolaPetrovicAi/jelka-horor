-- Unit testovi: RundaLogika, SvetloFaze.runda (nit R). Pokreni: python3 testovi/runda.py
local L = require("./RundaLogika")
local K = require("./KonfigRunde")
local BL = require("./BarijeraLogika")
local SF = require("./SvetloFaze")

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
local function tacno(v: any, poruka: string?)
	if not v then
		error(poruka or "nije tačno", 2)
	end
end

local function rndNiz(seme: number): () -> number
	local s = seme
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

test("čuvar: težine i izbor", function()
	jednako(L.tezinaCuvara(0, K), 1)
	jednako(L.tezinaCuvara(3, K), 4)
	jednako(L.izaberiCuvara({}, 0.5), 0)
	jednako(L.izaberiCuvara({ 1, 1 }, 0.0), 1)
	jednako(L.izaberiCuvara({ 1, 1 }, 0.99), 2)
	jednako(L.izaberiCuvara({ 1, 3 }, 0.3), 2) -- 0.3*4 = 1.2 > 1
	jednako(L.izaberiCuvara({ 0, 0, 0 }, 0.7), 3)
end)

test("čuvar: šansa raste sa brojačem (simulacija)", function()
	local r = rndNiz(7)
	local puta = { 0, 0 }
	for _ = 1, 20000 do
		local i = L.izaberiCuvara({ L.tezinaCuvara(0, K), L.tezinaCuvara(4, K) }, r())
		puta[i] += 1
	end
	tacno(puta[2] > puta[1] * 3.5 and puta[2] < puta[1] * 6.5, "odnos " .. puta[1] .. "/" .. puta[2])
end)

test("čuvar: brojač kroz runde, svako bude čuvar", function()
	local brojac = { 0, 0, 0, 0, 0 }
	local bio = { 0, 0, 0, 0, 0 }
	local r = rndNiz(3)
	local najduze = 0
	for _ = 1, 500 do
		local t = {}
		for i, b in brojac do
			t[i] = L.tezinaCuvara(b, K)
		end
		local c = L.izaberiCuvara(t, r())
		bio[c] += 1
		for i in brojac do
			brojac[i] = if i == c then 0 else brojac[i] + 1
			najduze = math.max(najduze, brojac[i])
		end
	end
	for i = 1, 5 do
		tacno(bio[i] > 60, "igrač " .. i .. " bio čuvar " .. bio[i])
	end
	tacno(najduze < 20, "najduže bez čuvara " .. najduze)
end)

test("glasanje: opcije uvek različite", function()
	local r = rndNiz(11)
	for _ = 1, 500 do
		local a, b = L.izaberiOpcije(K.BIOMI, r(), r())
		tacno(a ~= b and a ~= nil and b ~= nil, tostring(a) .. "/" .. tostring(b))
	end
	local a, b = L.izaberiOpcije(K.BIOMI, 0.999, 0.999)
	tacno(a == "Zapad" and b == "Jug", a .. b)
end)

test("glasanje: pobednik, nerešeno i bez glasova", function()
	local o = { "Sever", "Jug" }
	jednako(L.pobednikGlasanja(o, { a = "Jug", b = "Jug", c = "Sever" }, 0), "Jug")
	jednako(L.pobednikGlasanja(o, { a = "Jug", b = "Sever" }, 0), "Sever")
	jednako(L.pobednikGlasanja(o, { a = "Jug", b = "Sever" }, 0.9), "Jug")
	jednako(L.pobednikGlasanja(o, {}, 0.9), "Jug")
	jednako(L.pobednikGlasanja(o, { a = "Istok" }, 0.1), "Sever") -- nevažeći glas se ne broji
	local b = L.prebrojGlasove(o, { a = "Jug", b = "Istok" })
	jednako(b.Jug, 1)
	jednako(b.Sever, 0)
	jednako(b.Istok, nil)
end)

test("prostor: tačke i uglovi po biomima", function()
	local x, z = L.tacka("Sever", 0, 1000, K)
	tacno(math.abs(x) < 1e-6 and math.abs(z + 1000) < 1e-6, "sever " .. x .. "," .. z)
	x, z = L.tacka("Istok", 0, 500, K)
	tacno(math.abs(x - 500) < 1e-6 and math.abs(z) < 1e-6, "istok")
	for _, b in K.BIOMI do
		for _, u in { -40, -10, 0, 25, 44 } do
			local px, pz = L.tacka(b, u, 900, K)
			tacno(math.abs(L.ugaoOdOse(b, px, pz, K) - math.abs(u)) < 1e-6, b .. " ugao " .. u)
		end
	end
end)

test("prostor: granica", function()
	jednako(L.granica("Jug", 0, 900, K), "Unutra")
	jednako(L.granica("Jug", 0, 200, K), "Van") -- baza
	jednako(L.granica("Jug", 0, 1600, K), "Van") -- ivica mape
	jednako(L.granica("Jug", 0, 400, K), "Upozorenje")
	local x, z = L.tacka("Jug", 43, 900, K)
	jednako(L.granica("Jug", x, z, K), "Upozorenje")
	x, z = L.tacka("Jug", 50, 900, K)
	jednako(L.granica("Jug", x, z, K), "Van")
	jednako(L.granica("Sever", 0, 900, K), "Van") -- jug nije sever
	tacno(L.uBazi(100, -150, K))
	tacno(not L.uBazi(0, 400, K))
end)

test("raspored: razmaci i biom", function()
	for _, b in K.BIOMI do
		local c, t = L.rasporedi(b, 9, rndNiz(5), K)
		jednako(#t, 9)
		jednako(L.granica(b, c.x, c.z, K), "Unutra", "čuvar")
		for i, a in t do
			tacno(L.granica(b, a.x, a.z, K) ~= "Van", b .. " tragač van")
			local dc = math.sqrt((a.x - c.x) ^ 2 + (a.z - c.z) ^ 2)
			tacno(dc >= K.RAZMAK_OD_CUVARA, "blizu čuvara " .. dc)
			for j, d in t do
				if i ~= j then
					local dd = math.sqrt((a.x - d.x) ^ 2 + (a.z - d.z) ^ 2)
					tacno(dd >= K.RAZMAK_TRAGACA, "tragači blizu " .. dd)
				end
			end
		end
	end
end)

test("raspored: poštuje dozvoljeno, a bez mesta ipak vrati tačke", function()
	local _, t = L.rasporedi("Zapad", 5, rndNiz(9), K, function(x, _z)
		return x < -700
	end)
	for _, a in t do
		tacno(a.x < -700, "nedozvoljena tačka " .. a.x)
	end
	local _, t2 = L.rasporedi("Zapad", 4, rndNiz(9), K, function()
		return false
	end)
	jednako(#t2, 4)
end)

test("barijera: zatvorena, cela unutar granice, komadi kratki", function()
	for _, b in K.BIOMI do
		local t = BL.obod(b, K)
		for i, a in t do
			local n = t[i % #t + 1]
			local d = math.sqrt((n.x - a.x) ^ 2 + (n.z - a.z) ^ 2)
			tacno(d > 1 and d <= K.BARIJERA_KOMAD * 1.1, b .. " komad " .. i .. " dug " .. d)
			-- i lik koji stoji uz barijeru spolja (2 studa) još nije "Van": server ga ne vraća
			local r = math.sqrt(a.x * a.x + a.z * a.z)
			tacno(L.granica(b, a.x, a.z, K) ~= "Van", b .. " tačka van")
			local doIvice = r * math.sin(math.rad(K.GRANICA_UGAO - L.ugaoOdOse(b, a.x, a.z, K)))
			tacno(
				math.min(doIvice, r - K.GRANICA_R_MIN, K.GRANICA_R_MAX - r) > K.BARIJERA_UNUTRA - 0.1,
				b .. " preblizu granice"
			)
		end
	end
end)

test("barijera: vidljivost", function()
	jednako(BL.vidljivost(K.BARIJERA_VIDI_OD + 1, K), 0)
	jednako(BL.vidljivost(K.BARIJERA_PUNA - 1, K), 1)
	tacno(BL.vidljivost(20, K) > BL.vidljivost(30, K))
end)

-- prijatelji: 1-2, 2-5 (preko zajedničkog), 3-6; 4 je sam
local function parovi(i: number, j: number): boolean
	local a, b = math.min(i, j), math.max(i, j)
	return (a == 1 and b == 2) or (a == 2 and b == 5) or (a == 3 and b == 6)
end

test("prijatelji: grupe i preko zajedničkog prijatelja", function()
	local g = L.grupisi(6, parovi)
	jednako(table.concat(g, ","), "1,1,3,4,1,3")
	jednako(#L.grupisi(0, parovi), 0)
end)

test("raspored: prijatelji jedan pored drugog, ostali raštrkani", function()
	local g = L.grupisi(6, parovi)
	for _, b in K.BIOMI do
		for seme = 1, 20 do
			local c, t = L.rasporedi(b, 6, rndNiz(seme), K, nil, g)
			jednako(#t, 6)
			for i, a in t do
				tacno(L.granica(b, a.x, a.z, K) ~= "Van", b .. " tragač van")
				tacno(math.sqrt((a.x - c.x) ^ 2 + (a.z - c.z) ^ 2) >= K.RAZMAK_OD_CUVARA, "blizu čuvara")
				for j = i + 1, 6 do
					local d = math.sqrt((a.x - t[j].x) ^ 2 + (a.z - t[j].z) ^ 2)
					if g[i] == g[j] then
						tacno(d >= K.PRIJATELJ_RAZMAK[1], "prijatelji jedan u drugom " .. d)
						tacno(d <= 2 * K.PRIJATELJ_RAZMAK[2], "prijatelji daleko " .. d)
					else
						tacno(d >= K.RAZMAK_TRAGACA, "stranci blizu " .. d)
					end
				end
			end
		end
	end
end)

test("raspored: svih 9 prijatelja stane zajedno; bez mesta pored druga ide normalno", function()
	local svi = L.grupisi(9, function()
		return true
	end)
	local _, t = L.rasporedi("Jug", 9, rndNiz(3), K, nil, svi)
	jednako(#t, 9)
	for i = 1, 9 do
		for j = i + 1, 9 do
			local d = math.sqrt((t[i].x - t[j].x) ^ 2 + (t[i].z - t[j].z) ^ 2)
			tacno(d >= K.PRIJATELJ_RAZMAK[1], "jedan u drugom " .. d)
		end
	end
	-- dozvoljeno samo prvi put: drugar nema mesto ni daleko, ipak dobije tačku
	local prvi = true
	local _, t2 = L.rasporedi("Jug", 2, rndNiz(3), K, function()
		local da = prvi
		prvi = false
		return da
	end, { 1, 1 })
	jednako(#t2, 2)
end)

test("pola uhvaćenih (od 4 tragača)", function()
	jednako(L.treba(1, 0, K), 1)
	jednako(L.treba(3, 0, K), 3)
	jednako(L.treba(4, 0, K), 2)
	jednako(L.treba(5, 0, K), 3)
	jednako(L.treba(9, 0, K), 5)
	jednako(L.treba(9, 1, K), 4) -- ko sam izađe ne računa se nikome
	jednako(L.treba(4, 4, K), 1)
	local s = { "Aktivan", "Aktivan", "Pao" }
	jednako(L.uhvaceno(s, 2), 3)
	jednako(L.ishod(s, true, false, 2, 3), nil) -- tek u zoru: do tada još mogu da ga dignu
	jednako(L.ishod(s, true, true, 2, 3), "Cuvar")
	jednako(L.ishod({ "Aktivan", "Aktivan", "Aktivan" }, true, true, 2, 3), "Tragaci")
	jednako(L.ishod(s, false, true, 2, 3), "Tragaci") -- bez čuvara
	jednako(L.ishod({ "Aktivan" }, true, true, 2, 3), "Tragaci") -- mala runda: treba svi
end)

test("ishod runde", function()
	jednako(L.ishod({ "Aktivan", "Pao" }, true, false), nil)
	jednako(L.ishod({ "Aktivan", "Aktivan" }, true, false), nil)
	jednako(L.ishod({ "Pao", "Pao" }, true, false), "Cuvar")
	jednako(L.ishod({ "Ispao", "Pao" }, true, false), "Cuvar")
	jednako(L.ishod({}, true, false), "Cuvar")
	jednako(L.ishod({ "Ispao", "Aktivan" }, true, true), "Tragaci")
	jednako(L.ishod({ "Pao" }, true, true), "Tragaci") -- pao ali nije ispao kad svane
	jednako(L.ishod({ "Ispao" }, true, true), "Cuvar")
	jednako(L.ishod({ "Pao" }, false, false), nil) -- proba bez čuvara traje do zore
end)

test("format vremena", function()
	jednako(L.formatVreme(151), "2:31")
	jednako(L.formatVreme(0.2), "0:01")
	jednako(L.formatVreme(-5), "0:00")
end)

test("svetlo runde", function()
	local kraj = 1000
	local p, sat = SF.runda("Plac", false, 0, 0, 30, 180, nil)
	jednako(p, SF.PRESETI.Dan)
	jednako(sat, SF.RUNDA_SAT.PLAC)
	p = SF.runda("Noc", false, 900, kraj, 30, 180, nil) -- na placu dok drugi igraju: dan
	jednako(p, SF.PRESETI.Dan)
	p, sat = SF.runda("Noc", true, kraj - 180, kraj, 30, 180, nil) -- odjednom noć
	jednako(p, SF.PRESETI.Noc)
	jednako(sat, SF.RUNDA_SAT.NOC_OD)
	p, sat = SF.runda("Svitanje", true, kraj - 15, kraj, 30, 180, nil)
	tacno(p.Brightness > 0 and sat > SF.RUNDA_SAT.NOC_DO and sat < SF.RUNDA_SAT.ZORA_KRAJ, "svitanje " .. sat)
	p = SF.runda("Kraj", true, kraj + 1, kraj, 30, 180, "Tragaci")
	jednako(p.Mrak, SF.PRESETI.Dan.Mrak)
	p = SF.runda("Kraj", true, kraj - 100, kraj, 30, 180, "Cuvar") -- čuvar pobedio rano: još noć
	jednako(p, SF.PRESETI.Noc)
end)

print(string.format("runda: %d prošlo, %d palo", prosli, pali))
if pali > 0 then
	error("testovi pali")
end
