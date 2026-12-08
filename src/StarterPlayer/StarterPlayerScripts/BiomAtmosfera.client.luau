--!strict
--[[
	BIOM ATMOSFERA  (LocalScript u StarterPlayer.StarterPlayerScripts)  – nit C plana "tlo po biomima"

	Po položaju kamere postepeno menja svetlo (Lighting.Ambient, OutdoorAmbient,
	ColorShift_Top), boju slike (ColorCorrection "Biom_Boja" u kameri) i čestice po biomu.
	Magla (Atmosphere) se NE menja – ista je u celoj mapi (odluka Nikole 7.12.).
	Profili i težine: ReplicatedStorage.BiomiAtmosfera. Sve je lokalno (samo kod ovog igrača).

	- Prelaz nikad nagao: težine se pretapaju u prostoru (pojas ~140 studova) i u vremenu (≈4 s);
	  posle teleporta/spawna prvi kadar se postavi odmah.
	- Dan/noć: čita Lighting.ClockTime (server) i meša noćni i dnevni profil (svitanje 5–7, sumrak 17–19).
	- Ova skripta je "vlasnik" Lighting.Ambient/
	  OutdoorAmbient/ColorShift_Top u igri. Server (Faza2_Svetlo_Play) i dalje postavlja ostalo
	  (ClockTime, Brightness, senke, nebo). Test_NocMagla_Play menja samo FogStart/FogEnd/FogColor,
	  koje Atmosphere ionako gasi, pa ne smeta.
	- Ime bioma se NE prikazuje na ekranu (odluka Nikole). Za test: atribut LocalPlayer "BiomTrenutni".
	- Sneg: upisuje množilac u ReplicatedStorage.DetaljiOkoIgraca atribut "PahuljeBiom" (čita SnegCestice).

	Atributi na Lighting (opcioni, postavljaju se u Studiju):
	  BiomAtmosfera (bool, true)  – false = isključeno, vraćaju se vrednosti sa servera
	  BiomPretapanje (broj, 4)    – sekundi za pretapanje
	  BiomTeksturaIglica, BiomTeksturaKristal, BiomTeksturaPepeo (rbxassetid://...) – inače ugrađene
	  BiomCestice (broj, 1)       – množilac broja čestica (telefon)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")

local BA = require(RS:WaitForChild("BiomiAtmosfera"))
local igrac = Players.LocalPlayer

type Profil = BA.Profil

------------------------------------------------------------------ podešavanja
local OSVEZI = 1 / 15 -- koliko često računa (s)
local ISPOD_MAPE = -400 -- lavirint (~ -1000): ne menjaj biom, bez čestica

local function atribut(ime: string, rezerva: any): any
	local v = Lighting:GetAttribute(ime)
	if v == nil then
		return rezerva
	end
	return v
end

local function tekstura(ime: string, rezerva: string): string
	local v = Lighting:GetAttribute(ime)
	if typeof(v) == "string" and v ~= "" then
		return v
	end
	return rezerva
end

------------------------------------------------------------------ Atmosphere i boja
local atm: Atmosphere? = nil
local function nadjiAtmosferu(): Atmosphere?
	if atm and atm.Parent == Lighting then
		return atm
	end
	atm = Lighting:FindFirstChildOfClass("Atmosphere")
	return atm
end

-- vrednosti sa servera, da se vrate kad se BiomAtmosfera isključi
local original: { [string]: any }? = nil
local function zapamtiOriginal()
	local a = nadjiAtmosferu()
	if original or not a then
		return
	end
	original = {
		Density = a.Density, Offset = a.Offset, Color = a.Color, Decay = a.Decay, Haze = a.Haze,
		Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ColorShift_Top = Lighting.ColorShift_Top,
	}
end
local function vratiOriginal()
	local o = original
	local a = nadjiAtmosferu()
	if not o then
		return
	end
	if a then
		a.Density, a.Offset, a.Color, a.Decay, a.Haze = o.Density, o.Offset, o.Color, o.Decay, o.Haze
	end
	Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = o.Ambient, o.OutdoorAmbient, o.ColorShift_Top
end

local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "Biom_Boja"
cc.Enabled = true

local function postaviCC()
	local kam = workspace.CurrentCamera
	if kam and cc.Parent ~= kam then
		cc.Parent = kam
	end
end
postaviCC()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(postaviCC)

------------------------------------------------------------------ čestice
local Svet = Instance.new("Folder")
Svet.Name = "BiomCestice_Lokalno"
Svet.Parent = workspace

local function ploca(ime: string, vel: Vector3): Part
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
	p.CFrame = CFrame.new(0, 10000, 0)
	p.Parent = Svet
	return p
end

local function ns(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end
local function providnost(pocetak: number, sredina: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(pocetak, sredina),
		NumberSequenceKeypoint.new(0.85, sredina),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local gornja = ploca("Gore", Vector3.new(80, 1, 80)) -- iglice, kristali, pepeo padaju odozgo
local donja = ploca("Dole", Vector3.new(70, 1, 70)) -- dim pri tlu

-- Sever: iglice padaju polako, vrte se (izdužene, tamne)
local iglice = Instance.new("ParticleEmitter")
iglice.Name = "Iglice"
iglice.Texture = tekstura("BiomTeksturaIglica", "rbxasset://textures/particles/sparkles_main.dds")
iglice.Shape = Enum.ParticleEmitterShape.Box
iglice.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
iglice.EmissionDirection = Enum.NormalId.Bottom
iglice.Rate = 0
iglice.Lifetime = NumberRange.new(8, 12)
iglice.Speed = NumberRange.new(1.5, 3)
iglice.SpreadAngle = Vector2.new(20, 20)
iglice.Acceleration = Vector3.new(0.4, -0.8, 0.2)
iglice.Drag = 0.5
iglice.Rotation = NumberRange.new(0, 360)
iglice.RotSpeed = NumberRange.new(-140, 140)
iglice.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2, 0.06), NumberSequenceKeypoint.new(1, 0.2, 0.06) })
if Lighting:GetAttribute("BiomTeksturaIglica") == nil then
	iglice.Squash = ns(-1.6, -1.6) -- ugrađena tekstura je okrugla: uže i duže = iglica
else
	iglice.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5, 0.15), NumberSequenceKeypoint.new(1, 0.5, 0.15) })
