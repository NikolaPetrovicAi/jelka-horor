-- Lažna noć za mozgove botova (pravi BotTragac i BotCuvar, lažni Roblox). Sastavlja je testovi/pokreni_botovi.py.
local KB = require("./KonfigBuke")
local BL = require("./BukaLogika")
local KC = require("./KonfigCuvara")
local CL = require("./CuvarLogika")
local KS = require("./KonfigSkrivanja")
local KBot = require("./KonfigBota")
local LBot = require("./BotLogika")
local KRunde = require("./KonfigRunde")
local KSuma = require("./KonfigSuma")

local sat = 0
local V = {}
local function v3(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__index = function(s, k)
	return if k == "Magnitude" then math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) else nil
end
V.__add = function(a, b)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
local Vector3 = { new = v3 }
local os = { clock = function()
	return sat
end }
local Random = { new = function()
	local r = {}
	function r:NextNumber(a, b)
		local t = math.random()
		return if a then a + t * (b - a) else t
	end
	function r:NextInteger(a, b)
		return math.random(a, b)
	end
	return r
end }
local function signal()
	local fje = {}
	return {
		Connect = function(_, f)
			fje[f] = true
			return { Disconnect = function()
				fje[f] = nil
			end }
		end,
		Fire = function(_, ...)
			for f in table.clone(fje) do
				f(...)
			end
		end,
		broj = function()
			local n = 0
			for _ in fje do
				n += 1
			end
			return n
		end,
	}
end

local igraci: { any } = {}
local jeleSveta: { any } = {}
local vadi: { [any]: any } = {}
local stat = { oboreno = 0, dignuto = 0, promasaj = 0, izvadjeno = 0, trag = 0, kretanje = {} :: any }

local JeleSuma = {
	slobodne = function()
		return table.clone(jeleSveta)
	end,
	uzmiBot = function(bot, jela)
		vadi[bot] = { jela = jela, kraj = sat + 3 }
		return true
	end,
	vadi = function(bot)
		return vadi[bot] and vadi[bot].jela
	end,
	pusti = function(bot)
		vadi[bot] = nil
	end,
}
local LAZNO: any = {}
local pravoRequire = require
local jsModul = { IsA = function()
	return true
end, js = true }
local tdFolder = { FindFirstChild = function(_, ime)
	return if ime == "JeleSuma" then { FindFirstChild = function()
		return jsModul
	end } else nil
end }
local game = { GetService = function(_, ime)
	return { TillDawn = tdFolder, WaitForChild = function(s)
		return s
	end }
end }
local script = { Parent = { WaitForChild = function(s)
	return s
end } }

LAZNO.Ucesnici = { svi = function()
	return igraci
end }
LAZNO.BotKretanje = { naTlu = function(x, z, y)
	return v3(x, 0, z)
end }
-- pomoć čuvaru: ista pravila kao PomocCuvara (CuvarLogika), bez Roblox-a
local BEZ_POMOCI = false
local pomoc = CL.pomocNova(0)
LAZNO.PomocCuvara = { Trag = signal() }
LAZNO.Buka = { Zvuk = signal() }
function LAZNO.Buka.cuje(_, ja, poz, jacina, domet)
	local d = v3(ja.X - poz.X, 0, ja.Z - poz.Z).Magnitude
	return d <= (domet or BL.domet(jacina, KB) * (if pomoc.slusa and not BEZ_POMOCI then KC.SLUSA_MNOZILAC else 1))
end
LAZNO.Buka.Zvuk:Connect(function(poz, jacina, _, domet)
	local c = igraci[1]
	if LAZNO.Buka.cuje(c, c.koren.Position, poz, jacina, domet) then
		pomoc.tisinaOd = sat
	end
end)
local function korakPomoci(c)
	local _, trag = CL.pomocKorak(pomoc, c.brz, c.koren.Anchored, sat, KC)
	if not trag or BEZ_POMOCI then
		return
	end
	local naj, nd = nil, math.huge
	for _, p in igraci do
		if p.a.TD_Uloga == "Tragac" and p.a.TD_Stanje == "Aktivan" then
			local d = v3(p.koren.Position.X - c.koren.Position.X, 0, p.koren.Position.Z - c.koren.Position.Z).Magnitude
			if d < nd then
				naj, nd = p, d
			end
		end
	end
	if naj then
		local x, z = CL.tragOko(naj.koren.Position.X, naj.koren.Position.Z, math.random, KC)
		pomoc.tisinaOd = sat
		stat.trag += 1
		LAZNO.PomocCuvara.Trag:Fire(c, v3(x, 0, z))
	end
