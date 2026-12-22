--!strict
--[[
	STUB FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — stub svetla

	  S.napravi(roditelj, dno, retkost, visina, sirina) -> Stub   s:jacina(0..1), s:unisti()
	  S.iznadPlaca(centar, retkost)                              Legendary zlatni, Mythic crveni + crveno nebo, Secret crni
	Stub je par Beam-ova okrenutih ka kameri (jezgro i širi sjaj), jeftin i vidi se izdaleka.
]]

local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local FX = RS:WaitForChild("TillDawn"):WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local T = require(FX:WaitForChild("TokFX"))

local S = {}
S.__index = S

type Sloj = { beam: Beam, providnost: number }
export type Stub = typeof(setmetatable({} :: { deo: Part, slojevi: { Sloj }, svetlo: PointLight }, S))

local BOJA: { [string]: Color3 } = {
	Legendary = Color3.fromRGB(255, 190, 60),
	Mythic = Color3.fromRGB(255, 45, 40),
	Secret = Color3.fromRGB(4, 4, 7),
}

local function providnost(p: number): NumberSequence
	-- bledi ka vrhu i odmah iznad tla
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - (1 - p) * 0.5),
		NumberSequenceKeypoint.new(0.04, p),
		NumberSequenceKeypoint.new(0.6, 1 - (1 - p) * 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
end

function S.napravi(roditelj: Instance, dno: Vector3, retkost: string, visina: number, sirina: number): Stub
	local deo = Instance.new("Part")
	deo.Name = "Stub_" .. retkost
	deo.Size = Vector3.new(0.2, 0.2, 0.2)
	deo.CFrame = CFrame.new(dno)
	deo.Transparency = 1
	deo.Anchored = true
	deo.CanCollide = false
	deo.CanQuery = false
	deo.CanTouch = false
	local a0 = Instance.new("Attachment")
	a0.Axis = Vector3.yAxis
	a0.Parent = deo
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, visina, 0)
	a1.Axis = Vector3.yAxis
	a1.Parent = deo

	local slojevi: { Sloj } = {}
	local function sloj(boja: Color3, s: number, p: number, sjaj: number, z: number)
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.FaceCamera = true
		b.Segments = 12
		b.Width0 = s
		b.Width1 = s * 1.25
		b.Color = ColorSequence.new(boja)
		b.LightEmission = sjaj
		b.LightInfluence = 0
		b.ZOffset = z
		b.Texture = K.TEKSTURE.Zrak_Stub
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureLength = 1
		b.TextureSpeed = 0
		b.Transparency = providnost(1)
		b.Parent = deo
		table.insert(slojevi, { beam = b, providnost = p })
	end
	local boja = BOJA[retkost] or BOJA.Legendary
	if retkost == "Secret" then
		-- crno jezgro sa hladnim belim obrubom, da se crni stub vidi i na noćnom nebu
		sloj(Color3.fromRGB(225, 230, 255), sirina * 1.7, 0.35, 1, -0.5)
		sloj(boja, sirina, 0, 0, 0.5)
		sloj(boja, sirina * 0.7, 0, 0, 0.7)
	else
		sloj(boja, sirina * 2.1, 0.55, 1, -0.5)
		sloj(boja, sirina, 0.2, 1, 0)
		sloj(boja:Lerp(Color3.new(1, 1, 1), 0.7), sirina * 0.35, 0.25, 1, 0.5)
	end
	local svetlo = Instance.new("PointLight")
	svetlo.Color = if retkost == "Secret" then Color3.fromRGB(215, 222, 255) else boja
	svetlo.Range = math.min(60, sirina * 5)
	svetlo.Brightness = 0
	svetlo.Shadows = false
	svetlo.Parent = a0
	deo.Parent = roditelj
	return setmetatable({ deo = deo, slojevi = slojevi, svetlo = svetlo }, S)
end

function S.jacina(self: Stub, j: number)
	for _, s in self.slojevi do
		s.beam.Transparency = providnost(1 - (1 - s.providnost) * j)
		s.beam.Enabled = j > 0.01
	end
	self.svetlo.Brightness = 3 * j
end

function S.unisti(self: Stub)
	self.deo:Destroy()
end

------------------------------------------------------------------ iznad placa (svi igrači na serveru)
-- Crveno nebo: crveni oblaci iznad placa, ne menja Lighting, pa ne smeta rundi ni pogledu Listenera.
local function crvenoNebo(roditelj: Instance, centar: Vector3): ParticleEmitter
	local p = Instance.new("Part")
	p.Name = "CrvenoNebo"
	p.Size = Vector3.new(90, 1, 90)
	p.CFrame = CFrame.new(centar + Vector3.new(0, 85, 0))
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	local e = Instance.new("ParticleEmitter")
	local tx = K.TEKSTURE.Cest_Dim
	e.Texture = if tx ~= "" then tx else "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(200, 24, 20), Color3.fromRGB(90, 6, 10))
	e.LightEmission = 0.7
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 22), NumberSequenceKeypoint.new(1, 46) })
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.62), NumberSequenceKeypoint.new(0.7, 0.68), NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(2.4, 3.6)
	e.Rate = 16
	e.Speed = NumberRange.new(1, 4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-14, 14)
	e.Parent = p
	p.Parent = roditelj
	return e
end

function S.iznadPlaca(centar: Vector3, retkost: string)
	if not BOJA[retkost] then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "TD_StubPlaca"
	f.Parent = workspace
	local V = K.STUB
	local stub = S.napravi(f, centar, retkost, V.visina, V.sirina)
	local nebo = if retkost == "Mythic" then crvenoNebo(f, centar) else nil
	local t = 0
	local veza: RBXScriptConnection
	veza = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if nebo and t > V.nebo then
			nebo.Enabled = false
		end
		if t >= V.trajanje then
			veza:Disconnect()
			f:Destroy()
			return
		end
		-- diše sporo (ispod 1 puta u sekundi), upali se za 0,6 s i ugasi za 2 s
		local j = T.glatko(t / 0.6) * T.glatko((V.trajanje - t) / 2) * (0.88 + 0.12 * math.sin(t * 3))
		stub:jacina(j)
	end)
end

return table.freeze({ napravi = S.napravi, iznadPlaca = S.iznadPlaca })
