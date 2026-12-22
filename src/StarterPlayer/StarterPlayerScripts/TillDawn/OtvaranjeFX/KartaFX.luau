--!strict
--[[
	KARTA FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — sve što je na ekranu, ne u svetu

	ScreenGui TillDawn_OtvaranjeFX (DisplayOrder 90): zatamnjenje, blesak, zraci, karta nagrade, uputstvo "Tap the tree!".
	Donjih 18 % ekrana ostaje prazno za dugmad teme Otvaranje. Tekst je na engleskom.
	Slike su iz KonfigFX.TEKSTURE; dok nisu upisane, karta ima običan taman okvir.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local FX = TD:WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local T = require(FX:WaitForChild("TokFX"))
local MJ = require(FX:WaitForChild("ModelJele"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

export type Nagrada = {
	tip: "Powerup" | "Skin",
	id: string,
	retkost: string,
	ime: string,
	opis: string,
	ikona: string?,
	nov: boolean?,
	slot: string?,
	smePreskok: boolean?,
}

local C = {}
C.__index = C

local ODNOS = 512 / 720 -- širina/visina karte
local VISINA = 0.6 -- deo visine ekrana
local SREDINA = 0.43

type Polja = {
	gui: ScreenGui,
	dugme: TextButton,
	crno: Frame,
	blesakF: Frame,
	zraci: ImageLabel,
	karta: Frame,
	lice: Frame,
	podloga: ImageLabel,
	ivica: ImageLabel,
	okvir: UIStroke,
	uputstvo: TextLabel,
	tacke: { Frame },
	nov: TextLabel,
	ime: TextLabel,
	retkost: TextLabel,
	opis: TextLabel,
	ikonaMesto: Frame,
	okretac: Model?,
	krug: boolean, -- skin se okreće u krug, vrh jele se samo njiše (lice uvek napred)
	bojaRetkosti: Color3,
}
export type Karta = typeof(setmetatable({} :: Polja, C))

local function slika(ime: string, osobine: { [string]: any }, roditelj: Instance): ImageLabel
	osobine.BackgroundTransparency = 1
	osobine.Image = K.TEKSTURE[ime]
	return Stil.napravi("ImageLabel", osobine, roditelj)
end

local function tekst(osobine: { [string]: any }, najvise: number, roditelj: Instance): TextLabel
	osobine.TextScaled = true
	local t = Stil.tekst(osobine, roditelj)
	Stil.napravi("UITextSizeConstraint", { MaxTextSize = najvise, MinTextSize = 9 }, t)
	return t
end

-- Boja retkosti za tekst i ivicu na tamnoj karti: Secret je skoro crn, pa dobija belu.
local function vidljiva(retkost: string): Color3
	if retkost == "Secret" then
		return Color3.fromRGB(236, 238, 248)
	end
	return KS.BOJA_RETKOSTI[retkost] or KS.BOJA_RETKOSTI.Common
end

function C.nova(): Karta
	local gui = Stil.napravi("ScreenGui", {
		Name = "TillDawn_OtvaranjeFX",
		DisplayOrder = 90,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, nil) :: ScreenGui

	-- Modal: u prvom licu oslobodi miš dok predstava traje
	local dugme = Stil.napravi("TextButton", {
		Name = "Tap", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Modal = true, ZIndex = 1,
	}, gui) :: TextButton

	local zraci = slika("Zraci", {
		Name = "Zraci", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, SREDINA), Size = UDim2.fromScale(1.5, 1.5),
		SizeConstraint = Enum.SizeConstraint.RelativeYY, ImageTransparency = 1, ZIndex = 2,
	}, gui)

	local karta = Stil.napravi("Frame", {
		Name = "Karta", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, SREDINA),
		Size = UDim2.fromScale(VISINA * ODNOS, VISINA), SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = Color3.fromRGB(30, 23, 18), BackgroundTransparency = if K.TEKSTURE.Karta_Podloga == "" then 0 else 1,
		BorderSizePixel = 0, Visible = false, ZIndex = 4,
	}, gui) :: Frame
	Stil.uglovi(karta, UDim.new(0.05, 0))
	local okvir = Stil.ivica(karta, nil, 4, 0)
	okvir.Enabled = K.TEKSTURE.Karta_Ivica == ""
	local podloga = slika("Karta_Podloga", { Name = "Podloga", Size = UDim2.fromScale(1, 1), ZIndex = 4 }, karta)
	local ivica = slika("Karta_Ivica", { Name = "Ivica", Size = UDim2.fromScale(1, 1), ZIndex = 5 }, karta)

	local lice = Stil.napravi("Frame", { Name = "Lice", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, karta) :: Frame
	local ikonaMesto = Stil.napravi("Frame", {
		Name = "Ikona", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.11), Size = UDim2.fromScale(0.68, 0.4),
		BackgroundColor3 = Color3.fromRGB(10, 11, 15), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 6,
	}, lice) :: Frame
	Stil.uglovi(ikonaMesto, UDim.new(0.06, 0))
	local retkost = tekst({
		Name = "Retkost", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.8, 0.06),
		FontFace = Stil.FONT_JAK, ZIndex = 7,
	}, 26, lice)
	local ime = tekst({
		Name = "Ime", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.59), Size = UDim2.fromScale(0.86, 0.12),
		FontFace = Stil.FONT_NASLOV, ZIndex = 7,
	}, 44, lice)
	local opis = tekst({
		Name = "Opis", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.8, 0.2),
		TextColor3 = Color3.fromRGB(214, 208, 196), TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7,
	}, 22, lice)
	local nov = tekst({
		Name = "Nov", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.9, 0.07), Size = UDim2.fromScale(0.34, 0.085),
		Text = "NEW", FontFace = Stil.FONT_JAK, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(178, 44, 38),
		TextColor3 = Color3.fromRGB(255, 244, 230), Rotation = 9, Visible = false, ZIndex = 8,
	}, 26, lice)
	Stil.uglovi(nov, UDim.new(0.25, 0))

	local uputstvo = tekst({
		Name = "Uputstvo", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.fromScale(0.6, 0.06),
		Text = "Tap the tree!", FontFace = Stil.FONT_JAK, TextStrokeTransparency = 0.5, TextTransparency = 1, ZIndex = 3,
	}, 32, gui)
	local tacke: { Frame } = {}
	for i = 1, K.TAPOVA do
		local f = Stil.napravi("Frame", {
			Name = "Tacka" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - (K.TAPOVA + 1) / 2) * 26, 0.81, 0),
			Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.fromRGB(70, 74, 84), BorderSizePixel = 0,
			BackgroundTransparency = 1, ZIndex = 3,
		}, gui) :: Frame
		Stil.uglovi(f, UDim.new(1, 0))
		table.insert(tacke, f)
	end

	local blesakF = Stil.napravi("Frame", {
		Name = "Blesak", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10,
	}, gui) :: Frame
	local crno = Stil.napravi("Frame", {
		Name = "Crno", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 5, 8), BackgroundTransparency = 1,
		BorderSizePixel = 0, ZIndex = 11,
	}, gui) :: Frame

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local polja: Polja = {
		gui = gui, dugme = dugme, crno = crno, blesakF = blesakF, zraci = zraci, karta = karta, lice = lice, podloga = podloga,
		ivica = ivica, okvir = okvir, uputstvo = uputstvo, tacke = tacke, nov = nov, ime = ime, retkost = retkost, opis = opis,
		ikonaMesto = ikonaMesto, okretac = nil, krug = false, bojaRetkosti = Color3.new(1, 1, 1),
	}
	return setmetatable(polja, C)
