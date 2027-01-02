-- Test serverskog modula Spajanje sa lažnim servisima. Pokreće ga testovi/spajanje.py (umeće kod modula).
local Inventar = require("./Inventar")
local ProfilSema = require("./ProfilSema")
local KPow = require("./KonfigPowerupa")
local L = require("./SpajanjeLogika")

local vreme = 1000
local os = {
	time = function()
		return vreme
	end,
}
local petlje: { thread } = {} -- petlje koje čekaju u task.wait
local kasnije: { () -> () } = {}
local task = {
	spawn = function(fn: any, ...)
		coroutine.resume(coroutine.create(fn), ...)
	end,
	defer = function(fn: any, ...)
		local a = table.pack(...)
		table.insert(kasnije, function()
			fn(table.unpack(a, 1, a.n))
		end)
	end,
	delay = function() end,
	wait = function()
		table.insert(petlje, coroutine.running())
		coroutine.yield()
	end,
}
local function korak()
	local k, t = kasnije, petlje
	kasnije, petlje = {}, {}
	for _, fn in k do
		fn()
	end
	for _, x in t do
		local ok, greska = coroutine.resume(x)
		assert(ok, greska)
	end
end

local function signal(): any
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
		end,
		Fire = function(_, ...)
			for _, fn in fns do
				fn(...)
			end
		end,
	}
end

