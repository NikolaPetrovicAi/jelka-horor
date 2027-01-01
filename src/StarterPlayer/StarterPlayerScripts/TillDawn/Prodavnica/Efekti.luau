--!strict
--[[
	EFEKTI  (ModuleScript u StarterPlayerScripts.TillDawn.Prodavnica) — klijent, samo izgled

	Šarenilo u prodavnici (Nikola 1.1.2027: zanimljivije deci, više efekata i čestica). Sve su to slike u prozoru,
	jer pravi ParticleEmitter u interfejsu ne radi.

	  E.dodaj(o, fn)                     fn(t, dt) se zove 30 puta u s dok se `o` vidi; gasi se sam kad se `o` obriše
	  E.cestice(o, w, h, vrsta, broj)    Sever pahulje, Istok varnice, Jug iglice, Zapad duhovi, Zlato, Zar
	  E.zraci(o, x, y, strana, boja)     zraci iza modela koji se polako vrte
	  E.iskrice(o, mere, broj, boja)     zvezdice koje zasijaju na slučajnom mestu
	  E.odsjaj(dugme)                    svetla traka pređe preko dugmeta na svakih par sekundi
	  E.okvir(stroke, boje)              boje kruže po okviru
	  E.lampice(o, mesta)                šarene novogodišnje lampice
	  E.prasak(gui, x, y)                konfete od jedne tačke (tačke ekrana)
	  E.skok(o, kasni)                   dugme ili kartica iskoči
]]

local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("KonfigFX"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local E = {}

local BELA = Color3.new(1, 1, 1)
local PO_SEKUNDI = 30
local nasumice = Random.new()

local SARENO = {
	Color3.fromRGB(255, 70, 90),
	Color3.fromRGB(255, 190, 40),
	Color3.fromRGB(90, 230, 90),
	Color3.fromRGB(60, 190, 255),
	Color3.fromRGB(200, 110, 255),
}
E.SARENO = SARENO

type Posao = { o: GuiObject, fn: (number, number) -> () }
local poslovi: { Posao } = {}
local veza: RBXScriptConnection? = nil
local proslo = 0

local function vidiSe(o: GuiObject): boolean
	local x: Instance? = o
	while x and x:IsA("GuiObject") do
		if not x.Visible then
			return false
		end
		if x:IsA("ScrollingFrame") then
			local a, b = o.AbsolutePosition.Y, x.AbsolutePosition.Y
			if a + o.AbsoluteSize.Y < b or a > b + x.AbsoluteSize.Y then
				return false
			end
		end
		x = x.Parent
	end
	return true
end

local function korak()
	local t = os.clock()
	local dt = t - proslo
	if dt < 1 / PO_SEKUNDI then
		return
	end
	proslo = t
	for i = #poslovi, 1, -1 do
		local p = poslovi[i]
		if not p.o:IsDescendantOf(game) then
			table.remove(poslovi, i)
		elseif vidiSe(p.o) then
			p.fn(t, math.min(dt, 0.1))
		end
	end
	if #poslovi == 0 and veza then
		veza:Disconnect()
		veza = nil
	end
end

function E.dodaj(o: GuiObject, fn: (number, number) -> ())
	table.insert(poslovi, { o = o, fn = fn })
	if not veza then
		veza = RunService.RenderStepped:Connect(korak)
	end
end

local function slika(ime: string, strana: number, boja: Color3, z: number, roditelj: Instance): ImageLabel
	return Stil.napravi("ImageLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(strana, strana),
		Image = if ime == "Cest_Sjaj" then SlikeUI.id("fx_sjaj") else K.TEKSTURE[ime], -- fx_sjaj je jači, vidi se i na slici
		ImageColor3 = boja,
		ZIndex = z,
	}, roditelj) :: ImageLabel
end

------------------------------------------------------------------ čestice po biomu
type Vrsta = { slika: string, boje: { Color3 }, velicina: { number }, brzina: { number }, ljulja: number, vrti: number, treperi: boolean, providno: number }
local VRSTE: { [string]: Vrsta } = {
	-- brzina: + pada, - diže se (tačaka u s)
	Sever = { slika = "Cest_Pahulja", boje = { BELA, Color3.fromRGB(150, 225, 255) }, velicina = { 22, 46 }, brzina = { 22, 50 }, ljulja = 16, vrti = 50, treperi = false, providno = 0.05 },
	Istok = { slika = "Cest_Sjaj", boje = { Color3.fromRGB(255, 190, 60), Color3.fromRGB(255, 110, 30), Color3.fromRGB(200, 110, 255) }, velicina = { 18, 54 }, brzina = { -75, -35 }, ljulja = 10, vrti = 0, treperi = true, providno = 0 },
	Jug = { slika = "Cest_Grancica", boje = { Color3.fromRGB(130, 255, 90), Color3.fromRGB(255, 210, 70) }, velicina = { 18, 36 }, brzina = { 30, 60 }, ljulja = 26, vrti = 110, treperi = false, providno = 0.05 },
	Zapad = { slika = "Cest_Dim", boje = { Color3.fromRGB(210, 130, 255), Color3.fromRGB(255, 130, 220) }, velicina = { 40, 95 }, brzina = { -34, -16 }, ljulja = 24, vrti = 25, treperi = true, providno = 0.35 },
	Zlato = { slika = "Cest_Sjaj", boje = { Color3.fromRGB(255, 225, 100), BELA }, velicina = { 20, 56 }, brzina = { -40, -18 }, ljulja = 14, vrti = 0, treperi = true, providno = 0 },
	Zar = { slika = "Cest_Sjaj", boje = { Color3.fromRGB(255, 60, 50), Color3.fromRGB(255, 150, 60) }, velicina = { 18, 50 }, brzina = { -80, -35 }, ljulja = 14, vrti = 0, treperi = true, providno = 0 },
}

