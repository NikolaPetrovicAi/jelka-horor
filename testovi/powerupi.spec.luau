-- Test serverskih modula teme Powerupi sa lažnim servisima. Pokreće ga testovi/pokreni_powerupi.py (umeće kod).
local KP = require("./KonfigPowerupa")
local K = require("./KonfigEfekata")
local L = require("./PowerupLogika")
local KB = require("./KonfigBuke")
local Inventar = require("./Inventar")
local ProfilSema = require("./ProfilSema")

------------------------------------------------------------------ lažni Roblox
local vreme = 1000
local INST: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local V: any = {}
local function vec(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__index = function(a: any, k: string): any
	return if k == "Magnitude" then math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) else nil
end
V.__sub = function(a: any, b: any)
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__add = function(a: any, b: any)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__mul = function(a: any, b: any)
	return if type(b) == "number" then vec(a.X * b, a.Y * b, a.Z * b) else vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
local Vector3: any = { new = vec, one = vec(1, 1, 1), zero = vec(0, 0, 0) }
local typeof: any = function(x: any): string
	return if INST[x] then "Instance" elseif type(x) == "table" and getmetatable(x) == V then "Vector3" else type(x)
end
local CF: any = {}
CF.__mul = function(a: any)
	return a
end
CF.__index = { LookVector = vec(0, 0, -1) }
local function cf(p: any): any
	return setmetatable({ Position = p }, CF)
end
local CFrame: any = {
	new = function(p: any)
		return cf(if type(p) == "table" then p else vec(0, 0, 0))
	end,
	Angles = function()
		return cf(nil)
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
local Random: any = {
	new = function()
		return {
			NextNumber = function(_, a: number?, b: number?)
				return (a or 0) + math.random() * ((b or 1) - (a or 0))
			end,
			NextInteger = function(_, a: number, b: number)
				return math.random(a, b)
			end,
		}
	end,
}
local function signal(): any
	local fns: { any } = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
			return {
				Disconnect = function()
					local i = table.find(fns, fn)
					if i then
						table.remove(fns, i)
					end
				end,
			}
		end,
		Fire = function(_, ...)
			for _, fn in table.clone(fns) do
				fn(...)
			end
		end,
	}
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
local deca: { any } = {} -- workspace.TillDawn_Powerupi
local Instance: any = {
	new = function(klasa: string)
		local o: any = saAtributima({ ClassName = klasa })
		INST[o] = true
		o.Destroy = function()
			o.Parent = nil
			local i = table.find(deca, o)
			if i then
				table.remove(deca, i)
			end
		end
		o.ClearAllChildren = function()
			table.clear(deca)
		end
		if klasa == "Part" then
			table.insert(deca, o)
		end
		return o
	end,
}
local folderPU: any = nil
local workspace: any = saAtributima({
	FindFirstChild = function(_, ime)
		return if ime == "TillDawn_Powerupi" then folderPU else nil
	end,
	GetServerTimeNow = function()
		return vreme
	end,
	Raycast = function(_, od, smer)
		return if smer.Y < 0 then { Position = vec(od.X, 0, od.Z) } else nil
	end,
})
folderPU = Instance.new("Folder")
local otkucaj: { any } = {}
local igraci: { any } = {}
local servisi: any = {
	Players = {
		PlayerAdded = signal(),
		PlayerRemoving = signal(),
		GetPlayers = function()
			local t = {}
			for _, p in igraci do
				if INST[p] then
					table.insert(t, p)
				end
			end
			return t
		end,
	},
	RunService = {
		IsStudio = function()
			return true
		end,
		Heartbeat = {
			Connect = function(_, fn)
				table.insert(otkucaj, fn)
			end,
		},
	},
	CollectionService = { AddTag = function() end },
}
local prazno: any = {}
prazno.WaitForChild = function()
	return prazno
