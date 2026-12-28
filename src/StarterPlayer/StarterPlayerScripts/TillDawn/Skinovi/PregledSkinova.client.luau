--!strict
--[[
	PREGLED SKINOVA  (LocalScript) — SAMO U STUDIJU (Nikola 22.12.: "daj mi dugme da vidim sve skinove")

	Sakriveno od 28.12. (KonfigPrikaza.PREGLED_SKINOVA).
	Dugme "All skins" dole levo otvara panel sa svih 22 skina iz KonfigSkinova, po kompletima.
	Svaka kartica: retkost (boja), slot, ime i 3D model koji se okreće, ako je model u igri
	(ReplicatedStorage.TillDawn.Skinovi, ili ServerStorage.TillDawn.Skinovi preko PregledSkinova.server).
	Bez modela: kartica kaže "Not in game yet". Otisci i Listener čulo nisu 3D modeli, pa imaju opis.
	Klik na karticu = obuci skin (Nikola 22.12.): remote Skin_Probaj (Skinovi.server, samo Studio) postavi
	atribut igrača TD_Skin_<Slot>; ponovni klik skida. Listener telo se vidi dok si čuvar (u Play-u taster L).
	Tekst na panelu je engleski (pravilo projekta).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Prikaz = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("KonfigPrikaza"))
if not Prikaz.PREGLED_SKINOVA or not RunService:IsStudio() then
	return
end

local LP = Players.LocalPlayer
local folder = RS:WaitForChild("TillDawn"):WaitForChild("Skinovi")
local K = require(folder:WaitForChild("KonfigSkinova"))
folder:WaitForChild("PregledModeli", 10)
local probaj = folder:WaitForChild("Skin_Probaj", 10) :: RemoteEvent?

local POZADINA = Color3.fromRGB(18, 20, 25)
local KARTICA = Color3.fromRGB(32, 35, 42)
local DUGME = Color3.fromRGB(45, 48, 56)
local TEKST = Color3.fromRGB(220, 224, 232)
local SIVO = Color3.fromRGB(140, 145, 155)
local OBUCENO = Color3.fromRGB(120, 230, 140)

local function nadjiModel(id: string): Instance?
	-- PregledModeli prvi: tu je model za prikaz, a Skinovi.Otisci.<id> je 9 otisaka u nizu
	local pregled = folder:FindFirstChild("PregledModeli")
	local m = pregled and pregled:FindFirstChild(id)
	if m then
		return m
	end
	for _, d in folder:GetDescendants() do
		if d.Name == id and (d:IsA("Model") or d:IsA("BasePart") or d:IsA("Accessory")) then
			return d
		end
	end
	return nil
end

local function tekst(roditelj: Instance, t: string, velicina: number, boja: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamMedium
	l.TextSize = velicina
	l.TextColor3 = boja
	l.Text = t
	l.TextWrapped = true
	l.Size = UDim2.new(1, 0, 0, velicina + 4)
	l.Parent = roditelj
	return l
end

------------------------------------------------------------------ panel

local gui = Instance.new("ScreenGui")
gui.Name = "PregledSkinova"
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.IgnoreGuiInset = true

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.86, 0.84)
panel.BackgroundColor3 = POZADINA
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = gui
Instance.new("UICorner").Parent = panel

local naslov = tekst(panel, "All skins", 22, TEKST, Enum.Font.GothamBold)
naslov.Position = UDim2.fromOffset(16, 12)
naslov.Size = UDim2.new(1, -80, 0, 28)
naslov.TextXAlignment = Enum.TextXAlignment.Left

local uputstvo = tekst(
	panel,
	"Click a skin to wear it, click again to take it off. Listener skins show while you are The Listener (press L in Play).",
	13,
	SIVO
)
uputstvo.Position = UDim2.fromOffset(16, 40)
uputstvo.Size = UDim2.new(1, -80, 0, 18)
uputstvo.TextXAlignment = Enum.TextXAlignment.Left

local zatvori = Instance.new("TextButton")
zatvori.AnchorPoint = Vector2.new(1, 0)
zatvori.Position = UDim2.new(1, -12, 0, 12)
zatvori.Size = UDim2.fromOffset(32, 32)
zatvori.BackgroundColor3 = DUGME
zatvori.BorderSizePixel = 0
zatvori.Font = Enum.Font.GothamBold
zatvori.TextSize = 18
zatvori.TextColor3 = TEKST
zatvori.Text = "X"
zatvori.Parent = panel
Instance.new("UICorner").Parent = zatvori

local lista = Instance.new("ScrollingFrame")
lista.Position = UDim2.fromOffset(12, 64)
lista.Size = UDim2.new(1, -24, 1, -76)
lista.BackgroundTransparency = 1
lista.BorderSizePixel = 0
lista.ScrollBarThickness = 8
lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
lista.CanvasSize = UDim2.new()
lista.Parent = panel
local redLista = Instance.new("UIListLayout")
redLista.Padding = UDim.new(0, 10)
redLista.SortOrder = Enum.SortOrder.LayoutOrder
redLista.Parent = lista

------------------------------------------------------------------ kartice

type Okret = { model: Model, centar: Vector3, pocetni: CFrame, ugao: number }
local okreti: { Okret } = {}
local saModelom = 0

-- obeležavanje obučenih: po kartici okvir + natpis, osveži kad se promeni atribut TD_Skin_<Slot>
type Oznaka = { skin: K.Skin, okvir: UIStroke, natpis: TextLabel, boja: Color3 }
local oznake: { Oznaka } = {}

local function obuceno(skin: K.Skin): boolean
	return LP:GetAttribute("TD_Skin_" .. skin.slot) == skin.id
end

local function osveziOznake()
	for _, o in oznake do
		local da = obuceno(o.skin)
		o.okvir.Color = if da then OBUCENO else o.boja
		o.okvir.Thickness = if da then 4 else 2
		o.natpis.Visible = da
	end
end

local function ubaciModel(vp: ViewportFrame, izvor: Instance)
	local m: Model
	if izvor:IsA("Model") then
		m = izvor:Clone()
	else
		m = Instance.new("Model")
		local deo = izvor:Clone()
		deo.Parent = m
	end
	for _, d in m:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local svet = Instance.new("WorldModel")
	svet.Parent = vp
	m.Parent = svet
	local cf, velicina = m:GetBoundingBox()
	local r = math.max(velicina.X, velicina.Y, velicina.Z) * 0.5
	local kamera = Instance.new("Camera")
	kamera.FieldOfView = 40
	local daljina = r / math.tan(math.rad(20)) * 1.15
	kamera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, r * 0.35, daljina), cf.Position)
	kamera.Parent = vp
	vp.CurrentCamera = kamera
	table.insert(okreti, { model = m, centar = cf.Position, pocetni = m:GetPivot(), ugao = 0 })
