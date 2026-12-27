--!strict
--[[
	ZVUK  (LocalScript "Zvuk" u StarterPlayerScripts.TillDawn.Zvuk) – zvučna slika igre, samo klijent

	Ništa se ne šalje serveru: čita TD_Runda_*, TD_Uloga, TD_Stanje i mesto Listenera (igrač ili bot).
	1) Petlje: šuma po biomu, 3 sloja muzike runde po daljini Listenera, svitanje, plac, trg (KonfigZvuka, ZvukLogika).
	2) Udarci: početak noći, uhvaćen, pobeda, poraz.
	3) Dugmad: svako dugme u PlayerGui samo dobije klik; otvaranje/zatvaranje prozora, glas, greška, odbrojavanje...
	   Tuđi kod za ovo ne mora ništa da zove.
	4) Listener klikće (3D) tragačima; ćuti pod zemljom (Burrow).
	5) Klizači Music i Sounds (atributi TD_GlasMuzike i TD_GlasZvuka 0..100, Settings): dve SoundGroup u SoundService.
	   Svaki tuđi zvuk bez grupe sam ide pod Sounds.
	Ne dira: ZvukKoraka, BukaZnak (granje), OtvaranjeFX, Powerupi.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local TD = RS:WaitForChild("TillDawn")
local Tema = TD:WaitForChild("Zvuk")
local K = require(Tema:WaitForChild("KonfigZvuka"))
local L = require(Tema:WaitForChild("ZvukLogika"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local ProfilKlijent = require(TD:WaitForChild("Osnova"):WaitForChild("ProfilKlijent"))

local LP = Players.LocalPlayer

------------------------------------------------------------------ grupe i klizači
local function grupa(ime: string, atribut: string): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = ime
	local function osvezi()
		local v = LP:GetAttribute(atribut)
		g.Volume = if type(v) == "number" then math.clamp(v / 100, 0, 1) else 1
	end
	osvezi()
	LP:GetAttributeChangedSignal(atribut):Connect(osvezi)
	g.Parent = SoundService
	return g
end
local grMuzika = grupa("TillDawn_Muzika", "TD_GlasMuzike")
local grZvuci = grupa("TillDawn_Zvuci", "TD_GlasZvuka")

-- scena otvaranja jele (ScenaFX) stoji u workspace-u dok je nagrada na ekranu
local function otvaranje(): boolean
	return workspace:FindFirstChild("TD_OtvaranjeScena") ~= nil
end

local function primiZvuk(o: Instance)
	if o:IsA("Sound") and not o.SoundGroup then
		o.SoundGroup = grZvuci
	end
end
for _, mesto in { workspace :: Instance, SoundService :: Instance } do
	mesto.DescendantAdded:Connect(primiZvuk)
	for _, o in mesto:GetDescendants() do
		primiZvuk(o)
	end
end

------------------------------------------------------------------ petlje
local folder = Instance.new("Folder")
folder.Name = "TillDawn_ZvukIgre"
folder.Parent = SoundService

local petlje: { [string]: Sound } = {}
for ime, id in K.ID do
	if id ~= "" and ime ~= "Klik" and ime ~= "Udarci" then
		local s = Instance.new("Sound")
		s.Name = ime
		s.SoundId = id
		s.Volume = 0
		s.Looped = ime ~= "Svitanje"
		s.SoundGroup = if K.MUZIKA[ime] then grMuzika else grZvuci
		s.Parent = folder
		petlje[ime] = s
	end
end
task.spawn(function()
	local svi: { Instance } = {}
	for _, s in petlje do
		table.insert(svi, s)
	end
	for _, ime in { "Udarci", "Klik" } do
		if K.ID[ime] ~= "" then
			local s = Instance.new("Sound")
			s.Name = ime .. "_ucitaj"
			s.SoundId = K.ID[ime]
			s.Parent = folder
			table.insert(svi, s)
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(svi)
	end)
end)

-- Svira sve što je u tabeli ciljeva, i kad je glasnoća 0: tri sloja runde krenu u istom kadru, pa su u istom taktu
-- (sloj koji se kasnije učita uskoči na mesto prvog). Svitanje prati sat runde.
local function kreni(ime: string, s: Sound)
	if ime == "Svitanje" then
		local od = RK.svitanjeOd()
		local t = if od > 0 then math.max(0, workspace:GetServerTimeNow() - od) else 0
		if s.TimeLength > 0 and t >= s.TimeLength then
			return
		end
		s:Play()
		s.TimePosition = t
		return
	end
	s:Play()
	local prvi = petlje.Runda1
	if (ime == "Runda2" or ime == "Runda3") and prvi and prvi.IsPlaying then
		s.TimePosition = prvi.TimePosition
	end
end

local function koren(p: Player?): BasePart?
	local lik = p and p.Character
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function listener(): (Player?, BasePart?)
	for _, p in Ucesnici.svi() do
		if p ~= LP and p:GetAttribute("TD_Uloga") == "Cuvar" then
			return p, koren(p)
		end
	end
	return nil, nil
end

local function podZemljom(p: Player?): boolean
	local lik = p and p.Character
	return lik ~= nil and (lik:GetAttribute("TD_PodZemljom") == true or lik:GetAttribute("TD_Juri") == true)
end

local function osveziPetlje(dt: number, cuvar: Player?, deo: BasePart?)
	local moj = koren(LP)
	local poz = if moj then moj.Position else Vector3.zero
	local daljina: number? = nil
	if moj and deo and not podZemljom(cuvar) then
		daljina = (deo.Position - poz).Magnitude
	end
	local ciljevi = L.ciljevi({
		faza = RK.faza(),
		uloga = RK.uloga(),
		pobednik = RK.pobednik(),
		pao = LP:GetAttribute("TD_Stanje") == "Pao",
		biom = RK.biom(),
		daljina = daljina,
		odCentra = Vector3.new(poz.X, 0, poz.Z).Magnitude,
		otvaranje = otvaranje(),
	}, K)
	for ime, s in petlje do
		local cilj = ciljevi[ime] or 0
		if s.Volume ~= cilj then
			s.Volume = L.korak(s.Volume, cilj, dt, K)
		end
		if ciljevi[ime] and not s.IsPlaying then
			if s.IsLoaded and (ime ~= "Svitanje" or RK.faza() == "Svitanje") then
				kreni(ime, s)
			end
		elseif s.Volume == 0 and not ciljevi[ime] and s.IsPlaying then
			s:Stop()
		end
	end
end

------------------------------------------------------------------ kratki zvuci
local function udarac(ime: string)
	local id, r = K.ID.Udarci, K.REGIJE[ime]
	if id == "" or not r then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "Udarac_" .. ime
	s.SoundId = id
	s.Volume = K.GLASNOCA.Udarci
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r[1], r[2])
	s.SoundGroup = grZvuci
	s.Parent = folder
	s:Play()
	task.delay(r[2] - r[1] + 3, s.Destroy, s) -- +3: ako se atlas još učitava