function E.cestice(o: GuiObject, w: number, h: number, vrsta: string, broj: number)
	local v = VRSTE[vrsta] or VRSTE.Sever
	if Stil.telefon() then
		broj = math.ceil(broj * 0.6)
	end
	local sve = {}
	for i = 1, broj do
		local strana = nasumice:NextNumber(v.velicina[1], v.velicina[2])
		table.insert(sve, {
			s = slika(v.slika, strana, v.boje[(i - 1) % #v.boje + 1], 4, o),
			x = nasumice:NextNumber(0, w),
			y = nasumice:NextNumber(-strana, h + strana),
			b = nasumice:NextNumber(v.brzina[1], v.brzina[2]),
			f = nasumice:NextNumber(0, 6.28),
			strana = strana,
		})
	end
	E.dodaj(o, function(t, dt)
		for _, c in sve do
			c.y += c.b * dt
			if c.b > 0 and c.y > h + c.strana then
				c.y, c.x = -c.strana, nasumice:NextNumber(0, w)
			elseif c.b < 0 and c.y < -c.strana then
				c.y, c.x = h + c.strana, nasumice:NextNumber(0, w)
			end
			c.s.Position = UDim2.fromOffset(c.x + math.sin(t * 1.3 + c.f) * v.ljulja, c.y)
			if v.vrti ~= 0 then
				c.s.Rotation = math.deg(c.f) + t * v.vrti * (if c.f > 3.14 then 1 else -1)
			end
			c.s.ImageTransparency = if v.treperi then v.providno + (1 - v.providno) * 0.7 * (0.5 + 0.5 * math.sin(t * 4 + c.f * 3)) else v.providno
		end
	end)
end

------------------------------------------------------------------ zraci
function E.zraci(o: GuiObject, x: number, y: number, strana: number, boja: Color3)
	local a = slika("Zraci", strana, boja:Lerp(BELA, 0.2), 2, o)
	local b = slika("Zraci", strana * 0.75, BELA, 3, o)
	a.Position = UDim2.fromOffset(x, y)
	b.Position = a.Position
	E.dodaj(a, function(t)
		a.Rotation = t * 14
		b.Rotation = -t * 22
		a.ImageTransparency = 0.05 + 0.15 * (0.5 + 0.5 * math.sin(t * 2))
		b.ImageTransparency = 0.5 + 0.15 * (0.5 + 0.5 * math.sin(t * 2.7))
	end)
end

------------------------------------------------------------------ iskrice (zvezda od dve tanke linije i sjaja)
function E.iskrice(o: GuiObject, mere: { number }, broj: number, boja: Color3)
	local f = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(mere[1], mere[2]),
		Size = UDim2.fromOffset(mere[3], mere[4]),
		ZIndex = 5,
	}, o) :: Frame
	local sve = {}
	for i = 1, broj do
		local z = Stil.napravi("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5) }, f) :: Frame
		local sjaj = slika("Cest_Sjaj", 0, boja, 1, z)
		sjaj.Position = UDim2.fromScale(0.5, 0.5)
		sjaj.Size = UDim2.fromScale(1, 1)
		for _, uspravno in { true, false } do
			local l = Stil.napravi("Frame", {
				BackgroundColor3 = BELA,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = if uspravno then UDim2.fromScale(0.09, 1) else UDim2.fromScale(1, 0.09),
				ZIndex = 2,
			}, z) :: Frame
			Stil.napravi("UIGradient", {
				Rotation = if uspravno then 90 else 0,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }),
			}, l)
		end
		table.insert(sve, { z = z, od = -i * 0.45, traje = nasumice:NextNumber(0.9, 1.6), strana = 0 })
	end
	E.dodaj(f, function(t)
		for _, s in sve do
			local u = (t - s.od) / s.traje
			if u > 1 then
				s.od = t + nasumice:NextNumber(0, 0.7)
				s.strana = nasumice:NextNumber(24, 58)
				s.z.Position = UDim2.fromScale(nasumice:NextNumber(0.12, 0.88), nasumice:NextNumber(0.06, 0.9))
				u = -1
			end
			local k = if u <= 0 then 0 else math.sin(u * math.pi) * s.strana
			s.z.Visible = k > 1
			s.z.Size = UDim2.fromOffset(k, k)
		end
	end)
