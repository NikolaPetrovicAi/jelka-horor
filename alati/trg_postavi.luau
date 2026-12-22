--[[
	Trg: Dawn Bell umesto privremene kocke, LAST LIGHT, sitni kit, sneg na kaldrmi i mala ograda trga
	(nit "Sredi trg: sneg, toranj i ograda", Nikola 22.12.2026). Jednokratni alat za Command Bar / execute_luau
	u EDIT modu. NIJE skripta igre.

	Priprema: 12 FBX-ova (izvoz/trg_kit i izvoz/trg_sneg_ograda) uploadovati kao Model, ubaciti u
	ServerStorage.Uvoz_Trg i nazvati tačno kao u spisak.json (ime FBX-a bez nastavka).
	  _G.TRG.podaci(kitJson, snegJson, slike)  -- sadržaj oba spisak.json + { ["Sneg_ColorMap"] = "rbxassetid://...", ... }
	  _G.TRG.izvestaj()      -- šta fali od modela/slika i šta će se skloniti (ništa ne menja)
	  _G.TRG.pripremi()      -- svojstva delova i SurfaceAppearance na šablonima u Uvoz_Trg
	  _G.TRG.postavi()       -- (ponovo) postavi sve u workspace.Mapa.Baza4x4, staro ide u ServerStorage.Sklonjeno_Baza_Krug
	  _G.TRG.vrati()         -- ukloni postavljeno i vrati sklonjeno
	Položaj svakog dela je iz spiska ("poz"), pa okret celog FBX-a pri uvozu (poznatih 180°) alat sam prepozna i ispravi.
]]

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local T = {}
local kit, sneg, slike
local opis = {} -- ime modela -> zapis iz spiska
local NOVO = { "OgradaTrga", "SnegTrga", "KitTrga" }

function T.podaci(kitJson: string, snegJson: string, s: { [string]: string })
	kit, sneg, slike = HttpService:JSONDecode(kitJson), HttpService:JSONDecode(snegJson), s
	table.clear(opis)
	for _, d in { kit, sneg } do
		for _, m in d.modeli do
			opis[m.model] = m
		end
	end
end

local function baza(): Instance
	return workspace.Mapa.Baza4x4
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

local function vrste(t: string, metal: boolean?): { string }
	local v = { "ColorMap", "NormalMap", "RoughnessMap" }
	if metal then
		table.insert(v, "MetalnessMap")
	end
	return v
end

-- privremene stvari koje odlaze: kocka DawnBell, 4 stara LastLight stuba, Peddler ako je negde ostao na mapi
local function zaSklanjanje(): { Instance }
	local r = {}
	local zg, sv = baza():FindFirstChild("Zgrade"), baza():FindFirstChild("Svetla")
	for _, c in if zg then zg:GetChildren() else {} do
		if c.Name == "DawnBell" and c:GetAttribute("Privremeno") then
			table.insert(r, c)
		end
	end
	for _, c in if sv then sv:GetChildren() else {} do
		if c.Name == "LastLight" then
			table.insert(r, c)
		end
	end
	for _, c in workspace:GetDescendants() do
		if c.Name == "TD_Peddler" then
			table.insert(r, c)
		end
	end
	return r
end

function T.izvestaj()
	local uvoz = ServerStorage:FindFirstChild("Uvoz_Trg")
	local fali = {}
	for ime, m in opis do
		local s = uvoz and uvoz:FindFirstChild(ime)
		if not s then
			table.insert(fali, "model " .. ime)
			continue
		end
		local d = delovi(s)
		for _, o in m.delovi do
			if not d[o.deo] then
				table.insert(fali, "deo " .. o.deo)
			end
		end
	end
	local vidjeno = {}
	for _, m in opis do
		for _, o in m.delovi do
			for _, v in if o.tekstura then vrste(o.tekstura, o.Metalness) else {} do
				local k = o.tekstura .. "_" .. v
				if not slike[k] and not vidjeno[k] then
					vidjeno[k] = true
					table.insert(fali, "slika " .. k)
				end
			end
		end
	end
	print(("[Trg] fali %d: %s"):format(#fali, table.concat(fali, ", ")))
	for _, c in zaSklanjanje() do
		print("[Trg] sklanja se:", c:GetFullName())
	end
	return fali
end

function T.pripremi()
	local n = 0
	for ime, m in opis do
		local d = delovi(ServerStorage.Uvoz_Trg[ime])
		for _, o in m.delovi do
			local p = d[o.deo]
			assert(p, "nema dela " .. o.deo)
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = o.CastShadow ~= false
			p.Color = Color3.new(1, 1, 1)
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa:Destroy()
			end
			if o.tekstura then
				p.Material = Enum.Material.SmoothPlastic
				local a = Instance.new("SurfaceAppearance")
				for _, v in vrste(o.tekstura, o.Metalness) do
					(a :: any)[v] = assert(slike[o.tekstura .. "_" .. v], "nema slike " .. o.tekstura .. "_" .. v)
				end
				a.AlphaMode = if o.AlphaMode == "Transparency" then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
				if o.Color_lin then
					local function s(c: number): number -- linearno -> sRGB
						return if c <= 0.0031308 then c * 12.92 else 1.055 * c ^ (1 / 2.4) - 0.055
					end
					a.Color = Color3.new(s(o.Color_lin[1]), s(o.Color_lin[2]), s(o.Color_lin[3]))
				end
				a.Parent = p
			else
				p.Material = (Enum.Material :: any)[o.Material]
				p.Color = Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3])
				p.Transparency = o.Transparency
			end
			n += 1
		end
	end
	print(("[Trg] pripremljeno delova: %d"):format(n))
	return n
