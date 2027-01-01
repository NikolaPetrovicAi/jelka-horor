--!strict
--[[
	MODEL 3D  (ModuleScript u StarterPlayerScripts.TillDawn.Prodavnica) — klijent

	Jela ili skin kao pravi 3D model u prozoru (ViewportFrame): blago se njiše levo-desno i svetli kao pri otvaranju.
	U ViewportFrame-u nema pravih svetala ni sjaja, zato su oreol i zraci slike iza modela, a lampice i kristali trepere.

	  Model3D.napravi(roditelj, mere, { jela | skin | zlatniFenjer, biom, nivo, boja }, faza) -> uspelo
	false = modela nema (pozivalac nacrta sliku). Model radi samo dok se vidi; gasi se sam kad se roditelj obriše.
]]

local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TD = RS:WaitForChild("TillDawn")
local FX = TD:WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local MJ = require(FX:WaitForChild("ModelJele"))
local Mere = require(FX:WaitForChild("MereFX"))
local T = require(FX:WaitForChild("TokFX"))

-- dole = koliki deo modela odozdo ostaje van slike (čudovište se vidi od pojasa)
export type Opis = { jela: boolean?, skin: string?, zlatniFenjer: boolean?, dole: number?, biom: string, nivo: number, boja: Color3 }

local M = {}

local BELA = Color3.new(1, 1, 1)
local ZLATO = Color3.fromRGB(255, 190, 70) -- kao VIP fenjer u igri (Nosenje)
local VIDNO_POLJE = 24
local NJIHANJE = math.rad(32)
local PERIOD = 7 -- s, levo pa desno
local PO_SEKUNDI = 30

type Zivo = {
	okvir: ViewportFrame,
	kamera: Camera,
	sredina: Vector3,
	daljina: number,
	okret: number,
	faza: number,
	oreol: ImageLabel,
	zraci: ImageLabel,
	sjaj: ImageLabel,
	slabije: number, -- skin: manje svetla preko modela, da se vidi tekstura
	neon: { { deo: BasePart, boja: Color3, seme: number, belo: number } },
}
local zivi: { Zivo } = {}
local veza: RBXScriptConnection? = nil

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function vidiSe(z: Zivo): boolean
	local o: Instance? = z.okvir
	while o and o:IsA("GuiObject") do
		if not o.Visible then
			return false
		end
		if o:IsA("ScrollingFrame") then
			local a, b = z.okvir.AbsolutePosition.Y, o.AbsolutePosition.Y
			if a + z.okvir.AbsoluteSize.Y < b or a > b + o.AbsoluteSize.Y then
				return false
			end
		end
		o = o.Parent
	end
	return true
end

local function pomeri(z: Zivo, t: number)
	local f = (t / PERIOD + z.faza) * math.pi * 2
	local ugao = z.okret + math.sin(f) * NJIHANJE
	-- kruži kamera zajedno sa svetlom: isto izgleda kao da se model okreće, a pomera se samo jedna stvar
	local smer = CFrame.Angles(0, ugao, 0) * CFrame.Angles(-math.rad(7), 0, 0)
	z.kamera.CFrame = CFrame.new(z.sredina) * smer * CFrame.new(0, 0, z.daljina)
	z.okvir.LightDirection = smer:VectorToWorldSpace(Vector3.new(-0.45, -0.75, -0.8))
	local dah = 0.5 + 0.5 * math.sin(t * 1.9 + z.faza * 9)
	z.oreol.ImageTransparency = 0.3 + 0.22 * dah
	z.zraci.ImageTransparency = 0.5 + 0.25 * (1 - dah)
	z.sjaj.ImageTransparency = 0.72 + 0.12 * dah + z.slabije
	for _, n in z.neon do
		local s = 0.5 + 0.5 * math.sin(t * 2.6 + n.seme)
		n.deo.Color = n.boja:Lerp(BELA, 0.05 + n.belo * s * s)
	end
end

local proslo = 0
local function korak()
	local t = os.clock()
	if t - proslo < 1 / PO_SEKUNDI then
		return
	end
	proslo = t
	for i = #zivi, 1, -1 do
		local z = zivi[i]
		if not z.okvir:IsDescendantOf(game) then
			table.remove(zivi, i)
		elseif vidiSe(z) then
			pomeri(z, t)
		end
	end
	if #zivi == 0 and veza then
		veza:Disconnect()
		veza = nil
	end
end

