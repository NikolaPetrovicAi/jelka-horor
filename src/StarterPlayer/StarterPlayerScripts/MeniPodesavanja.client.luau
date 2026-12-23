--[[
	MENI PODEŠAVANJA  (LocalScript "MeniPodesavanja" u StarterPlayer.StarterPlayerScripts)

	Za sve igrače (tekst na engleskom):
	  - dugme "Settings" gore desno -> View Bobbing 0–100% (podrazumevano 70%), Camera Effects,
	    Reduce Screen Shake i Skip Animation On/Off (poslednja dva za otvaranje jela), Music i Sounds 0–100%
	  - izbor se upisuje u atribute LocalPlayer-a (ViewBobbing, CameraEffects, TD_ManjeTresenja, TD_PreskociAnimaciju, TD_GlasMuzike, TD_GlasZvuka) i šalje serveru da ga sačuva

	PRIVREMENO (samo u Studiju ili za vlasnika igre): panel "Tuning" sa klizačima za fino podešavanje
	ljuljanja uživo (menja tabelu Podesavanja u memoriji). Dugme "Print values" ispiše vrednosti u
	Output, da ih prepišemo u modul Podesavanja. Panel se otvara dugmetom "Tuning" ili tasterom F7.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")

local Kretanje = RS:WaitForChild("Kretanje")
local P = require(Kretanje:WaitForChild("Podesavanja"))
local Prikaz = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("KonfigPrikaza"))
local LP = Players.LocalPlayer

local BOJA_POZ = Color3.fromRGB(18, 22, 26)
local BOJA_TEKST = Color3.fromRGB(228, 232, 236)
local BOJA_AKCENT = Color3.fromRGB(205, 220, 230)

------------------------------------------------------------------ čuvanje
local sacuvaj = nil
task.spawn(function()
	sacuvaj = Kretanje:WaitForChild("SacuvajPodesavanja", 30)
end)
local poslednjeSlanje = 0
local naCekanju = false
local function posalji()
	if naCekanju then
		return
	end
	naCekanju = true
	-- najviše jednom u 2 s (klizač šalje mnogo promena)
	task.delay(math.max(0, poslednjeSlanje + 2 - os.clock()), function()
		naCekanju = false
		poslednjeSlanje = os.clock()
		if sacuvaj then
			sacuvaj:FireServer(LP:GetAttribute("ViewBobbing"), LP:GetAttribute("CameraEffects"),
				LP:GetAttribute("TD_ManjeTresenja") == true, LP:GetAttribute("TD_PreskociAnimaciju") == true,
				LP:GetAttribute("TD_GlasMuzike"), LP:GetAttribute("TD_GlasZvuka"))
		end
	end)
end

if LP:GetAttribute("ViewBobbing") == nil then
	LP:SetAttribute("ViewBobbing", math.floor(P.ViewBobbingPodrazumevano * 100 + 0.5))
end
if LP:GetAttribute("CameraEffects") == nil then
	LP:SetAttribute("CameraEffects", true)
end

------------------------------------------------------------------ UI pomoćne
local function napravi(klasa, osobine, roditelj)
	local o = Instance.new(klasa)
	for k, v in pairs(osobine) do
		o[k] = v
	end
	o.Parent = roditelj
	return o
end

local function ugao(o, r)
	napravi("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
end

local function tekst(roditelj, t, velicina)
	return napravi("TextLabel", {
		BackgroundTransparency = 1,
		Text = t,
		Font = Enum.Font.GothamMedium,
		TextSize = velicina or 16,
		TextColor3 = BOJA_TEKST,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, roditelj)
end

local function dugme(roditelj, t)
	local b = napravi("TextButton", {
		BackgroundColor3 = Color3.fromRGB(40, 46, 52),
		BackgroundTransparency = 0.1,
		Text = t,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = BOJA_TEKST,
		AutoButtonColor = true,
	}, roditelj)
	ugao(b, 8)
	return b
end

-- klizač: vraća okvir; naPromenu(v) zove se sa vrednošću u [min,max]
local function klizac(roditelj, naziv, min, max, pocetna, korak, format, naPromenu)
	local red = napravi("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52) }, roditelj)
	local lbl = tekst(red, naziv, 15)
	lbl.Size = UDim2.new(0.7, 0, 0, 20)
	local vr = tekst(red, "", 15)
	vr.Size = UDim2.new(0.3, 0, 0, 20)
	vr.Position = UDim2.new(0.7, 0, 0, 0)
	vr.TextXAlignment = Enum.TextXAlignment.Right
	local traka = napravi("Frame", {
		BackgroundColor3 = Color3.fromRGB(55, 62, 70),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 30),
		Size = UDim2.new(1, 0, 0, 10),
	}, red)
	ugao(traka, 5)
	local puno = napravi("Frame", { BackgroundColor3 = BOJA_AKCENT, BorderSizePixel = 0 }, traka)
	ugao(puno, 5)
	local rucka = napravi("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(0, 22, 0, 22),
		Position = UDim2.new(0, 0, 0.5, 0),
	}, traka)
	ugao(rucka, 11)
	-- veća nevidljiva površina za prst
	local hvat = napravi("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.new(0, 0, 0, 18),
	}, red)

	local vrednost = pocetna
	local function prikazi()
		local a = (vrednost - min) / (max - min)
		puno.Size = UDim2.new(a, 0, 1, 0)
		rucka.Position = UDim2.new(a, 0, 0.5, 0)
		vr.Text = string.format(format, vrednost)
	end
	local function postavi(xEkran)
		local a = math.clamp((xEkran - traka.AbsolutePosition.X) / math.max(traka.AbsoluteSize.X, 1), 0, 1)
		local v = min + (max - min) * a
		v = math.floor(v / korak + 0.5) * korak
		if v ~= vrednost then
			vrednost = v
			prikazi()
			naPromenu(v)
		end
	end
	local vuce = nil
	hvat.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			vuce = inp
			postavi(inp.Position.X)
		end
	end)
	UIS.InputChanged:Connect(function(inp)
		if vuce and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp == vuce) then
			postavi(inp.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(inp)
		if inp == vuce or inp.UserInputType == Enum.UserInputType.MouseButton1 then
			vuce = nil
		end
	end)
	prikazi()
	return red
