--!strict
--[[
	BUKA – ZNAK NA EKRANU  (LocalScript u StarterPlayerScripts.TillDawn.Buka) — nit B skrivalice

	Tragač vidi koliko je glasan:
	  - Merač buke (dole u sredini, iznad izdržljivosti; levo je palac na telefonu): ikonica + traka; računa se lokalno istim BukaLogika kao na serveru
	    (server ipak odlučuje šta čuvar čuje). Siv = tiho, narandžast = hod, crven = trk.
	  - Znak granja: kad server javi Buka_Granje (prošao si kroz granje/žbun), u sredini ekrana
	    kratko iskoči "*rustle*" i merač bljesne.
	Čuvar (TD_Uloga == "Cuvar") ne vidi ništa od ovoga.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

-- merač (dole levo, iznad izdržljivosti)
local okvir = Instance.new("Frame")
okvir.Name = "Merac"
okvir.AnchorPoint = Vector2.new(0.5, 1)
okvir.Position = UDim2.new(0.5, 0, 1, -60)
okvir.Size = UDim2.fromOffset(200, 34)
okvir.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
okvir.BackgroundTransparency = 0.35
okvir.BorderSizePixel = 0
okvir.Parent = gui
local uk = Instance.new("UICorner")
uk.CornerRadius = UDim.new(0, 8)
uk.Parent = okvir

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

-- znak granja (sredina, malo ispod nišana)
local znak = Instance.new("TextLabel")
znak.Name = "Granje"
znak.BackgroundTransparency = 1
znak.AnchorPoint = Vector2.new(0.5, 0.5)
znak.Position = UDim2.fromScale(0.5, 0.62)
znak.Size = UDim2.fromOffset(320, 48)
znak.FontFace = FONT
znak.TextSize = 34
znak.TextColor3 = Color3.fromRGB(255, 200, 120)
znak.TextStrokeTransparency = 0.35
znak.TextTransparency = 1
znak.TextStrokeTransparency = 1
znak.Text = "*rustle*"
znak.Parent = gui

local bljesak = 0
local function boja(j: number): Color3
	if j < 0.1 then
		return Color3.fromRGB(150, 160, 170)
	elseif j < 0.5 then
		return Color3.fromRGB(255, 170, 80)
	end
	return Color3.fromRGB(230, 70, 60)
end

local rGranje = Remotes.nepouzdan("Buka_Granje")
rGranje.OnClientEvent:Connect(function(j: any)
	if type(j) ~= "number" or ja:GetAttribute("TD_Uloga") == "Cuvar" then
		return
	end
	bljesak = math.clamp(j, 0, 1)
	znak.Text = if j < 0.4 then "*rustle*" else "*RUSTLE*"
	znak.TextTransparency = 0
	znak.TextStrokeTransparency = 0.35
	znak.Size = UDim2.fromOffset(360, 54)
	local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(znak, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(znak, TweenInfo.new(0.25), { Size = UDim2.fromOffset(320, 48) }):Play()
end)

local prikaz = 0
RunService.RenderStepped:Connect(function(dt)
	local stanje = ja:GetAttribute("TD_Stanje")
	local vidljiv = ja:GetAttribute("TD_Uloga") ~= "Cuvar" and stanje ~= "Ispao"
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
			j = if brz >= K.MIN_BRZINA then K.BUKA_PUZANJE else 0
		else
			j = L.jacinaKoraka(brz, ja:GetAttribute("TD_Cucanj") == true, K)
		end
	end
	j = math.max(j, bljesak)
	bljesak = math.max(0, bljesak - dt * 1.2)
	prikaz += (j - prikaz) * math.min(1, dt * 10)
	puno.Size = UDim2.fromScale(math.max(prikaz, 0.02), 1)
	puno.BackgroundColor3 = boja(prikaz)
	natpis.Text = if prikaz < 0.1 then "Quiet" else "Noise"
end)