end

-- dugmad: u jednom kadru zazvoni samo najvažnije
local uRedu: string? = nil
local function ui(ime: string)
	if not uRedu or K.PREDNOST[ime] > K.PREDNOST[uRedu] then
		uRedu = ime
	end
end
RunService.Heartbeat:Connect(function()
	local ime = uRedu
	if not ime then
		return
	end
	uRedu = nil
	-- predstava otvaranja ima svoje zvuke tapkanja; u rundi dugmad ćute (strah, i telefon ima dugmad za kretanje)
	if ime == "klik" and (otvaranje() or RK.uRundi()) then
		return
	end
	udarac(ime)
end)

local function primiDugme(o: Instance)
	if o:IsA("GuiButton") then
		o.Activated:Connect(function()
			ui("klik")
		end)
	end
end
local pg = LP:WaitForChild("PlayerGui")
pg.DescendantAdded:Connect(primiDugme)
for _, o in pg:GetDescendants() do
	primiDugme(o)
end

local prozor: string? = nil
UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	if ime ~= prozor then
		ui(if ime then "otvori" else "zatvori")
		prozor = ime
	end
end)

local function poruka(_: any, vrsta: any)
	if vrsta == "Upozorenje" then
		ui("greska")
	end
end
UIDogadjaji.Poruka:Connect(poruka)
Remotes.dogadjaj("Poruka").OnClientEvent:Connect(poruka)