local igraci: { any } = {}
local izasao = signal()
local guid = 0
local servisi: any = {
	HttpService = {
		GenerateGUID = function()
			guid += 1
			return "g" .. guid
		end,
	},
	Players = {
		PlayerRemoving = izasao,
		GetPlayers = function()
			return igraci
		end,
		GetPlayerByUserId = function(_, id)
			for _, i in igraci do
				if i.UserId == id then
					return i
				end
			end
			return nil
		end,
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
local typeof: any = type
local upozorenja = 0
local warn = function(...)
	upozorenja += 1
	print(...)
end

local profili: { [any]: any } = {}
local handleri: { [string]: any } = {}
local poruke: { any } = {}
local panjevi: any, bina: any = {}, {}
local uloge: any = {}
local LAZNO: any = {
	Signal = { novi = signal },
	Profili = {
		Promenjen = signal(),
		dohvati = function(i)
			return profili[i]
		end,
		izmeni = function(i, fn)
			if not profili[i] then
				return false
			end
			fn(profili[i])
			return true
		end,
		sacuvajSada = function() end,
	},
	RemotesServer = {
		odgovaraj = function(ime, fn)
			handleri[ime] = fn
		end,
		slusaj = function(ime, fn)
			handleri[ime] = fn
		end,
		poruka = function(i, tekst)
			table.insert(poruke, { i = i, tekst = tekst })
		end,
	},
	Plac = {
		Dodeljen = signal(),
		placIgraca = function(i)
			return i.plac
		end,
	},
	PlacPrikaz = {
		osvezi = function() end,
		postaviDrug = function(plac, i, opis, ime, potvrdio)
			panjevi[i] = { opis = opis, ime = ime, potvrdio = potvrdio }
		end,
		postaviBinu = function(_, jele)
			bina = jele
		end,
	},
	Runda = {
		Pocela = signal(),
		Zavrsena = signal(),
		uloga = function(i)
			return uloge[i] or "Plac"
		end,
	},
	Otvaranje = { Otvoreno = signal(), Vidjeno = signal() },
	Ranac = { Dodeljeno = signal() },
}
LAZNO.Provera = (function(): any
	--@PROVERA@
end)()

local M = (function(): any
	--@MODUL@
end)()
M.pokreni()

local prosli, pali = 0, 0
local function test(ime: string, fn: () -> ())
	igraci, poruke, panjevi, bina, uloge = {}, {}, {}, {}, {}
	local ok, greska = pcall(fn)
	if ok then
		prosli += 1
	else
		pali += 1
		print("PAO: " .. ime .. "\n   " .. tostring(greska))
	end
	for _, i in table.clone(igraci) do
		izasao:Fire(i)
	end
end
local function jednako(a: any, b: any)
	if a ~= b then
		error("očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end
local brojac = 0
local function igrac(koliko: number, biom: string?, nivo: number?, prvo: boolean?): any
	brojac += 1
	local atributi: any = {}
	local koren: any = { Position = { X = 0, Z = 0 } }
	koren.IsA = function()
		return true
	end
	local i: any = {
		UserId = brojac,
		DisplayName = "Igrac" .. brojac,
		Parent = true,
		atributi = atributi,
		koren = koren,
		Character = {
			FindFirstChild = function()
				return koren
			end,
		},
		plac = {
			GetPivot = function()
				return {
					PointToObjectSpace = function(_, p)
						return p
					end,
				}
			end,
		},
	}
	i.GetAttribute = function(_, ime)
		return atributi[ime]
	end
	local p = ProfilSema.novi(1)
	if not prvo then
		p.tutorijal.PrvoSpajanje = true
	end
	for n = 1, koliko do
		assert(Inventar.dodajJelu(p, Inventar.novaJela(brojac .. "_" .. n, biom or "Sever", nivo or 1) :: any))
	end
	profili[i] = p
	table.insert(igraci, i)
	return i
end
local function id(i: any, n: number): string
	return profili[i].ranac[n].id
end

test("spajanje: prvo 30 s, sledeće 1 min, pokupi se tek kad je gotovo", function()
	local a = igrac(4, nil, nil, true)
	assert(handleri.Plac_Spoji(a, 1, id(a, 1), id(a, 2)))
	jednako(profili[a].mesta["1"].kraj - vreme, 30)
	jednako(select(2, handleri.Plac_Spoji(a, 1, id(a, 1), id(a, 2))), "MestoZauzeto")
	assert(handleri.Plac_Spoji(a, 2, id(a, 1), id(a, 2)))
	jednako(profili[a].mesta["2"].kraj - vreme, 60)
	jednako(select(2, handleri.Plac_Uzmi(a, 1, false)), "NijeGotovo")
	vreme += 30
	local j = handleri.Plac_Uzmi(a, 1, false)
	jednako(j.nivo, 2)
	jednako(profili[a].ranac[1].id, j.id)
	jednako(profili[a].statistika.spojeno, 1)
	jednako(profili[a].statistika.najveciNivo, 2)
	jednako(select(2, handleri.Plac_Uzmi(a, 1, false)), "NijeGotovo")
end)

test("ubrzavanje: 25 % čekanja, jednom po jeli, bez dovoljno novčića ništa", function()
	local a = igrac(4)
	assert(handleri.Plac_Spoji(a, 1, id(a, 1), id(a, 2)))
	jednako(select(2, handleri.Plac_Ubrzaj(a, 1)), "NemaNovcica")
	profili[a].novcici = 7
	jednako(select(2, handleri.Plac_Ubrzaj(a, 1)), "NemaNovcica")
	jednako(profili[a].novcici, 7)
	jednako(profili[a].mesta["1"].kraj - vreme, 60)
	profili[a].novcici = 100
	assert(handleri.Plac_Ubrzaj(a, 1))
	jednako(profili[a].novcici, 92)
	jednako(profili[a].mesta["1"].kraj - vreme, 45)
	jednako(profili[a].mesta["1"].kraj - profili[a].mesta["1"].pocetak, 60) -- traka napreduje za ono što je plaćeno
	jednako(select(2, handleri.Plac_Ubrzaj(a, 1)), "VecSkraceno") -- dupli klik ne naplaćuje
	jednako(handleri.Plac_Ubrzaj(a, 2), false) -- prazno mesto
	jednako(profili[a].novcici, 92)
	vreme += 45
	assert(handleri.Plac_Uzmi(a, 1, false))
	a.atributi.TD_Uloga = "Tragac"
	jednako(select(2, handleri.Plac_Ubrzaj(a, 1)), "Runda")
	for _, x in { 0, 11, 1.5, "1", {}, 0 / 0 } :: any do
		jednako(handleri.Plac_Ubrzaj(a, x), false)
	end
end)

test("loši zahtevi ne menjaju ništa", function()
	local a = igrac(2)
	for _, x in { { 4, id(a, 1), id(a, 2) }, { 1, id(a, 1), id(a, 1) }, { 1, "x", id(a, 2) }, { 0 / 0, id(a, 1), id(a, 2) }, { 1, {}, 5 }, { 1.5, id(a, 1), id(a, 2) } } :: any do
		jednako(handleri.Plac_Spoji(a, x[1], x[2], x[3]), false)
	end
	a.atributi.TD_Uloga = "Tragac"
	jednako(select(2, handleri.Plac_Spoji(a, 1, id(a, 1), id(a, 2))), "Runda")
	jednako(select(2, handleri.Plac_SpojiSve(a)), "Runda")
	jednako(#profili[a].ranac, 2)
	jednako(next(profili[a].mesta), nil)
end)

test("spoji sve: puni samo slobodna mesta; najviši nivo se ne spaja", function()
	local a = igrac(10)
	jednako(handleri.Plac_SpojiSve(a), 3)
	jednako(#profili[a].ranac, 4)
	jednako(handleri.Plac_SpojiSve(a), 0)
	local b = igrac(2, "Zapad", require("./KonfigProfila").NIVO_MAX)
	jednako(select(2, handleri.Plac_Spoji(b, 1, id(b, 1), id(b, 2))), "NajviseNivo")
end)

test("pun ranac: To backpack ne može, Open može i kad je ranac već preko granice", function()
	local MAX = require("./KonfigProfila").RANAC_MAX
	local a = igrac(MAX)
	profili[a].brojMesta = 4
	handleri.Plac_SpojiSve(a)
	while #profili[a].ranac < MAX do
		Inventar.dodajJelu(profili[a], Inventar.novaJela("p" .. #profili[a].ranac, "Jug", 1) :: any)
	end
	vreme += 60
	jednako(select(2, handleri.Plac_Uzmi(a, 1, false)), "RanacPun")
	assert(handleri.Plac_Uzmi(a, 1, true))
	-- ranac je sad preko granice (isto se desi kad jele iz runde uđu u pun ranac)
	jednako(#profili[a].ranac, MAX + 1)
	jednako(select(2, handleri.Plac_Uzmi(a, 2, false)), "RanacPun")
	assert(handleri.Plac_Uzmi(a, 2, true))
	jednako(profili[a].mesta["2"], nil)
end)

test("spajanje sa drugom: obojica dobiju jelu sa srećom", function()
	local a, g = igrac(1), igrac(1)
	handleri.Plac_DrugStavi(a, a.UserId, id(a, 1))
	handleri.Plac_DrugPotvrdi(a, a.UserId, true)
	jednako(panjevi[1].potvrdio, false) -- sam ne može da potvrdi
	handleri.Plac_DrugStavi(g, a.UserId, id(g, 1))
	jednako(panjevi[2].ime, g.DisplayName)
	handleri.Plac_DrugPotvrdi(a, a.UserId, true)
	jednako(next(profili[a].mesta), nil)
	handleri.Plac_DrugPotvrdi(g, a.UserId, true)
	for _, i in { a, g } do
		jednako(#profili[i].ranac, 0)
		jednako(profili[i].mesta["1"].drug, true)
	end
	jednako(panjevi[1].opis, nil)
	vreme += 60
	local j = handleri.Plac_Uzmi(g, 1, false)
	jednako(j.sreca, 0.5)
	jednako(profili[g].statistika.spojenoDrug, 1)
end)

test("drug: promena jele skida potvrdu, različite jele se ne spajaju", function()
	local a, g = igrac(1), igrac(1, "Jug")
	assert(Inventar.dodajJelu(profili[g], Inventar.novaJela("ista", "Sever", 1) :: any))
	handleri.Plac_DrugStavi(a, a.UserId, id(a, 1))
	handleri.Plac_DrugStavi(g, a.UserId, "ista")
	handleri.Plac_DrugPotvrdi(a, a.UserId, true)
	handleri.Plac_DrugStavi(g, a.UserId, id(g, 1))
	jednako(panjevi[1].potvrdio, false)
	handleri.Plac_DrugPotvrdi(g, a.UserId, true)
	handleri.Plac_DrugPotvrdi(a, a.UserId, true)
	jednako(#profili[a].ranac, 1)
	jednako(#profili[g].ranac, 2)
end)

test("drug: nema slobodnog mesta, odlazak, treći igrač i tuđa jela", function()
	local a, g, t = igrac(1), igrac(1), igrac(1)
	handleri.Plac_DrugStavi(a, a.UserId, id(a, 1))
	handleri.Plac_DrugStavi(g, a.UserId, id(t, 1))
	jednako(panjevi[2].opis, nil)
	handleri.Plac_DrugStavi(g, a.UserId, id(g, 1))
	handleri.Plac_DrugStavi(t, a.UserId, id(t, 1))
	jednako(panjevi[2].ime, g.DisplayName)
	handleri.Plac_DrugPotvrdi(t, a.UserId, true)
	jednako(panjevi[2].potvrdio, false)
	profili[g].mesta = { ["1"] = { jele = {}, kraj = 1e9 }, ["2"] = { jele = {}, kraj = 1e9 }, ["3"] = { jele = {}, kraj = 1e9 } }
	handleri.Plac_DrugPotvrdi(a, a.UserId, true)
	handleri.Plac_DrugPotvrdi(g, a.UserId, true)
	jednako(#profili[a].ranac, 1)
	jednako(#profili[g].ranac, 1)
	-- gost ode sa placa: ponuda se skida, jela ostaje njegova
	g.koren.Position = { X = 200, Z = 0 }
	korak()
	jednako(panjevi[2].opis, nil)
	jednako(#profili[g].ranac, 1)
	-- gost potroši jelu pre potvrde
	handleri.Plac_DrugStavi(t, a.UserId, id(t, 1))
	profili[t].ranac = {}
	handleri.Plac_DrugPotvrdi(a, a.UserId, true)
	handleri.Plac_DrugPotvrdi(t, a.UserId, true)
	jednako(#profili[a].ranac, 1)
	jednako(next(profili[a].mesta), nil)
end)

test("runda puni statistiku i otvara mesto 4", function()
	local a, b, c = igrac(0), igrac(0), igrac(0)
	for _ = 1, 3 do
		LAZNO.Runda.Pocela:Fire("Sever", c, { a, b })
		uloge = { [a] = "Tragac", [c] = "Cuvar" } -- b je ispao
		LAZNO.Runda.Zavrsena:Fire("Tragaci")
	end
	jednako(profili[a].statistika.prezivljeno, 3)
	jednako(profili[b].statistika.prezivljeno, 0)
	jednako(profili[b].statistika.pobede, 3)
	jednako(profili[c].statistika.pobede, 0)
	jednako(profili[c].statistika.runde, 3)
	jednako(profili[a].brojMesta, 4)
end)

test("bina: jedna jela u sredini, tri u redu, skidaju se jedna po jedna", function()
	local a = igrac(0)
	local j = { biom = "Jug", nivo = 1 }
	LAZNO.Otvaranje.Otvoreno:Fire(a, { jelaId = "x", jela = j })
	korak()
	assert(bina[2] and not bina[1])
	for n = 1, 3 do
		LAZNO.Otvaranje.Otvoreno:Fire(a, { jelaId = "t" .. n, jela = j })
	end
	korak()
	assert(bina[1] and bina[2] and bina[3])
	LAZNO.Otvaranje.Vidjeno:Fire(a, "t1")
	assert(not bina[1] and bina[2] and bina[3])
	a.atributi.TD_Uloga = "Tragac"
	korak()
	jednako(next(bina), nil)
end)

test("bina: jele iz ranca čekaju, otvorena ostaje na svom mestu, pa dođe sledeća", function()
	local a = igrac(5)
	LAZNO.Profili.Promenjen:Fire(a)
	korak()
	jednako(bina[2].id, id(a, 5)) -- najnovija u sredini
	jednako(bina[1].id, id(a, 4))
	jednako(bina[3].id, id(a, 3))
	jednako(bina[1].otvara, false)
	-- otvori levu: profil se menja i Otvoreno stiže u istom kadru
	local leva = id(a, 4)
	table.remove(profili[a].ranac, 4)
	LAZNO.Profili.Promenjen:Fire(a)
	LAZNO.Otvaranje.Otvoreno:Fire(a, { jelaId = leva, jela = { biom = "Sever", nivo = 1 } })
	korak()
	jednako(bina[1].id, leva)
	jednako(bina[1].otvara, true)
	jednako(bina[3].id, id(a, 3))
	LAZNO.Otvaranje.Vidjeno:Fire(a, leva)
	jednako(bina[1].id, id(a, 2))
	jednako(bina[1].otvara, false)
	-- nove jele iz runde sklanjaju stare
	assert(Inventar.dodajJelu(profili[a], Inventar.novaJela("nova", "Jug", 1) :: any))
	LAZNO.Ranac.Dodeljeno:Fire(a, { profili[a].ranac[5] }, "Zora")
	korak()
	jednako(bina[2].id, "nova")
	profili[a].ranac = {}
	LAZNO.Profili.Promenjen:Fire(a)
	korak()
	jednako(next(bina), nil)
end)

test("powerup: strana mora da odgovara", function()
	local a = igrac(0)
	local tr: any, cu: any
	for _, x in KPow.POWERUPI do
		if x.strana == "Tragac" then
			tr = x.id
		elseif x.strana == "Cuvar" then
			cu = x.id
		end
	end
	Inventar.dodajPowerup(profili[a], tr, 1)
	handleri.Plac_Powerup(a, "Cuvar", tr)
	jednako(profili[a].izabraniCuvar, nil)
	handleri.Plac_Powerup(a, "Cuvar", cu) -- nema ga
	jednako(profili[a].izabraniCuvar, nil)
	handleri.Plac_Powerup(a, "Tragac", tr)
	jednako(profili[a].izabraniPowerup, tr)
	handleri.Plac_Powerup(a, "Tragac", "")
	jednako(profili[a].izabraniPowerup, nil)
end)

jednako(upozorenja, 0)
print(("Spajanje (server): %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
