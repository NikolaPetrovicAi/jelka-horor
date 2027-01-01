-- Test serverskog modula Otvaranje sa lažnim servisima. Pokreće ga testovi/otvaranje.py (umeće kod modula).
local Inventar = require("./Inventar")
local ProfilSema = require("./ProfilSema")

local sada = 0
local odlozeno: { { t: number, fn: any, a: any } } = {}
local task = {
	spawn = function(fn: any, ...)
		coroutine.wrap(fn)(...)
	end,
	delay = function(t: number, fn: any, ...)
		table.insert(odlozeno, { t = sada + t, fn = fn, a = table.pack(...) })
	end,
	wait = function(_: number?)
		return 0
	end,
}
local function prodjeVreme(s: number)
	sada += s
	local stari = odlozeno
	odlozeno = {}
	for _, o in stari do
		if o.t <= sada then
			o.fn(table.unpack(o.a, 1, o.a.n))
		else
			table.insert(odlozeno, o)
		end
	end
end

local izasao: any, primi: any
local objavljeno: { any } = {} -- MessagingService
local poslato: { any } = {} -- remote svima
local handleri: { [string]: any } = {}
local studio = false
local guid = 0
local servisi: any = {
	HttpService = {
		GenerateGUID = function()
			guid += 1
			return "g" .. guid
		end,
	},
	MessagingService = {
		PublishAsync = function(_, tema, poruka)
			table.insert(objavljeno, { tema = tema, poruka = poruka })
		end,
		SubscribeAsync = function(_, _, fn)
			primi = fn
		end,
	},
	Players = {
		PlayerRemoving = {
			Connect = function(_, fn)
				izasao = fn
			end,
		},
	},
	RunService = {
		IsStudio = function()
			return studio
		end,
	},
}
local prazno: any = {}
prazno.WaitForChild = function()
	return prazno
end
prazno.FindFirstChild = function()
	return nil -- nema modela skinova
end
local game: any = {
	JobId = "ja",
	GetService = function(_, ime)
		return servisi[ime] or prazno
	end,
}
local slucajan = 0
local Random = {
	new = function()
		return {
			NextNumber = function()
				return slucajan
			end,
			NextInteger = function(_, a)
				return a
			end,
		}
	end,
}
local typeof: any = type
local warn = print