end
iglice.Transparency = providnost(0.08, 0.1)
iglice.Color = ColorSequence.new(Color3.fromRGB(70, 82, 52), Color3.fromRGB(96, 78, 50))
iglice.LightInfluence = 1
iglice.Brightness = 1
iglice.Orientation = Enum.ParticleOrientation.FacingCamera
iglice.Parent = gornja

-- Istok: ledeni kristali lebde i svetlucaju na svetlu
local kristali = Instance.new("ParticleEmitter")
kristali.Name = "Kristali"
kristali.Texture = tekstura("BiomTeksturaKristal", "rbxasset://textures/particles/sparkles_main.dds")
kristali.Shape = Enum.ParticleEmitterShape.Box
kristali.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
kristali.EmissionDirection = Enum.NormalId.Bottom
kristali.Rate = 0
kristali.Lifetime = NumberRange.new(9, 14)
kristali.Speed = NumberRange.new(0.3, 1)
kristali.SpreadAngle = Vector2.new(60, 60)
kristali.Acceleration = Vector3.new(0.3, -0.25, 0.1)
kristali.Drag = 1
kristali.Rotation = NumberRange.new(0, 360)
kristali.RotSpeed = NumberRange.new(-30, 30)
kristali.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.07, 0.04), NumberSequenceKeypoint.new(1, 0.09, 0.04) })
kristali.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.1, 0.2),
	NumberSequenceKeypoint.new(0.3, 0.7),
	NumberSequenceKeypoint.new(0.5, 0.1),
	NumberSequenceKeypoint.new(0.7, 0.6),
	NumberSequenceKeypoint.new(0.9, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
kristali.Color = ColorSequence.new(Color3.fromRGB(205, 228, 255))
kristali.LightEmission = 0.6
kristali.LightInfluence = 0.7
kristali.Brightness = 1.6
kristali.Parent = gornja

-- Jug: piljevina i pepeo (sitne smeđe-sive pahuljice, neravne)
local pepeo = Instance.new("ParticleEmitter")
pepeo.Name = "Pepeo"
pepeo.Texture = tekstura("BiomTeksturaPepeo", "rbxasset://textures/particles/sparkles_main.dds")
pepeo.Shape = Enum.ParticleEmitterShape.Box
pepeo.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
pepeo.EmissionDirection = Enum.NormalId.Bottom
pepeo.Rate = 0
pepeo.Lifetime = NumberRange.new(8, 11)
pepeo.Speed = NumberRange.new(1, 2.2)
pepeo.SpreadAngle = Vector2.new(30, 30)
pepeo.Acceleration = Vector3.new(0.8, -0.5, 0.3)
pepeo.Drag = 0.7
pepeo.Rotation = NumberRange.new(0, 360)
pepeo.RotSpeed = NumberRange.new(-90, 90)
pepeo.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.11, 0.05), NumberSequenceKeypoint.new(1, 0.09, 0.04) })
pepeo.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4, 0.5), NumberSequenceKeypoint.new(1, -0.3, 0.5) })
pepeo.Transparency = providnost(0.1, 0.2)
pepeo.Color = ColorSequence.new(Color3.fromRGB(120, 100, 78), Color3.fromRGB(95, 92, 88))
pepeo.LightInfluence = 1
pepeo.Parent = gornja

