--[[
	KRETANJE IGRAČA  (LocalScript "KretanjeIgraca" u StarterPlayer.StarterPlayerScripts)

	- Hod 12, trčanje 20 studova/s (Podesavanja). Trčanje: Shift (drži), gamepad L3 (prekidač),
	  telefon dugme "Run" (prekidač).
	- Izdrzljivost 0..100: trčanje troši, skok troši malo, oporavak posle kratke pauze.
	  Na 0 = iscrpljen: nema trčanja dok se ne vrati na IscrpljenDo, hod malo sporiji.
	  Umaranje je ISTO na svim podlogama (Nikola 4.12.).
	- Brzina je ista na svim podlogama (Nikola 5.12.); podloga se samo prijavljuje kao atribut.
	- Sveća izdržljivosti na dnu ekrana (sakrije se kad je puna).
	  The Listener umesto sveće ima samo ravnu liniju u boji svojih obrisa (Nikola 23.12.).

	Atributi na Humanoidu (čitaju ih SatKoraka, kamera i Animate skripta):
	  Trci (bool), Umor (0..1), Izdrzljivost (0..100), Iscrpljen (bool),
	  Podloga ("Path" | "Snow" | "Drift" | "Other").
	Spolja se može upisati Humanoid atribut BrzinaMnozilac (npr. strah, teret) — množi brzinu.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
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
-- dugme na telefonu je u TillDawn/UI/Dugmad (isti izgled kao ostala)
require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("UIDogadjaji")).Run:Connect(function()
	akcijaTrk(nil, Enum.UserInputState.Begin)
end)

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


------------------------------------------------------------------ traka izdržljivosti (HUD)
local gui = Instance.new("ScreenGui")
gui.Name = "Kretanje_HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 5
-- Izdržljivost je voštana sveća: dok trčiš gori i skraćuje se, na nuli se plamen ugasi i ostane dim.
-- Mere su iz skice (sveća 480x110, iznad nje mesto za plamen); slike: SlikeUI "sv_*" i "fx_*".
local SlikeUI = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("SlikeUI"))
local SVECA_Y = 60
local grupa = Instance.new("CanvasGroup")
grupa.Name = "Stamina"
grupa.AnchorPoint = Vector2.new(0.5, 1)
grupa.Position = UDim2.new(0.5, 0, 1, -4)
grupa.Size = UDim2.fromOffset(540, SVECA_Y + 110)
grupa.BackgroundTransparency = 1
grupa.GroupTransparency = 1
grupa.Parent = gui
local skalaSvece = Instance.new("UIScale")
skalaSvece.Parent = grupa
local function namestiSkaluSvece()
	local k = workspace.CurrentCamera
	local e = if k then k.ViewportSize else Vector2.new(800, 500)
	-- telefon: manja sveća, pa i merač buke iznad nje stoji niže i ne pokriva lik
	local telefon = game:GetService("UserInputService").TouchEnabled and math.min(e.X, e.Y) <= 520
	skalaSvece.Scale = math.clamp(math.min(e.X, e.Y) / 500, 0.72, 1.35) * (if telefon then 0.58 else 0.8)
end
namestiSkaluSvece()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(namestiSkaluSvece)
end
local function slikaSvece(ime, x, y, w, h, z, roditelj)
	local i = Instance.new("ImageLabel")
	i.Name = ime
	i.BackgroundTransparency = 1
	i.Position = UDim2.fromOffset(x, y)
	i.Size = UDim2.fromOffset(w, h)
	i.Image = SlikeUI.id(ime)
	i.ZIndex = z
	i.Parent = roditelj or grupa
	return i
end
slikaSvece("sv_sina", 0, SVECA_Y, 480, 110, 1)
-- vosak klizi ulevo iza svećnjaka; ovaj okvir ga seče na ivici svećnjaka
local KLIP_X = 62
local klip = Instance.new("Frame")
klip.BackgroundTransparency = 1
klip.ClipsDescendants = true
klip.Position = UDim2.fromOffset(KLIP_X, SVECA_Y)
klip.Size = UDim2.fromOffset(480 - KLIP_X, 110)
klip.ZIndex = 2
klip.Parent = grupa
local vosak = slikaSvece("sv_telo", -KLIP_X, 0, 480, 110, 2, klip)
slikaSvece("sv_cas", 0, SVECA_Y, 480, 110, 3)
local sjajPlamena = slikaSvece("fx_sjaj", 0, 0, 150, 150, 4)
sjajPlamena.AnchorPoint = Vector2.new(0.5, 0.5)
sjajPlamena.ImageColor3 = Color3.fromRGB(255, 140, 45)
local plamen = slikaSvece("fx_plamen", 0, 0, 54, 84, 5)
plamen.AnchorPoint = Vector2.new(0.5, 1)
local dim = slikaSvece("fx_dim", 0, 0, 50, 70, 5)
dim.AnchorPoint = Vector2.new(0.5, 1)
dim.ImageTransparency = 1