end

------------------------------------------------------------------ ikona: slika, 3D model skina, ili vrh jele koji se okreće
local function pogled(mesto: Frame, model: Model): Model
	local vf = Stil.napravi("ViewportFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 150, 160),
		LightColor = Color3.fromRGB(255, 236, 210), LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = 6,
	}, mesto) :: ViewportFrame
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vf
	vf.CurrentCamera = cam
	local cf, vel = model:GetBoundingBox()
	model.WorldPivot = cf
	model:PivotTo(CFrame.new())
	model.Parent = vf
	local d = vel.Magnitude / 2 / math.tan(math.rad(15)) * 0.98
	cam.CFrame = CFrame.lookAt(Vector3.new(0, d * 0.16, d), Vector3.zero)
	return model
end

local function modelNagrade(n: Nagrada, vrsta: string): Model?
	local modeli = FX:FindFirstChild("Modeli")
	local skinovi = if modeli then modeli:FindFirstChild("Skinovi") else nil
	local s = if n.tip == "Skin" and skinovi then skinovi:FindFirstChild(n.id, true) else nil
	if s and s:IsA("Model") then
		return s:Clone()
	end
	local m = Instance.new("Model")
	local ukus = K.UKUS[vrsta] or K.UKUS.Tragac
	for _, sufiks in { "", "_Sjaj" } do
		local ime = "Vrh_" .. ukus.vrh .. sufiks
		local d = MJ.deo(ime)
		if d then
			MJ.postavi(d, ime, CFrame.Angles(0, math.rad(K.JELA_OKRET), 0))
			if sufiks ~= "" then
				d.Material = Enum.Material.Neon
				local b = K.BOJA_VRSTE[vrsta] or K.BOJA_VRSTE.Tragac
				d.Color = Color3.fromRGB(b[1], b[2], b[3])
			end
			d.Parent = m
		end
	end
	if #m:GetChildren() == 0 then
		m:Destroy()
		return nil
	end
	return m
end

