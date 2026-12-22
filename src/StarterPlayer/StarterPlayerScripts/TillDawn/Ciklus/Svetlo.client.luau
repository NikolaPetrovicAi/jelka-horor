--!strict
--[[
	SVETLO  (LocalScript u StarterPlayerScripts.TillDawn.Ciklus) – nit T4

	Svetlo, nebo i magla kod svakog igrača lokalno (glatko, bez mrežnog saobraćaja).
	OD 21.12. (nit R): nema ciklusa dan/noć. Svetlo prati rundu skrivalice (workspace TD_Runda_* i
	Player TD_Uloga): na placu dan, u rundi odjednom noć, zadnjih 30 s svitanje (SvetloFaze.runda).
	Preseti su u ReplicatedStorage.TillDawn.Ciklus.SvetloFaze.

	Radi samo u Play testu i u igri; u uređivanju u Studiju mapa ostaje dan bez magle.
	Zamenjuje stare Faza2_Svetlo_Play i Test_NocMagla_Play.

	Pauza za probe: Lighting:SetAttribute("Ciklus_Pauza", true) -> ova skripta ne menja svetlo
	(npr. ProbaSenke dugme Daylight). false/nil -> nastavlja.
	Telefon (samo dodir): noću malo veća ekspozicija, da mrak ne postane crn ekran.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local TD = ReplicatedStorage:WaitForChild("TillDawn")
local Mapa = TD:WaitForChild("Ciklus")
local SF = require(Mapa:WaitForChild("SvetloFaze"))

local function boja(b: { number }): Color3
	return Color3.fromRGB(b[1], b[2], b[3])
end

------------------------------------------------------------------ jednom na početku
-- Isto kao odobrena Faza 2 (varijanta A): mesec, zvezde, blag bloom, bez sunčevih zraka i zamućenja.
local nebo = Lighting:FindFirstChildOfClass("Sky")
if nebo then
	nebo.MoonAngularSize = 14
	nebo.StarCount = 3000
end
local zraci = Lighting:FindFirstChildOfClass("SunRaysEffect")
if zraci then
	zraci.Enabled = false
end
local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
if bloom then
	bloom.Intensity = 0.6
	bloom.Threshold = 1.5
	bloom.Size = 24
end
local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
if dof then
	dof.Enabled = false
end
Lighting.GlobalShadows = true

local magla = Lighting:FindFirstChildOfClass("Atmosphere")
if not magla then
	local nova = Instance.new("Atmosphere")
	nova.Name = "Magla_Ciklus"
	nova.Parent = Lighting
	magla = nova
end
local atm = magla :: Atmosphere

local samoDodir = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

------------------------------------------------------------------ svaki frejm
-- Od 21.12. (nit R) svetlo prati RUNDU skrivalice, ne ciklus dan/noć:
-- na placu dan; kad runda počne odjednom noć; zadnjih 30 s sviće (workspace atributi TD_Runda_*).
local KR = require(TD:WaitForChild("Runda"):WaitForChild("KonfigRunde"))
local igrac = game:GetService("Players").LocalPlayer

local function primeni()
	if Lighting:GetAttribute("Ciklus_Pauza") == true then
		return
	end
	local faza = workspace:GetAttribute("TD_Runda_Faza")
	if type(faza) ~= "string" then
		return -- server još nije pokrenuo Rundu
	end
	local uloga = igrac:GetAttribute("TD_Uloga")
	local uRundi = uloga == "Tragac" or uloga == "Cuvar"
	local kraj = workspace:GetAttribute("TD_Runda_Kraj")
	local pobednik = workspace:GetAttribute("TD_Runda_Pobednik")
	local p, sat = SF.runda(
		faza,
		uRundi,
		workspace:GetServerTimeNow(),
		if type(kraj) == "number" then kraj else 0,
		KR.SVITANJE_SEKUNDI,
		KR.NOC_SEKUNDI,
		if type(pobednik) == "string" then pobednik else nil
	)

	Lighting.ClockTime = sat
	Lighting.Brightness = p.Brightness
	Lighting.Ambient = boja(p.Ambient)
	Lighting.OutdoorAmbient = boja(p.OutdoorAmbient)
	Lighting.ColorShift_Top = boja(p.ColorShift_Top)
	Lighting.ColorShift_Bottom = boja(p.ColorShift_Bottom)
	Lighting.EnvironmentDiffuseScale = p.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = p.EnvironmentSpecularScale
	Lighting.ExposureCompensation = p.ExposureCompensation + (if samoDodir then SF.MOBILNI_EKSPOZICIJA * p.Mrak else 0)

	atm.Density = p.MaglaGustina
	atm.Offset = p.MaglaOffset
	atm.Color = boja(p.MaglaBoja)
	atm.Decay = boja(p.MaglaDecay)
	atm.Haze = p.MaglaHaze
	atm.Glare = p.MaglaGlare
end

-- 20 puta u sekundi je dovoljno za glatke prelaze i pomeranje meseca, a štedi telefon.
local OSVEZI = 1 / 20
local akumulirano = OSVEZI
RunService.Heartbeat:Connect(function(dt)
	akumulirano += dt
	if akumulirano < OSVEZI then
		return
	end
	akumulirano = 0
	primeni()
end)
