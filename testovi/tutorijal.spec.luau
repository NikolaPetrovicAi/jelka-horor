-- Testovi tutorijala: koraci (TutorijalLogika) i server (Tutorijal) sa lažnim servisima.
-- Pokreće ga testovi/pokreni_tutorijal.py (umeće kod modula).
local K = require("./KonfigTutorijala")
local L = require("./TutorijalLogika")
local Inventar = require("./Inventar")
local ProfilSema = require("./ProfilSema")
local RundaLogika = require("./RundaLogika")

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
local function jednako(x: any, y: any)
	if x ~= y then
		error("očekivano " .. tostring(y) .. ", dobijeno " .. tostring(x), 2)
	end
end

------------------------------------------------------------------ koraci
local function s(promene: any): any
	local t: any = {
		tutorijal = { [K.POKLON] = true },
		uloga = "Plac",
		faza = "Plac",
		aktivan = true,
		uTorbi = 0,
		moze = true,
		bliziJele = false,
		novcica = 0,
		imaNovcica = true,
		cucao = false,
		od = {},
		uUlozi = 60,
		jelaURancu = false,
		imaPar = false,
		birajPowerup = false,
		glasao = false,
		preskace = false,
	}
	for k, v in promene do
		t[k] = v
	end
	return t
end
local OTVORIO = { [K.POKLON] = true, [K.PRVO_OTVARANJE] = true }
local POSLE = { [K.POKLON] = true, [K.PRVO_OTVARANJE] = true, [K.RUNDA] = true }

test("plac pre prve runde", function()
	jednako(L.korak(s({ jelaURancu = true })), "Otvori")
	jednako(L.korak(s({ tutorijal = OTVORIO, birajPowerup = true })), "Powerup")
	jednako(L.korak(s({ tutorijal = OTVORIO, birajPowerup = true, faza = "Glasanje" })), "Glasaj")
	jednako(L.korak(s({ tutorijal = OTVORIO, faza = "Glasanje", glasao = true })), "Cekaj")
	jednako(L.korak(s({ tutorijal = OTVORIO })), "Cekaj")
	jednako(L.korak(s({ tutorijal = OTVORIO, faza = "Noc" })), "CekaNoc")
	jednako(L.korak(s({ tutorijal = OTVORIO, preskace = true })), nil)
end)
test("prva runda", function()
	local function r(p: any): string?
		p.uloga, p.faza = "Tragac", p.faza or "Noc"
		return L.korak(s(p))
	end
	jednako(r({}), "Nadji")
	jednako(r({ bliziJele = true }), "Izvadi")
	jednako(r({ uTorbi = 1 }), "Novcici")
	jednako(r({ uTorbi = 1, novcica = K.NOVCICA }), "Zasto")
	jednako(r({ uTorbi = 1, imaNovcica = false }), "Cucni")
	jednako(r({ uTorbi = 1, od = { Novcici = K.TRAJE.Novcici } }), "Cucni") -- nije našao: ne smaramo ga
	local video = { Novcici = 20, Zasto = K.TRAJE.Zasto }
	jednako(r({ uTorbi = 1, novcica = 4, od = video }), "Cucni")
	jednako(r({ uTorbi = 1, novcica = 4, od = video, cucao = true }), "Prezivi")
	video = { Novcici = 20, Zasto = 9, Cucni = K.TRAJE.Cucni, Prezivi = K.TRAJE.Prezivi }
	jednako(r({ uTorbi = 1, novcica = 4, od = video }), nil) -- tekst ne stoji celu noć
	jednako(r({ moze = false, cucao = true, faza = "Svitanje" }), "Prezivi")
	jednako(r({ aktivan = false }), nil)
	jednako(r({ faza = "Kraj" }), nil)
	jednako(r({ tutorijal = POSLE }), nil)
end)
test("posle runde i kraj", function()
	jednako(L.korak(s({ tutorijal = POSLE, imaPar = true })), "Spoji")
	jednako(L.korak(s({ tutorijal = POSLE })), nil)
	jednako(L.korak(s({ tutorijal = { [K.POKLON] = true, [K.KRAJ] = true }, jelaURancu = true })), nil)
	jednako(L.korak(s({ tutorijal = {}, jelaURancu = true })), nil)
end)
test("saveti za Listener-a idu redom i samo prvi put", function()
	local function c(t: number, tut: any?): string?
		return L.korak(s({ uloga = "Cuvar", faza = "Noc", uUlozi = t, tutorijal = tut or { [K.KRAJ] = true } }))
	end
	jednako(c(1), nil)
	jednako(c(K.CUVAR_OD + 1), "CuvarSlusaj")
	jednako(c(K.CUVAR_OD + K.CUVAR_SAVET + 1), "CuvarTalasi")
	jednako(c(K.CUVAR_OD + 2 * K.CUVAR_SAVET + 1), "CuvarZgrabi")
	jednako(c(K.CUVAR_OD + 3 * K.CUVAR_SAVET + 1), nil)
	jednako(c(K.CUVAR_OD + 1, { [K.CUVAR] = true }), nil)
end)
test("tekst postoji za svaki uređaj, bez zaostalih {}", function()
	for korak in K.TEKST do
		for _, u in { "Tastatura", "Dodir", "Gamepad" } do
			local n, o = L.tekst(korak, u)
			assert(n ~= "" and o ~= "" and not string.find(o, "[{}]"), korak .. " " .. u)
		end
	end
	assert(string.find((select(2, L.tekst("Gotovo", "Dodir"))), "got " .. K.NAGRADA_NOVCICA .. " coins", 1, true), "nagrada u tekstu")
end)
test("nov igrač ne može da bude Listener dok ima drugih", function()
	jednako(L.prvaRunda({ [K.POKLON] = true }), true)
	jednako(L.prvaRunda(POSLE), false)
	jednako(L.prvaRunda({}), false)
	for i = 0, 99 do
		jednako(RundaLogika.izaberiCuvara({ 0, 1, 0 }, i / 100), 2)
	end
	local svi = {}
	for i = 0, 99 do
		svi[RundaLogika.izaberiCuvara({ 0, 0, 0 }, i / 100)] = true
	end
	assert(svi[1] and svi[2] and svi[3], "svi novi: bilo ko")
end)