local KLIZANJE = 350 -- piksela skice od pune do prazne sveće
local function crtajSvecu(deo, ugasena)
	local t = os.clock()
	vosak.Position = UDim2.fromOffset(-KLIP_X - KLIZANJE * (1 - deo), 0)
	vosak.ImageColor3 = ugasena and Color3.fromRGB(150, 145, 150) or Color3.new(1, 1, 1)
	local x = 88 + KLIZANJE * deo
	plamen.Visible = not ugasena
	sjajPlamena.Visible = not ugasena
	dim.Visible = ugasena
	if ugasena then
		local f = t * 0.45 % 1
		dim.Position = UDim2.fromOffset(x, SVECA_Y + 52 - 24 * f)
		dim.ImageTransparency = 1 - 0.7 * math.sin(math.pi * f)
		return
	end
	-- nemiran plamen: visina i nagib iz dva talasa različite brzine
	local a, b = math.noise(t * 3.1, 0.5), math.noise(t * 5.3, 7.5)
	plamen.Position = UDim2.fromOffset(x, SVECA_Y + 65)
	plamen.Size = UDim2.fromOffset(54 - 5 * a, 84 + 14 * a)
	plamen.Rotation = 7 * b
	sjajPlamena.Position = UDim2.fromOffset(x, SVECA_Y + 38)
	sjajPlamena.ImageTransparency = 0.52 - 0.12 * a
end
-- The Listener: ravna linija bez teksta i podloge, skuplja se ka sredini; vidi se samo dok trči ili se oporavlja
local OBRIS = require(RS.TillDawn:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara")).OBRIS_BOJA
local LINIJA_SIRINA = 0.24 -- deo širine ekrana kad je puna
local linija = Instance.new("Frame")
linija.Name = "StaminaListener"
linija.AnchorPoint = Vector2.new(0.5, 1)
linija.Position = UDim2.new(0.5, 0, 1, -36)
linija.BackgroundColor3 = Color3.fromRGB(OBRIS[1], OBRIS[2], OBRIS[3])
linija.BackgroundTransparency = 1
linija.BorderSizePixel = 0
linija.Visible = false
linija.Parent = gui
local function crtajLiniju(deo, vidi, ugasena, dt)
	local cilj = if not vidi then 1 elseif ugasena then 0.6 else 0.1
	linija.BackgroundTransparency += (cilj - linija.BackgroundTransparency) * math.min(1, dt * 10)
	linija.Size = UDim2.new(LINIJA_SIRINA * deo, 0, 0, 3)
	linija.Visible = linija.BackgroundTransparency < 0.98
end
gui.Parent = LP:WaitForChild("PlayerGui")

------------------------------------------------------------------ stanje lika
local hum, root
local izdrz = P.IzdrzljivostMax
local iscrpljen = false
local pauzaDo = 0
local podloga = "Path"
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
	local trci = zeli and not iscrpljen and izdrz > 0 and hum:GetAttribute("PowerupBezTrka") ~= true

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
	local pb = hum:GetAttribute("PowerupBrzina") -- tema Powerupi, odvojeno od BrzinaMnozilac
	if type(pb) == "number" then
		mn *= pb
	end
	local ciljBrz = (trci and P.BrzinaTrk or P.BrzinaHod) * mn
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
	local listener = LP.Character ~= nil and LP.Character:GetAttribute("TD_Listener") == true
	crtajLiniju(izdrz / P.IzdrzljivostMax, listener and (trci or izdrz < P.IzdrzljivostMax), iscrpljen, dt)
	if not listener then
		grupa.Visible = LP:GetAttribute("TD_Stanje") ~= "Pao" and (grupa.GroupTransparency < 0.98 or izdrz < P.IzdrzljivostMax)
	else
		grupa.Visible = false
	end
	if grupa.Visible then
		crtajSvecu(izdrz / P.IzdrzljivostMax, iscrpljen)
	end
	if izdrz >= P.IzdrzljivostMax then
		punoOd += dt
	else
		punoOd = 0
	end
	local ciljT = punoOd > 1.5 and 1 or 0
	grupa.GroupTransparency += (ciljT - grupa.GroupTransparency) * math.min(1, dt * 6)
end)