local profili: { [any]: any } = {}
local sacuvano = 0
local LAZNO: any = {
	Signal = {
		novi = function()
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
		end,
	},
	Profili = {
		dohvati = function(i)
			return profili[i]
		end,
		izmeni = function(i, fn)
			fn(profili[i])
			return true
		end,
		sacuvajSada = function()
			sacuvano += 1
		end,
	},
	RemotesServer = {
		odgovaraj = function(ime, fn)
			handleri[ime] = fn
		end,
		slusaj = function(ime, fn)
			handleri[ime] = fn
		end,
		posaljiSvima = function(ime, d)
			table.insert(poslato, d)
		end,
	},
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
	odlozeno, objavljeno, poslato, sacuvano, studio = {}, {}, {}, 0, false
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
local function igrac(jele: { string }): any
	local atributi: any = { TD_Plac = 3 }
	local i: any = { DisplayName = "Nikola", UserId = 7, atributi = atributi }
	i.GetAttribute = function(_, ime)
		return atributi[ime]
	end
	profili[i] = ProfilSema.novi(1)
	for _, id in jele do
		assert(Inventar.dodajJelu(profili[i], Inventar.novaJela(id, "Sever", 1) :: any))
	end
	return i
end
local otvori = handleri.Otvaranje_Otvori
-- jela iz koje sigurno ispada retkost (isto kao dugme u Studiju)
local function sigurna(i: any, retkost: string): string
	studio = true
	handleri.Otvaranje_ProbaStudio(i, "Sever", retkost)
	studio = false
	local r = profili[i].ranac
	return r[#r].id
end

test("otvaranje: jela nestaje, nagrada i pity su upisani", function()
	local i = igrac({ "a", "b" })
	local o = otvori(i, { "a" })
	jednako(o.ok, true)
	jednako(#o.rezultati, 1)
	jednako(o.rezultati[1].id, "LongReach")
	jednako(o.rezultati[1].nov, true)
	jednako(#profili[i].ranac, 1)
	jednako(profili[i].powerupi.LongReach.broj, 1)
	jednako(profili[i].pity.Jela_Rare, 1)
	jednako(o.rezultati[1].pity[1].preostalo, 9)
	jednako(#poslato, 0)
end)

test("ista jela ne može dvaput", function()
	local i = igrac({ "a" })
	otvori(i, { "a" })
	local o = otvori(i, { "a" })
	jednako(o.ok, false)
	jednako(o.razlog, "NemaJele")
	jednako(profili[i].powerupi.LongReach.broj, 1)
	jednako(otvori(i, { "tudja" }).razlog, "NemaJele")
end)

test("loši zahtevi", function()
	local i = igrac({ "a", "b", "c", "d" })
	for _, z in { 5, "a", {}, { "a", "a" }, { 1 }, { "a", "b", "c", "d" }, { {} }, { string.rep("x", 65) } } :: { any } do
		jednako(otvori(i, z).razlog, "Zahtev")
	end
	jednako(otvori(i, nil).razlog, "Zahtev")
	jednako(#profili[i].ranac, 4)
end)

test("u rundi se ne otvara", function()
	local i = igrac({ "a" })
	for _, u in { "Tragac", "Cuvar" } do
		i.atributi.TD_Uloga = u
		jednako(otvori(i, { "a" }).razlog, "Runda")
	end
	jednako(#profili[i].ranac, 1)
	i.atributi.TD_Uloga = "Plac"
	jednako(otvori(i, { "a" }).ok, true)
end)

test("pun stak: jela ostaje", function()
	local i = igrac({ "a" })
	Inventar.dodajPowerup(profili[i], "LongReach", 1, 999)
	jednako(otvori(i, { "a" }).razlog, "Pun")
	jednako(#profili[i].ranac, 1)
	jednako(profili[i].pity.Jela_Rare, nil)
end)

test("3 odjednom: najređa poslednja; skin duplikat puni pity duplo", function()
	local i = igrac({ "a", "b" })
	local r = sigurna(i, "Rare")
	local o = otvori(i, { r, "a", "b" })
	jednako(#o.rezultati, 3)
	jednako(o.rezultati[3].retkost, "Rare")
	local s = igrac({ "x", "y" })
	slucajan = 0.6 -- najčešći skin (SnowshoeTracks); powerupi su ispod
	o = otvori(s, { "x", "y" })
	slucajan = 0
	jednako(o.rezultati[1].tip, "Skin")
	jednako(o.rezultati[1].nov, true)
	jednako(o.rezultati[2].nov, false)
	jednako(profili[s].pity.Jela_Rare, 3)
end)

test("Legendary: objava tek kad je karta viđena, samo ovaj server, jednom", function()
	local i = igrac({})
	local id = sigurna(i, "Legendary")
	otvori(i, { id })
	jednako(sacuvano, 1)
	jednako(#poslato, 0)
	handleri.Otvaranje_Vidjeno(i, "izmisljen")
	jednako(#poslato, 0)
	handleri.Otvaranje_Vidjeno(i, id)
	handleri.Otvaranje_Vidjeno(i, id)
	prodjeVreme(100)
	jednako(#poslato, 1)
	jednako(poslato[1].ime, "Lost Path")
	jednako(poslato[1].plac, 3)
	jednako(#objavljeno, 0)
	jednako(profili[i].tutorijal.Otvaranje_Vidjeno_Legendary, true)
end)

test("Secret ide svim serverima; bez potvrde posle roka", function()
	local i = igrac({})
	otvori(i, { sigurna(i, "Secret") })
	jednako(#objavljeno, 0)
	prodjeVreme(100)
	jednako(#poslato, 1)
	jednako(#objavljeno, 1)
	jednako(objavljeno[1].poruka.i, "GingerbreadListener") -- prvi Secret po redu
end)

test("igrač izađe usred animacije: objava ide odmah", function()
	local i = igrac({})
	otvori(i, { sigurna(i, "Secret") })
	izasao(i)
	prodjeVreme(100)
	jednako(#poslato, 1)
	jednako(#objavljeno, 1)
end)

test("prijem sa drugog servera", function()
	primi({ Data = { s = "ja", n = "A", u = 1, t = "Powerup", i = "LastBreath" } })
	primi({ Data = { s = "drugi", n = "A", u = 1, t = "Powerup", i = "LongReach" } }) -- nije Secret
	primi({ Data = { s = "drugi", n = "A", u = 1, t = "Skin", i = "Nema" } })
	primi({ Data = "x" })
	primi(nil)
	jednako(#poslato, 0)
	primi({ Data = { s = "drugi", n = "A", u = 1, t = "Skin", i = "SnowGlobeLantern" } })
	jednako(#poslato, 1)
	jednako(poslato[1].drugiServer, true)
	jednako(poslato[1].ime, "Snow Globe Lantern")
end)

test("probni remote ne radi van Studija", function()
	local i = igrac({})
	handleri.Otvaranje_ProbaStudio(i, "Zapad", "Secret")
	jednako(#profili[i].ranac, 0)
end)

print(("Testovi (server): %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
