--!strict
--[[
	VIZ EFEKTI  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Powerupi)

	Sve što se od powerupa vidi i čuje. Server kaže šta (remote Powerup_Efekat / Powerup_Pozicije), ovde se samo crta.
	Zamke i vrane su nevidljivi znaci u workspace.TillDawn_Powerupi; model im se crta ovde.
	Bez poruka: niko ne sazna ko je šta upotrebio, vidi se samo efekat.

	  Viz.primi(efekat, podaci)       Viz.pozicije(vrsta, mesta)
	  Viz.buka() -> number?           najviše koliko merač buke sme da pokaže (nil = bez ograničenja)
	  Viz.ugasi()                     kraj runde
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigEfekata"))
local KB = require(TD:WaitForChild("Buka"):WaitForChild("KonfigBuke"))
local KC = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local FX = TD:WaitForChild("OtvaranjeFX")
local KonfigFX = require(FX:WaitForChild("KonfigFX"))
local MJ = require(FX:WaitForChild("ModelJele"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local Sat: any = require(RS:WaitForChild("Kretanje"):WaitForChild("SatKoraka") :: ModuleScript)

local ja = Players.LocalPlayer
local pg = ja:WaitForChild("PlayerGui")

local V = {}

local BELA = Color3.new(1, 1, 1)
local CRVENA = Color3.fromRGB(255, 40, 40)
local TISINA = Color3.fromRGB(150, 190, 255)
local MIRIS = Color3.fromRGB(255, 190, 110)

local folder = Instance.new("Folder")
folder.Name = "TillDawn_PowerupVid"
folder.Parent = workspace

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function samCuvar(): boolean
	local lik = ja.Character
	return lik ~= nil and lik:GetAttribute("TD_Listener") == true
end

local function deo(vel: Vector3, cf: CFrame, boja: Color3, roditelj: Instance): Part
	local p = Instance.new("Part")
	p.Size = vel
	p.CFrame = cf
	p.Color = boja
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = roditelj
	return p
end

local function visinaTla(x: number, z: number, y: number): number
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	if teren then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { teren }
		local r = workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -90, 0), params)
		if r then
			return r.Position.Y
		end
	end
	return y
end

------------------------------------------------------------------ zvuk
local function zvuk(id: string, regija: { number }, poz: Vector3, glasnoca: number, domet: number, brzina: number?)
	if id == "" then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = poz
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(regija[1], regija[2])
	s.Volume = glasnoca
	s.PlaybackSpeed = brzina or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = domet
	s.Parent = a
	s:Play()
	task.delay((regija[2] - regija[1]) / (brzina or 1) + 1, function()
		a:Destroy()
	end)
end

-- Zvuk iz atlasa powerupa; dok nije uvezen, sličan zvuk iz otvaranja jela.
local function pusti(ime: string, rezerva: string?, poz: Vector3, glasnoca: number, domet: number)
	local regija = K.REGIJE[ime]
	if K.ZVUK_ID ~= "" and regija then
		zvuk(K.ZVUK_ID, regija, poz, glasnoca, domet, 0.94 + math.random() * 0.12)
	elseif rezerva then
		zvuk(KonfigFX.ZVUK_ID, KonfigFX.REGIJE[rezerva], poz, glasnoca, domet)
	end
end

-- Korak po snegu iz istog atlasa kao pravi koraci.
local function korakPoSnegu(poz: Vector3)
	local f = SoundService:FindFirstChild("ZvukoviKoraka")
	local a = f and f:FindFirstChild("Atlas")
	local regije = a and a:GetAttribute("Sneg")
	if not a or not a:IsA("Sound") or type(regije) ~= "string" then
		return
	end
	local sve: { { number } } = {}
	for od, do_ in string.gmatch(regije, "([%d%.]+)%-([%d%.]+)") do
		table.insert(sve, { tonumber(od) or 0, tonumber(do_) or 0 })
	end
	if #sve > 0 then
		zvuk(a.SoundId, sve[math.random(1, #sve)], poz, 0.65, 90, 0.92 + math.random() * 0.14)
	end
end

------------------------------------------------------------------ prah, prsten
local function prah(poz: Vector3, slika: string, broj: number, velicina: number, boja: Color3)
	local a = Instance.new("Attachment")
	a.WorldPosition = poz
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = KonfigFX.TEKSTURE[slika] or ""
	e.Color = ColorSequence.new(boja)
	e.Size = NumberSequence.new(velicina, velicina * 2.2)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 1.4)
	e.Speed = NumberRange.new(3, 9)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Drag = 3
	e.Rate = 0
	e.Parent = a
	e:Emit(broj)
	task.delay(2, function()
		a:Destroy()
	end)
end

local SEGMENATA = 32
type Prsten = { delovi: { Part }, visine: { number } }
local function noviPrsten(boja: Color3): Prsten
	local p: Prsten = { delovi = {}, visine = table.create(SEGMENATA, 0) }
	for i = 1, SEGMENATA do
		p.delovi[i] = deo(Vector3.one, CFrame.new(0, -1000, 0), boja, folder)
	end
	return p
end
local function postaviPrsten(p: Prsten, centar: Vector3, r: number, debljina: number, providnost: number, osveziVisine: boolean)
	for i, d in p.delovi do
		local u = (i - 0.5) / SEGMENATA * 2 * math.pi
		local x, z = centar.X + math.cos(u) * r, centar.Z + math.sin(u) * r
		if osveziVisine or p.visine[i] == 0 then
			p.visine[i] = visinaTla(x, z, centar.Y)
		end
		d.Size = Vector3.new(2 * math.pi * r / SEGMENATA * 0.8, debljina, debljina)
		d.CFrame = CFrame.new(x, p.visine[i] + 0.2, z) * CFrame.Angles(0, -u + math.pi / 2, 0)
		d.Transparency = providnost
	end
end
local function unistiPrsten(p: Prsten)
	for _, d in p.delovi do
		d:Destroy()
	end
end

-- Talas po zemlji koji se širi i nestane.
local function talasPoZemlji(poz: Vector3, r: number, traje: number, boja: Color3)
	task.spawn(function()
		local p = noviPrsten(boja)
		local od = os.clock()
		local kad = 0
		while true do
			local k = (os.clock() - od) / traje
			if k >= 1 then
				break
			end
			kad += 1
			postaviPrsten(p, poz, math.max(1, r * (1 - (1 - k) ^ 2)), 0.35, 0.15 + 0.85 * k, kad % 4 == 1)
			RunService.RenderStepped:Wait()
		end
		unistiPrsten(p)
	end)
end

------------------------------------------------------------------ modeli zamki, vrana i šišarke
local function model(id: string): Model
	local m = Instance.new("Model")
	m.Name = id
	for _, sufiks in { "", "_Sjaj" } do
		local ime = "Nag_" .. id .. sufiks
		local d = MJ.deo(ime)
		if d then
			MJ.postavi(d, ime, CFrame.new())
			if sufiks ~= "" then
				d.Material = Enum.Material.Neon
			end
			d.Parent = m
		end
	end
	if #m:GetChildren() == 0 then
		-- model još nije uvezen
		local b = deo(Vector3.new(1.6, 0.8, 1), CFrame.new(), Color3.fromRGB(30, 28, 30), m)
		b.Material = Enum.Material.SmoothPlastic
	end
	m.WorldPivot = CFrame.new()
	return m
end

type Znak = { znak: BasePart, vid: Model, cf: CFrame, skok: number, obris: Highlight? }
local znaci: { [Instance]: Znak } = {}

local function dodajZnak(z: Instance)
	if znaci[z] or not z:IsA("BasePart") then
		return
	end
	local vrana = z.Name == "Vrana"
	local m = model(if vrana then "CrowWatch" else "Snare")
	m:ScaleTo(if vrana then 1.1 else 1.5)
	-- vrana sleti na zemlju, zamka je napola u snegu
	local cf = z.CFrame * CFrame.new(0, if vrana then 0.62 else 0.15, 0)
	m:PivotTo(cf)
	m.Parent = folder
	local obris: Highlight? = nil
	if samCuvar() then
		local h = Instance.new("Highlight")
		h.FillTransparency = 1
		h.OutlineColor = BELA
		h.OutlineTransparency = 0.3
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Adornee = m
		h.Parent = pg
		obris = h
	end
	znaci[z] = { znak = z, vid = m, cf = cf, skok = if vrana then os.clock() else 0, obris = obris }
end

local function ukloniZnak(z: Instance)
	local s = znaci[z]
	if s then
		znaci[z] = nil
		s.vid:Destroy()
		if s.obris then
			s.obris:Destroy()
		end
	end
end

local function pratiZnake(f: Instance)
	f.ChildAdded:Connect(dodajZnak)
	f.ChildRemoved:Connect(ukloniZnak)
	for _, z in f:GetChildren() do
		dodajZnak(z)
	end
end
task.spawn(function()
	local f = workspace:FindFirstChild("TillDawn_Powerupi")
	while not f do
		local d = workspace.ChildAdded:Wait()
		f = if d.Name == "TillDawn_Powerupi" then d else nil
	end
	pratiZnake(f)
end)

------------------------------------------------------------------ siluete (Open Eyes, Miner's Ear)
type Silueta = { model: Model, obris: Highlight, cilj: Vector3, poz: Vector3?, velicina: number }
local function novaSilueta(boja: Color3, listener: boolean): Silueta
	local m = Instance.new("Model")
	local function d(x: number, y: number, z: number, dx: number, dy: number, dz: number)
		deo(Vector3.new(dx, dy, dz), CFrame.new(x, y, z), boja, m)
	end
	if listener then
		d(0, 6.4, 0, 2.6, 4.8, 1.6)
		d(0, 10, 0, 1.7, 2.1, 1.7)
		d(-1, 11, 0, 0.3, 1.7, 0.8)
		d(1, 11, 0, 0.3, 1.7, 0.8)
		d(-1.8, 5.6, 0, 0.6, 6.2, 0.6)
		d(1.8, 5.6, 0, 0.6, 6.2, 0.6)
		d(-0.6, 2.2, 0, 0.8, 4.4, 0.8)
		d(0.6, 2.2, 0, 0.8, 4.4, 0.8)
	else
		d(0, 3, 0, 1.9, 2, 1)
		d(0, 4.6, 0, 1.2, 1.2, 1.2)
		d(-1.4, 3, 0, 0.8, 2, 0.8)
		d(1.4, 3, 0, 0.8, 2, 0.8)
		d(-0.5, 1, 0, 0.8, 2, 0.8)
		d(0.5, 1, 0, 0.8, 2, 0.8)
	end
	m.WorldPivot = CFrame.new()
	m.Parent = folder
	local h = Instance.new("Highlight")
	h.FillColor = boja
	h.FillTransparency = 0.35
	h.OutlineColor = boja
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Adornee = m
	h.Parent = pg
	return { model = m, obris = h, cilj = Vector3.zero, poz = nil, velicina = 1 }
end

local function unistiSiluetu(s: Silueta)
	s.model:Destroy()
	s.obris:Destroy()
end

local siluete: { [string]: { Silueta } } = { Cuvar = {}, Tragaci = {} }
local vidiDo: { [string]: number } = { Cuvar = 0, Tragaci = 0 }
local likCuvara: Instance? = nil
local obrisCuvara: Highlight? = nil

local function ugasiSiluete(vrsta: string)
	vidiDo[vrsta] = 0
	for _, s in siluete[vrsta] do
		unistiSiluetu(s)
	end
	table.clear(siluete[vrsta])
	if vrsta == "Cuvar" and obrisCuvara then
		obrisCuvara:Destroy()
		obrisCuvara = nil
	end
end

function V.pozicije(vrsta: any, mesta: any)
	if type(vrsta) ~= "string" or type(mesta) ~= "table" or not siluete[vrsta] or sada() > vidiDo[vrsta] then
		return
	end
	local l = siluete[vrsta]
	for i, poz in mesta do
		if not l[i] then
			l[i] = novaSilueta(if vrsta == "Cuvar" then CRVENA else BELA, vrsta == "Cuvar")
		end
		l[i].cilj = poz - Vector3.new(0, 3, 0)
	end
	for i = #l, #mesta + 1, -1 do
		unistiSiluetu(l[i])
		l[i] = nil
	end
end

local function crtajSiluete(dt: number)
	local kam = workspace.CurrentCamera
	if not kam then
		return
	end
	local oko = kam.CFrame.Position
	local t = sada()
	for vrsta, l in siluete do
		if t > vidiDo[vrsta] and (#l > 0 or (vrsta == "Cuvar" and obrisCuvara)) then
			ugasiSiluete(vrsta)
			continue
		end
		for _, s in l do
			local stara = s.poz or s.cilj
			local poz = if (stara - s.cilj).Magnitude > 40 then s.cilj else stara:Lerp(s.cilj, 1 - math.exp(-12 * dt))
			s.poz = poz
			-- daleko je lik samo par piksela: povećaj ga da se vidi
			local cilj = math.max(1, (poz - oko).Magnitude / 130)
			if math.abs(cilj - s.velicina) > 0.08 * s.velicina then
				s.velicina = cilj
				s.model:ScaleTo(cilj)
			end
			local ka = Vector3.new(oko.X - poz.X, 0, oko.Z - poz.Z)
			s.model:PivotTo(if ka.Magnitude > 0.1 then CFrame.lookAt(poz, poz + ka) else CFrame.new(poz))
		end
	end
	-- pravi model čuvara je blizu i učitan: obris ide na njega umesto na siluetu
	if t <= vidiDo.Cuvar then
		local lik = likCuvara
		local m = lik and lik:IsDescendantOf(workspace) and lik:GetAttribute("TD_PodZemljom") ~= true and lik:FindFirstChild(KC.MODEL)
		if m and not obrisCuvara then
			local h = Instance.new("Highlight")
			h.FillColor = CRVENA
			h.FillTransparency = 0.6
			h.OutlineColor = CRVENA
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Adornee = m
			h.Parent = pg
			obrisCuvara = h
		elseif not m and obrisCuvara then
			obrisCuvara:Destroy()
			obrisCuvara = nil
		end
		for _, s in siluete.Cuvar do
			local vidi = obrisCuvara == nil
			s.obris.Adornee = if vidi then s.model else nil
			s.model.Parent = if vidi then folder else nil
		end
	end
end

------------------------------------------------------------------ miris
type Trag = { p: Part, t: number }
local miris: { Trag } = {}
local mirisDo = 0
local mirisPamti = 10

local function ugasiMiris()
	mirisDo = 0
	for _, m in miris do
		m.p:Destroy()
	end
	table.clear(miris)
end

local function dodajMiris(p: any)
	if (p.kraj or 0) <= sada() then
		ugasiMiris()
		return
	end
	mirisDo, mirisPamti = p.kraj, p.pamti
	for i = 1, #p.delovi - 2, 3 do
		local a, b, t = p.delovi[i], p.delovi[i + 1], p.delovi[i + 2]
		local d = (b - a).Magnitude
		if d > 0.05 then
			table.insert(miris, { p = deo(Vector3.new(0.28, 0.28, d + 0.2), CFrame.lookAt((a + b) / 2, b), MIRIS, folder), t = t })
		end
	end
end

local function osveziMiris()
	local t = sada()
	if mirisDo > 0 and t > mirisDo then
		ugasiMiris()
		return
	end
	for i = #miris, 1, -1 do
		local m = miris[i]
		local k = (t - m.t) / mirisPamti
		if k >= 1 then
			m.p:Destroy()
			table.remove(miris, i)
		else
			m.p.Transparency = 0.1 + 0.8 * math.max(k, 0)
		end
	end
end

------------------------------------------------------------------ Dead Air: krug koji ide sa igračem
type Tisina = { ko: number, krug: number, do_: number, prsten: Prsten, sledece: number }
local tisine: { [number]: Tisina } = {}

local function ugasiTisinu(ko: number)
	local s = tisine[ko]
	if s then
		tisine[ko] = nil
		unistiPrsten(s.prsten)
	end
end

local function centarTisine(s: Tisina): Vector3?
	local p = Players:GetPlayerByUserId(s.ko)
	local k = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if k then k.Position else nil
end

local function crtajTisine()
	local t = sada()
	for ko, s in tisine do
		if t > s.do_ then
			ugasiTisinu(ko)
			continue
		end
		local c = centarTisine(s)
		if c then
			local visine = os.clock() >= s.sledece
			if visine then
				s.sledece = os.clock() + 0.2
			end
			postaviPrsten(s.prsten, c, s.krug, 0.16, 0.55 + 0.15 * math.sin(os.clock() * 3), visine)
		end
	end
end

------------------------------------------------------------------ zvečka (Jingle Curse)
local zvecke: { [Instance]: number } = {}
Sat.Korak:Connect(function(lik: Model, _stopalo: string, poz: Vector3)
	local do_ = zvecke[lik]
	if do_ then
		if sada() > do_ then
			zvecke[lik] = nil
		else
			pusti("Zvecak", "Tap1", poz + Vector3.new(0, 2, 0), 0.6, 90)
		end
	end
end)

------------------------------------------------------------------ Burrow: humka koja putuje
local humke: { [Model]: Part } = {}
local function osveziHumke()
	local pod: { [Model]: boolean } = {}
	for _, p in Ucesnici.svi() do
		local lik = p.Character
		if lik and lik:GetAttribute("TD_PodZemljom") == true then
			pod[lik] = true
			if not humke[lik] then
				local h = deo(Vector3.new(5, 1.6, 5), CFrame.new(0, -1000, 0), Color3.fromRGB(225, 232, 240), folder)
				h.Material = Enum.Material.Snow
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = h
				humke[lik] = h
				local k = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
				if k then
					prah(k.Position - Vector3.new(0, 2, 0), "Cest_Dim", 25, 2, BELA)
					pusti("Udar", "DubokUdar", k.Position, 0.5, 60)
				end
			end
		end
	end
	for lik, h in humke do
		if not pod[lik] then
			humke[lik] = nil
			prah(h.Position, "Cest_Dim", 30, 2.5, BELA)
			pusti("Udar", "DubokUdar", h.Position, 0.6, 70)
			h:Destroy()
		end
	end
end
local function crtajHumke()
	for lik, h in humke do
		local k = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
		if k then
			local y = visinaTla(k.Position.X, k.Position.Z, k.Position.Y - 3)
			h.CFrame = CFrame.new(k.Position.X, y + 0.1, k.Position.Z) * CFrame.Angles(0, os.clock() * 2, 0)
		end
	end
end

------------------------------------------------------------------ Deafening Bell: ekran pun talasa (samo čuvar)
local function omama(traje: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TillDawn_Omama"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 15
	gui.ResetOnSpawn = false
	gui.Parent = pg
	local pozadina = Instance.new("Frame")
	pozadina.Size = UDim2.fromScale(1, 1)
	pozadina.BackgroundColor3 = Color3.fromRGB(200, 215, 235)
	pozadina.BackgroundTransparency = 0.25
	pozadina.BorderSizePixel = 0
	pozadina.Parent = gui
	TweenService:Create(pozadina, TweenInfo.new(traje, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	task.spawn(function()
		local kraj = os.clock() + traje
		while os.clock() < kraj - 0.4 do
			local r = Instance.new("Frame")
			r.AnchorPoint = Vector2.new(0.5, 0.5)
			r.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.5, 0.5 + (math.random() - 0.5) * 0.5)
			r.Size = UDim2.fromScale(0.05, 0.05)
			r.SizeConstraint = Enum.SizeConstraint.RelativeYY
			r.BackgroundTransparency = 1
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = r
			local s = Instance.new("UIStroke")
			s.Thickness = 7
			s.Color = BELA
			s.Parent = r
			r.Parent = gui
			local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(r, info, { Size = UDim2.fromScale(2.4, 2.4) }):Play()
			TweenService:Create(s, info, { Transparency = 1 }):Play()
			task.wait(0.09)
		end
		task.wait(0.9)
		gui:Destroy()
	end)
end

------------------------------------------------------------------ šišarka
local krajRunde = 0 -- raste na kraju runde: petlje šišarke stanu
local function sisarka(p: any)
	local moja = krajRunde
	local m: Model? = nil
	if not samCuvar() then
		local novi = model("PineconeDecoy")
		novi:ScaleTo(0.55)
		novi.Parent = folder
		m = novi
		pusti("Zamah", "Zamah", p.od, 0.5, 50)
	end
	local od = os.clock()
	local dole = p.poz + Vector3.new(0, 0.5, 0)
	local sledeci = p.let
	while moja == krajRunde do
		local t = os.clock() - od
		if t >= p.let + p.traje then
			break
		end
		if m then
			if t < p.let then
				local k = t / p.let
				m:PivotTo(CFrame.new(p.od:Lerp(dole, k) + Vector3.new(0, 14 * k * (1 - k), 0)) * CFrame.Angles(t * 14, t * 9, 0))
			else
				-- poskakuje na svaki lažni korak
				local k = ((t - p.let) % p.korak) / p.korak
				m:PivotTo(CFrame.new(dole + Vector3.new(0, 1.2 * k * (1 - k) * 4, 0)) * CFrame.Angles(0, t * 3, 0.3))
			end
		end
		if t >= sledeci then
			sledeci += p.korak
			korakPoSnegu(dole)
		end
		RunService.RenderStepped:Wait()
	end
	if m then
		prah(dole, "Cest_Grancica", 8, 0.4, Color3.fromRGB(130, 90, 60))
		m:Destroy()
	end
end

------------------------------------------------------------------ prijem
local mojeDo: { [string]: number } = {} -- Quick Feet na meni
local E: { [string]: (any) -> () } = {}

function E.Sisarka(p)
	task.spawn(sisarka, p)
end
function E.Grana(p)
	pusti("Grana", "Pucanje", p.poz, 1, 300)
	prah(p.poz, "Cest_Grancica", 18, 0.6, Color3.fromRGB(110, 90, 70))
	prah(p.poz, "Cest_Dim", 15, 1.5, BELA)
end
function E.Dah(p)
	pusti("Dah", "Sapat", p.poz, 0.8, 80)
	prah(p.poz, "Cest_Dim", 35, 2, Color3.fromRGB(215, 230, 255))
end
function E.VidiCuvara(p)
	if p.traje <= 0 then
		ugasiSiluete("Cuvar")
	else
		likCuvara = p.lik
		vidiDo.Cuvar = sada() + p.traje
	end
end
function E.VidiSve(p)
	if p.traje <= 0 then
		ugasiSiluete("Tragaci")
	else
		vidiDo.Tragaci = sada() + p.traje
	end
end
function E.Tisina(p)
	ugasiTisinu(p.ko)
	if p.traje > 0 then
		tisine[p.ko] = { ko = p.ko, krug = p.krug, do_ = sada() + p.traje, prsten = noviPrsten(TISINA), sledece = 0 }
	end
end
function E.BrzeNoge(p)
	mojeDo.BrzeNoge = sada() + p.traje
end
function E.Zvecka(p)
	local lik = p.lik
	if typeof(lik) == "Instance" then
		if lik:IsA("Player") then
			lik = lik.Character
		end
		if lik then
			zvecke[lik] = sada() + p.traje
		end
	end
end
function E.Omama(p)
	omama(p.traje)
end
function E.Zvono(p)
	zvuk(KonfigFX.ZVUK_ID, KonfigFX.REGIJE.DubokoZvono, p.poz, 2, 2500)
	for i = 0, 2 do
		task.delay(i * 0.25, talasPoZemlji, p.poz, p.krug, 1, Color3.fromRGB(255, 225, 150))
	end
end
function E.VidiJele(p)
	-- crta JeleSumaKlijent (isti obris, ali kroz sve)
	ja:SetAttribute("TD_VidiJeleKrug", p.krug)
	ja:SetAttribute("TD_VidiJeleDo", sada() + p.traje)
end
function E.Zamka(p)
	pusti("Lanac", "Pucanje", p.poz, 1, 300)
	prah(p.poz, "Cest_Dim", 15, 1.2, BELA)
end
function E.Graktanje(p)
	pusti("Graktanje", nil, p.poz, 1, 300)
	for _, s in znaci do
		if s.znak.Name == "Vrana" and (s.znak.Position - p.poz).Magnitude < 3 then
			s.skok = os.clock()
		end
	end
end
function E.Udar(p)
	pusti("Udar", "DubokUdar", p.poz, 1, 120)
	talasPoZemlji(p.poz, p.krug, 0.9, Color3.fromRGB(210, 225, 255))
end
E.Miris = dodajMiris

function V.primi(efekat: any, podaci: any)
	local fn = if type(efekat) == "string" then E[efekat] else nil
	if not fn or type(podaci) ~= "table" then
		return
	end
	-- ko je na placu ne gleda tuđu rundu
	if ja:GetAttribute("TD_Uloga") == "Plac" and ja:GetAttribute("TD_PU") == nil and not samCuvar() then
		return
	end
	fn(podaci)
end

function V.buka(): number?
	local t = sada()
	local lik = ja.Character
	local k = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, s in tisine do
		local c = centarTisine(s)
		if k and c and (k.Position - c).Magnitude <= s.krug then
			return 0
		end
	end
	if ja:GetAttribute("TD_PU") == "NotMe" and t < ((ja:GetAttribute("TD_PU_Do") :: any) or 0) then
		return 0
	end
	if (mojeDo.BrzeNoge or 0) > t then
		return KB.BUKA_HOD
	end
	return nil
end

function V.ugasi()
	krajRunde += 1
	ugasiSiluete("Cuvar")
	ugasiSiluete("Tragaci")
	ugasiMiris()
	for ko in table.clone(tisine) do
		ugasiTisinu(ko)
	end
	table.clear(zvecke)
	table.clear(mojeDo)
	ja:SetAttribute("TD_VidiJeleDo", nil)
end

------------------------------------------------------------------ petlje
local akum = 0
RunService.RenderStepped:Connect(function(dt: number)
	crtajSiluete(dt)
	crtajTisine()
	crtajHumke()
	for _, s in znaci do
		if s.skok > 0 then
			-- vrana sleti sa visine ili poskoči kad grakne
			local k = (os.clock() - s.skok) / 0.5
			if k >= 1 then
				s.skok = 0
				s.vid:PivotTo(s.cf)
			else
				s.vid:PivotTo(s.cf * CFrame.new(0, 3 * k * (1 - k) * 2, 0) * CFrame.Angles(0, 0, math.sin(k * 25) * 0.25))
			end
		end
	end
	akum += dt
	if akum >= 0.2 then
		akum = 0
		osveziMiris()
		osveziHumke()
	end
end)

return V
