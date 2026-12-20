--!strict
--[[
	TRG LOMAČA (LocalScript u StarterPlayer.StarterPlayerScripts) – nit "Napravi model lomače za trg", 20.12.2026

	Samo izgled, sve lokalno na klijentu (ništa se ne šalje serveru):
	1) Velika lomača (model "Trg_Lomaca_01" bilo gde u workspace-u):
	   - jedno PointLight svetlo koje treperi (bez senke),
	   - jezici vatre (čestice preko 3D plamena v1), plamen i žar blago trepere,
	   - VARNICE i STUB DIMA obasjan narandžasto odozdo, koji se diže iznad krošnji (svetionik: "kuda nazad").
	1b) Svako svetlo (PointLight/SpotLight/SurfaceLight) koje ima atribut Treperi = true (na svetlu, ili na delu/modelu
	   iznad njega, npr. burad sa vatrom kod Cocoa Hut-a) treperi kao vatra, oko svoje zadate jačine.
	2) Šolje na kružnoj klupi ("Trg_Klupa_Krug_01"): tanka para.
	3) Girlande toplih sijalica: svaki stub "Trg_Stub_Girlanda_*" se kači na najbliži jarbol "Trg_Jarbol_Girlanda_*",
	   a susedni jarboli se kače međusobno. Žica = Beam, sijalice = male Neon kugle (jedna-dve pregorele).
	   Tačke kačenja se nalaze same iz dela "<Model>_Kuka" (gvozdeni prsten), pa model sme da se okreće i pomera.
	Danju (ReplicatedStorage.TillDawn atribut Faza = "Dan") je sve slabije: manje svetla, sijalice ne svetle,
	dim i varnice ostaju (danju "dim i sneg nose prizor"). Noću sve jače.

	Za Studio: modelu Trg_Lomaca_01 staviti ModelStreamingMode = Persistent, da se stub dima vidi iz cele šume.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TEKSTURA_DIM = "rbxasset://textures/particles/smoke_main.dds"
local TEKSTURA_VATRA = "rbxasset://textures/particles/fire_main.dds"
local TEKSTURA_ISKRA = "rbxasset://textures/particles/sparkles_main.dds"

local CFG = {
	-- svetlo vatre
	svetloBoja = Color3.fromRGB(255, 150, 70),
	svetloDomet = { dan = 30, noc = 60 },
	svetloJacina = { dan = 0.8, noc = 2.6 },
	-- dim: visina stuba ~ brzina × trajanje (oko 130 studova)
	dimBrzina = NumberRange.new(10, 13),
	dimTrajanje = NumberRange.new(9, 12),
	dimGustina = 7,
	vetar = Vector3.new(1.6, 0, 0.8),
	-- varnice
	iskreGustina = { dan = 10, noc = 28 },
	-- girlande
	razmakSijalica = 1.6,
	ugib = 0.06, -- koliko se žica ugne po studu dužine
	-- dalje od ovoga se gase jezici (dim i varnice se vide i izdaleka)
	lodDaljina = 260,
}

local BOJE_SIJALICA = {
	Color3.fromRGB(255, 176, 92),
	Color3.fromRGB(255, 196, 120),
	Color3.fromRGB(255, 150, 60),
	Color3.fromRGB(240, 80, 50),
	Color3.fromRGB(255, 214, 150),
}

local Lokalno = Instance.new("Folder")
Lokalno.Name = "TrgLomaca_Lokalno"
Lokalno.Parent = workspace

------------------------------------------------------------------ dan / noć
local TD: Instance? = ReplicatedStorage:FindFirstChild("TillDawn")
local function jeNoc(): boolean
	if TD == nil then
		return true -- bez ciklusa (npr. proba u Studiju) vatra gori punom snagom
	end
	return TD:GetAttribute("Faza") ~= "Dan"
end

local promenaFaze: { () -> () } = {}
local function naPromenuFaze(f: () -> ())
	table.insert(promenaFaze, f)
	f()
end
local function poveziCiklus(td: Instance)
	td:GetAttributeChangedSignal("Faza"):Connect(function()
		for _, f in promenaFaze do
			task.spawn(f)
		end
	end)
end
if TD then
	poveziCiklus(TD)
