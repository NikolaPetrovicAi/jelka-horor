--!strict
--[[
	STIL  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — boje, fontovi i pomoćne funkcije za ceo Till Dawn UI

	Sve veličine su u pikselima za ekran čija je KRAĆA strana ~500 px; UIScale (Stil.skala) ih
	prilagođava telefonu (Xiaomi 13 Lite ~390 u landscape-u) i PC-u.
]]

local RS = game:GetService("ReplicatedStorage")
local Signal = require(RS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("Signal"))
local SlikeUI = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("SlikeUI"))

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
	slonovaca = Color3.fromRGB(244, 232, 207), -- glavni tekst na drvetu i metalu
	zlato = Color3.fromRGB(242, 196, 101),
	mastilo = Color3.fromRGB(42, 26, 16), -- tekst na papiru
	crvenilo = Color3.fromRGB(122, 29, 18), -- naglašen tekst na papiru
}

-- Boja okvira po vrsti poruke (Remotes.VRSTE_PORUKA)
S.BOJA_PORUKE = {
	Info = Color3.fromRGB(200, 200, 200),
	Upozorenje = Color3.fromRGB(255, 120, 70),
	Server = Color3.fromRGB(150, 170, 255),
	Nagrada = Color3.fromRGB(255, 210, 90),
} :: { [string]: Color3 }

S.FONT_NASLOV = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Regular)
-- Fondamento svuda (Nikola 23.12.); ima samo jednu debljinu
S.FONT = S.FONT_NASLOV
S.FONT_JAK = S.FONT_NASLOV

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

------------------------------------------------------------------ slike (SlikeUI): sve mere su u pikselima skice
type Mere = { number } -- x, y, širina, visina

function S.slika(ime: string, m: Mere, roditelj: Instance?, osobine: { [string]: any }?): ImageLabel
	local i = S.napravi("ImageLabel", {
		Name = ime,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		Image = SlikeUI.id(ime),
	}, nil)
	if osobine then
		for k, v in osobine do
			(i :: any)[k] = v
		end
	end
	i.Parent = roditelj
	return i
end

-- Tekst na slici: u sredini svog pravougaonika, sa mekom tamnom ivicom (na papiru je ivica = false).
function S.slovo(tekst: string, m: Mere, velicina: number, roditelj: Instance?, osobine: { [string]: any }?, ivica: boolean?): TextLabel
	local o: { [string]: any } = {
		Text = tekst,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		TextSize = velicina,
		TextColor3 = S.BOJE.slonovaca,
		TextWrapped = false,
	}
	if osobine then
		for k, v in osobine do
			o[k] = v
		end
	end
	local t = S.tekst(o, roditelj)
	if ivica ~= false then
		S.napravi("UIStroke", {
			Color = Color3.fromRGB(14, 9, 7),
			Thickness = math.clamp(velicina / 16, 1, 2.5),
			Transparency = 0.35,
			LineJoinMode = Enum.LineJoinMode.Round,
		}, t)
	end
	return t
end

-- Tekst se smanji samo ako ne staje u svoje mesto, nikad ne raste preko zadate veličine.
-- UITextSizeConstraint broji prave piksele, a prozori su skalirani (UIScale). Zato se granica množi skalom roditelja;
-- bez toga je tekst na velikom ekranu bio presitan (Nikola 27.12.). Zvati kad je tekst već u prozoru.
function S.stani(t: TextLabel): TextLabel
	local skala = 1
	local o: Instance? = t.Parent
	while o and not o:IsA("ScreenGui") do
		local u = o:FindFirstChildOfClass("UIScale")
		skala *= if u then u.Scale else 1
		o = o.Parent
	end
	S.napravi("UITextSizeConstraint", { MaxTextSize = math.max(1, math.floor(t.TextSize * skala + 0.5)) }, t)
	t.TextScaled = true
	return t
end

-- Deblja slova na papiru: font ima samo jednu debljinu, pa ih podebljava ivica u istoj boji.
function S.debelo(t: TextLabel, debljina: number?): TextLabel
	S.napravi("UIStroke", { Color = t.TextColor3, Thickness = debljina or 0.7, LineJoinMode = Enum.LineJoinMode.Round }, t)
	return t
end

