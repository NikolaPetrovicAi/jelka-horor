--[[
	LJULJANJE KAMERE  (LocalScript "KameraLjuljanje" u StarterPlayer.StarterPlayerScripts)

	Pet slojeva koji se sabiraju svaki kadar (brojevi u ReplicatedStorage.Kretanje.Podesavanja):
	  1. gore-dole: na svaki udarac stopala (SatKoraka.UdaracStopala) kamera propadne i vrati se (opruga)
	  2. levo-desno: prebacivanje sa noge na nogu, jedan talas na dva koraka
	  3. roll: blago naginjanje u skretanju i bočnom hodu (prvi se gasi kad je View Bobbing nizak)
	  4. doskok: posle pada kamera "sedne" i odbije se (Camera Effects)
	  5. disanje: sitno njihanje i kad stojiš, jače kad si umoran
	  + FOV se malo proširi pri trčanju (Camera Effects)

	Pomeraj (1, 2, 4, 5) ide kroz Humanoid.CameraOffset — kamera ga sama primeni i NE okreće lika.
	Roll se dodaje posle Roblox kamere (RenderPriority.Camera + 1), ne menja pravac gledanja.
	Na drugi stalni pomeraj (npr. telo u prvom licu) se sabira Humanoid atribut OsnovniCameraOffset.

	Granice (6.12.): korak pomera kameru najviše P.DoleGranica, a sve zajedno najviše P.KameraNajnize,
	pa ni najjači klizači ne spuštaju kameru u ramena. Prosek opruge se oduzima (kamera ljulja oko nule).

	Igračeva podešavanja: atributi na LocalPlayer-u ViewBobbing (0..100) i CameraEffects (bool),
	postavlja ih MeniPodesavanja / server.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local Kretanje = RS:WaitForChild("Kretanje")
local P = require(Kretanje:WaitForChild("Podesavanja"))
local Sat = require(Kretanje:WaitForChild("SatKoraka"))

local LP = Players.LocalPlayer
local TAU = math.pi * 2
local E = math.exp(1)

local hum, root
LP.CharacterAdded:Connect(function(c)
	hum = c:WaitForChild("Humanoid")
	root = c:WaitForChild("HumanoidRootPart")
end)
if LP.Character then
	hum = LP.Character:FindFirstChildOfClass("Humanoid")
	root = LP.Character:FindFirstChild("HumanoidRootPart")
end

------------------------------------------------------------------ opruge
local function opruga(omega, zeta)
	return { x = 0, v = 0, w = omega, z = zeta }
end
local function korakOpruge(o, dt)
	-- nekoliko malih koraka: stabilno i pri 20 FPS na telefonu
	local n = math.max(1, math.ceil(dt * 240))
	local h = dt / n
	for _ = 1, n do
		local a = -o.w * o.w * o.x - 2 * o.z * o.w * o.v
		o.v += a * h
		o.x += o.v * h
	end
	if math.abs(o.x) < 1e-5 and math.abs(o.v) < 1e-4 then
		o.x, o.v = 0, 0
	end
	return o.x
end

local udar = opruga(P.DoleOpruga, 1) -- kritično prigušena: brzo dole, mirno nazad
local doskok = opruga(P.DoskokOpruga, P.DoskokPrigusenje)

------------------------------------------------------------------ pomoćne
local function podesavanjeIgraca()
	local vb = LP:GetAttribute("ViewBobbing")
	if type(vb) ~= "number" then
		vb = P.ViewBobbingPodrazumevano * 100
	end
	local ce = LP:GetAttribute("CameraEffects")
	if type(ce) ~= "boolean" then
		ce = true
	end
	return math.clamp(vb / 100, 0, 1), ce
end

-- linearno do 60 % granice, pa meko (tanh) do same granice; nikad preko
local function meko(y, lim)
	local a = math.abs(y)
	local k = lim * 0.6
	if lim <= 0 then
		return 0
	end
	if a <= k then
		return y
	end
	return math.sign(y) * (k + (lim - k) * math.tanh((a - k) / (lim - k)))
end

local function brzinaT(brz)
	return math.clamp((brz - P.BrzinaHod) / math.max(P.BrzinaTrk - P.BrzinaHod, 1), 0, 1)
end

------------------------------------------------------------------ udarac stopala i doskok
Sat.UdaracStopala:Connect(function(_, _, brz)
	if not hum then
		return
	end
	local t = brzinaT(brz)
	local amp = P.DoleHod + (P.DoleTrk - P.DoleHod) * t
	amp *= math.min(1, brz / P.BrzinaHod)
	if hum:GetAttribute("Podloga") == "Drift" then
		amp *= P.DoleSmet
	end
	-- kritično prigušena opruga sa brzinom v0 dostiže najviše v0/(ω·e)
	udar.w = P.DoleOpruga
	-- brzina se postavlja (ne sabira), da se udarci pri trčanju ne gomilaju
	udar.v = -amp * udar.w * E
end)

Sat.Doskok:Connect(function(lik, brzinaPada)
	if lik ~= LP.Character then
		return
	end
	local _, ce = podesavanjeIgraca()
	if not ce then
		return
	end
	local k = math.clamp((brzinaPada - 18) / 50, 0, 1)
	local d = P.DoskokMin + (P.DoskokMax - P.DoskokMin) * k
	doskok.w = P.DoskokOpruga
	doskok.z = P.DoskokPrigusenje
	doskok.v -= d * doskok.w * 1.6
end)

------------------------------------------------------------------ svaki kadar
local udarSredina = 0 -- spori prosek opruge (oduzima se, da kamera ne bude stalno niže)
local tezina = 0 -- 0 stoji .. 1 hoda punom brzinom (meko)
local trkT = 0
local fpT = 1
local disanjeF = 0
local roll = 0
local prosliYaw = nil
local ljuljanje = 0 -- ukupna jačina (za roll posle kamere)
local fovBaza = nil
local fovDodat = 0

local function yawKamere(cf)
	local l = cf.LookVector
	return math.atan2(-l.X, -l.Z)
end

RunService:BindToRenderStep("JelkaKameraPre", Enum.RenderPriority.Camera.Value - 1, function(dt)
	dt = math.min(dt, 0.1)
	local kam = workspace.CurrentCamera
	if not hum or not root or not root.Parent or not kam then
		return
	end
	local vb, ce = podesavanjeIgraca()

	-- prvo ili treće lice
	local fp = (kam.Focus.Position - kam.CFrame.Position).Magnitude < 1.5
		or LP.CameraMode == Enum.CameraMode.LockFirstPerson
	fpT += ((fp and 1 or 0) - fpT) * math.min(1, dt * 10)
	local s = vb * P.Jacina * (P.TreceLice + (1 - P.TreceLice) * fpT)
	ljuljanje = s

	local brz = Sat.Brzina()
	local naTlu = hum.FloorMaterial ~= Enum.Material.Air
	local cilj = naTlu and math.clamp(brz / P.BrzinaHod, 0, 1) or 0
	tezina += (cilj - tezina) * math.min(1, dt * P.Glatkost)
	trkT += (brzinaT(brz) - trkT) * math.min(1, dt * P.Glatkost)

	local faza = Sat.Faza()
	local p = (faza * 2) % 1 -- faza unutar jednog koraka (0 = udarac)
	local smet = hum:GetAttribute("Podloga") == "Drift" and P.DoleSmet or 1
	local amp = (P.DoleHod + (P.DoleTrk - P.DoleHod) * trkT) * smet

	-- 1. gore-dole: opruga od udarca + mekši talas (najniže pri udarcu)
	-- Opruga ide samo nadole, pa bi pri trčanju kamera u proseku bila niže; prosek se oduzima.
	local yOpruga = korakOpruge(udar, dt)
	udarSredina += (yOpruga - udarSredina) * math.min(1, dt * P.Centriranje)
	local yKorak = (yOpruga - udarSredina) - amp * P.TalasGore * math.cos(TAU * p) * tezina
	local y = 0
	-- 2. levo-desno
	local bocno = P.BocnoHod + (P.BocnoTrk - P.BocnoHod) * trkT
	local x = -bocno * math.sin(TAU * faza) * tezina
	-- 5. disanje
	local umor = hum:GetAttribute("Umor")
	if type(umor) ~= "number" then
		umor = 0
	end
	local fr = P.DisanjeBrzina + (P.DisanjeBrzinaUmor - P.DisanjeBrzina) * umor
	disanjeF = (disanjeF + fr * dt) % 1
	y += (P.Disanje + (P.DisanjeUmor - P.Disanje) * umor) * math.sin(TAU * disanjeF)
	-- 4. doskok
	y += korakOpruge(doskok, dt)

	local osnovni = hum:GetAttribute("OsnovniCameraOffset")
	if typeof(osnovni) ~= "Vector3" then
		osnovni = Vector3.zero
	end
	-- dodatni stalni pomeraj drugih skripti (npr. čučanj, TillDawn.Nosenje)
	local dodatni = hum:GetAttribute("DodatniCameraOffset")
	if typeof(dodatni) == "Vector3" then
		osnovni += dodatni
	end
	-- granice: korak sam najviše DoleGranica, sve zajedno najviše KameraNajnize
	local yUk = meko(yKorak * s, P.DoleGranica) + y * s
	yUk = meko(yUk, P.KameraNajnize)
	hum.CameraOffset = osnovni + Vector3.new(x * s, yUk, 0)

	-- 3. roll (cilj; primenjuje se posle kamere)
	local yaw = yawKamere(kam.CFrame)
	local yawBrz = 0
	if prosliYaw then
		local d = (yaw - prosliYaw + math.pi) % TAU - math.pi
		yawBrz = math.deg(d) / math.max(dt, 1e-3)
	end
	prosliYaw = yaw
	local mdir = hum.MoveDirection
	local bocniUnos = mdir.Magnitude > 0.1 and kam.CFrame.RightVector:Dot(mdir) or 0
	local maxR = P.RollMax_deg + (P.RollMaxTrk_deg - P.RollMax_deg) * trkT
	local ciljR = (yawBrz * P.RollSkretanje - bocniUnos * P.RollBocno_deg) * tezina
		+ P.RollKorak_deg * math.sin(TAU * faza) * tezina
	ciljR = math.clamp(ciljR, -maxR, maxR)
	roll += (ciljR - roll) * math.min(1, dt * 8)

	-- FOV pri trčanju
	if not fovBaza then
		fovBaza = kam.FieldOfView
	end
	local ciljFov = (ce and hum:GetAttribute("Trci") == true) and P.FovTrk * trkT or 0
	local novi = fovDodat + (ciljFov - fovDodat) * math.min(1, dt * P.FovBrzina)
	-- ako je neko drugi promenio FOV (meni, zum), uzmi to kao novu bazu
	if math.abs(kam.FieldOfView - (fovBaza + fovDodat)) > 0.5 then
		fovBaza = kam.FieldOfView - fovDodat
	end
	fovDodat = novi
	kam.FieldOfView = fovBaza + fovDodat
end)

RunService:BindToRenderStep("JelkaKameraPosle", Enum.RenderPriority.Camera.Value + 1, function()
	local kam = workspace.CurrentCamera
	if not kam or not hum then
		return
	end
	local vb = podesavanjeIgraca()
	-- roll prvi nestaje kad je View Bobbing nizak (ispod 30% ga nema)
	local rs = math.clamp((vb - 0.3) / 0.7, 0, 1) * P.Jacina * (ljuljanje > 0 and 1 or 0) * fpT
	local r = math.rad(roll) * rs
	if math.abs(r) > 1e-4 then
		kam.CFrame = kam.CFrame * CFrame.Angles(0, 0, r)
	end
end)
