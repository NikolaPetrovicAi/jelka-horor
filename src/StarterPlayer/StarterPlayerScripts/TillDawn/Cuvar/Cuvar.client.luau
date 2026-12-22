--!strict
--[[
	POGLED ČUVARA  (LocalScript u StarterPlayerScripts.TillDawn.Cuvar, nit L)

	Kad je moj lik The Listener (atribut lika TD_Listener = true, postavlja server Cuvar):
	  - ceo ekran je crn (ScreenGui ispod ostalog UI-a; ništa iz 3D sveta se ne vidi, ni Neon ni svetla),
	  - preko njega tanke linije: obrisi čvrstih delova mape oko mene (stabla, kamenje, zgrade),
	    slab krug oko nogu, talasi zvuka (remote BukaTalas, šalje tema Buka) koji brzo nestanu,
	    i tragači koji puze (Player atribut TD_Stanje == "Pao") – njih vidim stalno,
	  - dugme Grab (E, klik, R2, dugme na telefonu) -> remote Cuvar_Zgrabi. Server odlučuje o svemu.

	Linije su 2D Frame-ovi (pul do MAX_LINIJA), projekcija se računa ručno iz prostora kamere
	(jeftino za telefon). Brojke: ReplicatedStorage.TillDawn.Cuvar.KonfigCuvara.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")

local igrac = Players.LocalPlayer
local TD = RS:WaitForChild("TillDawn")
local Deljeno = TD:WaitForChild("Cuvar")
local K = require(Deljeno:WaitForChild("KonfigCuvara"))
local L = require(Deljeno:WaitForChild("CuvarLogika"))
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))

local MAX_LINIJA = 320
local BLIZU = 0.1 -- ravan blizu kamere

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
local BOJA_OBRIS = boja(K.OBRIS_BOJA)
local BOJA_TALAS = boja(K.TALAS_BOJA)
local BOJA_PAO = boja(K.PAO_BOJA)

------------------------------------------------------------------ GUI
local gui = Instance.new("ScreenGui")
gui.Name = "TillDawn_CuvarPogled"
gui.DisplayOrder = 1 -- ispod HUD-a (10), dugmadi (6) i hvatanja (100)
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Enabled = false

local crno = Instance.new("Frame")
crno.Name = "Crno"
crno.BackgroundColor3 = Color3.new(0, 0, 0)
crno.BorderSizePixel = 0
crno.Size = UDim2.fromScale(1, 1)
crno.Parent = gui

local linije: { Frame } = {}
for i = 1, MAX_LINIJA do
	local f = Instance.new("Frame")
	f.Name = "L"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = BOJA_OBRIS
	f.Visible = false
	f.Parent = crno
	linije[i] = f
end

local poruka = Instance.new("TextLabel")
poruka.Name = "Poruka"
poruka.BackgroundTransparency = 1
poruka.AnchorPoint = Vector2.new(0.5, 1)
poruka.Position = UDim2.new(0.5, 0, 0.82, 0)
poruka.Size = UDim2.new(0.8, 0, 0, 60)
poruka.Font = Enum.Font.GothamMedium
poruka.TextScaled = true
poruka.TextColor3 = Color3.fromRGB(200, 210, 225)
poruka.TextTransparency = 1
poruka.TextWrapped = true
poruka.ZIndex = 5
poruka.Parent = gui
local porukaDo = 0

local function pokaziPoruku(tekst: string, sekundi: number)
	poruka.Text = tekst
	porukaDo = os.clock() + sekundi
end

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
	kamCF = kam.CFrame + Vector3.new(0, K.KAMERA_VISE, 0)
	brojLinija = 0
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

