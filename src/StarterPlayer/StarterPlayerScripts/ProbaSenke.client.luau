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
end)
dodaj("Copy AnimController", true, postaviAC)
dodaj("Player lights", true, postaviSvetla)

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
