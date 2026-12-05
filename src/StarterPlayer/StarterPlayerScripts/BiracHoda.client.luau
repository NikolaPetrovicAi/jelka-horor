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
local H = require(ReplicatedStorage:WaitForChild("Telo"):WaitForChild("HororStilovi")) :: any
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

local okvir = Instance.new("ScrollingFrame")
okvir.Name = "Panel"
okvir.AnchorPoint = Vector2.new(1, 0.5)
okvir.Position = UDim2.new(1, -12, 0.5, 0)
okvir.Size = UDim2.new(0, 210, 0.9, 0)
okvir.CanvasSize = UDim2.new()
okvir.AutomaticCanvasSize = Enum.AutomaticSize.Y
okvir.ScrollBarThickness = 6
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

local function natpis(tekst: string, red: number, velicina: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -8, 0, 22)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = velicina or 14
	l.TextColor3 = Color3.fromRGB(235, 235, 235)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = tekst
	l.LayoutOrder = red
	l.Parent = okvir
	return l
end
natpis("Horror walk (F8)", 0)

local dugmad: {[string]: TextButton} = {}

local function dugme(tekst: string, red: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 24)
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

-- Horor stilovi (proceduralni sloj, HororHod) + klizači
local stilDugmad: {[string]: TextButton} = {}
local function trenutniStil(): string
	local a = LP:GetAttribute(H.ATR_STIL)
	return type(a) == "string" and a or H.PODRAZUMEVANI
end
local function ispisi()
	local delovi = {"[HororHod] style=" .. trenutniStil()}
	for _, k in H.KLIZACI do
		local a = LP:GetAttribute(k.atr)
		table.insert(delovi, string.format("%s=%.1f", k.atr, type(a) == "number" and a or 1))
	end
	table.insert(delovi, "base=" .. trenutni())
	print(table.concat(delovi, " "))
end
local function osveziStil()
	local t = trenutniStil()
	for kljuc, b in stilDugmad do
		local izabran = kljuc == t
		b.BackgroundColor3 = izabran and Color3.fromRGB(150, 40, 40) or Color3.fromRGB(45, 48, 55)
		b.Font = izabran and Enum.Font.GothamBold or Enum.Font.Gotham
	end
end
for i, kljuc in H.REDOSLED do
	local st = H.STILOVI[kljuc]
	local b = dugme(st and st.ime or "None (plain walk)", i)
	stilDugmad[kljuc] = b
	b.Activated:Connect(function()
		LP:SetAttribute(H.ATR_STIL, kljuc)
		if st and st.osnova then LP:SetAttribute(ATRIBUT, st.osnova) end
		ispisi()
	end)
end
LP:GetAttributeChangedSignal(H.ATR_STIL):Connect(osveziStil)
osveziStil()

local red = 20
for _, k in H.KLIZACI do
	red += 1
	local rd = Instance.new("Frame")
	rd.Size = UDim2.new(1, -8, 0, 24)
	rd.BackgroundTransparency = 1
	rd.LayoutOrder = red
	rd.Parent = okvir
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -60, 1, 0)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Gotham
	l.TextSize = 13
	l.TextColor3 = Color3.fromRGB(220, 220, 220)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = rd
	local function vrednost(): number
		local a = LP:GetAttribute(k.atr)
		return type(a) == "number" and a or 1
	end
	local function prikazi() l.Text = string.format("%s: %d%%", k.ime, math.round(vrednost() * 100)) end
	for j, zn in {-1, 1} do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(26, 22)
		b.Position = UDim2.new(1, -56 + (j - 1) * 30, 0, 1)
		b.BackgroundColor3 = Color3.fromRGB(45, 48, 55)
		b.BorderSizePixel = 0
		b.Font = Enum.Font.GothamBold
		b.TextSize = 16
		b.TextColor3 = Color3.fromRGB(230, 230, 230)
		b.Text = zn < 0 and "-" or "+"
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
		b.Parent = rd
		b.Activated:Connect(function()
			LP:SetAttribute(k.atr, math.clamp(math.round((vrednost() + zn * 0.1) * 10) / 10, 0, 2))
			prikazi()
			ispisi()
		end)
	end
	prikazi()
end

natpis("Base animation", 40, 13)
for i, ime in imena do
	local b = dugme(ime, 40 + i)
	dugmad[ime] = b
	b.Activated:Connect(function()
		LP:SetAttribute(ATRIBUT, ime)
	end)
end

-- Prvo / treće lice, da se hod vidi spolja
local stariMin = LP.CameraMinZoomDistance
local treceLice = false
local pogled = dugme("View: switch to 3rd person", 10)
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
