--!strict
-- BiracHoda (LocalScript) -> StarterPlayer.StarterPlayerScripts
-- Samo u Studiju: panel za podešavanje JEDNOG stalnog hoda igrača (HororStilovi.HOD) klizačima.
-- Vrednosti idu u atribute igrača "Hod_<kljuc>" (HororHod ih odmah primenjuje). Svaka promena
-- ispisuje u Output gotovu liniju "M.HOD = {...}" koja se upisuje u repo kad je Nikola zadovoljan.
-- Dugme "Compare" pali/gasi ceo sloj, F8 sakriva panel. Na dnu (sklopljeno) su osnovne animacije.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not RunService:IsStudio() then
	return
end
-- Sakriveno 23.12. (Nikola); vraća se sa PODESAVANJE_HODA = true
if not require(ReplicatedStorage:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("KonfigPrikaza")).PODESAVANJE_HODA then
	return
end

local telo = ReplicatedStorage:WaitForChild("Telo")
local P = require(telo:WaitForChild("TeloPodesavanja")) :: any
local H = require(telo:WaitForChild("HororStilovi")) :: any
local LP = Players.LocalPlayer
local ATR_PAKET: string = P.ATRIBUT_PAKETA or "PaketHoda"

local gui = Instance.new("ScreenGui")
gui.Name = "BiracHoda"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50

local okvir = Instance.new("ScrollingFrame")
okvir.Name = "Panel"
okvir.AnchorPoint = Vector2.new(1, 0.5)
okvir.Position = UDim2.new(1, -12, 0.5, 0)
okvir.Size = UDim2.new(0, 250, 0.9, 0)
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

local SIVA = Color3.fromRGB(45, 48, 55)
local CRVENA = Color3.fromRGB(150, 40, 40)
local PLAVA = Color3.fromRGB(35, 60, 90)

local redBroj = 0
local function sledeci(): number
	redBroj += 1
	return redBroj
end

local function natpis(tekst: string, velicina: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -8, 0, 22)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = velicina or 14
	l.TextColor3 = Color3.fromRGB(235, 235, 235)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = tekst
	l.LayoutOrder = sledeci()
	l.Parent = okvir
	return l
end

local function dugme(tekst: string, boja: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 26)
	b.BackgroundColor3 = boja or SIVA
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = Color3.fromRGB(235, 235, 235)
	b.Text = tekst
	b.LayoutOrder = sledeci()
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	b.Parent = okvir
	return b
end

-- vrednosti
local function vrednost(k: string): number
	local a = LP:GetAttribute(H.ATR_PREFIKS .. k)
	return type(a) == "number" and a or H.HOD[k]
end

local function ispisi()
	local delovi = {}
	for _, k in {"pogrb", "vrat", "rameNapred", "rameUnutra", "lakat", "lakatAnim", "zamahRuku", "drhtanje",
		"drhtanjeHz", "disanje", "disanjeHz", "ljuljanje", "sepanje", "trk"} do
		table.insert(delovi, string.format("%s = %s", k, tostring(vrednost(k))))
	end
	print("[Hod] M.HOD = {" .. table.concat(delovi, ", ") .. "}")
end

natpis("Player walk (F8)")

-- Poređenje: sloj uključen / isključen
local poredi = dugme("Compare: walk ON", CRVENA)
local function osveziPoredi()
	local iskljucen = LP:GetAttribute(H.ATR_UKLJUCEN) == false
	poredi.Text = iskljucen and "Compare: walk OFF (plain)" or "Compare: walk ON"
	poredi.BackgroundColor3 = iskljucen and SIVA or CRVENA
end
poredi.Activated:Connect(function()
	LP:SetAttribute(H.ATR_UKLJUCEN, LP:GetAttribute(H.ATR_UKLJUCEN) == false)
	osveziPoredi()
end)
osveziPoredi()

-- Klizači
local osvezivaci: {() -> ()} = {}
for _, kl in H.KLIZACI do
	local rd = Instance.new("Frame")
	rd.Size = UDim2.new(1, -8, 0, 26)
	rd.BackgroundTransparency = 1
	rd.LayoutOrder = sledeci()
	rd.Parent = okvir
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -62, 1, 0)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Gotham
	l.TextSize = 13
	l.TextColor3 = Color3.fromRGB(220, 220, 220)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = rd
	local function prikazi()
		local v = vrednost(kl.k)
		local izmenjeno = v ~= H.HOD[kl.k]
		l.Text = string.format("%s: %s%s", kl.ime, tostring(math.round(v * 10) / 10), kl.jed)
		l.TextColor3 = izmenjeno and Color3.fromRGB(255, 200, 120) or Color3.fromRGB(220, 220, 220)
	end
	table.insert(osvezivaci, prikazi)
	for j, zn in {-1, 1} do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(26, 24)
		b.Position = UDim2.new(1, -58 + (j - 1) * 30, 0, 1)
		b.BackgroundColor3 = SIVA
		b.BorderSizePixel = 0
		b.Font = Enum.Font.GothamBold
		b.TextSize = 16
		b.TextColor3 = Color3.fromRGB(230, 230, 230)
		b.Text = zn < 0 and "-" or "+"
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
		b.Parent = rd
		b.Activated:Connect(function()
			local novo = math.clamp(vrednost(kl.k) + zn * kl.korak, kl.min, kl.max)
			LP:SetAttribute(H.ATR_PREFIKS .. kl.k, math.round(novo * 100) / 100)
			if LP:GetAttribute(H.ATR_UKLJUCEN) == false then
				LP:SetAttribute(H.ATR_UKLJUCEN, true)
				osveziPoredi()
			end
			prikazi()
			ispisi()
		end)
	end
	prikazi()