-- Dugme od slike; blago posvetli pod mišem i utone na pritisak. Natpis je dete "Natpis".
function S.dugmeSlika(ime: string, m: Mere, tekst: string, velicina: number, roditelj: Instance?, fn: (() -> ())?): ImageButton
	local d = S.napravi("ImageButton", {
		Name = ime,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		Image = SlikeUI.id(ime),
		ImageColor3 = Color3.fromRGB(228, 228, 228),
	}, nil) :: ImageButton
	local t = S.slovo(tekst, { 0, 0, 0, 0 }, velicina, d, { Name = "Natpis", Size = UDim2.new(1, 0, 1, -2) })
	local mirno = UDim2.new()
	d.MouseEnter:Connect(function()
		d.ImageColor3 = Color3.new(1, 1, 1)
	end)
	d.MouseLeave:Connect(function()
		d.ImageColor3 = Color3.fromRGB(228, 228, 228)
		t.Position = mirno
	end)
	d.MouseButton1Down:Connect(function()
		d.ImageColor3 = Color3.fromRGB(185, 185, 185)
		t.Position = UDim2.fromOffset(0, 2)
	end)
	d.MouseButton1Up:Connect(function()
		d.ImageColor3 = Color3.new(1, 1, 1)
		t.Position = mirno
	end)
	if fn then
		d.Activated:Connect(function()
			fn()
		end)
	end
	d.Parent = roditelj
	return d
end

-- Ploče koje se rastežu na bilo koju meru, a uglovi ostaju pravi (9-slice). { levo, gore, desno, dole, visina slike }
local REZ: { [string]: { number } } = {
	pl_koza = { 52, 52, 388, 100, 152 },
	pl_tamna = { 52, 52, 388, 100, 152 },
	pl_crvena = { 52, 52, 388, 100, 152 },
	pl_plava = { 52, 52, 388, 100, 152 },
	pl_zelena = { 52, 52, 388, 100, 152 },
	pl_zlatna = { 52, 52, 388, 100, 152 },
	pl_papir = { 40, 40, 435, 111, 151 },
}

-- ploče se učitaju odmah, da prvo dugme ne bude tekst bez pozadine (proba 25.12.)
task.spawn(function()
	local slike = {}
	for ime in REZ do
		table.insert(slike, SlikeUI.id(ime))
	end
	for _, ime in { "pl_tabla", "pl_dugme", "nisa", "pecat" } do
		table.insert(slike, SlikeUI.id(ime))
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(slike)
	end)
end)

-- Stavi ploču na sliku ili dugme. visina = visina elementa pre skaliranja (po njoj idu debljina okvira i uglovi).
function S.obuci(o: any, ime: string, visina: number)
	local r = REZ[ime]
	o.Image = SlikeUI.id(ime)
	o.ScaleType = Enum.ScaleType.Slice
	o.SliceCenter = Rect.new(r[1], r[2], r[3], r[4])
	o.SliceScale = visina / r[5] * 0.7 -- UIScale ne smanjuje uglove, pa ostane rezerve i na telefonu
end

function S.plocaSlika(ime: string, visina: number, osobine: { [string]: any }, roditelj: Instance?): ImageLabel
	local i = S.napravi("ImageLabel", { BackgroundTransparency = 1 }, nil) :: ImageLabel
	S.obuci(i, ime, visina)
	for k, v in osobine do
		(i :: any)[k] = v
	end
	i.Parent = roditelj
	return i
end

-- Dugme na ploči: isto ponašanje kao dugmeSlika, natpis je dete "Natpis".
function S.dugmePloca(ime: string, visina: number, osobine: { [string]: any }, tekst: string, velicina: number, roditelj: Instance?, fn: (() -> ())?): ImageButton
	local d = S.dugmeSlika(ime, { 0, 0, 0, visina }, tekst, velicina, nil, fn)
	S.obuci(d, ime, visina)
	for k, v in osobine do
		(d :: any)[k] = v
	end
	d.Parent = roditelj
	return d
end

function S.natpisDugmeta(d: Instance): TextLabel
	return (d :: any).Natpis :: TextLabel
end

-- Čist tekst bez podloge, preko slike igre (Nikola 27.12.: tekst u rundi nema pozadinu). Jača tamna ivica drži
-- čitljivost i na snegu.
function S.cist(tekst: string, m: Mere, velicina: number, roditelj: Instance?, osobine: { [string]: any }?): TextLabel
	local t = S.slovo(tekst, m, velicina, roditelj, osobine)
	local ivica = t:FindFirstChildOfClass("UIStroke") :: UIStroke
	ivica.Transparency = 0.1
	ivica.Thickness = math.clamp(velicina / 11, 1.5, 3)
	return t
end

