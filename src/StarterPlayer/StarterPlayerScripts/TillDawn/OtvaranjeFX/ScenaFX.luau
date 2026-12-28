--!strict
--[[
	SCENA FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — noćna čistina sa panjem

	Postoji samo kod igrača koji otvara, daleko od mape (KonfigFX.SCENA). Drži svetlo, kameru, jelu, lampice,
	komade i čestice. Vreme i redosled vodi OtvaranjeFX; ovde se samo crta zadato stanje.
	Svetlo.client.luau miruje preko Lighting atributa Ciklus_Pauza (isto kao CuvarSvet).
]]

local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local FX = RS:WaitForChild("TillDawn"):WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local T = require(FX:WaitForChild("TokFX"))
local Mere = require(FX:WaitForChild("MereFX"))
local MJ = require(FX:WaitForChild("ModelJele"))
local Nagrada = require(script.Parent:WaitForChild("NagradaFX"))
local Stub = require(script.Parent:WaitForChild("StubFX"))

local S = {}
S.__index = S

local telefon = UIS.TouchEnabled and not UIS.KeyboardEnabled
local CESTICA = if telefon then 0.55 else 1 -- manje čestica na telefonu
local OSNOVA = CFrame.new(K.SCENA[1], K.SCENA[2], K.SCENA[3])
local PANJ = OSNOVA * CFrame.new(0, K.PANJ_VISINA, 0)

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
local UGASENA = Color3.fromRGB(74, 70, 66)
local SJAJ = rgb(K.BOJA_SECRET_SJAJ)

type Sacuvano = { inst: Instance, svojstvo: string, vrednost: any }
type Lampica = { deo: BasePart, mesto: number, boja: Color3?, crna: boolean, pre: Color3? }
type Svetleci = { deo: BasePart, boja: Color3 }
type Komad = { deo: BasePart, k: T.Komad, od: Vector3 }
-- svetla jedne jele: iza i dole (boja sjaja), od gore iza igrača (boja jele), i meki sjaj iza nje
type Svetla = { zadnje: PointLight, gornje: SpotLight, oreol: BillboardGui, slika: ImageLabel }
type Slot = {
	jela: Model?, delovi: { BasePart }, pomaci: { CFrame }, obris: Highlight?, lampice: { Lampica }, svetleci: { Svetleci },
	svetla: Svetla?, velicina: number, ukus: K.Ukus, pomak: number, biom: string,
}
type Polja = {
	folder: Folder,
	sacuvano: { Sacuvano },
	pauzaBila: any,
	kamera: { tip: Enum.CameraType, cf: CFrame, fov: number }?,
	filter: ColorCorrectionEffect,
	bloom: BloomEffect, -- sjaj oko svetlih delova, raste sa nabojem
	atm: Atmosphere?,
	ukus: K.Ukus,
	jela: Model?,
	delovi: { BasePart },
	pomaci: { CFrame },
	obris: Highlight?,
	lampice: { Lampica },
	svetleci: { Svetleci }, -- neon delovi jele bez lampica (prstenovi, fenjer, žile)
	svetla: Svetla?,
	uMraku: boolean,
	velicina: number,
	seme: number,
	svetloJele: PointLight,
	svetloPrednje: PointLight,
	cest: { [string]: ParticleEmitter },
	komadi: { Komad },
	kugle: { BasePart },
	nagrada: Nagrada.Model3D?,
	-- svetlo ispod i iza otkrivene nagrade
	dole: { deo: BasePart, svetlo: PointLight, snop: Beam, zraci: BillboardGui, slika: ImageLabel, sjaj: ImageLabel },
	stub: Stub.Stub?,
	-- više jela odjednom: polja iznad (jela, delovi, lampice...) su uvek od izabrane, ostale čekaju u slotovima
	slotovi: { Slot },
	izabrana: number,
	pomak: number, -- x izabrane jele
	razmak: number,
	kamX: number,
	siroko: number, -- 0 = kadar jedne jele, 1 = sve jele
	panjevi: { BasePart },
	nosaci: { [string]: BasePart }, -- nevidljivi delovi sa česticama i svetlima
}
export type Scena = typeof(setmetatable({} :: Polja, S))

