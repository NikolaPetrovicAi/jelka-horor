--[[
	Baza 4×4 – osnova trga (nit "Dizajniraj topli i sigurni trg", Nikola odobrio 20.12.2026)
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.
	Pravi workspace.Mapa.Baza4x4 (delovi mape, ne skripte), pa ga Rojo ne dira.

	Raspored (sever = -Z, centar mape 0,0):
	  - trg: |x|,|z| <= 66 (kaldrma), lomača u centru
	  - polja 60×60 sa centrima na ±36 / ±108; 10 placeva (KonfigPlaca.PLACEVI) + 2 slobodna ugla (108,-108), (-108,108)
	  - ulice široke 12: |x| < 6, 66..78 (isto za z)
	  - ograda baze na ±138, 4 izlaza (0,±138), (±138,0) sa lampionom LAST LIGHT
	Upotreba:
	  _G.B4.izvestaj()     -- šta je staro u krugu r420 (ništa ne menja)
	  _G.B4.skloniStaro()  -- stari blokaut baze (krug) -> ServerStorage.Sklonjeno_Baza_Krug
	  _G.B4.napravi()      -- (ponovo) napravi Mapa.Baza4x4
	  _G.B4.zatvoriKapije() -- samo zatvori 10 starih otvora placeva u postojećoj ogradi (folder Ograda.ZatvoreneKapije)
]]

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local B = {}

local POLA = 138
local TRG = 66
local SLOBODNI = { { 108, -108 }, { -108, 108 } }
local PLACEVI = {
	{ 36, -108, "N" }, { 108, -36, "E" }, { 108, 36, "E" }, { 108, 108, "S" }, { 36, 108, "S" },
	{ -36, 108, "S" }, { -108, 36, "W" }, { -108, -36, "W" }, { -108, -108, "N" }, { -36, -108, "N" },
}

local KALDRMA = Color3.fromRGB(104, 98, 92)
local KALDRMA_TRG = Color3.fromRGB(122, 108, 94)
local DRVO = Color3.fromRGB(105, 74, 48)
local TOPLO = Color3.fromRGB(255, 170, 90)

-- visina tla (zrak naniže, ignoriše Baza4x4 i likove)
local function tlo(x: number, z: number): number
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local iskljuci = {}
	local stara = Workspace:FindFirstChild("Mapa") and Workspace.Mapa:FindFirstChild("Baza4x4")
	if stara then table.insert(iskljuci, stara) end
	for _, ime in { "TillDawn_Placevi", "Testovi" } do
		local x = Workspace:FindFirstChild(ime)
		if x then table.insert(iskljuci, x) end
	end
	p.FilterDescendantsInstances = iskljuci
	local r = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), p)
	return r and r.Position.Y or 0
end

local function deo(rod: Instance, ime: string, vel: Vector3, cf: CFrame, boja: Color3, mat: Enum.Material, kol: boolean?): Part
	local d = Instance.new("Part")
	d.Name = ime
	d.Anchored = true
	d.Size = vel
	d.CFrame = cf
	d.Color = boja
	d.Material = mat
	d.CanCollide = kol ~= false
	d.TopSurface = Enum.SurfaceType.Smooth
	d.BottomSurface = Enum.SurfaceType.Smooth
	d.CastShadow = false
	d.Parent = rod
	return d
end

-- ploča poda (kaldrma): deli se na komade 12×12 da prati neravan teren
local function pod(rod: Instance, ime: string, x0: number, z0: number, x1: number, z1: number, boja: Color3)
	x0, x1 = math.min(x0, x1), math.max(x0, x1)
	z0, z1 = math.min(z0, z1), math.max(z0, z1)
	local f = Instance.new("Folder"); f.Name = ime; f.Parent = rod
	local K = 12
	local x = x0
	while x < x1 - 0.01 do
		local w = math.min(K, x1 - x)
		local z = z0
		while z < z1 - 0.01 do
			local h = math.min(K, z1 - z)
			local cx, cz = x + w / 2, z + h / 2
			local y = math.max(tlo(cx - w / 2 + 0.5, cz), tlo(cx + w / 2 - 0.5, cz), tlo(cx, cz - h / 2 + 0.5), tlo(cx, cz + h / 2 - 0.5), tlo(cx, cz))
			deo(f, "Kaldrma", Vector3.new(w, 0.4, h), CFrame.new(cx, y + 0.02, cz), boja, Enum.Material.Cobblestone)
			z += h
		end
		x += w
	end
end