-- Veliki natpis: naslov i objašnjenje, bez podloge (uloga, kraj runde, uhvaćen). Bledi preko GroupTransparency.
S.VELIKI_NATPIS = Vector2.new(620, 126)
export type VelikiNatpis = { okvir: CanvasGroup, opis: TextLabel, postavi: (naslov: string, opis: string, boja: Color3) -> () }
function S.velikiNatpis(osobine: { [string]: any }, roditelj: Instance?): VelikiNatpis
	local okvir = S.napravi("CanvasGroup", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(S.VELIKI_NATPIS.X, S.VELIKI_NATPIS.Y),
	}, nil) :: CanvasGroup
	for k, v in osobine do
		(okvir :: any)[k] = v
	end
	local naslov = S.cist("", { 10, 4, 600, 60 }, 50, okvir, { Name = "Naslov" })
	local opis = S.cist("", { 60, 66, 500, 56 }, 22, okvir, {
		Name = "Opis",
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	okvir.Parent = roditelj
	return {
		okvir = okvir,
		opis = opis,
		postavi = function(n: string, o: string, boja: Color3)
			naslov.Text = n
			naslov.TextColor3 = boja
			opis.Text = o
		end,
	}
end

-- Meki krug svetla u datoj boji (iza jele, tegle, plamena).
function S.sjaj(m: Mere, boja: Color3, providnost: number, roditelj: Instance?): ImageLabel
	return S.slika("fx_sjaj", m, roditelj, { ImageColor3 = boja, ImageTransparency = providnost })
end

-- Tanka linija napretka (0..1). Vraća punjenje; menjaj njegov Size.X.Scale.
function S.linija(m: Mere, deo: number, boja: Color3, roditelj: Instance?): Frame
	local f = S.napravi("Frame", {
		Position = UDim2.fromOffset(m[1], m[2]),
		Size = UDim2.fromOffset(m[3], m[4]),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
	}, roditelj)
	S.uglovi(f, UDim.new(1, 0))
	local p = S.napravi("Frame", {
		Size = UDim2.fromScale(math.clamp(deo, 0, 1), 1),
		BackgroundColor3 = boja,
		BorderSizePixel = 0,
	}, f) :: Frame
	S.uglovi(p, UDim.new(1, 0))
	S.napravi("UIGradient", { Transparency = NumberSequence.new(0.6, 0) }, p)
	return p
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

-- Telefon (dodir i nizak ekran): HUD je zbijen da se vidi što više igre. Tablet dobija raspored kao računar.
local UIS = game:GetService("UserInputService")
local function nizak(): boolean
	local e = ekran()
	return math.min(e.X, e.Y) <= 520
end
function S.telefon(): boolean
	return UIS.TouchEnabled and nizak()
end
-- Pri učitavanju ekran još nema meru (1x1), a dodir ume da kasni: tada bi telefon dobio raspored za računar
-- (proba 27.12.). Zato modul sačeka oba pre nego što iko pita telefon().
do
	local pocetak = os.clock()
	while (not workspace.CurrentCamera or ekran().X <= 1) and os.clock() - pocetak < 5 do
		task.wait()
	end
	pocetak = os.clock()
	while nizak() and not UIS.TouchEnabled and os.clock() - pocetak < 1 do
		task.wait()
	end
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

-- UIScale za veliki prozor sa slikom: na telefonu skoro ceo ekran, na većem ekranu ostane prostora oko njega.
-- Vraća funkciju za novu veličinu, za prozor koji se proširi (slika pored njega).
function S.skalaProzora(o: Instance, velicina: Vector2): (Vector2) -> ()
	local u = S.napravi("UIScale", {}, o) :: UIScale
	local function namesti()
		local e = ekran()
		local visina = if e.Y < 520 then 0.98 else 0.9
		u.Scale = math.max(0.1, math.min(e.X * 0.96 / velicina.X, e.Y * visina / velicina.Y))
	end
	namesti()
	S.Promenjeno:Connect(namesti)
	return function(nova: Vector2)
		velicina = nova
		namesti()
	end
end

-- Klik ili dodir pored prozora ga zatvara (Nikola 2.1.2027: ne mora samo na X). senka = okvir preko celog ekrana iza prozora.
-- Dva nevidljiva dugmeta: jedno preko senke zatvara, drugo ispod sadržaja prozora hvata klik u prazno unutar njega
-- (Active na Frame-u ne zaustavi klik, probano u Studiju).
function S.klikPored(senka: GuiObject, prozor: GuiObject, zatvori: () -> ())
	local function nevidljivo(ime: string, z: number, roditelj: Instance): TextButton
		return S.napravi("TextButton", {
			Name = ime,
			Text = "",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.fromScale(1, 1),
			ZIndex = z,
		}, roditelj) :: TextButton
	end
	nevidljivo("Podloga", 0, prozor)
	nevidljivo("Pored", senka.ZIndex, senka).Activated:Connect(zatvori)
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
