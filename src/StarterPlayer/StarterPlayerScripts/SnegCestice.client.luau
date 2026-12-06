--!nocheck
--[[
	SNEG ČESTICE (F2) (LocalScript u StarterPlayer.StarterPlayerScripts)
	1) Sitne pahulje oko igrača (ploča iznad kamere). Vetar menja pravac, ispod krošnji manje, pod krovom ništa.
	   LightInfluence = 1: u mraku se jedva vide, pod fenjerom svetlucaju.
	2) Sneg pada sa grana jela ispred igrača (15-45 studova) svakih 3.5-9 s: krupne pahulje + oblačić praha.
	Atributi na ReplicatedStorage.DetaljiOkoIgraca: Pahulje, PahuljeGustina, PahuljeBiom (postavlja BiomAtmosfera), SnegSaGrana, TeksturaPahulje, TeksturaPrah.
	Bez zvuka (Faza 8).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local Koren = RS:WaitForChild("DetaljiOkoIgraca")
local Polja = require(Koren:WaitForChild("PrirodaPolja"))
local Indeks = require(Koren:WaitForChild("IndeksPrirode"))
local igrac = Players.LocalPlayer

local CFG = {
	stopa = 70,
	ploca = 90,
	visina = 28,
	padInterval = { 3.5, 9 },
	padDaljina = { 15, 45 },
}

local function tekstura(atribut, rezerva)
	local t = Koren:GetAttribute(atribut)
	if typeof(t) == "string" and t ~= "" then
		return t
	end
	return rezerva
end
local PAHULJA = tekstura("TeksturaPahulje", "rbxasset://textures/particles/sparkles_main.dds")
local PRAH = tekstura("TeksturaPrah", "rbxasset://textures/particles/smoke_main.dds")

local Svet = Instance.new("Folder")
Svet.Name = "SnegCestice_Lokalno"
Svet.Parent = workspace

local function nevidljivaPloca(ime, vel)
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = vel
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Locked = true
	p.Parent = Svet
	return p
end

local ploca = nevidljivaPloca("Pahulje", Vector3.new(CFG.ploca, 1, CFG.ploca))
local pahulje = Instance.new("ParticleEmitter")
pahulje.Name = "Pahulje"
pahulje.Texture = PAHULJA
pahulje.EmissionDirection = Enum.NormalId.Bottom
pahulje.Shape = Enum.ParticleEmitterShape.Box
pahulje.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
pahulje.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
pahulje.Rate = CFG.stopa
pahulje.Lifetime = NumberRange.new(7, 10)
pahulje.Speed = NumberRange.new(3, 5)
pahulje.SpreadAngle = Vector2.new(12, 12)
pahulje.Drag = 0.4
pahulje.Rotation = NumberRange.new(0, 360)
pahulje.RotSpeed = NumberRange.new(-60, 60)
pahulje.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.12, 0.05),
	NumberSequenceKeypoint.new(1, 0.16, 0.06),
})
pahulje.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.08, 0.15),
	NumberSequenceKeypoint.new(0.9, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
pahulje.Color = ColorSequence.new(Color3.fromRGB(245, 248, 255))
pahulje.LightEmission = 0
pahulje.LightInfluence = 1
pahulje.Brightness = 1.2
pahulje.Orientation = Enum.ParticleOrientation.FacingCamera
pahulje.Parent = ploca

local krovZrak = RaycastParams.new()
krovZrak.FilterType = Enum.RaycastFilterType.Exclude
krovZrak.RespectCanCollide = false
local function osveziKrovFilter()
	local iskljuci = { Svet }
	local Mapa = workspace:FindFirstChild("Mapa")
	if Mapa then
		local t = Mapa:FindFirstChild("Teren")
		if t then
			iskljuci[#iskljuci + 1] = t
		end
		local o = Mapa:FindFirstChild("Objekti")
		if o then
			for _, bf in ipairs(o:GetChildren()) do
				for _, ime in ipairs({ "Priroda", "Priroda_Tlo2" }) do
					local f = bf:FindFirstChild(ime)
					if f then
						iskljuci[#iskljuci + 1] = f
					end
				end
			end
		end
		local g = Mapa:FindFirstChild("Granica")
		if g then
			iskljuci[#iskljuci + 1] = g
		end
	end
	local d = workspace:FindFirstChild("DetaljiOkoIgraca_Lokalno")
	if d then
		iskljuci[#iskljuci + 1] = d
	end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then
			iskljuci[#iskljuci + 1] = pl.Character
		end
	end
	krovZrak.FilterDescendantsInstances = iskljuci
end

local podKrovom = false
local gustinaKrosnji = 0
local function proveriOkolinu(pos)
	osveziKrovFilter()
	local r = workspace:Raycast(pos, Vector3.new(0, 60, 0), krovZrak)
	podKrovom = r ~= nil and r.Instance.Transparency < 0.9
	local info = Polja.info(pos.X, pos.Z)
	gustinaKrosnji = info.D
	if info.r < Polja.rMin then
		gustinaKrosnji = 0
	end
end

local padovi = {}
for i = 1, 3 do
	local p = nevidljivaPloca("PadSaGrane" .. i, Vector3.new(4, 1, 4))
	p.CFrame = CFrame.new(0, 10000, 0)

	local grumen = Instance.new("ParticleEmitter")
	grumen.Name = "Grumen"
	grumen.Texture = PAHULJA
	grumen.Enabled = false
	grumen.Shape = Enum.ParticleEmitterShape.Box
	grumen.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	grumen.EmissionDirection = Enum.NormalId.Bottom
	grumen.Speed = NumberRange.new(0.5, 3)
	grumen.SpreadAngle = Vector2.new(35, 35)
	grumen.Acceleration = Vector3.new(0, -22, 0)
	grumen.Drag = 0.6
	grumen.Lifetime = NumberRange.new(1.8, 3)
	grumen.Rotation = NumberRange.new(0, 360)
	grumen.RotSpeed = NumberRange.new(-120, 120)
	grumen.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28, 0.12),
		NumberSequenceKeypoint.new(1, 0.22, 0.1),
	})
	grumen.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	grumen.LightInfluence = 1
	grumen.Brightness = 1.2
	grumen.Parent = p

	local prah = Instance.new("ParticleEmitter")
	prah.Name = "Prah"
	prah.Texture = PRAH
	prah.Enabled = false
	prah.Shape = Enum.ParticleEmitterShape.Box
	prah.EmissionDirection = Enum.NormalId.Bottom
	prah.Speed = NumberRange.new(0.5, 2)
	prah.SpreadAngle = Vector2.new(60, 60)
	prah.Acceleration = Vector3.new(0, -5, 0)
	prah.Drag = 1.5
	prah.Lifetime = NumberRange.new(2.5, 4)
	prah.Rotation = NumberRange.new(0, 360)
	prah.RotSpeed = NumberRange.new(-20, 20)
	prah.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2, 0.4),
		NumberSequenceKeypoint.new(1, 3.5, 0.8),
	})
	prah.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	prah.Color = ColorSequence.new(Color3.fromRGB(235, 240, 248))
	prah.LightInfluence = 1
	prah.Parent = p

	padovi[i] = { deo = p, grumen = grumen, prah = prah }
