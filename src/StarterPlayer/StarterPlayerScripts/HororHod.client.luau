--!strict
-- HororHod (LocalScript) -> StarterPlayer.StarterPlayerScripts
-- Proceduralni horor sloj preko animacije hoda (posle animatora, pre fizike: menja Motor6D.Transform).
-- Važi za sve likove u blizini, računa se na svakom klijentu iz istih podešavanja (HororStilovi),
-- pa svi vide isto. U Studiju stil i klizači dolaze iz atributa igrača (panel BiracHoda).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local telo = ReplicatedStorage:WaitForChild("Telo")
local P = require(telo:WaitForChild("TeloPodesavanja")) :: any
local H = require(telo:WaitForChild("HororStilovi"))
local ja = Players.LocalPlayer
local kamera = workspace.CurrentCamera

local SatKoraka: any = nil
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("Kretanje", 30)
	local modul = folder and folder:WaitForChild("SatKoraka", 30)
	if modul and modul:IsA("ModuleScript") then
		local ok, m = pcall(require, modul)
		if ok then SatKoraka = m end
	end
end)

local KLJUCEVI = {"pogrb", "vrat", "rameNapred", "rameUnutra", "lakat", "zamahRuku",
	"drhtanje", "drhtanjeHz", "disanje", "disanjeHz", "ljuljanje", "sepanje", "trk"}
local NULA: {[string]: number} = {}
for _, k in KLJUCEVI do NULA[k] = 0 end
NULA.zamahRuku = 1
NULA.trk = 1

type Stanje = {
	koren: BasePart, hum: Humanoid,
	root: Motor6D, struk: Motor6D?, vrat: Motor6D?,
	lRame: Motor6D?, dRame: Motor6D?, lLakat: Motor6D?, dLakat: Motor6D?,
	v: {[string]: number}, seme: number,
}
local likovi: {[Model]: Stanje} = {}

local function motor(lik: Model, deo: string, ime: string): Motor6D?
	local d = lik:FindFirstChild(deo)
	local m = d and d:FindFirstChild(ime)
	return (m and m:IsA("Motor6D")) and m or nil
end

local function dodajLik(lik: Model)
	task.spawn(function()
		local hum = lik:WaitForChild("Humanoid", 10) :: Humanoid?
		local koren = lik:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local donji = lik:WaitForChild("LowerTorso", 10)
		local root = donji and donji:WaitForChild("Root", 10)
		lik:WaitForChild("RightLowerArm", 10)
		if not (hum and koren and root and root:IsA("Motor6D")) or not lik.Parent then return end
		if hum.RigType ~= Enum.HumanoidRigType.R15 then return end
		local v = table.clone(NULA)
		likovi[lik] = {
			koren = koren, hum = hum, root = root,
			struk = motor(lik, "UpperTorso", "Waist"), vrat = motor(lik, "Head", "Neck"),
			lRame = motor(lik, "LeftUpperArm", "LeftShoulder"), dRame = motor(lik, "RightUpperArm", "RightShoulder"),
			lLakat = motor(lik, "LeftLowerArm", "LeftElbow"), dLakat = motor(lik, "RightLowerArm", "RightElbow"),
			v = v, seme = math.random() * 100,
		}
		lik.AncestryChanged:Connect(function(_, roditelj)
			if not roditelj then likovi[lik] = nil end
		end)
	end)
end

local function pratiIgraca(igrac: Player)
	if igrac.Character then dodajLik(igrac.Character) end
	igrac.CharacterAdded:Connect(dodajLik)
end
for _, igrac in Players:GetPlayers() do pratiIgraca(igrac) end
Players.PlayerAdded:Connect(pratiIgraca)

local function mnozilac(atr: string): number
	local a = ja:GetAttribute(atr)
	return type(a) == "number" and math.clamp(a, 0, 2) or 1
end

-- Ciljne vrednosti (stil * klizači), iste za sve likove
local function cilj(): {[string]: number}
	local imeStila = ja:GetAttribute(H.ATR_STIL)
	if type(imeStila) ~= "string" then imeStila = H.PODRAZUMEVANI end
	local st = H.STILOVI[imeStila :: string]
	if not st then return NULA end
	local jac = mnozilac("HororJacina")
	local c: {[string]: number} = {}
	for _, k in KLJUCEVI do c[k] = (st :: any)[k] end
	c.pogrb *= jac * mnozilac("HororPogrb")
	c.vrat *= jac * mnozilac("HororPogrb")
	local ruke = jac * mnozilac("HororRuke")
	c.rameNapred *= ruke
	c.rameUnutra *= ruke
	c.lakat *= ruke
	c.zamahRuku = 1 - math.clamp((1 - c.zamahRuku) * ruke, 0, 1)
	c.drhtanje *= jac * mnozilac("HororDrhtanje")
	c.disanje *= jac
	local lj = jac * mnozilac("HororLjuljanje")
	c.ljuljanje *= lj
	c.sepanje = math.clamp(c.sepanje * lj, 0, 1.5)
	return c
