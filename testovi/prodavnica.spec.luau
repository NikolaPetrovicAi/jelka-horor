-- Test prodavnice sa lažnim servisima. Pokreće ga testovi/pokreni_prodavnica.py (umeće kod modula).
local K = require("./KonfigProdavnice")
local L = require("./ProdavnicaLogika")
local KP = require("./KonfigProfila")
local ProfilSema = require("./ProfilSema")
local Inventar = require("./Inventar")
local SP = require("./SpajanjeLogika")

local prosli, pali = 0, 0
local function test(ime: string, fn: () -> ())
	local ok, g = pcall(fn)
	if ok then
		prosli += 1
	else
		pali += 1
		print("PAO: " .. ime .. "\n  " .. tostring(g))
	end
end
local function jednako(a: any, b: any, opis: string?)
	if a ~= b then
		error(("%s: dobijeno %s, očekivano %s"):format(opis or "", tostring(a), tostring(b)), 2)
	end
end

------------------------------------------------------------------ lažni Roblox
local typeof: any = function(x)
	return if type(x) == "table" and x.jeInstanca then "Instance" else type(x)
end
local task = {
	wait = function() end,
	spawn = function(fn, ...)
		fn(...)
	end,
	delay = function(_, fn)
		fn()
	end,
}
local warn = function() end
local Enum: any = {
	ProductPurchaseDecision = { PurchaseGranted = "DA", NotProcessedYet = "JOS" },
	CreatorType = { User = "User" },
}
local prazno: any = {}
prazno.WaitForChild = function()
	return prazno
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
local function atributi(): any
	local a = {}
	return {
		atr = a,
		SetAttribute = function(_, k, v)
			a[k] = v
		end,
		GetAttribute = function(_, k)
			return a[k]
		end,
	}