------------------------------------------------------------------ gradnja
local function mirno(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

local function nevidljiv(ime: string, velicina: Vector3, cf: CFrame, roditelj: Instance): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = velicina
	p.CFrame = cf
	p.Transparency = 1
	p.CastShadow = false
	mirno(p)
	p.Parent = roditelj
	return p
end

local function niz(t: { { number } }): NumberSequence
	local l: { NumberSequenceKeypoint } = {}
	for _, x in t do
		table.insert(l, NumberSequenceKeypoint.new(x[1], x[2]))
	end
	return NumberSequence.new(l)
end

local function cestica(ime: string, tekstura: string, rezerva: string, roditelj: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = ime
	local tx = K.TEKSTURE[tekstura]
	e.Texture = if tx ~= "" then tx else "rbxasset://textures/particles/" .. rezerva
	e.Enabled = false
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = roditelj
	return e
end

local function napraviSvet(f: Folder)
	local tlo = MJ.deo("Otv_Cistina")
	if tlo then
		MJ.postavi(tlo, "Otv_Cistina", OSNOVA)
		tlo.Material = Enum.Material.Snow
		tlo.Color = Color3.fromRGB(222, 228, 238)
		tlo.Parent = f
	else
		local p = nevidljiv("Tlo", Vector3.new(110, 2, 110), OSNOVA * CFrame.new(0, -1, 0), f)
		p.Transparency = 0
		p.Material = Enum.Material.Snow
		p.Color = Color3.fromRGB(222, 228, 238)
	end
	local panj = MJ.deo("Otv_Panj")
	if panj then
		-- okrenut da se između dva korena vidi kora, koren ne štrči u kameru
		MJ.postavi(panj, "Otv_Panj", OSNOVA * CFrame.Angles(0, math.rad(35), 0))
		panj.Name = "Panj"
		panj.Parent = f
	else
		local p = nevidljiv("Panj", Vector3.new(K.PANJ_VISINA, 3.6, 3.6), OSNOVA * CFrame.new(0, K.PANJ_VISINA / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), f)
		p.Shape = Enum.PartType.Cylinder
		p.Transparency = 0
		p.Material = Enum.Material.Wood
		p.Color = Color3.fromRGB(88, 62, 44)
	end
	-- crne siluete jela u krug, svaka malo drugačija
	local n = 22
	for i = 1, n do
		local d = MJ.deo("Drvo_Silueta_Daleka_01")
		if not d then
			break
		end
		local v = 0.09 + 0.09 * T.kocka(i, 3)
		d.Size *= v
		local a = (i + T.kocka(i, 1) * 0.8) / n * math.pi * 2
		local r = 21 + 22 * T.kocka(i, 2)
		MJ.postavi(d, "Drvo_Silueta_Daleka_01", OSNOVA * CFrame.Angles(0, a, 0) * CFrame.new(0, -0.5, r) * CFrame.Angles(0, T.kocka(i, 4) * 6, 0), v)
		d.CastShadow = false
		d.Parent = f
	end
end

local function napraviCestice(f: Folder): { [string]: ParticleEmitter }
	local c: { [string]: ParticleEmitter } = {}
	local naJeli = nevidljiv("Cest_Jela", Vector3.new(2, 2.4, 2), PANJ * CFrame.new(0, 1.7, 0), f)
	local oko = nevidljiv("Cest_Oko", Vector3.new(9, 0.4, 9), OSNOVA * CFrame.new(0, 0.3, 0), f)
	local gore = nevidljiv("Cest_Gore", Vector3.new(26, 1, 26), OSNOVA * CFrame.new(0, 13, 0), f)

	local g = cestica("Grancice", "Cest_Grancica", "sparkles_main.dds", naJeli)
	g.Size = niz({ { 0, 0.42 }, { 1, 0.3 } })
	g.Color = ColorSequence.new(rgb(K.BOJA_IGLICA.Sever)) -- slika je siva; boju bioma stavlja staviJelu
	g.Lifetime = NumberRange.new(1.1, 2)
	g.Speed = NumberRange.new(5, 13)
	g.SpreadAngle = Vector2.new(180, 180)
	g.Acceleration = Vector3.new(0, -13, 0)
	g.Drag = 1.6
	g.RotSpeed = NumberRange.new(-260, 260)
	g.Transparency = niz({ { 0, 0 }, { 0.8, 0 }, { 1, 1 } })
	c.grancice = g

	local s = cestica("Sneg", "Cest_Pahulja", "smoke_main.dds", naJeli)
	s.Size = niz({ { 0, 0.34 }, { 1, 0.16 } })
	s.Color = ColorSequence.new(Color3.fromRGB(236, 241, 252))
	s.Lifetime = NumberRange.new(0.9, 1.7)
	s.Speed = NumberRange.new(2, 7)
	s.SpreadAngle = Vector2.new(180, 180)
	s.Acceleration = Vector3.new(0, -12, 0)
	s.Drag = 1.4
	s.RotSpeed = NumberRange.new(-120, 120)
	s.Transparency = niz({ { 0, 0.05 }, { 0.75, 0.15 }, { 1, 1 } })
	c.sneg = s

	local o = cestica("Oblak", "Cest_Dim", "smoke_main.dds", naJeli)
	o.Size = niz({ { 0, 1.2 }, { 1, 5.2 } })
	o.Color = ColorSequence.new(Color3.fromRGB(214, 222, 238))
	o.Lifetime = NumberRange.new(0.8, 1.5)
	o.Speed = NumberRange.new(2, 6)
	o.SpreadAngle = Vector2.new(180, 180)
	o.Drag = 2.5
	o.RotSpeed = NumberRange.new(-40, 40)
	o.Transparency = niz({ { 0, 0.45 }, { 0.4, 0.68 }, { 1, 1 } })
	c.oblak = o

	local i = cestica("Iskre", "Cest_Sjaj", "sparkles_main.dds", naJeli)
	i.Size = niz({ { 0, 0.75 }, { 0.5, 0.5 }, { 1, 0 } })
	i.LightEmission = 1
	i.LightInfluence = 0
	i.Lifetime = NumberRange.new(1, 2.4)
	i.Speed = NumberRange.new(4, 11)
	i.SpreadAngle = Vector2.new(180, 180)
	i.Acceleration = Vector3.new(0, -3.5, 0)
	i.Drag = 1.8
	i.RotSpeed = NumberRange.new(-60, 60)
	c.iskre = i

	-- sitne varnice u boji jele i oblačići snega: na svaki trzaj
	local v = cestica("Varnice", "Cest_Sjaj", "sparkles_main.dds", naJeli)
	v.Size = niz({ { 0, 0.3 }, { 0.6, 0.2 }, { 1, 0 } })
	v.LightEmission = 1
	v.LightInfluence = 0
	v.Lifetime = NumberRange.new(0.7, 1.7)
	v.Speed = NumberRange.new(3, 8)
	v.SpreadAngle = Vector2.new(180, 180)
	v.Acceleration = Vector3.new(0, -5, 0)
	v.Drag = 1.5
	c.varnice = v

	local pr = cestica("Prah", "Cest_Dim", "smoke_main.dds", naJeli)
	pr.Size = niz({ { 0, 0.5 }, { 1, 1.7 } })
	pr.Color = ColorSequence.new(Color3.fromRGB(226, 233, 248))
	pr.Lifetime = NumberRange.new(0.7, 1.3)
	pr.Speed = NumberRange.new(1, 3.5)
	pr.SpreadAngle = Vector2.new(180, 180)
	pr.Acceleration = Vector3.new(0, -4, 0)
	pr.Drag = 2
	pr.RotSpeed = NumberRange.new(-50, 50)
	pr.Transparency = niz({ { 0, 0.55 }, { 0.5, 0.8 }, { 1, 1 } })
	c.prah = pr

	-- zrnca svetla koja se dižu iz panja dok otkrivena nagrada stoji
	local iz = nevidljiv("Cest_Panj", Vector3.new(2.6, 0.2, 2.2), PANJ * CFrame.new(0, 0.1, -0.5), f)
	local u = cestica("Uvis", "Cest_Sjaj", "sparkles_main.dds", iz)
	u.Size = niz({ { 0, 0 }, { 0.2, 0.3 }, { 1, 0 } })
	u.LightEmission = 1
	u.LightInfluence = 0
	u.Lifetime = NumberRange.new(1.4, 2.8)
	u.Speed = NumberRange.new(1.2, 3)
	u.EmissionDirection = Enum.NormalId.Top
	u.SpreadAngle = Vector2.new(16, 16)
	u.Rate = 0
	u.Enabled = true
	c.uvis = u

	-- sneg oko panja koji se diže tokom lestvice
	local d = cestica("Dize", "Cest_Pahulja", "smoke_main.dds", oko)
	d.Size = niz({ { 0, 0 }, { 0.2, 0.17 }, { 1, 0.06 } })
	d.Color = ColorSequence.new(Color3.fromRGB(230, 236, 250))
	d.Lifetime = NumberRange.new(1.4, 2.6)
	d.Speed = NumberRange.new(1, 3.2)
	d.EmissionDirection = Enum.NormalId.Top
	d.SpreadAngle = Vector2.new(14, 14)
	d.Acceleration = Vector3.new(0, 1.4, 0)
	d.Transparency = niz({ { 0, 0.4 }, { 0.6, 0.35 }, { 1, 1 } })
	d.Rate = 0
	d.Enabled = true
	c.dize = d

	-- mirne pahulje oko čistine
	local p = cestica("Pada", "Cest_Pahulja", "sparkles_main.dds", gore)
	p.Size = niz({ { 0, 0.13 }, { 1, 0.11 } })
	p.Color = ColorSequence.new(Color3.fromRGB(230, 236, 250))
	p.Lifetime = NumberRange.new(6, 8)
	p.Speed = NumberRange.new(1.6, 2.4)
	p.EmissionDirection = Enum.NormalId.Bottom
	p.SpreadAngle = Vector2.new(18, 18)
	p.Transparency = niz({ { 0, 1 }, { 0.1, 0.25 }, { 0.9, 0.25 }, { 1, 1 } })
	p.Rate = 26 * CESTICA
	p.Enabled = true
	c.pada = p
	return c
end

------------------------------------------------------------------ paljenje / gašenje
local function cuvaj(self: Scena, inst: Instance, svojstvo: string)
	table.insert(self.sacuvano, { inst = inst, svojstvo = svojstvo, vrednost = (inst :: any)[svojstvo] })
end

-- mesto izabrane jele na panju
local function panj(self: Scena): CFrame
	return PANJ * CFrame.new(self.pomak, 0, 0)
end

-- svetlo ispod nagrade: snop iz panja, zraci i sjaj iza modela; ugašeno dok se nagrada ne otkrije
local function napraviDole(f: Folder)
	local deo = nevidljiv("SvetloDole", Vector3.new(0.2, 0.2, 0.2), PANJ * CFrame.new(0, 0.35, -0.9), f)
	local l = Instance.new("PointLight")
	l.Range = 12
	l.Brightness = 0
	l.Shadows = false
	l.Parent = deo
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, -0.5, 0)
	a0.Parent = deo
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 5.6, -0.3)
	a1.Parent = deo
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = 2
	b.Width1 = 5.4
	b.FaceCamera = true
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Texture = K.TEKSTURE.Zrak_Stub
	b.Transparency = NumberSequence.new(1)
	b.Parent = deo
	local g = Instance.new("BillboardGui")
	g.Name = "Zraci"
	g.Size = UDim2.fromScale(8.5, 8.5)
	g.StudsOffsetWorldSpace = Vector3.new(0, K.CRNO.visina - 0.35, -0.6)
	g.LightInfluence = 0
	g.Adornee = deo
	g.Enabled = false
	g.Parent = deo
	local function slika(ime: string, velicina: number): ImageLabel
		local i = Instance.new("ImageLabel")
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.Size = UDim2.fromScale(velicina, velicina)
		i.BackgroundTransparency = 1
		i.Image = K.TEKSTURE[ime]
		i.ImageTransparency = 1
		i.Parent = g
		return i
	end
	return { deo = deo :: BasePart, svetlo = l, snop = b, zraci = g, sjaj = slika("Cest_Dim", 0.75), slika = slika("Zraci", 1) }
