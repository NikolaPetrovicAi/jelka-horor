--!strict
--[[
	CUVAR SVET  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Kako čuvar vidi šumu: pravi 3D svet, ali crn (crna magla i nebo, bez boja, slabo bočno svetlo da se
	vidi reljef tla) + bledi obrisi po PRAVOM obliku modela (Highlight) na najbližem drveću, kamenju i zgradama.
	Magla je crna (KonfigCuvara.POGLED.MAGLA_GUSTINA). Podlogu dodatno crta CuvarTlo.

	Svet.ukljuci() / Svet.iskljuci() / Svet.osvezi(centar)  (osvezi zovi ~4 puta u sekundi)
	Dok je uključen, Svetlo.client.luau miruje preko Lighting atributa Ciklus_Pauza.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local L = require(TD:WaitForChild("Cuvar"):WaitForChild("CuvarLogika"))
local SF = require(TD:WaitForChild("Ciklus"):WaitForChild("SvetloFaze"))
local Indeks = (require :: any)(RS:WaitForChild("DetaljiOkoIgraca"):WaitForChild("IndeksPrirode"))

local S = {}

local telefon = UIS.TouchEnabled and not UIS.KeyboardEnabled
local NAJVISE = if telefon then K.OBRIS_NAJVISE_TELEFON else K.OBRIS_NAJVISE
local RADIJUS = if telefon then K.OBRIS_RADIJUS_TELEFON else K.OBRIS_RADIJUS

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

------------------------------------------------------------------ svetlo
local ukljuceno = false
local pauzaBila: any = nil
local sacuvano: { { inst: Instance, svojstvo: string, vrednost: any } } = {}
local filter: ColorCorrectionEffect? = nil

local function postavi(inst: Instance, svojstvo: string, vrednost: any)
	table.insert(sacuvano, { inst = inst, svojstvo = svojstvo, vrednost = (inst :: any)[svojstvo] })
	;(inst :: any)[svojstvo] = vrednost
end

local function upaliSvetlo()
	local V = K.POGLED
	pauzaBila = Lighting:GetAttribute("Ciklus_Pauza")
	Lighting:SetAttribute("Ciklus_Pauza", true)
	postavi(Lighting, "ClockTime", V.SAT)
	postavi(Lighting, "Brightness", V.SVETLO)
	postavi(Lighting, "Ambient", boja(V.AMBIJENT))
	postavi(Lighting, "OutdoorAmbient", boja(V.AMBIJENT))
	postavi(Lighting, "ColorShift_Top", boja(V.SVETLO_BOJA))
	postavi(Lighting, "ColorShift_Bottom", Color3.new())
	postavi(Lighting, "EnvironmentDiffuseScale", 0)
	postavi(Lighting, "EnvironmentSpecularScale", 0)
	postavi(Lighting, "ExposureCompensation", V.EKSPOZICIJA + (if telefon then SF.MOBILNI_EKSPOZICIJA else 0))
	postavi(Lighting, "GlobalShadows", false) -- pod krošnjama se tlo vidi isto kao na čistini
	local noc = SF.PRESETI.Noc
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		postavi(atm, "Density", V.MAGLA_GUSTINA)
		postavi(atm, "Offset", noc.MaglaOffset)
		postavi(atm, "Haze", noc.MaglaHaze)
		postavi(atm, "Glare", 0)
		postavi(atm, "Color", Color3.new())
		postavi(atm, "Decay", Color3.new())
	end
	local nebo = Lighting:FindFirstChildOfClass("Sky")
	if nebo then
		postavi(nebo, "CelestialBodiesShown", false)
	end
	local f = Instance.new("ColorCorrectionEffect")
	f.Name = "TD_CuvarFilter"
	f.Saturation = -1
	f.Contrast = V.KONTRAST
	f.Brightness = V.OSVETLJENOST
	f.TintColor = boja(V.NIJANSA)
	f.Parent = Lighting
	filter = f
end

local function ugasiSvetlo()
	if filter then
		filter:Destroy()
		filter = nil
	end
	for i = #sacuvano, 1, -1 do
		local z = sacuvano[i]
		pcall(function()
			(z.inst :: any)[z.svojstvo] = z.vrednost
		end)
	end
	table.clear(sacuvano)
	Lighting:SetAttribute("Ciklus_Pauza", pauzaBila) -- Svetlo.client odmah vraća svetlo runde
	pauzaBila = nil
end

------------------------------------------------------------------ obrisi
-- Highlight prati pravi oblik mreže. Bazen se ne gasi nego uništava kad čuvar prestane da bude čuvar
-- (i ugašen Highlight zauzima jedno od 255 mesta).
type Kandidat = { model: Instance, d: number }
local bazen: { Highlight } = {}
local zauzeti: { [Instance]: Highlight } = {}
local spoljni = OverlapParams.new()
spoljni.FilterType = Enum.RaycastFilterType.Include

-- Zgrade i priče: sve u Mapa.Objekti.<biom> osim foldera prirode (nju zna IndeksPrirode).
local function osveziSpoljne()
	local lista: { Instance } = {}
	local mapa = workspace:FindFirstChild("Mapa")
	local objekti = mapa and mapa:FindFirstChild("Objekti")
	if objekti then
		for _, biom in objekti:GetChildren() do
			if biom:IsA("Folder") then
				for _, c in biom:GetChildren() do
					if string.sub(c.Name, 1, 7) ~= "Priroda" then
						table.insert(lista, c)
					end
				end
			else
				table.insert(lista, biom)
			end
		end
	end
	spoljni.FilterDescendantsInstances = lista
end

-- Ceo predmet kome deo pripada: najviši Model ispod foldera (ili sam deo).
local function predmet(d: Instance): Instance
	local naj: Instance = d
	local r = d.Parent
	while r and r ~= workspace and not r:IsA("Folder") do
		if r:IsA("Model") then
			naj = r
		end
		r = r.Parent
	end
	return naj
end

local kandidati: { Kandidat } = {}
local vidjeni: { [Instance]: boolean } = {}

local function dodaj(m: Instance, d: number)
	if not vidjeni[m] then
		vidjeni[m] = true
		table.insert(kandidati, { model = m, d = d })
	end
end

local function osveziObrise(centar: Vector3)
	local kam = workspace.CurrentCamera
	local oko, pogled = kam.CFrame.Position, kam.CFrame.LookVector
	table.clear(kandidati)
	table.clear(vidjeni)
	local vp = kam.ViewportSize
	local polaUgla = math.atan(math.tan(math.rad(kam.FieldOfView) / 2) * vp.X / math.max(vp.Y, 1))
		+ math.rad(K.OBRIS_VIDNO_VISAK)

	for _, o in Indeks.uKrugu(centar.X, centar.Z, RADIJUS) do
		local m = o.model
		if m and m.Parent then
			local d = math.sqrt((o.x - centar.X) ^ 2 + (o.z - centar.Z) ^ 2)
			local drvo = o.opis.jela or o.opis.breza
			if
				(drvo or o.R >= 3 or d <= K.OBRIS_SITNO)
				and (
					d <= K.OBRIS_BLIZU_UVEK
					or L.uVidnomPolju(o.x - oko.X, o.z - oko.Z, pogled.X, pogled.Z, polaUgla, o.R)
				)
			then
				dodaj(m, math.max(0, d - o.R))
			end
		end
	end
	-- detaljne kopije najbližih jela (GranjeSavija sakrije iglice originala i stavi kopiju)
	local savija = workspace:FindFirstChild("GranjeSavija_Lokalno")
	if savija then
		for _, m in savija:GetChildren() do
			if m:IsA("Model") then
				local p = m:GetPivot().Position
				if p.Y < 5000 then -- u bazenu stoje na 10000
					dodaj(m, Vector3.new(p.X - centar.X, 0, p.Z - centar.Z).Magnitude)
				end
			end
		end
	end
	osveziSpoljne()
	if #spoljni.FilterDescendantsInstances > 0 then
		for _, deo in workspace:GetPartBoundsInRadius(centar, RADIJUS, spoljni) do
			if deo.Transparency < 1 then
				local h = deo.Size / 2
				local l = deo.CFrame:PointToObjectSpace(centar)
				local najblize = Vector3.new(
					math.clamp(l.X, -h.X, h.X),
					math.clamp(l.Y, -h.Y, h.Y),
					math.clamp(l.Z, -h.Z, h.Z)
				)
				dodaj(predmet(deo), (l - najblize).Magnitude)
			end
		end
	end

	local granica = L.izaberiObrise(kandidati, NAJVISE, RADIJUS)
	table.clear(vidjeni)
	for _, k in kandidati do
		vidjeni[k.model] = true
	end
	for m, h in table.clone(zauzeti) do
		if not vidjeni[m] then
			zauzeti[m] = nil
			h.Adornee = nil
			h.Enabled = false
			table.insert(bazen, h)
		end
	end
	for _, k in kandidati do
		local h = zauzeti[k.model]
		if not h then
			local novi = table.remove(bazen)
			if not novi then
				novi = Instance.new("Highlight")
				novi.Name = "TD_CuvarObris"
				novi.DepthMode = Enum.HighlightDepthMode.Occluded
				novi.FillTransparency = 1
				novi.OutlineColor = boja(K.OBRIS_BOJA)
				novi.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
			end
			h = novi :: Highlight
			h.Adornee = k.model
			h.Enabled = true
			zauzeti[k.model] = h
		end
		(h :: Highlight).OutlineTransparency = L.providnostObrisa(k.d, granica, K)
	end
end

local function skiniObrise()
	for _, h in zauzeti do
		h:Destroy()
	end
	table.clear(zauzeti)
	for _, h in bazen do
		h:Destroy()
	end
	table.clear(bazen)
	table.clear(kandidati)
	table.clear(vidjeni)
end

------------------------------------------------------------------ API
function S.ukljuci()
	if ukljuceno then
		return
	end
	ukljuceno = true
	task.spawn(Indeks.pokreni)
	upaliSvetlo()
end

function S.iskljuci()
	if not ukljuceno then
		return
	end
	ukljuceno = false
	skiniObrise()
	ugasiSvetlo()
end

function S.osvezi(centar: Vector3)
	if ukljuceno then
		osveziObrise(centar)
	end
end

return S