end

------------------------------------------------------------------ meni za igrače
local gui = napravi("ScreenGui", { Name = "MeniPodesavanja", ResetOnSpawn = false, DisplayOrder = 20 }, nil)

local otvori = dugme(gui, "Settings")
otvori.AnchorPoint = Vector2.new(1, 0)
otvori.Position = UDim2.new(1, -12, 0, 12)
otvori.Size = UDim2.new(0, 110, 0, 40)

local panel = napravi("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 360, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = BOJA_POZ,
	BackgroundTransparency = 0.08,
	Visible = false,
}, gui)
ugao(panel, 12)
napravi("UIPadding", {
	PaddingLeft = UDim.new(0, 18),
	PaddingRight = UDim.new(0, 18),
	PaddingTop = UDim.new(0, 14),
	PaddingBottom = UDim.new(0, 14),
}, panel)
napravi("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
local naslov = tekst(panel, "Settings", 20)
naslov.Font = Enum.Font.GothamBold
naslov.Size = UDim2.new(1, 0, 0, 26)
naslov.LayoutOrder = 1

local vbRed = klizac(panel, "View Bobbing", 0, 100, LP:GetAttribute("ViewBobbing") or 70, 5, "%d%%", function(v)
	LP:SetAttribute("ViewBobbing", v)
	posalji()
end)
vbRed.LayoutOrder = 2
vbRed.Visible = Prikaz.PODESAVANJE_KAMERE

-- red "naziv + On/Off"; vrednost živi u atributu igrača
local function prekidac(naziv, atribut, podrazumevano, red)
	local r = napravi("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = red }, panel)
	r.Visible = atribut ~= "CameraEffects" or Prikaz.PODESAVANJE_KAMERE
	local lbl = tekst(r, naziv, 15)
	lbl.Size = UDim2.new(0.7, 0, 1, 0)
	local d = dugme(r, "")
	d.AnchorPoint = Vector2.new(1, 0.5)
	d.Position = UDim2.new(1, 0, 0.5, 0)
	d.Size = UDim2.new(0, 90, 0, 36)
	local function ukljuceno()
		local v = LP:GetAttribute(atribut)
		if v == nil then
			return podrazumevano
		end
		return v == true
	end
	local function prikazi()
		d.Text = ukljuceno() and "On" or "Off"
	end
	prikazi()
	LP:GetAttributeChangedSignal(atribut):Connect(prikazi)
	d.Activated:Connect(function()
		LP:SetAttribute(atribut, not ukljuceno())
		posalji()
	end)
end
prekidac("Camera Effects", "CameraEffects", true, 3)
prekidac("Reduce Screen Shake", "TD_ManjeTresenja", false, 5)
prekidac("Skip Animation (tree opening)", "TD_PreskociAnimaciju", false, 6)

-- glasnoća (primenjuje je TillDawn/Zvuk); bez atributa = 100%
local function glasnoca(naziv, atribut, red)
	local r = nil
	local function napraviKlizac()
		if r then
			r:Destroy()
		end
		r = klizac(panel, naziv, 0, 100, LP:GetAttribute(atribut) or 100, 5, "%d%%", function(v)
			LP:SetAttribute(atribut, v)
			posalji()
		end)
		r.LayoutOrder = red
	end
	napraviKlizac()
	-- server je učitao sačuvano
	LP:GetAttributeChangedSignal(atribut):Connect(function()
		if not panel.Visible then
			napraviKlizac()
		end
	end)
end
glasnoca("Music", "TD_GlasMuzike", 7)
glasnoca("Sounds", "TD_GlasZvuka", 8)

local opis = tekst(panel, "Run field of view and landing shake.", 13)
opis.Size = UDim2.new(1, 0, 0, 16)
opis.TextColor3 = Color3.fromRGB(160, 168, 176)
opis.LayoutOrder = 4
opis.Visible = Prikaz.PODESAVANJE_KAMERE

local zatvori = dugme(panel, "Close")
zatvori.Size = UDim2.new(1, 0, 0, 40)
zatvori.LayoutOrder = 9
zatvori.Modal = true -- u prvom licu oslobodi miš dok je prozor otvoren

otvori.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
zatvori.Activated:Connect(function()
	panel.Visible = false
end)

-- server je učitao sačuvano: osveži prikaz klizača
LP:GetAttributeChangedSignal("ViewBobbing"):Connect(function()
	local v = LP:GetAttribute("ViewBobbing")
	if typeof(v) == "number" and not panel.Visible and vbRed.Parent then
		local stari = vbRed.LayoutOrder
		vbRed:Destroy()
		vbRed = klizac(panel, "View Bobbing", 0, 100, v, 5, "%d%%", function(nv)
			LP:SetAttribute("ViewBobbing", nv)
			posalji()
		end)
		vbRed.LayoutOrder = stari
		vbRed.Visible = Prikaz.PODESAVANJE_KAMERE
	end
end)

gui.Parent = LP:WaitForChild("PlayerGui")

------------------------------------------------------------------ PRIVREMENI panel za fino podešavanje
local vlasnik = RunService:IsStudio()
	or (game.CreatorType == Enum.CreatorType.User and LP.UserId == game.CreatorId)
if not vlasnik or not Prikaz.PODESAVANJE_KAMERE then
	return
end

local STAVKE = {
	-- { ključ u Podesavanja, naziv (engleski), min, max, korak, format }
	{ "Jacina", "Overall strength", 0, 2, 0.05, "%.2f" },
	{ "DoleHod", "Step dip (walk)", 0, 0.6, 0.01, "%.2f" },
	{ "DoleTrk", "Step dip (run)", 0, 0.8, 0.01, "%.2f" },
	{ "DoleOpruga", "Dip sharpness", 4, 30, 0.5, "%.1f" },
	{ "DoleGranica", "Max step dip (limit)", 0.05, 0.8, 0.01, "%.2f" },
	{ "KameraNajnize", "Max total dip (limit)", 0.1, 1.2, 0.01, "%.2f" },
	{ "TalasGore", "Smooth wave share", 0, 1, 0.05, "%.2f" },
	{ "BocnoHod", "Side sway (walk)", 0, 0.3, 0.01, "%.2f" },
	{ "BocnoTrk", "Side sway (run)", 0, 0.4, 0.01, "%.2f" },
	{ "RollMax_deg", "Roll max (walk)", 0, 6, 0.1, "%.1f" },
	{ "RollMaxTrk_deg", "Roll max (run)", 0, 8, 0.1, "%.1f" },
	{ "RollSkretanje", "Roll per turn", 0, 0.05, 0.001, "%.3f" },
	{ "DoskokMax", "Landing dip max", 0, 2, 0.05, "%.2f" },
	{ "Disanje", "Breathing (rest)", 0, 0.1, 0.005, "%.3f" },
	{ "DisanjeUmor", "Breathing (tired)", 0, 0.2, 0.005, "%.3f" },
	{ "FovTrk", "Run FOV +deg", 0, 15, 0.5, "%.1f" },
	{ "KorakHod", "Step length (walk)", 3, 9, 0.1, "%.1f" },
	{ "KorakTrk", "Step length (run)", 4, 11, 0.1, "%.1f" },
	{ "BrzinaHod", "Walk speed", 8, 20, 0.5, "%.1f" },
	{ "BrzinaTrk", "Run speed", 12, 30, 0.5, "%.1f" },
	{ "TrosenjeTrk", "Stamina drain /s", 0, 40, 1, "%d" },
}

local tGui = napravi("ScreenGui", { Name = "Kretanje_Tuning", ResetOnSpawn = false, DisplayOrder = 30 }, nil)
local tDugme = dugme(tGui, "Tuning")
tDugme.AnchorPoint = Vector2.new(1, 0)
tDugme.Position = UDim2.new(1, -130, 0, 12)
tDugme.Size = UDim2.new(0, 100, 0, 40)

local tPanel = napravi("ScrollingFrame", {
	Position = UDim2.new(0, 12, 0, 60),
	Size = UDim2.new(0, 340, 1, -120),
	BackgroundColor3 = BOJA_POZ,
	BackgroundTransparency = 0.15,
	ScrollBarThickness = 8,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	Visible = false,
}, tGui)
ugao(tPanel, 10)
napravi("UIPadding", {
	PaddingLeft = UDim.new(0, 14),
	PaddingRight = UDim.new(0, 18),
	PaddingTop = UDim.new(0, 10),
	PaddingBottom = UDim.new(0, 10),
}, tPanel)
napravi("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tPanel)
local tNaslov = tekst(tPanel, "Tuning (Studio only)", 17)
tNaslov.Font = Enum.Font.GothamBold
tNaslov.Size = UDim2.new(1, 0, 0, 24)

for i, s in ipairs(STAVKE) do
	local kljuc = s[1]
	local red = klizac(tPanel, s[2], s[3], s[4], P[kljuc], s[5], s[6], function(v)
		P[kljuc] = v
	end)
	red.LayoutOrder = i + 1
end

-- telo u prvom licu (ReplicatedStorage.Telo.TeloPodesavanja)
local TP = require(RS:WaitForChild("Telo"):WaitForChild("TeloPodesavanja"))
local naprRed = klizac(tPanel, "1st person camera forward", 0, 1.5, -TP.PRVO_LICE_POMAK.Z, 0.05, "%.2f", function(v)
	TP.PRVO_LICE_POMAK = Vector3.new(0, 0, -v)
end)
naprRed.LayoutOrder = 99

local stampaj = dugme(tPanel, "Print values")
stampaj.Size = UDim2.new(1, 0, 0, 38)
stampaj.LayoutOrder = 100
stampaj.Activated:Connect(function()
	local linije = { "-- Kretanje.Podesavanja (copy):" }
	for _, s in ipairs(STAVKE) do
		table.insert(linije, string.format("P.%s = %s", s[1], tostring(P[s[1]])))
	end
	table.insert(linije, "-- Telo.TeloPodesavanja (copy):")
	table.insert(linije, string.format("P.PRVO_LICE_POMAK = Vector3.new(0, 0, %.2f)", TP.PRVO_LICE_POMAK.Z))
	print(table.concat(linije, "\n"))
end)

tDugme.Activated:Connect(function()
	tPanel.Visible = not tPanel.Visible
end)
UIS.InputBegan:Connect(function(inp, obradjeno)
	if not obradjeno and inp.KeyCode == Enum.KeyCode.F7 then
		tPanel.Visible = not tPanel.Visible
	end
end)

tGui.Parent = LP:WaitForChild("PlayerGui")
