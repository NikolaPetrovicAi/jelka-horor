--!strict
--[[
	ZVUK KORAKA PO PODLOZI  (LocalScript "ZvukKoraka" u StarterPlayer.StarterPlayerScripts)

	Svaki korak (ReplicatedStorage.Kretanje.SatKoraka.Korak, za SVE likove u blizini) pusti zvuk
	podloge na kojoj je stopalo: sneg, dubok sneg, utaban sneg, iglice, zemlja, blato, šljunak,
	kamen, led, drvo, metal. Podloga dolazi iz ReplicatedStorage.Kretanje.Podloga.
	Zvuk je 3D na mestu stopala (drugi igrači se čuju iz pravca u kom jesu, tiše što su dalje).
	Trčanje: glasnije i malo oštrije. Doskok posle pada: jači udarac obe noge.

	ZVUCI: SoundService.ZvukoviKoraka (Folder, postoji samo u Studio mestu, ne u repou)
	  Sound objekti po imenu "<Vrsta>_<broj>", npr. Sneg_01, Sneg_02, Sljunak_01, Drvo_03 ...
	  Bira se nasumičan zvuk vrste (nikad isti dva puta zaredom). Ako vrsta nema zvukove,
	  uzima se rezerva (REZERVA ispod), npr. Led -> Kamen.
	  Atributi foldera (opciono): Ukljuceno (true), Glasnoca (1.0), Daljina (90 studova).
	  Atribut na pojedinačnom Sound-u: Glasnoca (množi se sa glasnoćom vrste).
	ATLAS (glavni način, jedan upload): Sound "Atlas" u istom folderu = svi koraci u jednom fajlu
	  (pravi ga alati/zvuk_koraka_atlas.py). Atribut po vrsti, npr. Sneg = "0.050-0.261;0.561-0.773",
	  su delovi fajla (sekunde) za tu vrstu; pušta se jedan deo preko PlaybackRegion.
	Izvori i licence zvukova: faza7_zvuk_koraka/IZVORI.md na Nikolinom PC-u.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Kretanje = RS:WaitForChild("Kretanje")
local Sat: any = require(Kretanje:WaitForChild("SatKoraka") :: ModuleScript)
local Podloga: any = require(Kretanje:WaitForChild("Podloga") :: ModuleScript)

local LP = Players.LocalPlayer

-- glasnoća (osnova) i visina tona (opseg nasumično) po vrsti
type Vrsta = { v: number, p0: number, p1: number }
local VRSTE: { [string]: Vrsta } = {
	Sneg = { v = 0.55, p0 = 0.92, p1 = 1.06 },
	DubokSneg = { v = 0.65, p0 = 0.80, p1 = 0.92 },
	UtabanSneg = { v = 0.50, p0 = 0.95, p1 = 1.07 }, -- svoj snimak (Nikola 13.12.), ne ubrzan Sneg
	Iglice = { v = 0.45, p0 = 0.90, p1 = 1.06 },
	Zemlja = { v = 0.45, p0 = 0.88, p1 = 1.02 },
	Blato = { v = 0.55, p0 = 0.90, p1 = 1.05 },
	Sljunak = { v = 0.55, p0 = 0.92, p1 = 1.08 },
	Kamen = { v = 0.50, p0 = 0.92, p1 = 1.06 },
	Led = { v = 0.50, p0 = 1.08, p1 = 1.22 },
	Drvo = { v = 0.55, p0 = 0.90, p1 = 1.05 },
	Metal = { v = 0.45, p0 = 0.90, p1 = 1.05 },
}
local REZERVA: { [string]: { string } } = {
	DubokSneg = { "Sneg" },
	UtabanSneg = { "Sneg" },
	Iglice = { "Zemlja", "Sneg" },
	Zemlja = { "Iglice", "Blato", "Sneg" },
	Blato = { "Zemlja", "Sneg" },
	Sljunak = { "Kamen", "Sneg" },
	Kamen = { "Sljunak", "Sneg" },
	Led = { "Kamen", "Sneg" },
	Drvo = { "Kamen", "Sneg" },
	Metal = { "Kamen", "Drvo", "Sneg" },
	Sneg = { "UtabanSneg" },
	LedPuca = { "Led" },
}

local TRK_BRZINA = 14.5 -- isto kao OtisciKoraka (hod 12, trk 20)
local MAX_AKTIVNIH = 24

------------------------------------------------------------------ zvuci po vrsti
type Zvuk = { s: Sound, od: number?, do_: number? }
local Folder: Folder? = nil
local pocniUtisavanje: () -> () = function() end
local ZVUCI: { [string]: { Zvuk } } = {}

local function dodaj(vrsta: string, z: Zvuk)
	local t = ZVUCI[vrsta]
	if not t then
		t = {}
		ZVUCI[vrsta] = t
	end
	table.insert(t, z)
end

local function ucitajAtlas(a: Sound)
	-- izbaci stare delove ovog atlasa pa upiši iz atributa
	for _, t in ZVUCI do
		for k = #t, 1, -1 do
			if t[k].s == a then
				table.remove(t, k)
			end
		end
	end
	for vrsta, v in a:GetAttributes() do
		if type(v) == "string" and VRSTE[vrsta] then
			for od, do_ in string.gmatch(v, "([%d%.]+)%-([%d%.]+)") do
				local o, d = tonumber(od), tonumber(do_)
				if o and d and d > o then
					dodaj(vrsta, { s = a, od = o, do_ = d })
				end
			end
		end
	end
end

local function razvrstaj(s: Instance)
	if not s:IsA("Sound") then
		return
	end
	if s.Name == "Atlas" then
		ucitajAtlas(s)
		s.AttributeChanged:Connect(function()
			ucitajAtlas(s)
		end)
		return
	end
	local vrsta = string.match(s.Name, "^(%a+)_")
	if vrsta then
		dodaj(vrsta, { s = s })
	end
end

task.spawn(function()
	local f = SoundService:WaitForChild("ZvukoviKoraka", 60)
	if not f then
		warn("ZvukKoraka: nema SoundService.ZvukoviKoraka, koraci su bez zvuka")
		return
	end
	Folder = f :: Folder
	for _, s in f:GetChildren() do
		razvrstaj(s)
	end
	f.ChildAdded:Connect(razvrstaj)
	pocniUtisavanje()
end)

local function atr(ime: string, rez: any): any
	local f = Folder
	local v = f and f:GetAttribute(ime)
	if v == nil then
		return rez
	end
	return v
end

local poslednji: { [string]: Zvuk } = {}
local function izaberi(vrsta: string): Zvuk?
	local lista = ZVUCI[vrsta]
	if not lista or #lista == 0 then
		for _, r in REZERVA[vrsta] or {} do
			if ZVUCI[r] and #ZVUCI[r] > 0 then
				lista = ZVUCI[r]
				break
			end
		end
	end
	if not lista or #lista == 0 then
		return nil
	end
	local z = lista[math.random(1, #lista)]
	if #lista > 1 and z == poslednji[vrsta] then
		z = lista[(table.find(lista, z) :: number) % #lista + 1]
	end
	poslednji[vrsta] = z
	return z
end

------------------------------------------------------------------ puštanje
local aktivnih = 0
local function pusti(vrsta: string, poz: Vector3, jacina: number, ostrije: number)
	if aktivnih >= MAX_AKTIVNIH or jacina <= 0 then
		return
	end
	local z = izaberi(vrsta)
	if not z then
		return
	end
	local sablon = z.s
	local cfg = VRSTE[vrsta] or VRSTE.Sneg
	local a = Instance.new("Attachment")
	a.Name = "ZvukKoraka"
	a.WorldPosition = poz
	local s = sablon:Clone()
	for _, d in s:GetChildren() do
		d:Destroy()
	end
	if z.od and z.do_ then
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(z.od, z.do_)
		s.TimePosition = z.od
	end
	s.Volume = cfg.v * jacina * atr("Glasnoca", 1) * ((sablon:GetAttribute("Glasnoca") :: number?) or 1)
	s.PlaybackSpeed = (cfg.p0 + math.random() * (cfg.p1 - cfg.p0)) * ostrije
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 7
	s.RollOffMaxDistance = atr("Daljina", 90)
	s.Looped = false
	s.Parent = a
	a.Parent = workspace.Terrain
	aktivnih += 1
	local gotovo = false
	local function kraj()
		if gotovo then
			return
		end
		gotovo = true
		aktivnih -= 1
		a:Destroy()
	end
	s.Ended:Once(kraj)
	task.delay(4, kraj)
	s:Play()
end

------------------------------------------------------------------ Roblox-ov podrazumevani zvuk hoda
-- RbxCharacterSounds pravi "Running" (jedan isti zvuk za sve podloge) i "Landing" u
-- HumanoidRootPart; utišavamo ih da se ne čuju dupli koraci.
local UTISAJ = { Running = true, Landing = true }
local function utisaj(d: Instance)
	if d:IsA("Sound") and UTISAJ[d.Name] then
		d.Volume = 0
		d:GetPropertyChangedSignal("Volume"):Connect(function()
			if d.Volume ~= 0 then
				d.Volume = 0
			end
		end)
	end
end
local function lik(c: Model)
	for _, d in c:GetDescendants() do
		utisaj(d)
	end
	c.DescendantAdded:Connect(utisaj)
end
local function igrac(p: Player)
	if p.Character then
		lik(p.Character)
	end
	p.CharacterAdded:Connect(lik)
end
-- tek kad postoje naši zvuci (inače bi koraci bili potpuno tihi)
pocniUtisavanje = function()
	for _, p in Players:GetPlayers() do
		igrac(p)
	end
	Players.PlayerAdded:Connect(igrac)
end
if Folder then
	pocniUtisavanje()
end

------------------------------------------------------------------ koraci
local function daleko(poz: Vector3): boolean
	local kam = workspace.CurrentCamera
	return kam ~= nil and (kam.CFrame.Position - poz).Magnitude > atr("Daljina", 90)
end

-- atribut lika TD_KorakZvuk (tema Powerupi): 0 = bez zvuka, 1 = obično
local function tisina(lik: Model): number
	local v = lik:GetAttribute("TD_KorakZvuk")
	return if type(v) == "number" then v else 1
end

Sat.Korak:Connect(function(lik: Model, _stopalo: string, poz: Vector3, brzina: number)
	if atr("Ukljuceno", true) == false or daleko(poz) then
		return
	end
	local vrsta = Podloga.u(poz, lik)
	local trci = brzina > TRK_BRZINA
	local jacina = (trci and 1.35 or 1) * (0.9 + math.random() * 0.2)
	-- sopstveni koraci malo tiše od tuđih: u prvom licu su ti stopala najbliža
	if Players:GetPlayerFromCharacter(lik) == LP then
		jacina *= 0.85
	end
	pusti(vrsta, poz, jacina * tisina(lik), trci and 1.05 or 1)
end)

Sat.Doskok:Connect(function(lik: Model, brzinaPada: number)
	if atr("Ukljuceno", true) == false then
		return
	end
	local root = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = lik:FindFirstChildOfClass("Humanoid")
	if not root or not hum or daleko(root.Position) then
		return
	end
	local poz = root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)
	local vrsta = Podloga.u(poz, lik)
	local jacina = math.clamp(brzinaPada / 30, 1.2, 2) * tisina(lik)
	local desno = root.CFrame.RightVector * 0.5
	pusti(vrsta, poz - desno, jacina, 0.88)
	task.delay(0.05, pusti, vrsta, poz + desno, jacina * 0.9, 0.92)
end)
