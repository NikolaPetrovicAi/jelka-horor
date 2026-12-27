--!strict
--[[
	JURNJAVA VID  (LocalScript, StarterPlayerScripts.TillDawn.Cuvar)

	Kako tragači vide i čuju juriš čuvara (atribut lika TD_Juri, server Jurnjava): lik je nevidljiv, a za njim se
	diže sneg; kad stigne, dubok udar i oblak snega. To je upozorenje: čuje se do KonfigCuvara.JURI.CUJE_SE studova,
	a hvatanje je još HVATA_POSLE sekundi zaključano.
]]

local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local KonfigFX = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("KonfigFX"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local function izvor(poz: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.WorldPosition = poz
	a.Parent = workspace.Terrain
	return a
end

local function sneg(roditelj: Instance, vek: number, velicina: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	local slika = KonfigFX.TEKSTURE.Cest_Dim
	if slika ~= "" then
		e.Texture = slika
	end
	e.Color = ColorSequence.new(Color3.fromRGB(215, 225, 238))
	e.LightInfluence = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, velicina * 0.4), NumberSequenceKeypoint.new(1, velicina) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(vek * 0.6, vek)
	e.Speed = NumberRange.new(3, 9)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Rotation = NumberRange.new(0, 360)
	e.Acceleration = Vector3.new(0, -4, 0)
	e.Enabled = false
	e.Parent = roditelj
	return e
end

local function udar(poz: Vector3)
	local a = izvor(poz)
	sneg(a, 1.4, 9):Emit(28)
	if KonfigFX.ZVUK_ID ~= "" then
		local r = KonfigFX.REGIJE.DubokUdar
		local s = Instance.new("Sound")
		s.SoundId = KonfigFX.ZVUK_ID
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(r[1], r[2])
		s.Volume = 1.2
		s.PlaybackSpeed = 0.8
		s.RollOffMode = Enum.RollOffMode.Linear
		s.RollOffMinDistance = 15
		s.RollOffMaxDistance = K.JURI.CUJE_SE
		s.Parent = a
		s:Play()
	end
	task.delay(3, a.Destroy, a)
end

type Rep = { a: Attachment, e: ParticleEmitter, visina: number, prosla: Vector3 }
local repovi: { [Model]: Rep } = {}

RunService.Heartbeat:Connect(function()
	for _, p in Ucesnici.svi() do
		local lik = p.Character
		if lik and not repovi[lik] and lik:GetAttribute("TD_Juri") == true then
			local k = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = lik:FindFirstChildOfClass("Humanoid")
			if k then
				local a = izvor(k.Position)
				repovi[lik] = {
					a = a,
					e = sneg(a, 1.1, 5),
					visina = k.Size.Y / 2 + (if hum then hum.HipHeight else 2),
					prosla = k.Position,
				}
			end
		end
	end
	for lik, r in repovi do
		local k = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
		if k and lik:IsDescendantOf(workspace) and lik:GetAttribute("TD_Juri") == true then
			-- jedna gomilica na svakih ~8 studova, ne po kadru
			if (k.Position - r.prosla).Magnitude > 8 then
				r.prosla = k.Position
				r.a.WorldPosition = k.Position - Vector3.new(0, r.visina, 0)
				r.e:Emit(3)
			end
		else
			repovi[lik] = nil
			if k and lik:IsDescendantOf(workspace) then
				udar(k.Position - Vector3.new(0, r.visina, 0))
			end
			task.delay(2, r.a.Destroy, r.a)
		end
	end
end)
