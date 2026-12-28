-- Test serverskih modula Ranac i JeleSuma sa lažnim servisima. Pokreće ga testovi/pokreni_jelesuma.py (umeće kod).
local Inventar = require("./Inventar")
local ProfilSema = require("./ProfilSema")
local KS = require("./KonfigSuma")
local KR = require("./KonfigRanca")
local KRunde = require("./KonfigRunde")
local RANAC_MAX = require("./KonfigProfila").RANAC_MAX
local poslednjaPoruka: { [any]: string } = {}

------------------------------------------------------------------ lažno vreme i task
local vreme = 1000
type Ceka = { nit: thread, do_: number }
local cekaju: { Ceka } = {}
local function pokreniNit(nit: thread, ...)
	local ok, sta = coroutine.resume(nit, ...)
	assert(ok, sta)
end
local task = {
	spawn = function(fn: any, ...)
		pokreniNit(coroutine.create(fn), ...)
	end,
	wait = function(s: number?)
		table.insert(cekaju, { nit = coroutine.running(), do_ = vreme + (s or 0.02) })
		coroutine.yield()
	end,
}
local otkucaj: { (number) -> () } = {}
local function prodji(s: number)
	local kraj = vreme + s
	while vreme < kraj - 1e-6 do
		vreme += 0.05
		local stari = cekaju
		cekaju = {}
		for _, c in stari do
			if c.do_ <= vreme + 1e-6 then
				pokreniNit(c.nit)
			else
				table.insert(cekaju, c)
			end
		end
		for _, fn in otkucaj do
			fn(0.05)
		end
	end
end

------------------------------------------------------------------ lažni Roblox
local function signal(): any
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
		end,
		Fire = function(_, ...)
			for _, fn in fns do
				task.spawn(fn, ...)
			end
		end,
	}
end

local V = {}
V.__index = function(a: any, k: string): any
	return if k == "Magnitude" then math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) else nil