end

-- za koliko je model okrenut pri uvozu: probaj 4 ugla i uzmi onaj gde se delovi poklapaju sa spiskom
local ispravke: { [string]: CFrame } = {}
local function ispravka(ime: string): CFrame
	if ispravke[ime] then
		return ispravke[ime]
	end
	local d, m = delovi(ServerStorage.Uvoz_Trg[ime]), opis[ime]
	local ps, es = Vector3.zero, Vector3.zero
	local n = #m.delovi
	for _, o in m.delovi do
		ps += d[o.deo].Position / n
		es += Vector3.new(o.poz[1], o.poz[2], o.poz[3]) / n
	end
	local najbolji, greska = CFrame.identity, math.huge
	for _, ugao in { math.pi, 0, math.pi / 2, -math.pi / 2 } do
		local r = CFrame.Angles(0, ugao, 0)
		local g = 0
		for _, o in m.delovi do
			local e = Vector3.new(o.poz[1], o.poz[2], o.poz[3]) - es
			g = math.max(g, (r * (d[o.deo].Position - ps) - e).Magnitude)
		end
		if g < greska - 0.01 then
			najbolji, greska = r, g
		end
	end
	if greska > 0.2 then
		warn(("[Trg] %s: delovi odstupaju %.2f studova od spiska (razmera ili raspored uvoza?)"):format(ime, greska))
	end
	local c = CFrame.new(es) * najbolji * CFrame.new(-ps)
	ispravke[ime] = c
	return c
end

local function kopija(ime: string, cf: CFrame, rod: Instance): Model
	local izvor = ServerStorage.Uvoz_Trg[ime]
	local isp = ispravka(ime)
	local m = Instance.new("Model")
	m.Name = ime
	for _, d in izvor:GetDescendants() do
		if d:IsA("MeshPart") then
			local k = d:Clone()
			for _, c in k:GetChildren() do -- uvoz ume da ugnezdi delove jedan u drugi
				if c:IsA("BasePart") then
					c:Destroy()
				end
			end
			k.CFrame = cf * isp * d.CFrame
			k.Parent = m
		end
	end
	m.WorldPivot = cf
	m.Parent = rod
	return m
end

local function kolizija(m: Model, cf: CFrame, vel: Vector3, poz: Vector3, valjak: boolean?)
	local p = Instance.new("Part")
	p.Name = "Kolizija"
	p.Anchored = true
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	p.Material = Enum.Material.WoodPlanks -- zvuk koraka po drvetu
	if valjak then
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(vel.Y, vel.X, vel.X)
		p.CFrame = cf * CFrame.new(poz) * CFrame.Angles(0, 0, math.pi / 2)
	else
		p.Size = vel
		p.CFrame = cf * CFrame.new(poz)
	end
	p.Parent = m
	return p
end

local function svetlo(m: Model, deo: string, domet: number, jacina: number)
	local d = m:FindFirstChild(deo)
	if not d then
		warn("[Trg] nema dela za svetlo:", deo)
		return
	end
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 170, 90)
	l.Range = domet
	l.Brightness = jacina
	l.Shadows = false
	l.Parent = d
end