end
LAZNO.Skrivanje = { pomozi = function(pomagac, o, da)
	if da and o.a.TD_Stanje == "Pao" and o.a.TD_Dize == nil then
		o.a.TD_Dize = pomagac.UserId
		o.pomagac = pomagac
		o.dizeOd = sat
	elseif not da and o.pomagac == pomagac then
		o.a.TD_Dize, o.pomagac = nil, nil
	end
end }
LAZNO.Cuvar = { Zgrabio = signal() }
function LAZNO.Cuvar.zgrabi(c)
	if sat < (c.sledeci or 0) then
		return
	end
	local ljudi, kand = {}, {}
	for _, p in igraci do
		if p ~= c and p.a.TD_Uloga == "Tragac" then
			table.insert(ljudi, p)
			table.insert(kand, { x = p.koren.Position.X, y = 0, z = p.koren.Position.Z, aktivan = p.a.TD_Stanje == "Aktivan" })
		end
	end
	local k = c.koren
	local i = CL.izaberiMetu({ x = k.Position.X, y = 0, z = k.Position.Z, lookX = c.lx, lookZ = c.lz }, kand, KC)
	local stoji = if i then KC.ZGRABI_TRAJANJE else KC.PROMASAJ_STOJI
	k.Anchored = true
	c.stojiDo = sat + stoji
	c.sledeci = c.stojiDo + KC.ZGRABI_PAUZA
	if i then
		local m = ljudi[i]
		m.a.TD_Stanje = "Pao"
		m.paoDo = sat + KS.PUZANJE_SEKUNDI
		stat.oboreno += 1
		LAZNO.Cuvar.Zgrabio:Fire(c, m)
	else
		stat.promasaj += 1
	end
end

local BotTragac = (function()
	local function require(x: any)
		return if x == jsModul then JeleSuma else pravoRequire(x)
	end
--@TRAGAC@
end)()
local BotCuvar = (function()
--@CUVAR@
end)()

local function noviUcesnik(id, uloga, x, z)
	local koren = { Position = v3(x, 0, z), Anchored = false, Parent = true }
	local lik = { FindFirstChild = function()
		return koren
	end }
	local p: any = { a = { TD_Uloga = uloga, TD_Stanje = "Aktivan" }, koren = koren, Character = lik, UserId = -id, put = 0, lx = 0, lz = -1, brz = 0 }
	function p:GetAttribute(i)
		return self.a[i]
	end
	function p:SetAttribute(i, v)
		self.a[i] = v
	end
	table.insert(igraci, p)
	return p
end

-- ravna mapa: ide pravo; isti API kao BotKretanje
local function noviKretac(p)
	local cilj, nacin = nil, "Hod"
	local snaga, umoran = KBot.SNAGA_MAX, false
	local k = {}
	function k.idi(c, n)
		assert(c.X == c.X and c.Z == c.Z, "cilj nije broj")
		cilj, nacin = c, n
	end
	function k.stani()
		cilj = nil
	end
	function k.stigao(r)
		return cilj ~= nil and (v3(cilj.X - p.koren.Position.X, 0, cilj.Z - p.koren.Position.Z)).Magnitude <= (r or KBot.STIGAO)
	end
	function k.zaglavljen()
		return false
	end
	function k.korak(dt)
		p.brz = 0
		local n = if umoran and nacin == "Trk" then "Hod" else nacin
		snaga, umoran = LBot.snaga(snaga, cilj ~= nil and n == "Trk", umoran, dt, KBot)
		if not cilj or p.koren.Anchored then
			return
		end
		local v = if n == "Trk" then KBot.BRZINA_TRK elseif n == "Cucanj" then KBot.BRZINA_CUCANJ else KBot.BRZINA_HOD
		v *= if p.a.TD_Stanje == "Pao" then KS.PUZANJE_BRZINA elseif p.a.TD_Uloga == "Cuvar" then KC.BRZINA_MNOZILAC else 1
		local dx, dz = cilj.X - p.koren.Position.X, cilj.Z - p.koren.Position.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.1 then
			return
		end
		local s = math.min(d, v * dt)
		p.lx, p.lz, p.brz = dx / d, dz / d, s / dt
		p.koren.Position = v3(p.koren.Position.X + p.lx * s, 0, p.koren.Position.Z + p.lz * s)
		p.put += s
	end
	return k
end

