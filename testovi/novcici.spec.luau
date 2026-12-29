-- Test modula Novcici sa lažnim servisima. Pokreće ga testovi/pokreni_novcici.py (umeće kod modula).
local K = require("./KonfigNovcica")
local L = require("./NovciciLogika")

local V = {}
V.__index = V
local function vec(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__add = function(a: any, b: any)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
local Vector3: any = { new = vec }
local Enum: any = { RaycastFilterType = { Include = 1, Exclude = 2 } }
local RaycastParams: any = { new = function()
	return {}
end }
local OverlapParams: any = RaycastParams
local Random: any = { new = function()
	return { NextNumber = function()
		return math.random()
	end }
end }

local function signal(): any
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
		end,
		Fire = function(_, ...)
			for _, fn in fns do
				coroutine.wrap(fn)(...)
			end
		end,
	}
end

local ceka: { thread } = {}
local task = {
	spawn = function(fn: any, ...)
		coroutine.wrap(fn)(...)
	end,
	wait = function()
		table.insert(ceka, coroutine.running())
		coroutine.yield()
	end,
}
local function pustiSve()
	while #ceka > 0 do
		local t = ceka
		ceka = {}
		for _, n in t do
			local ok, g = coroutine.resume(n)
			assert(ok, g)
		end
	end
end

local jeIgrac: { [any]: boolean } = {}
local typeof: any = function(x: any)
	return if jeIgrac[x] then "Instance" else type(x)
end
local igraci: { any } = {}
local otkucaj = signal()
local zauzeto = false -- true = svuda stoji nešto čvrsto
local workspace: any = {
	FindFirstChild = function()
		return nil
	end,
	Raycast = function(_, od)
		return { Position = vec(od.X, 10, od.Z), Normal = { Y = 1 } }
	end,
	GetPartBoundsInRadius = function()
		return if zauzeto then { 1 } else {}
	end,
}
local prazno: any = {}
prazno.WaitForChild = function()
	return prazno
end
local servisi: any = {
	Players = {
		PlayerAdded = signal(),
		GetPlayers = function()
			return igraci
		end,
	},
	RunService = { Heartbeat = otkucaj },
}
local game: any = { GetService = function(_, ime)
	return servisi[ime] or prazno
end }

local profili: { [any]: any } = {}
local poslato: { any } = {}
local poruke: { [any]: string } = {}
local uloge: { [any]: string } = {}
local preIzlaska: any
local LAZNO: any = {
	Profili = {
		izmeni = function(i, fn)
			fn(profili[i])
			return true
		end,
		preIzlaska = function(fn)
			preIzlaska = fn
		end,
	},
	RemotesServer = {
		posalji = function(ime, i, ...)
			table.insert(poslato, { ime = ime, i = i, a = { ... } })
		end,
		poruka = function(i, tekst)
			poruke[i] = tekst
		end,
	},
	Biomi = { uTacki = function()
		return { biom = "Sever" }
	end },
	Runda = {
		Pocela = signal(),
		Zavrsena = signal(),
		Preskocio = signal(),
		FazaPromenjena = signal(),
		uloga = function(i)
			return uloge[i] or "Plac"
		end,
	},
	Skrivanje = { Oboren = signal() },
}

