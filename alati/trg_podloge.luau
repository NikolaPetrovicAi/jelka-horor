--[[
	Podloge, staze, trava i led na trgu (nit "Napravi podloge i travu trga", Nikola odobrio predlog 23.12.2026).
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.

	Priprema: FBX-ove iz izvoz/trg_podloge uploadovati kao Model, ubaciti u ServerStorage.Uvoz_Podloge
	i nazvati kao FBX bez nastavka.
	  _G.TP.podaci(spisakJson, slike)  -- sadržaj spisak.json + { ["Okolina_Staza_ColorMap"] = "rbxassetid://...", ... }
	                                      Sneg, Sneg_Tanak i Baza_Sneg_Utaban alat sam nađe u mestu
	  _G.TP.izvestaj()   -- šta fali i šta će se skloniti (ništa ne menja); mora "fali 0"
	  _G.TP.postavi()    -- (ponovo) postavi u workspace.Mapa.Baza4x4.OkolinaTrga; staro ide u ServerStorage.Sklonjeno_Baza_Krug
	  _G.TP.vrati()      -- ukloni postavljeno i vrati sklonjeno
]]

local HttpService = game:GetService("HttpService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local T = {}
local V = Vector3.new
local FOLDER = "OkolinaTrga"
local ATR = "SklonjenoOkolina2312"
local VRSTE = { "ColorMap", "NormalMap", "RoughnessMap" }
local spisak: any, slike: { [string]: string } = nil, {}

local function baza(): Instance
	return workspace.Mapa.Baza4x4
end

local function uvoz(ime: string): Instance?
	local u = ServerStorage:FindFirstChild("Uvoz_Podloge")
	return u and u:FindFirstChild(ime)
end

local function delovi(m: Instance): { [string]: MeshPart }
	local r = {}
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then
			r[d.Name] = d
		end
	end
	return r
end

-- slike koje su već u mestu: MaterialVariant za tlo, sneg trga za Sneg i Sneg_Tanak
local function nadjiPostojece()
	for _, d in MaterialService:GetDescendants() do
		if d:IsA("MaterialVariant") and d.Name == "Baza_Sneg_Utaban" then
			for _, v in VRSTE do
				local id = (d :: any)[v]
				if id ~= "" then
					slike["Baza_Sneg_Utaban_" .. v] = slike["Baza_Sneg_Utaban_" .. v] or id
				end
			end
		end
	end
	for _, mesto in { baza(), ServerStorage } do
		for _, d in mesto:GetDescendants() do
			local t = d:IsA("MeshPart") and string.match(d.Name, "^Trg_Sneg_%d+__(.+)$")
			local a = t and d:FindFirstChildOfClass("SurfaceAppearance")
			if a then
				for _, v in VRSTE do
					local id = (a :: any)[v]
					if id ~= "" then
						slike[t .. "_" .. v] = slike[t .. "_" .. v] or id
					end
				end
			end
		end
	end
end

function T.podaci(json: string, s: { [string]: string })
	spisak = HttpService:JSONDecode(json)
	slike = table.clone(s)
	nadjiPostojece()
end

local function vrsteZa(tekstura: string): { string }
	return if tekstura == "Okolina_Trava" then { "ColorMap" } else VRSTE
end

-- stari sneg trga i stvari iz jugoistočnog ugla (tu je sada jezerce)
local function zaSklanjanje(): { Instance }
	local r = {}
	local sneg, kit = baza():FindFirstChild("SnegTrga"), baza():FindFirstChild("KitTrga")
	for _, c in if sneg then sneg:GetChildren() else {} do
		if c.Name == "Trg_Sneg_01" then
			table.insert(r, c)
		end
	end
	for _, c in if kit then kit:GetChildren() else {} do
		if c:IsA("Model") then
			local p = c:GetPivot().Position
			if p.X > 25 and p.X < 66 and p.Z > 25 and p.Z < 66 then
				table.insert(r, c)
			end
		end
	end
	return r
end

function T.izvestaj()
	local fali, vidjeno = {}, {}
	for _, m in spisak.modeli do
		local s = uvoz(m.model)
		local d = if s then delovi(s) else {}
		if not s then
			table.insert(fali, "model " .. m.model)
		end
		for _, o in m.delovi do
			if s and not d[o.deo] then
				table.insert(fali, "deo " .. o.deo)
			end
			for _, v in vrsteZa(o.tekstura) do
				local k = o.tekstura .. "_" .. v
				if not slike[k] and not vidjeno[k] then
					vidjeno[k] = true
					table.insert(fali, "slika " .. k)
				end
			end
		end
	end
	print(("[Podloge] fali %d: %s"):format(#fali, table.concat(fali, ", ")))
	for _, c in zaSklanjanje() do
		print("[Podloge] sklanja se:", c:GetFullName(), c:IsA("Model") and c:GetPivot().Position or "")
	end
	return fali
end

-- za koliko je model okrenut pri uvozu (FBX ume da dođe za 180°): uzmi ugao gde se delovi poklapaju sa spiskom
local function ispravka(m: any, d: { [string]: MeshPart }): CFrame
	local ps, es, n = Vector3.zero, Vector3.zero, #m.delovi
	for _, o in m.delovi do
		ps += d[o.deo].Position / n
		es += V(o.poz[1], o.poz[2], o.poz[3]) / n
	end
	local najbolji, greska = CFrame.identity, math.huge
	for _, ugao in { math.pi, 0, math.pi / 2, -math.pi / 2 } do
		local r = CFrame.Angles(0, ugao, 0)
		local g = 0
		for _, o in m.delovi do
			g = math.max(g, (r * (d[o.deo].Position - ps) - (V(o.poz[1], o.poz[2], o.poz[3]) - es)).Magnitude)
		end
		if g < greska - 0.01 then
			najbolji, greska = r, g
		end
	end
	if greska > 0.2 then
		warn(("[Podloge] %s: delovi odstupaju %.2f studova od spiska"):format(m.model, greska))
	end
	return CFrame.new(es) * najbolji * CFrame.new(-ps)
end

local function doteraj(p: MeshPart, o: any)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.DoubleSided = o.DoubleSided == true
	p.Color = Color3.new(1, 1, 1)
	p.Material = Enum.Material.SmoothPlastic
	for _, c in p:GetChildren() do
		if c:IsA("SurfaceAppearance") or c:IsA("BasePart") then
			c:Destroy()
		end
	end
	local a = Instance.new("SurfaceAppearance")
	for _, v in vrsteZa(o.tekstura) do
		(a :: any)[v] = assert(slike[o.tekstura .. "_" .. v], "nema slike " .. o.tekstura .. "_" .. v)
	end
	a.AlphaMode = if o.AlphaMode == "Transparency" then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
	if o.Color then
		a.Color = Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3])
	end
	a.Parent = p
end

local function folder(ime: string, rod: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = ime
	f.Parent = rod
	return f
end

local function sklonjeno(): Instance
	return ServerStorage:FindFirstChild("Sklonjeno_Baza_Krug") or folder("Sklonjeno_Baza_Krug", ServerStorage)
end

function T.postavi()
	assert(spisak, "prvo _G.TP.podaci(...)")
	assert(#T.izvestaj() == 0, "fali nešto, vidi izveštaj")
	local zrak = RaycastParams.new()
	zrak.FilterType = Enum.RaycastFilterType.Include
	zrak.FilterDescendantsInstances = { baza().Pod, workspace.Mapa.Teren }
	local function tlo(x: number, z: number): number
		local r = workspace:Raycast(V(x, 60, z), V(0, -120, 0), zrak)
		assert(r, ("nema tla na %d,%d"):format(x, z))
		return r.Position.Y
	end
	local yTrg = tlo(30, 30)
	local yIzlaz = {
		Sever = tlo(4, -146),
		Istok = tlo(146, 4),
		Jug = tlo(-4, 146),
		Zapad = tlo(-146, -4),
	}
	local function visina(ime: string): number
		local k = string.match(ime, "Izlaz_(%a+)")
		return if k then yIzlaz[k] else yTrg
	end
	for k, y in yIzlaz do
		print(("[Podloge] teren na izlazu %s: %.3f"):format(k, y))
	end

	local staro = baza():FindFirstChild(FOLDER)
	if staro then
		staro:Destroy()
	end
	for _, c in zaSklanjanje() do
		c:SetAttribute(ATR, (c.Parent :: Instance):GetFullName())
		c.Parent = sklonjeno()
	end
	local koren = folder(FOLDER, baza())
	local n = 0
	for _, m in spisak.modeli do
		local d = delovi(uvoz(m.model) :: Instance)
		local isp = ispravka(m, d)
		local novi = Instance.new("Model")
		novi.Name = m.model
		for _, o in m.delovi do
			local p = d[o.deo]:Clone()
			doteraj(p, o)
			p.CFrame = CFrame.new(0, visina(m.model), 0) * isp * d[o.deo].CFrame
			p.Parent = novi
			n += 1
		end
		novi.Parent = koren
	end
	-- nevidljive ravne ploče: noge stoje na podlozi i korak zvuči kao ta podloga
	local kf = folder("Kolizija", koren)
	for _, k in spisak.kolizija do
		local p = Instance.new("Part")
		p.Name = "Tlo_" .. k[1]
		p.Anchored = true
		p.Transparency = 1
		p.CastShadow = false
		p.CanTouch = false
		p.Material = (Enum.Material :: any)[k[8]]
		p.Size = V(k[5], 0.4, k[6])
		p.CFrame = CFrame.new(k[2], visina(k[1]) + k[3] - 0.2, k[4]) * CFrame.Angles(0, math.rad(k[7]), 0)
		p.Parent = kf
	end
	print(("[Podloge] postavljeno %d delova i %d ploča, kaldrma y = %.3f"):format(n, #spisak.kolizija, yTrg))
	return n
end

function T.vrati()
	local s = baza():FindFirstChild(FOLDER)
	if s then
		s:Destroy()
	end
	local n = 0
	for _, c in sklonjeno():GetChildren() do
		local put = c:GetAttribute(ATR)
		if put then
			local rod: Instance? = game
			for deo in string.gmatch(put, "[^%.]+") do
				rod = rod and rod:FindFirstChild(deo)
			end
			c:SetAttribute(ATR, nil)
			c.Parent = rod or workspace
			n += 1
		end
	end
	print(("[Podloge] vraćeno: %d"):format(n))
	return n
end

_G.TP = T
return T