end
local sledeciPad = 1

local function padSaGrane(kamera, pos)
	local kandidati = Indeks.uKrugu(pos.X, pos.Z, CFG.padDaljina[2], function(o)
		return o.opis.jela and not o.opis.suva and not o.opis.mala and o.model ~= nil and o.model.Parent ~= nil
	end)
	if #kandidati == 0 then
		return
	end
	local pogled = kamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if pogled.Magnitude < 1e-3 then
		return
	end
	pogled = pogled.Unit
	local dobri = {}
	for _, o in ipairs(kandidati) do
		local v = Vector3.new(o.x - pos.X, 0, o.z - pos.Z)
		local d = v.Magnitude
		if d >= CFG.padDaljina[1] and v.Unit:Dot(pogled) > 0.55 then
			dobri[#dobri + 1] = o
		end
	end
	if #dobri == 0 then
		return
	end
	local o = dobri[math.random(1, #dobri)]
	local ok, cf, vel = pcall(o.model.GetBoundingBox, o.model)
	if not ok then
		return
	end
	local dno = cf.Position.Y - vel.Y / 2
	local h = dno + vel.Y * (0.3 + 0.45 * math.random())
	local siri = math.min(vel.X, vel.Z) * 0.5 * (1 - (h - dno) / vel.Y) * (0.4 + 0.5 * math.random())
	local a = math.random() * math.pi * 2
	local tacka = Vector3.new(o.x + math.cos(a) * siri, h, o.z + math.sin(a) * siri)
	local pad = padovi[sledeciPad]
	sledeciPad = sledeciPad % #padovi + 1
	pad.deo.CFrame = CFrame.new(tacka)
	pad.deo.Size = Vector3.new(1.5 + math.random() * 2, 0.5, 1.5 + math.random() * 2)
	pad.grumen:Emit(math.random(18, 40))
	pad.prah:Emit(math.random(5, 9))
end

Indeks.pokreni()

local sledecaProvera = 0
local sledeciPadVreme = os.clock() + 4
RunService.RenderStepped:Connect(function()
	local kamera = workspace.CurrentCamera
	if not kamera then
		return
	end
	local cpos = kamera.CFrame.Position
	local sad = os.clock()

	local napred = kamera.CFrame.LookVector * Vector3.new(1, 0, 1) * 15
	ploca.CFrame = CFrame.new(cpos + napred + Vector3.new(0, CFG.visina, 0))

	if sad >= sledecaProvera then
		sledecaProvera = sad + 0.5
		proveriOkolinu(cpos)
		local ukljuceno = Koren:GetAttribute("Pahulje") ~= false
		local g = Koren:GetAttribute("PahuljeGustina")
		g = typeof(g) == "number" and g or 1
		local gb = Koren:GetAttribute("PahuljeBiom") -- množilac po biomu (BiomAtmosfera.client)
		g = g * (typeof(gb) == "number" and gb or 1)
		local stopa = CFG.stopa * g * (1 - 0.6 * gustinaKrosnji)
		if podKrovom or not ukljuceno then
			stopa = 0
		end
		pahulje.Rate = stopa
		local t = sad / 25
		local ugao = math.noise(t, 0.3, 7.7) * math.pi * 2
		local jacina = 1.5 + 2.5 * (math.noise(t * 1.7, 4.1, 2.2) + 0.5)
		pahulje.Acceleration = Vector3.new(math.cos(ugao) * jacina, -0.6, math.sin(ugao) * jacina)
	end

	if sad >= sledeciPadVreme then
		sledeciPadVreme = sad + CFG.padInterval[1] + math.random() * (CFG.padInterval[2] - CFG.padInterval[1])
		if Koren:GetAttribute("SnegSaGrana") ~= false and not podKrovom then
			local lik = igrac.Character
			local hrp = lik and lik:FindFirstChild("HumanoidRootPart")
			padSaGrane(kamera, hrp and hrp.Position or cpos)
		end
	end
end)