end

local function kartica(roditelj: Instance, skin: K.Skin, red: number)
	local k = Instance.new("Frame")
	k.LayoutOrder = red
	k.BackgroundColor3 = KARTICA
	k.BorderSizePixel = 0
	k.Parent = roditelj
	Instance.new("UICorner").Parent = k
	local boja = K.BOJA_RETKOSTI[skin.retkost] or SIVO
	local okvir = Instance.new("UIStroke")
	okvir.Color = if skin.retkost == "Secret" then Color3.fromRGB(235, 235, 240) else boja
	okvir.Thickness = 2
	okvir.Parent = k

	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.fromOffset(6, 6)
	vp.Size = UDim2.new(1, -12, 0, 128)
	vp.BackgroundColor3 = Color3.fromRGB(12, 13, 17)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(150, 150, 160)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = k
	Instance.new("UICorner").Parent = vp

	local izvor = nadjiModel(skin.id)
	if izvor then
		saModelom += 1
		ubaciModel(vp, izvor)
	else
		local poruka = if skin.model
			then "Not in game yet"
			elseif skin.slot == "Otisci" then "Footprints in the snow\n(not in game yet)"
			else "Screen effect for The Listener\n(not in game yet)"
		local l = tekst(vp, poruka, 13, SIVO)
		l.Size = UDim2.fromScale(1, 1)
	end

	local traka = Instance.new("TextLabel")
	traka.Position = UDim2.fromOffset(6, 138)
	traka.Size = UDim2.new(1, -12, 0, 20)
	traka.BackgroundColor3 = boja
	traka.BorderSizePixel = 0
	traka.Font = Enum.Font.GothamBold
	traka.TextSize = 12
	traka.TextColor3 = if skin.retkost == "Secret" or skin.retkost == "Mythic" or skin.retkost == "Rare" or skin.retkost == "Epic"
		then Color3.new(1, 1, 1)
		else Color3.fromRGB(20, 20, 24)
	traka.Text = string.upper(skin.retkost) .. "  ·  " .. (K.IME_SLOTA[skin.slot] or skin.slot)
	traka.Parent = k
	Instance.new("UICorner").Parent = traka

	local ime = tekst(k, skin.ime, 15, TEKST, Enum.Font.GothamBold)
	ime.Position = UDim2.fromOffset(6, 162)
	ime.Size = UDim2.new(1, -12, 0, 36)

	local natpis = tekst(k, "WEARING", 12, Color3.fromRGB(15, 20, 15), Enum.Font.GothamBold)
	natpis.BackgroundTransparency = 0
	natpis.BackgroundColor3 = OBUCENO
	natpis.Position = UDim2.fromOffset(10, 10)
	natpis.Size = UDim2.fromOffset(70, 18)
	natpis.ZIndex = 3
	natpis.Visible = false
	Instance.new("UICorner").Parent = natpis

	local klik = Instance.new("TextButton")
	klik.BackgroundTransparency = 1
	klik.Text = ""
	klik.Size = UDim2.fromScale(1, 1)
	klik.ZIndex = 4
	klik.Parent = k
	klik.Activated:Connect(function()
		if probaj then
			probaj:FireServer(skin.slot, if obuceno(skin) then "" else skin.id)
		end
	end)

	table.insert(oznake, { skin = skin, okvir = okvir, natpis = natpis, boja = okvir.Color })
