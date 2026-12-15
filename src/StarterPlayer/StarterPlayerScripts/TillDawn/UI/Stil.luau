--!strict
--[[
	STIL  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — boje, fontovi i pomoćne funkcije za ceo Till Dawn UI

	Sve veličine su u pikselima za ekran čija je KRAĆA strana ~500 px; UIScale (Stil.skala) ih
	prilagođava telefonu (Xiaomi 13 Lite ~390 u landscape-u) i PC-u.
]]

local RS = game:GetService("ReplicatedStorage")
local Signal = require(RS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("Signal"))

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

-- Koliko je sav UI (slova i okviri oko njih) veći od osnovnih brojeva u kodu. OVO JE BROJ ZA PODEŠAVANJE.
-- Nikola 15.12.: prvo "duplo" (2), pa "ipak smanji" -> 1.5. Tačnu vrednost bira klizačem "Text size"
-- u UI demo panelu (Studio), pa se upiše ovde. 15.12. Nikola izabrao 1.1.
S.UVECANJE = 1.1
S.UVECANJE_MIN = 0.5
S.UVECANJE_MAX = 3

local uvecanje = S.UVECANJE
S.Promenjeno = Signal.novi() -- (uvecanje) kad se promeni veličina UI-ja ili ekrana

function S.uvecanje(): number
	return uvecanje
end

local function ekran(): Vector2
	local k = workspace.CurrentCamera
	return if k then k.ViewportSize else Vector2.new(800, 500)
end

-- Ukupan faktor za elemente čije su veličine zadate direktno (bez UIScale): skala ekrana * uvećanje.
function S.faktor(): number
	return S.skala(ekran()) * uvecanje
end

-- UIScale na jednom elementu (skalira ga oko njegove AnchorPoint), prati promenu veličine ekrana.
-- Ne stavlja se na ScreenGui, jer bi tada i prozori zadati u procentima ekrana bili manji.
-- osnova: veličina elementa pre skaliranja; ako je data, skala se smanji da element stane na ekran (94%).
-- bezUvecanja: samo skala ekrana, bez uvećanja (npr. demo panel u Studiju).
type Unos = { u: UIScale, osnova: Vector2?, bezUvecanja: boolean }
local skale: { Unos } = {}
local vezano = false
local function izracunaj(x: Unos): number
	local e = ekran()
	local v = S.skala(e) * (if x.bezUvecanja then 1 else uvecanje)
	local o = x.osnova
	if o and o.X > 0 and o.Y > 0 then
		v = math.min(v, e.X * 0.94 / o.X, e.Y * 0.94 / o.Y)
	end
	return v
end
function S.dodajSkalu(o: Instance, osnova: Vector2?, bezUvecanja: boolean?): UIScale
	local u = S.napravi("UIScale", {}, o) :: UIScale
	local x: Unos = { u = u, osnova = osnova, bezUvecanja = bezUvecanja == true }
	u.Scale = izracunaj(x)
	table.insert(skale, x)
	if not vezano and workspace.CurrentCamera then
		vezano = true
		local kamera = workspace.CurrentCamera :: Camera
		kamera:GetPropertyChangedSignal("ViewportSize"):Connect(S.osveziSve)
	end
	return u
end

function S.osveziSve()
	for i = #skale, 1, -1 do
		local y = skale[i]
		if y.u.Parent then
			y.u.Scale = izracunaj(y)
		else
			table.remove(skale, i)
		end
	end
	S.Promenjeno:Fire(uvecanje)
end

-- Menja veličinu celog UI-ja uživo (klizač u Studiju). Zaokružuje na 0.05.
function S.postaviUvecanje(v: number)
	if v ~= v then
		return
	end
	v = math.clamp(math.floor(v * 20 + 0.5) / 20, S.UVECANJE_MIN, S.UVECANJE_MAX)
	if v == uvecanje then
		return
	end
	uvecanje = v
	S.osveziSve()
end

return S
