--!strict
--[[
	ZAMENSKI MODEL  (ModuleScript u ServerScriptService.TillDawn.JeleSuma)

	Privremena mladica od Roblox delova dok ne stignu pravi modeli iz niti T2
	(ServerStorage.TillDawn.Jele.Jela_<id>). Ista pravila kao T2:
	  - ime Jela_<id>, pivot na dnu grudve, PrimaryPart = grudva
	  - deo "_Sjaj" (sjaj/aura po retkosti; klijent ga pali i gasi)
	  - Attachment "Ruke" u grudvi (hvatište za ruke, T5)
	Visina = KonfigJela retkost.visina. Boja iglica blago vuče ka boji retkosti, da se na probi vidi šta je šta.
]]

local KonfigJela = require(game:GetService("ReplicatedStorage"):WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("KonfigJela"))

local Z = {}

local ZELENA = Color3.fromRGB(38, 62, 40)
local ZEMLJA = Color3.fromRGB(74, 54, 38)
local KORA = Color3.fromRGB(70, 50, 36)

-- posebne boje iglica za neke vrste (samo zamena; pravi izgled je T2)
local BOJA_VRSTE: { [string]: Color3 } = {
	Blatnjava = Color3.fromRGB(58, 60, 38),
	Suva = Color3.fromRGB(110, 84, 50),
	Snezna = Color3.fromRGB(200, 210, 215),
	Senka = Color3.fromRGB(14, 14, 18),
	Ukleta = Color3.fromRGB(170, 200, 210),
}

local function deo(ime: string, oblik: Enum.PartType, velicina: Vector3, cf: CFrame, boja: Color3, materijal: Enum.Material, roditelj: Instance): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Shape = oblik
	p.Size = velicina
	p.CFrame = cf
	p.Color = boja
	p.Material = materijal
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = roditelj
	return p
end

function Z.napravi(vrstaId: string): Model
	local v = KonfigJela.vrsta(vrstaId)
	local r = KonfigJela.retkost(vrstaId)
	assert(v and r, "ZamenskiModel: nepoznata vrsta " .. tostring(vrstaId))
	local h = r.visina
	local m = Instance.new("Model")
	m.Name = "Jela_" .. vrstaId

	local bojaR = Color3.fromRGB(r.boja[1], r.boja[2], r.boja[3])
	local iglice = BOJA_VRSTE[vrstaId] or ZELENA:Lerp(bojaR, if r.nivo >= 2 then 0.3 else 0)

	-- grudva zemlje sa korenom (malo spljoštena lopta), dno na y = 0
	local dg = math.max(1.1, h * 0.32)
	local grudva = deo("Grudva", Enum.PartType.Ball, Vector3.one * dg, CFrame.new(0, dg * 0.42, 0), ZEMLJA, Enum.Material.Ground, m)
	grudva.CanCollide = true
	local vrhGrudve = dg * 0.85

	-- deblo
	local hd = h * 0.22
	deo("Deblo", Enum.PartType.Cylinder, Vector3.new(hd, h * 0.07, h * 0.07),
		CFrame.new(0, vrhGrudve + hd / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), KORA, Enum.Material.Wood, m)

	-- tri sprata iglica (valjci koji se sužavaju) + vrh
	local y = vrhGrudve + hd * 0.6
	local ostatak = h - y
	local spratovi = { { 0.62, 0.36 }, { 0.46, 0.32 }, { 0.3, 0.3 } }
	for i, s in spratovi do
		local sirina = h * s[1]
		local visina = ostatak * s[2]
		local p = deo("Iglice" .. i, Enum.PartType.Cylinder, Vector3.new(visina, sirina, sirina),
			CFrame.new(0, y + visina / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), iglice, Enum.Material.Grass, m)
		if vrstaId == "Ukleta" then
			p.Transparency = 0.45
		end
		y += visina * 0.8
	end
	local vrh = deo("Vrh", Enum.PartType.Ball, Vector3.one * h * 0.12, CFrame.new(0, y + h * 0.04, 0), iglice, Enum.Material.Grass, m)
	if vrstaId == "Ukleta" then
		vrh.Transparency = 0.45
	end

	-- sjaj po retkosti (klijent menja providnost: budna/spava)
	local sjaj = deo("_Sjaj", Enum.PartType.Ball, Vector3.one * math.max(0.6, h * 0.16), CFrame.new(0, y + h * 0.04, 0),
		bojaR, Enum.Material.Neon, m)
	sjaj.CastShadow = false
	sjaj.CanQuery = false
	sjaj.Transparency = 1
	if r.nivo < 2 then
		sjaj:Destroy()
	end

	local ruke = Instance.new("Attachment")
	ruke.Name = "Ruke"
	ruke.Position = Vector3.new(0, 0, 0)
	ruke.Parent = grudva

	m.PrimaryPart = grudva
	m.WorldPivot = CFrame.new(0, 0, 0)
	m:SetAttribute("TD_Zamena", true)
	return m
end

return Z