else
	task.spawn(function()
		local td = ReplicatedStorage:WaitForChild("TillDawn", 60)
		if td then
			TD = td
			poveziCiklus(td)
			for _, f in promenaFaze do
				task.spawn(f)
			end
		end
	end)
end

------------------------------------------------------------------ pomoćne
local function deoModela(model: Instance, sufiks: string): BasePart?
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, -#sufiks) == sufiks then
			return d
		end
	end
	return nil
end

local function nevidljivDeo(ime: string, cf: CFrame, rod: Instance): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = rod
	return p
end

local function niz(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end

------------------------------------------------------------------ 1) LOMAČA
local lomaceGotove: { [Instance]: boolean } = {}

local function napraviLomacu(model: Model)
	if lomaceGotove[model] then
		return
	end
	-- StreamingEnabled: model stigne pre svojih delova; sačekaj plamen i pepeo (dno), pa tek onda pravi efekte
	if deoModela(model, "_Plamen") == nil or deoModela(model, "_Pepeo") == nil then
		return
	end
	lomaceGotove[model] = true

	local cf, vel = model:GetBoundingBox()
	-- dno modela = tlo; centar vatre je u sredini kruga
	local dno = cf.Position - Vector3.new(0, vel.Y / 2, 0)
	local rod = Instance.new("Folder")
	rod.Name = "Lomaca_" .. model:GetFullName()
	rod.Parent = Lokalno

	local srce = nevidljivDeo("Srce", CFrame.new(dno + Vector3.new(0, 3, 0)), rod)
	local svetlo = Instance.new("PointLight")
	svetlo.Color = CFG.svetloBoja
	svetlo.Shadows = false
	svetlo.Parent = srce

	-- jezici vatre (preko 3D plamena), nisko
	local jezici = Instance.new("ParticleEmitter")
	jezici.Name = "Jezici"
	jezici.Texture = TEKSTURA_VATRA
	jezici.LightEmission = 1
	jezici.LightInfluence = 0
	jezici.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 140)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 140, 45)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 50, 15)),
	})
	jezici.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.5, 1),
		NumberSequenceKeypoint.new(0.5, 4.5, 1),
		NumberSequenceKeypoint.new(1, 0.5),
	})
	jezici.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	jezici.Lifetime = NumberRange.new(0.6, 1.1)
	jezici.Speed = NumberRange.new(4, 8)
	jezici.SpreadAngle = Vector2.new(12, 12)
	jezici.Rotation = NumberRange.new(-30, 30)
	jezici.RotSpeed = NumberRange.new(-40, 40)
	jezici.Rate = 26
	jezici.EmissionDirection = Enum.NormalId.Top
	jezici.Shape = Enum.ParticleEmitterShape.Disc
	jezici.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	jezici.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	local jeziciDeo = nevidljivDeo("Jezici", CFrame.new(dno + Vector3.new(0, 1.2, 0)), rod)
	jeziciDeo.Size = Vector3.new(4, 0.2, 4)
	jezici.Parent = jeziciDeo

	-- varnice: dižu se brzo, kovitlaju i gase visoko iznad krošnji
	local iskre = Instance.new("ParticleEmitter")
	iskre.Name = "Iskre"
	iskre.Texture = TEKSTURA_ISKRA
	iskre.LightEmission = 1
	iskre.LightInfluence = 0
	iskre.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 90, 30))
	iskre.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	iskre.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	iskre.Lifetime = NumberRange.new(3, 7)
	iskre.Speed = NumberRange.new(14, 26)
	iskre.SpreadAngle = Vector2.new(18, 18)
	iskre.Acceleration = Vector3.new(CFG.vetar.X, 2, CFG.vetar.Z)
	iskre.Drag = 0.35
	iskre.Rotation = NumberRange.new(0, 360)
	iskre.Parent = nevidljivDeo("Iskre", CFrame.new(dno + Vector3.new(0, 6, 0)), rod)

	-- stub dima: dole narandžast (obasjan vatrom), gore siv i providan
	local dim = Instance.new("ParticleEmitter")
	dim.Name = "Dim"
	dim.Texture = TEKSTURA_DIM
	dim.LightEmission = 0.15
	dim.LightInfluence = 0.2
	dim.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 80)),
		ColorSequenceKeypoint.new(0.18, Color3.fromRGB(200, 120, 80)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(120, 105, 100)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 80, 85)),
	})
	dim.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 5, 1),
		NumberSequenceKeypoint.new(0.5, 14, 3),
		NumberSequenceKeypoint.new(1, 26, 4),
	})
	dim.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.06, 0.45),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	dim.Lifetime = CFG.dimTrajanje
	dim.Speed = CFG.dimBrzina
	dim.SpreadAngle = Vector2.new(6, 6)
	dim.Acceleration = CFG.vetar
	dim.Rotation = NumberRange.new(0, 360)
	dim.RotSpeed = NumberRange.new(-12, 12)
	dim.Rate = CFG.dimGustina
	dim.Parent = nevidljivDeo("Dim", CFrame.new(dno + Vector3.new(0, 8, 0)), rod)

	local plamen = deoModela(model, "_Plamen")
	local jezgro = deoModela(model, "_Plamen_Jezgro")
	local zar = deoModela(model, "_Zar")
	local plamenVel = plamen and plamen.Size
	local jezgroVel = jezgro and jezgro.Size

	naPromenuFaze(function()
		local noc = jeNoc()
		svetlo.Range = if noc then CFG.svetloDomet.noc else CFG.svetloDomet.dan
		iskre.Rate = if noc then CFG.iskreGustina.noc else CFG.iskreGustina.dan
	end)

	local t0 = os.clock()
	local veza: RBXScriptConnection
	veza = RunService.RenderStepped:Connect(function()
		if not model.Parent then
			veza:Disconnect()
			rod:Destroy()
			lomaceGotove[model] = nil
			return
		end
		local t = os.clock() - t0
		local tr = math.noise(t * 2.3, 0.5) * 0.6 + math.noise(t * 7.1, 3.3) * 0.4 -- -1..1
		local baza = if jeNoc() then CFG.svetloJacina.noc else CFG.svetloJacina.dan
		svetlo.Brightness = baza * (1 + tr * 0.22)

		local kam = workspace.CurrentCamera
		local blizu = kam ~= nil and (kam.CFrame.Position - dno).Magnitude < CFG.lodDaljina
		jezici.Enabled = blizu
		if blizu then
			if plamen and plamenVel then
				local k = 1 + tr * 0.05
				plamen.Size = Vector3.new(plamenVel.X * (1 - tr * 0.02), plamenVel.Y * k, plamenVel.Z * (1 - tr * 0.02))
				plamen.Transparency = 0.35 + math.noise(t * 5, 9) * 0.08
			end
			if jezgro and jezgroVel then
				jezgro.Size = jezgroVel * (1 + math.noise(t * 6, 2) * 0.05)
			end
			if zar then
				zar.Transparency = 0.1 + (math.noise(t * 1.3, 4) + 0.5) * 0.25
			end
		end
	end)
