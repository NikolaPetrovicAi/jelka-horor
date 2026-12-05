--[[
	KRETANJE IGRAČA  (LocalScript "KretanjeIgraca" u StarterPlayer.StarterPlayerScripts)

	- Hod 12, trčanje 20 studova/s (Podesavanja). Trčanje: Shift (drži), gamepad L3 (prekidač),
	  telefon dugme "Run" (prekidač).
	- Izdrzljivost 0..100: trčanje troši, skok troši malo, oporavak posle kratke pauze.
	  Na 0 = iscrpljen: nema trčanja dok se ne vrati na IscrpljenDo, hod malo sporiji.
	  Umaranje je ISTO na svim podlogama (Nikola 4.12.).
	- Dubok sneg menja samo brzinu: staze/baza 100%, sneg u šumi 90%, smetovi (Smet_*) 65%.
	- Traka izdržljivosti na dnu ekrana (sakrije se kad je puna).

	Atributi na Humanoidu (čitaju ih SatKoraka, kamera i Animate skripta):
	  Trci (bool), Umor (0..1), Izdrzljivost (0..100), Iscrpljen (bool),
	  Podloga ("Path" | "Snow" | "Drift" | "Other").
	Spolja se može upisati Humanoid atribut BrzinaMnozilac (npr. strah, teret) — množi brzinu.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")

local Kretanje = RS:WaitForChild("Kretanje")
local P = require(Kretanje:WaitForChild("Podesavanja"))
require(Kretanje:WaitForChild("SatKoraka")) -- pokreće sat koraka

local LP = Players.LocalPlayer

------------------------------------------------------------------ unos za trčanje
local shiftDrzi = false
local prekidac = false -- telefon / gamepad
UIS.InputBegan:Connect(function(inp, obradjeno)
	if inp.KeyCode == Enum.KeyCode.LeftShift or inp.KeyCode == Enum.KeyCode.RightShift then
		if not obradjeno then
			shiftDrzi = true
		end
	elseif inp.KeyCode == Enum.KeyCode.ButtonL3 then
		prekidac = not prekidac
	end
end)
UIS.InputEnded:Connect(function(inp)
	if inp.KeyCode == Enum.KeyCode.LeftShift or inp.KeyCode == Enum.KeyCode.RightShift then
		shiftDrzi = false
	end
end)

local function akcijaTrk(_, stanje)
	if stanje == Enum.UserInputState.Begin then
		prekidac = not prekidac
	end
	return Enum.ContextActionResult.Sink
end
CAS:BindAction("JelkaRun", akcijaTrk, true)
CAS:SetTitle("JelkaRun", "Run")
CAS:SetPosition("JelkaRun", UDim2.new(1, -170, 1, -150))

------------------------------------------------------------------ smetovi: brza mreža pravougaonika
local CELIJA = 64
local mreza = {} -- "cx,cz" -> { {cf, hx, hz, vrh} }
local poznati = setmetatable({}, { __mode = "k" })

local function kljuc(cx, cz)
	return cx .. "," .. cz
end

local function dodajSmet(inst)
	if poznati[inst] then
		return
	end
	local cf, size
	if inst:IsA("Model") then
		-- StreamingEnabled: model ume da stigne prazan, delovi dolaze posle (vidi DescendantAdded)
		if not inst:FindFirstChildWhichIsA("BasePart", true) then
			return
		end
		cf, size = inst:GetBoundingBox()
	elseif inst:IsA("BasePart") then
		if inst.Parent and inst.Parent:IsA("Model") and inst.Parent.Name:find("^Smet_") then
			dodajSmet(inst.Parent) -- deo modela: unosi se ceo model (ako već nije)
			return
		end
		cf, size = inst.CFrame, inst.Size
	else
		return
	end
	poznati[inst] = true
	local z = { cf = cf, hx = size.X / 2, hz = size.Z / 2, vrh = cf.Position.Y + size.Y / 2 }
	local r = math.max(z.hx, z.hz)
	local p = cf.Position
	for cx = math.floor((p.X - r) / CELIJA), math.floor((p.X + r) / CELIJA) do
		for cz = math.floor((p.Z - r) / CELIJA), math.floor((p.Z + r) / CELIJA) do
			local k = kljuc(cx, cz)
			mreza[k] = mreza[k] or {}
			table.insert(mreza[k], z)
		end
	end
end

local function uSmetu(poz)
	local lista = mreza[kljuc(math.floor(poz.X / CELIJA), math.floor(poz.Z / CELIJA))]
	if not lista then
		return false
	end
	for _, z in ipairs(lista) do
		if poz.Y < z.vrh + 1.5 then
			local l = z.cf:PointToObjectSpace(poz)
			local ex, ez = l.X / (z.hx * 0.9), l.Z / (z.hz * 0.9)
			if ex * ex + ez * ez < 1 then -- smetovi su obli: elipsa, ne pravougaonik
				return true
			end
		end
	end
	return false
end

task.spawn(function()
	local mapa = workspace:WaitForChild("Mapa", 30) or workspace
	task.wait(2)
	for _, d in ipairs(mapa:GetDescendants()) do
		if d.Name:sub(1, 5) == "Smet_" then
			dodajSmet(d)
		end
	end
	mapa.DescendantAdded:Connect(function(d)
		if d.Name:sub(1, 5) == "Smet_" then
			task.defer(dodajSmet, d) -- (StreamingEnabled: modeli stižu kasnije)
		elseif d:IsA("BasePart") and d.Parent and d.Parent:IsA("Model") and d.Parent.Name:sub(1, 5) == "Smet_" then
			task.defer(dodajSmet, d) -- deo (drugog imena) je stigao posle praznog modela
		end
	end)
end)

------------------------------------------------------------------ staze
-- Staze imaju CanQuery = false; tačno je VisinaSnega.staza(x, z) (broj = na stazi, nil = van).
-- Raycast na Staze ostaje samo kao rezerva ako modula nema.
local VS = nil
task.spawn(function()
	local koren = RS:WaitForChild("DetaljiOkoIgraca", 30)
	local m = koren and koren:WaitForChild("VisinaSnega", 20)
	if m then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" and type(mod.staza) == "function" then
			VS = mod
		end
	end
end)
local zrakStaza = RaycastParams.new()
zrakStaza.FilterType = Enum.RaycastFilterType.Include
zrakStaza.RespectCanCollide = false
task.spawn(function()
	local mapa = workspace:WaitForChild("Mapa", 30)
	local teren = mapa and mapa:WaitForChild("Teren", 30)
	local staze = teren and teren:WaitForChild("Staze", 10)
	zrakStaza.FilterDescendantsInstances = staze and { staze } or {}
end)

local function podlogaIspod(hum, root)
	local p = root.Position
	local dole = hum.HipHeight + root.Size.Y / 2
	if uSmetu(p - Vector3.new(0, dole, 0)) then
		return "Drift"
	end
	if p.X * p.X + p.Z * p.Z < P.RadijusBaze * P.RadijusBaze then
		return "Path"
	end
	if VS then
		local ok, h = pcall(VS.staza, p.X, p.Z)
		if ok and h then
			return "Path"
		end
	elseif #zrakStaza.FilterDescendantsInstances > 0
		and workspace:Raycast(p, Vector3.new(0, -(dole + 3), 0), zrakStaza) then
		return "Path"
	end
	local m = hum.FloorMaterial
	if m == Enum.Material.Air then
		return nil -- u vazduhu: zadrži prethodno
	end
	if m == Enum.Material.Snow then
		return "Snow"
	end
	return "Other"
end

local MNOZILAC = { Path = "SnegStaza", Snow = "SnegSuma", Drift = "SnegSmet", Other = "SnegOstalo" }

------------------------------------------------------------------ traka izdržljivosti (HUD)
local gui = Instance.new("ScreenGui")
gui.Name = "Kretanje_HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 5
local grupa = Instance.new("CanvasGroup")
grupa.Name = "Stamina"
grupa.AnchorPoint = Vector2.new(0.5, 1)
grupa.Position = UDim2.new(0.5, 0, 1, -24)
grupa.Size = UDim2.new(0.24, 0, 0, 26)
grupa.BackgroundTransparency = 1
grupa.GroupTransparency = 1
grupa.Parent = gui
local ogr = Instance.new("UISizeConstraint")
ogr.MinSize = Vector2.new(170, 26)
ogr.MaxSize = Vector2.new(360, 26)
ogr.Parent = grupa
local natpis = Instance.new("TextLabel")
natpis.BackgroundTransparency = 1
natpis.Size = UDim2.new(1, 0, 0, 14)
natpis.Font = Enum.Font.GothamMedium
natpis.TextSize = 12
natpis.TextColor3 = Color3.fromRGB(225, 230, 235)
natpis.TextStrokeTransparency = 0.6
natpis.TextXAlignment = Enum.TextXAlignment.Left
natpis.Text = "Stamina"
natpis.Parent = grupa
local okvir = Instance.new("Frame")
okvir.Position = UDim2.new(0, 0, 0, 16)
okvir.Size = UDim2.new(1, 0, 0, 8)
okvir.BackgroundColor3 = Color3.fromRGB(20, 24, 28)
okvir.BackgroundTransparency = 0.35
okvir.BorderSizePixel = 0
okvir.Parent = grupa
Instance.new("UICorner", okvir).CornerRadius = UDim.new(0, 4)
local puno = Instance.new("Frame")
puno.Size = UDim2.new(1, 0, 1, 0)
puno.BackgroundColor3 = Color3.fromRGB(205, 220, 230)
puno.BorderSizePixel = 0
puno.Parent = okvir
Instance.new("UICorner", puno).CornerRadius = UDim.new(0, 4)
-- oznaka praga za ponovno trčanje (oblik, ne samo boja)
local prag = Instance.new("Frame")
prag.AnchorPoint = Vector2.new(0.5, 0.5)
prag.Position = UDim2.new(P.IscrpljenDo / P.IzdrzljivostMax, 0, 0.5, 0)
prag.Size = UDim2.new(0, 2, 1, 6)
prag.BackgroundColor3 = Color3.fromRGB(225, 230, 235)
prag.BackgroundTransparency = 0.4
prag.BorderSizePixel = 0
prag.Visible = false
prag.Parent = okvir
gui.Parent = LP:WaitForChild("PlayerGui")

------------------------------------------------------------------ stanje lika
local hum, root
local izdrz = P.IzdrzljivostMax
local iscrpljen = false
local pauzaDo = 0
local podloga = "Path"
local snegMn = 1
local mirovanje = 0
local punoOd = 0

local function noviLik(lik)
	hum = lik:WaitForChild("Humanoid")
	root = lik:WaitForChild("HumanoidRootPart")
	izdrz = P.IzdrzljivostMax
	iscrpljen = false
	prekidac = false
	hum.WalkSpeed = P.BrzinaHod
	hum.StateChanged:Connect(function(_, novo)
		if novo == Enum.HumanoidStateType.Jumping then
			izdrz = math.max(0, izdrz - P.TrosenjeSkok)
			pauzaDo = os.clock() + P.OporavakPauza
		end
	end)
end
if LP.Character then
	task.spawn(noviLik, LP.Character)
end
LP.CharacterAdded:Connect(noviLik)

local function postaviAtr(ime, v)
	if hum:GetAttribute(ime) ~= v then
		hum:SetAttribute(ime, v)
	end
end

local akum = 0
RunService.Heartbeat:Connect(function(dt)
	if not hum or not root or not root.Parent or hum.Health <= 0 then
		return
	end
	local sad = os.clock()
	local krece = hum.MoveDirection.Magnitude > 0.1
	local v = root.AssemblyLinearVelocity
	local hor = Vector3.new(v.X, 0, v.Z).Magnitude

	-- podloga (10x u sekundi je dovoljno)
	akum += dt
	if akum > 0.1 then
		akum = 0
		local p = podlogaIspod(hum, root)
		if p then
			podloga = p
		end
	end
	local cilj = P[MNOZILAC[podloga]] or 1
	snegMn += (cilj - snegMn) * math.min(1, dt * P.SnegPrelaz)

	-- prekidač za trčanje se gasi kad igrač stoji duže od 1 s
	if krece then
		mirovanje = 0
	else
		mirovanje += dt
		if mirovanje > 1 then
			prekidac = false
		end
	end

	local zeli = (shiftDrzi or prekidac) and krece
	local trci = zeli and not iscrpljen and izdrz > 0

	-- izdržljivost (ista na svim podlogama)
	if trci and hor > P.BrzinaHod * 0.8 then
		izdrz = math.max(0, izdrz - P.TrosenjeTrk * dt)
		pauzaDo = sad + P.OporavakPauza
		if izdrz <= 0 then
			iscrpljen = true
			trci = false
		end
	elseif sad >= pauzaDo then
		local brz = (krece and P.OporavakHod or P.OporavakStoji)
		izdrz = math.min(P.IzdrzljivostMax, izdrz + brz * dt)
	end
	if iscrpljen and izdrz >= P.IscrpljenDo then
		iscrpljen = false
	end

	-- brzina
	local mn = hum:GetAttribute("BrzinaMnozilac")
	if type(mn) ~= "number" then
		mn = 1
	end
	local ciljBrz = (trci and P.BrzinaTrk or P.BrzinaHod) * snegMn * mn
	if iscrpljen then
		ciljBrz *= P.IscrpljenBrzina
	end
	local ws = hum.WalkSpeed
	local korakBrz = P.Ubrzanje * dt
	hum.WalkSpeed = ws + math.clamp(ciljBrz - ws, -korakBrz, korakBrz)

	local umor = 1 - izdrz / P.IzdrzljivostMax
	postaviAtr("Trci", trci)
	postaviAtr("Iscrpljen", iscrpljen)
	postaviAtr("Podloga", podloga)
	postaviAtr("Umor", math.floor(umor * 100 + 0.5) / 100)
	postaviAtr("Izdrzljivost", math.floor(izdrz + 0.5))

	-- HUD
	puno.Size = UDim2.new(izdrz / P.IzdrzljivostMax, 0, 1, 0)
	puno.BackgroundColor3 = iscrpljen and Color3.fromRGB(190, 95, 80) or Color3.fromRGB(205, 220, 230)
	natpis.Text = iscrpljen and "Stamina - exhausted" or "Stamina"
	prag.Visible = iscrpljen
	if izdrz >= P.IzdrzljivostMax then
		punoOd += dt
	else
		punoOd = 0
	end
	local ciljT = punoOd > 1.5 and 1 or 0
	grupa.GroupTransparency += (ciljT - grupa.GroupTransparency) * math.min(1, dt * 6)
end)