end
prazno.Parent = prazno
local script: any = prazno
local game: any = {
	GetService = function(_, ime)
		return servisi[ime] or prazno
	end,
}
local upozorenja: { string } = {}
local warn = function(...)
	table.insert(upozorenja, table.concat({ ... }, " "))
end
local function prodji(s: number)
	local kraj = vreme + s
	while vreme < kraj - 1e-6 do
		vreme += 0.05
		for _, fn in otkucaj do
			fn(0.05)
		end
	end
end

------------------------------------------------------------------ lažne teme
local profili: { [any]: any } = {}
local poslato: { any } = {}
local buke: { any } = {}
local brzine: { [any]: number } = {}
local handleri: any = {}
local preIzlaska: any
local faza = "Noc"
local cuvarIgrac: any = nil
local cuvari: { [any]: boolean } = {}
local premesti: any = nil
local LAZNO: any = {}
LAZNO.Signal = { novi = signal }
LAZNO.Ucesnici = {
	svi = function()
		return igraci
	end,
	jeBot = function(p)
		return not INST[p]
	end,
	zaSlanje = function(p)
		return if INST[p] then p else p.Character
	end,
}
LAZNO.RemotesServer = {
	slusaj = function(ime, fn)
		handleri[ime] = fn
	end,
	posalji = function(ime, i, ...)
		if INST[i] then
			table.insert(poslato, { ime = ime, i = i, ... })
		end
	end,
	posaljiSvima = function(ime, ...)
		table.insert(poslato, { ime = ime, i = "svi", ... })
	end,
	poruka = function(i, tekst)
		table.insert(poslato, { ime = "Poruka", i = i, tekst })
	end,
}
LAZNO.Profili = {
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
}
LAZNO.Buka = { Zvuk = signal(), filter = nil }
function LAZNO.Buka.prijavi(poz, jacina, izvor, vrsta, domet)
	local p, j, i = LAZNO.Buka.filter(poz, jacina, izvor, vrsta)
	if not p then
		return false
	end
	table.insert(buke, { poz = p, jacina = j, izvor = i, vrsta = vrsta, domet = domet })
	LAZNO.Buka.Zvuk:Fire(p, j, i, domet)
	return true
end
function LAZNO.Buka.brzina(p)
	return brzine[p] or 0
end
LAZNO.Skrivanje = { izmakni = nil }
LAZNO.Cuvar = {
	omamljen = {} :: any,
	jeCuvar = function(p)
		return cuvari[p] == true
	end,
	cuvari = function()
		local t = {}
		for p in cuvari do
			table.insert(t, p)
		end
		return t
	end,
	postavi = function(p)
		cuvari[p] = true
		return true
	end,
	skini = function(p)
		cuvari[p] = nil
	end,
	sledeciDomet = function(p, m)
		p:SetAttribute("TD_CuvarDomet", if m ~= 1 then m else nil)
	end,
	podZemlju = function(p, da)
		p.pod = da
	end,
}
function LAZNO.Cuvar.omami(p, s)
	LAZNO.Cuvar.omamljen[p] = s
end
LAZNO.Runda = {
	Pocela = signal(),
	Zavrsena = signal(),
	FazaPromenjena = signal(),
	faza = function()
		return faza
	end,
	uloga = function(p)
		return p:GetAttribute("TD_Uloga") or "Plac"
	end,
	cuvar = function()
		return cuvarIgrac
	end,
	premesti = function(p, oko, d)
		if not premesti then
			return nil
		end
		p.Character.koren.Position = premesti(oko, d)
		return p.Character.koren.Position
	end,
}
local function lik(poz: any): any
	local koren: any = { Position = poz, CFrame = cf(poz), Parent = true, Anchored = false }
	local hum: any = saAtributima({ Health = 100 })
	local m: any = saAtributima({ koren = koren, hum = hum })
	INST[m] = true
	m.FindFirstChild = function()
		return if m.nema then nil else koren
	end
	m.FindFirstChildOfClass = function()
		return hum
	end
	m.PivotTo = function() end
	m.Destroy = function()
		koren.Parent = nil
		m.unisten = true
	end
	return m