LP:GetAttributeChangedSignal("TD_Glas"):Connect(function()
	local g = LP:GetAttribute("TD_Glas")
	if type(g) == "string" and g ~= "" then
		ui("glas")
	end
end)

local jela = L.brojJela(LP:GetAttribute("TD_RundaJele"))
LP:GetAttributeChangedSignal("TD_RundaJele"):Connect(function()
	local n = L.brojJela(LP:GetAttribute("TD_RundaJele"))
	if n > jela then
		ui("nagrada")
	end
	jela = n
end)

local spojeno: number? = nil
local function profil(p: any)
	local n = p and p.statistika and p.statistika.spojeno
	if type(n) ~= "number" then
		return
	end
	if spojeno and n > spojeno then
		ui("spojeno")
	end
	spojeno = n
end
profil(ProfilKlijent.pregled())
ProfilKlijent.Promenjen:Connect(profil)

------------------------------------------------------------------ trenuci runde
local porazU = -math.huge
local function poraz()
	if os.clock() - porazU > 10 then -- poslednji uhvaćen: ispao i izgubio u istom trenutku
		porazU = os.clock()
		udarac("poraz")
	end
end

local faza = RK.faza()
RK.Promena:Connect(function(ime: string)
	if ime ~= "TD_Runda_Faza" then
		return
	end
	local nova = RK.faza()
	if nova == faza then
		return
	end
	faza = nova
	-- uloga i pobednik stižu u istom paketu, ali ne zna se kojim redom
	task.delay(0.1, function()
		if faza ~= nova or not RK.uRundi() then
			return
		end
		if nova == "Noc" then
			udarac("pocetak")
		elseif nova == "Kraj" then
			local moja = if RK.uloga() == "Cuvar" then "Cuvar" else "Tragaci"
			if RK.pobednik() == moja then
				udarac("pobeda")
			else
				poraz()
			end
		end
	end)
end)

LP:GetAttributeChangedSignal("TD_Stanje"):Connect(function()
	local s = LP:GetAttribute("TD_Stanje")
	if s == "Pao" then
		udarac("uhvacen")
	end
end)
-- Ispao se ne vidi preko atributa: server ga u istom trenutku vrati na Aktivan (proba 23.12.), pa se sluša remote
Remotes.dogadjaj("Hvatanje").OnClientEvent:Connect(poraz)

------------------------------------------------------------------ Listener klikće
local sledeciKlik = 0
local nasumicno = Random.new()
local function klikni(cuvar: Player?, deo: BasePart?)
	local sada = os.clock()
	if RK.uloga() ~= "Tragac" or not deo then
		sledeciKlik = sada + 4 -- ne odmah kad se pojavi
		return
	end
	if sada < sledeciKlik or podZemljom(cuvar) or K.ID.Klik == "" then
		return
	end
	sledeciKlik = sada + nasumicno:NextNumber(K.KLIK_RAZMAK.Min, K.KLIK_RAZMAK.Max)
	local r = K.KLIK_REGIJE[nasumicno:NextInteger(1, #K.KLIK_REGIJE)]
	local s = Instance.new("Sound")
	s.Name = "ListenerKlik"
	s.SoundId = K.ID.Klik
	s.Volume = K.GLASNOCA.Klik
	s.PlaybackSpeed = nasumicno:NextNumber(0.94, 1.06)
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r[1], r[2])
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = K.KLIK_DOMET.Min
	s.RollOffMaxDistance = K.KLIK_DOMET.Max
	s.SoundGroup = grZvuci
	s.Parent = deo
	s:Play()
	task.delay(5, s.Destroy, s)
end

------------------------------------------------------------------ glavna petlja (20 puta u sekundi)
local otkucaj = 0
while true do
	local dt = task.wait(0.05)
	local cuvar, deo: BasePart? = nil, nil
	if RK.uloga() == "Tragac" then
		cuvar, deo = listener()
	end
	osveziPetlje(dt, cuvar, deo)
	klikni(cuvar, deo)
	-- poslednje sekunde glasanja
	if RK.faza() == "Glasanje" and LP:GetAttribute("TD_Preskace") ~= true then
		local s = math.ceil(RK.preostalo())
		if s ~= otkucaj and s >= 1 and s <= K.OTKUCAJA then
			ui("otkucaj")
		end
		otkucaj = s
	end
end
