--!strict
--[[
	ProbaSenke  (LocalScript u StarterPlayer.StarterPlayerScripts) — SAMO U STUDIJU

	Panel za traženje okrugle senke ispod jele (8.12.). F6 otvara/zatvara panel.
	Svako dugme uključuje/isključuje jednu stvar, samo kod tebe i samo dok traje Play.
	Ništa se ne čuva. U pravoj igri (van Studija) skripta ne radi ništa.

	Dugmad (tekst u igri je na engleskom):
	  Daylight            – dan, bez magle (da se senka lepo vidi)
	  All shadows         – Lighting.GlobalShadows (ako mrlja ostane i bez senki, nije senka)
	  Branch swap         – GranjeSavija uopšte menja jele (atribut Ukljuceno, lokalno)
	  Copy shadow         – senka kopije jele koja se savija
	  Copy AnimController – AnimationController u kopijama (skida se/vraća)
	  Player lights       – svetla na liku i kameri (fenjer i sl.)
	  Tree lineup         – kod spawna poreda po jedno drvo svake vrste sa natpisom i prebaci igrača
	                        ispred reda (10.12.); kopije su u Mapa.Objekti, pa ih GranjeSavija menja
	                        isto kao drveće na mapi
	  <Folder>_Lokalno    – svaki lokalni folder (detalji oko igrača, otisci, sneg...) vidljiv/sakriven
]]

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local igrac = Players.LocalPlayer

type Prekidac = {
	ime: string,
	ukljuceno: boolean,
	postavi: (boolean) -> (),
	dugme: TextButton?,
}

local prekidaci: { Prekidac } = {}

----------------------------------------------------------------------------------------------------
-- Dan
----------------------------------------------------------------------------------------------------
local danUkljucen = false
local staroSvetlo: { [string]: any } = {}
local staraAtm: { [Atmosphere]: number } = {}

local function primeniDan()
	Lighting.ClockTime = 13
	Lighting.FogStart = 100000
	Lighting.FogEnd = 100000
	Lighting.Brightness = 2
	for _, a in Lighting:GetChildren() do
		if a:IsA("Atmosphere") then
			if staraAtm[a] == nil then
				staraAtm[a] = a.Density
			end
			a.Density = 0
		end
	end
end

local function postaviDan(da: boolean)
	danUkljucen = da
	if da then
		staroSvetlo = {
			ClockTime = Lighting.ClockTime,
			FogStart = Lighting.FogStart,
			FogEnd = Lighting.FogEnd,
			Brightness = Lighting.Brightness,
		}
		primeniDan()
	else
		for k, v in staroSvetlo do
			(Lighting :: any)[k] = v
		end
		for a, d in staraAtm do
			if a.Parent then
				a.Density = d
			end
		end
		staraAtm = {}
	end
end

----------------------------------------------------------------------------------------------------
-- GranjeSavija
----------------------------------------------------------------------------------------------------
local Sablon = ReplicatedStorage:WaitForChild("DetaljiOkoIgraca"):FindFirstChild("Savijanje")

local function kopije(): Instance?
	return workspace:FindFirstChild("GranjeSavija_Lokalno")
end

local senkaKopije = true
local acKopije = true
local skinutiAC: { [AnimationController]: Instance } = {}

local function postaviAC(da: boolean)
	acKopije = da
	if da then
		for ac, roditelj in skinutiAC do
			if roditelj.Parent then
				ac.Parent = roditelj
			end
		end
		skinutiAC = {}
	end
end

----------------------------------------------------------------------------------------------------
-- Svetla na liku i kameri
----------------------------------------------------------------------------------------------------
local svetlaUkljucena = true
local staraSvetla: { [Light]: boolean } = {}

local function svetlaLika(): { Light }
	local l: { Light } = {}
	local mesta: { Instance? } = { igrac.Character, workspace.CurrentCamera }
	for _, m in mesta do
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("Light") then
					table.insert(l, d)
				end
			end
		end
	end
	return l
end

local function postaviSvetla(da: boolean)
	svetlaUkljucena = da
	if da then
		for s, bilo in staraSvetla do
			if s.Parent then
				s.Enabled = bilo
			end
		end
		staraSvetla = {}
	end
end

----------------------------------------------------------------------------------------------------
-- Lokalni folderi (sakrivanje preko LocalTransparencyModifier, skida i senku)
----------------------------------------------------------------------------------------------------
local sakriveniFolderi: { [string]: boolean } = {}

local function sakrijFolder(ime: string, sakrij: boolean)
	local f = workspace:FindFirstChild(ime)
	if not f then
		return
	end
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = sakrij and 1 or 0
		end
	end
end


