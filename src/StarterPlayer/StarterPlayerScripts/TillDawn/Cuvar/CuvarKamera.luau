--!strict
--[[
	CUVAR KAMERA  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Prvo lice čuvara (Nikola 23.12.: prirodno, ali da se uživi u Listener-a):
	  - oči su tamo gde je glava modela (kost Glava), ispred lica: visok je, u trku nagnut, u čučnju nizak,
	    a kad pogleda dole vidi svoj plašt i ruke (glavu i dodatke krije Cuvar.client),
	  - glava je na dugom vratu: pri okretu oči idu u luku i malo kasne,
	  - pri okretu se glava lagano nagne i sama ispravi; težak korak; spor dah; mali trzaj ka zvuku.
	Pravac gledanja (LookVector) se NIKAD ne menja: samo položaj, nagib (roll) i FOV. Zato nišanjenje ne beži.
	Brojke: KonfigCuvara.KAMERA (menja ih uživo panel CuvarKameraPanel). Settings: CameraEffects = false gasi
	nagib, korak, dah i trzaj; TD_ManjeTresenja ih smanjuje.

	Kamera.pre()                        -- pre kamere: vrati FOV, da ga KameraLjuljanje ne uzme kao novu bazu
	Kamera.kadar(lik, model?, prvo, dt) -- posle kamere
	Kamera.zvuk(pozicija, jacina)       -- čuo je talas
	Kamera.ugasi()
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Deljeno = RS:WaitForChild("TillDawn"):WaitForChild("Cuvar")
local K = require(Deljeno:WaitForChild("KonfigCuvara"))
local L = require(Deljeno:WaitForChild("CuvarLogika"))
local Sat = (require :: any)(RS:WaitForChild("Kretanje"):WaitForChild("SatKoraka"))
local igrac = Players.LocalPlayer

local S = {}

local BEZ_KOSTI = Vector3.new(0, 5, -1) -- oči u odnosu na koren dok model nema kosti
local RAZMAK = 0.4 -- studova između kamere i zida

local nagib, nagibV = 0, 0 -- opruga okreta
local trzaj, trzajV = 0, 0 -- opruga trzaja ka zvuku
local trzajOd = -10
local okret = 0 -- uglađena brzina okreta, stepeni/s (+ = ulevo)
local prosliYaw: number? = nil
local kasniYaw = 0 -- vrat kasni za pogledom (radijani)
local dah = 0
local fovDodat = 0
local oci: Vector3? = nil -- uglađen položaj glave u odnosu na koren
local prosek: Vector3? = nil -- spori prosek istog (razlika je ljuljanje glave)
local glava: Bone? = nil
local glavaModel: Instance? = nil

local zrak = RaycastParams.new()
zrak.FilterType = Enum.RaycastFilterType.Exclude
zrak.RespectCanCollide = true

local function jacina(): number
	if igrac:GetAttribute("CameraEffects") == false then
		return 0
	end
	return if igrac:GetAttribute("TD_ManjeTresenja") == true then K.KAMERA.MANJE_TRESENJA else 1
end

local function kostGlave(model: Instance?): Bone?
	if model ~= glavaModel or not glava or not glava.Parent then
		glavaModel = model
		local g = model and model:FindFirstChild("Glava", true)
		glava = if g and g:IsA("Bone") then g else nil
	end
	return glava
end

local function prazno()
	nagib, nagibV, trzaj, trzajV, okret, kasniYaw = 0, 0, 0, 0, 0, 0
	prosliYaw, oci, prosek = nil, nil, nil
end

-- od "od" ka "ka", ali ne kroz zid ili plafon
local function bezZida(lik: Model, od: Vector3, ka: Vector3): Vector3
	local d: Vector3 = ka - od
	if d.Magnitude < 0.01 then
		return ka
	end
	zrak.FilterDescendantsInstances = { lik }
	local h = workspace:Raycast(od, d + d.Unit * RAZMAK, zrak)
	return if h then od + d.Unit * math.max(0, h.Distance - RAZMAK) else ka
end

function S.pre()
	if fovDodat ~= 0 then
		workspace.CurrentCamera.FieldOfView -= fovDodat
		fovDodat = 0
	end
end

function S.zvuk(pozicija: Vector3, j: number)
	if os.clock() - trzajOd < 3 then
		return -- niz koraka nije niz trzaja
	end
	trzajOd = os.clock()
	local rel = workspace.CurrentCamera.CFrame:PointToObjectSpace(pozicija)
	-- glava se nagne uvom ka zvuku
	trzajV += (if rel.X >= 0 then -1 else 1) * math.clamp(j, 0.2, 1) * K.KAMERA.OPRUGA * math.exp(1)
end

function S.kadar(lik: Model, model: Instance?, prvo: boolean, dt: number)
	local O = K.KAMERA
	local kor = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not prvo or not kor then
		prazno()
		return
	end
	local kam = workspace.CurrentCamera
	local cf = kam.CFrame
	local look = cf.LookVector
	local j = jacina()

	-- brzina okreta; kad gleda skoro pravo gore/dole yaw nema smisla
	if look.X * look.X + look.Z * look.Z > 0.02 then
		local yaw = math.atan2(-look.X, -look.Z)
		local stari = prosliYaw
		local d = if stari then (yaw - stari + math.pi) % (2 * math.pi) - math.pi else 0
		prosliYaw = yaw
		okret += (math.deg(d) / math.max(dt, 1e-3) - okret) * (1 - math.exp(-dt / O.UGLADI))
		kasniYaw = math.clamp(kasniYaw - d, -0.6, 0.6)
	end
	kasniYaw *= math.exp(-dt / math.max(O.VRAT_KASNI, 0.01))
	nagib, nagibV = L.opruga(nagib, nagibV, L.okretCilj(okret, O), O.OPRUGA, O.PRIGUSENJE, dt)
	trzaj, trzajV = L.opruga(trzaj, trzajV, 0, O.OPRUGA, 1, dt)

	-- položaj očiju u odnosu na koren
	local g = kostGlave(model)
	local sad = if g then kor.CFrame:PointToObjectSpace(g.TransformedWorldCFrame.Position) else BEZ_KOSTI
	local o1 = (oci or sad):Lerp(sad, 1 - math.exp(-dt / 0.05))
	local p1 = (prosek or sad):Lerp(sad, 1 - math.exp(-dt / 0.5))
	oci, prosek = o1, p1
	local ljulja = (o1 - p1) * O.GLAVA_LJULJA * j
	local brzina = Sat.Brzina()
	local hoda = math.clamp(brzina / 12, 0, 1.3)
	local faza = Sat.Faza()
	dah = (dah + dt * O.DAH_BRZINA) % 1
	local y = p1.Y + ljulja.Y + O.VISINA
		- L.udarKoraka((faza * 2) % 1) * O.KORAK * hoda * j
		+ math.sin(dah * 2 * math.pi) * O.DAH * j
	-- uvek ispred lica modela, inače bi glava zaklonila sliku
	local napred = math.max(-p1.Z, -o1.Z) + O.NAPRED
	local smer = CFrame.Angles(0, (prosliYaw or 0) + kasniYaw * O.VRAT, 0)
	local koren = kor.Position
	local iznad = bezZida(lik, koren, koren + Vector3.new(0, y, 0))
	local cilj = bezZida(lik, iznad, iznad + smer:VectorToWorldSpace(Vector3.new(ljulja.X, 0, -napred)))

	local roll = nagib * O.NAGIB
		+ trzaj * O.TRZAJ
		+ math.sin(faza * 2 * math.pi) * O.KORAK_NAGIB * math.min(hoda, 1)
		+ math.sin(dah * 2 * math.pi + 1) * O.DAH_NAGIB
	kam.CFrame = CFrame.new(cilj) * cf.Rotation * CFrame.Angles(0, 0, math.rad(roll * j))
	-- Roblox u prvom licu okreće lika ka Focus-u: ako ostane iza očiju, telo (i hvatanje) gleda unazad
	kam.Focus = CFrame.new(cilj + look * 0.5)
	fovDodat = O.FOV + O.FOV_OKRET * math.min(math.abs(nagib), 1) * j
	kam.FieldOfView += fovDodat
end

function S.ugasi()
	S.pre()
	prazno()
	glava, glavaModel = nil, nil
end

return S