local IVICE = { { 1, 2 }, { 2, 4 }, { 4, 3 }, { 3, 1 }, { 5, 6 }, { 6, 8 }, { 8, 7 }, { 7, 5 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }
local uglovi: { Vector3 } = table.create(8, Vector3.zero)
local ZNACI = { -1, 1 }

local function kutija(cf: CFrame, vel: Vector3, c: Color3, providnost: number, debljina: number)
	local h = vel / 2
	local i = 0
	for _, sx in ZNACI do
		for _, sy in ZNACI do
			for _, sz in ZNACI do
				i += 1
				uglovi[i] = kamCF:PointToObjectSpace(cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
			end
		end
	end
	-- redosled uglova: (x,y,z) = (-,-,-) 1, (-,-,+) 2, (-,+,-) 3, (-,+,+) 4, (+,-,-) 5 ...
	for _, e in IVICE do
		linijaK(uglovi[e[1]], uglovi[e[2]], c, providnost, debljina)
	end
end

-- Visok i tanak deo (stablo): dve uspravne linije koje izgledaju kao ivice stabla gledano iz kamere.
local function stub(cf: CFrame, vel: Vector3, c: Color3, providnost: number, debljina: number)
	local gore = cf.UpVector
	local pola = vel.Y / 2
	local centar = cf.Position
	local ka = kamCF.Position - centar
	local bok = gore:Cross(ka)
	if bok.Magnitude < 1e-4 then
		bok = cf.RightVector
	end
	bok = bok.Unit * (math.max(vel.X, vel.Z) / 2)
	local dole, vrh = centar - gore * pola, centar + gore * pola
	linijaS(dole + bok, vrh + bok, c, providnost, debljina)
	linijaS(dole - bok, vrh - bok, c, providnost, debljina)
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

------------------------------------------------------------------ obrisi mape
type Obris = { deo: BasePart, stub: boolean }
local obrisi: { Obris } = {}
local poslednjiIzbor = 0
local parametri = OverlapParams.new()
parametri.FilterType = Enum.RaycastFilterType.Exclude
parametri.RespectCanCollide = true

local function izaberiObrise(centar: Vector3)
	local iskljuci: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	local jele = workspace:FindFirstChild("TillDawn_Jele")
	if jele then
		table.insert(iskljuci, jele)
	end
	parametri.FilterDescendantsInstances = iskljuci
	local delovi = workspace:GetPartBoundsInRadius(centar, K.OBRIS_RADIJUS, parametri)
	local izbor: { { deo: BasePart, d: number } } = {}
	for _, d in delovi do
		local v = d.Size
		local najveca = math.max(v.X, v.Y, v.Z)
		if
			najveca >= K.OBRIS_NAJMANJA_VELICINA
			and not (v.X > K.OBRIS_NAJVECA_VELICINA and v.Z > K.OBRIS_NAJVECA_VELICINA)
			and najveca < K.OBRIS_NAJVECA_VELICINA * 2
		then
			local p = d.Position
			table.insert(izbor, { deo = d, d = Vector3.new(p.X - centar.X, 0, p.Z - centar.Z).Magnitude })
		end
	end
	table.sort(izbor, function(a, b)
		return a.d < b.d
	end)
	table.clear(obrisi)
	for i = 1, math.min(#izbor, K.OBRIS_NAJVISE_DELOVA) do
		local d = izbor[i].deo
		local v = d.Size
		table.insert(obrisi, { deo = d, stub = v.Y > 2.5 * math.max(v.X, v.Z) })
	end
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

------------------------------------------------------------------ zgrabi
local zgrabiRemote: RemoteEvent? = nil
task.spawn(function()
	zgrabiRemote = Remotes.dogadjaj("Cuvar_Zgrabi")
end)
local zamahOd = -10

local function stojiJos(): number
	local d = igrac:GetAttribute("TD_CuvarStojiDo")
	if type(d) ~= "number" then
		return 0
	end
	return math.max(0, d - workspace:GetServerTimeNow())
end

local function zgrabi(_ime: string, stanje: Enum.UserInputState, _ulaz: InputObject): Enum.ContextActionResult
	if stanje ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if not aktivan then
		return Enum.ContextActionResult.Pass
	end
	if stojiJos() > 0 then
		return Enum.ContextActionResult.Sink
	end
	zamahOd = os.clock()
	if zgrabiRemote then
		zgrabiRemote:FireServer()
	end
	return Enum.ContextActionResult.Sink
end

local AKCIJA = "TD_CuvarZgrabi"

------------------------------------------------------------------ uključi / isključi
local stojiPrikazan = false

local function ukljuci()
	if aktivan then
		return
	end
	aktivan = true
	table.clear(talasi)
	poslednjiIzbor = 0
	gui.Enabled = true
	CAS:BindAction(AKCIJA, zgrabi, true, Enum.KeyCode.E, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	CAS:SetTitle(AKCIJA, "Grab")
	CAS:SetPosition(AKCIJA, UDim2.new(1, -150, 1, -150))
	pokaziPoruku("You are " .. K.IME .. ". You cannot see. Follow the sounds.\nGrab: E / Click", 6)
end

local function iskljuci()
	if not aktivan then
		return
	end
	aktivan = false
	gui.Enabled = false
	CAS:UnbindAction(AKCIJA)
	table.clear(talasi)
	table.clear(obrisi)
end

------------------------------------------------------------------ kadar
local function kadar()
	if not aktivan then
		return
	end
	local lik = igrac.Character
	local kor = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not kor then
		return
	end
	local sada = os.clock()
	pocniKadar()

	if sada - poslednjiIzbor >= K.OBRIS_OSVEZI_SEKUNDI then
		poslednjiIzbor = sada
		izaberiObrise(kor.Position)
	end

	-- 1) obrisi mape
	local kp = kor.Position
	for _, o in obrisi do
		local d = o.deo
		if d.Parent then
			local p = d.Position
			local dist = Vector3.new(p.X - kp.X, 0, p.Z - kp.Z).Magnitude
			local prov = L.providnostObrisa(dist, K)
			if o.stub then
				stub(d.CFrame, d.Size, BOJA_OBRIS, prov, K.OBRIS_DEBLJINA)
			else
				kutija(d.CFrame, d.Size, BOJA_OBRIS, prov, K.OBRIS_DEBLJINA)
			end
		end
	end

	-- 2) krug oko nogu
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	local nogeY = kp.Y - kor.Size.Y / 2 - (if hum then hum.HipHeight else 2)
	krug(Vector3.new(kp.X, nogeY, kp.Z), K.KRUG_OKO_SEBE, 16, BOJA_OBRIS, 0.8, 1)

	-- 3) zamah (domet zgrabi), kratko posle pritiska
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
			for i = 0, 8 do
				local u = -ugao + 2 * ugao * i / 8
				local t = centar + (napred * math.cos(u) + desno * math.sin(u)) * K.ZGRABI_DOMET
				if preth then
					linijaS(preth, t, BOJA_TALAS, 0.3 + zs * 2, 2)
				end
				preth = t
			end
		end
	end

	-- 4) talasi zvuka
	local i = 1
	while i <= #talasi do
		local t = talasi[i]
		local r, prov = L.talasPoluprecnik(t.jacina, sada - t.od, K)
		if r == nil or prov == nil then
			table.remove(talasi, i)
		else
			krug(t.poz, r, K.TALAS_SEGMENATA, BOJA_TALAS, prov, 2)
			if r > 3 then
				krug(t.poz, r * 0.55, 12, BOJA_TALAS, math.min(1, prov + 0.25), 1)
			end
			i += 1
		end
	end

	-- 5) tragači koji puze (vidim ih stalno)
	for _, p in Players:GetPlayers() do
		if p ~= igrac and p:GetAttribute("TD_Stanje") == "Pao" and p.Character then
			local okvirCF, okvirVel = p.Character:GetBoundingBox()
			kutija(okvirCF, okvirVel, BOJA_PAO, 0.15 + 0.2 * math.sin(sada * 5) ^ 2, 2)
		end
	end

	zavrsiKadar()

	-- poruka + dugme dok stoji
	local ost = porukaDo - sada
	poruka.TextTransparency = if ost > 0 then math.clamp(1 - ost, 0, 1) else 1
	local stoji = stojiJos() > 0
	if stoji ~= stojiPrikazan then
		stojiPrikazan = stoji
		CAS:SetTitle(AKCIJA, if stoji then "..." else "Grab")
	end
end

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
		if lik:GetAttribute("TD_Listener") == true then
			ukljuci()
		else
			iskljuci()
		end
	end
	vezaLika = lik:GetAttributeChangedSignal("TD_Listener"):Connect(proveri)
	proveri()
end

igrac.CharacterAdded:Connect(noviLik)
igrac.CharacterRemoving:Connect(function()
	noviLik(nil)
end)
noviLik(igrac.Character)