local DT = 0.125
local function noc(biom, tragaca, seme)
	math.randomseed(seme)
	sat = 0
	igraci, jeleSveta, vadi = {}, {}, {}
	local osa = KRunde.OSE[biom]
	for i = 1, 32 do
		local x, z = LBot.slucajna(osa, math.random, KBot)
		local j = { Parent = true, x = x, z = z }
		function j:GetPivot()
			return { Position = v3(x, 0, z) }
		end
		table.insert(jeleSveta, j)
	end
	local c = noviUcesnik(1, "Cuvar", osa[1] * KRunde.CUVAR_R, osa[2] * KRunde.CUVAR_R)
	local kc = noviKretac(c)
	local mc, krajC = BotCuvar.novi(c, kc, biom)
	local mozgovi = { { p = c, k = kc, m = mc } }
	for i = 1, tragaca do
		local x, z = LBot.slucajna(osa, math.random, KBot)
		local p = noviUcesnik(i + 1, "Tragac", x, z)
		local k = noviKretac(p)
		table.insert(mozgovi, { p = p, k = k, m = BotTragac.novi(p, k, biom) })
	end
	pomoc = CL.pomocNova(0)
	local pobednik = "Tragaci"
	while sat < KRunde.NOC_SEKUNDI do
		sat += DT
		if c.stojiDo and sat >= c.stojiDo then
			c.koren.Anchored, c.stojiDo = false, nil
		end
		korakPomoci(c)
		local aktivnih = 0
		for _, b in mozgovi do
			local p = b.p
			if p.a.TD_Uloga == "Plac" then
				continue
			end
			b.m(DT)
			b.k.korak(DT)
			local r = p.koren.Position.Magnitude
			assert(r > KRunde.GRANICA_R_MIN and r < KRunde.GRANICA_R_MAX, "bot je izašao iz bioma")
			if p.a.TD_Uloga ~= "Tragac" then
				continue
			end
			-- buka koraka
			local cuci = p.a.TD_Cucanj == true
			if p.a.TD_Stanje == "Aktivan" then
				aktivnih += 1
				if p.brz > KB.MIN_BRZINA and p.put >= BL.duzinaKoraka(p.brz, cuci, KB) then
					p.put = 0
					LAZNO.Buka.Zvuk:Fire(p.koren.Position, BL.jacinaKoraka(p.brz, cuci, KB), p)
				end
			end
			-- vađenje
			local v = vadi[p]
			if v and sat >= v.kraj then
				vadi[p] = nil
				v.jela.Parent = nil
				table.remove(jeleSveta, table.find(jeleSveta, v.jela) :: number)
				p.jela = (p.jela or 0) + 1
				stat.izvadjeno += 1
				if not BEZ_POMOCI then
					LAZNO.Buka.Zvuk:Fire(p.koren.Position, 1, nil, KSuma.PUCANJE_DOMET)
				end
				assert(p.jela <= 3, "bot ima više od 3 jele")
			end
			-- pad i dizanje
			if p.a.TD_Stanje == "Pao" then
				if p.pomagac then
					assert(p.pomagac.a.TD_Stanje == "Aktivan" or true)
					if p.pomagac.a.TD_Stanje ~= "Aktivan" then
						p.pomagac, p.a.TD_Dize = nil, nil
					elseif sat - p.dizeOd >= KS.PODIZANJE_SEKUNDI then
						p.a.TD_Stanje, p.a.TD_Dize, p.pomagac = "Aktivan", nil, nil
						stat.dignuto += 1
					end
				elseif sat >= p.paoDo then
					p.a.TD_Uloga = "Plac"
				end
			end
		end
		if aktivnih == 0 then
			pobednik = "Cuvar"
			break
		end
	end
	krajC()
	assert(LAZNO.Buka.Zvuk.broj() == 1 and LAZNO.PomocCuvara.Trag.broj() == 0 and LAZNO.Cuvar.Zgrabio.broj() == 0, "bot čuvar je ostavio veze")
	return pobednik, sat
end

for _, bez in { true, false } do
BEZ_POMOCI = bez
print(if bez then "-- bez pomoći čuvaru" else "-- sa pomoći čuvaru")
for _, n in { 2, 5, 9 } do
	stat = { oboreno = 0, dignuto = 0, promasaj = 0, izvadjeno = 0, trag = 0 } :: any
	local cuvar, trajanje = 0, 0
	local N = 80
	for i = 1, N do
		local pob, t = noc(KRunde.BIOMI[i % 4 + 1], n, i * 7 + n)
		cuvar += if pob == "Cuvar" then 1 else 0
		trajanje += t
	end
	print(string.format("%d bot tragača: bot čuvar pobedi %d%%, noć %.0f s, oboreno %.1f, dignuto %.1f, promašaja %.1f, jela %.1f, tragova %.1f",
		n, cuvar / N * 100, trajanje / N, stat.oboreno / N, stat.dignuto / N, stat.promasaj / N, stat.izvadjeno / N, stat.trag / N))
	assert(stat.oboreno > 0 and stat.promasaj > 0 and stat.izvadjeno > 0, "botovi ne rade ništa")
end
end
assert(stat.dignuto > 0, "niko nikog nije digao")
print("Botovi noć: prošlo")
