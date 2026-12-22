--!strict
--[[
	PROBA JAKNI  (LocalScript) — SAMO U STUDIJU: dugme "Try jackets" levo otvara panel za jaknu, telo i lutke. Tekst na panelu je engleski (pravilo projekta).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local LP = Players.LocalPlayer
local folder = RS:WaitForChild("TillDawn"):WaitForChild("ProbaJakni")
local K = require(folder:WaitForChild("KonfigProbeJakni"))
local dogadjaj = folder:WaitForChild("Izbor") :: RemoteEvent

local OBICNA = Color3.fromRGB(45, 48, 56)
local IZABRANA = Color3.fromRGB(190, 120, 40)

local gui = Instance.new("ScreenGui")
gui.Name = "ProbaJakni"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50

local okvir = Instance.new("Frame")
okvir.AnchorPoint = Vector2.new(0, 0.5)
okvir.Position = UDim2.new(0, 12, 0.5, 0)
okvir.Size = UDim2.fromOffset(170, 0)
okvir.AutomaticSize = Enum.AutomaticSize.Y
okvir.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
okvir.BackgroundTransparency = 0.2
okvir.BorderSizePixel = 0
okvir.Parent = gui
local red = Instance.new("UIListLayout")
red.Padding = UDim.new(0, 4)
red.SortOrder = Enum.SortOrder.LayoutOrder
red.Parent = okvir
local ivica = Instance.new("UIPadding")
ivica.PaddingTop, ivica.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
ivica.PaddingLeft, ivica.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
ivica.Parent = okvir

local redni = 0
local function naslov(tekst: string)
	redni += 1
	local l = Instance.new("TextLabel")
	l.LayoutOrder = redni
	l.Size = UDim2.new(1, 0, 0, 20)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = 13
	l.TextColor3 = Color3.fromRGB(200, 205, 215)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = tekst
	l.Parent = okvir
end

local function dugme(tekst: string, klik: () -> (), izabrano: () -> boolean)
	redni += 1
	local b = Instance.new("TextButton")
	b.LayoutOrder = redni
	b.Size = UDim2.new(1, 0, 0, 26)
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 14
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = tekst
	b.Parent = okvir
	b.Activated:Connect(klik)
	local function osvezi()
		b.BackgroundColor3 = if izabrano() then IZABRANA else OBICNA
	end
	for _, a in { "Proba_Jakna", "Proba_Telo", "Proba_Lutke" } do
		LP:GetAttributeChangedSignal(a):Connect(osvezi)
	end
	osvezi()
end

naslov("JACKET")
dugme("None", function()
	dogadjaj:FireServer("Jakna", "")
end, function()
	return (LP:GetAttribute("Proba_Jakna") or "") == ""
end)
for _, j in K.JAKNE do
	dugme(j.ime, function()
		dogadjaj:FireServer("Jakna", j.id)
	end, function()
		return LP:GetAttribute("Proba_Jakna") == j.id
	end)
end
naslov("BODY")
for _, t in K.TELA do
	if not t.r6 then
		dugme(t.ime, function()
			dogadjaj:FireServer("Telo", t.id)
		end, function()
			return (LP:GetAttribute("Proba_Telo") or "Avatar") == t.id
		end)
	end
end
naslov("COMPARE")
dugme("Show all bodies", function()
	dogadjaj:FireServer("Lutke", LP:GetAttribute("Proba_Lutke") ~= true)
end, function()
	return LP:GetAttribute("Proba_Lutke") == true
end)

okvir.Visible = false
local otvori = Instance.new("TextButton")
otvori.AnchorPoint = Vector2.new(0, 1)
otvori.Position = UDim2.new(0, 12, 0.5, -245)
otvori.Size = UDim2.fromOffset(170, 28)
otvori.BackgroundColor3 = OBICNA
otvori.BorderSizePixel = 0
otvori.Font = Enum.Font.GothamBold
otvori.TextSize = 14
otvori.TextColor3 = Color3.new(1, 1, 1)
otvori.Text = "Try jackets"
otvori.Parent = gui
otvori.Activated:Connect(function()
	okvir.Visible = not okvir.Visible
	otvori.Text = if okvir.Visible then "Close" else "Try jackets"
end)

gui.Parent = LP:WaitForChild("PlayerGui")