end

------------------------------------------------------------------ 1b) SVETLA SA ATRIBUTOM Treperi
type Treperavo = { svetlo: Light, osnova: number, faza: number }
local treperava: { [Light]: Treperavo } = {}

local function imaTreperi(x: Instance): boolean
	local cur: Instance? = x
	for _ = 1, 3 do
		if cur == nil or cur == workspace then
			return false
		end
		if cur:GetAttribute("Treperi") == true then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function proveriSvetlo(d: Instance)
	if d:IsA("Light") and not treperava[d] and imaTreperi(d) then
		treperava[d] = { svetlo = d, osnova = d.Brightness, faza = math.random() * 100 }
	end
end

RunService.RenderStepped:Connect(function()
	if next(treperava) == nil then
		return
	end
	local t = os.clock()
	for l, s in treperava do
		if l.Parent == nil then
			treperava[l] = nil
		else
			local tr = math.noise(t * 2.6, s.faza) * 0.6 + math.noise(t * 8.3, s.faza + 7) * 0.4
			l.Brightness = s.osnova * (1 + tr * 0.25)
		end
	end
end)

------------------------------------------------------------------ 2) PARA IZ ŠOLJA
local paraGotova: { [Instance]: boolean } = {}
local function napraviParu(model: Model)
	if paraGotova[model] then
		return
	end
	local solja = deoModela(model, "_Solja")
	if not solja then
		return
	end
	paraGotova[model] = true
	local p = Instance.new("ParticleEmitter")
	p.Name = "Para"
	p.Texture = TEKSTURA_DIM
	p.LightInfluence = 0.6
	p.Color = ColorSequence.new(Color3.fromRGB(240, 235, 228))
	p.Size = niz(0.25, 0.9)
	p.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	p.Lifetime = NumberRange.new(1.5, 2.5)
	p.Speed = NumberRange.new(0.6, 1.2)
	p.SpreadAngle = Vector2.new(10, 10)
	p.RotSpeed = NumberRange.new(-30, 30)
	p.Rate = 3
	p.EmissionDirection = Enum.NormalId.Top
	local a = Instance.new("Attachment")
	a.Name = "Para"
	a.WorldPosition = solja.Position + Vector3.new(0, solja.Size.Y / 2, 0)
	a.Parent = solja
	p.Parent = a