end

local reset = dugme("Reset to saved values")
reset.Activated:Connect(function()
	for _, kl in H.KLIZACI do
		LP:SetAttribute(H.ATR_PREFIKS .. kl.k, nil)
	end
	for _, f in osvezivaci do f() end
	ispisi()
end)

-- Pogled: prvo / treće lice (dugme menja oba smera, zum točkićem ostaje u tom opsegu)
local stariMin, stariMax = LP.CameraMinZoomDistance, LP.CameraMaxZoomDistance
local pogledi = {"free", "3rd", "1st"}
local pogledBroj = 1
local pogled = dugme("View: free (mouse wheel)", PLAVA)
pogled.Activated:Connect(function()
	pogledBroj = pogledBroj % #pogledi + 1
	local p = pogledi[pogledBroj]
	if p == "3rd" then
		LP.CameraMaxZoomDistance = math.max(stariMax, 10)
		LP.CameraMinZoomDistance = 10
		pogled.Text = "View: 3rd person"
	elseif p == "1st" then
		LP.CameraMinZoomDistance = 0.5
		LP.CameraMaxZoomDistance = 0.5
		pogled.Text = "View: 1st person"
	else
		LP.CameraMinZoomDistance, LP.CameraMaxZoomDistance = stariMin, stariMax
		pogled.Text = "View: free (mouse wheel)"
	end
end)
natpis("1st person: while this panel is open the mouse is free so you can click. Press F8 to hide it and look around.", 11).Size = UDim2.new(1, -8, 0, 44)

-- U prvom licu Roblox zaključava miš u centar; vidljivo dugme sa Modal = true ga oslobađa dok je panel otvoren
local slobodanMis = Instance.new("TextButton")
slobodanMis.Name = "SlobodanMis"
slobodanMis.Modal = true
slobodanMis.BackgroundTransparency = 1
slobodanMis.Text = ""
slobodanMis.Size = UDim2.fromOffset(1, 1)
slobodanMis.Position = UDim2.fromOffset(0, 0)
slobodanMis.Parent = gui
okvir:GetPropertyChangedSignal("Visible"):Connect(function()
	slobodanMis.Visible = okvir.Visible
end)

-- Osnovna animacija ispod sloja (sklopljeno, za kasnije)
local imena: {string} = {}
for ime, paket in P.PAKETI do
	if type(paket) == "table" and paket.walk then table.insert(imena, ime) end
end
table.sort(imena)
local otvoreno = false
local paketiDugme = dugme("Base animation: " .. P.GLAVNI_PAKET .. "  (show)")
local paketDugmad: {[string]: TextButton} = {}
local function trenutniPaket(): string
	local a = LP:GetAttribute(ATR_PAKET)
	return (type(a) == "string" and P.PAKETI[a]) and a or P.GLAVNI_PAKET
end
local function osveziPakete()
	local t = trenutniPaket()
	paketiDugme.Text = "Base animation: " .. t .. (otvoreno and "  (hide)" or "  (show)")
	for ime, b in paketDugmad do
		b.Visible = otvoreno
		b.BackgroundColor3 = (ime == t) and CRVENA or SIVA
	end
end
for _, ime in imena do
	local b = dugme(ime)
	b.Font = Enum.Font.Gotham
	paketDugmad[ime] = b
	b.Activated:Connect(function()
		LP:SetAttribute(ATR_PAKET, ime)
		osveziPakete()
	end)
end
paketiDugme.Activated:Connect(function()
	otvoreno = not otvoreno
	osveziPakete()
end)
osveziPakete()

UserInputService.InputBegan:Connect(function(inp, obradjeno)
	if not obradjeno and inp.KeyCode == Enum.KeyCode.F8 then
		okvir.Visible = not okvir.Visible
	end
end)

gui.Parent = LP:WaitForChild("PlayerGui")
ispisi()