local function svetlo(rod: BasePart, domet: number, jacina: number)
	local l = Instance.new("PointLight")
	l.Color = TOPLO
	l.Range = domet
	l.Brightness = jacina
	l.Shadows = false
	l.Parent = rod
end

local function lampion(rod: Instance, ime: string, x: number, z: number, visina: number, domet: number)
	local y = tlo(x, z)
	local m = Instance.new("Model"); m.Name = ime; m.Parent = rod
	deo(m, "Stub", Vector3.new(0.8, visina, 0.8), CFrame.new(x, y + visina / 2, z), DRVO, Enum.Material.Wood)
	local s = deo(m, "Staklo", Vector3.new(1.4, 1.8, 1.4), CFrame.new(x, y + visina + 0.9, z), TOPLO, Enum.Material.Neon, false)
	svetlo(s, domet, 1.6)
	m.PrimaryPart = m:FindFirstChild("Stub") :: BasePart
	return m
end

-- ograda duž jedne ivice (od a do b po osi), sa otvorima {centar, širina}
local function ogradaIvica(rod: Instance, osaX: boolean, fiks: number, a: number, b: number, otvori: { { number } })
	table.sort(otvori, function(p, q) return p[1] < q[1] end)
	local delovi = {}
	local t = a
	for _, o in otvori do
		local s0, s1 = o[1] - o[2] / 2, o[1] + o[2] / 2
		if s0 > t then table.insert(delovi, { t, s0 }) end
		t = math.max(t, s1)
	end
	if t < b then table.insert(delovi, { t, b }) end
	for _, d in delovi do
		local p = d[1]
		while p < d[2] - 0.01 do
			local q = math.min(p + 8, d[2])
			local c = (p + q) / 2
			local x, z = if osaX then c else fiks, if osaX then fiks else c
			local y = tlo(x, z)
			local duz = q - p
			local vel = if osaX then Vector3.new(duz, 0.35, 0.3) else Vector3.new(0.3, 0.35, duz)
			for _, h in { 1.4, 2.8 } do
				deo(rod, "Letva", vel, CFrame.new(x, y + h, z), DRVO, Enum.Material.Wood)
			end
			local sx, sz = if osaX then p else fiks, if osaX then fiks else p
			deo(rod, "Stub", Vector3.new(0.6, 3.6, 0.6), CFrame.new(sx, tlo(sx, sz) + 1.6, sz), DRVO, Enum.Material.Wood)
			p = q
		end
		local ex, ez = if osaX then d[2] else fiks, if osaX then fiks else d[2]
		deo(rod, "Stub", Vector3.new(0.6, 3.6, 0.6), CFrame.new(ex, tlo(ex, ez) + 1.6, ez), DRVO, Enum.Material.Wood)
	end
end

