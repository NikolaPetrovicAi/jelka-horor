-- Faza 2: nocno svetlo i magla za test komad.
-- Varijanta A = Realistic + PrioritizeLightingQuality (naslednik starog "Future")
-- Varijanta B = Soft bez prioriteta kvaliteta (laksi nacin, kao stari "ShadowMap")
local M = {}

M.Noc = {
	ClockTime = 0,
	Brightness = 2,
	Ambient = Color3.fromRGB(18, 20, 30),
	OutdoorAmbient = Color3.fromRGB(55, 65, 95),
	ColorShift_Top = Color3.fromRGB(90, 110, 160),
	ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
	EnvironmentDiffuseScale = 0.3,
	EnvironmentSpecularScale = 0.2,
	FogStart = 30,
	FogEnd = 260,
	FogColor = Color3.fromRGB(20, 25, 38),
	ExposureCompensation = 0,
	GlobalShadows = true,
}

-- Atmosphere: gusca pri tlu, guta vrhove divovskih jela (210 studova)
M.Magla = {
	Density = 0.70, -- Nikola 2.12.: "super" (0.42 je bilo preretko)
	Offset = 0.25,
	Color = Color3.fromRGB(38, 46, 68),
	Decay = Color3.fromRGB(14, 17, 28),
	Haze = 2.2,
	Glare = 0,
}

M.Varijante = {
	A = { LightingStyle = Enum.LightingStyle.Realistic, PrioritizeLightingQuality = true },
	B = { LightingStyle = Enum.LightingStyle.Soft, PrioritizeLightingQuality = false },
}

function M.primeni(varijanta)
	local L = game:GetService("Lighting")
	for k, v in pairs(M.Noc) do L[k] = v end
	-- LightingStyle se ne moze menjati iz skripte u igri (vazi ono sto je sacuvano u mestu), pa pcall da ostatak radi
	for k, v in pairs(M.Varijante[varijanta or "A"]) do pcall(function() L[k] = v end) end
	local sky = L:FindFirstChildOfClass("Sky")
	if sky then sky.MoonAngularSize = 14 sky.StarCount = 3000 end
	local rays = L:FindFirstChildOfClass("SunRaysEffect")
	if rays then rays.Enabled = false end
	local bloom = L:FindFirstChildOfClass("BloomEffect")
	if bloom then bloom.Intensity = 0.6 bloom.Threshold = 1.5 bloom.Size = 24 end
	-- Predlog 3 (Nikola 2.12.): prava magla Atmosphere, samo na Play. Sa Atmosphere stara FogEnd magla se ignorise.
	local atm = L:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Name = "Magla_Noc"
	atm.Density = M.Magla.Density
	atm.Offset = M.Magla.Offset
	atm.Color = M.Magla.Color
	atm.Decay = M.Magla.Decay
	atm.Haze = M.Magla.Haze
	atm.Glare = M.Magla.Glare
	atm.Parent = L
	-- Predlog 16: zamucenje daljine iskljuceno (magla vec radi taj posao, stedi FPS na telefonu)
	local dof = L:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then dof.Enabled = false end
	L:SetAttribute("Faza2Varijanta", varijanta or "A")
end

return M