end

function S.nova(): Scena
	local f = Instance.new("Folder")
	f.Name = "TD_OtvaranjeScena"
	napraviSvet(f)
	local cest = napraviCestice(f)
	local tacka = nevidljiv("SvetloJele", Vector3.new(0.2, 0.2, 0.2), PANJ * CFrame.new(0, 1.7, 1.9), f)
	local svetloJele = Instance.new("PointLight")
	svetloJele.Range = 15
	svetloJele.Shadows = false
	svetloJele.Parent = tacka
	-- topao fenjer iza kamere, da se jela i u mraku čita
	local prednja = nevidljiv("SvetloPrednje", Vector3.new(0.2, 0.2, 0.2), PANJ * CFrame.new(-4.2, 3.6, 5.5), f)
	local svetloPrednje = Instance.new("PointLight")
	svetloPrednje.Range = 19
	svetloPrednje.Shadows = not telefon
	svetloPrednje.Parent = prednja

	local filter = Instance.new("ColorCorrectionEffect")
	filter.Name = "TD_OtvaranjeFX"
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "TD_OtvaranjeSjaj"
	bloom.Intensity = 0
	bloom.Size = 12
	bloom.Threshold = 1.8

	local polja: Polja = {
		folder = f, sacuvano = {}, pauzaBila = nil, kamera = nil, filter = filter, bloom = bloom, atm = nil, ukus = K.UKUS.Tragac, jela = nil,
		delovi = {}, pomaci = {}, obris = nil, lampice = {}, svetleci = {}, svetla = nil, uMraku = false, velicina = 1, seme = 1, svetloJele = svetloJele,
		svetloPrednje = svetloPrednje, cest = cest, komadi = {}, kugle = {}, nagrada = nil, dole = napraviDole(f), stub = nil,
		slotovi = {}, izabrana = 1, pomak = 0, razmak = 0, kamX = 0, siroko = 0, panjevi = {},
		nosaci = { cest = cest.sneg.Parent :: BasePart, oko = cest.dize.Parent :: BasePart, panj = cest.uvis.Parent :: BasePart, tacka = tacka, prednja = prednja },
	}
	local self = setmetatable(polja, S)

	self.pauzaBila = Lighting:GetAttribute("Ciklus_Pauza")
	Lighting:SetAttribute("Ciklus_Pauza", true)
	for _, s in { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom",
		"EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ExposureCompensation" } do
		cuvaj(self, Lighting, s)
	end
	Lighting.ClockTime = 0
	Lighting.ColorShift_Top = Color3.new()
	Lighting.ColorShift_Bottom = Color3.new()
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 0.2
	Lighting.ExposureCompensation = if telefon then 0.25 else 0
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		for _, s in { "Density", "Offset", "Color", "Decay", "Haze", "Glare" } do
			cuvaj(self, atm, s)
		end
		atm.Density = 0.42
		atm.Offset = 0
		atm.Haze = 1.6
		atm.Glare = 0
		self.atm = atm
	end
	-- bloom igre bi se sabrao sa našim i zamutio jelu
	local bloomIgre = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloomIgre then
		cuvaj(self, bloomIgre, "Enabled")
		bloomIgre.Enabled = false
	end
	filter.Parent = Lighting
	bloom.Parent = Lighting

	local kam = workspace.CurrentCamera
	if kam then
		self.kamera = { tip = kam.CameraType, cf = kam.CFrame, fov = kam.FieldOfView }
		kam.CameraType = Enum.CameraType.Scriptable
	end
	f.Parent = workspace
	return self
