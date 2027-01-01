--!strict
--[[
	NOŠENJE — KLIJENT  (LocalScript "Nosenje" u StarterPlayerScripts.TillDawn.Nosenje) — nit T5

	Samo traži i prikazuje; server (ServerScriptService.TillDawn.Nosenje) odlučuje o svemu.
	  - ProximityPrompt na svakoj jeli u workspace.TillDawn_Jele: "Pick up" (drži duže za ređu jelu)
	    ili "Help carry" na jeli koju neko drugi nosi.
	  - Spusti: G / gamepad B / dugme "Drop". Posadi: E na svom placu / dugme "Plant".
	  - Fenjer: F / gamepad Y / dugme "Lantern". Čučanj: C ili Ctrl / gamepad R3 / dugme "Crouch".
	    Dok postoji T8 UIDogadjaji (ReplicatedStorage.TillDawn.UI.UIDogadjaji), dugmad na telefonu
	    pravi T8, a ova skripta sluša njegove signale Grab / Crouch / Lantern.
	  - Za SVE likove u blizini: ruke drže jelu (IKControl), poza čučnja.
	  - Svoj lik: kamera niže u čučnju (Humanoid atribut DodatniCameraOffset, sabira ga KameraLjuljanje),
	    delovi nošene jele blizu kamere postaju providni.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local Remotes = require(Osnova:WaitForChild("Remotes"))
local Deljeno = TD:WaitForChild("Nosenje")
local K = require(Deljeno:WaitForChild("KonfigNosenja"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local L = require(Deljeno:WaitForChild("NosenjeLogika"))

local ja = Players.LocalPlayer
local kamera = workspace.CurrentCamera

local rPodigni = Remotes.dogadjaj("Nosenje_Podigni")
local rSpusti = Remotes.dogadjaj("Nosenje_Spusti")
local rPosadi = Remotes.dogadjaj("Nosenje_Posadi")
local rPomozi = Remotes.dogadjaj("Nosenje_Pomozi")
local rFenjer = Remotes.dogadjaj("Fenjer_Stanje")
local rCucanj = Remotes.dogadjaj("Kretanje_Cucanj")

------------------------------------------------------------------ T8 dugmad (ako postoje)
local UIDogadjaji: any = nil
do
	local ui = TD:FindFirstChild("UI")
	local m = ui and ui:FindFirstChild("UIDogadjaji")
	if m and m:IsA("ModuleScript") then
		local ok, r = pcall(require, m)
		if ok then
			UIDogadjaji = r
		end
	end
end
local dugmadNaEkranu = UIDogadjaji == nil -- bez T8 ContextActionService pravi dugmad na telefonu

------------------------------------------------------------------ stanje lokalnog igrača
local function nosim(): boolean
	return ja:GetAttribute("TD_Nosi") ~= nil
end
local function pomazem(): boolean
	return ja:GetAttribute("TD_Pomaze") == true
end
local cucim = false

------------------------------------------------------------------ pomoćne za model jele
local function glavniDeo(jela: Model): BasePart?
	local ruke = jela:FindFirstChild("Ruke", true)
	if ruke and ruke:IsA("Attachment") and ruke.Parent and ruke.Parent:IsA("BasePart") then
		return ruke.Parent
	end
	if jela.PrimaryPart then
		return jela.PrimaryPart
	end
	local najveci: BasePart? = nil
	local v = -1
	for _, p in jela:GetDescendants() do
		if p:IsA("BasePart") then
			local z = p.Size.X * p.Size.Y * p.Size.Z
			if z > v then
				v = z
				najveci = p
			end
		end
	end
	return najveci
end

-- Hvatište u prostoru glavnog dela (isto kao na serveru) i mesto gde hvata pomagač.
local function hvatista(jela: Model, glavni: BasePart): (CFrame, CFrame)
	local ruke = jela:FindFirstChild("Ruke", true)
	local ruke2 = jela:FindFirstChild("Ruke2", true)
	local pivot = jela:GetPivot()
	local _, vel = jela:GetBoundingBox()
	local h1 = if ruke and ruke:IsA("Attachment")
		then ruke.WorldCFrame
		else pivot * CFrame.new(0, vel.Y * K.HVATISTE_VISINA, 0)
	local h2 = if ruke2 and ruke2:IsA("Attachment")
		then ruke2.WorldCFrame
		else pivot * CFrame.new(0, vel.Y * K.POMAGAC_HVATISTE, 0)
	return (glavni.CFrame:ToObjectSpace(h1)), (glavni.CFrame:ToObjectSpace(h2))
end

local function likIgraca(userId: any): Model?
	if type(userId) ~= "number" then
		return nil
	end
	local p = Players:GetPlayerByUserId(userId)
	return p and p.Character
end

------------------------------------------------------------------ ruke drže jelu (IKControl)
type Ruke = { ik: { IKControl }, cilj: { Attachment } }
local ruke: { [Model]: Ruke } = {} -- lik -> IK

local function skiniRuke(lik: Model)
	local r = ruke[lik]
	if not r then
		return
	end
	ruke[lik] = nil
	for _, x in r.ik do
		x:Destroy()
	end
	for _, x in r.cilj do
		x:Destroy()
	end
end

local function staviRuke(lik: Model, glavni: BasePart, hvat: CFrame)
	skiniRuke(lik)
	local hum = lik:FindFirstChildOfClass("Humanoid")
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local r: Ruke = { ik = {}, cilj = {} }
	for _, strana in { { "Left", -1 }, { "Right", 1 } } do
		local ime, znak = strana[1] :: string, strana[2] :: number
		local nadlaktica = lik:FindFirstChild(ime .. "UpperArm") :: BasePart?
		local saka = lik:FindFirstChild(ime .. "Hand") :: BasePart?
		if not nadlaktica or not saka then
			continue
		end
		local a = Instance.new("Attachment")
		a.Name = "TD_Ruka" .. ime
		a.CFrame = hvat * CFrame.new(znak * K.RUKE_RAZMAK, 0, 0)
		a.Parent = glavni
		local ik = Instance.new("IKControl")
		ik.Name = "TD_Nosi" .. ime
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = nadlaktica
		ik.EndEffector = saka
		ik.Target = a
		ik.Weight = 1
		ik.SmoothTime = 0.08
		ik.Parent = hum
		table.insert(r.ik, ik)
		table.insert(r.cilj, a)
	end
	ruke[lik] = r
end

------------------------------------------------------------------ jele u šumi: prompt + ko je nosi
type Jela = {
	model: Model,
	prompt: ProximityPrompt?,
	glavni: BasePart?,
	nosac: Model?,
	pomagac: Model?,
	veze: { RBXScriptConnection },
}
local jele: { [Model]: Jela } = {}

local function moguDaPodignem(id: string): boolean
	return KonfigJela.mozeSePodici(id, TD:GetAttribute("Faza") ~= "Noc")
end

local function osveziPrompt(j: Jela)
	local p = j.prompt
	if not p then
		return
	end
	local id = j.model:GetAttribute("TD_Vrsta")
	local nosac = j.model:GetAttribute("TD_Nosac")
	local pomagac = j.model:GetAttribute("TD_Pomagac")
	if type(id) ~= "string" or nosim() or ja:GetAttribute("TD_Uhvacen") == true then
		p.Enabled = false
		return
	end
	if nosac == nil then
		p.ActionText = "Pick up"
		p.HoldDuration = L.drzanjePodizanja(id, K)
		p.Enabled = moguDaPodignem(id)
	elseif nosac ~= ja.UserId and pomagac == nil then
		p.ActionText = "Help carry"
		p.HoldDuration = K.DRZANJE_POMOCI
		p.Enabled = true
	else
		p.Enabled = false
	end
end

-- Ruke nosača i pomagača prate atribute modela.
local function osveziNosioce(j: Jela)
	local glavni = j.glavni
	local noviN = likIgraca(j.model:GetAttribute("TD_Nosac"))
	local noviP = likIgraca(j.model:GetAttribute("TD_Pomagac"))
	if j.nosac and j.nosac ~= noviN then
		skiniRuke(j.nosac)
	end
	if j.pomagac and j.pomagac ~= noviP then
		skiniRuke(j.pomagac)
	end
	if glavni and (noviN ~= j.nosac or noviP ~= j.pomagac) then
		local h1, h2 = hvatista(j.model, glavni)
		if noviN and noviN ~= j.nosac then
			staviRuke(noviN, glavni, h1)
		end
		if noviP and noviP ~= j.pomagac then
			staviRuke(noviP, glavni, h2)
		end
	end
	j.nosac = noviN
	j.pomagac = noviP
end

local function ukloniJelu(m: Model)
	local j = jele[m]
	if not j then
		return
	end
	jele[m] = nil
	for _, c in j.veze do
		c:Disconnect()
	end
	if j.nosac then
		skiniRuke(j.nosac)
	end
	if j.pomagac then
		skiniRuke(j.pomagac)
	end
	if j.prompt then
		j.prompt:Destroy()
	end
end

local function dodajJelu(m: Model)
	if jele[m] then
		return
	end
	local id = m:GetAttribute("TD_Vrsta")
	if type(id) ~= "string" or not KonfigJela.vrsta(id) then
		return
	end
	if not K.PODIZANJE_UKLJUCENO then
		return -- skrivalica: nema prompta "Pick up" (jele idu u ranac, talas 2)
	end
	local glavni = glavniDeo(m)
	if not glavni then
		return -- StreamingEnabled: delovi stižu kasnije (DescendantAdded ponovo pokuša)
	end
	local v = KonfigJela.vrsta(id)
	local p = Instance.new("ProximityPrompt")
	p.Name = "TD_Podigni"
	p.Style = Enum.ProximityPromptStyle.Custom -- izgled: UI/Prompti
	p.ObjectText = if v then v.ime else ""
	p.MaxActivationDistance = K.DOMET_PROMPTA
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.Parent = glavni
	local j: Jela = { model = m, prompt = p, glavni = glavni, nosac = nil, pomagac = nil, veze = {} }
	jele[m] = j
	table.insert(
		j.veze,
		p.Triggered:Connect(function()
			if m:GetAttribute("TD_Nosac") == nil then
				rPodigni:FireServer(m)
			else
				rPomozi:FireServer(m)
			end
		end)
	)
	for _, a in { "TD_Nosac", "TD_Pomagac" } do
		table.insert(
			j.veze,
			m:GetAttributeChangedSignal(a):Connect(function()
				osveziNosioce(j)
				osveziPrompt(j)
			end)
		)
	end
	table.insert(
		j.veze,
		m.AncestryChanged:Connect(function()
			if not m:IsDescendantOf(workspace) then
				ukloniJelu(m)
			end
		end)
	)
	osveziNosioce(j)
	osveziPrompt(j)
end

local function osveziSvePrompte()
	for _, j in jele do
		osveziPrompt(j)
	end
end

local function pratiFolder(f: Instance)
	local function proba(x: Instance)
		local m = if x:IsA("Model") then x else x:FindFirstAncestorWhichIsA("Model")
		if m and m:IsDescendantOf(f) and m:GetAttribute("TD_Vrsta") ~= nil then
			dodajJelu(m)
		end
	end
	for _, x in f:GetDescendants() do
		if x:IsA("Model") then
			proba(x)
		end
	end
	f.DescendantAdded:Connect(function(x)
		if x:IsA("Model") or x:IsA("BasePart") then
			task.defer(proba, x) -- atributi i delovi stignu odmah posle
		end
	end)
end

task.spawn(function()
	local f = workspace:WaitForChild("TillDawn_Jele", math.huge)
	if f then
		pratiFolder(f)
	end
end)

TD:GetAttributeChangedSignal("Faza"):Connect(osveziSvePrompte)
ja:GetAttributeChangedSignal("TD_Uhvacen"):Connect(osveziSvePrompte)

------------------------------------------------------------------ plac (za dugme Plant)
local plac: Model? = nil
local placTrazen = 0
local function mojPlac(): Model?
	local n = ja:GetAttribute("TD_Plac")
	if type(n) ~= "number" then
		return nil
	end
	if plac and plac.Parent and plac.Name == "Plac_" .. n then
		return plac
	end
	if os.clock() - placTrazen < 2 then
		return nil
	end
	placTrazen = os.clock()
	local m = workspace:FindFirstChild("Plac_" .. n, true)
	plac = if m and m:IsA("Model") then m else nil
	return plac
end

local function naPlacu(): boolean?
	local m = mojPlac()
	local lik = ja.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not m or not hrp then
		return nil -- ne znamo (plac nije učitan); server proverava
	end
	local cf, vel = m:GetBoundingBox()
	local lok = cf:PointToObjectSpace(hrp.Position)
	return math.abs(lok.X) <= vel.X / 2 + K.PLAC_IVICA and math.abs(lok.Z) <= vel.Z / 2 + K.PLAC_IVICA
end

------------------------------------------------------------------ akcije (tastatura, gamepad, telefon)
local function spusti()
	if nosim() then
		rSpusti:FireServer()
	end
end

local function posadi()
	if nosim() and not pomazem() then
		rPosadi:FireServer(nil) -- server bira slobodno mesto u gaju
	end
end

local function prebaciFenjer()
	rFenjer:FireServer(ja:GetAttribute("TD_Fenjer") ~= true)
end

local function postaviCucanj(c: boolean)
	if c == cucim then
		return
	end
	if c and ja:GetAttribute("TD_Stanje") == "Pao" then
		return -- oboren puzi (Skrivanje), ne čuči
	end
	cucim = c
	rCucanj:FireServer(c)
end
-- oboren (Skrivanje): server je već skinuo TD_Cucanj, ovde samo lokalno ustani
ja:GetAttributeChangedSignal("TD_Stanje"):Connect(function()
	if ja:GetAttribute("TD_Stanje") == "Pao" then
		cucim = false
	end
end)

local function akcija(fn: () -> ())
	return function(_: string, stanje: Enum.UserInputState): Enum.ContextActionResult
		if stanje == Enum.UserInputState.Begin then
			fn()
		end
		return Enum.ContextActionResult.Sink
	end
end

CAS:BindAction("TD_Fenjer", akcija(prebaciFenjer), dugmadNaEkranu, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
CAS:BindAction("TD_Cucanj", akcija(function()
	postaviCucanj(not cucim)
end), dugmadNaEkranu, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonR3)
if dugmadNaEkranu then
	CAS:SetTitle("TD_Fenjer", "Lantern")
	CAS:SetPosition("TD_Fenjer", UDim2.new(1, -250, 1, -150))
	CAS:SetTitle("TD_Cucanj", "Crouch")
	CAS:SetPosition("TD_Cucanj", UDim2.new(1, -170, 1, -230))
end

local spustiVezano, posadiVezano = false, false
local function osveziAkcije()
	local n = nosim()
	if n ~= spustiVezano then
		spustiVezano = n
		if n then
			CAS:BindAction("TD_Spusti", akcija(spusti), dugmadNaEkranu, Enum.KeyCode.G, Enum.KeyCode.ButtonB)
			if dugmadNaEkranu then
				CAS:SetTitle("TD_Spusti", if pomazem() then "Let go" else "Drop")
				CAS:SetPosition("TD_Spusti", UDim2.new(1, -250, 1, -230))
			end
		else
			CAS:UnbindAction("TD_Spusti")
		end
	elseif n and dugmadNaEkranu then
		CAS:SetTitle("TD_Spusti", if pomazem() then "Let go" else "Drop")
	end
	local p = n and not pomazem() and naPlacu() ~= false
	if p ~= posadiVezano then
		posadiVezano = p
		if p then
			CAS:BindAction("TD_Posadi", akcija(posadi), dugmadNaEkranu, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
			if dugmadNaEkranu then
				CAS:SetTitle("TD_Posadi", "Plant")
				CAS:SetPosition("TD_Posadi", UDim2.new(1, -330, 1, -150))
			end
		else
			CAS:UnbindAction("TD_Posadi")
		end
	end
end

ja:GetAttributeChangedSignal("TD_Nosi"):Connect(function()
	osveziAkcije()
	osveziSvePrompte()
end)
ja:GetAttributeChangedSignal("TD_Pomaze"):Connect(osveziAkcije)

if UIDogadjaji then
	local function veza(ime: string, fn: () -> ())
		local s: any = UIDogadjaji[ime]
		if type(s) == "table" and type(s.Connect) == "function" then
			local povezi: any = s.Connect
			povezi(s, fn)
		end
	end
	-- Grab: dok nosiš = posadi na placu ili spusti; inače se koristi prompt (on ima svoje dugme)
	veza("Grab", function()
		if nosim() then
			if not pomazem() and naPlacu() == true then
				posadi()
			else
				spusti()
			end
		end
	end)
	veza("Crouch", function()
		postaviCucanj(not cucim)
	end)
	veza("Lantern", prebaciFenjer)
end

------------------------------------------------------------------ čučanj: poza za sve likove
type Zglob = any
local function jeZglob(m: Instance?): boolean
	return m ~= nil and (m:IsA("Motor6D") or m:IsA("AnimationConstraint"))
end
local function okvirZgloba(m: Zglob): CFrame
	if m:IsA("Motor6D") then
		return m.C0.Rotation
	end
	local a0 = m.Attachment0
	return a0 and a0.CFrame.Rotation or CFrame.identity
end
-- Okret/pomeraj u osama RODITELJSKOG dela (X desno, Y gore, -Z napred), posle animacije.
local function pomeri(m: Zglob?, cf: CFrame)
	if m then
		local rot = okvirZgloba(m)
		m.Transform = rot:Inverse() * cf * rot * m.Transform
	end
end
local function zglob(lik: Model, deo: string, ime: string): Zglob?
	local d = lik:FindFirstChild(deo)
	local m = d and d:FindFirstChild(ime)
	return if jeZglob(m) then m else nil
end

type Cucanj = { k: number, zglobovi: { [string]: Zglob? } }
local cucnjevi: { [Model]: Cucanj } = {}
local rad = math.rad

local function cuciLik(igrac: Player): boolean
	if igrac == ja then
		return cucim
	end
	return igrac:GetAttribute("TD_Cucanj") == true
end

RunService.PreSimulation:Connect(function(dt)
	local a = 1 - math.exp(-dt * K.CUCANJ_PRELAZ)
	for _, igrac in Ucesnici.svi() do -- igrači i botovi
		local lik = igrac.Character
		if not lik then
			continue
		end
		local s = cucnjevi[lik]
		local cilj = if cuciLik(igrac) then 1 else 0
		if not s then
			if cilj == 0 then
				continue
			end
			s = {
				k = 0,
				zglobovi = {
					root = zglob(lik, "LowerTorso", "Root"),
					struk = zglob(lik, "UpperTorso", "Waist"),
					lKuk = zglob(lik, "LeftUpperLeg", "LeftHip"),
					dKuk = zglob(lik, "RightUpperLeg", "RightHip"),
					lKoleno = zglob(lik, "LeftLowerLeg", "LeftKnee"),
					dKoleno = zglob(lik, "RightLowerLeg", "RightKnee"),
					lClanak = zglob(lik, "LeftFoot", "LeftAnkle"),
					dClanak = zglob(lik, "RightFoot", "RightAnkle"),
				},
			}
			cucnjevi[lik] = s
		end
		local c = s :: Cucanj
		c.k += (cilj - c.k) * a
		if cilj == 0 and c.k < 0.01 then
			cucnjevi[lik] = nil
			continue
		end
		local k = c.k
		local z = c.zglobovi
		pomeri(z.root, CFrame.new(0, -K.CUCANJ_SPUST * k, 0))
		pomeri(z.struk, CFrame.Angles(-rad(18) * k, 0, 0))
		pomeri(z.lKuk, CFrame.Angles(rad(62) * k, 0, 0))
		pomeri(z.dKuk, CFrame.Angles(rad(55) * k, 0, 0))
		pomeri(z.lKoleno, CFrame.Angles(-rad(95) * k, 0, 0))
		pomeri(z.dKoleno, CFrame.Angles(-rad(85) * k, 0, 0))
		pomeri(z.lClanak, CFrame.Angles(rad(33) * k, 0, 0))
		pomeri(z.dClanak, CFrame.Angles(rad(30) * k, 0, 0))
	end
end)

------------------------------------------------------------------ svoj lik: kamera i providna jela
local function mojaJela(): Model?
	for m, j in jele do
		if j.nosac == ja.Character or j.pomagac == ja.Character then
			return m
		end
	end
	return nil
end

local providni: { [BasePart]: boolean } = {}
local poslednjiSpust = -1
local akum = 0

RunService.RenderStepped:Connect(function(dt)
	local lik = ja.Character
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	-- čučanj: trk ga prekida
	if cucim and hum:GetAttribute("Trci") == true then
		postaviCucanj(false)
	end
	local c = cucnjevi[lik :: Model]
	local spust = if c then math.floor(c.k * 100 + 0.5) / 100 else 0
	if spust ~= poslednjiSpust then
		poslednjiSpust = spust
		hum:SetAttribute("DodatniCameraOffset", Vector3.new(0, -K.CUCANJ_SPUST * spust, 0))
	end

	-- Plant dugme se pali/gasi kad uđeš/izađeš sa placa (4x u sekundi je dovoljno)
	akum += dt
	if akum > 0.25 then
		akum = 0
		osveziAkcije()
	end

	-- delovi nošene jele blizu kamere postaju providni (grane ne zaklanjaju pogled)
	local m = if nosim() then mojaJela() else nil
	local cam = kamera.CFrame.Position
	local vidjeni: { [BasePart]: boolean } = {}
	if m then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				local blizu = (d.Position - cam).Magnitude - d.Size.Magnitude / 2 < K.PROVIDNO_BLIZU_KAMERE
				d.LocalTransparencyModifier = if blizu then K.PROVIDNOST_BLIZU else 0
				vidjeni[d] = true
			end
		end
	end
	for d in providni do
		if not vidjeni[d] then
			d.LocalTransparencyModifier = 0
		end
	end
	providni = vidjeni
end)

-- likovi koji nestanu: počisti IK i čučanj
Players.PlayerRemoving:Connect(function(igrac)
	local lik = igrac.Character
	if lik then
		skiniRuke(lik)
		cucnjevi[lik] = nil
	end
end)
ja.CharacterAdded:Connect(function()
	cucim = false
	poslednjiSpust = -1
end)

------------------------------------------------------------------ treperenje fenjera (samo izgled, lokalno)
local fokusDaljina = 120
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	local cam = kamera.CFrame.Position
	for _, igrac in Ucesnici.svi() do -- igrači i botovi
		local lik = igrac.Character
		local f = lik and lik:FindFirstChild("TD_Fenjer")
		local svetlo = f and f:FindFirstChildWhichIsA("PointLight", true)
		if not svetlo or not svetlo.Enabled then
			continue
		end
		local deo = svetlo.Parent
		if deo and deo:IsA("BasePart") and (deo.Position - cam).Magnitude > fokusDaljina then
			continue
		end
		local sjaj = svetlo:GetAttribute("TD_Sjaj")
		if type(sjaj) == "number" then
			local n = math.noise(t * 5.3, igrac.UserId % 997 * 0.37) + 0.4 * math.noise(t * 13.1, 1.7)
			svetlo.Brightness = sjaj * (1 + K.FENJER_TREPERENJE * n)
		end
	end
end)

------------------------------------------------------------------ fenjer ispred sebe: šaka na dršci + njihanje
-- Server zavari fenjer ispred grudi (weld atribut TD_Rezim = "Ruka", TD_OsnovaC0). Ovde, za sve likove u blizini:
-- desna ruka IK-om drži dršku, a fenjer se njiše kao klatno (ubrzanje lika + korak). Samo izgled, lokalno.
type FenjerStanje = { ik: IKControl?, ugao: Vector2, brzinaUgla: Vector2, prosla: Vector3?, rame: { nosac: any, polje: string, cf: CFrame }? }
local fenjeri: { [Model]: FenjerStanje } = {}

-- Prvo lice (samo svoj lik, samo lokalno): rame napred da ruka dohvati fenjer koji je u kadru.
local PL = K.FENJER_PRVO_LICE
local function vratiRame(s: FenjerStanje)
	local r = s.rame
	if r then
		s.rame = nil
		r.nosac[r.polje] = r.cf
	end
end
local function pomeriRame(lik: Model, s: FenjerStanje, pomak: Vector3)
	if not s.rame then
		local m = zglob(lik, "RightUpperArm", "RightShoulder")
		local nosac: any = m and (if m:IsA("Motor6D") then m else m.Attachment0)
		if not nosac then
			return
		end
		local polje = if nosac:IsA("Motor6D") then "C0" else "CFrame"
		s.rame = { nosac = nosac, polje = polje, cf = nosac[polje] }
	end
	local r = s.rame :: any
	r.nosac[r.polje] = r.cf + pomak
end
local function ciljSake(f: Instance, prvo: boolean): Attachment?
	local drska = f:FindFirstChild("TD_Drska", true)
	if not drska or not drska:IsA("Attachment") or not prvo then
		return drska :: Attachment?
	end
	local a = f:FindFirstChild("TD_DrskaPrvo", true) :: Attachment?
	if not a then
		local n = Instance.new("Attachment")
		n.Name = "TD_DrskaPrvo"
		n.CFrame = drska.CFrame * CFrame.new(PL.saka)
		n.Parent = drska.Parent
		a = n
	end
	return a
end

local function skiniFenjerIK(lik: Model)
	local s = fenjeri[lik]
	if s and s.ik then
		s.ik:Destroy()
		s.ik = nil
	end
end

RunService.PreSimulation:Connect(function(dt)
	if dt <= 0 then
		return
	end
	local cam = kamera.CFrame.Position
	local maxUgao = math.rad(K.FENJER_NJIHANJE * 2)
	for _, igrac in Ucesnici.svi() do -- igrači i botovi
		local lik = igrac.Character
		if not lik then
			continue
		end
		local f = lik:FindFirstChild("TD_Fenjer")
		local weld = f and f:FindFirstChild("TD_FenjerWeld") :: Weld?
		local koren = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = lik:FindFirstChildOfClass("Humanoid")
		local s = fenjeri[lik]
		local uRuci = weld ~= nil and weld:GetAttribute("TD_Rezim") == "Ruka"
		if not weld or not koren or not hum or hum.Health <= 0 or (koren.Position - cam).Magnitude > 150 then
			if s then
				skiniFenjerIK(lik)
				vratiRame(s)
				fenjeri[lik] = nil
			end
			continue
		end
		local w = weld :: Weld
		local k = koren :: BasePart
		if not s then
			s = { ik = nil, ugao = Vector2.zero, brzinaUgla = Vector2.zero, prosla = nil, rame = nil } :: FenjerStanje
			fenjeri[lik] = s
		end
		local st = s :: FenjerStanje
		-- šaka na dršci (samo u ruci, i dok ruke ne drže jelu)
		local trebaIK = uRuci and ruke[lik] == nil and hum.RigType == Enum.HumanoidRigType.R15
		local prvo = igrac == ja
			and trebaIK
			and ja.CameraMode == Enum.CameraMode.LockFirstPerson
			and ja:GetAttribute("TD_Stanje") ~= "Pao" -- oboren puzi, tu važi obično mesto
		-- fenjer zamenjen (skin): stari cilj nestao, IK ponovo na novu dršku
		local cilj = st.ik and st.ik.Target
		if st.ik and (cilj == nil or not cilj:IsDescendantOf(lik)) then
			skiniFenjerIK(lik)
		end
		if trebaIK and not st.ik then
			local drska = f and ciljSake(f, prvo)
			local nadlaktica = lik:FindFirstChild("RightUpperArm") :: BasePart?
			local saka = lik:FindFirstChild("RightHand") :: BasePart?
			if drska and nadlaktica and saka then
				local ik = Instance.new("IKControl")
				ik.Name = "TD_FenjerRuka"
				ik.Type = Enum.IKControlType.Position
				ik.ChainRoot = nadlaktica
				ik.EndEffector = saka
				ik.Target = drska
				ik.Weight = 1
				ik.SmoothTime = 0.06
				ik.Parent = hum
				st.ik = ik
			end
		elseif not trebaIK and st.ik then
			skiniFenjerIK(lik)
		end
		if igrac == ja and st.ik and f then
			local c = ciljSake(f, prvo)
			if c and st.ik.Target ~= c then
				st.ik.Target = c
			end
		end
		-- klatno: ubrzanje lika u njegovim osama gura fenjer unazad/u stranu, opruga ga vraća
		local v = k.AssemblyLinearVelocity
		local a = if st.prosla then (v - (st.prosla :: Vector3)) / dt else Vector3.zero
		st.prosla = v
		local lok = k.CFrame:VectorToObjectSpace(a)
		local hor = Vector3.new(v.X, 0, v.Z).Magnitude
		local korak = math.sin(os.clock() * (4 + hor * 0.45)) * math.min(hor / 12, 1.4) * 0.6
		local sila = Vector2.new(lok.Z * 0.05, -lok.X * 0.05 + korak)
		st.brzinaUgla += (sila - st.ugao * 28 - st.brzinaUgla * 4.5) * math.min(dt, 0.05)
		st.ugao += st.brzinaUgla * math.min(dt, 0.05)
		st.ugao = Vector2.new(math.clamp(st.ugao.X, -maxUgao, maxUgao), math.clamp(st.ugao.Y, -maxUgao, maxUgao))
		local osnova = w:GetAttribute("TD_OsnovaC0")
		if prvo then
			local dy = Vector3.new(0, kamera.CFrame.LookVector.Y * PL.pogled, 0)
			local cuc = cucnjevi[lik]
			-- u čučnju je trup nagnut napred 18 stepeni: vrati fenjer u kadar
			osnova = CFrame.Angles(rad(18) * (if cuc then cuc.k else 0), 0, 0) * CFrame.new(PL.mesto + dy)
			pomeriRame(lik, st, PL.rame + dy * 0.5)
		else
			vratiRame(st)
		end
		if typeof(osnova) == "CFrame" then
			w.C0 = if uRuci then osnova * CFrame.Angles(st.ugao.X, 0, st.ugao.Y) else osnova
		end
	end
end)
