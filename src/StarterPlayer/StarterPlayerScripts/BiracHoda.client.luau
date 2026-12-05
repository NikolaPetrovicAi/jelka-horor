--!strict
-- BiracHoda (LocalScript) -> StarterPlayer.StarterPlayerScripts
-- Samo u Studiju: panel sa svim Roblox paketima animacija. Klik na paket postavlja atribut
-- igrača "PaketHoda" i Animate odmah menja hod/trk/stav. Taster F8 sakriva/prikazuje panel.
-- Kad Nikola izabere paket, upisuje se u TeloPodesavanja.GLAVNI_PAKET (u repou), a ovaj panel ostaje alat.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not RunService:IsStudio() then
	return
end

local P = require(ReplicatedStorage:WaitForChild("Telo"):WaitForChild("TeloPodesavanja")) :: any
local LP = Players.LocalPlayer
local ATRIBUT: string = P.ATRIBUT_PAKETA or "PaketHoda"

local imena: {string} = {}
for ime, paket in P.PAKETI do
	if type(paket) == "table" and paket.walk then
		table.insert(imena, ime)
	end
end
table.sort(imena)

local function trenutni(): string
	local a = LP:GetAttribute(ATRIBUT)
	if type(a) == "string" and P.PAKETI[a] then return a end
	return P.GLAVNI_PAKET
end

local gui = Instance.new("ScreenGui")
gui.Name = "BiracHoda"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50

local okvir = Instance.new("Frame")
okvir.Name = "Panel"
okvir.AnchorPoint = Vector2.new(1, 0.5)
okvir.Position = UDim2.new(1, -12, 0.5, 0)
okvir.Size = UDim2.fromOffset(190, 36 + 28 * (#imena + 1) + 40)
okvir.BackgroundColor3 = Color3.fromRGB(20, 22, 26)
okvir.BackgroundTransparency = 0.15
okvir.BorderSizePixel = 0
okvir.Parent = gui
Instance.new("UICorner", okvir).CornerRadius = UDim.new(0, 8)
local pad = Instance.new("UIPadding", okvir)
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
local lista = Instance.new("UIListLayout", okvir)
lista.Padding = UDim.new(0, 4)
lista.SortOrder = Enum.SortOrder.LayoutOrder

local naslov = Instance.new("TextLabel")
naslov.Size = UDim2.new(1, 0, 0, 24)
naslov.BackgroundTransparency = 1
naslov.Font = Enum.Font.GothamBold
naslov.TextSize = 14
naslov.TextColor3 = Color3.fromRGB(235, 235, 235)
naslov.TextXAlignment = Enum.TextXAlignment.Left
naslov.Text = "Walk style (F8)"
naslov.LayoutOrder = 0
naslov.Parent = okvir

local dugmad: {[string]: TextButton} = {}

local function dugme(tekst: string, red: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 24)
	b.BackgroundColor3 = Color3.fromRGB(45, 48, 55)
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.Gotham
	b.TextSize = 13
	b.TextColor3 = Color3.fromRGB(230, 230, 230)
	b.Text = tekst
	b.LayoutOrder = red
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	b.Parent = okvir
	return b
end

local function osvezi()
	local t = trenutni()
	for ime, b in dugmad do
		local izabran = ime == t
		b.BackgroundColor3 = izabran and Color3.fromRGB(150, 40, 40) or Color3.fromRGB(45, 48, 55)
		b.Font = izabran and Enum.Font.GothamBold or Enum.Font.Gotham
		b.Text = (ime == P.GLAVNI_PAKET) and (ime .. "  (default)") or ime
	end
end

for i, ime in imena do
	local b = dugme(ime, i)
	dugmad[ime] = b
	b.Activated:Connect(function()
		LP:SetAttribute(ATRIBUT, ime)
	end)
end

-- Prvo / treće lice, da se hod vidi spolja
local stariMin = LP.CameraMinZoomDistance
local treceLice = false
local pogled = dugme("View: switch to 3rd person", #imena + 2)
pogled.BackgroundColor3 = Color3.fromRGB(35, 60, 90)
pogled.Activated:Connect(function()
	treceLice = not treceLice
	if treceLice then
		LP.CameraMinZoomDistance = math.min(10, LP.CameraMaxZoomDistance)
		pogled.Text = "View: switch to 1st person"
	else
		LP.CameraMinZoomDistance = stariMin
		pogled.Text = "View: switch to 3rd person"
	end
end)

LP:GetAttributeChangedSignal(ATRIBUT):Connect(osvezi)
osvezi()

UserInputService.InputBegan:Connect(function(inp, obradjeno)
	if not obradjeno and inp.KeyCode == Enum.KeyCode.F8 then
		okvir.Visible = not okvir.Visible
	end
end)

gui.Parent = LP:WaitForChild("PlayerGui")