-- kolizija i svetlo po modelu (lokalno: +Z = prednja strana, y = 0 je tlo)
local V = Vector3.new
local DODACI: { [string]: (Model, CFrame) -> () } = {
	Trg_Zvonik_Zora_01 = function(m, cf)
		kolizija(m, cf, V(10, 0.9, 10), V(0, 0.45, 0)).Material = Enum.Material.Cobblestone
		kolizija(m, cf, V(3.4, 0.6, 1), V(0, 0.3, 5.45)).Material = Enum.Material.Cobblestone
		kolizija(m, cf, V(3.4, 0.3, 0.9), V(0, 0.15, 6.3)).Material = Enum.Material.Cobblestone
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				kolizija(m, cf, V(0.9, 14, 0.9), V(x * 3.25, 7.6, z * 3.25))
			end
			kolizija(m, cf, V(0.5, 5, 6), V(x * 3.45, 3.4, 0))
		end
		kolizija(m, cf, V(6, 5, 0.5), V(0, 3.4, -3.45))
		kolizija(m, cf, V(7, 0.5, 7), V(0, 10.4, 0))
		svetlo(m, "Trg_Zvonik_Zora_01_Fenjer_Sjaj", 14, 1.3)
	end,
	Trg_Lampion_LastLight_01 = function(m, cf)
		kolizija(m, cf, V(1.5, 0.6, 1.5), V(0, 0.3, 0))
		kolizija(m, cf, V(0.7, 7.6, 0.7), V(0, 3.8, 0))
		svetlo(m, "Trg_Lampion_LastLight_01_Fenjer_Sjaj", 20, 2)
	end,
	Trg_Klupa_01 = function(m, cf)
		kolizija(m, cf, V(4.2, 1.6, 1.2), V(0, 0.8, 0))
	end,
	Trg_Snesko_01 = function(m, cf)
		kolizija(m, cf, V(1.9, 4.2, 1.9), V(0, 2.1, 0), true).Material = Enum.Material.Snow
	end,
	Trg_Snesko_02_Nakrivljen = function(m, cf)
		kolizija(m, cf, V(1.9, 4, 1.9), V(0.2, 2, 0), true).Material = Enum.Material.Snow
	end,
}
for k = 1, 3 do
	DODACI["Trg_Ograda_0" .. k] = function(m, cf)
		kolizija(m, cf, V(22 / 3, 2.4, 0.45), V(11 / 3, 1.2, 0))
	end
end

local function sklonjeno(): Instance
	local k = ServerStorage:FindFirstChild("Sklonjeno_Baza_Krug") or Instance.new("Folder")
	k.Name = "Sklonjeno_Baza_Krug"
	k.Parent = ServerStorage
	return k
end

function T.postavi()
	assert(kit, "prvo _G.TRG.podaci(...)")
	table.clear(ispravke)
	-- visina kaldrme: gornja strana ploče trga
	local zrak = RaycastParams.new()
	zrak.FilterType = Enum.RaycastFilterType.Include
	zrak.FilterDescendantsInstances = { baza().Pod, workspace.Mapa.Teren }
	local function tlo(x: number, z: number): number
		local r = workspace:Raycast(V(x, 60, z), V(0, -120, 0), zrak)
		assert(r, ("nema tla na %d,%d"):format(x, z))
		return r.Position.Y
	end
	local y0 = tlo(30, 30)
	for _, t in { { 60, 60 }, { -60, 60 }, { 60, -60 }, { -60, -60 }, { 30, 3 }, { -20, -30 } } do
		local y = tlo(t[1], t[2])
		if math.abs(y - y0) > 0.03 then
			warn(("[Trg] kaldrma nije ravna: (%d,%d) %.3f umesto %.3f"):format(t[1], t[2], y, y0))
		end
	end

	for _, ime in NOVO do
		local s = baza():FindFirstChild(ime)
		if s then
			s:Destroy()
		end
	end
	for _, c in zaSklanjanje() do
		c:SetAttribute("SklonjenoTrg2212", c.Parent:GetFullName())
		c.Parent = sklonjeno()
	end
	local f = {}
	for _, ime in NOVO do
		local x = Instance.new("Folder")
		x.Name = ime
		x.Parent = baza()
		f[ime] = x
	end

	kopija("Trg_Sneg_01", CFrame.new(0, y0, 0), f.SnegTrga)
	for _, r in sneg.raspored_ograda do
		local cf = CFrame.new(r[2], tlo(r[2], r[3]), r[3]) * CFrame.Angles(0, math.rad(r[4]), 0)
		local m = kopija(r[1], cf, f.OgradaTrga)
		if DODACI[r[1]] then
			DODACI[r[1]](m, cf)
		end
	end
	for _, r in kit.raspored do
		local cf = CFrame.new(r[2], tlo(r[2], r[3]), r[3]) * CFrame.Angles(0, math.atan2(r[4], r[5]), 0)
		local m = kopija(r[1], cf, f.KitTrga)
		if DODACI[r[1]] then
			DODACI[r[1]](m, cf)
		end
	end
	local n = 0
	for _, ime in NOVO do
		for _, d in f[ime]:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
	end
	print(("[Trg] postavljeno: %d delova, kaldrma y = %.3f"):format(n, y0))
	return n
end

function T.vrati()
	for _, ime in NOVO do
		local s = baza():FindFirstChild(ime)
		if s then
			s:Destroy()
		end
	end
	local n = 0
	for _, c in sklonjeno():GetChildren() do
		local put = c:GetAttribute("SklonjenoTrg2212")
		if put then
			local rod: Instance? = game
			for deo in string.gmatch(put, "[^%.]+") do
				rod = rod and rod:FindFirstChild(deo)
			end
			c:SetAttribute("SklonjenoTrg2212", nil)
			c.Parent = rod or workspace
			n += 1
		end
	end
	print(("[Trg] vraćeno: %d"):format(n))
	return n
end

_G.TRG = T
return T
