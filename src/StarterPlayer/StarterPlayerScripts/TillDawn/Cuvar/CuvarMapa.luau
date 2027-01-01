--!strict
--[[
	CUVAR MAPA  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Mapa bioma za juriš (Nikola 27.12.): čuvar je otvori, dodirne mesto i server ga povede tamo (Jurnjava).
	Na mapi su on sam (strelica = kuda gleda) i ono što je čuo: pucanje jele i trag kao krugovi, zvuci kao mrlje.
	Tragača na mapi NEMA; pokazuje samo ono što je čuvar već čuo.
	Mini mapa (Nikola 1.1.) je uvek na ekranu: računar dole levo, na dodir gore levo. Klik ili dodir je poveća
	(i M, strelica gore na gamepadu; u prvom licu je miš zaključan, pa tamo samo taster).
	Kad čuvar nešto oseti (Trag, Pucanje), na njoj pulsira mesto, a okvir svetli crveno dok se mapa ne otvori
	ili dok ne prođe MAPA.ALARM sekundi. Obični zvuci su samo mrlje, bez crvenog okvira.
	Slika: SlikeUI "Mapa_<biom>" (alati/mapa_cuvara.py). Preslikavanje: CuvarLogika.naMapu / saMape.

	Mapa.ukljuci() / iskljuci()        postao / prestao da bude čuvar
	Mapa.otvorena() -> boolean         dok je otvorena, klik ne hvata
	Mapa.zatvori()
	Mapa.znak(vrsta, pozicija)         "Pucanje" | "Trag" | "Zvuk"
	Mapa.kadar(dt)                     zove Cuvar.client svaki kadar
]]

local CAS = game:GetService("ContextActionService")
local GamepadService = game:GetService("GamepadService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local L = require(TD:WaitForChild("Cuvar"):WaitForChild("CuvarLogika"))
local KR = require(TD:WaitForChild("Runda"):WaitForChild("KonfigRunde"))
local RL = require(TD:WaitForChild("Runda"):WaitForChild("RundaLogika"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local igrac = Players.LocalPlayer
local AKCIJA = "TD_CuvarMapa"

local MAPA = Vector2.new(760, 441) -- isti odnos kao slika 1024x594
local PROZOR = Vector2.new(MAPA.X + 20, MAPA.Y + 62)
local CRVENA = Color3.fromRGB(165, 36, 24)
local ZVUK = Color3.fromRGB(40, 70, 120)
local KOZA = Color3.fromRGB(58, 38, 26) -- okvir mini mape dok je mirno
local ALARM_BOJA = Color3.fromRGB(255, 52, 34)
local ALARM_TEKST: { [string]: string } = { Trag = "You sense someone!", Pucanje = "A tree cracked!" }
local naDodir = Stil.telefon() or (UIS.TouchEnabled and not UIS.KeyboardEnabled)
local MINI_X = if Stil.telefon() then 200 else 230
local MINI = Vector2.new(MINI_X, math.floor(MINI_X * MAPA.Y / MAPA.X))

local S = {}

------------------------------------------------------------------ stanje
local radi = false
local otvorenaMapa = false
local cekaDo = 0 -- posle klika čeka odgovor servera
type Krug = { f: Frame, rub: UIStroke, r: number } -- širi se iz mesta
type Znak = { vrsta: string, poz: Vector3, od: number, slika: Frame, rub: UIStroke, mini: Frame, krugovi: { Krug } }
local znaci: { Znak } = {}

local function spremnoZa(): number
	local v = igrac:GetAttribute("TD_JuriSpremno")
	return if type(v) == "number" then math.max(0, v - workspace:GetServerTimeNow()) else 0
end

local function koren(): BasePart?
	local lik = igrac.Character
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function mojBiom(): string
	local b = RK.biom()
	local k = koren()
	if (igrac:GetAttribute("TD_Proba") == true or not KR.OSE[b]) and k then
		return L.osaBioma(k.Position.X, k.Position.Z, KR.OSE)
	end
	return b
end

------------------------------------------------------------------ crtež
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_CuvarMapa",
	ResetOnSpawn = false,
	DisplayOrder = 12, -- iznad dugmadi i HUD-a
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
}, igrac:WaitForChild("PlayerGui")) :: ScreenGui

local prozor = Stil.napravi("Frame", {
	Name = "Prozor",
	AnchorPoint = Vector2.new(0.5, 1), -- uz dno: sat runde gore mora da se vidi i dok je mapa otvorena
	Position = UDim2.new(0.5, 0, 1, -6),
	Size = UDim2.fromOffset(PROZOR.X, PROZOR.Y),
	BackgroundTransparency = 1,
	Visible = false,
}, gui) :: Frame
Stil.skalaProzora(prozor, PROZOR + Vector2.new(0, 50)) -- 50: mesto za sat

-- Računar: otvorena mapa ne sme preko tegle powerupa i slova Q (Nikola 28.12.). Tegla raste sa
-- ekranom, pa se njeno mesto računa: 26 px od ivice + tegla 150 i taster 40 levo od nje (PowerupTegla).
local function namestiPoredTegle()
	local tegla = if Stil.telefon() then 0 else 26 + (150 + 40) * 0.78 * Stil.faktor() + 12
	if tegla == 0 then
		return
	end
	local ekran = gui.AbsoluteSize.X
	local pola = PROZOR.X * (prozor:FindFirstChildOfClass("UIScale") :: UIScale).Scale / 2
	-- mapa ostaje u sredini ako staje, inače se pomeri levo (najviše do leve ivice)
	prozor.Position = UDim2.new(0, math.max(pola + 6, math.min(ekran / 2, ekran - tegla - pola)), 1, -6)
end
Stil.Promenjeno:Connect(namestiPoredTegle)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(namestiPoredTegle)
namestiPoredTegle()

local naslov = Stil.plocaSlika("pl_tamna", 48, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(560, 48),
}, prozor)
local naslovTekst = Stil.slovo("", { 20, 5, 520, 36 }, 22, naslov)