function C.popuni(self: Karta, n: Nagrada, vrsta: string)
	local b = vidljiva(n.retkost)
	self.bojaRetkosti = b
	self.retkost.Text = string.upper(n.retkost)
	self.retkost.TextColor3 = b
	self.ime.Text = n.ime
	self.opis.Text = n.opis
	self.nov.Visible = n.nov == true
	self.ivica.ImageColor3 = b
	self.okvir.Color = b
	self.zraci.ImageColor3 = b
	self.ikonaMesto:ClearAllChildren()
	Stil.uglovi(self.ikonaMesto, UDim.new(0.06, 0))
	self.okretac = nil
	self.krug = n.tip == "Skin"
	if n.ikona and n.ikona ~= "" then
		Stil.napravi("ImageLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = n.ikona, ScaleType = Enum.ScaleType.Fit, ZIndex = 6,
		}, self.ikonaMesto)
	else
		local m = modelNagrade(n, vrsta)
		if m then
			self.okretac = pogled(self.ikonaMesto, m)
		end
	end
end

-- t = s od pucanja; do = kad je karta mirna; pocetak = gde je jela na ekranu (0..1)
function C.nacrtaj(self: Karta, t: number, mirna: number, spinova: number, zraci: number, pocetak: Vector2)
	local kreni = math.min(0.22, mirna * 0.2)
	local u = math.clamp((t - kreni) / (mirna - kreni), 0, 1)
	self.karta.Visible = t >= kreni
	if t < kreni then
		return
	end
	-- izleti iz jele, malo iznad mesta, pa sedne
	local izlet = T.odskok(math.clamp(u / 0.55, 0, 1))
	local v = 0.12 + 0.88 * izlet
	-- okret uspori ka kraju i uvek završi licem
	local ugao = -((1 - math.clamp(u / 0.85, 0, 1)) ^ 2.4) * (spinova * 2 + 1) * math.pi
	local c = math.cos(ugao)
	local sirina = math.max(0.03, math.abs(c))
	self.karta.Size = UDim2.fromScale(VISINA * ODNOS * v * sirina, VISINA * v)
	local x = pocetak.X + (0.5 - pocetak.X) * T.glatko(u / 0.5)
	local y = pocetak.Y + (SREDINA - pocetak.Y) * izlet
	local smiri = math.max(0, t - mirna * 0.85)
	self.karta.Position = UDim2.fromScale(x, y + 0.006 * math.sin(smiri * 1.7))
	self.karta.Rotation = 7 * math.exp(-smiri * 2.6) * math.sin(smiri * 9) + 1.1 * math.sin(smiri * 1.1)
	local napred = c >= 0
	self.lice.Visible = napred and sirina > 0.4
	self.podloga.Image = if napred then K.TEKSTURE.Karta_Podloga else K.TEKSTURE.Karta_Ledja
	self.zraci.ImageTransparency = 1 - 0.75 * zraci * T.glatko((u - 0.3) / 0.5)
	self.zraci.Rotation = t * 9
	local m = self.okretac
	if m then
		m:PivotTo(CFrame.Angles(math.rad(6), if self.krug then t * 0.9 else 0.6 * math.sin(t * 1.1), 0))
	end
end

-- karta ode u ranac (dole levo), u 0..1
function C.odlazak(self: Karta, u: number)
	local g = u * u
	local v = 1 - 0.88 * g
	self.lice.Visible = v > 0.45
	self.karta.Size = UDim2.fromScale(VISINA * ODNOS * v, VISINA * v)
	self.karta.Position = UDim2.fromScale(0.5 - 0.44 * g, SREDINA - 0.12 * math.sin(math.pi * u) + 0.5 * g)
	self.karta.Rotation = -28 * g
	self.zraci.ImageTransparency = math.max(self.zraci.ImageTransparency, u)
end

function C.tapovi(self: Karta, broj: number, vidljivo: number, t: number)
	self.uputstvo.TextTransparency = 1 - vidljivo * (0.8 + 0.2 * math.sin(t * 4))
	self.uputstvo.TextStrokeTransparency = 1 - 0.5 * vidljivo
	for i, f in self.tacke do
		f.BackgroundTransparency = 1 - vidljivo
		f.BackgroundColor3 = if i <= broj then Color3.fromRGB(255, 200, 110) else Color3.fromRGB(70, 74, 84)
	end
end

function C.blesak(self: Karta, boja: Color3, jacina: number)
	self.blesakF.BackgroundColor3 = boja
	self.blesakF.BackgroundTransparency = 1 - jacina
end

function C.zatamni(self: Karta, jacina: number)
	self.crno.BackgroundTransparency = 1 - jacina
end

function C.ocisti(self: Karta)
	self.karta.Visible = false
	self.zraci.ImageTransparency = 1
	self.blesakF.BackgroundTransparency = 1
	self:tapovi(0, 0, 0)
	self.ikonaMesto:ClearAllChildren()
	self.okretac = nil
end

function C.unisti(self: Karta)
	self.gui:Destroy()
end

return table.freeze({ nova = C.nova })
