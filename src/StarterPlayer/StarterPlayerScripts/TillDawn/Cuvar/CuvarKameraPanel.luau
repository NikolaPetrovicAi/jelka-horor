--!strict
--[[
	PANEL KAMERE ČUVARA  (ModuleScript, klijent, samo Studio i vlasnik igre)

	Dok si The Listener, desno stoji dugme "Listener camera" (i taster V, jer je u prvom licu miš zaključan).
	Klizači uživo menjaju KonfigCuvara.KAMERA. Vrednosti se vide kao tekst na dnu: kopiraj ih i pošalji
	Claude-u da postanu stalne; nalepljen tekst (pa Enter) ih vraća. Važe do kraja Play-a.

	Panel.pokazi(da) / Panel.otvoren() -> boolean  (dok je otvoren, levi klik ne hvata)
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local igrac = Players.LocalPlayer
local KAM = K.KAMERA :: { [string]: number }

-- ključ, natpis, min, max, korak
local KLIZACI: { { any } } = {
	{ "VISINA", "Eye height", -4, 3, 0.1 },
	{ "NAPRED", "Eyes forward", 0.3, 3, 0.1 },
	{ "FOV", "Wider view", -15, 25, 1 },
	{ "NAGIB", "Turn tilt", 0, 15, 0.5 },
	{ "FOV_OKRET", "Turn zoom", 0, 15, 0.5 },
	{ "PUN", "Turn speed for full tilt", 100, 700, 10 },
	{ "OPRUGA", "Tilt speed", 2, 20, 0.5 },
	{ "PRIGUSENJE", "Tilt smoothness", 0.3, 1.5, 0.05 },
	{ "VRAT", "Neck swing", 0, 2, 0.05 },
	{ "VRAT_KASNI", "Neck delay", 0.02, 0.5, 0.01 },
	{ "GLAVA_LJULJA", "Head movement", 0, 1.5, 0.05 },
	{ "KORAK", "Step weight", 0, 1, 0.02 },
	{ "KORAK_NAGIB", "Step sway", 0, 4, 0.1 },
	{ "DAH", "Breathing", 0, 0.4, 0.01 },
	{ "DAH_NAGIB", "Breathing tilt", 0, 3, 0.1 },
	{ "TRZAJ", "Twitch to sounds", 0, 8, 0.2 },
}

local S = {}
local smeRad = RunService:IsStudio()
	or (game.CreatorType == Enum.CreatorType.User and igrac.UserId == game.CreatorId)
local gui: ScreenGui? = nil
local panel: Frame? = nil
local osvezi: { () -> () } = {}

local TEKST = Color3.fromRGB(228, 232, 236)
local TAMNA = Color3.fromRGB(18, 22, 26)

local function napravi(klasa: string, osobine: { [string]: any }, roditelj: Instance): any
	local o = Instance.new(klasa) :: any
	for k, v in osobine do
		o[k] = v
	end
	o.Parent = roditelj
	return o
end

local function dugme(roditelj: Instance, tekst: string, osobine: { [string]: any }): TextButton
	local b = napravi("TextButton", {
		Text = tekst,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = TEKST,
		BackgroundColor3 = Color3.fromRGB(40, 46, 52),
		BorderSizePixel = 0,
	}, roditelj)
	for k, v in osobine do
		b[k] = v
	end
	napravi("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
	return b
end

local function kaoTekst(): string
	local d = {}
	for _, k in KLIZACI do
		table.insert(d, ("%s=%g"):format(k[1], math.round(KAM[k[1]] * 1000) / 1000))
	end
	return table.concat(d, " ")
end

local function sve()
	for _, f in osvezi do
		f()
	end
end

local function izTeksta(t: string)
	for kljuc, broj in string.gmatch(t, "([%u_]+)%s*=%s*(%-?[%d%.]+)") do
		local v = tonumber(broj)
		for _, k in KLIZACI do
			if k[1] == kljuc and v then
				KAM[kljuc] = math.clamp(v, k[3], k[4])
			end
		end
	end
	sve()
end

local vuce: ((x: number) -> ())? = nil

local function klizac(roditelj: Instance, k: { any }, red: number)
	local kljuc, naziv, min, max, korak = k[1], k[2], k[3], k[4], k[5]
	local r = napravi("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 36), LayoutOrder = red }, roditelj)
	local natpis = napravi("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = TEKST,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, r)
	local hvat = napravi("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.new(1, 0, 0, 20),
	}, r)
	local traka = napravi("Frame", {
		BackgroundColor3 = Color3.fromRGB(55, 62, 70),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 6),
	}, hvat)
	local rucka = napravi("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(14, 14),
	}, traka)
	napravi("UICorner", { CornerRadius = UDim.new(1, 0) }, rucka)
	local function prikazi()
		natpis.Text = ("%s:  %g"):format(naziv, math.round(KAM[kljuc] * 100) / 100)
		rucka.Position = UDim2.fromScale(math.clamp((KAM[kljuc] - min) / (max - min), 0, 1), 0.5)
	end
	table.insert(osvezi, prikazi)
	local function postavi(x: number)
		local a = math.clamp((x - traka.AbsolutePosition.X) / math.max(traka.AbsoluteSize.X, 1), 0, 1)
		KAM[kljuc] = math.clamp(math.round((min + (max - min) * a) / korak) * korak, min, max)
		sve()
	end
	hvat.InputBegan:Connect(function(u: InputObject)
		if u.UserInputType == Enum.UserInputType.MouseButton1 or u.UserInputType == Enum.UserInputType.Touch then
			vuce = postavi
			postavi(u.Position.X)
		end
	end)
end

local function otvori(da: boolean)
	if panel then
		panel.Visible = da
		vuce = nil
		sve()
	end
end

local function izgradi()
	local pocetne = table.clone(KAM)
	local g = napravi("ScreenGui", {
		Name = "TillDawn_KameraCuvara",
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 60,
		ResetOnSpawn = false,
		Enabled = false,
	}, igrac:WaitForChild("PlayerGui"))
	gui = g
	local glavno = dugme(g, "Listener camera (V)", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.36, 0),
		Size = UDim2.fromOffset(160, 34),
	})
	local p = napravi("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -176, 0.5, 0),
		Size = UDim2.new(0, 270, 0.8, 0),
		BackgroundColor3 = TAMNA,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Visible = false,
	}, g)
	panel = p
	napravi("UICorner", { CornerRadius = UDim.new(0, 10) }, p)
	-- Modal: dok je panel otvoren, miš je slobodan i u prvom licu (kamera se tada okreće desnim klikom)
	napravi("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Modal = true, ZIndex = 0 }, p)
	local lista = napravi("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -20, 1, -112),
		CanvasSize = UDim2.fromOffset(0, #KLIZACI * 40),
		ScrollBarThickness = 5,
	}, p)
	napravi("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, lista)
	for i, k in KLIZACI do
		klizac(lista, k, i)
	end
	local polje: TextBox = napravi("TextBox", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -46),
		Size = UDim2.new(1, -20, 0, 48),
		BackgroundColor3 = Color3.fromRGB(30, 35, 40),
		BorderSizePixel = 0,
		Font = Enum.Font.Code,
		TextSize = 11,
		TextColor3 = TEKST,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
	}, p)
	table.insert(osvezi, function()
		if not polje:IsFocused() then
			polje.Text = kaoTekst()
		end
	end)
	polje.FocusLost:Connect(function(enter)
		if enter then
			izTeksta(polje.Text)
		else
			sve()
		end
	end)
	dugme(p, "Reset", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -8), Size = UDim2.new(0.5, -14, 0, 30) }).Activated:Connect(function()
		for k, v in pocetne do
			KAM[k] = v
		end
		sve()
	end)
	dugme(p, "Close (V)", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8), Size = UDim2.new(0.5, -14, 0, 30) }).Activated:Connect(function()
		otvori(false)
	end)
	glavno.Activated:Connect(function()
		otvori(not p.Visible)
	end)
	UIS.InputBegan:Connect(function(u, obradjen)
		if u.KeyCode == Enum.KeyCode.V and not obradjen and g.Enabled and not UIS:GetFocusedTextBox() then
			otvori(not p.Visible)
		end
	end)
	UIS.InputChanged:Connect(function(u)
		if vuce and (u.UserInputType == Enum.UserInputType.MouseMovement or u.UserInputType == Enum.UserInputType.Touch) then
			vuce(u.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(u)
		if u.UserInputType == Enum.UserInputType.MouseButton1 or u.UserInputType == Enum.UserInputType.Touch then
			vuce = nil
		end
	end)
end

function S.pokazi(da: boolean)
	if not smeRad then
		return
	end
	if not gui then
		if not da then
			return
		end
		izgradi()
	end
	(gui :: ScreenGui).Enabled = da
	if not da then
		otvori(false)
	end
end

function S.otvoren(): boolean
	return panel ~= nil and panel.Visible
end

return S