----------------------------------------------------------------------------------------------------
-- Red drveća kod spawna (10.12.): po jedno drvo svake vrste, sa natpisom, da se senke porede
----------------------------------------------------------------------------------------------------
local RED_VRSTE: { { vrsta: string, natpis: string } } = {
	{ vrsta = "Mlada", natpis = "1  Young fir (Mlada)" },
	{ vrsta = "Obicna", natpis = "2  Common fir (Obicna)" },
	{ vrsta = "Velika", natpis = "3  Large fir (Velika)" },
	{ vrsta = "Div1", natpis = "4  Giant fir A (Div1)" },
	{ vrsta = "Div2", natpis = "5  Giant fir B (Div2)" },
	{ vrsta = "Suva", natpis = "6  Dead fir (Suva)" },
	{ vrsta = "Breza1", natpis = "7  Birch A (Breza1)" },
	{ vrsta = "Breza2", natpis = "8  Birch B (Breza2)" },
}
local redFolder: Folder? = nil

local function tlo(x: number, z: number, bez: { Instance }): number?
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Exclude
	par.FilterDescendantsInstances = bez
	local r = workspace:Raycast(Vector3.new(x, 2000, z), Vector3.new(0, -4000, 0), par)
	return r and r.Position.Y or nil
end

local function postaviRed(da: boolean)
	if redFolder then
		redFolder:Destroy()
		redFolder = nil
	end
	if not da then
		return
	end
	local mapa = workspace:FindFirstChild("Mapa")
	local objekti = mapa and mapa:FindFirstChild("Objekti")
	if not objekti then
		warn("[ProbaSenke] nema workspace.Mapa.Objekti")
		return
	end
	-- prvi model svake vrste koji je učitan
	local nadjeni: { [string]: Model } = {}
	for _, d in objekti:GetDescendants() do
		if d:IsA("Model") then
			local v = d:GetAttribute("Vrsta")
			if typeof(v) == "string" and nadjeni[v] == nil then
				-- preskoči drvo koje je GranjeSavija upravo zamenila (sakrivene iglice bez senke)
				local zamenjeno = false
				for _, p in d:GetDescendants() do
					if p:IsA("BasePart") and p.LocalTransparencyModifier > 0 then
						zamenjeno = true
						break
					end
				end
				if not zamenjeno then
					nadjeni[v] = d
				end
			end
		end
	end
	local f = Instance.new("Folder")
	f.Name = "ProbaRedDrveca"
	redFolder = f
	local lik = igrac.Character
	local bez: { Instance } = { f }
	if lik then
		table.insert(bez, lik)
	end
	local sl = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local start = sl and (sl :: BasePart).Position or Vector3.zero
	local z0 = start.Z + 70
	local x = start.X - 120
	local nema: { string } = {}
	for _, r in RED_VRSTE do
		local m = nadjeni[r.vrsta]
		if not m then
			table.insert(nema, r.vrsta)
			continue
		end
		local piv = m:GetPivot()
		local vel = m:GetExtentsSize()
		local sirina = math.max(vel.X, vel.Z)
		-- visina pivota iznad tla na starom mestu
		local staroTlo = tlo(piv.Position.X, piv.Position.Z, { m }) or (piv.Position.Y - vel.Y / 2)
		local iznad = piv.Position.Y - staroTlo
		local k = m:Clone()
		x += sirina / 2
		local novoTlo = tlo(x, z0, bez) or start.Y
		k:PivotTo(CFrame.new(x, novoTlo + iznad, z0) * piv.Rotation)
		x += sirina / 2 + 12
		local deo = k.PrimaryPart or k:FindFirstChildWhichIsA("BasePart", true)
		if deo then
			local b = Instance.new("BillboardGui")
			b.Size = UDim2.fromOffset(260, 40)
			b.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
			b.AlwaysOnTop = true
			b.LightInfluence = 0
			b.MaxDistance = 400
			b.Adornee = deo
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundColor3 = Color3.new(0, 0, 0)
			t.BackgroundTransparency = 0.35
			t.TextColor3 = Color3.fromRGB(255, 230, 80)
			t.Font = Enum.Font.GothamBold
			t.TextScaled = true
			t.Text = r.natpis
			t.Parent = b
			-- natpis kod dna drveta (Adornee je deo, pomak od njegovog centra do tla + 6)
			b.StudsOffsetWorldSpace = Vector3.new(0, novoTlo + 6 - deo.Position.Y, 0)
			b.Parent = k
		end
		k.Parent = f
	end
	f.Parent = objekti -- u Mapa.Objekti: IndeksPrirode ih vidi, pa ih GranjeSavija menja kao prave
	if #nema > 0 then
		warn("[ProbaSenke] nisu učitane vrste: " .. table.concat(nema, ", "))
	end
	-- igrač ispred reda, gleda ka drveću
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		local sredina = Vector3.new((start.X - 120 + x) / 2, 0, z0)
		local y = (tlo(sredina.X, z0 - 45, bez) or start.Y) + 4
		local stoj = Vector3.new(sredina.X, y, z0 - 45)
		hrp.CFrame = CFrame.lookAt(stoj, Vector3.new(sredina.X, y, z0))
	end
end

----------------------------------------------------------------------------------------------------
-- Panel
----------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ProbaSenke"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Enabled = true
gui.Parent = igrac:WaitForChild("PlayerGui")

