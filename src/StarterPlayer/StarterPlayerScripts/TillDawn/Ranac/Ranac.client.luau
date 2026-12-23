--!strict
--[[
	RANAC – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Ranac)

	  - Levo na ekranu dok si tragač u šumi: "Trees 1/3" i po jedno polje za svaku jelu (boja i slovo vrste).
	  - Posle runde, kad si opet na placu: prozor sa jelama koje si doneo, dugmad "Open" i "Merge".
	Jele su tad već u rancu (server, tema Ranac); prozor ništa ne dodeljuje, samo pokazuje.
	Podaci: atributi igrača TD_RundaJele, TD_RundaMax i remote Ranac_Nagrada(jele, razlog, nijeStalo).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local Tipovi = require(TD:WaitForChild("Osnova"):WaitForChild("Tipovi"))
local K = require(TD:WaitForChild("Ranac"):WaitForChild("KonfigRanca"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local ModelJele = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("ModelJele"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Skripte = script.Parent.Parent
local Stil = require(Skripte:WaitForChild("UI"):WaitForChild("Stil"))
local Hud = require(Skripte:WaitForChild("UI"):WaitForChild("Hud"))
local Prozori = require(Skripte:WaitForChild("Plac"):WaitForChild("PlacProzori"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local IME = "Ranac" -- UIDogadjaji.OtvorenProzor
local SLOVO = { Tragac = "S", Cuvar = "L", Skin = "W" } :: { [string]: string } -- prvo slovo engleskog imena jele

------------------------------------------------------------------ levo: "Trees 1/3"
while not Hud.levo do
	task.wait(0.2)
end
local panel = Stil.ploca({
	Name = "Torba",
	LayoutOrder = 6,
	Size = UDim2.fromOffset(150, 74),
	Visible = false,
}, Hud.levo)
local broj = Stil.tekst({
	Position = UDim2.fromOffset(12, 4),
	Size = UDim2.new(1, -20, 0, 24),
	FontFace = Stil.FONT_JAK,
	TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
local polja: { TextLabel } = {}
for i = 1, K.PO_RUNDI do
	local p = Stil.tekst({
		Position = UDim2.fromOffset(12 + (i - 1) * 42, 32),
		Size = UDim2.fromOffset(36, 34),
		BackgroundTransparency = 0.4,
		BackgroundColor3 = B.pozadina2,
		FontFace = Stil.FONT_JAK,
		TextSize = 20,
	}, panel)
	Stil.uglovi(p, UDim.new(0, 6))
	Stil.ivica(p)
	polja[i] = p
end

local function osveziTorbu()
	local vidi = RK.uloga() == "Tragac" and (RK.faza() == "Noc" or RK.faza() == "Svitanje")
	panel.Visible = vidi
	if not vidi then
		return
	end
	local tekst = LP:GetAttribute("TD_RundaJele")
	local vrste = if type(tekst) == "string" and tekst ~= "" then string.split(tekst, ",") else {}
	local max = LP:GetAttribute("TD_RundaMax")
	local m = if type(max) == "number" then max else K.PO_RUNDI
	broj.Text = if m == 0 then "Backpack full" else ("Trees %d/%d"):format(#vrste, m)
	broj.TextColor3 = if #vrste >= m then B.fenjer else B.tekst
	for i, p in polja do
		local v = vrste[i]
		p.Visible = i <= m
		p.Text = if v then SLOVO[v] or "?" else ""
		p.BackgroundColor3 = if v then KO.BOJA_JELE[v] or B.fenjer else B.pozadina2
		p.BackgroundTransparency = if v then 0 else 0.4
		p.TextColor3 = B.pozadina
	end
end

------------------------------------------------------------------ prozor posle runde
local SIRINA, VISINA = 470, 290
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Ranac",
	DisplayOrder = 38,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LP:WaitForChild("PlayerGui")) :: ScreenGui
local prozor = Stil.ploca({
	Name = "Nagrada",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(SIRINA, VISINA),
	BackgroundTransparency = 0.06,
	Active = true,
	Visible = false,
}, gui)
Stil.dodajSkalu(prozor, Vector2.new(SIRINA, VISINA))
local naslov = Stil.tekst({
	Position = UDim2.fromOffset(50, 8),
	Size = UDim2.new(1, -100, 0, 34),
	FontFace = Stil.FONT_NASLOV,
	TextSize = 26,
	TextWrapped = false,
}, prozor)
local podnaslov = Stil.tekst({
	Position = UDim2.fromOffset(16, 42),
	Size = UDim2.new(1, -32, 0, 22),
	TextSize = 16,
	TextColor3 = B.tekstSlab,
}, prozor)
local zatvoriDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(40, 36),
	Text = "X",
}, prozor)
local red = Stil.napravi("Frame", {
	Position = UDim2.fromOffset(12, 70),
	Size = UDim2.new(1, -24, 0, 152),
	BackgroundTransparency = 1,
}, prozor) :: Frame
Stil.napravi("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, red)
local otvoriDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(0.5, -5, 1, -12),
	Size = UDim2.fromOffset(170, 44),
	BackgroundColor3 = Color3.fromRGB(46, 92, 62),
	Text = "Open",
}, prozor)
local spojiDugme = Stil.dugme({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0.5, 5, 1, -12),
	Size = UDim2.fromOffset(170, 44),
	Text = "Merge",
}, prozor)

local prikaz = 0 -- redni broj otvaranja, da stari tajmer ne zatvori novi prozor
local function zatvori(javi: boolean)
	if not prozor.Visible then
		return
	end
	prozor.Visible = false
	prikaz += 1
	for _, d in red:GetChildren() do
		if d:IsA("GuiObject") then
			d:Destroy()
		end
	end
	if javi then
		UIDogadjaji.OtvorenProzor:Fire(nil)
	end
end

local function kartica(i: number, jela: Tipovi.Jela)
	local f = Stil.ploca({ LayoutOrder = i, Size = UDim2.fromOffset(140, 150), BackgroundTransparency = 0.5 }, red)
	local vp = Stil.napravi("ViewportFrame", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -52),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 150, 165),
		LightColor = Color3.fromRGB(255, 244, 225),
		LightDirection = Vector3.new(-0.5, -1, -0.6),
	}, f) :: ViewportFrame
	local m = ModelJele.napravi(jela.biom, jela.vrsta, jela.nivo)
	m.Parent = vp
	local cf, vel = m:GetBoundingBox()
	local kamera = Instance.new("Camera")
	kamera.FieldOfView = 35
	kamera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.35, 0.18, -1).Unit * math.max(vel.X, vel.Y, vel.Z) * 1.9, cf.Position)
	kamera.Parent = vp
	vp.CurrentCamera = kamera
	Stil.tekst({
		Position = UDim2.new(0, 4, 1, -46),
		Size = UDim2.new(1, -8, 0, 22),
		FontFace = Stil.FONT_JAK,
		TextSize = 16,
		TextWrapped = false,
		TextColor3 = KO.BOJA_JELE[jela.vrsta] or B.tekst,
		Text = KO.IME_JELE[jela.vrsta] or "Cursed tree",
	}, f)
	Stil.tekst({
		Position = UDim2.new(0, 4, 1, -25),
		Size = UDim2.new(1, -8, 0, 18),
		TextSize = 14,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = B.tekstSlab,
		Text = ("Lv %d  %s"):format(jela.nivo, (Biomi.IMENA_EN :: any)[jela.biom] or jela.biom),
	}, f)