------------------------------------------------------------------ server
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
local red: { () -> () } = {}
local task: any = {
	spawn = function(fn: any, ...)
		fn(...)
	end,
	defer = function(fn: any)
		table.insert(red, fn)
	end,
	delay = function(_, fn: any)
		table.insert(red, fn)
	end,
}
local function pusti()
	while #red > 0 do
		(table.remove(red, 1) :: any)()
	end
end
local Random: any = { new = function()
	return { NextInteger = function(_, a, b)
		return math.random(a, b)
	end }
end }
local igraci: { any } = {}
local prazno: any = {}
prazno.WaitForChild = function()
	return prazno
end
local guid = 0
local servisi: any = {
	Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function()
		return igraci
	end },
	HttpService = { GenerateGUID = function()
		guid += 1
		return "g" .. guid
	end },
}
local game: any = { GetService = function(_, ime)
	return servisi[ime] or prazno
end }
local profili: { [any]: any } = {}
local poruke: { [any]: string } = {}
local remote: any
local proba: any
local pravi: { [any]: any } = {}
local vlasnik: any = nil
local novciciBlizu: { [any]: number } = {}
local Promenjen = signal()
local LAZNO: any = {
	Profili = {
		Ucitan = signal(),
		Promenjen = Promenjen,
		dohvati = function(i)
			return profili[i]
		end,
		izmeni = function(i, fn)
			fn(profili[i])
			Promenjen:Fire(i, profili[i])
			return true
		end,
		proba = function(i, da)
			if (pravi[i] ~= nil) == da then
				return false
			end
			if da then
				pravi[i], profili[i] = profili[i], ProfilSema.novi(2000)
			else
				profili[i], pravi[i] = pravi[i], nil
			end
			Promenjen:Fire(i, profili[i])
			return true
		end,
	},
	SmeProbu = function(i)
		return i == vlasnik
	end,
	Signal = { novi = signal },
	RemotesServer = {
		slusaj = function(ime, fn)
			if ime == "Tutorijal_Proba" then
				proba = fn
			else
				remote = fn
			end
		end,
		odgovaraj = function() end,
		posalji = function() end,
		poruka = function(i, tekst)
			poruke[i] = tekst
		end,
	},
	Runda = { Preskocio = signal() },
	Novcici = { dodajBlizu = function(i)
		novciciBlizu[i] = (novciciBlizu[i] or 0) + 1
		return true
	end },
}
local M = (function(): any
	--@MODUL@
end)()
M.pokreni()