end
local dvojnik: any, dvojnikIde: any = nil, nil
LAZNO.BotLik = {
	novi = function()
		dvojnik = lik(vec(0, 3, 0))
		return dvojnik
	end,
}
LAZNO.BotIgrac = {
	omotaj = function(m)
		m.Character = m
		return m
	end,
}
LAZNO.BotKretanje = {
	naTlu = function(x, z, y)
		return vec(x, y, z)
	end,
	novi = function()
		return {
			idi = function(c)
				dvojnikIde = c
			end,
			stani = function() end,
			korak = function() end,
		}
	end,
}
LAZNO.Radnje = (function(): any
	--@Radnje@
end)()
LAZNO.EfektiTragaca = (function(): any
	--@EfektiTragaca@
end)()
LAZNO.EfektiCuvara = (function(): any
	--@EfektiCuvara@
end)()
local Powerupi = (function(): any
	--@Powerupi@
end)()
Powerupi.pokreni()

------------------------------------------------------------------ pomoćno
local prosli, pali = 0, 0
local function jednako(a: any, b: any)
	if a ~= b then
		error("očekivano " .. tostring(b) .. ", dobijeno " .. tostring(a), 2)
	end
end
local brojac = 0
local function igrac(uloga: string, x: number, powerup: string?, komada: number?): any
	brojac += 1
	local p: any = saAtributima({ UserId = brojac, DisplayName = "I" .. brojac, Parent = true, Character = lik(vec(x, 3, 0)) })
	INST[p] = true
	local prof: any = ProfilSema.novi(1)
	profili[p] = prof
	if powerup then
		local u = (KP.powerup(powerup) :: any).upotrebe
		assert(Inventar.dodajPowerup(prof, powerup, u, komada or 1))
		assert(Inventar.izaberiPowerup(prof, powerup, uloga))
	end
	p:SetAttribute("TD_Uloga", uloga)
	p:SetAttribute("TD_Stanje", "Aktivan")
	table.insert(igraci, p)
	servisi.Players.PlayerAdded:Fire(p)
	if uloga == "Cuvar" then
		cuvarIgrac = p
		cuvari[p] = true
	end
	return p
end
local function bot(x: number): any
	local b: any = saAtributima({ UserId = -1, Parent = true, Character = lik(vec(x, 3, 0)) })
	b:SetAttribute("TD_Uloga", "Tragac")
	b:SetAttribute("TD_Stanje", "Aktivan")
	table.insert(igraci, b)
	return b
end
local function kreni()
	local t = {}
	for _, p in igraci do
		if p:GetAttribute("TD_Uloga") == "Tragac" then
			table.insert(t, p)
		end
	end
	LAZNO.Runda.Pocela:Fire("Sever", cuvarIgrac, t)
end
local function pritisni(p: any, smer: any?): boolean
	local pre = p:GetAttribute("TD_PU_Ostalo")
	handleri.Powerup_Upotrebi(p, if smer == nil then vec(0, 0, -1) else smer)
	return p:GetAttribute("TD_PU_Ostalo") == pre - 1
end
local function upotreba(p: any, id: string): number
	local s = profili[p].powerupi[id]
	return if s then s.upotrebe + (s.broj - 1) * (KP.powerup(id) :: any).upotrebe else 0
end
local function poslatih(efekat: string, kome: any?): number
	local n = 0
	for _, x in poslato do
		if x.ime == "Powerup_Efekat" and x[1] == efekat and (kome == nil or x.i == kome) then
			n += 1
		end
	end
	return n