-- lampice raspoređene kao pri otvaranju (ScenaFX)
local function lampice(m: Model, biom: string, nivo: number, boja: Color3)
	local mesta = Mere.LAMPICE[biom] or Mere.LAMPICE.Sever
	for _, i in T.izaberiLampice(#mesta, T.brojLampica(nivo)) do
		local p = Vector3.new(mesta[i][1], mesta[i][2], mesta[i][3])
		local napolje = Vector3.new(p.X, 0, p.Z)
		if napolje.Magnitude > 0.05 then
			p += napolje.Unit * 0.05
		end
		local l = Instance.new("Part")
		l.Name = "Lampica"
		l.Shape = Enum.PartType.Ball
		l.Size = Vector3.one * (0.14 + 0.04 * T.kocka(i, 7))
		l.CFrame = CFrame.new(p - Vector3.new(0, 0.1, 0))
		l.Color = boja
		l.Material = Enum.Material.Neon
		l.Anchored = true
		l.Parent = m
	end
end

local function nadji(o: Opis): (Model?, number)
	if o.jela then
		if not MJ.sablon(`Telo_{o.biom}_Iglice`) then
			return nil, 0
		end
		local m = MJ.napravi(o.biom, o.nivo)
		lampice(m, o.biom, o.nivo, o.boja)
		return m, -math.rad(K.JELA_OKRET)
	end
	local izvor: Instance? = nil
	if o.zlatniFenjer then
		izvor = TD.Prodavnica:FindFirstChild("FenjerPrikaz")
	end
	if not izvor and o.skin then
		local f = FX:FindFirstChild("Skinovi")
		izvor = f and f:FindFirstChild(o.skin)
	end
	if not izvor or not izvor:IsA("Model") then
		return nil, 0
	end
	local m = izvor:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if o.zlatniFenjer and d.Transparency < 0.3 and not string.find(d.Name, "Plamen") then
				d.Color = ZLATO
			end
		elseif o.zlatniFenjer and d:IsA("SurfaceAppearance") then
			d.Color = ZLATO
		elseif d:IsA("LuaSourceContainer") or d:IsA("Highlight") then
			d:Destroy()
		end
	end
	return m, math.pi -- lice modela gleda u -Z
end

local function slika(ime: string, boja: Color3, strana: number, sredina: Vector2, z: number, roditelj: Instance): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromOffset(sredina.X, sredina.Y)
	i.Size = UDim2.fromOffset(strana, strana)
	i.Image = K.TEKSTURE[ime]
	i.ImageColor3 = boja
	i.ZIndex = z
	i.Parent = roditelj
	return i
end

function M.napravi(roditelj: GuiObject, mere: { number }, o: Opis, faza: number): boolean
	local m, okret = nadji(o)
	if not m then
		return false
	end
	local sirina, visina = mere[3], mere[4]
	local sredina = Vector2.new(mere[1] + sirina / 2, mere[2] + visina / 2)
	local osnova = roditelj.ZIndex
	local strana = visina * 1.25
	local oreol = slika("Cest_Sjaj", o.boja, strana * 1.15, sredina, osnova, roditelj)
	local zraci = slika("Zraci", o.boja:Lerp(BELA, 0.35), strana, sredina, osnova, roditelj)

	local v = Instance.new("ViewportFrame")
	v.Name = "Model"
	v.BackgroundTransparency = 1
	v.Position = UDim2.fromOffset(mere[1], mere[2])
	v.Size = UDim2.fromOffset(sirina, visina)
	v.Ambient = if o.dole then Color3.fromRGB(72, 72, 88)
		elseif o.zlatniFenjer then Color3.fromRGB(255, 226, 170)
		else Color3.fromRGB(150, 150, 165):Lerp(o.boja, 0.18)
	v.LightColor = rgb(K.BOJA_SVETLA[o.biom] or K.BOJA_SVETLA.Sever):Lerp(BELA, 0.45)
	v.ZIndex = osnova + 1
	local svet = Instance.new("WorldModel")
	svet.Parent = v
	m.Parent = svet

	-- okvir oko vidljivih delova (nevidljivi koren i kosti ne smeju da pomere sredinu)
	local najmanje, najvece = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local c, s = d.CFrame, d.Size / 2
			local e = Vector3.new(
				math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z,
				math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z,
				math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z
			)
			najmanje = najmanje:Min(c.Position - e)
			najvece = najvece:Max(c.Position + e)
		end
	end
	if o.dole then
		najmanje += Vector3.new(0, (najvece.Y - najmanje.Y) * o.dole, 0)
	end
	local mera = najvece - najmanje
	local precnik = math.max(mera.X, mera.Z)
	local tan = math.tan(math.rad(VIDNO_POLJE / 2))
	local kamera = Instance.new("Camera")
	kamera.FieldOfView = VIDNO_POLJE
	kamera.Parent = v
	v.CurrentCamera = kamera
	v.Parent = roditelj

	local sjaj = slika("Cest_Sjaj", o.boja:Lerp(BELA, 0.3), strana * 0.8, sredina, osnova + 2, roditelj)

	local neon = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(neon, {
				deo = d,
				boja = if o.jela and d.Name ~= "Lampica" then d.Color:Lerp(Color3.new(), 0.2) else d.Color, -- ovde Neon sija još jače nego u svetu
				seme = #neon * 2.4,
				belo = if d.Name == "Lampica" then 0.6 elseif o.jela then 0.08 else 0.22,
			})
		end
	end
	local z: Zivo = {
		okvir = v,
		kamera = kamera,
		sredina = (najmanje + najvece) / 2,
		daljina = math.max(mera.Y * 1.06 / 2 / tan, precnik * 1.04 / 2 / (tan * sirina / visina)) + precnik * (if o.dole then 0 else 0.22),
		okret = okret,
		faza = faza,
		oreol = oreol,
		zraci = zraci,
		sjaj = sjaj,
		slabije = if o.jela then 0 else 0.12,
		neon = neon,
	}
	table.insert(zivi, z)
	pomeri(z, os.clock())
	if not veza then
		veza = RunService.RenderStepped:Connect(korak)
	end
	return true
end

return table.freeze(M)
