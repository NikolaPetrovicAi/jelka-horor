--[[
	Plac "Zimski gaj": uvoz modela (nit "Napravi dizajn placa", Nikola odobrio 22.12.2026).
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.

	Priprema: 12 FBX-ova iz izvoz/plac_v2 ubaciti kao Model u ServerStorage.Uvoz_Plac, ime = ime FBX-a.
	  _G.PLACUVOZ.podaci(spisakJson, idsJson, { ["Plac_Natpisi_ColorMap"] = "rbxassetid://...", ... })
	      -- izvoz/plac_v2/spisak.json, izvoz/plac_v2/asset_ids.json, id-jevi novih slika (može {})
	      -- slike kojih nema u spisku (Brvno_B, Presek, Sindra, Zavesa) uzima sa Lodge-a na trgu
	  _G.PLACUVOZ.izvestaj()     -- šta fali (ništa ne menja)
	  _G.PLACUVOZ.postavi()      -- gotovi modeli u ServerStorage.TillDawn.Plac.Modeli (staro ide u Sklonjeno_Plac)
	  _G.PLACUVOZ.proba(cf, stepen)  -- složi ceo plac u workspace.Proba_Plac za snimak (obrisati pre čuvanja)
	  _G.PLACUVOZ.bezProbe()
	Okret pri uvozu (poznatih 180°) alat sam nađe po položaju delova. Izvor u Uvoz_Plac se ne menja.
]]

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local T = {}
local spisak
local slike: { [string]: string } = {}

local function v3(t): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function vrste(o): { string }
	local v = { "ColorMap", "NormalMap", "RoughnessMap" }
	if o.Metalness then
		table.insert(v, "MetalnessMap")
	end
	return v
end

function T.podaci(spisakJson: string, idsJson: string, nove: { [string]: string }?)
	spisak = HttpService:JSONDecode(spisakJson)
	table.clear(slike)
	-- slike koje su već na mapi: deo Lodge-a se zove "...__<Tekstura>" ili "...__<Tekstura>_<broj>"
	local mapa = workspace:FindFirstChild("Mapa")
	local lodge = mapa and mapa:FindFirstChild("Lodge", true)
	if lodge then
		for _, a in lodge:GetDescendants() do
			if a:IsA("SurfaceAppearance") and a.Parent then
				local t = string.match(a.Parent.Name, "__(.+)$")
				if t then
					t = string.gsub(t, "_%d+$", "")
					for _, v in { "ColorMap", "NormalMap", "RoughnessMap" } do
						local id = (a :: any)[v]
						if id ~= "" then
							slike[t .. "_" .. v] = id
						end
					end
				end
			end
		end
	else
		warn("[Plac] nema Lodge-a u workspace.Mapa")
	end
	for k, id in HttpService:JSONDecode(idsJson).slike do
		slike[k] = ("rbxassetid://%.0f"):format(id)
	end
	for k, id in nove or {} do
		slike[k] = id
	end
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

-- okret i pomak koji uvezene delove vraća na mesta iz spiska; vraća i najveće odstupanje
local function ispravka(m, d: { [string]: MeshPart }): (CFrame, number)
	local ps, es, n = Vector3.zero, Vector3.zero, #m.delovi
	for _, o in m.delovi do
		ps += d[o.deo].Position / n
		es += v3(o.centar_lokalno) / n
	end
	local najbolji, greska = CFrame.identity, math.huge
	for _, ugao in { math.pi, 0, math.pi / 2, -math.pi / 2 } do
		local r, g = CFrame.Angles(0, ugao, 0), 0
		for _, o in m.delovi do
			g = math.max(g, (r * (d[o.deo].Position - ps) - (v3(o.centar_lokalno) - es)).Magnitude)
		end
		if g < greska - 0.01 then
			najbolji, greska = r, g
		end
	end
	return CFrame.new(es) * najbolji * CFrame.new(-ps), greska
end

function T.izvestaj(): { string }
	assert(spisak, "prvo podaci(...)")
	local uvoz = ServerStorage:FindFirstChild("Uvoz_Plac")
	local fali, vidjeno = {}, {}
	for ime, m in spisak.modeli do
		local s = uvoz and uvoz:FindFirstChild(ime)
		local d = if s then delovi(s) else {}
		if not s then
			table.insert(fali, "model " .. ime)
		end
		local ceo = s ~= nil
		for _, o in m.delovi do
			if s and not d[o.deo] then
				table.insert(fali, "deo " .. o.deo)
				ceo = false
			end
			for _, v in if o.tekstura then vrste(o) else {} do
				local k = o.tekstura .. "_" .. v
				if not slike[k] and not vidjeno[k] then
					vidjeno[k] = true
					table.insert(fali, "slika " .. k)
				end
			end
		end
		if ceo then
			local _, g = ispravka(m, d)
			if g > 0.2 then
				table.insert(fali, ("%s: delovi odstupaju %.2f studova"):format(ime, g))
			end
			for _, o in m.delovi do -- razmera
				local a, b = d[o.deo].Size, v3(o.velicina)
				if math.abs(a.Y - b.Y) > 0.1 + b.Y * 0.02 then
					table.insert(fali, ("%s: visina %.2f umesto %.2f"):format(o.deo, a.Y, b.Y))
				end
			end
		end
	end
	print(("[Plac] problema %d: %s"):format(#fali, table.concat(fali, "; ")))
	return fali
end

local function izgled(p: MeshPart, o)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = o.CastShadow ~= false
	p.Transparency = 0
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	if o.tekstura then
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.new(1, 1, 1)
		local a = Instance.new("SurfaceAppearance")
		for _, v in vrste(o) do
			(a :: any)[v] = assert(slike[o.tekstura .. "_" .. v], "nema slike " .. o.tekstura .. "_" .. v)
		end
		a.AlphaMode = if o.AlphaMode == "Transparency" then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
		a.Parent = p
	else
		p.Material = (Enum.Material :: any)[o.Material]
		p.Color = Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3])
		if string.find(o.deo, "Ogledalo$") then
			p.Material = Enum.Material.SmoothPlastic
			p.Reflectance = 0.45
		end
	end
