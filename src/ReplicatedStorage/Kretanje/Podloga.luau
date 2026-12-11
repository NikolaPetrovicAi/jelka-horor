--!strict
--[[
	PODLOGA  (ModuleScript "Podloga" u ReplicatedStorage.Kretanje) — SAMO KLIJENT

	Na čemu lik stoji: jedna reč za zvuk koraka (i druge efekte koraka).
	  Podloga.u(pozicija: Vector3, lik: Model?) -> vrsta, tipTla
	    vrsta:  "Sneg" | "DubokSneg" | "UtabanSneg" | "Iglice" | "Zemlja" | "Blato" | "Sljunak"
	            | "Kamen" | "Led" | "Drvo" | "Metal"
	    tip:    ime materijala terena (PodlogaTerena) ili tip iz Biomi; nil kad lik nije na terenu

	Kako:
	  1. Zrak naniže od pozicije stopala. Ako pogodi nešto što NIJE teren (pod kolibe, pilana,
	     platforma, kamion...), vrsta dolazi od materijala tog dela (Wood -> Drvo, Metal -> Metal ...).
	  2. Na terenu (workspace.Mapa.Teren: kolizija Kol_ je svuda Snow, pa materijal ništa ne govori)
	     vrsta dolazi iz Biomi.tipTla(x, z) — isti račun od kog su napravljene teksture terena —
	     a smet (Humanoid atribut Podloga = "Drift", piše ga KretanjeIgraca) je DubokSneg.
	  Mapa vidljivog materijala PodlogaTerena (ako postoji) ima prednost nad Biomi:
	  vidi IZ_MATERIJALA_TERENA ispod.
]]

local RS = game:GetService("ReplicatedStorage")

local Podloga = {}

local Biomi: any = nil
do
	local m = RS:WaitForChild("Biomi", 20)
	if m then
		local ok, r = pcall(require, m :: ModuleScript)
		if ok then
			Biomi = r
		end
	end
end

local Teren: Instance? = nil
task.spawn(function()
	local mapa = workspace:WaitForChild("Mapa", 60)
	Teren = mapa and mapa:WaitForChild("Teren", 60)
end)

-- tip tla iz Biomi -> vrsta zvuka
local IZ_TIPA: { [string]: string } = {
	Sneg = "Sneg",
	DubokSneg = "DubokSneg",
	UtabanSneg = "UtabanSneg",
	Iglice = "Iglice",
	Zemlja = "Zemlja",
	Kamen = "Kamen",
	Sljunak = "Sljunak",
	Led = "Led",
	Blato = "Blato",
	Kaldrma = "Kamen",
}

-- materijal dela koji nije teren -> vrsta zvuka
local IZ_MATERIJALA: { [Enum.Material]: string } = {
	[Enum.Material.Wood] = "Drvo",
	[Enum.Material.WoodPlanks] = "Drvo",
	[Enum.Material.Fabric] = "Drvo",
	[Enum.Material.Metal] = "Metal",
	[Enum.Material.CorrodedMetal] = "Metal",
	[Enum.Material.DiamondPlate] = "Metal",
	[Enum.Material.Foil] = "Metal",
	[Enum.Material.Snow] = "Sneg",
	[Enum.Material.Ice] = "Led",
	[Enum.Material.Glacier] = "Led",
	[Enum.Material.Glass] = "Led",
	[Enum.Material.Mud] = "Blato",
	[Enum.Material.Ground] = "Zemlja",
	[Enum.Material.Grass] = "Zemlja",
	[Enum.Material.LeafyGrass] = "Zemlja",
	[Enum.Material.Sand] = "Sljunak",
	[Enum.Material.Pebble] = "Sljunak",
	[Enum.Material.Salt] = "Sljunak",
}

local zrak = RaycastParams.new()
zrak.FilterType = Enum.RaycastFilterType.Exclude
zrak.IgnoreWater = true
zrak.RespectCanCollide = true