-- Jug: slab dim pri tlu (veliki retki pramenovi, sporo se vuku)
local dim = Instance.new("ParticleEmitter")
dim.Name = "Dim"
dim.Texture = "rbxasset://textures/particles/smoke_main.dds"
dim.Shape = Enum.ParticleEmitterShape.Box
dim.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
dim.EmissionDirection = Enum.NormalId.Top
dim.Rate = 0
dim.Lifetime = NumberRange.new(10, 16)
dim.Speed = NumberRange.new(0.2, 0.6)
dim.SpreadAngle = Vector2.new(80, 80)
dim.Acceleration = Vector3.new(0.6, 0.05, 0.2)
dim.Drag = 0.3
dim.Rotation = NumberRange.new(0, 360)
dim.RotSpeed = NumberRange.new(-6, 6)
dim.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6, 2), NumberSequenceKeypoint.new(1, 16, 4) })
dim.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.88),
	NumberSequenceKeypoint.new(0.7, 0.9),
	NumberSequenceKeypoint.new(1, 1),
})
dim.Color = ColorSequence.new(Color3.fromRGB(92, 80, 68))
dim.LightInfluence = 1
dim.Parent = donja

local STOPA = { iglice = 22, kristali = 45, pepeo = 30, dim = 2.2 }

------------------------------------------------------------------ mešanje
local tezine: BA.Tezine = {}
local prvi = true

local function pomesaj(t: BA.Tezine, noc: number): Profil
	local sum: { [string]: number } = {}
	local boje: { [string]: Vector3 } = {}
	for biom, w in pairs(t) do
		if w > 1e-4 then
			for i, deo in ipairs({ BA.Noc[biom], BA.Dan[biom] }) do
				local k = if i == 1 then w * noc else w * (1 - noc)
				if k > 0 then
					for ime, v in pairs(deo :: any) do
						if typeof(v) == "Color3" then
							local c = v :: Color3
							boje[ime] = (boje[ime] or Vector3.zero) + Vector3.new(c.R, c.G, c.B) * k
						else
							sum[ime] = (sum[ime] or 0) + (v :: number) * k
						end
					end
				end
			end
		end
	end
	local rez: any = {}
	for ime, v in pairs(sum) do
		rez[ime] = v
	end
	for ime, v in pairs(boje) do
		rez[ime] = Color3.new(math.clamp(v.X, 0, 1), math.clamp(v.Y, 0, 1), math.clamp(v.Z, 0, 1))
	end
	return rez :: Profil