end

------------------------------------------------------------------ 3) GIRLANDE
-- tačke kačenja iz dela _Kuka: stub ima 1 prsten; jarbol ima 4 na krajevima ruku (dole) + 1 na vrhu
type Kuke = { centar: Vector3, kuke: { Vector3 } }

local function kukeModela(model: Model, jarbol: boolean): Kuke?
	local kuka = deoModela(model, "_Kuka")
	if not kuka then
		return nil
	end
	local cf = kuka.CFrame
	local v = kuka.Size
	if not jarbol then
		return { centar = model:GetPivot().Position, kuke = { cf.Position } }
	end
	-- 4 prstena su u uglovima pravougaonika (u ravni XZ dela), malo niže od sredine; vrh se ne koristi
	local out = {}
	local up = cf.UpVector
	local dole = -up * (v.Y / 2 - 0.15)
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local p = cf.Position + cf.RightVector * s[1] * (v.X / 2 - 0.14) + cf.LookVector * s[2] * (v.Z / 2 - 0.14) + dole
		table.insert(out, p)
	end
	local c, _ = model:GetBoundingBox()
	return { centar = c.Position, kuke = out }
end

local function najblizaKuka(k: Kuke, ka: Vector3): Vector3
	local best, bd = k.kuke[1], math.huge
	for _, p in k.kuke do
		local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(ka.X, 0, ka.Z)).Magnitude
		if d < bd then
			best, bd = p, d
		end
	end
	return best
end

local girlandeRod: Folder? = nil
local sijalice: { Part } = {}

