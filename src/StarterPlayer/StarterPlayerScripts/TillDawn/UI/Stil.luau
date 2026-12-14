--!strict
--[[
	STIL  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — boje, fontovi i pomoćne funkcije za ceo Till Dawn UI

	Sve veličine su u pikselima za ekran čija je KRAĆA strana ~500 px; UIScale (Stil.skala) ih
	prilagođava telefonu (Xiaomi 13 Lite ~390 u landscape-u) i PC-u.
]]

local S = {}

-- Boje: hladna noć, topao fenjer. Bez jarkih "tycoon" boja.
S.BOJE = {
	pozadina = Color3.fromRGB(12, 14, 18),
	pozadina2 = Color3.fromRGB(24, 27, 34),
	ivica = Color3.fromRGB(70, 76, 88),
	tekst = Color3.fromRGB(232, 228, 218),
	tekstSlab = Color3.fromRGB(150, 150, 150),
	pare = Color3.fromRGB(255, 214, 120),
	fenjer = Color3.fromRGB(255, 180, 90),
	dan = Color3.fromRGB(205, 220, 235),
	sumrak = Color3.fromRGB(255, 140, 80),
	noc = Color3.fromRGB(150, 170, 255),
	opasnost = Color3.fromRGB(220, 60, 60),
	keep = Color3.fromRGB(110, 200, 140),
	sell = Color3.fromRGB(255, 200, 90),
}

-- Boja okvira po vrsti poruke (Remotes.VRSTE_PORUKA)
S.BOJA_PORUKE = {
	Info = Color3.fromRGB(200, 200, 200),
	Upozorenje = Color3.fromRGB(255, 120, 70),
	Server = Color3.fromRGB(150, 170, 255),
	Nagrada = Color3.fromRGB(255, 210, 90),
} :: { [string]: Color3 }

S.FONT_NASLOV = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Regular)
S.FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
S.FONT_JAK = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

S.KRUG = UDim.new(0, 10)

function S.napravi(klasa: string, osobine: { [string]: any }, roditelj: Instance?): any
	local o = Instance.new(klasa)
	for k, v in osobine do
		(o :: any)[k] = v
	end
	if roditelj then
		o.Parent = roditelj
	end
	return o
end

function S.uglovi(o: Instance, r: UDim?)
	S.napravi("UICorner", { CornerRadius = r or S.KRUG }, o)
end

function S.ivica(o: Instance, boja: Color3?, debljina: number?, providnost: number?): UIStroke
	return S.napravi("UIStroke", {
		Color = boja or S.BOJE.ivica,
		Thickness = debljina or 1.5,
		Transparency = providnost or 0.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, o)
end

function S.tekst(osobine: { [string]: any }, roditelj: Instance?): TextLabel
	local t = S.napravi("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = S.FONT,
		TextColor3 = S.BOJE.tekst,
		TextScaled = false,
		TextSize = 18,
		TextWrapped = true,
	}, nil)
	for k, v in osobine do
		(t :: any)[k] = v
	end
	t.Parent = roditelj
	return t
end

-- Tamna "ploča" sa zaobljenim uglovima i tankim okvirom
function S.ploca(osobine: { [string]: any }, roditelj: Instance?): Frame
	local f = S.napravi("Frame", {
		BackgroundColor3 = S.BOJE.pozadina,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, nil)
	for k, v in osobine do
		(f :: any)[k] = v
	end
	S.uglovi(f)
	S.ivica(f)
	f.Parent = roditelj
	return f
end

function S.dugme(osobine: { [string]: any }, roditelj: Instance?): TextButton
	local b = S.napravi("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = S.BOJE.pozadina2,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		FontFace = S.FONT_JAK,
		TextColor3 = S.BOJE.tekst,
		TextSize = 20,
	}, nil)
	for k, v in osobine do
		(b :: any)[k] = v
	end
	S.uglovi(b)
	S.ivica(b)
	b.Parent = roditelj
	return b
end

function S.bojaRetkosti(boja: { number }): Color3
	return Color3.fromRGB(boja[1], boja[2], boja[3])
end

-- Tajna retkost je skoro crna: za tekst na tamnoj pozadini treba svetla verzija.
function S.bojaRetkostiTekst(boja: { number }): Color3
	local c = S.bojaRetkosti(boja)
	local _, _, v = c:ToHSV()
	if v < 0.3 then
		return Color3.fromRGB(205, 195, 230)
	end
	return c
end

-- UIScale prema ekranu (kraća strana / 500), granice 0.72..1.35
function S.skala(velicina: Vector2): number
	local kraca = math.min(velicina.X, velicina.Y)
	return math.clamp(kraca / 500, 0.72, 1.35)
end

-- UIScale na jednom elementu (skalira ga oko njegove AnchorPoint), prati promenu veličine ekrana.
-- Ne stavlja se na ScreenGui, jer bi tada i prozori zadati u procentima ekrana bili manji.
local skale: { UIScale } = setmetatable({}, { __mode = "v" }) :: any
local vezano = false
local function trenutna(): number
	local k = workspace.CurrentCamera
	return S.skala(if k then k.ViewportSize else Vector2.new(800, 500))
end
function S.dodajSkalu(o: Instance): UIScale
	local u = S.napravi("UIScale", { Scale = trenutna() }, o) :: UIScale
	table.insert(skale, u)
	if not vezano and workspace.CurrentCamera then
		vezano = true
		local kamera = workspace.CurrentCamera :: Camera
		kamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			local v = trenutna()
			for _, x in skale do
				if x.Parent then
					x.Scale = v
				end
			end
		end)
	end
	return u
end

return S