end
local workspace: any = atributi()
local igraci: { any } = {}
local profili: { [any]: any } = {}
local pasovi: { [number]: boolean } = {}
local promptovi: { any } = {}
local zabranjeno, cuvanjeRadi, proba, studio = false, true, false, false
local guid = 0
local MPS: any = {
	PromptGamePassPurchaseFinished = signal(),
	PromptProductPurchase = function(_, i, id)
		table.insert(promptovi, { i, id })
	end,
	PromptGamePassPurchase = function(_, i, id)
		table.insert(promptovi, { i, id })
	end,
	UserOwnsGamePassAsync = function(_, _, id)
		return pasovi[id] == true
	end,
}
local servisi: any = {
	MarketplaceService = MPS,
	HttpService = { GenerateGUID = function()
		guid += 1
		return "g" .. guid
	end },
	PolicyService = { GetPolicyInfoForPlayerAsync = function()
		return { ArePaidRandomItemsRestricted = zabranjeno }
	end },
	RunService = { IsStudio = function()
		return studio
	end },
	Players = {
		PlayerAdded = signal(),
		PlayerRemoving = signal(),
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
local game: any = { CreatorType = "User", CreatorId = 1, GetService = function(_, ime)
	return servisi[ime] or prazno
end }
local handler: any = nil
local zavrsi: any = nil
local LAZNO: any = {
	Provera = (function()
--@PROVERA@
	end)(),
	TutorijalLogika = { prvaRunda = function(t)
		return t.nov == true
	end },
	RemotesServer = {
		poruka = function() end,
		odgovaraj = function(ime, fn)
			if ime == "Prodavnica_Zavrsi" then
				zavrsi = fn
			else
				handler = fn
			end
		end,
	},
	Profili = {
		dohvati = function(i)
			return profili[i]
		end,
		cekaj = function(i)
			return profili[i]
		end,
		uProbi = function()
			return proba
		end,
		izmeni = function(i, fn)
			fn(profili[i])
			return true
		end,
		sacuvajSada = function()
			return cuvanjeRadi
		end,
	},
}

local M = (function()
--@MODUL@
end)()
M.pokreni()

local function igrac(id: number): any
	local i = atributi()
	i.jeInstanca = true
	i.UserId, i.Parent = id, true
	profili[i] = ProfilSema.novi(1)
	table.insert(igraci, i)
	servisi.Players.PlayerAdded:Fire(i)
	return i
end
local function racun(i: any, kljuc: string, id: string): string
	return MPS.ProcessReceipt({ PlayerId = i.UserId, ProductId = K.PROIZVODI[kljuc].id, PurchaseId = id })
end

------------------------------------------------------------------
test("svaka stavka ima proizvod ili pas, i natpis za svako dugme", function()
	for _, s in K.STAVKE do
		jednako(#s.kupi, #s.natpisi, s.id)
		for _, k in s.kupi do
			assert(if s.pas then K.PASOVI[k] else K.PROIZVODI[k], k)
			if s.id == "Novcici" then
				assert(L.slucajno(k), "novčići ubrzavaju jele, pa važi ista Roblox zabrana")
			else
				jednako(L.slucajno(k), s.sanse, k .. ": šanse se prikazuju tačno kad ima sreće")
			end
		end
	end
end)

test("kupljene jele imaju najviše zvezdica; skuplji paket novčića se više isplati", function()
	jednako(K.NIVO, KP.NIVO_MAX)
	for _, s in K.STAVKE do
		if s.id == "Novcici" then
			local pre, prvi = -1, s.kupi[1]
			for i, k in s.kupi do
				local n, n1 = K.PROIZVODI[k].novcici :: number, K.PROIZVODI[prvi].novcici :: number
				jednako((s.natpisi[i]:gsub(",", "")), tostring(n), "natpis = količina")
				local v = L.visak(n, K.PREDLOG_CENA[k], n1, K.PREDLOG_CENA[prvi])
				assert(v > pre, k)
				pre = v
			end
		end
		for _, k in s.kupi do
			assert(K.PREDLOG_CENA[k], k)
		end
	end
	jednako(L.usteda(249, 12 * 299 / 5), 65)
	jednako(L.usteda(100, 100), 0)
	jednako(L.usteda(100, 50), 0)
	jednako(L.visak(5, 0, 1, 1), 0)
end)

test("isporuka: jele u izabranom biomu, isti račun samo jednom", function()
	igraci = {}
	local a = igrac(1)
	jednako(a.atr.TD_Shop, true, "vlasnik vidi")
	jednako(handler(a, "Jela5", "Zapad"), true)
	jednako(promptovi[#promptovi][2], K.PROIZVODI.Jela5.id)
	jednako(#profili[a].ranac, 0, "ništa pre plaćanja")
	jednako(racun(a, "Jela5", "r1"), "DA")
	jednako(racun(a, "Jela5", "r1"), "DA")
	jednako(#profili[a].ranac, 5)
	for _, j in profili[a].ranac do
		jednako(j.biom .. j.nivo .. tostring(j.kupljena), "Zapad4true")
	end
	jednako(racun(a, "Jela5", "r2"), "DA")
	jednako(#profili[a].ranac, 10)
end)

test("čuvanje ne uspe: Roblox javlja ponovo, jele nisu duple", function()
	igraci = {}
	local a = igrac(1)
	cuvanjeRadi = false
	jednako(racun(a, "Jela1", "x"), "JOS")
	cuvanjeRadi = true
	jednako(racun(a, "Jela1", "x"), "DA")
	jednako(#profili[a].ranac, 1)
	proba = true
	jednako(racun(a, "Jela1", "y"), "JOS", "probni profil")
	proba = false
	jednako(#profili[a].ranac, 1)
	jednako(MPS.ProcessReceipt({ PlayerId = 99, ProductId = 101, PurchaseId = "z" }), "JOS", "nema igrača")
	jednako(MPS.ProcessReceipt({ PlayerId = 1, ProductId = 5, PurchaseId = "z" }), "JOS", "nepoznat proizvod")
end)

test("ko ne sme: prekidač, Roblox zabrana, runda, loši podaci", function()
	igraci = {}
	local b = igrac(2)
	jednako(b.atr.TD_Shop, false, "prodavnica isključena za igrače")
	jednako(handler(b, "Jela1", "Sever"), false)
	zabranjeno = true
	local a = igrac(1)
	zabranjeno = false
	jednako(a.atr.TD_ShopSreca, false)
	for _, k in { "Jela1", "Starter", "Listener", "Novcici1" } do
		jednako(select(2, handler(a, k, "Sever")), "Zabranjeno", k)
	end
	jednako(handler(a, "VIP", "Sever"), true, "Game Pass sme")
	a:SetAttribute("TD_ShopSreca", true)
	jednako(select(2, handler(a, "Jela1", "Mars")), "Zahtev")
	jednako(select(2, handler(a, "Nesto", "Sever")), "Zahtev")
	jednako(select(2, handler(a, 5, "Sever")), "Zahtev")
	a:SetAttribute("TD_Uloga", "Tragac")
	jednako(select(2, handler(a, "Jela1", "Sever")), "Runda")
end)

test("Starter jednom, pun ranac, Big Backpack", function()
	igraci = {}
	local a = igrac(1)
	jednako(racun(a, "Starter", "s"), "DA")
	jednako(#profili[a].ranac, 12)
	local poBiomu: { [string]: number } = {}
	for _, j in profili[a].ranac do
		jednako(j.nivo, K.NIVO)
		poBiomu[j.biom] = (poBiomu[j.biom] or 0) + 1
	end
	for _, b in KP.BIOMI do
		jednako(poBiomu[b], 3, b)
	end
	jednako(select(2, handler(a, "Starter", "Sever")), "Ima")
	for i = 13, KP.RANAC_MAX - 4 do
		table.insert(profili[a].ranac, { id = "n" .. i, biom = "Sever", nivo = 1 })
	end
	jednako(select(2, handler(a, "Jela5", "Sever")), "RanacPun")
	jednako(handler(a, "Jela1", "Sever"), true)
	-- lažna poruka klijenta da je kupio pas ne važi
	MPS.PromptGamePassPurchaseFinished:Fire(a, 901, true)
	jednako(profili[a].velikiRanac, false)
	pasovi[901], pasovi[902] = true, true
	MPS.PromptGamePassPurchaseFinished:Fire(a, 901, true)
	jednako(profili[a].velikiRanac, true)
	jednako(handler(a, "Jela5", "Sever"), true)
	jednako(select(2, handler(a, "VelikiRanac", "Sever")), "Ima")
	local c = igrac(3)
	jednako(c.atr.TD_VIP, true, "pas se proveri na ulasku")
	pasovi = {}
end)

test("novčići: jednom po računu, i sa punim rancem, do granice", function()
	igraci = {}
	local a = igrac(1)
	local pre = profili[a].novcici
	for i = 1, KP.RANAC_MAX + 2 do
		table.insert(profili[a].ranac, { id = "n" .. i, biom = "Sever", nivo = 1 })
	end
	jednako(handler(a, "Novcici1", "Sever"), true)
	jednako(profili[a].novcici, pre, "ništa pre plaćanja")
	jednako(racun(a, "Novcici1", "c1"), "DA")
	jednako(racun(a, "Novcici1", "c1"), "DA")
	jednako(profili[a].novcici, pre + 300)
	jednako(racun(a, "Novcici3", "c2"), "DA")
	jednako(profili[a].novcici, pre + 2300)
	profili[a].novcici = KP.NOVCICA_MAX - 1
	jednako(racun(a, "Novcici1", "c3"), "DA")
	jednako(profili[a].novcici, KP.NOVCICA_MAX)
	jednako(#profili[a].ranac, KP.RANAC_MAX + 2, "ranac isti")
end)

test("Be The Listener: red po vremenu, svaka druga noć, novajlija čeka", function()
	igraci = {}
	local a, b, c = igrac(1), igrac(2), igrac(3)
	profili[a].cuvarZeton = 20
	profili[b].cuvarZeton = 10
	local lista = { a, b, c, { UserId = -1 } }
	jednako(M.uzmiCuvara(lista), b, "ranije kupio")
	jednako(profili[b].cuvarZeton, 0, "potrošeno")
	jednako(a.atr.TD_CuvarRed, 1)
	jednako(M.uzmiCuvara(lista), nil, "sledeća noć ide na sreću")
	profili[a].tutorijal.nov = true
	jednako(M.uzmiCuvara(lista), nil, "prva noć u životu je tragač")
	jednako(profili[a].cuvarZeton, 20)
	profili[a].tutorijal.nov = nil
	jednako(M.uzmiCuvara({ b, c }), nil, "nije u rundi")
	jednako(M.uzmiCuvara(lista), a)
	-- sam sa botovima: nikome ne oduzima red
	profili[a].cuvarZeton = 30
	jednako(M.uzmiCuvara({ a, { UserId = -1 } }), a)
	jednako(M.uzmiCuvara({ a }), nil)
	-- kupovina
	jednako(racun(a, "Listener", "L1"), "DA")
	assert(profili[a].cuvarZeton > 0)
	jednako(select(2, handler(a, "Listener", "Sever")), "Ima")
	profili[a].cuvarZeton = 0
	for i = 1, K.RED_NAJVISE do
		profili[igrac(10 + i)].cuvarZeton = i
	end
	jednako(select(2, handler(a, "Listener", "Sever")), "RedPun")
end)

test("Finish now: jela gotova odmah; ako je u međuvremenu porasla, plaćeno čeka", function()
	igraci = {}
	local a = igrac(1)
	local function raste()
		profili[a].mesta["1"] = { jele = {}, pocetak = os.time(), kraj = os.time() + 300 }
	end
	jednako(select(2, zavrsi(a, 1)), "Gotovo", "prazno mesto")
	jednako(select(2, handler(a, "Zavrsi", "Sever")), "Zahtev", "samo preko mesta")
	raste()
	jednako(zavrsi(a, 1), true)
	jednako(promptovi[#promptovi][2], K.PROIZVODI.Zavrsi.id)
	assert(profili[a].mesta["1"].kraj > os.time() + 200, "ništa pre plaćanja")
	jednako(racun(a, "Zavrsi", "f1"), "DA")
	jednako(racun(a, "Zavrsi", "f1"), "DA")
	assert(profili[a].mesta["1"].kraj <= os.time())
	jednako(profili[a].zavrsenja, 0)
	jednako(racun(a, "Zavrsi", "f2"), "DA", "bez mesta")
	jednako(profili[a].zavrsenja, 1, "ostaje za sledeću")
	raste()
	local n = #promptovi
	jednako(zavrsi(a, 1), true)
	jednako(#promptovi, n, "već plaćeno, bez nove kupovine")
	assert(profili[a].mesta["1"].kraj <= os.time())
	jednako(profili[a].zavrsenja, 0)
	raste()
	a:SetAttribute("TD_ShopSreca", false)
	jednako(select(2, zavrsi(a, 1)), "Zabranjeno")
	a:SetAttribute("TD_Uloga", "Cuvar")
	jednako(select(2, zavrsi(a, 1)), "Runda")
	for _, x in { 0, 11, 1.5, "1", {} } :: any do
		jednako(zavrsi(a, x), false)
	end
end)

test("profil: polja prodavnice prežive čuvanje, oznaka kupljene i posle spajanja", function()
	local p = ProfilSema.novi(1)
	L.isporuci(p, "Starter", "k1", 50, function()
		guid += 1
		return "z" .. guid
	end)
	p.velikiRanac, p.cuvarZeton, p.prodavnicaBiom = true, 77, "Jug"
	for i = 1, 40 do
		table.insert(p.ranac, { id = "m" .. i, biom = "Sever", nivo = 3 })
	end
	local m = ProfilSema.migriraj(p, 2)
	jednako(#m.ranac, 52)
	jednako(m.ranac[1].kupljena, true)
	jednako(m.kupovine.k1, 50)
	jednako(m.starterKupljen, true)
	jednako(m.velikiRanac, true)
	jednako(m.cuvarZeton, 77)
	jednako(m.prodavnicaBiom, "Jug")
	jednako(Inventar.slobodnoURancu(m), KP.RANAC_MAX_PAS - 52)
	jednako(SP.nova({ m.ranac[1], m.ranac[20] }, false).kupljena, true)
	jednako(SP.nova({ m.ranac[20], m.ranac[21] }, false).kupljena, nil)
	local stari = ProfilSema.migriraj({ verzija = 2, kupovine = 5, velikiRanac = "da", cuvarZeton = -3, prodavnicaBiom = "Mars" }, 1)
	jednako(stari.velikiRanac, false)
	jednako(stari.cuvarZeton, 0)
	jednako(stari.prodavnicaBiom, "Sever")
end)

test("pamti samo poslednjih KUPOVINA_PAMTI", function()
	local p = ProfilSema.novi(1)
	for i = 1, KP.KUPOVINA_PAMTI + 5 do
		L.isporuci(p, "Listener", "k" .. i, i, function()
			return ""
		end)
	end
	jednako(p.kupovine.k5, nil)
	jednako(p.kupovine.k6, 6)
end)

print(("Prodavnica: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