end

local redni = 0
for _, komplet in K.KOMPLETI do
	redni += 1
	local zaglavlje = tekst(lista, komplet.ime .. "   —   " .. komplet.biom, 17, TEKST, Enum.Font.GothamBold)
	zaglavlje.LayoutOrder = redni
	zaglavlje.TextXAlignment = Enum.TextXAlignment.Left
	zaglavlje.Size = UDim2.new(1, -8, 0, 24)

	redni += 1
	local mreza = Instance.new("Frame")
	mreza.LayoutOrder = redni
	mreza.BackgroundTransparency = 1
	mreza.Size = UDim2.new(1, -8, 0, 0)
	mreza.AutomaticSize = Enum.AutomaticSize.Y
	mreza.Parent = lista
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(170, 204)
	g.CellPadding = UDim2.fromOffset(10, 10)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = mreza

	local i = 0
	for _, skin in K.SKINOVI do
		if skin.komplet == komplet.id then
			i += 1
			kartica(mreza, skin, i)
		end
	end
end

for _, slot in { "Otisci", "Ranac", "Fenjer", "ListenerCulo", "ListenerTelo" } do
	LP:GetAttributeChangedSignal("TD_Skin_" .. slot):Connect(osveziOznake)
end
osveziOznake()

naslov.Text = ("All skins  ·  %d total  ·  %d with a model in game"):format(#K.SKINOVI, saModelom)

------------------------------------------------------------------ okretanje (samo dok je panel otvoren)

local veza: RBXScriptConnection? = nil
local function otvori(da: boolean)
	panel.Visible = da
	if da and not veza then
		veza = RunService.RenderStepped:Connect(function(dt: number)
			for _, o in okreti do
				o.ugao += dt * 0.6
				-- okret oko vertikalne ose kroz sredinu modela
				o.model:PivotTo(CFrame.new(o.centar) * CFrame.Angles(0, o.ugao, 0) * CFrame.new(-o.centar) * o.pocetni)
			end
		end)
	elseif not da and veza then
		veza:Disconnect()
		veza = nil
	end
end

------------------------------------------------------------------ dugme

local dugme = Instance.new("TextButton")
dugme.AnchorPoint = Vector2.new(0, 1)
dugme.Position = UDim2.new(0, 12, 1, -12)
dugme.Size = UDim2.fromOffset(150, 30)
dugme.BackgroundColor3 = DUGME
dugme.BorderSizePixel = 0
dugme.Font = Enum.Font.GothamBold
dugme.TextSize = 14
dugme.TextColor3 = Color3.new(1, 1, 1)
dugme.Text = "All skins"
dugme.Parent = gui
Instance.new("UICorner").Parent = dugme

dugme.Activated:Connect(function()
	otvori(not panel.Visible)
end)
zatvori.Activated:Connect(function()
	otvori(false)
end)

gui.Parent = LP:WaitForChild("PlayerGui")