local function napraviGirlandu(rod: Folder, nosac: Part, a: Vector3, b: Vector3, rng: Random)
	local L = (b - a).Magnitude
	if L < 2 then
		return
	end
	local ugib = L * CFG.ugib * rng:NextNumber(0.85, 1.2)
	local n = math.max(2, math.floor(L / CFG.razmakSijalica))
	local function tacka(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, ugib * 4 * t * (1 - t), 0)
	end
	local prethodna: Attachment? = nil
	for i = 0, n do
		local t = i / n
		local at = Instance.new("Attachment")
		at.WorldPosition = tacka(t)
		at.Parent = nosac
		if prethodna then
			local bm = Instance.new("Beam")
			bm.Attachment0 = prethodna
			bm.Attachment1 = at
			bm.Width0 = 0.07
			bm.Width1 = 0.07
			bm.Segments = 1
			bm.FaceCamera = true
			bm.Color = ColorSequence.new(Color3.fromRGB(25, 22, 20))
			bm.LightInfluence = 1
			bm.Transparency = NumberSequence.new(0)
			bm.Texture = ""
			bm.Parent = nosac
		end
		prethodna = at
		if i > 0 and i < n then
			local s = Instance.new("Part")
			s.Name = "Sijalica"
			s.Shape = Enum.PartType.Ball
			s.Size = Vector3.new(0.34, 0.34, 0.34)
			s.CFrame = CFrame.new(tacka(t) - Vector3.new(0, 0.22, 0))
			s.Anchored = true
			s.CanCollide = false
			s.CanTouch = false
			s.CanQuery = false
			s.CastShadow = false
			s.Material = Enum.Material.Neon
			if rng:NextNumber() < 0.035 then
				s.Color = Color3.fromRGB(60, 52, 45) -- pregorela (ništa savršeno)
				s.Material = Enum.Material.Glass
				s:SetAttribute("Pregorela", true)
			else
				s.Color = BOJE_SIJALICA[rng:NextInteger(1, #BOJE_SIJALICA)]
				s.Transparency = rng:NextNumber(0, 0.15)
				table.insert(sijalice, s)
			end
			s.Parent = rod
		end
	end
end

local function obnoviGirlande()
	if girlandeRod then
		girlandeRod:Destroy()
	end
	sijalice = {}
	local jarboli: { Kuke } = {}
	local stubovi: { Kuke } = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") then
			if string.sub(d.Name, 1, 22) == "Trg_Jarbol_Girlanda_01" then
				local k = kukeModela(d, true)
				if k then
					table.insert(jarboli, k)
				end
			elseif string.sub(d.Name, 1, 20) == "Trg_Stub_Girlanda_01" then
				local k = kukeModela(d, false)
				if k then
					table.insert(stubovi, k)
				end
			end
		end
	end
	if #jarboli == 0 then
		return
	end
	local rod = Instance.new("Folder")
	rod.Name = "Girlande"
	rod.Parent = Lokalno
	girlandeRod = rod
	local nosac = nevidljivDeo("Nosac", CFrame.new(), rod)
	local rng = Random.new(2012) -- isti raspored sijalica kod svih igrača

	-- jarboli u krug (po uglu oko zajedničkog centra), susedni se spajaju
	local c: Vector3 = Vector3.zero
	for _, j in jarboli do
		c += j.centar
	end
	c /= #jarboli
	table.sort(jarboli, function(x: Kuke, y: Kuke): boolean
		return math.atan2(x.centar.Z - c.Z, x.centar.X - c.X) < math.atan2(y.centar.Z - c.Z, y.centar.X - c.X)
	end)
	if #jarboli >= 2 then
		local parova = if #jarboli == 2 then 1 else #jarboli
		for i = 1, parova do
			local j1 = jarboli[i]
			local j2 = jarboli[i % #jarboli + 1]
			napraviGirlandu(rod, nosac, najblizaKuka(j1, j2.centar), najblizaKuka(j2, j1.centar), rng)
		end
	end
	for _, s in stubovi do
		local best, bd = jarboli[1], math.huge
		for _, j in jarboli do
			local d = (j.centar - s.centar).Magnitude
			if d < bd then
				best, bd = j, d
			end
		end
		napraviGirlandu(rod, nosac, najblizaKuka(best, s.centar), s.kuke[1], rng)
	end
	naPromenuFaze(function()
		local noc = jeNoc()
		for _, s in sijalice do
			if s.Parent then
				s.Material = if noc then Enum.Material.Neon else Enum.Material.Glass
			end
		end
	end)
end

------------------------------------------------------------------ pronalaženje modela (i kad stignu kasnije, StreamingEnabled)
local girlandeZakazane = false
local function zakaziGirlande()
	if girlandeZakazane then
		return
	end
	girlandeZakazane = true
	task.delay(1.5, function()
		girlandeZakazane = false
		obnoviGirlande()
	end)
end

local function proveri(d: Instance)
	if d:IsA("Light") then
		proveriSvetlo(d)
		return
	end
	if d:IsA("BasePart") then
		-- deo koji je stigao posle svog modela (StreamingEnabled): ponovo proveri model kome pripada
		local m = d:FindFirstAncestorWhichIsA("Model")
		if m and string.sub(m.Name, 1, 4) == "Trg_" then
			d = m
		else
			return
		end
	end
	if not d:IsA("Model") then
		return
	end
	local ime = d.Name
	if string.sub(ime, 1, 13) == "Trg_Lomaca_01" then
		task.defer(napraviLomacu, d)
	elseif string.sub(ime, 1, 17) == "Trg_Klupa_Krug_01" then
		task.defer(napraviParu, d)
	elseif string.sub(ime, 1, 22) == "Trg_Jarbol_Girlanda_01" or string.sub(ime, 1, 20) == "Trg_Stub_Girlanda_01" then
		zakaziGirlande()
	end
end

for _, d in workspace:GetDescendants() do
	proveri(d)
end
workspace.DescendantAdded:Connect(proveri)
workspace.DescendantRemoving:Connect(function(d: Instance)
	if d:IsA("Model") and (string.sub(d.Name, 1, 22) == "Trg_Jarbol_Girlanda_01" or string.sub(d.Name, 1, 20) == "Trg_Stub_Girlanda_01") then
		zakaziGirlande()
	end
end)