end

local function nevidljiv(m: Model, ime: string, vel: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = vel
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = m
	return p
end

function T.postavi(): number
	assert(#T.izvestaj() == 0, "prvo reši probleme iz izveštaja")
	local function folder(rod: Instance, ime: string): Instance
		local f = rod:FindFirstChild(ime)
		if not f then
			f = Instance.new("Folder")
			f.Name = ime
			f.Parent = rod
		end
		return f
	end
	local cilj = folder(folder(folder(ServerStorage, "TillDawn"), "Plac"), "Modeli")
	local n = 0
	for ime, m in spisak.modeli do
		local d = delovi(ServerStorage.Uvoz_Plac[ime])
		local isp = ispravka(m, d)
		local novi = Instance.new("Model")
		novi.Name = ime
		for _, o in m.delovi do
			local p = d[o.deo]:Clone()
			izgled(p, o)
			p.CFrame = isp * d[o.deo].CFrame
			p.Parent = novi
			n += 1
		end
		for _, t in m.table or {} do -- slika table je mreža; tekst ide na tanak nevidljiv deo ispred nje
			local slika = novi:FindFirstChild(ime .. "__" .. t.ime)
			if slika then
				slika.Name = ime .. "__" .. t.ime .. "_Slika"
			end
			nevidljiv(novi, t.ime, v3(t.velicina), CFrame.new(v3(t.centar)) * CFrame.Angles(0, 0, math.rad(t.nagib)))
		end
		for _, s in m.svetla do
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(s.Color[1], s.Color[2], s.Color[3])
			l.Range = s.Range
			l.Brightness = s.Brightness
			l.Shadows = false
			l.Parent = nevidljiv(novi, "Svetlo_" .. s.ime, Vector3.one * 0.2, CFrame.new(v3(s.lokalno)))
		end
		novi.WorldPivot = CFrame.identity
		local stari = cilj:FindFirstChild(ime)
		if stari then
			stari.Parent = folder(ServerStorage, "Sklonjeno_Plac")
		end
		novi.Parent = cilj
	end
	print(("[Plac] gotovo: %d delova"):format(n))
	return n
end

function T.bezProbe()
	local s = workspace:FindFirstChild("Proba_Plac")
	if s then
		s:Destroy()
	end
end

function T.proba(cf: CFrame, stepen: number)
	T.bezProbe()
	local f = Instance.new("Folder")
	f.Name = "Proba_Plac"
	f.Parent = workspace
	local function stavi(ime: string, x: number, z: number, okret: number?)
		local m = ServerStorage.TillDawn.Plac.Modeli[ime]:Clone()
		m:PivotTo(cf * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(okret or 0), 0))
		m.Parent = f
	end
	if stepen == 0 then
		stavi("Plac_Slobodan", 0, 0)
		return
	end
	for k = 1, stepen do
		stavi("Plac_Stepen_" .. k, 0, 0)
	end
	stavi("Plac_Bina", 0, 1)
	stavi("Plac_Panj_Drug", 17, -23, 180)
	stavi("Plac_Panj_Drug", 13, -23, 180)
	stavi(if stepen > 2 then "Plac_Koliba" else "Plac_Sto_Ogledalo", 0, 25)
	local mesta = { { 21, -12, 90 }, { -21, -12, -90 }, { 21, -2, 90 }, { -21, -2, -90 }, { 21, 8, 90 }, { -21, 8, -90 }, { 21, 18, 90 }, { -21, 18, -90 }, { 13.5, 24, 30 }, { -13.5, 24, -30 } } -- kao KonfigPlaca.SLOTOVI
	for i, p in mesta do
		if i <= ({ 3, 6, 9, 10 })[stepen] then
			stavi("Plac_Panj", p[1], p[2], p[3])
			if stepen > 1 then
				stavi("Plac_Panj_Kamen", p[1], p[2], p[3])
			end
		else
			stavi("Plac_Zakljucano", p[1], p[2], p[3])
		end
	end
end

_G.PLACUVOZ = T
return T
