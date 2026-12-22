--!strict
--[[
	PROBA JAKNI  (Script "ProbaJakni" u ServerScriptService.TillDawn.ProbaJakni) — SAMO U STUDIJU.

	Oblači jakne (layered clothing) na lik igrača i na lutke različitih tela, da se vidi kako stoje.
	Upravljanje: panel (ProbaJakni.client) ili atributi igrača na serveru:
	  Proba_Jakna = id jakne ili ""      Proba_Telo = id tela      Proba_Lutke = true/false
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local folder = RS:WaitForChild("TillDawn"):WaitForChild("ProbaJakni")
local K = require(folder:WaitForChild("KonfigProbeJakni"))

local dogadjaj = Instance.new("RemoteEvent")
dogadjaj.Name = "Izbor"
dogadjaj.Parent = folder

local DELOVI = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local OZNAKA = "ProbaJakna"

local tela: { [string]: K.Telo } = {}
for _, t in K.TELA do
	tela[t.id] = t
end
local jakne: { [string]: K.Jakna } = {}
for _, j in K.JAKNE do
	jakne[j.id] = j
end

local function sablon(id: string): Accessory?
	local td = ServerStorage:FindFirstChild("TillDawn")
	local s = td and td:FindFirstChild("Skinovi")
	local f = s and s:FindFirstChild("Jakne")
	local a = f and f:FindFirstChild(id)
	return if a and a:IsA("Accessory") then a else nil
end

-- Skine staru probnu jaknu i obuče novu ("" = bez jakne).
local function obuci(lik: Model, id: string)
	for _, d in lik:GetChildren() do
		if d:GetAttribute(OZNAKA) then
			d:Destroy()
		end
	end
	local hum = lik:FindFirstChildOfClass("Humanoid")
	if id == "" or not hum then
		return
	end
	local s = sablon(id)
	if not s then
		warn("[ProbaJakni] nema ServerStorage.TillDawn.Skinovi.Jakne." .. id)
		return
	end
	local a = s:Clone()
	a:SetAttribute(OZNAKA, true)
	local w = a:FindFirstChildWhichIsA("WrapLayer", true)
	if w then
		w.Order = 20 -- preko odeće koju igrač već nosi
	end
	hum:AddAccessory(a)
end

local originalni: { [number]: HumanoidDescription } = {}
local function opis(igrac: Player, t: K.Telo): HumanoidDescription?
	local d = originalni[igrac.UserId]
	if not d then
		local ok, r = pcall(Players.GetHumanoidDescriptionFromUserId, Players, igrac.UserId)
		if not ok then
			warn("[ProbaJakni] avatar nije učitan: " .. tostring(r))
			return nil
		end
		d = r
		originalni[igrac.UserId] = r
	end
	local n = d:Clone()
	if t.delovi then
		for _, ime in DELOVI do
			(n :: any)[ime] = t.delovi[ime] or 0
		end
	end
	if t.razmera then
		for ime, x in t.razmera do
			(n :: any)[ime] = x
		end
	end
	return n
end

local function str(igrac: Player, ime: string): string
	local v = igrac:GetAttribute(ime)
	return if type(v) == "string" then v else ""
end

local lutke: { [Player]: Folder } = {}
local verzija: { [Player]: number } = {}

local function skloniLutke(igrac: Player)
	verzija[igrac] = (verzija[igrac] or 0) + 1
	if lutke[igrac] then
		lutke[igrac]:Destroy()
		lutke[igrac] = nil
	end
end

local function natpis(lik: Model, tekst: string)
	local g = lik:FindFirstChild("Head")
	if not g then
		return
	end
	local b = Instance.new("BillboardGui")
	b.Name = "Natpis"
	b.Size = UDim2.fromOffset(160, 28)
	b.StudsOffset = Vector3.new(0, 2.2, 0)
	b.AlwaysOnTop = true
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = 18
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.Text = tekst
	l.Parent = b
	b.Parent = g
end

-- Lutke svih tela u redu ispred igrača, okrenute ka njemu, sve u istoj jakni.
local function postaviLutke(igrac: Player)
	skloniLutke(igrac)
	local moja = verzija[igrac]
	local lik = igrac.Character
	local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not lik or not koren then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "ProbaJakni_Lutke"
	f.Parent = workspace
	lutke[igrac] = f
	local napred = koren.CFrame.LookVector * Vector3.new(1, 0, 1)
	local baza = CFrame.lookAlong(koren.Position, napred.Unit)
	local n = #K.TELA
	local par = RaycastParams.new()
	par.FilterDescendantsInstances = { f, lik }
	par.FilterType = Enum.RaycastFilterType.Exclude
	for i, t in K.TELA do
		local d = opis(igrac, t)
		if not d then
			return
		end
		local tip = if t.r6 then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15
		local ok, m = pcall(Players.CreateHumanoidModelFromDescription, Players, d, tip)
		if verzija[igrac] ~= moja then
			if ok then
				m:Destroy()
			end
			return
		end
		if ok then
			m.Name = "Lutka_" .. t.id
			local mesto = (baza * CFrame.new((i - (n + 1) / 2) * 5.5, 0, -13)).Position
			local pogodak = workspace:Raycast(mesto + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), par)
			local tlo = if pogodak then pogodak.Position.Y else koren.Position.Y - 3
			local r = m:FindFirstChild("HumanoidRootPart") :: BasePart
			r.Anchored = true
			m.Parent = f
			local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local visina = if t.r6 then 3 else hum.HipHeight + r.Size.Y / 2
			local cilj = Vector3.new(mesto.X, tlo + visina, mesto.Z)
			m:PivotTo(CFrame.lookAt(cilj, Vector3.new(koren.Position.X, cilj.Y, koren.Position.Z)))
			natpis(m, t.ime)
			obuci(m, str(igrac, "Proba_Jakna"))
		else
			warn("[ProbaJakni] telo " .. t.id .. ": " .. tostring(m))
		end
	end
end

local function primeniTelo(igrac: Player)
	local t = tela[str(igrac, "Proba_Telo")]
	local lik = igrac.Character
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	if not t or t.r6 or not lik or not hum then
		return -- R6 se vidi samo na lutki (lik igrača ne menja vrstu tela u hodu)
	end
	local d = opis(igrac, t)
	if not d then
		return
	end
	local ok, g = pcall(hum.ApplyDescription, hum, d)
	if not ok then
		warn("[ProbaJakni] ApplyDescription: " .. tostring(g))
	end
	obuci(lik, str(igrac, "Proba_Jakna"))
end

local function pripremi(igrac: Player)
	igrac:GetAttributeChangedSignal("Proba_Jakna"):Connect(function()
		local id = str(igrac, "Proba_Jakna")
		if igrac.Character then
			obuci(igrac.Character, id)
		end
		local f = lutke[igrac]
		if f then
			for _, m in f:GetChildren() do
				obuci(m :: Model, id)
			end
		end
	end)
	igrac:GetAttributeChangedSignal("Proba_Telo"):Connect(function()
		primeniTelo(igrac)
	end)
	igrac:GetAttributeChangedSignal("Proba_Lutke"):Connect(function()
		if igrac:GetAttribute("Proba_Lutke") then
			postaviLutke(igrac)
		else
			skloniLutke(igrac)
		end
	end)
	igrac.CharacterAppearanceLoaded:Connect(function(lik)
		local t = str(igrac, "Proba_Telo")
		if t ~= "" and t ~= "Avatar" then
			primeniTelo(igrac)
		else
			obuci(lik, str(igrac, "Proba_Jakna"))
		end
	end)
end

Players.PlayerAdded:Connect(pripremi)
for _, p in Players:GetPlayers() do
	pripremi(p)
end
Players.PlayerRemoving:Connect(function(p)
	skloniLutke(p)
	lutke[p] = nil
	verzija[p] = nil
	originalni[p.UserId] = nil
end)

local zadnje: { [Player]: number } = {}
dogadjaj.OnServerEvent:Connect(function(igrac: Player, vrsta: any, vrednost: any)
	local sada = os.clock()
	if zadnje[igrac] and sada - zadnje[igrac] < 0.15 then
		return
	end
	zadnje[igrac] = sada
	if vrsta == "Jakna" and type(vrednost) == "string" and (vrednost == "" or jakne[vrednost]) then
		igrac:SetAttribute("Proba_Jakna", vrednost)
	elseif vrsta == "Telo" and type(vrednost) == "string" and tela[vrednost] and not tela[vrednost].r6 then
		igrac:SetAttribute("Proba_Telo", vrednost)
	elseif vrsta == "Lutke" and type(vrednost) == "boolean" then
		igrac:SetAttribute("Proba_Lutke", vrednost)
	end
end)