-- 10 starih otvora širine 14 na spoljnoj ivici placeva; sme više puta (folder se pravi iznova)
function B.zatvoriKapije()
	local og = Workspace.Mapa.Baza4x4.Ograda
	local staro = og:FindFirstChild("ZatvoreneKapije")
	if staro then staro:Destroy() end
	local f = Instance.new("Folder"); f.Name = "ZatvoreneKapije"; f.Parent = og
	for _, p in PLACEVI do
		local x, z, s = p[1], p[2], p[3]
		local osaX = s == "N" or s == "S"
		local c = if osaX then x else z
		ogradaIvica(f, osaX, if s == "N" or s == "W" then -POLA else POLA, c - 7, c + 7, {})
	end
	print(("[Baza4x4] zatvoreno 10 otvora, %d delova"):format(#f:GetChildren()))
	return #f:GetChildren()
end

local function blok(rod: Instance, ime: string, x: number, z: number, sx: number, sy: number, sz: number, boja: Color3)
	local y = tlo(x, z)
	local m = Instance.new("Model"); m.Name = ime; m.Parent = rod
	local t = deo(m, "Privremeno", Vector3.new(sx, sy, sz), CFrame.new(x, y + sy / 2, z), boja, Enum.Material.Wood)
	m.PrimaryPart = t
	m:SetAttribute("Privremeno", true)
	return m
end

function B.napravi()
	local mapa = Workspace:FindFirstChild("Mapa") or Instance.new("Folder")
	mapa.Name = "Mapa"; mapa.Parent = Workspace
	local stara = mapa:FindFirstChild("Baza4x4")
	if stara then stara:Destroy() end
	local baza = Instance.new("Folder"); baza.Name = "Baza4x4"; baza.Parent = mapa

	-- pod: trg + ulice (kaldrma)
	local podF = Instance.new("Folder"); podF.Name = "Pod"; podF.Parent = baza
	pod(podF, "Trg", -TRG, -TRG, TRG, TRG, KALDRMA_TRG)
	-- spoljne ulice (66..78) kao prsten, unutrašnje (|x|<6) između polja
	pod(podF, "Ulica_N", -78, -78, 78, -66, KALDRMA)
	pod(podF, "Ulica_S", -78, 66, 78, 78, KALDRMA)
	pod(podF, "Ulica_W", -78, -66, -66, 66, KALDRMA)
	pod(podF, "Ulica_E", 66, -66, 78, 66, KALDRMA)
	for _, s in { -1, 1 } do
		-- ulice ka 4 izlaza (|x|<6 / |z|<6) NEMAJU kaldrmu: tu je staza bioma iz terena (Nikola 21.12.)
		pod(podF, "Ulica_XN" .. s, s * 66, -POLA, s * 78, -78, KALDRMA)  -- između placeva (uglovi)
		pod(podF, "Ulica_XS" .. s, s * 66, 78, s * 78, POLA, KALDRMA)
		pod(podF, "Ulica_ZW" .. s, -POLA, s * 66, -78, s * 78, KALDRMA)
		pod(podF, "Ulica_ZE" .. s, 78, s * 66, POLA, s * 78, KALDRMA)
	end

	-- ograda baze: otvor 12 na 4 izlaza (ulazi placeva su od 22.12. sa strane trga)
	local og = Instance.new("Folder"); og.Name = "Ograda"; og.Parent = baza
	local otv = { N = {}, S = {}, E = {}, W = {} }
	for _, s in { "N", "S", "E", "W" } do table.insert(otv[s], { 0, 12 }) end
	ogradaIvica(og, true, -POLA, -POLA, POLA, otv.N)
	ogradaIvica(og, true, POLA, -POLA, POLA, otv.S)
	ogradaIvica(og, false, POLA, -POLA, POLA, otv.E)
	ogradaIvica(og, false, -POLA, -POLA, POLA, otv.W)

	-- svetla: LAST LIGHT na 4 izlaza, lampioni u uglovima trga i duž ograde
	local sv = Instance.new("Folder"); sv.Name = "Svetla"; sv.Parent = baza
	for _, e in { { 8, -POLA + 2 }, { POLA - 2, 8 }, { -8, POLA - 2 }, { -POLA + 2, -8 } } do
		local m = lampion(sv, "LastLight", e[1], e[2], 9, 26)
		m:SetAttribute("Natpis", "LAST LIGHT")
	end
	for _, c in { { -60, -60 }, { 60, -60 }, { 60, 60 }, { -60, 60 } } do
		lampion(sv, "Lampion_Trg", c[1], c[2], 8, 30)
	end

	-- lomača (privremena, model radi posebna nit)
	local y0 = tlo(0, 0)
	local lom = Instance.new("Model"); lom.Name = "Lomaca"; lom.Parent = baza
	lom:SetAttribute("Privremeno", true)
	local krug = deo(lom, "KameniKrug", Vector3.new(1.2, 14, 14), CFrame.new(0, y0 + 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 88, 86), Enum.Material.Slate)
	krug.Shape = Enum.PartType.Cylinder
	local vatra = deo(lom, "Vatra", Vector3.new(6, 6, 6), CFrame.new(0, y0 + 3.5, 0), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, false)
	vatra.Shape = Enum.PartType.Ball
	vatra.Transparency = 0.35
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = 50; l.Brightness = 3; l.Shadows = false; l.Parent = vatra
	local f = Instance.new("Fire"); f.Size = 12; f.Heat = 14; f.Parent = vatra
	lom.PrimaryPart = krug
	local klupa = deo(lom, "KlupaKrug", Vector3.new(1.4, 34, 34), CFrame.new(0, y0 + 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)), DRVO, Enum.Material.Wood)
	klupa.Shape = Enum.PartType.Cylinder
	klupa.Transparency = 0.6
	klupa.CanCollide = false

	-- zgrade (privremeni blokovi; prave modele rade posebne niti)
	local zg = Instance.new("Folder"); zg.Name = "Zgrade"; zg.Parent = baza
	blok(zg, "Lodge", 38, -38, 22, 12, 16, Color3.fromRGB(150, 100, 60))
	blok(zg, "CocoaHut", -38, -38, 18, 9, 14, Color3.fromRGB(170, 80, 70))
	blok(zg, "DawnBell", -40, 40, 12, 20, 12, Color3.fromRGB(160, 150, 120))
	-- Peddler: kod placa ga stavlja na (30,0,30) dok ne postoji TD_Peddler; ovde se ne pravi

	-- slobodni uglovi (oznaka na tlu)
	for i, c in SLOBODNI do
		local x, z = c[1], c[2]
		local p = deo(baza, "SlobodnoPolje_" .. i, Vector3.new(60, 0.2, 60), CFrame.new(x, tlo(x, z) + 0.05, z), Color3.fromRGB(200, 205, 210), Enum.Material.Snow, false)
		p.Transparency = 0.7
	end

	-- spawn na trgu (rezervni; plac ima svoj)
	local sp = Instance.new("SpawnLocation")
	sp.Name = "Spawn_Trg"; sp.Anchored = true; sp.Size = Vector3.new(8, 0.4, 8)
	sp.CFrame = CFrame.new(0, tlo(0, 22) + 0.25, 22); sp.Transparency = 1; sp.CanCollide = false
	sp.Neutral = true; sp.Duration = 0; sp.Parent = baza
	local d = sp:FindFirstChildOfClass("Decal"); if d then d:Destroy() end

	local n = 0
	for _, x in baza:GetDescendants() do if x:IsA("BasePart") then n += 1 end end
	print(("[Baza4x4] gotovo: %d delova"):format(n))
	return n
end

-- stari krug: šta je u bazi (r<=420) a nije teren ni Baza4x4
function B.izvestaj()
	local mapa = Workspace:FindFirstChild("Mapa")
	local out = {}
	local function gledaj(rod: Instance, dubina: number)
		for _, c in rod:GetChildren() do
			if c.Name == "Baza4x4" then continue end
			local pos: Vector3? = nil
			if c:IsA("Model") then pos = c:GetPivot().Position elseif c:IsA("BasePart") then pos = c.Position end
			if pos and Vector2.new(pos.X, pos.Z).Magnitude <= 420 and (pos.Y < 200) then
				local vel = if c:IsA("Model") then c:GetExtentsSize() else (c :: BasePart).Size
				if vel.X < 300 and vel.Z < 300 then
					table.insert(out, ("%s  (%.0f, %.0f)  vel %.0f×%.0f"):format(c:GetFullName(), pos.X, pos.Z, vel.X, vel.Z))
				end
			elseif dubina < 3 and (c:IsA("Folder") or (c:IsA("Model") and not pos)) then
				gledaj(c, dubina + 1)
			end
		end
	end
	if mapa then gledaj(mapa, 0) end
	gledaj(Workspace, 3)
	print(("[Baza4x4] u krugu r420: %d stvari"):format(#out))
	for i = 1, math.min(#out, 200) do print(out[i]) end
	return out
end

-- skloni stari krug baze u ServerStorage.Sklonjeno_Baza_Krug (ništa se ne briše; atribut SklonjenoIz = stara putanja)
--   krug placeva, Trg_R100, Lampioni_Privremeni, stari spawn-ovi (u Mapa.Blokaut i workspace.Baza),
--   stara ograda/kapije/lampioni (workspace.Baza.Ograda_I_Svetla), table bioma (Mapa.Blokaut.Natpisi), workspace.Testovi
function B.skloniStaro()
	local kuda = ServerStorage:FindFirstChild("Sklonjeno_Baza_Krug") or Instance.new("Folder")
	kuda.Name = "Sklonjeno_Baza_Krug"; kuda.Parent = ServerStorage
	local n = 0
	local function skloni(c: Instance)
		c:SetAttribute("SklonjenoIz", c:GetFullName())
		c.Parent = kuda; n += 1
	end
	local mapa = Workspace:FindFirstChild("Mapa")
	for _, koren in { mapa and mapa:FindFirstChild("Blokaut"), Workspace:FindFirstChild("Baza") } do
		if not koren then continue end
		for _, c in koren:GetDescendants() do
			if c.Parent == nil or c:IsDescendantOf(kuda) then continue end
			local ime = c.Name
			if ime == "Trg_R100" or ime == "Lampioni_Privremeni" or ime == "Ograda_I_Svetla" or ime:match("^Plac_%d+$")
				or c:IsA("SpawnLocation") or ime == "Spawn" then
				skloni(c)
			end
		end
	end
	local natpisi = mapa and mapa:FindFirstChild("Blokaut") and mapa.Blokaut:FindFirstChild("Natpisi")
	if natpisi then skloni(natpisi) end
	local testovi = Workspace:FindFirstChild("Testovi")
	if testovi then skloni(testovi) end
	for _, c in Workspace:GetChildren() do
		if c:IsA("SpawnLocation") then skloni(c) end
	end
	print(("[Baza4x4] sklonjeno: %d"):format(n))
	return n
end

_G.B4 = B
return B
