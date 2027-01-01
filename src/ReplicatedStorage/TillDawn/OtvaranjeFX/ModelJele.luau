--!strict
--[[
	MODEL JELE  (ModuleScript "ModelJele" u ReplicatedStorage.TillDawn.OtvaranjeFX)

	Sklapa jelu iz runda_jele_v2 (telo, ukras na vrhu i boja sjaja = biom, prstenovi i veličina = nivo; vrh po biomu: MereFX.VRH) i daje pojedinačne delove predstave.
	  MJ.napravi(biom, nivo, rast?) -> Model   PrimaryPart "Koren" (nevidljiv, na dnu grudve), sve Anchored;
	                                                       rast = koliko je veća po zvezdici (bez njega sve iste)
	  MJ.deo(ime) -> BasePart?                               kopija dela iz foldera Modeli, u pravoj veličini
	  MJ.postavi(deo, ime, osnova)                           stavi deo tako da mu je pivot modela na CFrame osnova

	Jele: ReplicatedStorage.TillDawn.ModeliJela (izvoz/jele_runda_v2). Ostalo: ReplicatedStorage.TillDawn.OtvaranjeFX.Modeli (samo u Studiju; FBX-ovi iz izvoz/otvaranje_fx, bilo kako
	ugnježdeni, traže se po imenu dela). Dok ih nema, jela je od prostih blokova, pa sve radi i bez uvoza.
]]

local K = require(script.Parent.KonfigFX)
local Mere = require(script.Parent.MereFX)

local MJ = {}

local koren: Instance = script.Parent :: Instance

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end
local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

function MJ.sablon(ime: string): BasePart?
	local f = koren:FindFirstChild("Modeli")
	local d = if f then f:FindFirstChild(ime, true) else nil
	if not d and koren.Parent then
		-- iste jele kao u rundi (uvozi ih nit za izgled jela), da se ne dupliraju
		local jele = koren.Parent:FindFirstChild("ModeliJela")
		d = if jele then jele:FindFirstChild(ime, true) else nil
	end
	-- uvoz jednog dela ume da napravi Model istog imena sa delom unutra
	if d and not d:IsA("BasePart") then
		d = d:FindFirstChildWhichIsA("BasePart", true)
	end
	return if d and d:IsA("BasePart") then d else nil
end

local function mirno(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

function MJ.deo(ime: string): BasePart?
	local s = MJ.sablon(ime)
	if not s then
		return nil
	end
	local d = s:Clone()
	local m = Mere.KUTIJE[ime]
	if m then
		d.Size = v3(m.s)
	end
	d.PivotOffset = CFrame.new()
	-- Studio ume da okrene uvezeni mesh za 180°: atribut Okret (stepeni) stoji na folderu sa modelima
	local jele = if koren.Parent then koren.Parent:FindFirstChild("ModeliJela") else nil
	local izvor = if jele and s:IsDescendantOf(jele) then jele else koren:FindFirstChild("Modeli")
	-- deo uvezen drugačije od ostalih ima svoj Okret
	d:SetAttribute("Okret", s:GetAttribute("Okret") or (if izvor then izvor:GetAttribute("Okret") else nil))
	mirno(d)
	return d
end

function MJ.postavi(d: BasePart, ime: string, osnova: CFrame, razmera: number?)
	local m = Mere.KUTIJE[ime]
	d.CFrame = osnova * CFrame.new(if m then v3(m.c) * (razmera or 1) else Vector3.zero) * CFrame.Angles(0, math.rad((d:GetAttribute("Okret") :: any) or 0), 0)
end

local function blok(ime: string, velicina: Vector3, cf: CFrame, b: Color3, roditelj: Instance): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = velicina
	p.CFrame = cf
	p.Color = b
	p.Material = Enum.Material.SmoothPlastic
	mirno(p)
	p.Parent = roditelj
	return p
end

local function neon(p: BasePart, b: Color3)
	p.Material = Enum.Material.Neon
	p.Color = b
	p.CastShadow = false
end

local function prosto(m: Model, biom: string)
	blok("Deblo", Vector3.new(1.1, 0.8, 1.1), CFrame.new(0, 0.4, 0), Color3.fromRGB(94, 68, 46), m)
	for i = 0, 5 do
		local s = 2.3 - i * 0.36
		local cf = CFrame.new(0, 0.95 + i * 0.36, 0) * CFrame.Angles(0, i * 0.7, 0)
		blok("Iglice", Vector3.new(s, 0.3, s), cf, boja(K.BOJA_IGLICA[biom]):Lerp(Color3.new(1, 1, 1), i * 0.03), m)
	end
	local vrh = blok("Vrh", Vector3.new(0.45, 0.6, 0.45), CFrame.new(0, 3.2, 0), boja(K.BOJA_NEONA[biom]), m)
	neon(vrh, boja(K.BOJA_NEONA[biom]))
end

function MJ.napravi(biom: string, nivo: number, rast: number?): Model
	if not Mere.LAMPICE[biom] then
		biom = "Sever"
	end
	local bv = boja(K.BOJA_NEONA[biom])
	local m = Instance.new("Model")
	m.Name = `Jela_{biom}`
	local k = blok("Koren", Vector3.new(0.1, 0.1, 0.1), CFrame.new(), Color3.new(), m)
	k.Transparency = 1
	k.CastShadow = false
	m.PrimaryPart = k

	if MJ.sablon(`Telo_{biom}_Iglice`) then
		for _, sufiks in { "Deblo", "Iglice", "Sjaj" } do
			local ime = `Telo_{biom}_{sufiks}`
			local d = MJ.deo(ime)
			if d then
				MJ.postavi(d, ime, CFrame.new())
				if sufiks == "Sjaj" then
					neon(d, bv)
				end
				d.Parent = m
			end
		end
		local vrh = Mere.VRH[biom]
		for _, ime in { vrh.deo, vrh.deo .. "_Sjaj" } do
			local d = MJ.deo(ime)
			if d then
				MJ.postavi(d, ime, CFrame.new(v3(vrh.mesto)))
				if ime ~= vrh.deo then
					neon(d, bv)
				end
				d.Parent = m
			end
		end
	else
		prosto(m, biom)
	end

	for i = 1, math.min(nivo, 6) - 1 do
		local d = MJ.deo("Prsten_Nivo")
		if d then
			local r = 0.53 * (1.4 + 0.3 * i)
			d.Size = Vector3.new(d.Size.X * r, d.Size.Y, d.Size.Z * r)
			d.CFrame = CFrame.new(0, 0.12 + 0.13 * i, 0) * CFrame.Angles(math.rad((i % 2 * 2 - 1) * 4), i, 0)
			neon(d, bv)
			d.Parent = m
		end
	end
	if rast and nivo > 1 then
		m:ScaleTo(1 + rast * (nivo - 1))
	end
	return m
end

return table.freeze(MJ)
