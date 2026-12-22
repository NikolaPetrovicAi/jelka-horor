--!strict
--[[
	PLAC  (ModuleScript "Plac" u ServerScriptService.TillDawn.Plac) — nit T7, samo server

	Placevi: 10 placeva (60 × 60) u bazi 4 × 4 oko trga (20.12.), svaki igrač dobija jedan.
	Nova igra (skrivalica): ovaj modul radi dodelu placa i spawn. Izgled placa (panjevi, bina, koliba, stepeni) pravi PlacPrikaz,
	spajanje, ciljeve i izbor powerupa radi Spajanje. Stari gaj, dugmići, zarada i Keep/Sell su isključeni (KonfigPlaca).
	Na placu: gaj sa slotovima (jele zarađuju $/s), dugmići za kupovinu (KonfigPlaca), modeli kupljenog.
	U bazi: Peddler (Sell). Offline rast do 8 h se plaća pri ulasku.

	Gde je šta u igri (pravi ga ovaj modul):
	  workspace.TillDawn_Placevi.Plac_1..8   Model, pivot = centar placa na tlu, napred (-Z) = ulaz, ka trgu
	      atributi: TD_Broj (1..8), TD_Vlasnik (UserId ili 0)
	      Gaj/        Slot_N (oznaka praznog mesta) i Jela_<vrsta> (atributi TD_Uid, TD_Vrsta, TD_Slot, TD_Bound, TD_Vlasnik)
	      Kupljeno/   <dugmeId> modeli (iz ServerStorage.TillDawn.Plac.Modeli ili privremeni)
	      Dugmad/     Dugme_<id> (atribut TD_Dugme); dodir ili Plac_Kupi kupuje
	  workspace.TillDawn_Placevi.Peddler     (ili "TD_Peddler" sa mape) sa ProximityPrompt (atribut TD_Peddler)
	  Player atributi: TD_Plac (1..8), TD_Zarada ($/s sada), TD_Oprema_<Mesto> (id opreme)

	Šabloni (ako postoje, inače privremeni delovi):
	  ServerStorage.TillDawn.Plac.Modeli.<dugmeId> | Dugme | SlotOznaka | Peddler | Saksija | Saksija_Bound   (T9)
	  ServerStorage.TillDawn.Jele.Jela_<vrsta>                                                            (T2)
	Centar i smer kapije placa: KonfigPlaca.PLACEVI (visina tla se meri zrakom).

	API (docs/API_UGOVOR.md, T7):
	  Plac.pokreni()
	  Plac.placIgraca(igrac) -> Model?;  Plac.vlasnik(plac) -> Player?
	  Plac.posadi(igrac, vrstaId, slot?) -> JelaUGaju?
	  Plac.ukloni(igrac, uid) -> JelaUGaju?;  Plac.vrati(igrac, jela) -> boolean;  Plac.postaviBound(igrac, uid) -> boolean
	  Plac.jeKeep(igrac, uid) -> boolean;  Plac.najredjaNezasticena(igrac) -> JelaUGaju?
	  Plac.zaradaPoSekundi(igrac) -> number;  Plac.postaviBrojSlotova(igrac, n) -> boolean
	  Plac.modelJele(igrac, uid) -> Model?;  Plac.naPlac(igrac);  Plac.efekti(igrac) -> Efekat;  Plac.oprema(igrac) -> { [mesto]: Efekat }
	  Signali: Plac.Dodeljen(igrac, plac), Plac.Kupljeno(igrac, dugmeId), Plac.Odluka(igrac, uid, "Keep" | "Sell")
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local PlacDeljeno = TD:WaitForChild("Plac")
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local Ekonomija = require(Osnova:WaitForChild("Ekonomija"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local Signal = require(Osnova:WaitForChild("Signal"))
local Provera = require(Osnova:WaitForChild("Provera"))
local K = require(PlacDeljeno:WaitForChild("KonfigPlaca"))
local L = require(PlacDeljeno:WaitForChild("PlacLogika"))
local PlacPrikaz = require(script.Parent:WaitForChild("PlacPrikaz"))

local OsnovaServer = SSS:WaitForChild("TillDawn"):WaitForChild("Osnova")
local Profili = require(OsnovaServer:WaitForChild("Profili"))
local RemotesServer = require(OsnovaServer:WaitForChild("RemotesServer"))

type JelaUGaju = Tipovi.JelaUGaju
type Profil = Tipovi.Profil
type Efekat = K.Efekat

type PlacStanje = {
	broj: number,
	model: Model,
	cf: CFrame, -- centar na tlu, LookVector = ka ulazu (ka trgu)
	vlasnik: Player?,
	gaj: Folder,
	kupljeno: Folder,
	dugmad: Folder,
}

type IgracStanje = {
	plac: PlacStanje,
	keep: { [string]: boolean }, -- uid -> Keep (noćas 3x); briše se u zoru/dan
	odluke: { [string]: boolean }, -- uid -> čeka Keep/Sell
	uklonjeni: { [string]: number }, -- uid -> slot odakle ga je čuvar uzeo (za vrati)
	poslednjaPoruka: number,
	poslednjiDodir: number,
}

local M = {}

M.Dodeljen = Signal.novi()
M.Kupljeno = Signal.novi()
M.Odluka = Signal.novi()

local placevi: { PlacStanje } = {}
local igraci: { [Player]: IgracStanje } = {}
local folderPlaceva: Folder? = nil
local peddlerDeo: BasePart? = nil
local pokrenut = false

------------------------------------------------------------------ pomoćno: tlo, šabloni, delovi

local function sablon(putanja: { string }): Instance?
	local i: Instance? = SS
	for _, ime in putanja do
		i = (i :: Instance):FindFirstChild(ime)
		if not i then
			return nil
		end
	end
	return i
end

local function sablonModela(ime: string): Instance?
	return sablon({ "TillDawn", "Plac", "Modeli", ime })
end

local function visinaTla(x: number, z: number, podrazumevano: number): number
	local iskljuci: { Instance } = {}
	if folderPlaceva then
		table.insert(iskljuci, folderPlaceva)
	end
	local jeleSuma = workspace:FindFirstChild("TillDawn_Jele")
	if jeleSuma then
		table.insert(iskljuci, jeleSuma)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = iskljuci
	local rez = workspace:Raycast(Vector3.new(x, podrazumevano + 400, z), Vector3.new(0, -900, 0), params)
	return if rez then rez.Position.Y else podrazumevano
end

-- Lokalna tačka placa (x, z) spuštena na tlo -> CFrame u svetu (okrenut kao plac).
local function naPlacu(plac: PlacStanje, x: number, z: number, rotY: number?): CFrame
	local svet = plac.cf * CFrame.new(x, 0, z)
	local y = visinaTla(svet.X, svet.Z, plac.cf.Y)
	local okret = plac.cf.Rotation * CFrame.Angles(0, math.rad(rotY or 0), 0)
	return CFrame.new(svet.X, y, svet.Z) * okret
end

local function deo(roditelj: Instance, ime: string, vel: Vector3, cf: CFrame, boja: Color3, mat: Enum.Material?, sudar: boolean?): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = vel
	p.CFrame = cf
	p.Color = boja
	p.Material = mat or Enum.Material.Wood
	p.Anchored = true
	p.CanCollide = sudar == true
	p.CanTouch = false
	p.CanQuery = sudar == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = roditelj
	return p
end

local DRVO = Color3.fromRGB(92, 64, 44)
local KAMEN = Color3.fromRGB(110, 110, 112)
local METAL = Color3.fromRGB(60, 60, 64)
local TOPLO = Color3.fromRGB(255, 180, 110)

local function svetlo(p: BasePart, domet: number, jacina: number)
	local l = Instance.new("PointLight")
	l.Range = domet
	l.Brightness = jacina
	l.Color = TOPLO
	l.Shadows = false
	l.Parent = p
end

local function natpis(roditelj: BasePart, tekst: string, boja: Color3, visina: number, maxDaljina: number): TextLabel
	local b = Instance.new("BillboardGui")
	b.Name = "Natpis"
	b.Size = UDim2.fromOffset(160, 50)
	b.StudsOffsetWorldSpace = Vector3.new(0, visina, 0)
	b.MaxDistance = maxDaljina
	b.LightInfluence = 0
	b.AlwaysOnTop = false
	b.Parent = roditelj
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = boja
	t.TextStrokeTransparency = 0.4
	t.Text = tekst
	t.Parent = b
	return t
end

------------------------------------------------------------------ privremeni modeli (dok T9 ne napravi prave)

-- Svaki gradi delove u lokalnim koordinatama placa. Pravi modeli (T9) imaju pivot u centru placa.
local PRIVREMENI: { [string]: (Model, PlacStanje) -> () } = {}

local function ogradaSaKapijom(m: Model, plac: PlacStanje, visina: number, debljina: number, boja: Color3, mat: Enum.Material)
	local pola = K.VELICINA / 2 - 2
	local otvor = 14
	local bocna = (pola * 2 - otvor) / 2
	local function zid(ime: string, x: number, z: number, duzina: number, rot: number)
		local cf = naPlacu(plac, x, z, rot) * CFrame.new(0, visina / 2, 0)
		deo(m, ime, Vector3.new(duzina, visina, debljina), cf, boja, mat, true)
	end
	zid("Nazad", 0, pola, pola * 2, 0)
	zid("Levo", -pola, 0, pola * 2, 90)
	zid("Desno", pola, 0, pola * 2, 90)
	zid("NapredLevo", -pola + bocna / 2, -pola, bocna, 0)
	zid("NapredDesno", pola - bocna / 2, -pola, bocna, 0)
end

PRIVREMENI.Fence = function(m, plac)
	ogradaSaKapijom(m, plac, 4, 0.6, DRVO, Enum.Material.Wood)
end
PRIVREMENI.StoneWall = function(m, plac)
	ogradaSaKapijom(m, plac, 7, 2, KAMEN, Enum.Material.Cobblestone)
end
PRIVREMENI.Gate = function(m, plac)
	local pola = K.VELICINA / 2 - 2
	for _, x in { -3.5, 3.5 } do
		deo(m, "Krilo", Vector3.new(7, 5, 0.5), naPlacu(plac, x, -pola) * CFrame.new(0, 2.5, 0), DRVO, Enum.Material.WoodPlanks)
	end
end
PRIVREMENI.Watchtower = function(m, plac)
	local cf = naPlacu(plac, -46, -46)
	deo(m, "Kula", Vector3.new(6, 16, 6), cf * CFrame.new(0, 8, 0), DRVO, Enum.Material.WoodPlanks, true)
	deo(m, "Krov", Vector3.new(8, 1, 8), cf * CFrame.new(0, 16.5, 0), DRVO, Enum.Material.Wood)
end
PRIVREMENI.Lanterns = function(m, plac)
	for _, xz in { { -10, -48 }, { 10, -48 }, { -48, 4 }, { 48, 4 } } do
		local cf = naPlacu(plac, xz[1], xz[2])
		deo(m, "Stub", Vector3.new(0.5, 6, 0.5), cf * CFrame.new(0, 3, 0), METAL, Enum.Material.Metal)
		local f = deo(m, "Fenjer", Vector3.new(1, 1.2, 1), cf * CFrame.new(0, 6.4, 0), TOPLO, Enum.Material.Neon)
		svetlo(f, 22, 1.2)
	end
end
PRIVREMENI.Bonfire = function(m, plac)
	local cf = naPlacu(plac, 0, -10)
	deo(m, "Cepanice", Vector3.new(4, 1, 4), cf * CFrame.new(0, 0.5, 0), DRVO, Enum.Material.Wood)
	local v = deo(m, "Vatra", Vector3.new(2, 2, 2), cf * CFrame.new(0, 1.8, 0), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
	v.Transparency = 0.3
	svetlo(v, 35, 1.6)
end
PRIVREMENI.Floodlight = function(m, plac)
	local cf = naPlacu(plac, 48, -48)
	deo(m, "Stub", Vector3.new(0.8, 18, 0.8), cf * CFrame.new(0, 9, 0), METAL, Enum.Material.Metal)
	local r = deo(m, "Reflektor", Vector3.new(3, 2, 1), cf * CFrame.new(0, 18, 0) * CFrame.Angles(math.rad(-30), math.rad(45), 0), Color3.new(1, 1, 0.9), Enum.Material.Neon)
	local s = Instance.new("SpotLight")
	s.Range = 60
	s.Angle = 70
	s.Brightness = 2
	s.Face = Enum.NormalId.Front
	s.Parent = r
end
PRIVREMENI.BearTrap = function(m, plac)
	local cf = naPlacu(plac, -8, -64)
	deo(m, "Zamka", Vector3.new(3, 0.3, 3), cf * CFrame.new(0, 0.15, 0), METAL, Enum.Material.Metal)
end
PRIVREMENI.BellLine = function(m, plac)
	local cf = naPlacu(plac, 0, -K.VELICINA / 2 - 1)
	deo(m, "Konopac", Vector3.new(K.VELICINA - 6, 0.15, 0.15), cf * CFrame.new(0, 1.2, 0), Color3.fromRGB(150, 130, 100), Enum.Material.Fabric)
	for x = -40, 40, 20 do
		deo(m, "Zvono", Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(x, 0.9, 0), Color3.fromRGB(180, 150, 70), Enum.Material.Metal)
	end
end
PRIVREMENI.SaltCircle = function(m, plac)
	local bela = Color3.fromRGB(235, 235, 230)
	for _, t in { { 0, 1, 90, 0 }, { 0, 51, 90, 0 }, { -44, 26, 50, 90 }, { 44, 26, 50, 90 } } do
		deo(m, "So", Vector3.new(t[3], 0.1, 0.8), naPlacu(plac, t[1], t[2], t[4]) * CFrame.new(0, 0.05, 0), bela, Enum.Material.Sand)
	end
end
local function staklo(m: Model, plac: PlacStanje, z: number, dubina: number)
	local cf = naPlacu(plac, 0, z)
	local s = deo(m, "Staklo", Vector3.new(92, 10, dubina), cf * CFrame.new(0, 5, 0), Color3.fromRGB(200, 230, 235), Enum.Material.Glass)
	s.Transparency = 0.75
end
PRIVREMENI.Greenhouse = function(m, plac)
	staklo(m, plac, 41, 22)
end
PRIVREMENI.GreenhouseWing = function(m, plac)
	staklo(m, plac, 25, 10)
end
local function radnik(m: Model, plac: PlacStanje, x: number, z: number, boja: Color3)
	local cf = naPlacu(plac, x, z)
	deo(m, "Telo", Vector3.new(2, 5, 1), cf * CFrame.new(0, 2.5, 0), boja, Enum.Material.Fabric, true)
	local f = deo(m, "Fenjer", Vector3.new(0.6, 0.8, 0.6), cf * CFrame.new(1.4, 2.5, 0), TOPLO, Enum.Material.Neon)
	svetlo(f, 10, 0.8)
end
PRIVREMENI.OldWoodcutter = function(m, plac)
	radnik(m, plac, 46, 20, Color3.fromRGB(110, 70, 50))
end
PRIVREMENI.NightWatchman = function(m, plac)
	radnik(m, plac, -40, -40, Color3.fromRGB(40, 50, 80))
end

------------------------------------------------------------------ prikaz: kupljeni modeli

local function prikaziKupljeno(plac: PlacStanje, profil: Profil?)
	local vidljivi = if profil then L.vidljiviModeli(profil.kupljeno) else {}
	for _, dete in plac.kupljeno:GetChildren() do
		if not vidljivi[dete.Name] then
			dete:Destroy()
		end
	end
	for id in vidljivi do
		if not plac.kupljeno:FindFirstChild(id) then
			local s = sablonModela(id)
			if s and s:IsA("Model") then
				local m = s:Clone()
				m.Name = id
				m:PivotTo(plac.cf)
				m.Parent = plac.kupljeno
			elseif PRIVREMENI[id] then
				local m = Instance.new("Model")
				m.Name = id
				m:SetAttribute("TD_Privremeno", true)
				PRIVREMENI[id](m, plac)
				m.WorldPivot = plac.cf
				m.Parent = plac.kupljeno
			end
		end
	end
end

------------------------------------------------------------------ prikaz: gaj

local function bojaRetkosti(vrstaId: string): Color3
	local r = KonfigJela.retkost(vrstaId)
	return if r then Color3.fromRGB(r.boja[1], r.boja[2], r.boja[3]) else Color3.new(1, 1, 1)
end

local function privremenaJela(vrstaId: string): Model
	local m = Instance.new("Model")
	local r = KonfigJela.retkost(vrstaId)
	local h = if r then r.visina else 3
	local o = CFrame.new()
	local grudva = deo(m, "Grudva", Vector3.new(h * 0.35, h * 0.2, h * 0.35), o * CFrame.new(0, h * 0.1, 0), Color3.fromRGB(70, 50, 35), Enum.Material.Ground)
	grudva.Shape = Enum.PartType.Ball
	local zelena = Color3.fromRGB(35, 70, 45)
	for i = 0, 2 do
		local s = (1 - i * 0.3) * h * 0.5
		local d = deo(m, "Iglice", Vector3.new(h * 0.28, s, s), o * CFrame.new(0, h * (0.32 + i * 0.22), 0) * CFrame.Angles(0, 0, math.rad(90)), zelena, Enum.Material.Grass)
		d.Shape = Enum.PartType.Cylinder
	end
	local sjaj = deo(m, "_Sjaj", Vector3.new(0.2, h * 0.5, h * 0.5), o * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), bojaRetkosti(vrstaId), Enum.Material.Neon)
	sjaj.Shape = Enum.PartType.Cylinder
	sjaj.Transparency = 0.4
	m.PrimaryPart = grudva
	m.WorldPivot = CFrame.new()
	return m
end

local function napraviJelu(plac: PlacStanje, igrac: Player, slot: number, j: JelaUGaju, keep: boolean): Model
	local s = sablon({ "TillDawn", "Jele", "Jela_" .. j.vrsta })
	local m: Model
	if s and s:IsA("Model") then
		m = s:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Highlight") then
				d:Destroy() -- i ugašen Highlight troši jedno od 255 mesta kod svakog igrača
			end
		end
	else
		m = privremenaJela(j.vrsta)
	end
	m.Name = "Jela_" .. j.vrsta
	local x, z = L.slotLokalno(slot)
	local cf = naPlacu(plac, x, z, (slot * 47) % 360)
	m:PivotTo(cf)

	-- saksija: zlatna za Bound
	local imeSaksije = if j.bound then "Saksija_Bound" else "Saksija"
	local ss = sablonModela(imeSaksije)
	if ss and ss:IsA("Model") then
		local sm = ss:Clone()
		sm.Name = "Saksija"
		sm:PivotTo(cf)
		sm.Parent = m
	elseif j.bound then
		local p = deo(m, "Saksija", Vector3.new(1.2, 3, 3), cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(230, 180, 60), Enum.Material.Metal)
		p.Shape = Enum.PartType.Cylinder
	end

	m:SetAttribute("TD_Uid", j.uid)
	m:SetAttribute("TD_Vrsta", j.vrsta)
	m:SetAttribute("TD_Slot", slot)
	m:SetAttribute("TD_Bound", j.bound)
	m:SetAttribute("TD_Vlasnik", igrac.UserId)

	local v = KonfigJela.vrsta(j.vrsta)
	local r = KonfigJela.retkost(j.vrsta)
	local glavni = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if v and r and glavni then
		local tekst = if K.ZARADA_UKLJUCENA then v.ime .. "\n" .. Ekonomija.formatPara(Ekonomija.zaradaJele(j, keep)) .. "/s" else v.ime
		if j.bound then
			tekst ..= "  BOUND"
		elseif keep then
			tekst ..= "  KEEP"
		end
		natpis(glavni :: BasePart, tekst, bojaRetkosti(j.vrsta), r.visina + 1.5, 45)
	end
	m.Parent = plac.gaj
	return m
end

local function prikaziGaj(igrac: Player?, plac: PlacStanje, profil: Profil?)
	-- jele: obriši sve, pa nacrtaj iz profila (gaj je mali, ovo se dešava samo pri promeni)
	local postojece: { [string]: Model } = {}
	for _, d in plac.gaj:GetChildren() do
		local uid = d:GetAttribute("TD_Uid")
		if d:IsA("Model") and type(uid) == "string" then
			postojece[uid] = d
		end
	end
	local st = if igrac then igraci[igrac] else nil
	local brojSlotova = if profil then math.min(profil.brojSlotova, #K.SLOTOVI) else 0
	local zauzeto: { [number]: boolean } = {}
	if profil and igrac then
		for slotS, j in profil.gaj do
			local slot = tonumber(slotS) :: number
			if not K.SLOTOVI[slot] then
				continue -- mesto ne postoji u rasporedu (dodeli ga preseli)
			end
			zauzeto[slot] = true
			local keep = st ~= nil and st.keep[j.uid] == true
			local m = postojece[j.uid]
			if
				m
				and m:GetAttribute("TD_Slot") == slot
				and m:GetAttribute("TD_Bound") == j.bound
				and m:GetAttribute("TD_Keep") == keep
			then
				postojece[j.uid] = nil
			else
				local novi = napraviJelu(plac, igrac, slot, j, keep)
				novi:SetAttribute("TD_Keep", keep)
			end
		end
	end
	for _, m in postojece do
		m:Destroy()
	end
	-- oznake praznih slotova
	for n = 1, 40 do -- 40 = stari raspored; briše i zaostale oznake
		local ime = "Slot_" .. n
		local oznaka = plac.gaj:FindFirstChild(ime)
		local treba = n <= brojSlotova and not zauzeto[n]
		if treba and not oznaka then
			local x, z = L.slotLokalno(n)
			local cf = naPlacu(plac, x, z)
			local s = sablonModela("SlotOznaka")
			if s and s:IsA("Model") then
				local k = s:Clone()
				k.Name = ime
				k:PivotTo(cf)
				k.Parent = plac.gaj
			else
				local p = deo(plac.gaj, ime, Vector3.new(0.2, 4, 4), cf * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 230, 255), Enum.Material.Neon)
				p.Shape = Enum.PartType.Cylinder
				p.Transparency = 0.7
			end
		elseif not treba and oznaka then
			oznaka:Destroy()
		end
	end
end

------------------------------------------------------------------ prikaz: dugmad

local function bojaDugmeta(moze: boolean): Color3
	return if moze then Color3.fromRGB(80, 200, 110) else Color3.fromRGB(150, 70, 60)
end

local function osveziBojeDugmadi(plac: PlacStanje, profil: Profil?)
	for _, d in plac.dugmad:GetChildren() do
		local id = d:GetAttribute("TD_Dugme")
		local dg = K.dugme(id)
		if dg and profil then
			local moze = profil.pare >= dg.cena
			local pad = if d:IsA("BasePart") then d else d:FindFirstChild("Pad", true)
			if pad and pad:IsA("BasePart") then
				pad.Color = bojaDugmeta(moze)
			end
		end
	end
end

local kupi: (Player, string) -> boolean -- napred

local function prikaziDugmad(plac: PlacStanje, profil: Profil?)
	plac.dugmad:ClearAllChildren()
	if not profil then
		return
	end
	local dostupni = L.dostupni(profil.kupljeno, profil.oprema)
	for i, id in dostupni do
		local mesto = K.DUGMAD_MESTA[i]
		if not mesto then
			break
		end
		local dg = K.DUGMICI[id]
		local cf = naPlacu(plac, mesto[1], mesto[2])
		local tekst = dg.ime .. "\n" .. Ekonomija.formatPara(dg.cena)
		local inst: Instance
		local pad: BasePart
		local s = sablonModela("Dugme")
		if s and s:IsA("Model") then
			local m = s:Clone()
			m:PivotTo(cf)
			local p = m:FindFirstChild("Pad", true)
			pad = if p and p:IsA("BasePart") then p else (m:FindFirstChildWhichIsA("BasePart", true) :: BasePart)
			inst = m
		else
			local p = deo(plac.dugmad, "Pad", Vector3.new(0.6, 5, 5), cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), bojaDugmeta(false), Enum.Material.Neon, true)
			p.Shape = Enum.PartType.Cylinder
			pad = p
			inst = p
		end
		inst.Name = "Dugme_" .. id
		inst:SetAttribute("TD_Dugme", id)
		pad.CanTouch = true
		local natpisDeo = inst:FindFirstChild("Natpis", true)
		natpis(if natpisDeo and natpisDeo:IsA("BasePart") then natpisDeo else pad, tekst, Color3.new(1, 1, 1), 3, 60)
		local nastao = os.clock()
		pad.Touched:Connect(function(hit: BasePart)
			-- novo dugme se pojavi ispod igrača koji je upravo kupio prethodno: ne kupuj odmah
			if os.clock() - nastao < 1.5 then
				return
			end
			local lik = hit.Parent
			local igrac = if lik and lik:IsA("Model") then Players:GetPlayerFromCharacter(lik) else nil
			if not igrac or plac.vlasnik ~= igrac then
				return
			end
			local st = igraci[igrac]
			if not st or os.clock() - st.poslednjiDodir < 0.6 then
				return
			end
			st.poslednjiDodir = os.clock()
			kupi(igrac, id)
		end)
		inst.Parent = plac.dugmad
	end
	osveziBojeDugmadi(plac, profil)
end

------------------------------------------------------------------ stanje igrača

local function poruka(igrac: Player, tekst: string, vrsta: string?, ogranicena: boolean?)
	local st = igraci[igrac]
	if ogranicena and st then
		if os.clock() - st.poslednjaPoruka < 3 then
			return
		end
		st.poslednjaPoruka = os.clock()
	end
	RemotesServer.poruka(igrac, tekst, vrsta or "Info", 3)
end

local function osveziZaradu(igrac: Player)
	igrac:SetAttribute("TD_Zarada", M.zaradaPoSekundi(igrac))
end

local function osveziOpremu(igrac: Player, profil: Profil)
	for mesto in K.MESTA_OPREME do
		local id = profil.opremljeno[mesto]
		igrac:SetAttribute("TD_Oprema_" .. mesto, if id and profil.oprema[id] then id else nil)
	end
end

local function osveziSve(igrac: Player)
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil then
		return
	end
	prikaziKupljeno(st.plac, if K.DUGMAD_UKLJUCENA then profil else nil)
	if K.STARI_GAJ then
		prikaziGaj(igrac, st.plac, profil)
	end
	prikaziDugmad(st.plac, if K.DUGMAD_UKLJUCENA then profil else nil)
	osveziZaradu(igrac)
	osveziOpremu(igrac, profil)
end

local function nadjiSlot(profil: Profil, uid: string): (string?, JelaUGaju?)
	for slot, j in profil.gaj do
		if j.uid == uid then
			return slot, j
		end
	end
	return nil, nil
end

------------------------------------------------------------------ kupovina

kupi = function(igrac: Player, id: string): boolean
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil then
		return false
	end
	if K.KUPOVINA_SAMO_DANJU and TD:GetAttribute("Faza") == "Noc" then
		poruka(igrac, "You can only build during the day.", "Upozorenje", true)
		return false
	end
	local ok, razlog = L.mozeKupiti(id, profil.kupljeno, profil.oprema, profil.pare)
	if not ok then
		if razlog == "NemaPara" then
			local dg = K.DUGMICI[id]
			poruka(igrac, "Not enough money. You need " .. Ekonomija.formatPara(dg.cena - profil.pare) .. " more.", "Upozorenje", true)
		end
		return false
	end
	local dg = K.DUGMICI[id]
	if not Profili.oduzmiPare(igrac, dg.cena, "Kupovina") then
		return false
	end
	Profili.izmeni(igrac, function(p)
		if dg.oprema then
			p.oprema[id] = true
			if p.opremljeno[dg.oprema] == nil then
				p.opremljeno[dg.oprema] = id
			end
		else
			p.kupljeno[id] = true
			p.brojSlotova = L.brojSlotova(p.kupljeno, p.brojSlotova)
		end
	end)
	osveziSve(igrac)
	poruka(igrac, dg.ime .. " bought!", "Nagrada")
	M.Kupljeno:Fire(igrac, id)
	return true
end

------------------------------------------------------------------ Keep / Sell / Peddler

local function prodaj(igrac: Player, uid: string): boolean
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil then
		return false
	end
	local slot, j = nadjiSlot(profil, uid)
	if not slot or not j then
		return false
	end
	if j.bound and not K.BOUND_SE_PRODAJE then
		poruka(igrac, "Bound firs cannot be sold.", "Upozorenje", true)
		return false
	end
	local cena = Ekonomija.cenaProdaje(j.vrsta)
	Profili.izmeni(igrac, function(p)
		p.gaj[slot] = nil
		p.statistika.prodato += 1
	end)
	Profili.dodajPare(igrac, cena, "Sell")
	st.keep[uid] = nil
	st.odluke[uid] = nil
	osveziSve(igrac)
	local v = KonfigJela.vrsta(j.vrsta)
	poruka(igrac, "The Peddler paid " .. Ekonomija.formatPara(cena) .. " for your " .. (if v then v.ime else "fir") .. ".", "Nagrada")
	return true
end

local function odluci(igrac: Player, uid: string, izbor: string)
	local st = igraci[igrac]
	if not st or not st.odluke[uid] then
		return
	end
	st.odluke[uid] = nil
	if izbor == "Sell" then
		if not prodaj(igrac, uid) then
			return
		end
	else
		izbor = "Keep"
		st.keep[uid] = true
		osveziSve(igrac)
	end
	M.Odluka:Fire(igrac, uid, izbor)
end

local function pitajOdluku(igrac: Player, j: JelaUGaju)
	local st = igraci[igrac]
	if not st then
		return
	end
	st.odluke[j.uid] = true
	local cuvar = KonfigJela.cuvarZa(j.vrsta) or "The forest"
	RemotesServer.posalji("Plac_PitajOdluku", igrac, j.uid, j.vrsta, cuvar, K.ODLUKA_SEKUNDI)
	task.delay(K.ODLUKA_SEKUNDI + 1, function()
		if igraci[igrac] == st and st.odluke[j.uid] then
			odluci(igrac, j.uid, K.ODLUKA_PODRAZUMEVANO)
		end
	end)
end

------------------------------------------------------------------ placevi: pravljenje, dodela, oslobađanje

local function napraviPlaceve()
	local f = workspace:FindFirstChild("TillDawn_Placevi")
	if not f then
		local novi = Instance.new("Folder")
		novi.Name = "TillDawn_Placevi"
		novi.Parent = workspace
		f = novi
	end
	folderPlaceva = f :: Folder
	for broj = 1, K.BROJ_PLACEVA do
		local x, z = L.centarPlaca(broj)
		local dx, dz = L.smerPlaca(broj)
		local y = visinaTla(x, z, 0)
		local centar = Vector3.new(x, y, z)
		local cf = CFrame.lookAt(centar, centar + Vector3.new(dx, 0, dz)) -- LookVector = ka ulazu i trgu

		local stari = (f :: Folder):FindFirstChild("Plac_" .. broj)
		if stari then
			stari:Destroy()
		end
		local m = Instance.new("Model")
		m.Name = "Plac_" .. broj
		m:SetAttribute("TD_Broj", broj)
		m:SetAttribute("TD_Vlasnik", 0)
		local function podfolder(ime: string): Folder
			local fo = Instance.new("Folder")
			fo.Name = ime
			fo.Parent = m
			return fo
		end
		local plac: PlacStanje = {
			broj = broj,
			model = m,
			cf = cf,
			vlasnik = nil,
			gaj = podfolder("Gaj"),
			kupljeno = podfolder("Kupljeno"),
			dugmad = podfolder("Dugmad"),
		}
		-- nevidljiva ploča celog placa: pivot modela = centar placa, a GetBoundingBox = ceo plac (T5 tako proverava sadnju)
		local sidro = deo(m, "Centar", Vector3.new(K.VELICINA, 0.2, K.VELICINA), cf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		sidro.Transparency = 1
		m.PrimaryPart = sidro
		m.Parent = f
		placevi[broj] = plac
		PlacPrikaz.novi(m, function(x: number, z: number): CFrame
			return naPlacu(plac, x, z)
		end)
	end
end

local function napraviPeddlera()
	local naMapi = workspace:FindFirstChild("TD_Peddler", true)
	local koren: Instance
	if naMapi then
		koren = naMapi
	else
		local x, z = K.PEDDLER_POZICIJA.x, K.PEDDLER_POZICIJA.z
		local y = visinaTla(x, z, 0)
		local ka = Vector3.new(0, y, 0)
		local cf = CFrame.lookAt(Vector3.new(x, y, z), if (Vector3.new(x, y, z) - ka).Magnitude > 1 then ka else Vector3.new(x, y, z - 1))
		local s = sablonModela("Peddler")
		local m: Model
		if s and s:IsA("Model") then
			m = s:Clone()
			m:PivotTo(cf)
		else
			m = Instance.new("Model")
			deo(m, "Sto", Vector3.new(8, 3, 3), cf * CFrame.new(0, 1.5, 0), DRVO, Enum.Material.WoodPlanks, true)
			deo(m, "Krov", Vector3.new(9, 0.4, 5), cf * CFrame.new(0, 6, 0.5), Color3.fromRGB(90, 40, 40), Enum.Material.Fabric)
			local t = deo(m, "Trgovac", Vector3.new(2, 5, 1), cf * CFrame.new(0, 2.5, 2.5), Color3.fromRGB(60, 50, 45), Enum.Material.Fabric, true)
			local f = deo(m, "Fenjer", Vector3.new(0.6, 0.8, 0.6), cf * CFrame.new(3, 3.6, 0), TOPLO, Enum.Material.Neon)
			svetlo(f, 16, 1)
			m.PrimaryPart = t
		end
		m.Name = "Peddler"
		m.Parent = folderPlaceva
		koren = m
	end
	local deoP: BasePart? = nil
	if koren:IsA("BasePart") then
		deoP = koren
	elseif koren:IsA("Model") then
		deoP = koren.PrimaryPart or koren:FindFirstChildWhichIsA("BasePart", true)
	end
	if not deoP then
		warn("[TillDawn] Plac: Peddler nema nijedan deo, Sell ne radi")
		return
	end
	peddlerDeo = deoP
	if not koren:FindFirstChildWhichIsA("ProximityPrompt", true) then
		local pp = Instance.new("ProximityPrompt")
		pp.ActionText = "Sell"
		pp.ObjectText = "Peddler"
		pp.HoldDuration = 0
		pp.MaxActivationDistance = 10
		pp.RequiresLineOfSight = false
		pp:SetAttribute("TD_Peddler", true)
		pp.Parent = deoP
	end
	local pp = koren:FindFirstChildWhichIsA("ProximityPrompt", true)
	if pp then
		pp:SetAttribute("TD_Peddler", true)
	end
	natpis(deoP :: BasePart, "Peddler", Color3.fromRGB(255, 220, 160), 5, 80)
end

local function oslobodi(igrac: Player)
	local st = igraci[igrac]
	if not st then
		return
	end
	igraci[igrac] = nil
	local plac = st.plac
	plac.vlasnik = nil
	plac.model:SetAttribute("TD_Vlasnik", 0)
	plac.gaj:ClearAllChildren()
	plac.kupljeno:ClearAllChildren()
	plac.dugmad:ClearAllChildren()
	PlacPrikaz.oslobodi(plac.model)
end

function M.naPlac(igrac: Player)
	local st = igraci[igrac]
	local lik = igrac.Character
	if not st or not lik then
		return
	end
	local cf = naPlacu(st.plac, K.SPAWN.x, K.SPAWN.z, 180) * CFrame.new(0, K.SPAWN.y, 0)
	lik:PivotTo(cf)
end

local function dodeli(igrac: Player, profil: Profil)
	if igraci[igrac] or not igrac.Parent then
		return
	end
	local slobodan: PlacStanje? = nil
	for _, p in placevi do
		if p.vlasnik == nil then
			slobodan = p
			break
		end
	end
	if not slobodan then
		warn("[TillDawn] Plac: nema slobodnog placa za " .. igrac.Name)
		RemotesServer.poruka(igrac, "All plots are taken. Please join another server.", "Upozorenje", 6)
		return
	end
	local plac = slobodan :: PlacStanje
	plac.vlasnik = igrac
	plac.model:SetAttribute("TD_Vlasnik", igrac.UserId)
	igraci[igrac] = {
		plac = plac,
		keep = {},
		odluke = {},
		uklonjeni = {},
		poslednjaPoruka = 0,
		poslednjiDodir = 0,
	}
	igrac:SetAttribute("TD_Plac", plac.broj)

	-- slotovi prate kupljeno (ako se konfig promenio, npr. 40 -> 16 mesta 15.12.):
	-- jele sa mesta koja više ne postoje se presele na slobodna; ako mesta nema, Peddler ih otkupi.
	local slotovi = if K.STARI_GAJ then L.brojSlotova(profil.kupljeno, profil.brojSlotova) else profil.brojSlotova
	if slotovi ~= profil.brojSlotova then
		local otkup = 0
		Profili.izmeni(igrac, function(p)
			p.brojSlotova = slotovi
			local visak: { JelaUGaju } = {}
			for k, j in p.gaj do
				local n = tonumber(k)
				if not n or n > slotovi then
					p.gaj[k] = nil
					table.insert(visak, j)
				end
			end
			for _, j in visak do
				local n = L.slobodanSlot(p.gaj, slotovi)
				if n then
					p.gaj[tostring(n)] = j
				else
					otkup += Ekonomija.cenaProdaje(j.vrsta)
				end
			end
		end)
		if otkup > 0 then
			Profili.dodajPare(igrac, otkup, "Sell")
		end
	end

	-- offline rast (najviše 8 h)
	local offline = if K.ZARADA_UKLJUCENA then L.offlineIsplata(profil.gaj, Profili.offlineSekundi(igrac), profil.kupljeno) else 0
	if offline > 0 then
		Profili.dodajPare(igrac, offline, "Offline")
		task.delay(3, function()
			if igrac.Parent then
				RemotesServer.poruka(igrac, "While you were away, your grove earned " .. Ekonomija.formatPara(offline) .. ".", "Nagrada", 6)
			end
		end)
	end

	osveziSve(igrac)
	M.naPlac(igrac)
	M.Dodeljen:Fire(igrac, plac.model)
end

------------------------------------------------------------------ API

function M.placIgraca(igrac: Player): Model?
	local st = igraci[igrac]
	return if st then st.plac.model else nil
end

function M.vlasnik(plac: Model): Player?
	for _, p in placevi do
		if p.model == plac then
			return p.vlasnik
		end
	end
	return nil
end

function M.posadi(igrac: Player, vrstaId: string, slot: number?): JelaUGaju?
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not K.STARI_GAJ or not st or not profil or not KonfigJela.vrsta(vrstaId) then
		return nil
	end
	local n = L.slobodanSlot(profil.gaj, math.min(profil.brojSlotova, #K.SLOTOVI), slot)
	if not n then
		return nil -- T5 javlja igraču "No free spot in your grove."
	end
	local sada = os.time()
	local j: JelaUGaju = { uid = HttpService:GenerateGUID(false), vrsta = vrstaId, bound = false, posadjena = sada }
	Profili.izmeni(igrac, function(p)
		p.gaj[tostring(n)] = j
		local u = p.kolekcija[vrstaId]
		if u then
			u.broj += 1
		else
			p.kolekcija[vrstaId] = { prvi = sada, broj = 1, bound = 0 }
		end
	end)
	osveziSve(igrac)
	if K.ZARADA_UKLJUCENA then
		poruka(igrac, "+" .. Ekonomija.formatPara(Ekonomija.zaradaJele(j)) .. "/s", "Nagrada")
	end
	if K.ODLUKE_UKLJUCENE and KonfigJela.budiCuvara(vrstaId) then
		pitajOdluku(igrac, j)
	end
	return j
end

function M.ukloni(igrac: Player, uid: string): JelaUGaju?
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil then
		return nil
	end
	local slot, j = nadjiSlot(profil, uid)
	if not slot or not j then
		return nil
	end
	local kopija = table.clone(j)
	Profili.izmeni(igrac, function(p)
		p.gaj[slot] = nil
	end)
	st.uklonjeni[uid] = tonumber(slot) :: number
	st.odluke[uid] = nil
	osveziSve(igrac)
	return kopija
end

function M.vrati(igrac: Player, jela: JelaUGaju): boolean
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil or type(jela) ~= "table" or not KonfigJela.vrsta(jela.vrsta) or type(jela.uid) ~= "string" then
		return false
	end
	if nadjiSlot(profil, jela.uid) then
		return false
	end
	local n = L.slobodanSlot(profil.gaj, math.min(profil.brojSlotova, #K.SLOTOVI), st.uklonjeni[jela.uid])
	if not n then
		return false
	end
	Profili.izmeni(igrac, function(p)
		p.gaj[tostring(n)] = {
			uid = jela.uid,
			vrsta = jela.vrsta,
			bound = jela.bound == true,
			posadjena = if type(jela.posadjena) == "number" then jela.posadjena else os.time(),
			mutacija = jela.mutacija,
		}
	end)
	st.uklonjeni[jela.uid] = nil
	osveziSve(igrac)
	return true
end

function M.postaviBound(igrac: Player, uid: string): boolean
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil then
		return false
	end
	local slot, j = nadjiSlot(profil, uid)
	if not slot or not j or j.bound then
		return false
	end
	Profili.izmeni(igrac, function(p)
		local jj = p.gaj[slot :: string]
		jj.bound = true
		local u = p.kolekcija[jj.vrsta]
		if u then
			u.bound += 1
		end
	end)
	st.keep[uid] = nil
	st.odluke[uid] = nil
	osveziSve(igrac)
	local v = KonfigJela.vrsta(j.vrsta)
	poruka(igrac, "Your " .. (if v then v.ime else "fir") .. " is now Bound. It earns 50% more forever.", "Nagrada")
	return true
end

-- Nadogradnja mesta za spajanje (3 na početku, do #KonfigPlaca.SLOTOVI = 10). Zove je sistem nadogradnje nove igre.
function M.postaviBrojSlotova(igrac: Player, n: number): boolean
	local profil = Profili.dohvati(igrac)
	if not igraci[igrac] or not profil or type(n) ~= "number" or n ~= n then
		return false
	end
	local novi = L.brojSlotova(profil.kupljeno, n)
	if novi == profil.brojSlotova then
		return false
	end
	if novi < profil.brojSlotova then
		for k in profil.gaj do
			if (tonumber(k) or 0) > novi then
				return false -- ne smanjuj ispod zauzetog mesta
			end
		end
	end
	Profili.izmeni(igrac, function(p)
		p.brojSlotova = novi
	end)
	osveziSve(igrac)
	return true
end

function M.jeKeep(igrac: Player, uid: string): boolean
	local st = igraci[igrac]
	return st ~= nil and st.keep[uid] == true
end

function M.najredjaNezasticena(igrac: Player): JelaUGaju?
	local profil = Profili.dohvati(igrac)
	if not profil or not igraci[igrac] then
		return nil
	end
	local j = L.najredjaNezasticena(profil.gaj)
	return j
end

function M.zaradaPoSekundi(igrac: Player): number
	local st = igraci[igrac]
	local profil = Profili.dohvati(igrac)
	if not st or not profil or not K.ZARADA_UKLJUCENA then
		return 0
	end
	return L.zaradaPoSekundi(profil.gaj, st.keep, profil.kupljeno)
end

function M.modelJele(igrac: Player, uid: string): Model?
	local st = igraci[igrac]
	if not st then
		return nil
	end
	for _, d in st.plac.gaj:GetChildren() do
		if d:IsA("Model") and d:GetAttribute("TD_Uid") == uid then
			return d
		end
	end
	return nil
end

function M.efekti(igrac: Player): Efekat
	local profil = Profili.dohvati(igrac)
	return if profil then L.efekti(profil.kupljeno) else {}
end

-- Opremljena oprema po mestu (T5): { Noge = efekat QuietBoots, ... }
function M.oprema(igrac: Player): { [string]: Efekat }
	local profil = Profili.dohvati(igrac)
	local izlaz: { [string]: Efekat } = {}
	if profil then
		for mesto, id in profil.opremljeno do
			local d = K.dugme(id)
			if d and profil.oprema[id] then
				izlaz[mesto] = d.efekat
			end
		end
	end
	return izlaz
end

------------------------------------------------------------------ ciklus (T4) i noć (T11), ako postoje

local function modulTeme(tema: string): any
	local f = SSS:WaitForChild("TillDawn"):WaitForChild(tema, 10)
	local m = f and f:WaitForChild(tema, 10)
	if m and m:IsA("ModuleScript") then
		local ok, rez = pcall(require, m)
		if ok then
			return rez
		end
		warn("[TillDawn] Plac: ne mogu da učitam " .. tema .. ": " .. tostring(rez))
	end
	return nil
end

local function poveziCiklus()
	local Ciklus = modulTeme("Ciklus")
	if not Ciklus then
		return
	end
	-- dan: Keep se završava (Bound je dodeljen u Zori)
	if Ciklus.Dan then
		Ciklus.Dan:Connect(function()
			for igrac, st in igraci do
				if next(st.keep) then
					table.clear(st.keep)
					osveziSve(igrac)
				end
			end
		end)
	end
	-- bez T11 (Noc): sve Keep jele prežive do zore i postaju Bound (da se krug može probati)
	if Ciklus.Zora then
		Ciklus.Zora:Connect(function()
			local f = SSS.TillDawn:FindFirstChild("Noc")
			if f and f:FindFirstChild("Noc") then
				return
			end
			for igrac, st in igraci do
				for uid in table.clone(st.keep) do
					M.postaviBound(igrac, uid)
				end
			end
		end)
	end
end

------------------------------------------------------------------ pokretanje

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	napraviPlaceve()
	if K.PEDDLER_UKLJUCEN then
		napraviPeddlera()
	end

	RemotesServer.slusaj("Plac_Kupi", function(igrac: Player, dugmeId: any)
		local id = Provera.string(dugmeId, 32)
		local st = igraci[igrac]
		if not id or not st then
			return
		end
		local dugme = st.plac.dugmad:FindFirstChild("Dugme_" .. id)
		if not dugme then
			return
		end
		local pos = if dugme:IsA("PVInstance") then dugme:GetPivot().Position else nil
		if not pos or not Provera.blizu(igrac, pos, K.DUGME_DOMET) then
			return
		end
		kupi(igrac, id)
	end, { poSekundi = 3, rafal = 5 })

	RemotesServer.slusaj("Plac_Odluka", function(igrac: Player, uid: any, izbor: any)
		local u = Provera.string(uid, 64)
		local i = Provera.izbor(izbor, { "Keep", "Sell" })
		if u and i then
			odluci(igrac, u, i)
		end
	end, { poSekundi = 4, rafal = 6 })

	RemotesServer.slusaj("Plac_Prodaj", function(igrac: Player, uid: any)
		local u = Provera.string(uid, 64)
		local p = peddlerDeo
		if not u or not p or not Provera.blizu(igrac, p.Position, K.PEDDLER_DOMET) then
			return
		end
		prodaj(igrac, u)
	end, { poSekundi = 3, rafal = 5 })

	RemotesServer.slusaj("Oprema_Opremi", function(igrac: Player, opremaId: any)
		local id = Provera.string(opremaId, 32)
		local d = K.dugme(id)
		local profil = Profili.dohvati(igrac)
		if not id or not d or not d.oprema or not profil or not profil.oprema[id] then
			return
		end
		local mesto = d.oprema :: string
		Profili.izmeni(igrac, function(p)
			p.opremljeno[mesto] = id
		end)
		osveziOpremu(igrac, Profili.dohvati(igrac) :: Profil)
	end, { poSekundi = 3, rafal = 5 })

	Profili.Ucitan:Connect(dodeli)
	for _, igrac in Players:GetPlayers() do
		local profil = Profili.dohvati(igrac)
		if profil then
			task.spawn(dodeli, igrac, profil)
		end
	end

	Profili.PareSePromenile:Connect(function(igrac: Player)
		local st = igraci[igrac]
		if st then
			osveziBojeDugmadi(st.plac, Profili.dohvati(igrac))
		end
	end)

	local function likDosao(igrac: Player, lik: Model)
		lik:WaitForChild("HumanoidRootPart", 10)
		task.wait()
		-- igrač u rundi (Runda, nit R) se ne vraća na plac kad dobije novi lik: Runda ga postavlja u biom
		local uloga = igrac:GetAttribute("TD_Uloga")
		if uloga == "Tragac" or uloga == "Cuvar" then
			return
		end
		if lik.Parent and igrac.Character == lik then
			M.naPlac(igrac)
		end
	end
	local function igracUsao(igrac: Player)
		igrac.CharacterAdded:Connect(function(lik)
			likDosao(igrac, lik)
		end)
	end
	Players.PlayerAdded:Connect(igracUsao)
	for _, igrac in Players:GetPlayers() do
		igracUsao(igrac)
	end
	Players.PlayerRemoving:Connect(oslobodi)

	-- isplata gaja
	task.spawn(function()
		while true do
			task.wait(K.ISPLATA_SEKUNDI)
			for igrac in igraci do
				local z = M.zaradaPoSekundi(igrac)
				if igrac:GetAttribute("TD_Zarada") ~= z then
					igrac:SetAttribute("TD_Zarada", z)
				end
				if z > 0 then
					Profili.dodajPare(igrac, z * K.ISPLATA_SEKUNDI, "Gaj")
				end
			end
		end
	end)

	task.spawn(poveziCiklus)
end

return M
