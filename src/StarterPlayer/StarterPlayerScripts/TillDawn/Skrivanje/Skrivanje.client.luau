--!strict
--[[
	SKRIVANJE – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Skrivanje) — nit B skrivalice

	Samo prikaz; server (ServerScriptService.TillDawn.Skrivanje) odlučuje o svemu.
	  - Poza puzanja za svakog igrača sa TD_Stanje == "Pao" (zglobovi posle animacije, kao čučanj u T5).
	  - Svoj lik dok puziš: kamera niže (Humanoid atribut DodatniCameraOffset), tamne ivice ekrana,
	    "You're down" + odbrojavanje do ispadanja, traka dok te neko diže.
	  - Drugi oboren tragač: oznaka "Help!" iznad njega i ProximityPrompt "Help up" (drži E / dodir).
	    Držanje šalje Skrivanje_Pomoc(oboren, true/false); server meri vreme i proverava razdaljinu.
	  Čuvar (TD_Uloga == "Cuvar") ne vidi ni oznaku ni prompt (njegov prikaz pravi nit L).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local K = require(TD:WaitForChild("Skrivanje"):WaitForChild("KonfigSkrivanja"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local ja = Players.LocalPlayer
local rPomoc = Remotes.dogadjaj("Skrivanje_Pomoc")
local rad = math.rad

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FONT_NASLOV = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Regular)

local function pao(p: Player): boolean
	return p:GetAttribute("TD_Stanje") == "Pao"
end

local function jaMoguDaPomognem(): boolean
	return ja:GetAttribute("TD_Uloga") ~= "Cuvar" and ja:GetAttribute("TD_Stanje") ~= "Pao" and ja:GetAttribute("TD_Stanje") ~= "Ispao"
end

local function preostalo(p: Player): number
	local d = p:GetAttribute("TD_PaoDo")
	if type(d) ~= "number" then
		return 0
	end
	return math.max(0, d - workspace:GetServerTimeNow())
end

local function format(s: number): string
	local c = math.ceil(s)
	return ("%d:%02d"):format(c // 60, c % 60)
end

------------------------------------------------------------------ poza puzanja (svi likovi)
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
-- okret/pomeraj u osama roditeljskog dela (X desno, Y gore, -Z napred), posle animacije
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

type Poza = { k: number, z: { [string]: Zglob? } }
local poze: { [Model]: Poza } = {}

RunService.PreSimulation:Connect(function(dt)
	local a = 1 - math.exp(-dt * K.POZA_PRELAZ)
	for _, p in Ucesnici.svi() do
		local lik = p.Character
		if not lik then
			continue
		end
		local s = poze[lik]
		local cilj = if pao(p) then 1 else 0
		if not s then
			if cilj == 0 then
				continue
			end
			s = {
				k = 0,
				z = {
					root = zglob(lik, "LowerTorso", "Root"),
					vrat = zglob(lik, "Head", "Neck"),
					lRame = zglob(lik, "LeftUpperArm", "LeftShoulder"),
					dRame = zglob(lik, "RightUpperArm", "RightShoulder"),
					lKuk = zglob(lik, "LeftUpperLeg", "LeftHip"),
					dKuk = zglob(lik, "RightUpperLeg", "RightHip"),
					lKoleno = zglob(lik, "LeftLowerLeg", "LeftKnee"),
					dKoleno = zglob(lik, "RightLowerLeg", "RightKnee"),
				},
			}
			poze[lik] = s
		end
		local c = s :: Poza
		c.k += (cilj - c.k) * a
		if cilj == 0 and c.k < 0.01 then
			poze[lik] = nil
			continue
		end
		local k = c.k
		local n = rad(K.POZA_NAGIB) * k
		local z = c.z
		-- telo napred skoro vodoravno, butine i ruke uspravno ka zemlji, potkolenice unazad (četvoronoške)
		pomeri(z.root, CFrame.new(0, -K.POZA_SPUST * k, 0) * CFrame.Angles(-n, 0, 0))
		pomeri(z.vrat, CFrame.Angles(n * 0.7, 0, 0))
		pomeri(z.lRame, CFrame.Angles(n, 0, 0))
		pomeri(z.dRame, CFrame.Angles(n, 0, 0))
		pomeri(z.lKuk, CFrame.Angles(n, 0, 0))
		pomeri(z.dKuk, CFrame.Angles(n, 0, 0))
		pomeri(z.lKoleno, CFrame.Angles(-rad(85) * k, 0, 0))
		pomeri(z.dKoleno, CFrame.Angles(-rad(85) * k, 0, 0))
	end
	for lik in poze do
		if lik.Parent == nil then
			poze[lik] = nil
		end
	end
end)

------------------------------------------------------------------ svoj ekran dok puziš
local gui = Instance.new("ScreenGui")
gui.Name = "TillDawn_Skrivanje"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = ja:WaitForChild("PlayerGui")

local function ivica(ime: string, vel: UDim2, poz: UDim2, ugao: number)
	local f = Instance.new("Frame")
	f.Name = ime
	f.Size = vel
	f.Position = poz
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = gui
	local g = Instance.new("UIGradient")
	g.Rotation = ugao
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
end
ivica("Gore", UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0), 90)
ivica("Dole", UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7), -90)
ivica("Levo", UDim2.fromScale(0.22, 1), UDim2.fromScale(0, 0), 0)
ivica("Desno", UDim2.fromScale(0.22, 1), UDim2.fromScale(0.78, 0), 180)

-- tekst je ispod sredine ekrana: gore su HUD runde i poruke (proba 22.12.: preklapalo se)
local naslov = Instance.new("TextLabel")
naslov.Name = "Naslov"
naslov.BackgroundTransparency = 1
naslov.AnchorPoint = Vector2.new(0.5, 0)
naslov.Position = UDim2.fromScale(0.5, 0.56)
naslov.Size = UDim2.fromScale(0.8, 0.09)
naslov.FontFace = FONT_NASLOV
naslov.TextScaled = true
naslov.TextColor3 = Color3.fromRGB(232, 228, 218)
naslov.TextStrokeTransparency = 0.4
naslov.Text = "You're down"
naslov.Parent = gui

local podnaslov = naslov:Clone()
podnaslov.Name = "Podnaslov"
podnaslov.FontFace = FONT
podnaslov.Position = UDim2.fromScale(0.5, 0.65)
podnaslov.Size = UDim2.fromScale(0.8, 0.05)
podnaslov.TextColor3 = Color3.fromRGB(200, 200, 200)
podnaslov.Text = "Crawl to a friend. They can help you up."
podnaslov.Parent = gui

local traka = Instance.new("Frame")
traka.Name = "Traka"
traka.AnchorPoint = Vector2.new(0.5, 0)
traka.Position = UDim2.fromScale(0.5, 0.715)
traka.Size = UDim2.fromScale(0.32, 0.018)
traka.BackgroundColor3 = Color3.fromRGB(24, 27, 34)
traka.BackgroundTransparency = 0.2
traka.BorderSizePixel = 0
traka.Parent = gui
local puno = Instance.new("Frame")
puno.Name = "Puno"
puno.Size = UDim2.fromScale(1, 1)
puno.BackgroundColor3 = Color3.fromRGB(255, 120, 70)
puno.BorderSizePixel = 0
puno.Parent = traka
for _, f in { traka, puno } do
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(1, 0)
	u.Parent = f
end

local vreme = podnaslov:Clone()
vreme.Name = "Vreme"
vreme.Position = UDim2.fromScale(0.5, 0.74)
vreme.Size = UDim2.fromScale(0.4, 0.045)
vreme.TextColor3 = Color3.fromRGB(255, 180, 90)
vreme.Parent = gui

local poslednjiSpust: number? = nil
local poslednjiDizanje = false

RunService.RenderStepped:Connect(function()
	local jaPao = pao(ja)
	gui.Enabled = jaPao
	local lik = ja.Character
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	-- kamera: niže dok puziš (prati pozu); kad ustaneš vrati se na 0 jednom
	local s = lik and poze[lik]
	local spust = if s then math.floor(s.k * 100 + 0.5) / 100 else 0
	if hum and (jaPao or spust > 0 or poslednjiSpust ~= 0) then
		if spust ~= poslednjiSpust or (jaPao and hum:GetAttribute("DodatniCameraOffset") ~= Vector3.new(0, -K.KAMERA_SPUST * spust, 0)) then
			poslednjiSpust = spust
			hum:SetAttribute("DodatniCameraOffset", Vector3.new(0, -K.KAMERA_SPUST * spust, 0))
		end
	end
	if not jaPao then
		return
	end
	local dize = ja:GetAttribute("TD_Dize")
	local od = ja:GetAttribute("TD_DizeOd")
	if type(dize) == "number" and type(od) == "number" then
		local t = math.clamp((workspace:GetServerTimeNow() - od) / K.PODIZANJE_SEKUNDI, 0, 1)
		local ko = Ucesnici.poId(dize)
		podnaslov.Text = (if ko then ko.DisplayName else "A friend") .. " is helping you up..."
		puno.Size = UDim2.fromScale(t, 1)
		puno.BackgroundColor3 = Color3.fromRGB(110, 200, 140)
		vreme.Text = ""
		poslednjiDizanje = true
	else
		local r = preostalo(ja)
		if poslednjiDizanje then
			poslednjiDizanje = false
		end
		podnaslov.Text = "Crawl to a friend. They can help you up."
		puno.Size = UDim2.fromScale(math.clamp(r / K.PUZANJE_SEKUNDI, 0, 1), 1)
		puno.BackgroundColor3 = Color3.fromRGB(255, 120, 70)
		vreme.Text = "Taken in " .. format(r)
	end
end)

------------------------------------------------------------------ drugi oboreni: oznaka + "Help up"
type Oznaka = { prompt: ProximityPrompt, bb: BillboardGui, tekst: TextLabel, drzim: boolean }
local oznake: { [Player]: Oznaka } = {}

local function ukloniOznaku(p: Player)
	local o = oznake[p]
	if o then
		oznake[p] = nil
		if o.drzim then
			rPomoc:FireServer(Ucesnici.zaSlanje(p), false)
		end
		o.prompt:Destroy()
		o.bb:Destroy()
	end
end

local function dodajOznaku(p: Player)
	local lik = p.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TD_HelpUp"
	prompt.ActionText = "Help up"
	prompt.ObjectText = p.DisplayName
	prompt.HoldDuration = K.PODIZANJE_SEKUNDI + 0.2 -- server završava; prompt je samo dugme
	prompt.MaxActivationDistance = K.DOMET_PROMPTA
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = hrp

	local bb = Instance.new("BillboardGui")
	bb.Name = "TD_HelpOznaka"
	bb.Size = UDim2.fromOffset(160, 56)
	bb.StudsOffset = Vector3.new(0, 2.5, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.Adornee = hrp
	bb.Parent = gui.Parent
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = FONT
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 180, 90)
	t.TextStrokeTransparency = 0.3
	t.Text = "Help!"
	t.Parent = bb

	local o: Oznaka = { prompt = prompt, bb = bb, tekst = t, drzim = false }
	oznake[p] = o
	prompt.PromptButtonHoldBegan:Connect(function()
		o.drzim = true
		rPomoc:FireServer(Ucesnici.zaSlanje(p), true)
	end)
	prompt.PromptButtonHoldEnded:Connect(function()
		if o.drzim then
			o.drzim = false
			rPomoc:FireServer(Ucesnici.zaSlanje(p), false)
		end
	end)
end

local akum = 0
RunService.Heartbeat:Connect(function(dt)
	akum += dt
	if akum < 0.2 then
		return
	end
	akum = 0
	local mogu = jaMoguDaPomognem()
	for _, p in Ucesnici.svi() do
		local treba = p ~= ja and mogu and pao(p) and p.Character ~= nil
		local o = oznake[p]
		if treba and o and (o.prompt.Parent == nil or not o.prompt.Parent:IsDescendantOf(p.Character :: Model)) then
			ukloniOznaku(p) -- novi lik
			o = nil
		end
		if treba and not o then
			dodajOznaku(p)
		elseif not treba and o then
			ukloniOznaku(p)
		end
		local oz = oznake[p]
		if oz then
			local dize = p:GetAttribute("TD_Dize")
			if type(dize) == "number" then
				oz.tekst.Text = "Helping..."
				oz.prompt.Enabled = dize == ja.UserId
			else
				oz.tekst.Text = "Help! " .. format(preostalo(p))
				oz.prompt.Enabled = true
			end
		end
	end
	for p in oznake do
		if p.Parent == nil then
			ukloniOznaku(p)
		end
	end
end)