end
local function vec(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__sub = function(a: any, b: any)
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__add = function(a: any, b: any)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
local Vector3: any = { new = vec }
local CF = {}
CF.__mul = function(a: any)
	return a
end
local CFrame: any = {
	new = function(p: any)
		return setmetatable({ Position = p }, CF)
	end,
	Angles = function()
		return setmetatable({}, CF)
	end,
}
local Enum: any = setmetatable({}, {
	__index = function()
		return setmetatable({}, {
			__index = function(_, k)
				return k
			end,
		})
	end,
})
local RaycastParams: any = { new = function()
	return {}
end }

-- instanca = tabela; typeof ih razlikuje po oznaci INST
local INST: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local typeof: any = function(x: any): string
	return if INST[x] then "Instance" else type(x)
end
local function saAtributima(o: any): any
	local atributi, signali = {} :: any, {} :: any
	o.GetAttribute = function(_, ime)
		return atributi[ime]
	end
	o.GetAttributeChangedSignal = function(_, ime)
		signali[ime] = signali[ime] or signal()
		return signali[ime]
	end
	o.SetAttribute = function(_, ime, v)
		if atributi[ime] ~= v then
			atributi[ime] = v
			if signali[ime] then
				signali[ime]:Fire()
			end
		end
	end
	return o
end
local Instance: any = {
	new = function(klasa: string)
		local o: any = saAtributima({ ClassName = klasa })
		INST[o] = true
		o.IsA = function(_, k)
			return k == klasa
		end
		o.IsDescendantOf = function()
			return o.Parent ~= nil
		end
		o.Destroy = function()
			o.Parent = nil
		end
		return o
	end,
}

local Random: any = {
	new = function()
		return {
			NextNumber = function()
				return math.random()
			end,
		}
	end,
}
local tloIma = true
local preprekaKod: ((any) -> boolean)? = nil
local workspace: any = saAtributima({
	FindFirstChild = function()
		return nil
	end,
	GetServerTimeNow = function()
		return vreme
	end,
	Raycast = function(_, od)
		return if tloIma then { Position = vec(od.X, 50, od.Z), Normal = vec(0, 1, 0) } else nil
	end,
	Spherecast = function(_, od)
		return if preprekaKod and preprekaKod(od) then {} else nil
	end,
})

local igraci: { any } = {}
local guid = 0
local servisi: any = {
	HttpService = {
		GenerateGUID = function()
			guid += 1
			return "g" .. guid
		end,
	},
	Players = {
		PlayerAdded = signal(),
		GetPlayers = function()
			return igraci
		end,
	},
	RunService = {
		Heartbeat = {
			Connect = function(_, fn)
				table.insert(otkucaj, fn)
			end,
		},
	},
}
local prazno: any = {}
prazno.WaitForChild = function()
	return prazno
end
local game: any = {
	GetService = function(_, ime)
		return servisi[ime] or prazno
	end,
}
local upozorenja = 0
local warn = function()
	upozorenja += 1
end

------------------------------------------------------------------ lažne teme
local profili: { [any]: any } = {}
local handleri: { [string]: any } = {}
local poslato: { any } = {}
local buke: { any } = {}
local preIzlaska: any
local uloge: any = {}
local LAZNO: any = {
	Signal = { novi = signal },
	Biomi = {
		uTacki = function(x: number, z: number)
			local b = if math.abs(x) > math.abs(z) then (if x > 0 then "Istok" else "Zapad") else (if z > 0 then "Jug" else "Sever")
			return { biom = b, staza = false, zona = nil }
		end,
	},
	KonfigOtvaranja = { IME_JELE = { Tragac = "Seeker Fir", Cuvar = "Listener Fir", Skin = "Wardrobe Fir" } },
	Profili = {
		dohvati = function(i)
			return profili[i]
		end,
		izmeni = function(i, fn)
			assert(profili[i], "nema profila")
			fn(profili[i])
			return true
		end,
		preIzlaska = function(fn)
			preIzlaska = fn
		end,
	},
	RemotesServer = {
		slusaj = function(ime, fn)
			handleri[ime] = fn
		end,
		posalji = function(ime, i, ...)
			assert(typeof(i) == "Instance", "remote botu")
			table.insert(poslato, { ime = ime, i = i, ... })
		end,
		poruka = function(i, tekst)
			assert(typeof(i) == "Instance", "poruka botu")
			poslednjaPoruka[i] = tekst
		end,
	},
	Buka = {
		prijavi = function(poz, jacina, izvor, vrsta, domet)
			assert(izvor == nil or typeof(izvor) == "Instance", "bot kao izvor buke")
			table.insert(buke, { poz = poz, jacina = jacina, izvor = izvor, vrsta = vrsta, domet = domet })
		end,
	},
	Runda = {
		Pocela = signal(),
		Zavrsena = signal(),
		FazaPromenjena = signal(),
		uloga = function(i)
			return uloge[i] or "Plac"
		end,
	},
}
LAZNO.Provera = (function(): any
	--@PROVERA@
end)()
LAZNO.Ranac = (function(): any
	--@RANAC@
end)()
local Ranac = LAZNO.Ranac
local JeleSuma = (function(): any
	--@SUMA@
end)()
Ranac.pokreni()
JeleSuma.pokreni()
local izvadjene: { any } = {}
JeleSuma.Izvadjena:Connect(function(ko, opis)
	table.insert(izvadjene, { ko = ko, opis = opis })
end)

------------------------------------------------------------------ pomoćno
local prosli, pali = 0, 0
local function uloga(i: any, u: string)
	uloge[i] = if u == "Plac" then nil else u
	i:SetAttribute("TD_Uloga", u)
end
local function faza(f: string)
	workspace:SetAttribute("TD_Runda_Faza", f)
	LAZNO.Runda.FazaPromenjena:Fire(f)
end
local function test(ime: string, fn: () -> ())
	table.clear(igraci)
	table.clear(poslato)
	table.clear(buke)
	table.clear(izvadjene)
	tloIma, preprekaKod, upozorenja = true, nil, 0
	uloge = {}
	local ok, greska = pcall(fn)
	if ok then
		prosli += 1
	else
		pali += 1
		print("PAO: " .. ime .. "\n   " .. tostring(greska))
	end
	for _, i in igraci do
		uloga(i, "Plac")
	end
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	faza("Plac")
end
local function jednako(a: any, b: any)
	if a ~= b then
		error("očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end
local brojac = 0
local function lik(): any
	local koren: any = { Position = vec(0, 0, 0) }
	local hum = { Health = 100 }
	return {
		koren = koren,
		FindFirstChild = function()
			return koren
		end,
		FindFirstChildOfClass = function()
			return hum
		end,
	}
end
local function igrac(uRancu: number?): any
	brojac += 1
	local i: any = saAtributima({ UserId = brojac, Parent = true, Character = lik() })
	INST[i] = true
	local p = ProfilSema.novi(1)
	for n = 1, uRancu or 0 do
		assert(Inventar.dodajJelu(p, Inventar.novaJela(brojac .. "_" .. n, "Tragac", "Sever", 1) :: any))
	end
	profili[i] = p
	table.insert(igraci, i)
	servisi.Players.PlayerAdded:Fire(i)
	return i
end
local function runda(tragaci: { any }, cuvar: any)
	for _, t in tragaci do
		uloga(t, "Tragac")
		t:SetAttribute("TD_Stanje", "Aktivan")
	end
	if cuvar then
		uloga(cuvar, "Cuvar")
	end
	workspace:SetAttribute("TD_Runda_Ukupno", #tragaci)
	workspace:SetAttribute("TD_Runda_Kraj", vreme + KRunde.NOC_SEKUNDI)
	faza("Noc")
	LAZNO.Runda.Pocela:Fire("Sever", cuvar, tragaci)
	prodji(1)
end
local function stani(ko: any, jela: any)
	ko.Character.koren.Position = jela.PrimaryPart.CFrame.Position
end
local function izvadi(i: any): boolean
	local pre = #izvadjene
	local jela = JeleSuma.slobodne()[1]
	stani(i, jela)
	handleri.Jele_Vadi(i, jela, true)
	prodji(3.3)
	handleri.Jele_Vadi(i, jela, false)
	return #izvadjene > pre
end

------------------------------------------------------------------ testovi

test("86 jela u 4 talasa, novi talas pravi buku, u zoru sve nestanu", function()
	local t = {}
	for i = 1, 9 do
		t[i] = igrac()
		t[i].Character.koren.Position = vec((i - 5) * 60, 0, -900)
	end
	runda(t, nil)
	jednako(#JeleSuma.jele(), 36)
	jednako(#buke, 0) -- prvi talas je tih
	prodji(40)
	jednako(#JeleSuma.jele(), 36)
	prodji(30) -- 70 s: drugi je sav nikao
	jednako(#JeleSuma.jele(), 54)
	assert(#buke > 0 and buke[1].jacina == KS.NICANJE_BUKA)
	prodji(45) -- 115 s
	jednako(#JeleSuma.jele(), 72)
	prodji(33) -- 148 s: sve stignu pre svitanja (150 s)
	jednako(#JeleSuma.jele(), 86)
	local plitko = 0
	for _, j in JeleSuma.jele() do
		assert(j.PrimaryPart.CFrame.Position.Z < 0, "sever")
		if j:GetAttribute("TD_Talas") == 4 and j:GetAttribute("TD_Zona") ~= 3 then
			plitko += 1 -- sme samo jela blizu igrača
		end
	end
	assert(plitko <= 9, "plitko " .. plitko)
	LAZNO.Runda.Zavrsena:Fire("Tragaci")
	jednako(#JeleSuma.jele(), 0)
	jednako(upozorenja, 0)
end)

test("svaki igrač u svakom talasu dobije jelu blizu, bez buke za čuvara; puna torba ne", function()
	local a, b = igrac(), igrac()
	a.Character.koren.Position = vec(0, 0, -600)
	b.Character.koren.Position = vec(300, 0, -1000)
	local function blizu(i: any): { any }
		local t = {}
		for _, j in JeleSuma.jele() do
			if (j.PrimaryPart.CFrame.Position - i.Character.koren.Position).Magnitude <= 125 then
				table.insert(t, j)
			end
		end
		return t
	end
	runda({ a, b }, nil)
	assert(#blizu(a) >= 1 and #blizu(b) >= 1, "prvi talas")
	for _, i in { a, b } do
		for _, j in blizu(i) do
			JeleSuma.ukloni(j)
		end
	end
	for _ = 1, 3 do
		Ranac.dodaj(b, { vrsta = "Skin", biom = "Sever" })
	end
	table.clear(buke)
	local pre = #JeleSuma.jele()
	prodji(70) -- drugi talas je gotov
	assert(#blizu(a) >= 1, "drugi talas")
	assert(#JeleSuma.jele() > pre)
end)

test("runda pukne pre 2. talasa: stari talasi ne niču u sledećoj rundi", function()
	local a = igrac()
	a.Character.koren.Position = vec(0, 0, -900)
	runda({ a }, nil)
	prodji(30)
	faza("Plac")
	jednako(#JeleSuma.jele(), 0)
	runda({ a }, nil)
	local n = #JeleSuma.jele()
	prodji(35) -- stari 2. talas bi bio sad
	jednako(#JeleSuma.jele(), n)
end)

test("nema tla ili je sve zauzeto: nema jela, ali runda ne puca", function()
	tloIma = false
	runda({ igrac() }, nil)
	jednako(#JeleSuma.jele(), 0)
	assert(upozorenja > 0)
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	tloIma = true
	preprekaKod = function(od)
		return od.X > 0
	end
	runda({ igrac() }, nil)
	assert(#JeleSuma.jele() > 0)
	for _, j in JeleSuma.jele() do
		assert(j.PrimaryPart.CFrame.Position.X <= 0, "jela u prepreci")
	end
end)

test("vađenje traje 3 s i pravi buku; pušteno ili daleko = ništa", function()
	local a = igrac()
	runda({ a }, nil)
	local j = JeleSuma.jele()[1]
	handleri.Jele_Vadi(a, j, true) -- daleko
	jednako(JeleSuma.vadi(a), nil)
	stani(a, j)
	table.clear(buke)
	handleri.Jele_Vadi(a, j, true)
	jednako(j:GetAttribute("TD_Vadi"), a.UserId)
	prodji(2.8)
	jednako(#izvadjene, 0)
	assert(#buke >= 5 and buke[1].jacina == KS.VADJENJE_BUKA, "buka " .. #buke)
	handleri.Jele_Vadi(a, j, false)
	jednako(j:GetAttribute("TD_Vadi"), nil)
	prodji(1)
	jednako(#izvadjene, 0)
	-- odmakne se usred vađenja
	handleri.Jele_Vadi(a, j, true)
	prodji(1)
	a.Character.koren.Position = vec(0, 0, 0)
	prodji(3)
	jednako(#izvadjene, 0)
	jednako(j:GetAttribute("TD_Vadi"), nil)
	-- padne usred vađenja
	stani(a, j)
	handleri.Jele_Vadi(a, j, true)
	prodji(1)
	a:SetAttribute("TD_Stanje", "Pao")
	prodji(3)
	jednako(#izvadjene, 0)
	for _, b in buke do
		assert(b.vrsta ~= "Pucanje", "puklo a nije izvađena")
	end
	a:SetAttribute("TD_Stanje", "Aktivan")
	handleri.Jele_Vadi(a, j, true)
	prodji(3.3)
	jednako(#izvadjene, 1)
	local puklo = buke[#buke]
	assert(puklo.vrsta == "Pucanje" and puklo.domet == KS.PUCANJE_DOMET and puklo.izvor == a, "jela nije pukla")
	jednako(a:GetAttribute("TD_RundaJele"), izvadjene[1].opis.vrsta)
	jednako(j.Parent, nil)
	jednako(#profili[a].ranac, 0) -- tek posle runde
end)

test("loši zahtevi: tuđa jela, čuvar, smeće", function()
	local a, b, c = igrac(), igrac(), igrac()
	runda({ a, b }, c)
	local j = JeleSuma.jele()[1]
	for _, i in { a, b, c } do
		stani(i, j)
	end
	handleri.Jele_Vadi(c, j, true)
	jednako(JeleSuma.vadi(c), nil)
	handleri.Jele_Vadi(a, j, true)
	handleri.Jele_Vadi(b, j, true)
	jednako(JeleSuma.vadi(b), nil)
	handleri.Jele_Vadi(b, j, false) -- ne prekida tuđe
	jednako(JeleSuma.vadi(a), j)
	for _, x in { 5, "x", {}, Instance.new("Model") } :: { any } do
		handleri.Jele_Vadi(b, x, true)
		handleri.Jele_Vadi(b, j, x)
	end
	jednako(JeleSuma.vadi(b), nil)
end)

test("najviše 3 po rundi; zora ih prebaci u ranac jednom", function()
	local a = igrac()
	runda({ a }, nil)
	for _ = 1, 3 do
		assert(izvadi(a))
	end
	assert(not izvadi(a), "četvrta")
	jednako(select(2, Ranac.mozeDaUzme(a)), "Pune")
	LAZNO.Runda.Zavrsena:Fire("Tragaci")
	uloga(a, "Plac")
	jednako(#profili[a].ranac, 3)
	jednako(profili[a].ranac[1].biom, "Sever")
	jednako(profili[a].ranac[1].nivo, 1)
	jednako(#poslato, 1)
	jednako(poslato[1][2], "Zora")
	jednako(poslato[1][3], 0)
	jednako(a:GetAttribute("TD_RundaJele"), nil)
end)

test("pun ranac: opet može 3, i sve tri se upišu (Nikola 28.12.)", function()
	local a, b = igrac(), igrac(RANAC_MAX)
	runda({ a, b }, nil)
	jednako(a:GetAttribute("TD_RundaMax"), 3)
	jednako(b:GetAttribute("TD_RundaMax"), 3)
	for _ = 1, 3 do
		assert(izvadi(b))
	end
	assert(not izvadi(b), "četvrta")
	LAZNO.Runda.Zavrsena:Fire("Tragaci")
	jednako(#profili[b].ranac, RANAC_MAX + 3)
	jednako(poslato[1][3], 0)
	jednako(#ProfilSema.migriraj(profili[b], 2).ranac, RANAC_MAX + 3) -- preživi čuvanje
end)

test("uhvaćen dobije jele odmah (UHVACEN_ZADRZI), izlazak ih upiše u profil", function()
	local a, b = igrac(), igrac()
	runda({ a, b }, nil)
	for _, i in { a, b } do
		assert(izvadi(i))
		assert(izvadi(i))
	end
	uloga(a, "Plac")
	jednako(#profili[a].ranac, math.min(2, KR.UHVACEN_ZADRZI))
	jednako(poslato[1][2], "Ispao")
	b.Parent = nil
	preIzlaska(b, profili[b])
	jednako(#profili[b].ranac, math.min(2, KR.UHVACEN_ZADRZI))
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	jednako(#profili[a].ranac, math.min(2, KR.UHVACEN_ZADRZI))
	jednako(#profili[b].ranac, math.min(2, KR.UHVACEN_ZADRZI))
end)

test("čuvar posle runde: 3 jele nivoa 2, i kad je ranac pun", function()
	local c = igrac(RANAC_MAX - 2)
	runda({ igrac() }, c)
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	jednako(#profili[c].ranac, RANAC_MAX - 2 + KR.CUVAR_JELA)
	jednako(profili[c].ranac[#profili[c].ranac].nivo, KR.CUVAR_NIVO)
	jednako(poslato[1].i, c)
	jednako(poslato[1][2], "Cuvar")
	jednako(poslato[1][3], 0)
end)

test("botovi: vade kao igrači, najviše 3, bez profila i bez poruka", function()
	local a = igrac()
	local bot: any = saAtributima({ UserId = -1, Character = lik() })
	local botCuvar: any = saAtributima({ UserId = -2, Character = lik() })
	runda({ a, bot }, botCuvar)
	for n = 1, 4 do
		local j = JeleSuma.slobodne()[1]
		bot.Character.koren.Position = vec(0, 0, 0) -- sledeća jela je možda par prethodne
		jednako(JeleSuma.uzmiBot(bot, j), false) -- daleko
		stani(bot, j)
		jednako(JeleSuma.uzmiBot(bot, j), n <= 3)
		if n <= 3 then
			jednako(j:GetAttribute("TD_Vadi"), -1)
			assert(not table.find(JeleSuma.slobodne(), j))
			prodji(3.3)
			jednako(JeleSuma.vadi(bot), nil)
			jednako(#izvadjene, n)
		end
	end
	LAZNO.Runda.Zavrsena:Fire("Tragaci")
	jednako(#poslato, 0) -- igrač nema jela, bot čuvar nema profil
end)

print(("JeleSuma + Ranac (server): %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
