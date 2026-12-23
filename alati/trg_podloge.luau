--[[
	Okolina zgrada na trgu: podloge, staze, trava, led i stvari sve 4 niti (Nikola odobrio predlog 23.12.2026).
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.

	Priprema: FBX-ove iz izvoz/trg_podloge, okolina_cocoa_lomaca, okolina_lodge_izlazi i trg_okolina_bell_pond
	uploadovati kao Model, ubaciti u ServerStorage.Uvoz_Podloge i nazvati kao FBX bez nastavka.
	  _G.TP.podaci(spisakJson, okolinaJson, slike)
	      spisak.json i okolina_sve.json iz izvoz/trg_podloge + { ["Okolina_Staza_ColorMap"] = "rbxassetid://...", ... }
	      Slike koje su već u mestu (sneg, led, drvo, kamen, metal...) alat sam nađe na zgradama trga.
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
local spisak: any, okolina: any, slike: { [string]: string } = nil, nil, {}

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

local function zgrada(ime: string): Instance?
	local d = if ime == "Lodge" then "Gradjevina_Lodge_01__Sneg_1" elseif ime == "CocoaHut" then "Gradjevina_CocoaHut_01__Metal" else "Trg_Zvonik_Zora_01__Sneg"
	for _, x in baza():GetDescendants() do
		if x.Name == d and not x:FindFirstAncestor(FOLDER) then
			return x.Parent
		end
	end
	return nil
end

-- slike koje su već u mestu: MaterialVariant za tlo; ostalo sa delova zgrada i kita trga (ime dela = <model>__<slika>)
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
	for _, d in baza():GetDescendants() do
		local t = d:IsA("MeshPart") and string.match(d.Name, "__([%a_]+)$")
		local a = t and d:FindFirstChildOfClass("SurfaceAppearance")
		if a then
			for _, v in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
				local id = (a :: any)[v]
				if id ~= "" then
					slike[t .. "_" .. v] = slike[t .. "_" .. v] or id
				end
			end
		end
	end
end

function T.podaci(json: string, okolinaJson: string, s: { [string]: string })
	spisak = HttpService:JSONDecode(json)
	okolina = HttpService:JSONDecode(okolinaJson)
	slike = table.clone(s)
	nadjiPostojece()
end

local function sviModeli(): { any }
	local r = table.clone(spisak.modeli)
	for _, m in okolina.modeli do
		table.insert(r, m)
	end
	return r
end

local function vrsteZa(o: any): { string }
	if o.tekstura == "Okolina_Trava" then
		return { "ColorMap" }
	end
	local v = table.clone(VRSTE)
	if o.Metalness then
		table.insert(v, "MetalnessMap")
	end
	return v
end

-- modeli koji već postoje u mestu (sneškovi, klupa, lopate, trska, zatrpana jela): uzima se kopija
local function izIgre(ime: string): Instance?
	for _, mesto in { baza(), ServerStorage, workspace.Mapa } do
		for _, d in mesto:GetDescendants() do
			if d.Name == ime and (d:IsA("Model") or d:IsA("MeshPart")) and not d:FindFirstAncestor(FOLDER) then
				return d
			end
		end
	end
	return nil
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
			if (p.X > 25 and p.X < 66 and p.Z > 25 and p.Z < 66) or c.Name == "Trg_Lampion_LastLight_01" then
				table.insert(r, c)
			end
		end
	end
	for ime, delici in okolina.skloni_delove do -- table sa 3D slovima, menjaju ih rukom pisane
		local z = zgrada(ime)
		for _, d in if z then z:GetChildren() else {} do
			if table.find(delici, d.Name) then
				table.insert(r, d)
			end
		end
	end
	return r
end

function T.izvestaj()
	local fali, vidjeno = {}, {}
	for _, m in sviModeli() do
		local s = uvoz(m.model)
		local d = if s then delovi(s) else {}
		if not s then
			table.insert(fali, "model " .. m.model)
		end
		for _, o in m.delovi do
			if s and not d[o.deo] then
				table.insert(fali, "deo " .. o.deo)
			end
			for _, v in if o.tekstura then vrsteZa(o) else {} do
				local k = o.tekstura .. "_" .. v
				if not slike[k] and not vidjeno[k] then
					vidjeno[k] = true
					table.insert(fali, "slika " .. k)
				end
			end
		end
	end
	for _, r in okolina.raspored do
		if r.iz_igre and not vidjeno[r.m] then
			vidjeno[r.m] = true
			local x = izIgre(r.m)
			print("[Podloge] iz igre:", r.m, x and x:GetFullName())
			if not x then
				table.insert(fali, "u mestu nema " .. r.m)
			end
		end
	end
	for ime in okolina.skloni_delove do
		if not zgrada(ime) then
			table.insert(fali, "zgrada " .. ime)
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
	if n == 1 then -- jedan deo ne govori ništa o okretu; uvoz svuda okreće isto, pa važi 180° (proveriti na snimku)
		najbolji = CFrame.Angles(0, math.pi, 0)
	end
	return CFrame.new(es) * najbolji * CFrame.new(-ps)
end

local function doteraj(p: MeshPart, o: any)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = o.CastShadow == true
	p.DoubleSided = o.DoubleSided == true
	p.Color = Color3.new(1, 1, 1)
	p.Material = Enum.Material.SmoothPlastic
	for _, c in p:GetChildren() do
		if c:IsA("SurfaceAppearance") or c:IsA("BasePart") then
			c:Destroy()
		end
	end
	if not o.tekstura then -- plamen, žar, fitilj
		p.Material = (Enum.Material :: any)[o.Material]
		p.Color = Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3])
		p.Transparency = o.Transparency
		return
	end
	local a = Instance.new("SurfaceAppearance")
	for _, v in vrsteZa(o) do
		(a :: any)[v] = assert(slike[o.tekstura .. "_" .. v], "nema slike " .. o.tekstura .. "_" .. v)
	end
	a.AlphaMode = if o.AlphaMode == "Transparency" then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
	if o.Color then
		a.Color = Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3])
	end
	if o.Color_lin then
		local function s(c: number): number -- linearno -> sRGB
			return if c <= 0.0031308 then c * 12.92 else 1.055 * c ^ (1 / 2.4) - 0.055
		end
		a.Color = Color3.new(s(o.Color_lin[1]), s(o.Color_lin[2]), s(o.Color_lin[3]))
	end
	a.Parent = p
