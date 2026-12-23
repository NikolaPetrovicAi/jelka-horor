--!strict
--[[
	BUKA – MERAČ I ZVUK GRANJA  (LocalScript u StarterPlayerScripts.TillDawn.Buka) — nit B skrivalice

	Tragač vidi i čuje koliko je glasan:
	  - Merač buke (dole u sredini, iznad izdržljivosti; levo je palac na telefonu): traka;
	    računa se lokalno istim BukaLogika kao na serveru (server ipak odlučuje šta čuvar čuje).
	    Siv = tiho, narandžast = hod, crven = trk.
	  - Granje (remote Buka_Granje): kad prođeš kroz granje/žbun, čuje se šuškanje, merač skoči,
	    okvir mu se zažari i kratko zatrese (Nikola 22.12.: bez natpisa na ekranu).
	    Šuškanje drugog tragača u blizini se čuje sa njegovog mesta (3D zvuk), merač se tad ne menja.
	Čuvar (TD_Uloga == "Cuvar" ili lik TD_Listener, npr. proba tasterom L) ne vidi merač.
	Zvuk: KonfigBuke.GRANJE_ZVUK_ID (atlas, delovi u GRANJE_ZVUK_REGIJE). Dok je prazan, nema zvuka.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local Deljeno = TD:WaitForChild("Buka")
local K = require(Deljeno:WaitForChild("KonfigBuke"))
local L = require(Deljeno:WaitForChild("BukaLogika"))

local ja = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

local gui = Instance.new("ScreenGui")
gui.Name = "TillDawn_Buka"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Parent = ja:WaitForChild("PlayerGui")

local MESTO = UDim2.new(0.5, 0, 1, -60) -- ispod se računa: uvek iznad sveće izdržljivosti
local VELICINA = UDim2.fromOffset(200, 34)

local okvir = Instance.new("Frame")
okvir.Name = "Merac"
okvir.AnchorPoint = Vector2.new(0.5, 1)
okvir.Position = MESTO
okvir.Size = VELICINA
okvir.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
okvir.BackgroundTransparency = 0.35
okvir.BorderSizePixel = 0
okvir.Parent = gui
task.spawn(function()
	local hud = ja:WaitForChild("PlayerGui"):WaitForChild("Kretanje_HUD") -- KretanjeIgraca
	local sveca = hud:WaitForChild("Stamina") :: GuiObject
	local function namesti()
		MESTO = UDim2.new(0.5, 0, 1, -math.max(60, sveca.AbsoluteSize.Y + 6))
		okvir.Position = MESTO
	end
	namesti()
	sveca:GetPropertyChangedSignal("AbsoluteSize"):Connect(namesti)
end)
local uk = Instance.new("UICorner")
uk.CornerRadius = UDim.new(0, 8)
uk.Parent = okvir
local zar = Instance.new("UIStroke")
zar.Color = Color3.fromRGB(255, 170, 80)
zar.Thickness = 3
zar.Transparency = 1
zar.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
zar.Parent = okvir

local natpis = Instance.new("TextLabel")
natpis.BackgroundTransparency = 1
natpis.Position = UDim2.fromOffset(8, 0)
natpis.Size = UDim2.new(0, 64, 1, 0)
natpis.FontFace = FONT
natpis.TextSize = 18
natpis.TextXAlignment = Enum.TextXAlignment.Left
natpis.TextColor3 = Color3.fromRGB(232, 228, 218)
natpis.Text = "Noise"
natpis.Parent = okvir

local traka = Instance.new("Frame")
traka.Position = UDim2.new(0, 70, 0.5, -6)
traka.Size = UDim2.new(1, -80, 0, 12)
traka.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
traka.BorderSizePixel = 0
traka.Parent = okvir
local puno = Instance.new("Frame")
puno.Size = UDim2.fromScale(0, 1)
puno.BorderSizePixel = 0
puno.Parent = traka
for _, f in { traka, puno } do
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(1, 0)
	u.Parent = f
end

local function boja(j: number): Color3
	if j < 0.1 then
		return Color3.fromRGB(150, 160, 170)
	elseif j < 0.5 then
		return Color3.fromRGB(255, 170, 80)
	end
	return Color3.fromRGB(230, 70, 60)
end

local function samCuvar(): boolean
	local lik = ja.Character
	return ja:GetAttribute("TD_Uloga") == "Cuvar" or (lik ~= nil and lik:GetAttribute("TD_Listener") == true)
end

------------------------------------------------------------------ zvuk šuškanja
local zvukovi = Instance.new("Folder")
zvukovi.Name = "TillDawn_GranjeZvuk"
zvukovi.Parent = workspace

-- učitaj atlas unapred (proba 22.12.: prvo šuškanje je kasnilo ~0,35 s dok se zvuk učitavao)
task.spawn(function()
	local id = K.GRANJE_ZVUK_ID
	if type(id) == "string" and id ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Parent = zvukovi
		pcall(function()
			ContentProvider:PreloadAsync({ s })
		end)
	end
end)

local function pustiSuskanje(j: number, pozicija: Vector3, moj: boolean)
	local id = K.GRANJE_ZVUK_ID
	if type(id) ~= "string" or id == "" then
		return
	end
	local grupa = if j < 0.4 then "Tiho" elseif j < 0.7 then "Hod" else "Trk"
	local regije = K.GRANJE_ZVUK_REGIJE[grupa]
	local r = regije[math.random(1, #regije)]
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r[1], r[2])
	s.Volume = K.GRANJE_ZVUK_GLASNOCA * (0.6 + 0.4 * math.clamp(j, 0, 1))
	s.PlaybackSpeed = 0.92 + math.random() * 0.16
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = K.GRANJE_ZVUK_DOMET
	local lik = ja.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local nosac: Instance
	if moj and hrp then
		nosac = hrp -- svoj: zvuk ide sa likom
	else
		local a = Instance.new("Attachment")
		a.WorldPosition = pozicija
		a.Parent = workspace.Terrain
		nosac = a
		task.delay(2, function()
			a:Destroy()
		end)
	end
	s.Parent = nosac
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(2, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

------------------------------------------------------------------ skok merača
local bljesak = 0
local tresenjeDo = 0

local function granjeNaMeracu(j: number)
	bljesak = math.max(bljesak, math.clamp(j + 0.15, 0, 1))
	tresenjeDo = os.clock() + 0.35
	zar.Color = boja(math.max(j, 0.3))
	zar.Transparency = 0
	TweenService:Create(zar, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	okvir.Size = UDim2.fromOffset(VELICINA.X.Offset * 1.18, VELICINA.Y.Offset * 1.18)
	TweenService:Create(okvir, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = VELICINA }):Play()
end

local rGranje = Remotes.nepouzdan("Buka_Granje")
rGranje.OnClientEvent:Connect(function(j: any, pozicija: any, izvor: any)
	if type(j) ~= "number" or typeof(pozicija) ~= "Vector3" then
		return
	end
	local moj = izvor == ja.UserId
	pustiSuskanje(j, pozicija, moj)
	if moj and not samCuvar() then
		granjeNaMeracu(j)
	end
end)

local prikaz = 0
RunService.RenderStepped:Connect(function(dt)
	local stanje = ja:GetAttribute("TD_Stanje")
	local vidljiv = not samCuvar() and stanje ~= "Ispao"
	okvir.Visible = vidljiv
	if not vidljiv then
		return
	end
	local lik = ja.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local j = 0
	if hrp then
		local v = hrp.AssemblyLinearVelocity
		local brz = Vector3.new(v.X, 0, v.Z).Magnitude
		if stanje == "Pao" then
			j = if brz >= K.MIN_BRZINA_PUZANJE then K.BUKA_PUZANJE else 0
		else
			j = L.jacinaKoraka(brz, ja:GetAttribute("TD_Cucanj") == true, K)
		end
	end
	local najvise = ja:GetAttribute("TD_BukaNajvise") -- lokalno piše tema Powerupi (Dead Air, Quick Feet...)
	if type(najvise) == "number" then
		j = math.min(j, najvise)
	end
	j = math.max(j, bljesak)
	bljesak = math.max(0, bljesak - dt * 0.9)
	prikaz += (j - prikaz) * math.min(1, dt * 12)
	puno.Size = UDim2.fromScale(math.max(prikaz, 0.02), 1)
	puno.BackgroundColor3 = boja(prikaz)
	natpis.Text = if prikaz < 0.1 then "Quiet" else "Noise"
	natpis.TextColor3 = if bljesak > 0.05 then boja(math.max(bljesak, 0.3)) else Color3.fromRGB(232, 228, 218)
	-- kratko tresenje okvira posle granja
	local sada = os.clock()
	if sada < tresenjeDo then
		local k = (tresenjeDo - sada) / 0.35
		okvir.Position = MESTO + UDim2.fromOffset(math.random(-4, 4) * k, math.random(-2, 2) * k)
	elseif okvir.Position ~= MESTO then
		okvir.Position = MESTO
	end
end)