end

------------------------------------------------------------------ dugmad i okviri
function E.odsjaj(lice: GuiObject, ugao: UDim)
	local f = Stil.napravi("Frame", { BackgroundColor3 = BELA, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, lice) :: Frame
	Stil.uglovi(f, ugao)
	local g = Stil.napravi("UIGradient", {
		Rotation = 20,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = Vector2.new(-1, 0),
	}, f) :: UIGradient
	local faza = nasumice:NextNumber(0, 3)
	E.dodaj(f, function(t)
		g.Offset = Vector2.new(-1 + math.min(1, ((t + faza) % 3) / 0.9) * 2, 0)
	end)
end

function E.okvir(s: UIStroke, boje: { Color3 }, o: GuiObject)
	s.Color = BELA
	local k = {}
	for i, b in boje do
		table.insert(k, ColorSequenceKeypoint.new((i - 1) / #boje, b))
	end
	table.insert(k, ColorSequenceKeypoint.new(1, boje[1]))
	local g = Stil.napravi("UIGradient", { Color = ColorSequence.new(k) }, s) :: UIGradient
	E.dodaj(o, function(t)
		g.Rotation = (t * 70) % 360
	end)
end

------------------------------------------------------------------ lampice
function E.lampice(o: GuiObject, mesta: { { number } })
	local sve = {}
	for i, m in mesta do
		local boja = SARENO[(i - 1) % #SARENO + 1]
		local sjaj = slika("Cest_Sjaj", 84, boja, 8, o)
		sjaj.Position = UDim2.fromOffset(m[1], m[2])
		local l = Stil.napravi("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = boja,
			Position = UDim2.fromOffset(m[1], m[2]),
			Size = UDim2.fromOffset(15, 19),
			ZIndex = 9,
		}, o) :: Frame
		Stil.uglovi(l, UDim.new(0.5, 0))
		Stil.ivica(l, Color3.fromRGB(30, 18, 14), 2, 0.1)
		local odsjaj = Stil.napravi("Frame", { BackgroundColor3 = BELA, BackgroundTransparency = 0.25, Position = UDim2.fromScale(0.22, 0.16), Size = UDim2.fromScale(0.28, 0.3) }, l)
		Stil.uglovi(odsjaj, UDim.new(0.5, 0))
		table.insert(sve, { l = l, sjaj = sjaj, boja = boja, i = i })
	end
	E.dodaj(sve[1].l, function(t)
		for _, x in sve do
			-- talas svetla ide oko prozora
			local u = 0.5 + 0.5 * math.sin(t * 4 - x.i * 1.26)
			x.l.BackgroundColor3 = x.boja:Lerp(Color3.new(), 0.45 * (1 - u)):Lerp(BELA, 0.35 * u * u)
			x.sjaj.ImageTransparency = 1 - 0.85 * u
		end
	end)
end

------------------------------------------------------------------ jednokratno
function E.prasak(gui: GuiBase2d, x: number, y: number)
	for i = 1, if Stil.telefon() then 18 else 30 do
		local boja = SARENO[(i - 1) % #SARENO + 1]
		local c = Stil.napravi("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = boja,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Rotation = nasumice:NextNumber(0, 360),
			Size = UDim2.fromOffset(nasumice:NextInteger(7, 13), nasumice:NextInteger(7, 18)),
			ZIndex = 50,
		}, gui) :: Frame
		Stil.uglovi(c, UDim.new(if i % 3 == 0 then 0.5 else 0, 2))
		local ugao, v = nasumice:NextNumber(-math.pi * 0.95, -math.pi * 0.05), nasumice:NextNumber(170, 460)
		local vx, vy, okret, t0 = math.cos(ugao) * v, math.sin(ugao) * v, nasumice:NextNumber(-500, 500), os.clock()
		E.dodaj(c, function(t)
			local u = t - t0
			if u > 1.1 then
				c:Destroy()
				return
			end
			c.Position = UDim2.fromOffset(x + vx * u, y + vy * u + 420 * u * u)
			c.Rotation = okret * u
			c.BackgroundTransparency = math.clamp((u - 0.7) / 0.4, 0, 1)
		end)
	end
end

function E.skala(o: GuiObject): UIScale
	return (o:FindFirstChildOfClass("UIScale") or Stil.napravi("UIScale", {}, o)) :: UIScale
end

function E.skok(o: GuiObject, kasni: number, od: number?)
	local s = E.skala(o)
	s.Scale = od or 0.8
	TweenService:Create(s, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, kasni), { Scale = 1 }):Play()
end

function E.narasti(o: GuiObject, na: number)
	TweenService:Create(E.skala(o), TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = na }):Play()
end

return table.freeze(E)
