--!strict
--[[
	PROBA FONTOVA  (LocalScript "ProbaFontova" u StarterPlayerScripts.TillDawn.UI)

	Sitno dugme "Aa" dole levo otvara listu fontova. Klik odmah menja font u celom UI-ju, posebno naslove
	("Titles", sada Fondamento) i običan tekst ("Text", sada BuilderSans). Ništa se ne čuva: kad se font izabere,
	upiše se u Stil.FONT_NASLOV / FONT / FONT_JAK. Vidi je samo Studio i vlasnik igre (KonfigPrikaza.FONTOVI).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Prikaz = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("KonfigPrikaza"))
local Stil = require(script.Parent:WaitForChild("Stil"))

local LP = Players.LocalPlayer
local vlasnik = game.CreatorType == Enum.CreatorType.User and game.CreatorId == LP.UserId
if not Prikaz.FONTOVI or not (RunService:IsStudio() or vlasnik) then
	return
end

-- imena fajlova u rbxasset://fonts/families
local FONTOVI = {
	"Fondamento", "GrenzeGotisch", "Creepster", "FredokaOne", "LuckiestGuy", "Bangers", "Kalam", "AmaticSC", "SpecialElite",
	"PermanentMarker", "PatrickHand", "IndieFlower", "Balthazar", "Merriweather", "DenkOne", "Nunito", "BuilderSans",
}

type Slot = "Titles" | "Text"
local izbor: { [Slot]: string } = {}
local prvobitni: { [Instance]: Font } = setmetatable({}, { __mode = "k" }) :: any
local PG = LP:WaitForChild("PlayerGui")

local function porodica(ime: string): string
	return "rbxasset://fonts/families/" .. ime .. ".json"
end

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Fontovi",
	DisplayOrder = 90,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PG) :: ScreenGui

------------------------------------------------------------------ menjanje fonta

local function primeni(o: Instance)
	if not (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) or o:IsDescendantOf(gui) then
		return
	end
	local t = o :: TextLabel
	local pre = prvobitni[o]
	if not pre then
		pre = t.FontFace
		prvobitni[o] = pre
	end
	local slot: Slot = if pre.Family == Stil.FONT_NASLOV.Family then "Titles" else "Text"
	local ime = izbor[slot]
	t.FontFace = if ime then Font.new(porodica(ime), pre.Weight, pre.Style) else pre
end

-- UI igrača i natpisi iznad jela na placu
local function koreni(): { Instance }
	local k: { Instance } = { PG }
	local jele = workspace:FindFirstChild("TD_JeleNaPlacu")
	if jele then
		table.insert(k, jele)
	end
	return k
end

local vezano: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function primeniSve()
	for _, k in koreni() do
		if not vezano[k] then
			vezano[k] = true
			k.DescendantAdded:Connect(function(o)
				-- posle koda koji pravi natpis, da se uhvati njegov font
				task.defer(primeni, o)
			end)
		end
		for _, o in k:GetDescendants() do
			primeni(o)
		end
	end
end

------------------------------------------------------------------ prozor

local otvori = Stil.dugme({
	Name = "Otvori",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 8, 1, -34),
	Size = UDim2.fromOffset(44, 32),
	Text = "Aa",
	TextSize = 18,
}, gui)
local VEL = Vector2.new(330, 420)
local panel = Stil.ploca({
	Name = "Panel",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -10, 0.5, 0),
	Size = UDim2.fromOffset(VEL.X, VEL.Y),
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
}, gui)
Stil.dodajSkalu(panel, VEL)

local slotSad: Slot = "Titles"
local tabovi: { [Slot]: TextButton } = {}
local redovi: { [string]: UIStroke } = {}
local natpis = Stil.tekst({
	Position = UDim2.fromOffset(12, 52),
	Size = UDim2.new(1, -24, 0, 22),
	TextSize = 14,
	TextWrapped = false,
	TextXAlignment = Enum.TextXAlignment.Left,
}, panel)

local function osvezi()
	for s, t in tabovi do
		t.BackgroundColor3 = if s == slotSad then Color3.fromRGB(46, 92, 62) else Stil.BOJE.pozadina2
	end
	for ime, ivica in redovi do
		local da = izbor[slotSad] == ime
		ivica.Color = if da then Stil.BOJE.fenjer else Stil.BOJE.ivica
		ivica.Thickness = if da then 3 else 1.5
	end
	natpis.Text = ("Titles: %s   Text: %s"):format(izbor.Titles or "default", izbor.Text or "default")
end

for i, s in { "Titles", "Text" } :: { Slot } do
	local t = Stil.dugme({
		Position = UDim2.fromOffset(12 + (i - 1) * 96, 10),
		Size = UDim2.fromOffset(90, 38),
		Text = s,
		TextSize = 17,
	}, panel)
	t.Activated:Connect(function()
		slotSad = s
		osvezi()
	end)
	tabovi[s] = t
end
local vrati = Stil.dugme({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 10),
	Size = UDim2.fromOffset(90, 38),
	Text = "Reset",
	TextSize = 17,
}, panel)
vrati.Activated:Connect(function()
	table.clear(izbor)
	primeniSve()
	osvezi()
end)

local lista = Stil.napravi("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 80),
	Size = UDim2.new(1, -20, 1, -90),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.Y,
}, panel) :: ScrollingFrame
Stil.napravi("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, lista)
Stil.napravi("UIPadding", {
	PaddingLeft = UDim.new(0, 3),
	PaddingRight = UDim.new(0, 12),
	PaddingTop = UDim.new(0, 3),
	PaddingBottom = UDim.new(0, 3),
}, lista)
for i, ime in FONTOVI do
	local d = Stil.dugme({
		Name = ime,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, 52),
		Text = "",
	}, lista)
	Stil.tekst({
		Position = UDim2.fromOffset(10, 2),
		Size = UDim2.new(1, -20, 0, 32),
		FontFace = Font.new(porodica(ime)),
		TextSize = 25,
		TextWrapped = false,
		Text = "Night falls in 1:23",
	}, d)
	Stil.tekst({
		Position = UDim2.fromOffset(10, 33),
		Size = UDim2.new(1, -20, 0, 16),
		TextSize = 12,
		TextColor3 = Stil.BOJE.tekstSlab,
		Text = ime,
	}, d)
	redovi[ime] = d:FindFirstChildOfClass("UIStroke") :: UIStroke
	d.Activated:Connect(function()
		izbor[slotSad] = ime
		primeniSve()
		osvezi()
	end)
end
osvezi()

otvori.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