end
local function test(ime: string, fn: () -> ())
	table.clear(igraci)
	table.clear(poslato)
	table.clear(buke)
	table.clear(brzine)
	table.clear(cuvari)
	table.clear(upozorenja)
	table.clear(LAZNO.Cuvar.omamljen)
	cuvarIgrac, faza, premesti = nil, "Noc", nil
	local ok, greska = pcall(fn)
	if ok and #upozorenja > 0 then
		ok, greska = false, upozorenja[1] :: any
	end
	if ok then
		prosli += 1
	else
		pali += 1
		print("PAO: " .. ime .. "\n   " .. tostring(greska))
	end
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	prodji(0.2)
end
local function daljina(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

------------------------------------------------------------------ testovi
test("svaki powerup ima efekat i brojke", function()
	local n = 0
	for _, p in KP.POWERUPI do
		n += 1
		local E = if p.strana == "Tragac" then LAZNO.EfektiTragaca else LAZNO.EfektiCuvara
		assert((if p.pasivni then E.pasivni else E.efekti)[p.id], p.id)
		assert(K.EFEKTI[p.id], "brojke " .. p.id)
	end
	jednako(n, 24)
	jednako((L.smer(0 / 0, 1, 1, 0)), 1)
	jednako((L.smer("x", 1, 0, 0)), 0)
end)

test("svaki aktivni može da se upotrebi, troši jednu upotrebu i ne ostavlja ništa posle runde", function()
	for _, p in KP.POWERUPI do
		if p.pasivni then
			continue
		end
		table.clear(igraci)
		table.clear(cuvari)
		cuvarIgrac = nil
		premesti = function()
			return vec(500, 3, 0)
		end
		local a = igrac("Tragac", 0, if p.strana == "Tragac" then p.id else nil)
		igrac("Tragac", 30)
		local c = igrac("Cuvar", 20, if p.strana == "Cuvar" then p.id else nil)
		kreni()
		local ja = if p.strana == "Tragac" then a else c
		assert(pritisni(ja), "nije radio: " .. p.id)
		jednako(upotreba(ja, p.id), p.upotrebe - 1)
		jednako(pritisni(ja), false) -- hlađenje ili traje
		prodji(1)
		LAZNO.Runda.Zavrsena:Fire("Tragaci")
		for _, i in igraci do
			local l = i.Character
			for _, ime in { "PowerupBrzina", "PowerupBezTrka" } do
				jednako(l.hum:GetAttribute(ime), nil)
			end
			jednako(l:GetAttribute("TD_KorakZvuk"), nil)
			jednako(i:GetAttribute("TD_PU"), nil)
			jednako(i:GetAttribute("TD_CuvarDomet"), nil)
			assert(not i.pod, "ostao pod zemljom")
		end
		jednako(#deca, 0)
		jednako(#LAZNO.Radnje.tragaci(), 2)
		table.clear(buke)
		prodji(15)
		jednako(#buke, 0)
	end
end)

test("jedan komad po rundi: Common ima 1 pritisak i kad ih ima 3 u kolibi", function()
	local a = igrac("Tragac", 0, "QuickFeet", 3)
	kreni()
	assert(pritisni(a))
	jednako(a.Character.hum:GetAttribute("PowerupBrzina"), K.EFEKTI.QuickFeet.brzina)
	prodji(20)
	jednako(a.Character.hum:GetAttribute("PowerupBrzina"), nil)
	jednako(pritisni(a), false)
	jednako(upotreba(a, "QuickFeet"), 2)
end)

test("ne može: van noći, oboren, pogrešna uloga, bez izbora, loš smer ne ruši", function()
	local a = igrac("Tragac", 0, "PineconeDecoy")
	local b = igrac("Tragac", 50)
	kreni()
	handleri.Powerup_Upotrebi(b, vec(1, 0, 0))
	faza = "Kraj"
	jednako(pritisni(a), false)
	faza = "Noc"
	a:SetAttribute("TD_Stanje", "Pao")
	jednako(pritisni(a), false)
	a:SetAttribute("TD_Stanje", "Aktivan")
	jednako(#poslato, 0)
	assert(pritisni(a, "smeće"))
	jednako(upotreba(a, "PineconeDecoy"), 2)
end)

test("Pinecone Decoy: pada 15 studova ispred kamere, 6 s pravi korake", function()
	local a = igrac("Tragac", 0, "PineconeDecoy")
	kreni()
	assert(pritisni(a, vec(5, -9, 0)))
	prodji(12)
	assert(#buke >= 12 and #buke <= 15, "koraka " .. #buke)
	for _, b in buke do
		assert(daljina(b.poz, vec(15, 0, 0)) < 5)
		jednako(b.izvor, nil)
	end
end)

test("Lost Path: jednom po rundi, prasak ostaje gde je bio; bez mesta se ne troši", function()
	local a = igrac("Tragac", 0, "LostPath")
	kreni()
	jednako(pritisni(a), false)
	jednako(upotreba(a, "LostPath"), 5)
	premesti = function()
		return vec(700, 3, 0)
	end
	assert(pritisni(a))
	jednako(a.Character.koren.Position.X, 700)
	jednako(buke[1].poz.X, 0)
	prodji(60)
	jednako(pritisni(a), false)
	jednako(upotreba(a, "LostPath"), 4)
end)

test("Last Breath: prvo hvatanje promaši, 10 s bez trka, drugo ga obori; troši se na kraju runde", function()
	local a = igrac("Tragac", 0, "LastBreath")
	kreni()
	premesti = function(oko, d)
		return vec(oko.X + d, 3, 0)
	end
	local f = LAZNO.Skrivanje.izmakni
	jednako(f(a, nil), true)
	jednako(a.Character.koren.Position.X, 50)
	jednako(a.Character.hum:GetAttribute("PowerupBezTrka"), true)
	jednako(f(a, nil), false)
	prodji(10.3)
	jednako(a.Character.hum:GetAttribute("PowerupBezTrka"), nil)
	jednako(upotreba(a, "LastBreath"), 5)
	a:SetAttribute("TD_Uloga", "Plac")
	jednako(upotreba(a, "LastBreath"), 4)
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	jednako(upotreba(a, "LastBreath"), 4)
end)

test("pasivni se troši i kad igrač izađe iz igre", function()
	local a = igrac("Tragac", 0, "QuietHands")
	kreni()
	jednako(a:GetAttribute("TD_TiheRuke"), true)
	preIzlaska(a, profili[a])
	servisi.Players.PlayerRemoving:Fire(a)
	jednako(profili[a].powerupi.QuietHands, nil)
	jednako(profili[a].izabraniPowerup, nil)
end)

test("Quiet Hands i Light Feet: samo svoj zvuk nestane", function()
	local a, b = igrac("Tragac", 0, "QuietHands"), igrac("Tragac", 9, "LightFeet")
	kreni()
	local prijavi = LAZNO.Buka.prijavi
	jednako(prijavi(vec(0, 0, 0), 0.3, a, "Vadjenje"), false)
	jednako(prijavi(vec(0, 0, 0), 0.3, b, "Vadjenje"), true)
	jednako(prijavi(vec(0, 0, 0), 1, a, "Pucanje"), false)
	jednako(prijavi(vec(0, 0, 0), 1, b, "Pucanje"), true)
	jednako(prijavi(vec(0, 0, 0), 0.3, a, "Granje"), true)
	jednako(prijavi(vec(0, 0, 0), 0.3, b, "Granje"), false)
	jednako(prijavi(vec(0, 0, 0), 0.3, b, "Korak"), true)
end)

test("Not Me: zvuk ide sa drugog; Dead Air utiša ceo krug i ide sa igračem", function()
	local a, b = igrac("Tragac", 0, "NotMe"), igrac("Tragac", 100, "DeadAir")
	local c = igrac("Tragac", 115)
	kreni()
	assert(pritisni(a))
	local prijavi = LAZNO.Buka.prijavi
	prijavi(vec(0, 0, 0), 0.85, a, "Korak")
	assert(buke[1].poz.X >= 100 and buke[1].izvor ~= a)
	assert(pritisni(b))
	prodji(0.3)
	jednako(prijavi(vec(115, 0, 0), 0.85, c, "Korak"), false)
	jednako(c.Character:GetAttribute("TD_KorakZvuk"), 0)
	jednako(prijavi(vec(130, 0, 0), 0.85, c, "Korak"), true)
	c.Character.koren.Position = vec(140, 3, 0)
	prodji(0.3)
	jednako(c.Character:GetAttribute("TD_KorakZvuk"), nil)
	b.Character.koren.Position = vec(140, 3, 0)
	jednako(prijavi(vec(140, 0, 0), 0.85, c, "Korak"), false)
	prodji(10)
	jednako(prijavi(vec(140, 0, 0), 0.85, c, "Korak"), true)
	jednako(a.Character:GetAttribute("TD_KorakZvuk"), nil)
end)

test("Not Me i Jingle Curse sami u šumi: poruka, ništa se ne troši", function()
	for _, id in { "NotMe", "JingleCurse" } do
		table.clear(igraci)
		local a = igrac("Tragac", 0, id)
		kreni()
		jednako(pritisni(a), false)
		jednako(upotreba(a, id), (KP.powerup(id) :: any).upotrebe)
		jednako(poslato[#poslato].ime, "Poruka")
	end
end)

test("Jingle Curse: najbliži (i bot) zvecka i u čučnju", function()
	local a = igrac("Tragac", 0, "JingleCurse")
	igrac("Tragac", 80)
	local b = bot(20)
	kreni()
	assert(pritisni(a))
	jednako(b.Character.hum:GetAttribute("PowerupBrzina"), K.EFEKTI.JingleCurse.brzina)
	LAZNO.Buka.prijavi(vec(20, 0, 0), KB.BUKA_CUCANJ, b, "Korak")
	jednako(buke[1].jacina, K.EFEKTI.JingleCurse.jacina)
	prodji(7)
	jednako(b.Character.hum:GetAttribute("PowerupBrzina"), nil)
end)

test("Deafening Bell: omami čuvara do 40 studova, svi čuju gde je 2 s", function()
	local a, c = igrac("Tragac", 0, "DeafeningBell"), igrac("Cuvar", 39)
	kreni()
	assert(pritisni(a))
	jednako(LAZNO.Cuvar.omamljen[c], 3)
	prodji(30)
	jednako(#buke, 4)
	jednako(buke[1].domet, K.EFEKTI.DeafeningBell.domet)
	c.Character.koren.Position = vec(60, 3, 0)
	LAZNO.Cuvar.omamljen[c] = nil
	assert(pritisni(a))
	jednako(LAZNO.Cuvar.omamljen[c], nil)
end)

test("Grave Whisper: u krugu su u proseku bar 3 mesta sa jelom, a model jele postoji dotle", function()
	local KS = require("./KonfigSuma")
	local krug = K.EFEKTI.GraveWhisper.krug
	local r1, r2 = KS.ZONE[1][1], KS.ZONE[#KS.ZONE][2]
	local povrsina = math.pi * (r2 * r2 - r1 * r1) * KS.POLA_SEKTORA * 2 / 360
	local mesta = KS.NAJMANJE * (1 - KS.UDEO_U_PARU / 2) -- par je jedno mesto
	local uKrugu = mesta * math.pi * krug * krug / povrsina
	assert(uKrugu >= 3, ("samo %.2f mesta u krugu"):format(uKrugu))
	assert(krug <= KS.MODEL_DALJINA, "dalje od toga se jela ne crta")
end)

test("upotreba tragača se ne javlja čuvaru", function()
	for _, id in { "NotMe", "DeadAir", "QuickFeet", "JingleCurse", "MinersEar", "GraveWhisper" } do
		table.clear(igraci)
		table.clear(cuvari)
		table.clear(poslato)
		local a = igrac("Tragac", 0, id)
		igrac("Tragac", 60)
		local c = igrac("Cuvar", 300)
		kreni()
		assert(pritisni(a), id)
		prodji(1)
		for _, x in poslato do
			assert(x.i ~= c and x.i ~= "svi", id)
		end
	end
end)

test("Snare: zvekne, uspori 3 s i nestane; čuvar je ne aktivira", function()
	local a, c = igrac("Tragac", 100), igrac("Cuvar", 0, "Snare")
	kreni()
	assert(pritisni(c))
	jednako(#deca, 1)
	prodji(1)
	jednako(#buke, 0)
	a.Character.koren.Position = vec(1, 3, 0)
	prodji(0.2)
	jednako(#deca, 0)
	jednako(#buke, 1)
	jednako(a.Character.hum:GetAttribute("PowerupBrzina"), 0.5)
	prodji(3.2)
	jednako(a.Character.hum:GetAttribute("PowerupBrzina"), nil)
end)

test("Crow Watch: grakne jednom po prolasku i ostaje celu rundu", function()
	local a, c = igrac("Tragac", 100), igrac("Cuvar", 0, "CrowWatch")
	kreni()
	assert(pritisni(c))
	a.Character.koren.Position = vec(10, 3, 0)
	prodji(8)
	jednako(#buke, 1)
	a.Character.koren.Position = vec(40, 3, 0)
	prodji(1)
	a.Character.koren.Position = vec(10, 3, 0)
	prodji(1)
	jednako(#buke, 2)
	jednako(#deca, 1)
end)

test("Murder of Crows: 6 vrana 10 s, samo na pokret; Grasping Roots: 3 zamke", function()
	local a, c = igrac("Tragac", 1000), igrac("Cuvar", 0, "MurderOfCrows")
	kreni()
	assert(pritisni(c))
	jednako(#deca, 6)
	a.Character.koren.Position = vec(60, 3, 0)
	prodji(2)
	jednako(#buke, 0)
	brzine[a] = 6
	prodji(2)
	assert(#buke >= 2)
	prodji(7)
	jednako(#deca, 0)
	LAZNO.Runda.Zavrsena:Fire("Cuvar")
	table.clear(igraci)
	local d = igrac("Cuvar", 0, "GraspingRoots")
	kreni()
	assert(pritisni(d))
	jednako(#deca, 3)
end)

test("Echo Pulse: talas i za čučanj u pokretu, ne za onog ko stoji ni za Dead Air", function()
	local a, b, c = igrac("Tragac", 30), igrac("Tragac", -30), igrac("Cuvar", 0, "EchoPulse")
	kreni()
	brzine[a] = 5
	assert(pritisni(c))
	prodji(3)
	local n = 0
	for _, x in poslato do
		if x.ime == "BukaTalas" then
			n += 1
			jednako(x.i, c)
			jednako(x[1].X, 30)
		end
	end
	assert(n >= 4 and n <= 6, "talasa " .. n)
	jednako(brzine[b], nil)
end)

test("Open Eyes: 5 s vidi sve, pa 5 s bez trka", function()
	igrac("Tragac", 900)
	bot(400)
	local c = igrac("Cuvar", 0, "OpenEyes")
	kreni()
	assert(pritisni(c))
	jednako(#poslato[#poslato][2], 2)
	jednako(c.Character.hum:GetAttribute("PowerupBezTrka"), nil)
	prodji(5.3)
	jednako(c.Character.hum:GetAttribute("PowerupBezTrka"), true)
	prodji(5.2)
	jednako(c.Character.hum:GetAttribute("PowerupBezTrka"), nil)
end)

test("Burrow: opet pritisak = izroni, bez nove upotrebe; Long Reach čeka hvatanje", function()
	local c = igrac("Cuvar", 0, "Burrow")
	kreni()
	assert(pritisni(c))
	jednako(c.pod, true)
	prodji(2)
	jednako(pritisni(c), false)
	jednako(c.pod, false)
	jednako(c.Character.hum:GetAttribute("PowerupBrzina"), nil)
	jednako(upotreba(c, "Burrow"), 4)
	prodji(1)
	jednako(pritisni(c), false) -- hlađenje
end)

test("Scent: šalje samo čuvaru, tragove poslednjih 10 s, svaki deo jednom", function()
	local a, c = igrac("Tragac", 0), igrac("Cuvar", 50, "Scent")
	kreni()
	for i = 1, 40 do
		a.Character.koren.Position = vec(i * 3, 3, 0)
		prodji(0.5)
	end
	assert(pritisni(c))
	local prvi = poslato[#poslato]
	jednako(prvi.i, c)
	local delova = #prvi[2].delovi / 3
	assert(delova >= 16 and delova <= 21, "delova " .. delova)
	prodji(1)
	jednako(poslatih("Miris"), 1) -- stoji: nema novih
	a.Character.koren.Position = vec(125, 3, 0)
	prodji(1.1)
	jednako(#poslato[#poslato][2].delovi / 3, 1)
end)

test("Listen Close: čučanj do 15 studova se čuje, dalje ne", function()
	local a = igrac("Tragac", 0)
	igrac("Cuvar", 14, "ListenClose")
	kreni()
	LAZNO.Buka.prijavi(vec(0, 3, 0), KB.BUKA_CUCANJ, a, "Korak")
	assert(buke[1].jacina * KB.DOMET_SLUHA >= 15)
	LAZNO.Buka.prijavi(vec(-5, 3, 0), KB.BUKA_CUCANJ, a, "Korak")
	jednako(buke[2].jacina, KB.BUKA_CUCANJ)
end)

test("Phantom Twin: juri najbliži zvuk, nestane posle 10 s", function()
	local a, c = igrac("Tragac", 40), igrac("Cuvar", 0, "PhantomTwin")
	kreni()
	assert(pritisni(c, vec(1, 0, 0)))
	jednako(dvojnikIde.X, 60)
	LAZNO.Buka.prijavi(vec(40, 0, 0), 0.85, a, "Korak")
	prodji(0.2)
	jednako(dvojnikIde.X, 40)
	jednako(cuvari[dvojnik], true)
	prodji(10)
	jednako(cuvari[dvojnik], nil)
	jednako(dvojnik.unisten, true)
	jednako(cuvari[c], true)
end)

test("Prikaz dugmeta: spreman, traje, hladi, prazno, pasivni, Long Reach", function()
	local function s(ostalo: number, do_: number, spreman: number, pasivni: boolean?): any
		return { id = "x", pasivni = pasivni == true, ostalo = ostalo, do_ = do_, spreman = spreman }
	end
	jednako(L.prikaz(s(2, 0, 0), 100, 8, 10, false).vrsta, "Spreman")
	local p = L.prikaz(s(1, 104, 114), 100, 8, 10, false)
	jednako(p.vrsta, "Traje")
	jednako(p.deo, 0.5)
	jednako(p.sekundi, 4)
	-- poslednji pritisak: dok efekat traje nije prazno, posle jeste
	jednako(L.prikaz(s(0, 104, 114), 100, 8, 10, false).vrsta, "Traje")
	jednako(L.prikaz(s(0, 104, 114), 105, 8, 10, false).vrsta, "Prazno")
	p = L.prikaz(s(1, 104, 114), 106.5, 8, 10, false)
	jednako(p.vrsta, "Hladi")
	jednako(p.deo, 0.25)
	jednako(p.sekundi, 7.5)
	jednako(L.prikaz(s(1, 104, 114), 114, 8, 10, false).vrsta, "Spreman")
	jednako(L.prikaz(s(1, 0, 0, true), 100, 0, 3, false).vrsta, "Stalno")
	jednako(L.prikaz(s(0, 0, 0, true), 100, 0, 3, false).vrsta, "Prazno")
	jednako(L.prikaz(s(0, 100, 102), 101, 0, 2, true).vrsta, "Ceka")
end)

print(("Powerupi: %d prošlo, %d palo"):format(prosli, pali))
if pali > 0 then
	error("testovi pali")
end
