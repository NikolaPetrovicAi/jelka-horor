-- TeloPokreti (LocalScript) -> StarterPlayer.StarterPlayerScripts
-- Za SVE likove u blizini (svoj i drugih igrača), računa se na svakom klijentu:
--  * nagib tela u skretanju (iz brzine okretanja i brzine hoda)
--  * glava prati pogled (IKControl LookAt). Svoj pogled = kamera; tuđi = atribut "Pogled"
--    na liku koji server postavlja ~10 puta u sekundi.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local telo = ReplicatedStorage:WaitForChild("Telo")
local P = require(telo:WaitForChild("TeloPodesavanja"))
local pogledDogadjaj = telo:WaitForChild("Pogled") :: UnreliableRemoteEvent
local ja = Players.LocalPlayer
local kamera = workspace.CurrentCamera

type Stanje = {
	lik: Model, hum: Humanoid, koren: BasePart, glava: BasePart, motor: Motor6D,
	ik: IKControl, cilj: Attachment, nagib: number, prosliPravac: Vector3?,
}
local likovi: {[Model]: Stanje} = {}

local function dodajLik(lik: Model)
	task.spawn(function()
		local hum = lik:WaitForChild("Humanoid", 10) :: Humanoid?
		local koren = lik:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local donji = lik:WaitForChild("LowerTorso", 10)
		local gornji = lik:WaitForChild("UpperTorso", 10)
		local glava = lik:WaitForChild("Head", 10) :: BasePart?
		local motor = donji and donji:WaitForChild("Root", 10) :: Motor6D?
		if not (hum and koren and gornji and glava and motor) or not lik.Parent then return end
		if hum.RigType ~= Enum.HumanoidRigType.R15 then return end

		local cilj = Instance.new("Attachment")
		cilj.Name = "TeloPogledCilj"
		cilj.Parent = koren
		local ik = Instance.new("IKControl")
		ik.Name = "TeloGlava"
		ik.Type = Enum.IKControlType.LookAt
		ik.ChainRoot = glava -- samo vrat (sa UpperTorso je IK ispravljao struk i poništavao pogrbljenost hoda)
		ik.EndEffector = glava
		ik.Target = cilj
		ik.Weight = P.GLAVA_TEZINA
		ik.SmoothTime = 0.12
		ik.Parent = hum

		likovi[lik] = {lik = lik, hum = hum, koren = koren, glava = glava, motor = motor,
			ik = ik, cilj = cilj, nagib = 0, prosliPravac = nil}
		lik.AncestryChanged:Connect(function(_, roditelj)
			if not roditelj then likovi[lik] = nil end
		end)
	end)
end

local function pratiIgraca(igrac: Player)
	if igrac.Character then dodajLik(igrac.Character) end
	igrac.CharacterAdded:Connect(dodajLik)
end
for _, igrac in Players:GetPlayers() do pratiIgraca(igrac) end
Players.PlayerAdded:Connect(pratiIgraca)

-- Ograniči pogled na ono što vrat može (u odnosu na telo)
local function ogranicenPravac(koren: BasePart, pravac: Vector3): Vector3
	local d = koren.CFrame:VectorToObjectSpace(pravac.Unit)
	local yaw = math.clamp(math.atan2(-d.X, -d.Z), -P.GLAVA_YAW_MAX, P.GLAVA_YAW_MAX)
	local pitch = math.clamp(math.asin(math.clamp(d.Y, -1, 1)), -P.GLAVA_PITCH_MAX, P.GLAVA_PITCH_MAX)
	local lokalno = Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	return koren.CFrame:VectorToWorldSpace(lokalno)
end

-- Glava (pre crtanja)
RunService.PreRender:Connect(function()
	local mojLik = ja.Character
	local fokus = kamera.CFrame.Position
	for lik, s in likovi do
		local blizu = (s.koren.Position - fokus).Magnitude < P.DALJINA_DETALJA
		s.ik.Enabled = blizu and s.hum.Health > 0
		if s.ik.Enabled then
			local pravac: Vector3?
			if lik == mojLik then
				pravac = kamera.CFrame.LookVector
			else
				local a = lik:GetAttribute("Pogled")
				pravac = typeof(a) == "Vector3" and a or nil
			end
			if pravac and pravac.Magnitude > 0.1 then
				local p = ogranicenPravac(s.koren, pravac)
				s.cilj.WorldPosition = s.glava.Position + p * 10
			else
				s.cilj.WorldPosition = s.glava.Position + s.koren.CFrame.LookVector * 10
			end
		end
	end
end)

-- Nagib (posle animacije, pre fizike: menja Motor6D.Transform koji je animator upravo postavio)
RunService.PreSimulation:Connect(function(dt)
	if dt <= 0 then return end
	local fokus = kamera.CFrame.Position
	for _, s in likovi do
		if (s.koren.Position - fokus).Magnitude > P.DALJINA_DETALJA then
			s.prosliPravac = nil
			continue
		end
		local napred = s.koren.CFrame.LookVector
		local pravac = Vector3.new(napred.X, 0, napred.Z)
		local cilj = 0
		if s.prosliPravac and pravac.Magnitude > 0.01 then
			local pr = s.prosliPravac :: Vector3
			local okret = math.atan2(pr:Cross(pravac).Y, pr:Dot(pravac)) / dt -- rad/s, + = levo
			local v = s.koren.AssemblyLinearVelocity
			local brzina = Vector3.new(v.X, 0, v.Z).Magnitude
			local naZemlji = s.hum.FloorMaterial ~= Enum.Material.Air
			if naZemlji then
				cilj = math.clamp(-okret * (brzina / P.TRCANJE) * P.NAGIB_K, -P.NAGIB_MAX, P.NAGIB_MAX) * P.NAGIB_ZNAK
			end
		end
		s.prosliPravac = pravac
		s.nagib += (cilj - s.nagib) * (1 - math.exp(-dt * P.NAGIB_GLATKO))
		if math.abs(s.nagib) > 0.002 then
			s.motor.Transform = s.motor.Transform * CFrame.Angles(0, 0, s.nagib)
		end
	end
end)

-- Šalji svoj pogled serveru (~10 Hz, samo kad se primetno promeni)
local poslednji = Vector3.zero
local tajmer = 0
RunService.Heartbeat:Connect(function(dt)
	tajmer += dt
	if tajmer < 1 / P.GLAVA_SLANJE_HZ then return end
	tajmer = 0
	if not ja.Character then return end
	local p = kamera.CFrame.LookVector
	if p:Dot(poslednji) < 0.9994 then -- ~2°
		poslednji = p
		pogledDogadjaj:FireServer(p)
	end
end)