local okvir = Instance.new("Frame")
okvir.Position = UDim2.fromOffset(12, 80)
okvir.Size = UDim2.fromOffset(250, 0)
okvir.AutomaticSize = Enum.AutomaticSize.Y
okvir.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
okvir.BackgroundTransparency = 0.15
okvir.Visible = false -- F6 otvara
okvir.Parent = gui

local raspored = Instance.new("UIListLayout")
raspored.Padding = UDim.new(0, 4)
raspored.SortOrder = Enum.SortOrder.LayoutOrder
raspored.Parent = okvir

local razmak = Instance.new("UIPadding")
razmak.PaddingTop = UDim.new(0, 6)
razmak.PaddingBottom = UDim.new(0, 6)
razmak.PaddingLeft = UDim.new(0, 6)
razmak.PaddingRight = UDim.new(0, 6)
razmak.Parent = okvir

local naslov = Instance.new("TextLabel")
naslov.Size = UDim2.new(1, 0, 0, 22)
naslov.BackgroundTransparency = 1
naslov.Text = "Shadow test (F6)"
naslov.TextColor3 = Color3.new(1, 1, 1)
naslov.Font = Enum.Font.GothamBold
naslov.TextSize = 14
naslov.LayoutOrder = 0
naslov.Parent = okvir

local redosled = 0

local function osvezi(p: Prekidac)
	local d = p.dugme
	if d then
		d.Text = p.ime .. ": " .. (p.ukljuceno and "ON" or "OFF")
		d.BackgroundColor3 = p.ukljuceno and Color3.fromRGB(40, 110, 60) or Color3.fromRGB(130, 40, 40)
	end
end

local function dodaj(ime: string, pocetno: boolean, postavi: (boolean) -> ())
	redosled += 1
	local p: Prekidac = { ime = ime, ukljuceno = pocetno, postavi = postavi, dugme = nil }
	local d = Instance.new("TextButton")
	d.Size = UDim2.new(1, 0, 0, 28)
	d.TextColor3 = Color3.new(1, 1, 1)
	d.Font = Enum.Font.Gotham
	d.TextSize = 13
	d.AutoButtonColor = true
	d.LayoutOrder = redosled
	d.Parent = okvir
	p.dugme = d
	d.Activated:Connect(function()
		p.ukljuceno = not p.ukljuceno
		p.postavi(p.ukljuceno)
		osvezi(p)
	end)
	osvezi(p)
	table.insert(prekidaci, p)
end

dodaj("Daylight", false, postaviDan)
dodaj("All shadows", Lighting.GlobalShadows, function(da)
	Lighting.GlobalShadows = da
end)
dodaj("Branch swap", true, function(da)
	if Sablon then
		Sablon:SetAttribute("Ukljuceno", da)
	end
end)
dodaj("Copy shadow", true, function(da)
	senkaKopije = da
	if da then
		-- vrati senku aktivnim kopijama (one u bazenu stoje na y = 10000)
		local k = kopije()
		if k then
			for _, d in k:GetDescendants() do
				if d:IsA("MeshPart") and d.Transparency < 1 and d.Position.Y < 9000 then
					d.CastShadow = true
				end
			end
		end
	end
end)
dodaj("Copy AnimController", true, postaviAC)
dodaj("Player lights", true, postaviSvetla)
dodaj("Tree lineup", false, postaviRed)

-- dugme za svaki lokalni folder koji skripte prave u workspace (dodaju se i kasnije)
local folderDugmad: { [string]: boolean } = {}
local function proveriFoldere()
	for _, f in workspace:GetChildren() do
		local ime = f.Name
		if string.sub(ime, -8) == "_Lokalno" and not folderDugmad[ime] then
			folderDugmad[ime] = true
			dodaj(ime, true, function(da)
				sakriveniFolderi[ime] = not da
				sakrijFolder(ime, not da)
			end)
		end
	end
end
proveriFoldere()
workspace.ChildAdded:Connect(function()
	task.defer(proveriFoldere)
end)

UIS.InputBegan:Connect(function(ulaz, obradjeno)
	if not obradjeno and ulaz.KeyCode == Enum.KeyCode.F6 then
		okvir.Visible = not okvir.Visible
	end
end)

----------------------------------------------------------------------------------------------------
-- Svaki frejm: drži izabrano stanje (druge skripte stalno prave nove delove i menjaju svojstva)
----------------------------------------------------------------------------------------------------
RunService.Heartbeat:Connect(function()
	if danUkljucen then
		primeniDan()
	end
	local k = kopije()
	if k then
		if not senkaKopije or not acKopije then
			for _, d in k:GetDescendants() do
				if not senkaKopije and d:IsA("MeshPart") then
					d.CastShadow = false
				elseif not acKopije and d:IsA("AnimationController") and d.Parent then
					skinutiAC[d] = d.Parent :: Instance
					d.Parent = nil
				end
			end
		end
	end
	if not svetlaUkljucena then
		for _, s in svetlaLika() do
			if staraSvetla[s] == nil then
				staraSvetla[s] = s.Enabled
			end
			s.Enabled = false
		end
	end
	for ime, sakriven in sakriveniFolderi do
		if sakriven then
			sakrijFolder(ime, true)
		end
	end
end)
