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
local Stil = require(script.Parent:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("Stil"))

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
	return Stil.slovo(t, { 0, 0, 0, 0 }, velicina or 21, roditelj, { TextXAlignment = Enum.TextXAlignment.Left })
end

local function dugme(roditelj, t, ploca, visina)
	return Stil.dugmePloca(ploca or "pl_koza", visina or 40, {}, t, 21, roditelj)
end

-- klizač: vraća okvir; naPromenu(v) zove se sa vrednošću u [min,max]
local function klizac(roditelj, naziv, min, max, pocetna, korak, format, naPromenu)
	local red = napravi("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 58) }, roditelj)
	local lbl = tekst(red, naziv)
	lbl.Size = UDim2.new(0.7, 0, 0, 26)
	local vr = tekst(red, "")
	vr.Size = UDim2.new(0.3, 0, 0, 26)
	vr.Position = UDim2.new(0.7, 0, 0, 0)
	vr.TextXAlignment = Enum.TextXAlignment.Right
	vr.TextColor3 = Stil.BOJE.zlato
	local traka = Stil.plocaSlika("pl_tamna", 20, {
		Position = UDim2.new(0, 0, 0, 32),
		Size = UDim2.new(1, 0, 0, 20),
	}, red)
	local puno = napravi("Frame", {
		BackgroundColor3 = Stil.BOJE.fenjer,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 6, 0.5, -3),
	}, traka)
	ugao(puno, 3)
	local rucka = Stil.slika("pl_dugme", { 0, 0, 34, 34 }, traka, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 })
	-- veća nevidljiva površina za prst
	local hvat = napravi("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.new(0, 0, 0, 24),
		ZIndex = 3,
	}, red)

	local vrednost = pocetna
	local function prikazi()
		local a = (vrednost - min) / (max - min)
		puno.Size = UDim2.new(a, -12 * a, 0, 6)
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

local otvori = dugme(gui, "Settings", "pl_koza", 42)
otvori.AnchorPoint = Vector2.new(1, 0)
otvori.Position = UDim2.new(1, -12, 0, 10)
otvori.Size = if Stil.telefon() then UDim2.new(0, 92, 0, 38) else UDim2.new(0, 116, 0, 42)
Stil.dodajSkalu(otvori)

-- drvena tabla sa okovanim uglovima, naslov na dasci iznad, zatvaranje = crveni pečat
local PROZOR = Vector2.new(620, 440)
local prozor = napravi("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.fromOffset(PROZOR.X, PROZOR.Y),
	BackgroundTransparency = 1,
	Active = true,
	Visible = false,
}, gui)
Stil.dodajSkalu(prozor, PROZOR)
-- providna podloga preko celog ekrana (i preko gornje trake): klik pored prozora ga zatvara
local pored = napravi("Frame", {
	Name = "Pored",
	Position = UDim2.fromOffset(-200, -200),
	Size = UDim2.new(1, 400, 1, 400),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = -1,
}, gui)
Stil.klikPored(pored, prozor, function()
	prozor.Visible = false
end)
prozor:GetPropertyChangedSignal("Visible"):Connect(function()
	pored.Visible = prozor.Visible
end)
-- na niskom ekranu (telefon) prozor ide preko cele visine, i ispod gornje Roblox trake, da se ne odseče dole
local function namestiVisinu()
	local traka = game:GetService("GuiService"):GetGuiInset().Y
	local nizak = prozor.AbsoluteSize.Y > gui.AbsoluteSize.Y - 8
	prozor.Position = UDim2.new(0.5, 0, 0.5, if nizak then -math.floor(traka / 2) else 0)
end
prozor:GetPropertyChangedSignal("AbsoluteSize"):Connect(namestiVisinu)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(namestiVisinu)
namestiVisinu()
Stil.slika("pl_tabla", { 0, 50, 620, 390 }, prozor, { Active = true })
Stil.slika("natpis", { 160, 0, 300, 78 }, prozor, { ZIndex = 2 })
Stil.slovo("Settings", { 180, 27, 260, 38 }, 32, prozor, { ZIndex = 3 })
local panel = napravi("ScrollingFrame", {
	Position = UDim2.fromOffset(58, 96),
	Size = UDim2.fromOffset(504, 304),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 2,
}, prozor)
napravi("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 20), PaddingTop = UDim.new(0, 4) }, panel)
napravi("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

local vbRed = klizac(panel, "View Bobbing", 0, 100, LP:GetAttribute("ViewBobbing") or 70, 5, "%d%%", function(v)
	LP:SetAttribute("ViewBobbing", v)
	posalji()
end)
vbRed.LayoutOrder = 2
vbRed.Visible = Prikaz.PODESAVANJE_KAMERE

-- red "naziv + On/Off"; vrednost živi u atributu igrača
local function prekidac(naziv, atribut, podrazumevano, red)
	local r = napravi("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = red }, panel)
	r.Visible = atribut ~= "CameraEffects" or Prikaz.PODESAVANJE_KAMERE
	local lbl = tekst(r, naziv)
	lbl.Size = UDim2.new(0.7, 0, 1, 0)
	local d = dugme(r, "")
	d.AnchorPoint = Vector2.new(1, 0.5)
	d.Position = UDim2.new(1, 0, 0.5, 0)
	d.Size = UDim2.new(0, 100, 0, 40)
	local function ukljuceno()
		local v = LP:GetAttribute(atribut)
		if v == nil then
			return podrazumevano
		end
		return v == true
	end
	local function prikazi()
		Stil.natpisDugmeta(d).Text = ukljuceno() and "On" or "Off"
		Stil.obuci(d, ukljuceno() and "pl_zelena" or "pl_koza", 40)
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
prekidac("Skip tree opening animation", "TD_PreskociAnimaciju", false, 6)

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
		if not prozor.Visible then
			napraviKlizac()
		end
	end)
end
glasnoca("Music", "TD_GlasMuzike", 7)
glasnoca("Sounds", "TD_GlasZvuka", 8)

local opis = tekst(panel, "Run field of view and landing shake.", 16)
opis.Size = UDim2.new(1, 0, 0, 16)
opis.TextColor3 = Color3.fromRGB(160, 168, 176)
opis.LayoutOrder = 4
opis.Visible = Prikaz.PODESAVANJE_KAMERE

local zatvori = Stil.dugmeSlika("pecat", { 566, 34, 62, 62 }, "", 1, prozor)
zatvori.ZIndex = 4
zatvori.Modal = true -- u prvom licu oslobodi miš dok je prozor otvoren

otvori.Activated:Connect(function()
	prozor.Visible = not prozor.Visible
end)
zatvori.Activated:Connect(function()
	prozor.Visible = false
end)

-- server je učitao sačuvano: osveži prikaz klizača
LP:GetAttributeChangedSignal("ViewBobbing"):Connect(function()
	local v = LP:GetAttribute("ViewBobbing")
	if typeof(v) == "number" and not prozor.Visible and vbRed.Parent then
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
local tNaslov = tekst(tPanel, "Tuning (Studio only)")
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