end

local NASLOVI = { Zora = "You made it till dawn", Ispao = "You kept your trees", Cuvar = "The Listener's share" } :: { [string]: string }

local function pokazi(jele: { Tipovi.Jela }, razlog: string, nijeStalo: number)
	zatvori(false)
	naslov.Text = NASLOVI[razlog] or "Your trees"
	podnaslov.Text = if nijeStalo > 0
		then ("Your backpack is full. %d left behind."):format(nijeStalo)
		else "They are in your backpack."
	podnaslov.TextColor3 = if nijeStalo > 0 then B.fenjer else B.tekstSlab
	for i, j in jele do
		kartica(i, j)
	end
	prozor.Visible = true
	prikaz += 1
	local moj = prikaz
	UIDogadjaji.OtvorenProzor:Fire(IME)
	task.delay(K.NAGRADA_SEKUNDI, function()
		if moj == prikaz then
			zatvori(true)
		end
	end)
end

zatvoriDugme.Activated:Connect(function()
	zatvori(true)
end)
otvoriDugme.Activated:Connect(function()
	zatvori(true)
	UIDogadjaji.TraziProzor:Fire("Otvaranje")
end)
spojiDugme.Activated:Connect(function()
	zatvori(true)
	Prozori.gaj(nil)
end)
UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	if ime ~= nil and ime ~= IME then
		zatvori(false)
	end
end)

local ceka = 0
Remotes.dogadjaj("Ranac_Nagrada").OnClientEvent:Connect(function(jele: any, razlog: any, nijeStalo: any)
	if type(jele) ~= "table" or type(razlog) ~= "string" then
		return
	end
	ceka += 1
	local moj = ceka
	-- stiže još u šumi (ekran pobede, zatamnjenje): sačekaj da igrač bude na placu
	repeat
		task.wait(0.3)
	until moj ~= ceka or (not RK.uRundi() and LP:GetAttribute("TD_Uhvacen") ~= true)
	task.wait(1.5)
	if moj == ceka and not RK.uRundi() then
		pokazi(jele, razlog, if type(nijeStalo) == "number" then nijeStalo else 0)
	end
end)

------------------------------------------------------------------ veze
local function promena()
	osveziTorbu()
	if RK.uRundi() then
		zatvori(true)
	end
end
for _, ime in { "TD_RundaJele", "TD_RundaMax", "TD_Uloga" } do
	LP:GetAttributeChangedSignal(ime):Connect(promena)
end
RK.Promena:Connect(function(ime: any)
	if ime == "TD_Runda_Faza" then
		promena()
	end
end)
promena()