local function igrac(ime: string): any
	local atributi, slusa = {} :: any, {} :: any
	local koren = { Position = vec(0, 10, 0) }
	local i: any = { ime = ime, UserId = #igraci + 1, Parent = true, koren = koren }
	i.Character = { FindFirstChild = function()
		return koren
	end }
	i.GetAttribute = function(_, k)
		return atributi[k]
	end
	i.SetAttribute = function(_, k, v)
		if atributi[k] ~= v then
			atributi[k] = v
			if slusa[k] then
				slusa[k]:Fire()
			end
		end
	end
	i.GetAttributeChangedSignal = function(_, k)
		slusa[k] = slusa[k] or signal()
		return slusa[k]
	end
	jeIgrac[i] = true
	profili[i] = { novcici = 0 }
	table.insert(igraci, i)
	return i
end
local a, b, c = igrac("a"), igrac("b"), igrac("c")
local bot: any = { UserId = -1 }

local M = (function(): any
	--@MODUL@
end)()
M.pokreni()

local prosli, pali = 0, 0
local function test(ime: string, fn: () -> ())
	for _, i in igraci do
		profili[i].novcici = 0
		i.koren.Position = vec(0, 10, 0)
		i.Parent = true
	end
	zauzeto = false
	poslato, poruke = {}, {}
	local ok, greska = pcall(fn)
	if ok then
		prosli += 1
	else
		pali += 1
		print("PAO: " .. ime .. "\n   " .. tostring(greska))
	end
	LAZNO.Runda.FazaPromenjena:Fire("Plac")
end
local function jednako(x: any, y: any)
	if x ~= y then
		error("očekivano " .. tostring(y) .. ", dobijeno " .. tostring(x), 2)
	end
end
local function uloga(i: any, u: string)
	uloge[i] = u
	i:SetAttribute("TD_Uloga", u)
	i:SetAttribute("TD_Stanje", "Aktivan")
end
local function pocni(cuvar: any, tragaci: { any }): { any }
	if cuvar then
		if jeIgrac[cuvar] then
			uloga(cuvar, "Cuvar")
		end
	end
	for _, t in tragaci do
		if jeIgrac[t] then
			uloga(t, "Tragac")
		end
	end
	LAZNO.Runda.Pocela:Fire("Sever", cuvar, tragaci)
	pustiSve()
	local mesta = {}
	for _, x in poslato do
		if x.ime == "Novcici_Mesta" then
			mesta = x.a[1]
		end
	end
	return mesta
end
local function stani(i: any, m: any)
	i.koren.Position = vec(m.X, m.Y + 1, m.Z)
	otkucaj:Fire(1)
end

test("logika: grupe, zone i nagrade", function()
	jednako(L.brojGrozdova(9), 67)
	for _ = 1, 200 do
		local g = L.grozd(0, 0, math.random)
		assert(#g >= K.GROZD[1] and #g <= K.GROZD[2])
		for i = 2, #g do
			local d = math.sqrt((g[i].x - g[i - 1].x) ^ 2 + (g[i].z - g[i - 1].z) ^ 2)
			assert(math.abs(d - K.KORAK) < 1e-6)
		end
		local z = L.zona(math.random)
		assert(z >= 1 and z <= 3)
	end
	jednako(L.nagradaTragaca(false), 10)
	jednako(L.nagradaTragaca(true), 25)
	jednako(L.nagradaCuvara(0, 9), 10)
	jednako(L.nagradaCuvara(9, 9), 65)
	jednako(L.nagradaCuvara(0, 0), 10)
end)

test("mesta dobiju samo tragači, novčić uzme ko prvi stigne", function()
	local mesta = pocni(c, { a, b, bot })
	assert(#mesta > 100, #mesta)
	for _, x in poslato do
		assert(x.i ~= c)
	end
	stani(a, mesta[1])
	local n = a:GetAttribute("TD_RundaNovcici")
	assert(n >= 1)
	stani(b, mesta[1])
	jednako(b:GetAttribute("TD_RundaNovcici"), 0)
	jednako(profili[a].novcici, 0) -- u profil tek na kraju
	stani(c, mesta[20])
	jednako(c:GetAttribute("TD_RundaNovcici"), nil)
	b:SetAttribute("TD_Stanje", "Pao") -- dok puzi ne skuplja
	stani(b, mesta[40])
	jednako(b:GetAttribute("TD_RundaNovcici"), 0)
end)

test("kraj: preživeo, ispao i Listener; ništa se ne plati dva puta", function()
	local mesta = pocni(c, { a, b })
	stani(a, mesta[1])
	stani(b, mesta[30])
	local na, nb = a:GetAttribute("TD_RundaNovcici"), b:GetAttribute("TD_RundaNovcici")
	LAZNO.Skrivanje.Oboren:Fire(b)
	LAZNO.Skrivanje.Oboren:Fire(b)
	uloga(b, "Plac")
	jednako(profili[b].novcici, nb) -- zadrži nađeno čim ispadne
	LAZNO.Runda.Zavrsena:Fire("Tragaci")
	jednako(profili[a].novcici, na + 25)
	jednako(profili[b].novcici, nb + 10)
	jednako(profili[c].novcici, 10 + 20)
	local javljeno: { [any]: { number } } = {}
	for _, x in poslato do
		if x.ime == "Novcici_Nagrada" then
			javljeno[x.i] = javljeno[x.i] or {}
			table.insert(javljeno[x.i], x.a[1])
		end
	end
	jednako(table.concat(javljeno[a], ","), tostring(na + 25))
	jednako(table.concat(javljeno[b], ","), nb .. ",10") -- nađeno čim ispadne, nagrada na kraju runde
	jednako(table.concat(javljeno[c], ","), "30")
	uloga(a, "Plac")
	uloga(c, "Plac")
	LAZNO.Runda.FazaPromenjena:Fire("Plac")
	jednako(profili[a].novcici, na + 25)
	jednako(profili[c].novcici, 30)
	jednako(a:GetAttribute("TD_RundaNovcici"), nil)
	stani(a, mesta[50])
	jednako(profili[a].novcici, na + 25)
end)

test("sam izašao: samo nađeno; izašao iz igre: nađeno ide u profil", function()
	local mesta = pocni(c, { a, b })
	stani(a, mesta[1])
	local na = a:GetAttribute("TD_RundaNovcici")
	LAZNO.Runda.Preskocio:Fire(a)
	uloga(a, "Plac")
	stani(b, mesta[30])
	local nb = b:GetAttribute("TD_RundaNovcici")
	preIzlaska(b, profili[b])
	b.Parent = nil
	LAZNO.Runda.Zavrsena:Fire("Tragaci")
	jednako(profili[a].novcici, na)
	jednako(profili[b].novcici, nb)
end)

test("runda pukne ili nema mesta: bez greške, nađeno ostaje", function()
	local mesta = pocni(nil, { a })
	stani(a, mesta[1])
	local na = a:GetAttribute("TD_RundaNovcici")
	LAZNO.Runda.FazaPromenjena:Fire("Plac")
	jednako(profili[a].novcici, na)
	zauzeto = true
	jednako(#pocni(nil, { a }), 0)
end)

print(("Novcici: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