local iskljuceni: { Instance } = {}
local function iskljuci(lik: Model?)
	table.clear(iskljuceni)
	if lik then
		table.insert(iskljuceni, lik)
	end
	local o = workspace:FindFirstChild("OtisciKoraka_Lokalno")
	if o then
		table.insert(iskljuceni, o)
	end
	zrak.FilterDescendantsInstances = iskljuceni
end

-- Mapa vidljivog materijala terena (ReplicatedStorage.DetaljiOkoIgraca.PodlogaTerena, napravljena iz
-- pravih delova terena; ista koju koriste OtisciKoraka) ima prednost nad Biomi.
-- Ime materijala (G_Mat) -> vrsta zvuka. Materijal kog nema ovde ide na Biomi.
local IZ_MATERIJALA_TERENA: { [string]: string } = {
	Baza_Sneg_Utaban = "UtabanSneg",
	Baza_Kaldrma = "Kamen",
	Sever_Iglice_Gusto = "Iglice",
	Sever_Iglice_Sneg = "Sneg",
	Sever_Zemlja_Koren = "Zemlja",
	Istok_Kamen_Sljunak = "Sljunak",
	Istok_Led_Kamen = "Led",
	Istok_Kamen_Sneg = "Sneg",
	Jug_Sneg_Prljav = "UtabanSneg",
	Jug_Blato_Piljevina = "Blato",
	Jug_Kolotrazine = "UtabanSneg",
	Zapad_Sneg_Dubok = "DubokSneg",
	Zapad_Sneg_Trava = "Sneg",
	Zapad_Sneg_Kamen = "Sneg",
	Staza_Zemlja_Koren = "Zemlja",
	Staza_Makadam = "Sljunak",
	Staza_Sljunak = "Sljunak",
	Staza_Ploce_Sneg = "Kamen",
}
Podloga.IZ_MATERIJALA_TERENA = IZ_MATERIJALA_TERENA

local MapaTerena: any = nil
task.spawn(function()
	local k = RS:WaitForChild("DetaljiOkoIgraca", 30)
	local m = k and k:WaitForChild("PodlogaTerena", 30)
	if m then
		local ok, r = pcall(require, m :: ModuleScript)
		if ok then
			MapaTerena = r
		else
			warn("Podloga: PodlogaTerena ne radi, zvuk ide po Biomi:", r)
		end
	end
end)

-- vraća (vrsta, tip/materijal)
local function terena(x: number, z: number, ny: number?): (string?, string?)
	if MapaTerena then
		local ok, m = pcall(MapaTerena.materijal, x, z)
		if ok and type(m) == "string" and IZ_MATERIJALA_TERENA[m] then
			return IZ_MATERIJALA_TERENA[m], m
		end
	end
	if Biomi then
		local ok, t = pcall(Biomi.tipTla, x, z, ny)
		if ok and type(t) == "string" then
			return IZ_TIPA[t], t
		end
	end
	return nil, nil
end

function Podloga.u(poz: Vector3, lik: Model?): (string, string?)
	iskljuci(lik)
	local r = workspace:Raycast(poz + Vector3.new(0, 1.5, 0), Vector3.new(0, -4.5, 0), zrak)
	local naTerenu = true
	local ny: number? = nil
	if r then
		local t = Teren
		naTerenu = t ~= nil and r.Instance:IsDescendantOf(t)
		ny = r.Normal.Y
		if not naTerenu then
			if r.Instance == workspace.Terrain then
				naTerenu = r.Material == Enum.Material.Snow
			else
				return IZ_MATERIJALA[r.Material] or "Kamen", nil
			end
		end
	end
	if lik then
		local hum = lik:FindFirstChildOfClass("Humanoid")
		if hum and hum:GetAttribute("Podloga") == "Drift" then
			return "DubokSneg", "DubokSneg"
		end
	end
	local vrsta, tip = terena(poz.X, poz.Z, ny)
	return vrsta or "Sneg", tip
end

return Podloga
