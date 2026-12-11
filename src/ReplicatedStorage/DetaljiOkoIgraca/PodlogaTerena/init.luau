--!nocheck
--[[
	PODLOGA TERENA  (ModuleScript ReplicatedStorage.DetaljiOkoIgraca.PodlogaTerena)

	Kaže koji je VIDLJIVI materijal terena (G_Mat novog terena po biomima) na tački X,Z.
	Nevidljiva kolizija (Kol_) je svuda Snow, pa ona ne može da kaže gde je stvarno sneg.
	Mapa je napravljena u Studiju iz mesheva workspace.Mapa.Teren (11.12.2026): mreža 2x2 studa,
	u svakoj ćeliji materijal najvišeg vidljivog dela. Podaci su u StringValue-ovima u folderu
	Podaci (red po red, run-length: slovo materijala + dužina). Ako se teren zameni, mapu
	treba napraviti ponovo: alati/PodlogaTerena_napravi.luau (Studio, Edit).

	API:
	  M.materijal(x, z) -> ime materijala (npr. "Jug_Sneg_Prljav") ili nil van mape
]]

local M = {}

local Podaci = script:WaitForChild("Podaci")
local C = script:GetAttribute("Celija") or 2
local O = script:GetAttribute("Pocetak") or -1660
local N = script:GetAttribute("N") or 1660
local IMENA = string.split(script:GetAttribute("Materijali") or "", ",")

-- sirovi redovi (string po redu), raspakuju se tek kad zatrebaju
local sirovo = {}
for _, sv in ipairs(Podaci:GetChildren()) do
	if sv:IsA("StringValue") then
		local prvi = sv:GetAttribute("PrviRed") or 0
		local redovi = string.split(sv.Value, "\n")
		for k, r in ipairs(redovi) do
			sirovo[prvi + k - 1] = r
		end
	end
end

local raspakovano = {} -- red -> {pocetak = {...}, mat = {...}}
local function red(j)
	local r = raspakovano[j]
	if r then
		return r
	end
	local s = sirovo[j]
	if not s then
		return nil
	end
	local poc, mat = {}, {}
	local i = 0
	for slovo, duz in string.gmatch(s, "(%u)(%d+)") do
		poc[#poc + 1] = i
		mat[#mat + 1] = string.byte(slovo) - 65
		i += tonumber(duz)
	end
	r = { pocetak = poc, mat = mat }
	raspakovano[j] = r
	return r
end

function M.materijal(x, z)
	local i = math.floor((x - O) / C)
	local j = math.floor((z - O) / C)
	if i < 0 or j < 0 or i >= N or j >= N then
		return nil
	end
	local r = red(j)
	if not r then
		return nil
	end
	-- binarna pretraga poslednjeg niza koji počinje <= i
	local p = r.pocetak
	local lo, hi = 1, #p
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if p[mid] <= i then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local mi = r.mat[lo]
	if not mi or mi == 0 then
		return nil
	end
	return IMENA[mi]
end

return M