local function igrac(menjaj: ((any) -> ())?): (any, any)
	local a, slusa = {} :: any, {} :: any
	local i: any = { Parent = true }
	i.GetAttribute = function(_, k)
		return a[k]
	end
	i.SetAttribute = function(_, k, v)
		a[k] = v
		if slusa[k] then
			slusa[k]:Fire()
		end
	end
	i.GetAttributeChangedSignal = function(_, k)
		slusa[k] = slusa[k] or signal()
		return slusa[k]
	end
	local p = ProfilSema.novi(1000)
	if menjaj then
		menjaj(p)
	end
	servisi.Players.PlayerAdded:Fire(i)
	i:SetAttribute("TD_Uloga", "Plac")
	profili[i] = p
	LAZNO.Profili.Ucitan:Fire(i, p)
	return i, p
end
local function runda(i: any, uloga: string)
	i:SetAttribute("TD_Uloga", uloga)
	i:SetAttribute("TD_Uloga", "Plac")
	pusti()
end
local function spoji(i: any)
	LAZNO.Profili.izmeni(i, function(q)
		q.tutorijal.PrvoSpajanje = true
	end)
	pusti()
end

test("nov igrač dobije tačno jednu jelu, i kad ponovo uđe", function()
	local i, p = igrac()
	jednako(#p.ranac, 1)
	jednako(p.ranac[1].nivo, 1)
	LAZNO.Profili.Ucitan:Fire(i, p)
	jednako(#p.ranac, 1)
	jednako(ProfilSema.migriraj(p, 2000).tutorijal[K.POKLON], true)
end)
test("stari igrač ne vidi tutorijal i ne dobija poklon", function()
	local _, p = igrac(function(q)
		q.statistika.runde = 4
	end)
	jednako(#p.ranac, 0)
	jednako(p.tutorijal[K.KRAJ], true)
	jednako(p.tutorijal[K.CUVAR], true)
end)
test("ceo put: runda, poklon za par, spajanje, novčići jednom", function()
	local i, p = igrac()
	runda(i, "Tragac")
	jednako(p.tutorijal[K.RUNDA], true)
	jednako(#p.ranac, 2)
	jednako((Inventar.mozeNaMesto(p, p.ranac[1].id, p.ranac[2].id)), true)
	runda(i, "Tragac")
	jednako(#p.ranac, 2)
	jednako(p.tutorijal[K.KRAJ], nil)
	spoji(i)
	jednako(p.tutorijal[K.KRAJ], true)
	jednako(p.novcici, K.NAGRADA_NOVCICA)
	spoji(i)
	jednako(p.novcici, K.NAGRADA_NOVCICA)
end)
test("prva jela u torbi: novčići blizu, jednom po rundi i samo u prvoj rundi", function()
	local i = igrac()
	i:SetAttribute("TD_Uloga", "Tragac")
	i:SetAttribute("TD_RundaJele", "")
	jednako(novciciBlizu[i], nil)
	i:SetAttribute("TD_RundaJele", "a")
	i:SetAttribute("TD_RundaJele", "a,b")
	jednako(novciciBlizu[i], 1)
	i:SetAttribute("TD_Uloga", "Plac")
	pusti()
	i:SetAttribute("TD_Uloga", "Tragac")
	i:SetAttribute("TD_RundaJele", "a")
	jednako(novciciBlizu[i], 1)
end)
test("prazan ranac: dve jele; već ima par: ništa", function()
	local i, p = igrac()
	p.ranac = {}
	runda(i, "Tragac")
	jednako(#p.ranac, 2)
	local j, q = igrac()
	Inventar.dodajJelu(q, Inventar.novaJela("a", "Jug", 1) :: any)
	Inventar.dodajJelu(q, Inventar.novaJela("b", "Jug", 1) :: any)
	poruke[j] = nil :: any
	runda(j, "Tragac")
	jednako(#q.ranac, 3)
	jednako(poruke[j], nil)
end)
test("Leave round se ne računa, sledeća cela runda se računa", function()
	local i, p = igrac()
	i:SetAttribute("TD_Uloga", "Tragac")
	LAZNO.Runda.Preskocio:Fire(i)
	i:SetAttribute("TD_Uloga", "Plac")
	pusti()
	jednako(p.tutorijal[K.RUNDA], nil)
	runda(i, "Tragac")
	jednako(p.tutorijal[K.RUNDA], true)
end)
test("Listener runda pamti samo savete za Listener-a", function()
	local i, p = igrac()
	runda(i, "Cuvar")
	jednako(p.tutorijal[K.CUVAR], true)
	jednako(p.tutorijal[K.RUNDA], nil)
end)
test("preskakanje: kraj bez nagrade", function()
	local i, p = igrac()
	remote(i)
	jednako(p.tutorijal[K.KRAJ], true)
	spoji(i)
	jednako(p.novcici, 0)
	runda(i, "Tragac")
	jednako(#p.ranac, 1)
end)
test("Test tutorial: samo vlasnik, samo na placu, od početka i nazad", function()
	local i, p = igrac(function(q)
		q.statistika.runde = 4
		q.novcici = 77
	end)
	local sat = os.clock() + K.POSLE_ULOGE + 0.1
	vlasnik = nil
	proba(i, true)
	jednako(profili[i], p)
	vlasnik = i
	proba(i, true) -- tek se vratio na plac
	jednako(profili[i], p)
	while os.clock() < sat do
	end
	proba(i, "da")
	jednako(profili[i], p)
	proba(i, true)
	local t = profili[i]
	assert(t ~= p, "nov profil")
	jednako(#t.ranac, 1)
	jednako(t.novcici, 0)
	jednako(t.tutorijal[K.KRAJ], nil)
	jednako(i:GetAttribute("TD_TutProba"), true)
	proba(i, false)
	jednako(profili[i], p)
	jednako(p.novcici, 77)
	jednako(#p.ranac, 0)
	jednako(i:GetAttribute("TD_TutProba"), nil)
	proba(i, true)
	i:SetAttribute("TD_Uloga", "Tragac")
	local uProbi = profili[i]
	proba(i, false)
	jednako(profili[i], uProbi)
end)

------------------------------------------------------------------ pravi modul Profili: proba se nikad ne čuva
test("Profili.proba: u DataStore ide samo pravi profil, i pri izlasku", function()
	local zapis: any = { profil = ProfilSema.novi(1000) }
	zapis.profil.novcici = 50
	servisi.DataStoreService = { GetDataStore = function()
		return { UpdateAsync = function(_, _, fn)
			local n = fn(zapis)
			if n then
				zapis = n
			end
		end }
	end }
	servisi.RunService = { IsStudio = function()
		return false
	end }
	servisi.Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function()
		return {}
	end }
	local game: any = { JobId = "j", BindToClose = function() end, GetService = game.GetService }
	local task: any = {
		spawn = function(fn, ...)
			coroutine.wrap(fn)(...)
		end,
		wait = coroutine.yield,
		delay = function() end,
	}
	local Instance: any = { new = function()
		return {}
	end }
	local P = (function(): any
		--@PROFILI@
	end)()
	P.pokreni()
	local i: any = { Parent = true, UserId = 1, SetAttribute = function() end, FindFirstChild = function() end }
	servisi.Players.PlayerAdded:Fire(i)
	jednako(P.dohvati(i).novcici, 50)
	jednako(P.proba(i, false), false)
	jednako(P.proba(i, true), true)
	jednako(P.proba(i, true), false)
	jednako(P.dohvati(i).novcici, 0)
	P.izmeni(i, function(q)
		q.novcici = 999
	end)
	P.sacuvajSada(i)
	jednako(zapis.profil.novcici, 50)
	jednako(P.proba(i, false), true)
	jednako(P.dohvati(i).novcici, 50)
	P.proba(i, true)
	P.izmeni(i, function(q)
		q.novcici = 999
	end)
	servisi.Players.PlayerRemoving:Fire(i)
	jednako(zapis.profil.novcici, 50)
	jednako(zapis.zakljucano, nil)
	assert(zapis.profil.poslednjiIzlazak > 1000, "vreme izlaska")
end)

print(("Tutorijal: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi nisu prošli")
end
