--!strict
--[[
	POGLED ČUVARA  (LocalScript u StarterPlayerScripts.TillDawn.Cuvar, nit L)

	Kad je moj lik The Listener (atribut lika TD_Listener = true, postavlja server Cuvar):
	  - CuvarSvet: pravi 3D svet, ali crn, sa bledim obrisima po pravom obliku drveća, kamenja i zgrada,
	  - CuvarTlo: tanka mreža linija po snegu, da se podloga uvek lagano vidi,
	  - CuvarSkriva: ljudi, fenjeri, otisci i jele se ne vide; tragač koji puzi (TD_Stanje == "Pao") se vidi stalno,
	  - CuvarKamera: prvo lice iz glave modela (visina, dug vrat, nagib pri okretu, težak korak);
	    CuvarKameraPanel = klizači kamere na taster V (samo Studio i vlasnik),
	  - CuvarBoja: u trećem licu je samo njegov model (skin) u boji, sve ostalo ostaje sivo,
	  - preko toga 2D linije: talasi zvuka (remote BukaTalas, šalje tema Buka) koji brzo nestanu,
	  - znaci (remote Cuvar_Znak): pucanje jele i trag posle tišine, krug koji se vidi i izdaleka i uz ivicu ekrana,
	  - CuvarMapa + CuvarJuris: mini mapa (uvek na ekranu, crven okvir kad nešto oseti), velika mapa bioma (M ili klik) i juriš na izabrano mesto iz prvog lica (server Jurnjava),
	  - "Listening" dok stoji i čuje dalje (atribut TD_Slusa, server PomocCuvara),
	  - dugme Grab (E, klik, R2, dugme na telefonu) -> remote Cuvar_Zgrabi. Server odlučuje o svemu.

	Linije su 2D Frame-ovi (pul do MAX_LINIJA), projekcija se računa ručno iz prostora kamere
	(jeftino za telefon). Brojke: ReplicatedStorage.TillDawn.Cuvar.KonfigCuvara.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local UIS = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local igrac = Players.LocalPlayer
local TD = RS:WaitForChild("TillDawn")
local Deljeno = TD:WaitForChild("Cuvar")
local K = require(Deljeno:WaitForChild("KonfigCuvara"))
local L = require(Deljeno:WaitForChild("CuvarLogika"))
local KonfigBuke = require(TD:WaitForChild("Buka"):WaitForChild("KonfigBuke"))
local KonfigSuma = require(TD:WaitForChild("JeleSuma"):WaitForChild("KonfigSuma"))
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Svet = require(script.Parent:WaitForChild("CuvarSvet"))
local Skriva = require(script.Parent:WaitForChild("CuvarSkriva"))
local Tlo = require(script.Parent:WaitForChild("CuvarTlo"))
local Kamera = require(script.Parent:WaitForChild("CuvarKamera"))
local Panel = require(script.Parent:WaitForChild("CuvarKameraPanel"))
local Boja = require(script.Parent:WaitForChild("CuvarBoja"))
local Mapa = require(script.Parent:WaitForChild("CuvarMapa"))
local Juris = require(script.Parent:WaitForChild("CuvarJuris"))

local MAX_LINIJA = 320
local BLIZU = 0.1 -- ravan blizu kamere

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
local BOJA_TALAS = boja(K.TALAS_BOJA)

------------------------------------------------------------------ GUI
local gui = Instance.new("ScreenGui")
gui.Name = "TillDawn_CuvarPogled"
gui.DisplayOrder = 1 -- ispod HUD-a (10), dugmadi (6) i hvatanja (100)
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Enabled = false

local platno = Instance.new("Frame")
platno.Name = "Linije"
platno.BackgroundTransparency = 1
platno.Size = UDim2.fromScale(1, 1)
platno.Parent = gui

local linije: { Frame } = {}
for i = 1, MAX_LINIJA do
	local f = Instance.new("Frame")
	f.Name = "L"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = BOJA_TALAS
	f.Visible = false
	f.Parent = platno
	linije[i] = f
end

-- poruke: čist tekst bez podloge, bledi preko GroupTransparency
local function tabla(ime: string, sirina_: number, visina_: number, velicina: number): (CanvasGroup, TextLabel)
	local g = Stil.napravi("CanvasGroup", {
		Name = ime,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -56), -- ispod velikog natpisa uloge, iznad izdržljivosti
		Size = UDim2.fromOffset(sirina_, visina_),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 5,
	}, gui) :: CanvasGroup
	Stil.dodajSkalu(g, Vector2.new(sirina_, visina_))
	local t = Stil.cist("", { 22, 6, sirina_ - 44, visina_ - 13 }, velicina, g, {
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(214, 222, 236),
		ZIndex = 2,
	})
	return g, t
end
local poruka, porukaTekst = tabla("Poruka", 560, 86, 20)
local slusaNatpis, slusaTekst = tabla("Slusa", 170, 38, 20)
slusaTekst.Text = "Listening..."
local porukaDo = 0

local rundaGui: Instance? = nil
local function velikiNatpis(): boolean -- veliki natpis iz RundaHud je na ekranu
	rundaGui = rundaGui or (igrac:WaitForChild("PlayerGui") :: Instance):FindFirstChild("TillDawn_Runda")
	local s = rundaGui and rundaGui:FindFirstChild("Sredina") :: GuiObject?
	return s ~= nil and s.Visible or igrac:GetAttribute("TD_EkranRunde") == true
end

local function pokaziPoruku(tekst: string, sekundi: number)
	porukaTekst.Text = tekst
	porukaDo = os.clock() + sekundi
end

Boja.napravi(gui)
gui.Parent = igrac:WaitForChild("PlayerGui")

------------------------------------------------------------------ crtanje linija
local brojLinija = 0
local kam: Camera = workspace.CurrentCamera
local kamCF = CFrame.identity
local sirina, visina, fokus = 1, 1, 1

local function pocniKadar()
	kam = workspace.CurrentCamera
	local vp = kam.ViewportSize
	sirina, visina = vp.X, vp.Y
	fokus = (visina / 2) / math.tan(math.rad(kam.FieldOfView) / 2)
	kamCF = kam.CFrame
end

-- tačka u prostoru kamere -> piksel
local function naEkran(p: Vector3): (number, number)
	local z = -p.Z
	return sirina / 2 + p.X / z * fokus, visina / 2 - p.Y / z * fokus
end

-- a, b su već u prostoru kamere
local function linijaK(a: Vector3, b: Vector3, c: Color3, providnost: number, debljina: number)
	if brojLinija >= MAX_LINIJA then
		return
	end
	local ta, tb = L.preseciKodKamere(a.Z, b.Z, BLIZU)
	if ta == nil or tb == nil then
		return
	end
	local a2 = if ta > 0 then a:Lerp(b, ta) else a
	local b2 = if tb < 1 then a:Lerp(b, tb) else b
	local x1, y1 = naEkran(a2)
	local x2, y2 = naEkran(b2)
	-- cela linija van ekrana sa iste strane
	if (x1 < 0 and x2 < 0) or (x1 > sirina and x2 > sirina) or (y1 < 0 and y2 < 0) or (y1 > visina and y2 > visina) then
		return
	end
	local dx, dy = x2 - x1, y2 - y1
	local duz = math.sqrt(dx * dx + dy * dy)
	if duz < 0.5 or duz > 20000 then
		return
	end
	brojLinija += 1
	local f = linije[brojLinija]
	f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	f.Size = UDim2.fromOffset(duz, debljina)
	f.Rotation = math.deg(math.atan2(dy, dx))
	f.BackgroundColor3 = c
	f.BackgroundTransparency = providnost
	f.Visible = true
end

local function linijaS(a: Vector3, b: Vector3, c: Color3, providnost: number, debljina: number)
	linijaK(kamCF:PointToObjectSpace(a), kamCF:PointToObjectSpace(b), c, providnost, debljina)
end

local function krug(centar: Vector3, r: number, segmenata: number, c: Color3, providnost: number, debljina: number)
	local preth = kamCF:PointToObjectSpace(centar + Vector3.new(r, 0, 0))
	for i = 1, segmenata do
		local u = i / segmenata * math.pi * 2
		local t = kamCF:PointToObjectSpace(centar + Vector3.new(math.cos(u) * r, 0, math.sin(u) * r))
		linijaK(preth, t, c, providnost, debljina)
		preth = t
	end
end

local function zavrsiKadar()
	for i = brojLinija + 1, MAX_LINIJA do
		local f = linije[i]
		if not f.Visible then
			break -- ostale su već sakrivene (pul se puni redom)
		end
		f.Visible = false
	end
end

------------------------------------------------------------------ kamera i sopstveni model
local plafon = RaycastParams.new()
plafon.FilterType = Enum.RaycastFilterType.Exclude
plafon.RespectCanCollide = true

-- Treće lice: čuvar je visok, kamera ide KAMERA_VISE gore, osim ako je tu plafon ili grana.
local function podigniKameru(lik: Model)
	local k = workspace.CurrentCamera
	plafon.FilterDescendantsInstances = { lik }
	local gore = K.KAMERA_VISE
	local pogodak = workspace:Raycast(k.CFrame.Position, Vector3.new(0, gore + 0.5, 0), plafon)
	if pogodak then
		gore = math.max(0, pogodak.Distance - 0.5)
	end
	k.CFrame += Vector3.new(0, gore, 0)
end

-- Prvo lice: vidi svoje telo i plašt, a glava i dodaci se kriju (TeloPrvoLice ih svaki kadar vraća na 0).
local PRVO_LICE_PRAG = 3
local mojiDelovi: { BasePart } = {}
local mojModel: Instance? = nil
local modelSakriven = false

-- vraća da li je kamera u prvom licu
local function sakrijSebe(lik: Model): boolean
	local m = lik:FindFirstChild(K.MODEL)
	if m ~= mojModel then
		mojModel = m
		table.clear(mojiDelovi)
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(mojiDelovi, d)
				end
			end
			-- pri promeni skina model stigne prazan, a delovi tek 0,02-0,05 s kasnije (izmereno 23.12.)
			m.DescendantAdded:Connect(function(d)
				if m == mojModel and d:IsA("BasePart") then
					table.insert(mojiDelovi, d)
				end
			end)
		end
	end
	local glava = lik:FindFirstChild("Head") :: BasePart?
	local prvo = glava ~= nil and (workspace.CurrentCamera.CFrame.Position - glava.Position).Magnitude < PRVO_LICE_PRAG
	if prvo or modelSakriven then
		for _, d in mojiDelovi do
			d.LocalTransparencyModifier = if prvo and not K.PRVO_LICE_VIDI[d.Name] then 1 else 0
		end
	end
	modelSakriven = prvo
	return prvo
end

------------------------------------------------------------------ talasi
type Talas = { poz: Vector3, jacina: number, od: number }
local talasi: { Talas } = {}

local aktivan = false

local function dodajTalas(poz: any, jacina: any)
	if not aktivan or typeof(poz) ~= "Vector3" or type(jacina) ~= "number" then
		return
	end
	if #talasi >= K.TALAS_NAJVISE then
		table.remove(talasi, 1)
	end
	table.insert(talasi, { poz = poz, jacina = jacina, od = os.clock() })
	Mapa.znak("Zvuk", poz)
	Kamera.zvuk(poz, jacina)
end

task.spawn(function()
	-- BukaTalas pravi tema Buka; čekaj ga bez upozorenja o beskonačnom čekanju
	local folder = TD:WaitForChild(Remotes.IME_FOLDERA)
	local r = folder:FindFirstChild("BukaTalas")
	while not r do
		folder.ChildAdded:Wait()
		r = folder:FindFirstChild("BukaTalas")
	end
	if r:IsA("UnreliableRemoteEvent") or r:IsA("RemoteEvent") then
		(r :: any).OnClientEvent:Connect(dodajTalas)
	end
end)

------------------------------------------------------------------ znaci: pucanje jele, trag posle tišine
type Znak = { vrsta: string, poz: Vector3, od: number }
local znaci: { Znak } = {}

local function pustiPucanje(poz: Vector3)
	local r = KonfigBuke.GRANJE_ZVUK_REGIJE.Trk
	local regija = r[math.random(#r)]
	local mesto = Instance.new("Attachment")
	mesto.WorldPosition = poz
	mesto.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = KonfigBuke.GRANJE_ZVUK_ID
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(regija[1], regija[2])
	s.PlaybackSpeed = 0.6
	s.Volume = KonfigSuma.PUCANJE_GLASNOCA
	s.RollOffMode = Enum.RollOffMode.Linear
	s.RollOffMinDistance = 20
	s.RollOffMaxDistance = KonfigSuma.PUCANJE_DOMET * 1.3 -- na samoj granici se još malo čuje
	s.Parent = mesto
	s:Play()
	Debris:AddItem(mesto, 4)
end

task.spawn(function()
	Remotes.dogadjaj("Cuvar_Znak").OnClientEvent:Connect(function(vrsta: any, poz: any)
		if not aktivan or typeof(poz) ~= "Vector3" or not K.ZNAK_TRAJANJE[vrsta] then
			return
		end
		table.insert(znaci, { vrsta = vrsta, poz = poz, od = os.clock() })
		Mapa.znak(vrsta, poz)
		Kamera.zvuk(poz, 1)
		if vrsta == "Pucanje" then
			pustiPucanje(poz)
		else
			pokaziPoruku("You sense someone out there.", 3)
		end
	end)
end)

task.spawn(function()
	Remotes.dogadjaj("Cuvar_JuriPut").OnClientEvent:Connect(function(put: any, od: any, trajanje: any)
		if aktivan then
			Juris.primi(put, od, trajanje)
		end
	end)
end)

local function linijaE(x1: number, y1: number, x2: number, y2: number, providnost: number, debljina: number)
	if brojLinija >= MAX_LINIJA then
		return
	end
	brojLinija += 1
	local dx, dy = x2 - x1, y2 - y1
	local f = linije[brojLinija]
	f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	f.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, debljina)
	f.Rotation = math.deg(math.atan2(dy, dx))
	f.BackgroundColor3 = BOJA_TALAS
	f.BackgroundTransparency = providnost
	f.Visible = true
end

-- Krugovi na ekranu koji se šire iz mesta; van vidnog polja stoje uz ivicu sa te strane.
local function crtajZnak(z: Znak, starost: number)
	local trajanje = K.ZNAK_TRAJANJE[z.vrsta]
	local p = kamCF:PointToObjectSpace(z.poz)
	local iza = p.Z > -1
	local dub = math.max(math.abs(p.Z), 1)
	local x, y = L.uzIvicu(sirina / 2 + p.X / dub * fokus, visina / 2 - p.Y / dub * fokus, iza, sirina, visina, K.ZNAK_IVICA)
	local pun = K.ZNAK_PIKSELA
	if not iza then
		pun = math.clamp(K.ZNAK_POLUPRECNIK[z.vrsta] / dub * fokus, pun, visina * 0.3)
	end
	local bledi = math.clamp(starost / trajanje, 0, 1) ^ 2
	for i = 0, 1 do
		local faza = (starost * 0.9 + i * 0.5) % 1
		local r = pun * (0.3 + 0.7 * faza)
		local prov = 1 - (1 - faza) * (1 - bledi)
		for j = 1, 16 do
			local a, b = (j - 1) / 8 * math.pi, j / 8 * math.pi
			linijaE(x + math.cos(a) * r, y + math.sin(a) * r, x + math.cos(b) * r, y + math.sin(b) * r, prov, 3)
		end
	end
end

------------------------------------------------------------------ zgrabi
local zgrabiRemote: RemoteEvent? = nil
task.spawn(function()
	zgrabiRemote = Remotes.dogadjaj("Cuvar_Zgrabi")
end)
local zamahOd = -10
local zamahDomet = 1 -- Long Reach (atribut TD_CuvarDomet) u trenutku pritiska

local function stojiJos(): number
	local d = igrac:GetAttribute("TD_CuvarStojiDo")
	if type(d) ~= "number" then
		return 0
	end
	return math.max(0, d - workspace:GetServerTimeNow())
end

local function zgrabi(_ime: string, stanje: Enum.UserInputState, _ulaz: InputObject?): Enum.ContextActionResult
	if stanje ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if not aktivan then
		return Enum.ContextActionResult.Pass
	end
	if Panel.otvoren() or Mapa.otvorena() then
		return Enum.ContextActionResult.Pass
	end
	if stojiJos() > 0 then
		return Enum.ContextActionResult.Sink
	end
	zamahOd = os.clock()
	local dm = igrac:GetAttribute("TD_CuvarDomet")
	zamahDomet = if type(dm) == "number" then dm else 1
	if zgrabiRemote then
		zgrabiRemote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end

local AKCIJA = "TD_CuvarZgrabi"
UIDogadjaji.Zgrabi:Connect(function() -- dugme na telefonu
	zgrabi(AKCIJA, Enum.UserInputState.Begin, nil)
end)

------------------------------------------------------------------ uključi / isključi
local stojiPrikazan = false
local poslednjeOsvezenje = 0
local poslednjiPogled = Vector3.zAxis
local poslednjiObrisi = 0
local OKRET_COS = math.cos(math.rad(K.OBRIS_OKRET))

local function ukljuci()
	if aktivan then
		return
	end
	aktivan = true
	table.clear(talasi)
	table.clear(znaci)
	poslednjeOsvezenje = 0
	gui.Enabled = true
	Panel.pokazi(true)
	Svet.ukljuci()
	Skriva.ukljuci()
	Mapa.ukljuci()
	CAS:BindAction(AKCIJA, zgrabi, false, Enum.KeyCode.E, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	igrac:SetAttribute("TD_CuvarLovi", true)
	pokaziPoruku("You are " .. K.IME .. ". You see the forest, but not the people. Follow the sounds.\nStand still to hear farther. " .. (if UIS.TouchEnabled and not UIS.KeyboardEnabled then "Tap Grab to catch them, tap the map to rush far away." else "Grab: E / Click.  Map: M"), 7)
end

local function iskljuci()
	if not aktivan then
		return
	end
	aktivan = false
	igrac:SetAttribute("TD_CuvarLovi", nil)
	gui.Enabled = false
	CAS:UnbindAction(AKCIJA)
	Svet.iskljuci()
	Skriva.iskljuci()
	Tlo.iskljuci()
	Kamera.ugasi()
	Mapa.iskljuci()
	Juris.ugasi()
	Panel.pokazi(false)
	Boja.ugasi()
	mojModel = nil
	table.clear(mojiDelovi)
	modelSakriven = false
	table.clear(talasi)
	table.clear(znaci)
end

------------------------------------------------------------------ kadar
local function kadar(dt: number)
	if not aktivan then
		return
	end
	local lik = igrac.Character
	local kor = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not lik or not kor then
		return
	end
	local sada = os.clock()
	dt = math.min(dt, 0.1)
	Mapa.kadar(dt)
	brojLinija = 0
	local juri = Juris.kadar(dt, linijaE)
	local prvo = juri or sakrijSebe(lik)
	if juri then
		Kamera.ugasi()
	else
		if not prvo then
			podigniKameru(lik)
		end
		Kamera.kadar(lik, mojModel, prvo, dt)
	end
	pocniKadar()
	Boja.kadar(mojModel, lik, not prvo, dt)

	local kp = if juri then kamCF.Position - Vector3.new(0, K.JURI.IZNAD - 3, 0) else kor.Position
	local pogled = kamCF.LookVector
	local okrenuo = pogled:Dot(poslednjiPogled) < OKRET_COS and sada - poslednjiObrisi > 0.05
	local vreme = sada - poslednjeOsvezenje >= K.OBRIS_OSVEZI_SEKUNDI
	if vreme or okrenuo then
		debug.profilebegin("CuvarPogled")
		if vreme then
			poslednjeOsvezenje = sada
			Skriva.osvezi()
			Tlo.osvezi(kp)
		end
		poslednjiPogled = pogled
		poslednjiObrisi = sada
		Svet.osvezi(kp)
		debug.profileend()
	end

	local hum = lik:FindFirstChildOfClass("Humanoid")
	local nogeY = kp.Y - kor.Size.Y / 2 - (if hum then hum.HipHeight else 2)

	-- 1) zamah (domet zgrabi), kratko posle pritiska
	local zs = sada - zamahOd
	if zs < 0.35 then
		local look = kor.CFrame.LookVector
		local napred = Vector3.new(look.X, 0, look.Z)
		if napred.Magnitude > 1e-3 then
			napred = napred.Unit
			local desno = Vector3.new(-napred.Z, 0, napred.X)
			local centar = Vector3.new(kp.X, nogeY + 3, kp.Z)
			local ugao = math.rad(K.ZGRABI_UGAO)
			local preth: Vector3? = nil
			local domet = K.ZGRABI_DOMET * zamahDomet
			for i = 0, 8 do
				local u = -ugao + 2 * ugao * i / 8
				local t = centar + (napred * math.cos(u) + desno * math.sin(u)) * domet
				if preth then
					linijaS(preth, t, BOJA_TALAS, 0.3 + zs * 2, 2)
				end
				preth = t
			end
		end
	end

	-- znaci prvi, da im talasi ne potroše linije
	for j = #znaci, 1, -1 do
		local z = znaci[j]
		local starost = sada - z.od
		if starost >= K.ZNAK_TRAJANJE[z.vrsta] then
			table.remove(znaci, j)
		else
			crtajZnak(z, starost)
		end
	end

	-- 2) talasi zvuka
	local i = 1
	while i <= #talasi do
		local t = talasi[i]
		local r, prov = L.talasPoluprecnik(t.jacina, sada - t.od, K)
		if r == nil or prov == nil then
			table.remove(talasi, i)
		else
			r = math.max(r, K.TALAS_PIKSELA * (t.poz - kamCF.Position).Magnitude / fokus) -- dalek zvuk (slušanje) se još vidi
			krug(t.poz, r, K.TALAS_SEGMENATA, BOJA_TALAS, prov, 2)
			if r > 3 then
				krug(t.poz, r * 0.55, 12, BOJA_TALAS, math.min(1, prov + 0.25), 1)
			end
			i += 1
		end
	end

	zavrsiKadar()

	-- poruka + dugme dok stoji
	local veliki = velikiNatpis()
	if veliki then
		porukaDo += dt -- čeka da se skloni "You are The Listener" (na telefonu bi se preklopili)
	end
	local ost = porukaDo - sada
	-- Visible obavezno: CanvasGroup sa GroupTransparency 1 ume da ostane nacrtan (proba 25.12.)
	poruka.Visible = ost > 0 and not veliki
	poruka.GroupTransparency = math.clamp(1 - ost, 0, 1)
	slusaNatpis.Visible = ost <= 0 and not veliki and igrac:GetAttribute("TD_Slusa") == true
	slusaNatpis.GroupTransparency = 0.15
	local stoji = stojiJos() > 0
	if stoji ~= stojiPrikazan then
		stojiPrikazan = stoji
		igrac:SetAttribute("TD_CuvarStoji", stoji) -- dugme na telefonu (UI/Dugmad)
	end
end

-- pre KameraLjuljanje (Camera - 1)
RunService:BindToRenderStep("TD_CuvarKameraPre", Enum.RenderPriority.Camera.Value - 2, function()
	Kamera.pre()
	Juris.pre()
end)
RunService:BindToRenderStep("TD_CuvarPogled", Enum.RenderPriority.Camera.Value + 2, kadar)

------------------------------------------------------------------ praćenje lika
local vezaLika: RBXScriptConnection? = nil
local function noviLik(lik: Model?)
	if vezaLika then
		vezaLika:Disconnect()
		vezaLika = nil
	end
	if not lik then
		iskljuci()
		return
	end
	local function proveri()
		-- dok otvara jele (TD_Otvara), pogled čeka: oba menjaju isto svetlo i kameru
		if lik:GetAttribute("TD_Listener") == true and igrac:GetAttribute("TD_Otvara") ~= true then
			ukljuci()
		else
			iskljuci()
		end
	end
	vezaLika = lik:GetAttributeChangedSignal("TD_Listener"):Connect(proveri)
	proveri()
end

igrac.CharacterAdded:Connect(noviLik)
igrac:GetAttributeChangedSignal("TD_Otvara"):Connect(function()
	noviLik(igrac.Character)
end)
igrac.CharacterRemoving:Connect(function()
	noviLik(nil)
end)
noviLik(igrac.Character)
