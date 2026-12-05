-- Faza 2 (rana proba iz Faze 8): sneg pada samo oko kamere igraca.
local RunService = game:GetService("RunService")
local cam = workspace.CurrentCamera

local p = Instance.new("Part")
p.Name = "SnegOkoKamere"
p.Anchored = true
p.CanCollide = false
p.CanQuery = false
p.CanTouch = false
p.Transparency = 1
p.Size = Vector3.new(90, 1, 90)
p.Parent = cam

local e = Instance.new("ParticleEmitter")
e.EmissionDirection = Enum.NormalId.Bottom
e.Rate = 70
e.Lifetime = NumberRange.new(6, 9)
e.Speed = NumberRange.new(3, 5)
e.SpreadAngle = Vector2.new(25, 25)
e.Acceleration = Vector3.new(1.2, -1, 0.4)
e.Size = NumberSequence.new(0.22)
e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.15), NumberSequenceKeypoint.new(1, 1)})
e.Color = ColorSequence.new(Color3.fromRGB(235, 240, 255))
e.LightEmission = 0.25
e.Rotation = NumberRange.new(0, 360)
e.RotSpeed = NumberRange.new(-40, 40)
e.Parent = p

RunService.RenderStepped:Connect(function()
	p.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 28, 0))
end)