end

local function primeni(p: Profil, ispod: boolean)
	zapamtiOriginal()
	-- Magla (Atmosphere) je ISTA svuda (Nikola 7.12.): ova skripta je više ne menja.
	-- Polja gustina/pomak/boja/opadanje/izmaglica u profilima se ne koriste.
	Lighting.Ambient = p.ambijent
	Lighting.OutdoorAmbient = p.spoljniAmbijent
	Lighting.ColorShift_Top = p.nijansaGore
	cc.TintColor = p.ton
	cc.Saturation = p.zasicenost
	cc.Contrast = p.kontrast
	cc.Brightness = p.osvetljenje

	local m = atribut("BiomCestice", 1)
	m = if typeof(m) == "number" then m else 1
	if ispod then
		m = 0
	end
	iglice.Rate = STOPA.iglice * p.iglice * m
	kristali.Rate = STOPA.kristali * p.kristali * m
	pepeo.Rate = STOPA.pepeo * p.pepeo * m
	dim.Rate = STOPA.dim * p.dim * m

	local koren = RS:FindFirstChild("DetaljiOkoIgraca")
	if koren then
		koren:SetAttribute("PahuljeBiom", math.floor(p.sneg * 100 + 0.5) / 100)
	end
end

------------------------------------------------------------------ petlja
local sledece = 0
local poslednjeVreme = os.clock()
local poslednjaPoz: Vector3? = nil
local bioUgasen = false

RunService.RenderStepped:Connect(function()
	local kam = workspace.CurrentCamera
	if not kam then
		return
	end
	local cpos = kam.CFrame.Position
	local napred = kam.CFrame.LookVector * Vector3.new(1, 0, 1) * 12
	gornja.CFrame = CFrame.new(cpos + napred + Vector3.new(0, 22, 0))
	donja.CFrame = CFrame.new(cpos + napred * 2 + Vector3.new(0, -4, 0))

	local sad = os.clock()
	if sad < sledece then
		return
	end
	sledece = sad + OSVEZI
	local dt = math.min(sad - poslednjeVreme, 1)
	poslednjeVreme = sad

	if atribut("BiomAtmosfera", true) == false then
		if not bioUgasen then
			bioUgasen = true
			cc.Enabled = false
			vratiOriginal()
			iglice.Rate, kristali.Rate, pepeo.Rate, dim.Rate = 0, 0, 0, 0
			local koren = RS:FindFirstChild("DetaljiOkoIgraca")
			if koren then
				koren:SetAttribute("PahuljeBiom", nil)
			end
		end
		prvi = true
		return
	end
	if bioUgasen then
		bioUgasen = false
		cc.Enabled = true
	end

	-- položaj: lik ako postoji (kamera može biti daleko u trećem licu), inače kamera
	local lik = igrac.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if hrp then hrp.Position else cpos
	local ispod = pos.Y < ISPOD_MAPE

	-- teleport/spawn: odmah postavi (bez pretapanja kroz celu mapu)
	if poslednjaPoz and (pos - poslednjaPoz).Magnitude > 150 then
		prvi = true
	end
	poslednjaPoz = pos

	if not ispod or prvi then
		local cilj = BA.tezine(pos.X, pos.Z)
		if prvi then
			tezine = cilj
			prvi = false
		else
			local tau = atribut("BiomPretapanje", 4)
			tau = if typeof(tau) == "number" and tau > 0.05 then tau else 4
			local k = 1 - math.exp(-dt / tau)
			for _, b in ipairs(BA.BIOMI) do
				local s = tezine[b] or 0
				tezine[b] = s + ((cilj[b] or 0) - s) * k
			end
		end
	end

	local najjaci, najW = "Baza", -1
	for b, w in pairs(tezine) do
		if w > najW then
			najjaci, najW = b, w
		end
	end
	igrac:SetAttribute("BiomTrenutni", najjaci)

	primeni(pomesaj(tezine, BA.nocnost(Lighting.ClockTime)), ispod)
end)
