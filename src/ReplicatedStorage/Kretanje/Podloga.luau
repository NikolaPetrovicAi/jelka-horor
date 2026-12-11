--!strict
--[[
	PODLOGA  (ModuleScript "Podloga" u ReplicatedStorage.Kretanje) — SAMO KLIJENT

	Na čemu lik stoji: jedna reč za zvuk koraka (i druge efekte koraka).
	  Podloga.u(pozicija: Vector3, lik: Model?) -> vrsta, tipTla
	    vrsta:  "Sneg" | "DubokSneg" | "UtabanSneg" | "Iglice" | "Zemlja" | "Blato" | "Sljunak"
	            | "Kamen" | "Led" | "Drvo" | "Metal"
	    tipTla: tačan tip iz Biomi (ili nil kad lik nije na terenu, npr. pod građevine)

	Kako:
	  1. Zrak naniže od pozicije stopala. Ako pogodi nešto što NIJE teren (pod kolibe, pilana,
	     platforma, kamion...), vrsta dolazi od materijala tog dela (Wood -> Drvo, Metal -> Metal ...).
	  2. Na terenu (workspace.Mapa.Teren: kolizija Kol_ je svuda Snow, pa materijal ništa ne govori)
	     vrsta dolazi iz Biomi.tipTla(x, z) — isti račun od kog su napravljene teksture terena —
	     a smet (Humanoid atribut Podloga = "Drift", piše ga KretanjeIgraca) je DubokSneg.
	  Mapa vidljivog materijala (ako postoji) ima prednost: vidi PODLOGA_MAPA ispod.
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

-- Mapa vidljivog materijala (nit „otisci samo na snegu”): ako postoji modul sa funkcijom
-- tipTla(x, z) -> string (vrednosti kao Biomi.TIPOVI_TLA), koristi se umesto Biomi.
local PODLOGA_MAPA: any = nil
function Podloga.postaviMapu(m: any)
	PODLOGA_MAPA = m
end

local function tipTerena(x: number, z: number, ny: number?): string?
	if PODLOGA_MAPA and PODLOGA_MAPA.tipTla then
		local ok, t = pcall(PODLOGA_MAPA.tipTla, x, z)
		if ok and type(t) == "string" then
			return t
		end
	end
	if Biomi then
		local ok, t = pcall(Biomi.tipTla, x, z, ny)
		if ok then
			return t
		end
	end
	return nil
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
	local tip = tipTerena(poz.X, poz.Z, ny)
	if not tip then
		return "Sneg", nil
	end
	return IZ_TIPA[tip] or "Sneg", tip
end

return Podloga