local mapa = Stil.napravi("ImageButton", {
	Name = "Slika",
	Position = UDim2.fromOffset(10, 56),
	Size = UDim2.fromOffset(MAPA.X, MAPA.Y),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Modal = true, -- u prvom licu oslobodi miš
}, prozor) :: ImageButton
local mapaSkala = Stil.napravi("UIScale", {}, mapa) :: UIScale

-- čuvar na mapi: tačka i crtica ka kojoj gleda (okreće se oko sredine)
local function napraviJa(roditelj: Instance, r: number): (Frame, Frame)
	local ja = Stil.napravi("Frame", {
		Name = "Ja",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(r, r),
		BackgroundColor3 = Color3.fromRGB(20, 14, 12),
		ZIndex = 5,
	}, roditelj) :: Frame
	Stil.uglovi(ja, UDim.new(1, 0))
	Stil.napravi("UIStroke", { Color = Color3.fromRGB(245, 232, 205), Thickness = 2 }, ja)
	local pogled = Stil.napravi("Frame", {
		Name = "Pogled",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(r * 0.38, r * 3),
		BackgroundTransparency = 1,
		ZIndex = 4,
	}, ja) :: Frame
	Stil.napravi("Frame", {
		Size = UDim2.new(1, 0, 0.5, -r * 0.38),
		BackgroundColor3 = Color3.fromRGB(20, 14, 12),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, pogled)
	return ja, pogled
end
local ja, pogled = napraviJa(mapa, 16)

local nisan = Stil.napravi("Frame", { -- gde će stići
	Name = "Nisan",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(30, 30),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 6,
}, mapa) :: Frame
Stil.uglovi(nisan, UDim.new(1, 0))
Stil.napravi("UIStroke", { Color = CRVENA, Thickness = 4 }, nisan)

------------------------------------------------------------------ mini mapa
local mini = Stil.napravi("Frame", {
	Name = "Mini",
	AnchorPoint = if naDodir then Vector2.zero else Vector2.new(0, 1),
	Position = UDim2.new(0, 20, 1, -20),
	Size = UDim2.fromOffset(MINI.X, MINI.Y),
	BackgroundTransparency = 1,
	Visible = false,
}, gui) :: Frame
Stil.dodajSkalu(mini)
-- Na dodir je levi donji ugao za palac, pa stoji gore levo, ispod novčića (Hud "Pare": 66 px od vrha, pa njegova visina).
if naDodir then
	local function namestiMini()
		mini.Position = UDim2.fromOffset(14, 74 + (if Stil.telefon() then 60 else 80) * Stil.faktor())
	end
	namestiMini()
	Stil.Promenjeno:Connect(namestiMini)
end
-- alarm: crveni okviri koji se šire od mape ka spolja (meki sjaj se u crnoj šumi nije video, proba 1.1.)
local ALARM_SIRI = 46
local alarmOkviri: { { f: Frame, rub: UIStroke } } = {}
for i = 1, 2 do
	local f = Stil.napravi("Frame", {
		Name = "Alarm" .. i,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
	}, mini) :: Frame
	Stil.uglovi(f, UDim.new(0, 12))
	alarmOkviri[i] = { f = f, rub = Stil.napravi("UIStroke", { Color = ALARM_BOJA, Thickness = 5 }, f) :: UIStroke }
end
local miniSlika = Stil.napravi("ImageButton", {
	Name = "Slika",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	ZIndex = 2,
}, mini) :: ImageButton
Stil.uglovi(miniSlika, UDim.new(0, 8))
local miniRub = Stil.napravi("UIStroke", { Color = KOZA, Thickness = 3 }, miniSlika) :: UIStroke
local miniSkala = Stil.napravi("UIScale", {}, miniSlika) :: UIScale
local miniJa, miniPogled = napraviJa(miniSlika, 9)
local miniTekst = Stil.cist("", { 0, if naDodir then MINI.Y + 6 else -32, MINI.X, 26 }, 19, mini, { ZIndex = 3 })

local alarmOd, alarmVrsta = -math.huge, ""
local function pokreniAlarm(vrsta: string)
	alarmOd, alarmVrsta = os.clock(), vrsta
	miniSkala.Scale = 1.18
	TweenService:Create(miniSkala, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

------------------------------------------------------------------ znaci
local function mesto(o: GuiObject, poz: Vector3)
	local u, v = L.naMapu(KR.OSE[mojBiom()], poz.X, poz.Z, K.MAPA)
	o.Position = UDim2.fromScale(math.clamp(u, 0.02, 0.98), math.clamp(v, 0.02, 0.98))
end

local function skloni(i: number)
	znaci[i].slika:Destroy()
	znaci[i].mini:Destroy()
	table.remove(znaci, i)
end

local function tacka(vrsta: string, r: number, boja: Color3, debljina: number, roditelj: Instance): (Frame, UIStroke)
	local f = Stil.napravi("Frame", {
		Name = vrsta,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(r, r),
		BackgroundColor3 = boja,
		ZIndex = 3,
	}, roditelj) :: Frame
	Stil.uglovi(f, UDim.new(1, 0))
	return f, Stil.napravi("UIStroke", { Color = boja, Thickness = debljina }, f) :: UIStroke
end

local function napraviKrug(r: number, roditelj: Instance): Krug
	local f, rub = tacka("Krug", r, ALARM_BOJA, 3, roditelj)
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(0.5, 0.5)
	return { f = f, rub = rub, r = r }
end

function S.znak(vrsta: string, poz: Vector3)
	if not radi then
		return
	end
	if vrsta == "Zvuk" then
		local prvi, n = 0, 0
		for i, z in znaci do
			if z.vrsta == "Zvuk" then
				if (z.poz - poz).Magnitude < 25 then
					z.poz, z.od = poz, os.clock() -- isti trkač: jedna mrlja koja se pomera
					return
				end
				n += 1
				prvi = if prvi == 0 then i else prvi
			end
		end
		if n >= K.MAPA.ZVUKOVA then
			skloni(prvi)
		end
	end
	local zvuk = vrsta == "Zvuk"
	local r = if zvuk then 14 else math.max(24, 2 * K.ZNAK_POLUPRECNIK[vrsta] / (2 * K.MAPA.POLA) * MAPA.X)
	local f, rub = tacka(vrsta, r, if zvuk then ZVUK else CRVENA, if zvuk then 1 else 3, mapa)
	local m, mRub = tacka(vrsta, if zvuk then 6 else 13, if zvuk then ZVUK else ALARM_BOJA, if zvuk then 0 else 2, miniSlika)
	mRub.Color = KOZA
	local krugovi: { Krug } = {}
	if zvuk then
		mRub.Enabled = false
	else
		m.ZIndex = 4
		krugovi = { napraviKrug(54, m), napraviKrug(r * 2, f) }
		pokreniAlarm(vrsta)
	end
	table.insert(znaci, { vrsta = vrsta, poz = poz, od = os.clock(), slika = f, rub = rub, mini = m, krugovi = krugovi })
end

------------------------------------------------------------------ otvaranje
function S.otvorena(): boolean
	return otvorenaMapa
end

local function kursor(da: boolean)
	if string.sub(UIS:GetLastInputType().Name, 1, 7) == "Gamepad" or not da then
		pcall(function()
			if da then
				GamepadService:EnableGamepadCursor(mapa)
			else
				GamepadService:DisableGamepadCursor()
			end
		end)
	end
end

function S.zatvori()
	if not otvorenaMapa then
		return
	end
	otvorenaMapa = false
	prozor.Visible = false
	kursor(false)
end

local function smeSad(): boolean
	local lik = igrac.Character
	return radi and lik ~= nil and lik:GetAttribute("TD_Juri") ~= true
end

local function otvori()
	if not smeSad() then
		return
	end
	otvorenaMapa = true
	nisan.Visible = false
	cekaDo = 0
	alarmOd = -math.huge -- video je
	mapa.Image = SlikeUI.id("Mapa_" .. mojBiom())
	prozor.Visible = true
	mapaSkala.Scale = 0.92
	TweenService:Create(mapaSkala, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	kursor(true)
end

local function promeni()
	if otvorenaMapa then
		S.zatvori()
	else
		otvori()
	end
end
miniSlika.Activated:Connect(promeni)
Stil.dugmeSlika("pecat", { PROZOR.X - 48, 44, 46, 46 }, "×", 28, prozor, S.zatvori).ZIndex = 8

mapa.Activated:Connect(function(ulaz: InputObject)
	if os.clock() < cekaDo or spremnoZa() > 0 or not smeSad() then
		return
	end
	-- InputObject.Position je bez gornje trake, isto kao AbsolutePosition
	local rel = (Vector2.new(ulaz.Position.X, ulaz.Position.Y) - mapa.AbsolutePosition) / mapa.AbsoluteSize
	local biom = mojBiom()
	local x, z = L.saMape(KR.OSE[biom], rel.X, rel.Y, K.MAPA)
	if RL.granica(biom, x, z, KR :: any) == "Van" then
		return
	end
	cekaDo = os.clock() + 1
	nisan.Position = UDim2.fromScale(rel.X, rel.Y)
	nisan.Visible = true
	Remotes.dogadjaj("Cuvar_Juri"):FireServer(x, z)
end)

------------------------------------------------------------------ kadar
local miniBiom = ""
local function kadarMini(sada: number, s: number)
	mini.Visible = not otvorenaMapa and igrac:GetAttribute("TD_EkranRunde") ~= true
	if not mini.Visible then
		return
	end
	local biom = mojBiom()
	if biom ~= miniBiom then
		miniBiom = biom
		miniSlika.Image = SlikeUI.id("Mapa_" .. biom)
	end
	local proslo = sada - alarmOd
	local alarm = proslo < K.MAPA.ALARM
	for i, o in alarmOkviri do
		o.f.Visible = alarm
		local faza = (proslo * 0.9 + (i - 1) * 0.5) % 1
		o.f.Size = UDim2.new(1, ALARM_SIRI * faza, 1, ALARM_SIRI * faza)
		o.rub.Transparency = 0.1 + 0.9 * faza
	end
	if alarm then
		local puls = 0.5 + 0.5 * math.cos(proslo * 2 * math.pi * 1.2) -- kreće od najjačeg
		miniRub.Color = ALARM_BOJA
		miniRub.Thickness = 5 + 4 * puls
		miniTekst.Text = ALARM_TEKST[alarmVrsta] or ""
		miniTekst.TextColor3 = Color3.fromRGB(255, 120, 95)
	else
		miniRub.Color = KOZA
		miniRub.Thickness = 3
		local taster = UIS:GetLastInputType()
		miniTekst.Text = if s > 0
			then `Ready in {s}s`
			elseif taster == Enum.UserInputType.Touch then "Tap to rush"
			elseif string.sub(taster.Name, 1, 7) == "Gamepad" then "D-pad up: rush"
			else "[M]  Rush"
		miniTekst.TextColor3 = if s > 0 then Color3.fromRGB(190, 180, 170) else B.slonovaca
	end
end

function S.kadar(_dt: number)
	local sada = os.clock()
	for i = #znaci, 1, -1 do
		local z = znaci[i]
		local t = (sada - z.od) / (if z.vrsta == "Zvuk" then K.MAPA.PAMTI_ZVUK else K.MAPA.PAMTI)
		if t >= 1 then
			skloni(i)
		else
			local o = if otvorenaMapa then z.slika else z.mini
			mesto(o, z.poz)
			z.mini.BackgroundTransparency = t * t
			for i2, k in z.krugovi do
				local faza = ((sada - z.od) * 1.2 + i2 * 0.5) % 1
				k.f.Size = UDim2.fromOffset(k.r * faza, k.r * faza)
				k.rub.Transparency = 1 - (1 - faza) * (1 - t)
			end
			z.rub.Transparency = t * t
			z.slika.BackgroundTransparency = (if z.vrsta == "Zvuk" then 0.3 else 0.75) + (if z.vrsta == "Zvuk" then 0.7 else 0.25) * t
		end
	end

	local s = math.ceil(spremnoZa())
	if otvorenaMapa and not smeSad() then
		S.zatvori()
	end
	kadarMini(sada, s)
	local k = koren()
	if k then
		mesto(if otvorenaMapa then ja else miniJa, k.Position)
		local look = workspace.CurrentCamera.CFrame.LookVector
		local osa = KR.OSE[mojBiom()]
		local ugao = math.deg(math.atan2(-look.X * osa[2] + look.Z * osa[1], look.X * osa[1] + look.Z * osa[2]))
		pogled.Rotation = ugao
		miniPogled.Rotation = ugao
	end
	if not otvorenaMapa then
		return
	end
	if nisan.Visible and sada >= cekaDo then
		nisan.Visible = false -- server je odbio (poruka kaže zašto)
	end
	naslovTekst.Text = if s > 0 then `Ready in {s} seconds` else `{(Biomi.IMENA_EN :: any)[mojBiom()] or ""}: choose where to rush`
	naslovTekst.TextColor3 = if s > 0 then Color3.fromRGB(190, 180, 170) else B.zlato
end

function S.ukljuci()
	radi = true
	gui.Enabled = true
	CAS:BindAction(AKCIJA, function(_ime: string, stanje: Enum.UserInputState): Enum.ContextActionResult
		if stanje == Enum.UserInputState.Begin then
			promeni()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.M, Enum.KeyCode.DPadUp)
end

function S.iskljuci()
	radi = false
	S.zatvori()
	gui.Enabled = false
	alarmOd = -math.huge
	CAS:UnbindAction(AKCIJA)
	for i = #znaci, 1, -1 do
		skloni(i)
	end
end

return S
