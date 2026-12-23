--!strict
--[[
	PROBA BRZINE  (LocalScript "ProbaBrzine" u StarterPlayerScripts.TillDawn.UI)

	Sitno dugme "Speed" dole levo. Pritisak: ~80 s stoji se u mestu, a skripta redom gasi po jednu stvar
	(senke, detaljne jele, sitnice na tlu, sneg, svetla, obrise...), izmeri i odmah je vrati. Na kraju ispiše
	tabelu: šta najviše usporava baš ovaj telefon. Slika ekrana te tabele je rezultat.
	Sve je samo kod ovog igrača, ništa se ne čuva i ne šalje. Ponovni pritisak na dugme prekida probu.
	Vidi je samo Studio i vlasnik igre (KonfigPrikaza.BRZINA).

	Za poštenu probu: Roblox Settings > Graphics Mode = Manual, uvek isti nivo. Na Automatic Roblox sam
	menja kvalitet dok merimo, pa se razlika ne vidi u FPS-u.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Prikaz = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("KonfigPrikaza"))
local Stil = require(script.Parent:WaitForChild("Stil"))

local LP = Players.LocalPlayer
local vlasnik = game.CreatorType == Enum.CreatorType.User and game.CreatorId == LP.UserId
if not Prikaz.BRZINA or not (RunService:IsStudio() or vlasnik) then
	return
end
local PG = LP:WaitForChild("PlayerGui")

local SMIRI = 2.5 -- s posle svake promene, pre merenja
local MERI = 5 -- s merenja

------------------------------------------------------------------ šta se gasi
type Vrati = () -> ()

-- Ugasi `svojstvo` svim nađenim objektima; vraća funkciju koja vraća staro stanje.
local function ugasi(koreni: { Instance? }, klasa: string): Vrati
	local bili: { any } = {}
	for _, k in koreni do
		if k then
			for _, d in k:GetDescendants() do
				if d:IsA(klasa) and (d :: any).Enabled then
					(d :: any).Enabled = false
					table.insert(bili, d)
				end
			end
		end
	end
	return function()
		for _, d in bili do
			d.Enabled = true
		end
	end
end

local function sakrij(koren: Instance?): Vrati
	local bili: { BasePart } = {}
	if koren then
		for i, d in koren:GetDescendants() do
			-- već sakrivene (jela koju je GranjeSavija zamenila kopijom) se ne diraju
			if d:IsA("BasePart") and d.LocalTransparencyModifier == 0 then
				d.LocalTransparencyModifier = 1
				table.insert(bili, d)
			end
			if i % 5000 == 0 then
				task.wait()
			end
		end
	end
	return function()
		for i, d in bili do
			d.LocalTransparencyModifier = 0
			if i % 5000 == 0 then
				task.wait()
			end
		end
	end
end

local function atribut(o: Instance?, ime: string): Vrati
	if not o then
		return function() end
	end
	local pre = o:GetAttribute(ime)
	o:SetAttribute(ime, false)
	return function()
		o:SetAttribute(ime, pre)
	end
end

local function detalji(): Instance?
	return RS:FindFirstChild("DetaljiOkoIgraca")
end
local function savijanje(): Instance?
	local k = detalji()
	return k and k:FindFirstChild("Savijanje")
end
local function izMape(ime: string): Instance?
	local m = workspace:FindFirstChild("Mapa")
	return m and m:FindFirstChild(ime)
end
local function nista(): Vrati
	return function() end
end

local PROBE: { { ime: string, uradi: () -> Vrati } } = {
	{ ime = "Everything on", uradi = nista },
	{
		ime = "No shadows",
		uradi = function()
			local pre = Lighting.GlobalShadows
			Lighting.GlobalShadows = false
			return function()
				Lighting.GlobalShadows = pre
			end
		end,
	},
	{
		ime = "No detailed trees",
		uradi = function()
			return atribut(savijanje(), "Ukljuceno")
		end,
	},
	{
		ime = "No ground details",
		uradi = function()
			return atribut(detalji(), "Ukljuceno")
		end,
	},
	{
		ime = "No snow or smoke",
		uradi = function()
			return ugasi({ workspace }, "ParticleEmitter")
		end,
	},
	{
		ime = "No lamps",
		uradi = function()
			return ugasi({ workspace }, "Light")
		end,
	},
	{
		ime = "No outlines",
		uradi = function()
			return ugasi({ workspace, PG }, "Highlight")
		end,
	},
	{
		ime = "No screen effects",
		uradi = function()
			return ugasi({ Lighting, workspace.CurrentCamera }, "PostEffect")
		end,
	},
	{
		ime = "No ground blending",
		uradi = function()
			return sakrij(izMape("PrelaziTla"))
		end,
	},
	{
		ime = "No forest",
		uradi = function()
			local vratiSavijanje = atribut(savijanje(), "Ukljuceno")
			task.wait(1.5) -- detaljne kopije se prvo sklone
			local vratiSumu = sakrij(izMape("Objekti"))
			return function()
				vratiSumu()
				vratiSavijanje()
			end
		end,
	},
	{ ime = "Everything on (again)", uradi = nista },
}

------------------------------------------------------------------ merenje
type Red = { ime: string, fps: number, spor: number, gpu: number, cpu: number, tri: number, crt: number, senkeTri: number }

local function stat(ime: string): number
	local ok, v = pcall(function()
		return (Stats :: any)[ime]
	end)
	return if ok and type(v) == "number" then v else 0
end

local prekini = false

local function cekaj(sekundi: number)
	local kraj = os.clock() + sekundi
	while os.clock() < kraj and not prekini do
		task.wait()
	end
end

local function izmeri(ime: string): Red
	local dt: { number } = {}
	local gpu, cpu, tri, crt, senke = 0, 0, 0, 0, 0
	local kraj = os.clock() + MERI
	while os.clock() < kraj and not prekini do
		local kadar = RunService.Heartbeat:Wait()
		table.insert(dt, kadar)
		gpu += stat("RenderGPUFrameTime")
		cpu += stat("RenderCPUFrameTime")
		tri += stat("SceneTriangleCount")
		crt += stat("SceneDrawcallCount")
		senke += stat("ShadowsTriangleCount")
	end
	local n = math.max(#dt, 1)
	local zbir = 0
	for _, x in dt do
		zbir += x
	end
	table.sort(dt)
	return {
		ime = ime,
		fps = if zbir > 0 then #dt / zbir else 0,
		spor = dt[math.max(1, math.ceil(#dt * 0.95))] or 0,
		gpu = gpu / n,
		cpu = cpu / n,
		tri = tri / n,
		crt = crt / n,
		senkeTri = senke / n,
	}
end

------------------------------------------------------------------ prozor
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Brzina",
	DisplayOrder = 91,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PG) :: ScreenGui
local dugme = Stil.dugme({
	Name = "Pokreni",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 58, 1, -34),
	Size = UDim2.fromOffset(62, 32),
	Text = "Speed",
	TextSize = 16,
}, gui)
local tok = Stil.tekst({
	Name = "Tok",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 128, 1, -34),
	Size = UDim2.fromOffset(330, 32),
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Visible = false,
}, gui)
local VEL = Vector2.new(640, 370)
local panel = Stil.ploca({
	Name = "Rezultat",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(VEL.X, VEL.Y),
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
}, gui)
Stil.dodajSkalu(panel, VEL)
local zaglavlje = Stil.tekst({
	Position = UDim2.fromOffset(14, 8),
	Size = UDim2.new(1, -110, 0, 44),
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
}, panel)
local zatvori = Stil.dugme({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 10),
	Size = UDim2.fromOffset(80, 36),
	Text = "Close",
	TextSize = 16,
}, panel)
zatvori.Activated:Connect(function()
	panel.Visible = false
end)

local KOLONE = { 14, 214, 274, 346, 416, 486, 556 }
local tabela = Stil.napravi("Frame", {
	Position = UDim2.fromOffset(0, 56),
	Size = UDim2.new(1, 0, 1, -60),
	BackgroundTransparency = 1,
}, panel) :: Frame

local function redTabele(i: number, polja: { string }, istakni: boolean)
	for k, t in polja do
		Stil.tekst({
			Position = UDim2.fromOffset(KOLONE[k], (i - 1) * 24),
			Size = UDim2.fromOffset(if k == 1 then 198 else 70, 22),
			TextSize = 14,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if istakni then Stil.BOJE.fenjer else Stil.BOJE.tekst,
			Text = t,
		}, tabela)
	end
end

local function hiljade(x: number): string
	return if x >= 1e6 then ("%.2fM"):format(x / 1e6) else ("%.0fk"):format(x / 1e3)
end

local function nivoGrafike(): string
	local ok, v = pcall(function()
		return (UserSettings() :: any):GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or type(v) ~= "number" then
		return "?"
	end
	return if v == 0 then "AUTOMATIC (set Manual for a fair test)" else tostring(v)
end

local function prikazi(redovi: { Red }, fazaOd: string)
	tabela:ClearAllChildren()
	local faza = tostring(workspace:GetAttribute("TD_Runda_Faza"))
	local ekran = (workspace.CurrentCamera :: Camera).ViewportSize
	zaglavlje.Text = ("v%d   %dx%d   graphics %s\nround %s > %s   biome %s   memory %.0f MB"):format(
		game.PlaceVersion,
		ekran.X,
		ekran.Y,
		nivoGrafike(),
		fazaOd,
		faza,
		tostring(workspace:GetAttribute("TD_Runda_Biom")),
		Stats:GetTotalMemoryUsageMb()
	)
	redTabele(1, { "", "FPS", "slow ms", "GPU ms", "CPU ms", "tris", "draws" }, false)
	-- istakni probu koja najviše podigne FPS (bez dva reda "Everything on")
	local najbolji, najFps = 0, 0
	for i = 2, #redovi - 1 do
		if redovi[i].fps > najFps then
			najbolji, najFps = i, redovi[i].fps
		end
	end
	for i, r in redovi do
		redTabele(i + 1, {
			(if i == najbolji then "> " else "") .. r.ime,
			("%.0f"):format(r.fps),
			("%.1f"):format(r.spor * 1000),
			("%.1f"):format(r.gpu * 1000),
			("%.1f"):format(r.cpu * 1000),
			hiljade(r.tri + r.senkeTri),
			("%.0f"):format(r.crt),
		}, i == najbolji)
		-- isto i u konzolu (F9), za prepisivanje iz Studija
		print(
			("[Speed] %s | %.1f fps | slow %.1f ms | gpu %.2f ms | cpu %.2f ms | tris %.0f | shadow tris %.0f | draws %.0f"):format(
				r.ime, r.fps, r.spor * 1000, r.gpu * 1000, r.cpu * 1000, r.tri, r.senkeTri, r.crt
			)
		)
	end
	panel.Visible = true
end

------------------------------------------------------------------ tok
local radi = false

local function proba()
	local redovi: { Red } = {}
	local fazaOd = tostring(workspace:GetAttribute("TD_Runda_Faza"))
	for i, p in PROBE do
		if prekini then
			break
		end
		tok.Text = ("%d/%d  %s. Stand still."):format(i, #PROBE, p.ime)
		local ok, vrati = pcall(p.uradi)
		if not ok then
			warn("[ProbaBrzine] " .. p.ime .. ": " .. tostring(vrati))
			continue
		end
		cekaj(SMIRI)
		local r = izmeri(p.ime)
		vrati()
		if not prekini then
			table.insert(redovi, r)
		end
	end
	if not prekini and #redovi > 0 then
		prikazi(redovi, fazaOd)
	end
end

dugme.Activated:Connect(function()
	if radi then
		prekini = true
		return
	end
	radi, prekini = true, false
	panel.Visible = false
	tok.Visible = true
	dugme.Text = "Stop"
	local ok, greska = pcall(proba)
	if not ok then
		warn("[ProbaBrzine] " .. tostring(greska))
	end
	tok.Visible = false
	dugme.Text = "Speed"
	radi = false
end)