end

function S.ugasi(self: Scena)
	self:skloniJelu()
	self.folder:Destroy()
	self.filter:Destroy()
	self.bloom:Destroy()
	for i = #self.sacuvano, 1, -1 do
		local z = self.sacuvano[i]
		pcall(function()
			(z.inst :: any)[z.svojstvo] = z.vrednost
		end)
	end
	table.clear(self.sacuvano)
	Lighting:SetAttribute("Ciklus_Pauza", self.pauzaBila) -- Svetlo.client odmah vraća svoje svetlo
	local kam = workspace.CurrentCamera
	if kam and self.kamera then
		kam.FieldOfView = self.kamera.fov
		kam.CFrame = self.kamera.cf
		kam.CameraType = self.kamera.tip
	end
end

------------------------------------------------------------------ jela i lampice
-- pravi jelu u poljima izabranog mesta (ne sklanja ništa)
local function napraviJelu(self: Scena, biom: string, vrsta: string, nivo: number, seme: number)
	self.lampice = {}
	self.delovi = {}
	self.pomaci = {}
	self.svetleci = {}
	self.ukus = K.UKUS[vrsta] or K.UKUS.Tragac
	self.seme = seme
	self.cest.grancice.Color = ColorSequence.new(rgb(K.BOJA_IGLICA[biom] or K.BOJA_IGLICA.Sever))
	local m = MJ.napravi(biom, vrsta, nivo, true)
	local mesta = Mere.LAMPICE[biom] or Mere.LAMPICE.Sever
	local izabrane = T.izaberiLampice(#mesta, T.brojLampica(nivo))
	local prosla: Attachment? = nil
	for red, i in izabrane do
		local mesto = mesta[i]
		local p = Vector3.new(mesto[1], mesto[2], mesto[3])
		local napolje = Vector3.new(p.X, 0, p.Z)
		local cf = CFrame.new(p) * CFrame.Angles(0, T.kocka(i, 5) * 6, (T.kocka(i, 6) - 0.5) * 0.7)
		if napolje.Magnitude > 0.05 then
			cf = CFrame.new(p + napolje.Unit * 0.05) * cf.Rotation
		end
		local staklo = MJ.deo("Otv_Lampica_Staklo")
		if staklo then
			MJ.postavi(staklo, "Otv_Lampica_Staklo", cf)
			local grlo = MJ.deo("Otv_Lampica_Grlo")
			if grlo then
				MJ.postavi(grlo, "Otv_Lampica_Grlo", cf)
				grlo.CastShadow = false
				grlo.Parent = m
			end
		else
			local l = Instance.new("Part")
			l.Shape = Enum.PartType.Ball
			l.Size = Vector3.one * (0.15 + 0.04 * T.kocka(i, 7))
			l.CFrame = cf * CFrame.new(0, -0.1, 0)
			mirno(l)
			staklo = l
		end
		local st = staklo :: BasePart
		st.Name = "Lampica"
		st.CastShadow = false
		st.Parent = m
		table.insert(self.lampice, { deo = st, mesto = (red - 1) / math.max(1, #izabrane - 1), boja = nil, crna = false })
		-- žica između lampica, svaka malo drugačije opuštena
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, st.Size.Y / 2, 0)
		a.Parent = st
		if prosla then
			local z = Instance.new("Beam")
			z.Attachment0 = prosla
			z.Attachment1 = a
			z.Width0 = 0.028
			z.Width1 = 0.028
			z.FaceCamera = true
			z.Segments = 4
			z.Color = ColorSequence.new(Color3.fromRGB(18, 36, 24))
			z.LightInfluence = 1
			z.Transparency = NumberSequence.new(0)
			z.Parent = st
		end
		prosla = a
	end
	-- blago svetlo iza jele odozdo i od gore iza igrača; delovi idu sa jelom, pa se sve trza zajedno
	local pravo = CFrame.Angles(0, -math.rad(K.JELA_OKRET), 0)
	local sjajBoja = rgb(K.BOJA_VRSTE[vrsta] or K.BOJA_VRSTE.Tragac)
	local iza = nevidljiv("SvetloIza", Vector3.new(0.1, 0.1, 0.1), pravo * CFrame.new(0, 0.55, -1.5), m)
	local zadnje = Instance.new("PointLight")
	zadnje.Color = sjajBoja
	zadnje.Range = 9
	zadnje.Brightness = 1.6
	zadnje.Shadows = false
	zadnje.Parent = iza
	local oreol = Instance.new("BillboardGui")
	oreol.Name = "Oreol"
	oreol.Size = UDim2.fromScale(5.6, 5.6)
	oreol.StudsOffsetWorldSpace = Vector3.new(0, 0.9, 0)
	oreol.LightInfluence = 0
	oreol.Adornee = iza
	oreol.Parent = iza
	local slikaOreola = Instance.new("ImageLabel")
	slikaOreola.Size = UDim2.fromScale(1, 1)
	slikaOreola.BackgroundTransparency = 1
	slikaOreola.Image = K.TEKSTURE.Cest_Dim
	slikaOreola.ImageColor3 = sjajBoja
	slikaOreola.ImageTransparency = 0.62
	slikaOreola.Parent = oreol
	local gore = nevidljiv("SvetloGore", Vector3.new(0.1, 0.1, 0.1), pravo * CFrame.new(0, 5.6, 6.2) * CFrame.Angles(-math.rad(33), 0, 0), m)
	local gornje = Instance.new("SpotLight")
	gornje.Face = Enum.NormalId.Front
	gornje.Color = rgb(K.BOJA_SVETLA[biom] or K.BOJA_SVETLA.Sever)
	gornje.Angle = 34
	gornje.Range = 16
	gornje.Brightness = 1.7
	gornje.Shadows = false
	gornje.Parent = gore
	self.svetla = { zadnje = zadnje, gornje = gornje, oreol = oreol, slika = slikaOreola }
	self.cest.varnice.Color = ColorSequence.new(sjajBoja)

	self.velicina = 1 + K.VELICINA_PO_NIVOU * (math.min(nivo, 6) - 1)
	m:ScaleTo(self.velicina)
	m:PivotTo(CFrame.new())
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(self.delovi, d)
			table.insert(self.pomaci, d.CFrame)
		end
	end
	self.uMraku = false
	for _, d in self.delovi do
		if d.Material == Enum.Material.Neon and d.Name ~= "Lampica" then
			table.insert(self.svetleci, { deo = d, boja = d.Color })
		end
	end
	local h = Instance.new("Highlight")
	h.Name = "Obris"
	h.FillTransparency = 1
	h.OutlineColor = rgb(K.BOJA_VRSTE[vrsta] or K.BOJA_VRSTE.Tragac)
	h.OutlineTransparency = 0.15
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = m
	h.Parent = m
	self.obris = h
	self.jela = m
	self:pomeriJelu(12, 0, 0, 0)
	m.Parent = self.folder
end

function S.skloniJelu(self: Scena)
	if self.jela then
		self.jela:Destroy()
		self.jela = nil
	end
	for _, x in self.slotovi do
		if x.jela then
			x.jela:Destroy()
		end
	end
	self.slotovi = {}
	self.izabrana, self.pomak, self.kamX, self.siroko = 1, 0, 0, 0
	self.obris = nil
	self.svetla = nil
	self.lampice, self.svetleci, self.delovi, self.pomaci = {}, {}, {}, {}
	if #self.panjevi > 0 then
		for _, p in self.panjevi do
			p:Destroy()
		end
		table.clear(self.panjevi)
		local veliki = self.folder:FindFirstChild("Panj") :: BasePart?
		if veliki then
			veliki.Transparency = 0
			veliki.CastShadow = true
		end
	end
	self:pocisti()
end

-- ostaci pucanja: komadi, svetla koja kruže, stub
function S.pocisti(self: Scena)
	for _, k in self.komadi do
		k.deo:Destroy()
	end
	table.clear(self.komadi)
	for _, k in self.kugle do
		k:Destroy()
	end
	table.clear(self.kugle)
	if self.stub then
		self.stub:unisti()
		self.stub = nil
	end
	if self.nagrada then
		self.nagrada:unisti()
		self.nagrada = nil
	end
	self:svetloDole(Color3.new(), 0, 0, 0)
	self.bloom.Intensity = 0
	self.cest.dize.Rate = 0
	self.cest.uvis.Rate = 0
	self.cest.pada.TimeScale = 1
end

-- visina iznad panja, nagibi u radijanima
-- čestice i svetla stoje kod izabrane jele; siroko = preko cele grupe (tapovi)
local function pomeriNosace(self: Scena, siroko: boolean)
	local x = if siroko then 0 else self.pomak
	local n = self.nosaci
	n.cest.Size = Vector3.new(if siroko then self.razmak * (#self.slotovi - 1) + 2 else 2, 2.4, 2)
	n.cest.CFrame = PANJ * CFrame.new(x, 1.7, 0)
	self.dole.deo.CFrame = PANJ * CFrame.new(x, 0.35, -0.9)
	n.panj.CFrame = PANJ * CFrame.new(x, 0.1, -0.5)
	n.oko.CFrame = OSNOVA * CFrame.new(x, 0.3, 0)
	n.tacka.CFrame = PANJ * CFrame.new(x, 1.7, if siroko then 3.4 else 1.9)
	n.prednja.CFrame = PANJ * CFrame.new(x - 4.2, 3.6, 5.5)
end

local function sacuvajSlot(self: Scena, biom: string?)
	local stari = self.slotovi[self.izabrana]
	self.slotovi[self.izabrana] = {
		jela = self.jela, delovi = self.delovi, pomaci = self.pomaci, obris = self.obris, lampice = self.lampice, svetleci = self.svetleci,
		svetla = self.svetla,
		velicina = self.velicina, ukus = self.ukus, pomak = self.pomak, biom = biom or (if stari then stari.biom else "Sever"),
	}
end

function S.staviJelu(self: Scena, biom: string, vrsta: string, nivo: number, seme: number)
	self:skloniJelu()
	napraviJelu(self, biom, vrsta, nivo, seme)
	sacuvajSlot(self, biom)
	pomeriNosace(self, false)
end

-- jele jedna pored druge, svaka na svom panju
function S.staviGrupu(self: Scena, jele: { { vrsta: string, biom: string, nivo: number } }, seme: number)
	self:skloniJelu()
	local kam = workspace.CurrentCamera
	local uzak = kam ~= nil and kam.ViewportSize.X < kam.ViewportSize.Y * 1.3
	self.razmak = if uzak then K.GRUPA.razmakUzak else K.GRUPA.razmak
	local veliki = self.folder:FindFirstChild("Panj") :: BasePart?
	for i, j in jele do
		self.izabrana = i
		self.pomak = (i - (#jele + 1) / 2) * self.razmak
		napraviJelu(self, j.biom, j.vrsta, j.nivo, seme + i)
		sacuvajSlot(self, j.biom)
		if veliki then
			local p = veliki:Clone()
			p.Name = "PanjGrupe"
			local s = K.GRUPA.panj
			-- rezervni panj je položen valjak: njemu je visina po X
			p.Size = if p:IsA("Part") then Vector3.new(p.Size.X, p.Size.Y * s, p.Size.Z * s) else Vector3.new(p.Size.X * s, p.Size.Y, p.Size.Z * s)
			local od = veliki.CFrame.Position - OSNOVA.Position
			p.CFrame = OSNOVA * CFrame.new(self.pomak, 0, 0) * CFrame.Angles(0, i * 1.9, 0) * CFrame.new(od.X * s, od.Y, od.Z * s) * veliki.CFrame.Rotation
			p.Transparency = 0
			p.Parent = self.folder
			table.insert(self.panjevi, p)
		end
	end
	if veliki then
		veliki.Transparency = 1
		veliki.CastShadow = false
	end
	self.kamX = 0
	self.siroko = 1
	self:izaberi(1)
	pomeriNosace(self, true)
end

function S.broj(self: Scena): number
	return #self.slotovi
end

-- prebaci polja na jelu i (ostale ostaju kako stoje)
function S.izaberi(self: Scena, i: number)
	local x = self.slotovi[i]
	if not x or i == self.izabrana then
		return
	end
	sacuvajSlot(self)
	self.izabrana = i
	self.jela, self.delovi, self.pomaci, self.obris = x.jela, x.delovi, x.pomaci, x.obris
	self.lampice, self.svetleci, self.velicina, self.ukus, self.pomak = x.lampice, x.svetleci, x.velicina, x.ukus, x.pomak
	self.svetla = x.svetla
end

-- jela i dolazi na red: ostaci prethodne se sklone, ostale miruju
function S.naRedu(self: Scena, i: number)
	self:pocisti()
	self:mrak(false)
	self:izaberi(i)
	self.cest.grancice.Color = ColorSequence.new(rgb(K.BOJA_IGLICA[(self.slotovi[i] or self.slotovi[1]).biom] or K.BOJA_IGLICA.Sever))
	pomeriNosace(self, false)
end

-- kamera klizi ka izabranoj jeli ili ka celoj grupi
function S.vodiKameru(self: Scena, sve: boolean, dt: number)
	if #self.slotovi < 2 then
		return
	end
	local u = 1 - math.exp(-dt * K.GRUPA.kamera)
	self.kamX += ((if sve then 0 else self.pomak) - self.kamX) * u
	self.siroko += ((if sve then 1 else 0) - self.siroko) * u
end

function S.pomeriJelu(self: Scena, visina: number, nagibX: number, okret: number, nagibZ: number)
	if #self.delovi == 0 then
		return
	end
	local osnova = panj(self) * CFrame.new(0, visina, 0) * CFrame.Angles(nagibX, okret, nagibZ) * CFrame.Angles(0, math.rad(K.JELA_OKRET), 0)
	local cf: { CFrame } = table.create(#self.delovi, CFrame.new())
	for i, p in self.pomaci do
		cf[i] = osnova * p
	end
	workspace:BulkMoveTo(self.delovi, cf, Enum.BulkMoveMode.FireCFrameChanged)
end

local function obojiLampicu(l: Lampica, boja: Color3?, crna: boolean)
	if l.boja == boja and l.crna == crna then
		return
	end
	l.boja = boja
	l.crna = crna
	local d = l.deo
	if crna then
		d.Material = Enum.Material.SmoothPlastic
		d.Color = rgb(K.BOJA_LAMPICE.Secret)
		d.Transparency = 0
	elseif boja then
		d.Material = Enum.Material.Neon
		d.Color = boja
		d.Transparency = 0
	else
		d.Material = Enum.Material.SmoothPlastic
		d.Color = UGASENA
		d.Transparency = 0.15
	end
end

-- upaljeno 0..1: koliko lampica od dna gori (tapovi), u boji sjaja jele
function S.lampiceTap(self: Scena, upaljeno: number, vrsta: string)
	local b = rgb(K.BOJA_VRSTE[vrsta] or K.BOJA_VRSTE.Tragac)
	for _, l in self.lampice do
		local gori = l.mesto <= upaljeno and upaljeno > 0
		obojiLampicu(l, if gori then b else nil, false)
	end
end

-- nova boja se penje od dna ka vrhu; u 0..1
function S.lampiceBoja(self: Scena, boja: Color3?, crna: boolean, u: number)
	for _, l in self.lampice do
		if l.mesto <= u then
			obojiLampicu(l, boja, crna)
		end
	end
end

local function pali(x: Svetla?, da: boolean)
	if x then
		x.zadnje.Enabled = da
		x.gornje.Enabled = da
		x.oreol.Enabled = da
	end
end

-- Secret: u mraku ne sija ništa, ni prstenovi, ni fenjer na vrhu, ni svetla koja kruže
function S.mrak(self: Scena, da: boolean)
	if self.uMraku == da then
		return
	end
	self.uMraku = da
	-- jele koje čekaju se ugase zajedno sa izabranom
	for i, ceka in self.slotovi do
		if i ~= self.izabrana and ceka.jela then
			for _, x in ceka.svetleci do
				x.deo.Material = if da then Enum.Material.SmoothPlastic else Enum.Material.Neon
				x.deo.Color = if da then Color3.new() else x.boja
			end
			for _, l in ceka.lampice do
				if da then
					l.pre = l.boja
					obojiLampicu(l, nil, false)
				else
					obojiLampicu(l, l.pre, false)
				end
			end
			pali(ceka.svetla, not da)
			if ceka.obris then
				ceka.obris.Enabled = not da
			end
		end
	end
	if self.jela then
		pali(self.svetla, not da)
	end
	if da then
		self.bloom.Intensity = 0
		if self.obris then
			self.obris.FillTransparency = 1
		end
	end
	for _, x in self.svetleci do
		x.deo.Material = if da then Enum.Material.SmoothPlastic else Enum.Material.Neon
		x.deo.Color = if da then Color3.new() else x.boja
	end
	for _, k in self.kugle do
		k.Transparency = if da then 1 else 0
		local tr = k:FindFirstChildOfClass("Trail")
		if tr then
			tr.Enabled = not da
		end
	end
end

-- Naboj izabrane jele: n 0..1 (kratko i preko 1 na sam klik). Lice, kristali i vrh, telo jele, svetlo i oreol iza nje
-- jačaju zajedno, u istoj boji.
function S.napuni(self: Scena, boja: Color3, n: number)
	if self.uMraku or not self.jela then
		return
	end
	local m = math.min(n, 1)
	local sv = self.svetla
	if sv then
		sv.zadnje.Color = boja
		sv.zadnje.Brightness = 0.8 + 3.6 * n
		sv.zadnje.Range = 8 + 6 * m
		sv.slika.ImageColor3 = boja
		sv.slika.ImageTransparency = math.max(0.45, 0.85 - 0.35 * n)
		sv.oreol.Size = UDim2.fromScale(4.8 + 2 * n, 4.8 + 2 * n)
	end
	-- neon: od prigušene boje, preko pune, do skoro usijane
	local tamno = 0.4 + 0.6 * math.min(1, m / 0.6)
	local sjaj = Color3.new(boja.R * tamno, boja.G * tamno, boja.B * tamno):Lerp(Color3.new(1, 1, 1), 0.12 * math.max(0, m - 0.6) / 0.4)
	for _, x in self.svetleci do
		if x.boja ~= sjaj then
			x.boja = sjaj
			x.deo.Color = sjaj
		end
	end
	if self.obris then
		self.obris.FillColor = boja
		self.obris.FillTransparency = 1 - 0.1 * m * m
	end
	self.bloom.Intensity = 0.04 + 0.16 * n -- malo: jači zamuti jelu
end

function S.bojaObrisa(self: Scena, boja: Color3, providnost: number)
	if self.obris then
		self.obris.OutlineColor = boja
		self.obris.OutlineTransparency = providnost
	end
end

------------------------------------------------------------------ svetlo i kamera
-- mrak 0..1 (1 = sve ugašeno), crveno 0..1 (Mythic nebo), belo 0..1 (Secret crno-belo)
-- naboj 0..1: cela čistina se oboji sjajem jele, a obično prednje svetlo popusti da sneg ne pobeli
function S.svetlo(self: Scena, boja: Color3, jacina: number, mrak: number, crveno: number, belo: number, naboj: number?)
	local q = math.clamp(naboj or 0, 0, 1)
	local u = self.ukus
	local s = 1 - mrak
	local amb = rgb(u.ambijent):Lerp(Color3.fromRGB(110, 26, 24), crveno * 0.7)
		:Lerp(Color3.new(boja.R * 0.6, boja.G * 0.6, boja.B * 0.6), 0.75 * q * q)
	local a = Color3.new(amb.R * s, amb.G * s, amb.B * s)
	Lighting.Ambient = a
	Lighting.OutdoorAmbient = a
	Lighting.Brightness = 1.1 * s
	if self.atm then
		local m = rgb(u.magla):Lerp(Color3.fromRGB(150, 18, 16), crveno)
		local c = Color3.new(m.R * s, m.G * s, m.B * s)
		self.atm.Color = c
		self.atm.Decay = c
	end
	self.svetloJele.Color = boja
	self.svetloJele.Brightness = jacina * (if mrak > 0.5 then 0 else 1)
	self.svetloPrednje.Color = rgb(u.svetlo)
	self.svetloJele.Range = 15 + 9 * q
	self.svetloPrednje.Brightness = 1.5 * s * (1 - 0.55 * q)
	self.filter.Saturation = -belo
	self.filter.Contrast = 0.12 * belo
	self.filter.Brightness = -0.35 * math.max(0, (mrak - 0.7) / 0.3) -- crna nagrada (0,65) ne gasi svoj beli obris
end

-- blizu 0..1, tres u studovima; trzaj = cimanje na zvonce (studovi, + je udesno), udar = kratko suženje kadra (stepeni)
function S.kadar(self: Scena, blizu: number, tres: number, t: number, trzaj: number, udar: number?)
	local kam = workspace.CurrentCamera
	if not kam then
		return
	end
	local V = K.KAMERA
	local vp = kam.ViewportSize
	-- uzak ekran (uspravan telefon): odmakni se da jela stane po širini
	local uzak = math.max(1, 1.05 / math.max(0.4, vp.X / math.max(1, vp.Y)))
	local d = (V.daljina - V.blize * blizu) * uzak * (1 + (self.velicina - 1) * 0.7)
	if self.siroko > 0.001 then
		-- sve jele u kadru: pola niza + pola jele, po širini ekrana
		local pola = self.razmak * (#self.slotovi - 1) / 2 + 1.9
		local odnos = vp.X / math.max(1, vp.Y)
		local dg = math.min(K.GRUPA.najdalje, math.max(V.daljina, pola / (math.tan(math.rad(V.fov / 2)) * odnos)))
		d += (dg - d) * self.siroko
	end
	local meta = PANJ * Vector3.new(self.kamX, V.sredina * self.velicina - 0.1 - V.spusti, 0)
	local lebdi = Vector3.new(0.16 * math.sin(t * 0.35), 0.07 * math.sin(t * 0.5), 0)
	local poz = meta + Vector3.new(0, V.visina + V.spusti, d) + lebdi
	local sx, sy = T.sum(t, 1) * tres, T.sum(t, 2) * tres
	kam.CameraType = Enum.CameraType.Scriptable
	kam.FieldOfView = V.fov - (udar or 0)
	kam.CFrame = CFrame.lookAt(poz, meta)
		* CFrame.new(sx + trzaj, sy - math.abs(trzaj) * 0.55, 0)
		* CFrame.Angles(0, 0, T.sum(t, 3) * tres * 0.12 - trzaj * 0.075)
	kam.Focus = CFrame.new(meta)
end

------------------------------------------------------------------ udarci
function S.tapni(self: Scena, i: number)
	self.cest.sneg:Emit(math.ceil((10 + 6 * i) * CESTICA))
	self.cest.grancice:Emit(math.ceil((3 + 3 * i) * CESTICA))
	self.cest.varnice:Emit(math.ceil((6 + 6 * i) * CESTICA))
	self.cest.prah:Emit(math.ceil((2 + i) * CESTICA))
end

-- trzaj na zvonce, jacina 0..1
function S.otresi(self: Scena, jacina: number)
	local j = jacina * CESTICA
	self.cest.sneg:Emit(math.ceil(3 + 9 * j))
	self.cest.grancice:Emit(math.ceil(1 + 4 * j))
	self.cest.varnice:Emit(math.ceil(2 + 9 * j))
	self.cest.prah:Emit(math.ceil(1 + 2 * j))
end

function S.dize(self: Scena, boja: number)
	self.cest.dize.Rate = if boja <= 0 then 0 else (4 + 9 * boja) * CESTICA
end

function S.bojaVarnica(self: Scena, boja: Color3)
	self.cest.varnice.Color = ColorSequence.new(boja)
end

-- boja = sjaj jele (NE retkost: nagrada je još tajna)
function S.pukni(self: Scena, biom: string, vrsta: string, retkost: string, boja: Color3)
	self:bojaVarnica(boja)
	local r = K.RETKOST[retkost] or K.RETKOST.Common
	if self.jela then
		self.jela:Destroy()
		self.jela = nil
		self.obris = nil
		self.svetla = nil
		table.clear(self.lampice)
		table.clear(self.svetleci)
		table.clear(self.delovi)
		table.clear(self.pomaci)
	end
	local v = 0.7 + 0.3 * r.nivo / 7
	self.cest.grancice:Emit(math.ceil(46 * v * CESTICA))
	self.cest.sneg:Emit(math.ceil(60 * v * CESTICA))
	self.cest.oblak:Emit(math.ceil(12 * v * CESTICA))
	self.cest.varnice:Emit(math.ceil(26 * CESTICA))
	self.cest.dize.Rate = 0
	-- svetla iz lestvice se ugase: dok je nagrada crna, ništa ne odaje šta je
	self.bloom.Intensity = 0
	for _, k in self.kugle do
		k:Destroy()
	end
	table.clear(self.kugle)
	if r.nivo >= 3 then
		self.cest.pada.TimeScale = 0.35 -- sneg pada sporije
	end

	-- komadi: opšti + iz bioma + iz vrste
	local vrsteKomada = table.clone(K.KOMADI.svuda)
	for _, izvor in { biom, vrsta, biom } do
		for _, k in K.KOMADI[izvor] or {} do
			table.insert(vrsteKomada, k)
		end
	end
	local n = math.ceil(r.komada * (if telefon then 0.75 else 1))
	for i = 1, n do
		local ime = "Otv_" .. vrsteKomada[(i * 7 + self.seme) % #vrsteKomada + 1]
		local d = MJ.deo(ime)
		if not d then
			local p = Instance.new("Part")
			p.Size = Vector3.new(0.3 + 0.3 * T.kocka(i, 8), 0.12, 0.2)
			p.Color = if i % 3 == 0 then Color3.fromRGB(236, 241, 252) elseif i % 4 == 0 then Color3.fromRGB(120, 86, 58) else rgb(K.BOJA_IGLICA[biom] or K.BOJA_IGLICA.Sever)
			mirno(p)
			d = p
		end
		local deo = d :: BasePart
		local grana = string.find(ime, "Grana") ~= nil
		if grana or ime == "Otv_Kristal" then
			local sa = deo:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa:Destroy() -- jednobojno: iglice u boji bioma, kristal kao komad sjaja
			end
			deo.Material = if grana then Enum.Material.SmoothPlastic else Enum.Material.Neon
			deo.Color = if grana then rgb(K.BOJA_IGLICA[biom] or K.BOJA_IGLICA.Sever) else boja
		end
		deo.Size *= 0.85 + 0.5 * T.kocka(i, 9)
		deo.CastShadow = false
		local k = T.komad(i, n, self.seme)
		local a = math.atan2(k.vz, k.vx)
		local od = Vector3.new(math.cos(a) * k.r * 0.7, K.PANJ_VISINA + 0.4 + 2.3 * k.visina * self.velicina, math.sin(a) * k.r * 0.7)
		deo.CFrame = OSNOVA * CFrame.new(self.pomak, 0, 0) * CFrame.new(od)
		deo.Parent = self.folder
		table.insert(self.komadi, { deo = deo, k = k, od = od })
	end
end

------------------------------------------------------------------ nagrada
function S.staviNagradu(self: Scena, n: Nagrada.Nagrada, vrsta: string)
	if self.nagrada then
		self.nagrada:unisti()
	end
	self.nagrada = Nagrada.nova(self.folder, n, vrsta)
	self:pomeriNagradu(CFrame.new(0, -60, 0))
end

-- pomeraj od mesta iznad panja
function S.pomeriNagradu(self: Scena, cf: CFrame)
	if self.nagrada then
		self.nagrada:pomeri(panj(self) * CFrame.new(0, K.CRNO.visina, 0) * cf)
	end
end

function S.otkrijNagradu(self: Scena, retkost: string, boja: Color3)
	local r = K.RETKOST[retkost] or K.RETKOST.Common
	if self.nagrada then
		self.nagrada:otkrij(self.folder)
	end
	self.cest.iskre.Color = ColorSequence.new(boja)
	self.cest.iskre:Emit(math.ceil(r.iskri * CESTICA))
	self:bojaVarnica(boja)
	self.cest.varnice:Emit(math.ceil((20 + 8 * r.nivo) * CESTICA))
	self.cest.sneg:Emit(math.ceil(24 * CESTICA))
	self.cest.uvis.Color = ColorSequence.new(boja)
	self.cest.uvis.Rate = (7 + 4 * r.nivo) * CESTICA
end

-- snop ispod, zraci i sjaj iza nagrade; jacina 0 = ugašeno
function S.svetloDole(self: Scena, boja: Color3, jacina: number, zraci: number, t: number)
	local d = self.dole
	d.zraci.Enabled = jacina > 0.01
	d.svetlo.Brightness = 2 * jacina
	d.svetlo.Color = boja
	d.snop.Enabled = jacina > 0.01
	d.snop.Color = ColorSequence.new(boja)
	local j = math.clamp(jacina, 0, 1)
	d.snop.Transparency = niz({ { 0, 1 - 0.85 * j }, { 0.55, 1 - 0.45 * j }, { 1, 1 } })
	d.slika.ImageColor3 = boja
	d.slika.ImageTransparency = 1 - 0.7 * zraci * j
	d.slika.Rotation = t * 9
	d.sjaj.ImageColor3 = boja
	d.sjaj.ImageTransparency = 1 - 0.5 * j
end

function S.posleOtkrivanja(self: Scena, t: number, boja: Color3)
	if self.nagrada then
		self.nagrada:posle(t, boja)
	end
end

-- t = vreme od pucanja (već usporeno ako treba)
function S.pomeriKomade(self: Scena, t: number)
	local n = #self.komadi
	if n == 0 then
		return
	end
	local delovi: { BasePart } = {}
	local cf: { CFrame } = {}
	for i, x in self.komadi do
		local dx, y, dz, ugao = T.putanja(x.k, t, x.od.Y, 0.08)
		local osa = Vector3.new(x.k.ox, x.k.oy, x.k.oz)
		delovi[i] = x.deo
		cf[i] = OSNOVA * CFrame.new(self.pomak + x.od.X + dx, y, x.od.Z + dz)
			* CFrame.fromAxisAngle(if osa.Magnitude > 0.05 then osa.Unit else Vector3.yAxis, ugao)
	end
	workspace:BulkMoveTo(delovi, cf, Enum.BulkMoveMode.FireCFrameChanged)
end

------------------------------------------------------------------ svetla koja kruže (Epic i više) i stub
function S.kruzi(self: Scena, broj: number, boja: Color3, t: number, jacina: number)
	while #self.kugle < broj do
		local p = Instance.new("Part")
		p.Name = "Kugla"
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.CastShadow = false
		mirno(p)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.07, 0)
		a0.Parent = p
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.07, 0)
		a1.Parent = p
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = 0.45
		tr.LightEmission = 1
		tr.LightInfluence = 0
		tr.FaceCamera = true
		tr.Transparency = niz({ { 0, 0.25 }, { 1, 1 } })
		tr.Parent = p
		p.CFrame = panj(self)
		p.Parent = self.folder
		table.insert(self.kugle, p)
	end
	for i, p in self.kugle do
		local a = t * (1.5 + 0.12 * (i % 3)) + i / #self.kugle * math.pi * 2
		local r = (2.5 + 0.5 * math.sin(t * 1.3 + i * 2)) * (0.4 + 0.6 * jacina)
		p.Size = Vector3.one * math.max(0.02, (0.13 + 0.07 * T.kocka(i, 11)) * jacina)
		p.Color = boja
		p.CFrame = panj(self) * CFrame.new(math.cos(a) * r, 1.6 + 1.2 * math.sin(t * 0.9 + i * 1.7), math.sin(a) * r)
		local tr = p:FindFirstChildOfClass("Trail")
		if tr then
			tr.Color = ColorSequence.new(boja)
		end
	end
end

function S.stubSvetla(self: Scena, retkost: string, jacina: number)
	local s = self.stub
	if not s then
		s = Stub.napravi(self.folder, (panj(self) * CFrame.new(0, -0.1, -0.8)).Position, retkost, 46, if retkost == "Secret" then 3.8 else 2.6)
		self.stub = s
	end
	if s then
		s:jacina(jacina)
	end
end

return table.freeze({ nova = S.nova, SJAJ = SJAJ })
