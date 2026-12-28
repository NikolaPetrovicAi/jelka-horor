--!strict
--[[
	CUVAR MAPA  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Mapa bioma za juriš (Nikola 27.12.): čuvar je otvori, dodirne mesto i server ga povede tamo (Jurnjava).
	Na mapi su on sam (strelica = kuda gleda) i ono što je čuo: pucanje jele i trag kao krugovi, zvuci kao mrlje.
	Tragača na mapi NEMA; pokazuje samo ono što je čuvar već čuo.
	Otvara se: M, strelica gore na gamepadu, dugme "Map" (telefon: UI/Dugmad -> UIDogadjaji.Mapa).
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
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local igrac = Players.LocalPlayer
local AKCIJA = "TD_CuvarMapa"

local MAPA = Vector2.new(760, 441) -- isti odnos kao slika 1024x594
local PROZOR = Vector2.new(MAPA.X + 20, MAPA.Y + 62)
local CRVENA = Color3.fromRGB(165, 36, 24)
local ZVUK = Color3.fromRGB(40, 70, 120)

local S = {}

------------------------------------------------------------------ stanje
local radi = false
local otvorenaMapa = false
local cekaDo = 0 -- posle klika čeka odgovor servera
type Znak = { vrsta: string, poz: Vector3, od: number, slika: Frame, rub: UIStroke }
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

-- dugme na računaru, dole desno, levo od tegle powerupa i njenog tastera (mesto: namestiPoredTegle)
local dugme = Stil.dugmePloca("pl_koza", 46, {
	Name = "Mapa",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -196, 1, -34),
	Size = UDim2.fromOffset(150, 46),
}, "Map", 21, gui)
Stil.dodajSkalu(dugme)

local prozor = Stil.napravi("Frame", {
	Name = "Prozor",
	AnchorPoint = Vector2.new(0.5, 1), -- uz dno: sat runde gore mora da se vidi i dok je mapa otvorena
	Position = UDim2.new(0.5, 0, 1, -6),
	Size = UDim2.fromOffset(PROZOR.X, PROZOR.Y),
	BackgroundTransparency = 1,
	Visible = false,
}, gui) :: Frame
Stil.skalaProzora(prozor, PROZOR + Vector2.new(0, 50)) -- 50: mesto za sat

-- Računar: ni dugme ni otvorena mapa ne smeju preko tegle powerupa i slova Q (Nikola 28.12.). Tegla raste sa
-- ekranom, pa se njeno mesto računa: 26 px od ivice + tegla 150 i taster 40 levo od nje (PowerupTegla).
local function namestiPoredTegle()
	local tegla = if Stil.telefon() then 0 else 26 + (150 + 40) * 0.78 * Stil.faktor() + 12
	if tegla == 0 then
		return
	end
	dugme.Position = UDim2.new(1, -tegla, 1, -34)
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

local ja = Stil.napravi("Frame", {
	Name = "Ja",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(16, 16),
	BackgroundColor3 = Color3.fromRGB(20, 14, 12),
	ZIndex = 5,
}, mapa) :: Frame
Stil.uglovi(ja, UDim.new(1, 0))
Stil.napravi("UIStroke", { Color = Color3.fromRGB(245, 232, 205), Thickness = 2 }, ja)
local pogled = Stil.napravi("Frame", { -- crtica ka kojoj gleda; okreće se oko sredine
	Name = "Pogled",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(6, 48),
	BackgroundTransparency = 1,
	ZIndex = 4,
}, ja) :: Frame
Stil.napravi("Frame", {
	Size = UDim2.new(1, 0, 0.5, -6),
	BackgroundColor3 = Color3.fromRGB(20, 14, 12),
	BorderSizePixel = 0,
	ZIndex = 4,
}, pogled)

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

------------------------------------------------------------------ znaci
local function mesto(o: GuiObject, poz: Vector3)
	local u, v = L.naMapu(KR.OSE[mojBiom()], poz.X, poz.Z, K.MAPA)
	o.Position = UDim2.fromScale(math.clamp(u, 0.02, 0.98), math.clamp(v, 0.02, 0.98))
end

local function skloni(i: number)
	znaci[i].slika:Destroy()
	table.remove(znaci, i)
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
	local f = Stil.napravi("Frame", {
		Name = vrsta,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(r, r),
		BackgroundColor3 = if zvuk then ZVUK else CRVENA,
		ZIndex = 3,
	}, mapa) :: Frame
	Stil.uglovi(f, UDim.new(1, 0))
	local rub = Stil.napravi("UIStroke", { Color = if zvuk then ZVUK else CRVENA, Thickness = if zvuk then 1 else 3 }, f) :: UIStroke
	table.insert(znaci, { vrsta = vrsta, poz = poz, od = os.clock(), slika = f, rub = rub })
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
dugme.Activated:Connect(promeni)
UIDogadjaji.Mapa:Connect(promeni)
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
function S.kadar(_dt: number)
	local sada = os.clock()
	for i = #znaci, 1, -1 do
		local z = znaci[i]
		local t = (sada - z.od) / (if z.vrsta == "Zvuk" then K.MAPA.PAMTI_ZVUK else K.MAPA.PAMTI)
		if t >= 1 then
			skloni(i)
		elseif otvorenaMapa then
			mesto(z.slika, z.poz)
			z.rub.Transparency = t * t
			z.slika.BackgroundTransparency = (if z.vrsta == "Zvuk" then 0.3 else 0.75) + (if z.vrsta == "Zvuk" then 0.7 else 0.25) * t
		end
	end

	local s = math.ceil(spremnoZa())
	local dodir = UIS:GetLastInputType() == Enum.UserInputType.Touch
	dugme.Visible = not dodir and not otvorenaMapa and smeSad() -- na telefonu je u UI/Dugmad
	local gamepad = string.sub(UIS:GetLastInputType().Name, 1, 7) == "Gamepad"
	Stil.natpisDugmeta(dugme).Text = if s > 0 then `Map  {s}s` elseif gamepad then "Map" else "[M]  Map"
	if not otvorenaMapa then
		return
	end
	if not smeSad() then
		S.zatvori()
		return
	end
	if nisan.Visible and sada >= cekaDo then
		nisan.Visible = false -- server je odbio (poruka kaže zašto)
	end
	naslovTekst.Text = if s > 0 then `Ready in {s} seconds` else `{(Biomi.IMENA_EN :: any)[mojBiom()] or ""}: choose where to rush`
	naslovTekst.TextColor3 = if s > 0 then Color3.fromRGB(190, 180, 170) else B.zlato
	local k = koren()
	if k then
		mesto(ja, k.Position)
		local look = workspace.CurrentCamera.CFrame.LookVector
		local osa = KR.OSE[mojBiom()]
		pogled.Rotation = math.deg(math.atan2(-look.X * osa[2] + look.Z * osa[1], look.X * osa[1] + look.Z * osa[2]))
	end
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
	CAS:UnbindAction(AKCIJA)
	for i = #znaci, 1, -1 do
		skloni(i)
	end
end

return S