end

local rad = math.rad
local Z = H.ZNAK
-- Okret zadat u osama RODITELJSKOG dela (X desno, Y gore, -Z napred), oko zgloba.
-- C0 zgloba može biti zarotiran (npr. levo rame kod nekih tela), pa se okret prevodi u prostor zgloba.
local function okreni(m: Motor6D?, rx: number, ry: number, rz: number)
	if m and (rx ~= 0 or ry ~= 0 or rz ~= 0) then
		local rot = m.C0.Rotation
		m.Transform = rot:Inverse() * CFrame.Angles(rx, ry, rz) * rot * m.Transform
	end
end
local function prigusi(m: Motor6D?, k: number)
	if m and k < 0.999 then
		m.Transform = CFrame.identity:Lerp(m.Transform, math.max(k, 0))
	end
end

RunService.PreSimulation:Connect(function(dt)
	if dt <= 0 then return end
	local c = cilj()
	local fokus = kamera.CFrame.Position
	local vreme = os.clock()
	local a = 1 - math.exp(-dt * H.PRELAZ)
	for lik, s in likovi do
		if (s.koren.Position - fokus).Magnitude > P.DALJINA_DETALJA or s.hum.Health <= 0 then continue end
		local v = s.v
		for _, k in KLJUCEVI do v[k] += (c[k] - v[k]) * a end
		if math.abs(v.pogrb) + math.abs(v.rameNapred) + math.abs(v.lakat) + v.disanje + v.ljuljanje + v.sepanje
			+ (1 - v.zamahRuku) < 0.05 then
			continue
		end

		local brz = s.koren.AssemblyLinearVelocity
		local hor = Vector3.new(brz.X, 0, brz.Z).Magnitude
		local hod = math.clamp(hor / P.HOD, 0, 1)
		local trk = math.clamp((hor - P.HOD) / math.max(P.TRCANJE - P.HOD, 1), 0, 1)
		local sloj = 1 - trk * (1 - v.trk)
		local naZemlji = s.hum.FloorMaterial ~= Enum.Material.Air

		local faza = 0
		if SatKoraka and SatKoraka.FazaLika then
			local ok, f = pcall(SatKoraka.FazaLika, lik)
			if ok and type(f) == "number" then faza = f end
		end
		local ugao = 2 * math.pi * faza

		-- disanje i drhtanje
		local dah = v.disanje * math.sin(2 * math.pi * v.disanjeHz * vreme)
		local function drht(o: number): number
			if v.drhtanje <= 0.01 then return 0 end
			return rad(v.drhtanje * math.noise(vreme * v.drhtanjeHz, s.seme + o))
		end

		-- šepanje: propadanje kad desna noga nosi (faza ~0.5)
		local desna = math.max(0, -math.cos(ugao))
		local sep = (naZemlji and hod > 0.1) and v.sepanje * desna * desna * hod or 0

		-- telo (Root): bočno ljuljanje uz korak + šepanje
		local roll = (naZemlji and hod > 0.1) and rad(v.ljuljanje * math.cos(ugao) * hod) or 0
		roll -= rad(4 * sep)
		if roll ~= 0 or sep > 0 then
			local rot = s.root.C0.Rotation
			s.root.Transform = rot:Inverse() * CFrame.new(0, -H.PROPAD_SEPANJE * sep, 0) * CFrame.Angles(0, 0, roll) * rot * s.root.Transform
		end

		-- struk i glava
		okreni(s.struk, Z.pogrb * rad((v.pogrb + 6 * sep) * sloj + dah), 0, 0)
		okreni(s.vrat, Z.vrat * rad(v.vrat * sloj) + drht(1), drht(2), 0)

		-- ruke: prigušen zamah, pa napred/uz telo i savijen lakat
		local zamah = 1 - (1 - v.zamahRuku) * sloj
		prigusi(s.lRame, zamah)
		prigusi(s.dRame, zamah)
		local napred = Z.rameNapred * rad(v.rameNapred * sloj)
		local unutra = Z.rameUnutra * rad(v.rameUnutra * sloj)
		okreni(s.lRame, napred + drht(3), 0, unutra)
		okreni(s.dRame, napred + drht(4), 0, -unutra)
		local lakat = Z.lakat * rad(v.lakat * sloj)
		okreni(s.lLakat, lakat, 0, 0)
		okreni(s.dLakat, lakat, 0, 0)
	end
end)
