--!strict
-- HororHod (LocalScript) -> StarterPlayer.StarterPlayerScripts
-- Proceduralni horor sloj preko animacije hoda (posle animatora, pre fizike: menja Motor6D.Transform).
-- Važi za sve likove u blizini, računa se na svakom klijentu iz istih podešavanja (HororStilovi),
-- pa svi vide isto. Vrednosti: HororStilovi.HOD; u Studiju klizači (panel BiracHoda) preko atributa "Hod_<kljuc>".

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

local KLJUCEVI = {"pogrb", "vrat", "rameNapred", "rameUnutra", "lakat", "lakatAnim", "zamahRuku",
	"drhtanje", "drhtanjeHz", "disanje", "disanjeHz", "ljuljanje", "sepanje", "trk"}
local NULA: {[string]: number} = {}
for _, k in KLJUCEVI do NULA[k] = 0 end
NULA.zamahRuku = 1
NULA.lakatAnim = 1
NULA.trk = 1

-- Zglob tela: Motor6D (staro) ili AnimationConstraint (novija Roblox tela). Oba imaju Transform.
type Zglob = any
local function jeZglob(m: Instance?): boolean
	return m ~= nil and (m:IsA("Motor6D") or m:IsA("AnimationConstraint"))
end
-- Rotacija okvira zgloba u roditeljskom delu (Motor6D.C0 ili Attachment0 kod AnimationConstraint)
local function okvirZgloba(m: Zglob): CFrame
	if m:IsA("Motor6D") then return m.C0.Rotation end
	local a0 = m.Attachment0
	return a0 and a0.CFrame.Rotation or CFrame.identity
end

type Stanje = {
	koren: BasePart, hum: Humanoid,
	root: Zglob, struk: Zglob?, vrat: Zglob?,
	lRame: Zglob?, dRame: Zglob?, lLakat: Zglob?, dLakat: Zglob?,
	v: {[string]: number}, seme: number,
}
local likovi: {[Model]: Stanje} = {}

local function motor(lik: Model, deo: string, ime: string): Zglob?
	local d = lik:FindFirstChild(deo)
	local m = d and d:FindFirstChild(ime)
	return jeZglob(m) and m or nil
end

local function dodajLik(lik: Model)
	task.spawn(function()
		local hum = lik:WaitForChild("Humanoid", 10) :: Humanoid?
		local koren = lik:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local donji = lik:WaitForChild("LowerTorso", 10)
		local root = donji and donji:WaitForChild("Root", 10)
		lik:WaitForChild("RightLowerArm", 10)
		if not (hum and koren and root and jeZglob(root)) or not lik.Parent then return end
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
-- botovi (tema TillDawn.Botovi): isti hod kao kod igrača
task.spawn(function()
	local td = game:GetService("ReplicatedStorage"):WaitForChild("TillDawn", 60)
	local f = td and td:WaitForChild("Botovi", 60)
	if f then
		require(f:WaitForChild("Ucesnici")).pratiBotove(function(bot)
			pratiIgraca(bot)
		end)
	end
end)

-- Ciljne vrednosti: M.HOD, u Studiju zamenjene atributima igrača "Hod_<kljuc>"
local c: {[string]: number} = {}
local function cilj(): {[string]: number}
	if ja:GetAttribute(H.ATR_UKLJUCEN) == false then return NULA end
	for _, k in KLJUCEVI do
		local a = ja:GetAttribute(H.ATR_PREFIKS .. k)
		c[k] = type(a) == "number" and a or (H.HOD :: any)[k]
	end
	c.zamahRuku /= 100
	c.lakatAnim /= 100
	c.sepanje /= 100
	c.trk /= 100
	return c
end

local rad = math.rad
local Z = H.ZNAK
-- Okret zadat u osama RODITELJSKOG dela (X desno, Y gore, -Z napred), oko zgloba.
-- C0 zgloba može biti zarotiran (npr. levo rame kod nekih tela), pa se okret prevodi u prostor zgloba.
local function okreni(m: Zglob?, rx: number, ry: number, rz: number)
	if m and (rx ~= 0 or ry ~= 0 or rz ~= 0) then
		local rot = okvirZgloba(m)
		m.Transform = rot:Inverse() * CFrame.Angles(rx, ry, rz) * rot * m.Transform
	end
end
local function prigusi(m: Zglob?, k: number)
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
			+ (1 - v.zamahRuku) + (1 - v.lakatAnim) < 0.05 then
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
			local rot = okvirZgloba(s.root)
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
		-- savijanje lakta iz animacije se prigušuje i u hodu (ne zavisi od "trk", važi uvek)
		prigusi(s.lLakat, v.lakatAnim)
		prigusi(s.dLakat, v.lakatAnim)
		local lakat = Z.lakat * rad(v.lakat * sloj)
		okreni(s.lLakat, lakat, 0, 0)
		okreni(s.dLakat, lakat, 0, 0)
	end
end)