end

local function napravi(m: any, cf: CFrame, rod: Instance): Model
	local d = delovi(uvoz(m.model) :: Instance)
	local isp = ispravka(m, d)
	local novi = Instance.new("Model")
	novi.Name = m.model
	for _, o in m.delovi do
		local p = d[o.deo]:Clone()
		doteraj(p, o)
		p.CFrame = cf * isp * d[o.deo].CFrame
		p.Parent = novi
	end
	for _, k in m.kolizija or {} do
		local p = Instance.new("Part")
		p.Name = "Kolizija"
		p.Anchored = true
		p.Transparency = 1
		p.CastShadow = false
		p.CanTouch = false
		p.Material = (Enum.Material :: any)[k.mat]
		if k.valjak then
			p.Shape = Enum.PartType.Cylinder
			p.Size = V(k.v[2], k.v[1], k.v[3])
			p.CFrame = cf * CFrame.new(k.p[1], k.p[2], k.p[3]) * CFrame.Angles(0, 0, math.pi / 2)
		else
			p.Size = V(k.v[1], k.v[2], k.v[3])
			p.CFrame = cf * CFrame.new(k.p[1], k.p[2], k.p[3])
		end
		p.Parent = novi
	end
	if m.svetlo then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(m.svetlo.Color[1], m.svetlo.Color[2], m.svetlo.Color[3])
		l.Range = m.svetlo.Range
		l.Brightness = m.svetlo.Brightness
		l.Shadows = false
		l.Parent = novi:FindFirstChild(m.svetlo.deo)
	end
	novi.WorldPivot = cf
	novi.Parent = rod
	return novi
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
	for _, m in spisak.modeli do
		napravi(m, CFrame.new(0, visina(m.model), 0), koren)
	end
	-- stvari ostale 3 niti
	local stvari = folder("Stvari", koren)
	local poImenu = {}
	for _, m in okolina.modeli do
		poImenu[m.model] = m
	end
	local yZgrade = { Lodge = { 38, -38, -0.26, 0.97 }, CocoaHut = { -38, -38, 0.707, 0.707 }, Zvonik = { -40, 40, 0.707, -0.707 } }
	for _, r in okolina.raspored do
		local cf: CFrame
		if r.sidro then
			local q = yZgrade[r.sidro]
			cf = CFrame.new(q[1], yTrg, q[2]) * CFrame.Angles(0, math.atan2(q[3], q[4]), 0)
		else
			cf = CFrame.new(r.x, (if r.izlaz then yIzlaz[r.izlaz] else yTrg) + r.y, r.z) * CFrame.Angles(0, math.atan2(r.f[1], r.f[2]), 0)
		end
		if r.iz_igre then
			local k = (izIgre(r.m) :: Instance):Clone() :: any
			k:PivotTo(cf)
			k:SetAttribute(ATR, nil)
			k.Parent = stvari
		else
			local m = napravi(poImenu[r.m], cf, stvari)
			if r.m == "Trg_Lampion_LastLight_02" then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromRGB(255, 170, 90)
				l.Range = 20
				l.Brightness = 2
				l.Shadows = false
				l.Parent = m:FindFirstChild("Trg_Lampion_LastLight_02_Fenjer_Sjaj")
			end
		end
	end
	-- dva bureta sa vatrom stoje na terasi
	for _, c in baza():GetDescendants() do
		if c:IsA("Model") and (c.Name == "Bure_Levo" or c.Name == "Bure_Desno") then
			local y = c:GetAttribute(ATR .. "_Y") or c:GetPivot().Position.Y
			c:SetAttribute(ATR .. "_Y", y)
			c:PivotTo(c:GetPivot() + V(0, y + okolina.burad.y - c:GetPivot().Position.Y, 0))
		end
	end
	local n = 0
	for _, d in koren:GetDescendants() do
		if d:IsA("MeshPart") then
			n += 1
		end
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
	for _, c in baza():GetDescendants() do
		local y = c:IsA("Model") and c:GetAttribute(ATR .. "_Y")
		if y then
			(c :: Model):PivotTo((c :: Model):GetPivot() + V(0, y - (c :: Model):GetPivot().Position.Y, 0))
			c:SetAttribute(ATR .. "_Y", nil)
		end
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
