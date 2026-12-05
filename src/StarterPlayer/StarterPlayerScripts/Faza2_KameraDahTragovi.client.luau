-- Predlozi 2 i 9 (Nikola 2.12.): kamera blize igracu, para iz usta, otisci stopala u snegu.
-- Sve je samo kod igraca (lokalno), drugi igraci to ne opterecuje.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- Predlog 2: uzi ugao kamere (zum do 20 studova je u StarterPlayer.CameraMaxZoomDistance)
local FOV = 60
cam.FieldOfView = FOV
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	cam = workspace.CurrentCamera
	cam.FieldOfView = FOV
end)

-- Predlog 9b: otisci stopala
local TRAG_RAZMAK = 2.4      -- studova izmedju dva otiska
local TRAG_TRAJANJE = 25     -- sekundi do nestanka
local TRAG_MAX = 60
-- Faza 5: otiske sada pravi OtisciKoraka (pravi 3D otisci na vidljivom snegu); stari ravni otisci su iskljuceni.
local STARI_OTISCI = false
local folder = Instance.new("Folder")
folder.Name = "Otisci_Lokalno"
folder.Parent = workspace

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

local tragovi = {}
local function napraviOtisak(pos, normal, smer, levi)
	local p = Instance.new("Part")
	p.Name = "Otisak"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Snow
	p.Color = Color3.fromRGB(150, 160, 182)
	p.Size = Vector3.new(0.75, 0.06, 1.25)
	local bocno = smer:Cross(Vector3.yAxis).Unit * (levi and -0.45 or 0.45)
	local c = pos + bocno + normal * 0.03
	p.CFrame = CFrame.lookAt(c, c + smer) 
	p.Transparency = 0.35
	p.Parent = folder
	table.insert(tragovi, {p = p, t = os.clock()})
	if #tragovi > TRAG_MAX then
		local stari = table.remove(tragovi, 1)
		stari.p:Destroy()
	end
end

local function naLiku(char)
	local hum = char:WaitForChild("Humanoid")
	local root = char:WaitForChild("HumanoidRootPart")
	local head = char:WaitForChild("Head")
	rp.FilterDescendantsInstances = {char, folder}

	-- Predlog 9a: para iz usta na svakih ~3 s
	local att = head:FindFirstChild("FaceFrontAttachment") or Instance.new("Attachment", head)
	local dah = Instance.new("ParticleEmitter")
	dah.Name = "Para_Iz_Usta"
	dah.Enabled = false
	dah.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dah.Color = ColorSequence.new(Color3.fromRGB(225, 232, 245))
	dah.LightEmission = 0.1
	dah.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.3)})
	dah.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1)})
	dah.Lifetime = NumberRange.new(1.0, 1.5)
	dah.Speed = NumberRange.new(1.2, 2)
	dah.SpreadAngle = Vector2.new(12, 12)
	dah.Acceleration = Vector3.new(0, 0.6, 0)
	dah.Drag = 1.5
	dah.EmissionDirection = Enum.NormalId.Front
	dah.Parent = att
	task.spawn(function()
		while dah.Parent do
			task.wait(2.6 + math.random() * 1.2)
			if hum.Health > 0 then dah:Emit(7) end
		end
	end)

	local poslednja = root.Position
	local levi = false
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not root.Parent then conn:Disconnect() return end
		local pos = root.Position
		local pomeraj = Vector3.new(pos.X - poslednja.X, 0, pos.Z - poslednja.Z)
		if STARI_OTISCI and pomeraj.Magnitude >= TRAG_RAZMAK and hum.FloorMaterial ~= Enum.Material.Air then
			local hit = workspace:Raycast(pos, Vector3.new(0, -8, 0), rp)
			if hit then
				napraviOtisak(hit.Position, hit.Normal, pomeraj.Unit, levi)
				levi = not levi
			end
			poslednja = pos
		end
	end)
end

if player.Character then task.spawn(naLiku, player.Character) end
player.CharacterAdded:Connect(naLiku)

-- otisci polako nestaju
RunService.Heartbeat:Connect(function()
	local sad = os.clock()
	for i = #tragovi, 1, -1 do
		local tr = tragovi[i]
		local starost = sad - tr.t
		if starost > TRAG_TRAJANJE then
			tr.p:Destroy()
			table.remove(tragovi, i)
		elseif starost > TRAG_TRAJANJE - 8 then
			tr.p.Transparency = 0.35 + 0.65 * (starost - (TRAG_TRAJANJE - 8)) / 8
		end
	end
end)
