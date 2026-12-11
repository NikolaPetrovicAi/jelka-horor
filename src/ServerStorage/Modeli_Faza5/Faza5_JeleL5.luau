--!strict
--[[
	Faza5_JeleL5 (ModuleScript, pokreće se iz Command Bar-a u Studiju, ne u igri)

	Zamenjuje obične (statične) iglice Mlade i Obične jele na mapi novom verzijom L5,
	koja izgleda kao detaljna N4 jela (isti atlas Grane_Jela, iste grane na istim mestima),
	da se zamena u GranjeSavija skoro ne primeti.

	Pre pokretanja (vidi /mnt/project-files/faza5_jela_l5/UPUTSTVO.md):
	  ServerStorage.JeleL5 sadrži dva MeshPart-a iz uvoza:
	    Drvo_Jela_Mlada_01_Iglice_L5, Drvo_Jela_Obicna_01_Iglice_L5
	  (SurfaceAppearance nije potreban, ovaj modul ga stavlja sam).

	Command Bar:
	  local J = require(game.ServerStorage.Modeli_Faza5.Faza5_JeleL5)
	  print(J.status())      -- koliko jela ima i koliko je već zamenjeno
	  print(J.zameni())      -- zameni sve (stare iglice idu u ServerStorage.JeleL5_StareIglice)
	  print(J.vrati())       -- vrati stare iglice (ako nešto ne valja)
]]

local ServerStorage = game:GetService("ServerStorage")

local J = {}

-- Grane_Jela atlas (isti kao N4 jele, otpremljen 5.12.)
local SLIKE = {
	ColorMap = "rbxassetid://133941031783977",
	NormalMap = "rbxassetid://117486358070327",
	RoughnessMap = "rbxassetid://131556296557625",
}

local VRSTE = { "Drvo_Jela_Mlada_01", "Drvo_Jela_Obicna_01" }

local function folder(ime: string): Folder
	local f = ServerStorage:FindFirstChild(ime)
	if not f then
		local nov = Instance.new("Folder")
		nov.Name = ime
		nov.Parent = ServerStorage
		f = nov
	end
	return f :: Folder
end

local function sablon(vrsta: string): MeshPart?
	local f = ServerStorage:FindFirstChild("JeleL5")
	if not f then
		return nil
	end
	local p = f:FindFirstChild(vrsta .. "_Iglice_L5", true)
	if p and p:IsA("MeshPart") then
		return p
	end
	return nil
end

-- sve statične iglice date vrste na mapi (Workspace) i u šablonima za postavljanje (Modeli_Faza5)
local function stareIglice(vrsta: string): { MeshPart }
	local l: { MeshPart } = {}
	local ime = vrsta .. "_Iglice"
	local izvori: { Instance } = { workspace }
	local mf = ServerStorage:FindFirstChild("Modeli_Faza5")
	if mf then
		table.insert(izvori, mf)
	end
	for _, izvor in izvori do
		for _, d in izvor:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == ime and d:GetAttribute("L5") == nil then
				local m = d.Parent
				-- preskoči lokalne kopije skripti (GranjeSavija) i šablone za savijanje
				if m and m:IsA("Model") and m.Name == vrsta then
					table.insert(l, d)
				end
			end
		end
	end
	return l
end

function J.status(): string
	local s = {}
	for _, v in VRSTE do
		local stare = #stareIglice(v)
		local nove = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("MeshPart") and d:GetAttribute("L5") == v then
				nove += 1
			end
		end
		table.insert(s, string.format("%s: stare %d, L5 %d, šablon %s", v, stare, nove, sablon(v) and "ima" or "NEMA"))
	end
	return table.concat(s, " | ")
end

local function pripremi(s: MeshPart, vrsta: string)
	for _, d in s:GetChildren() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	local sa = Instance.new("SurfaceAppearance")
	sa.Name = "Grane_Jela"
	sa.ColorMap = SLIKE.ColorMap
	sa.NormalMap = SLIKE.NormalMap
	sa.RoughnessMap = SLIKE.RoughnessMap
	sa.AlphaMode = Enum.AlphaMode.Transparency
	sa.Parent = s
	s.DoubleSided = false -- kartice su već dvostrane u modelu
	s:SetAttribute("L5", vrsta)
end

function J.zameni(): string
	local stareF = folder("JeleL5_StareIglice")
	local ukupno = 0
	for _, v in VRSTE do
		local s = sablon(v)
		if not s then
			return "NEMA šablona ServerStorage.JeleL5." .. v .. "_Iglice_L5 – prvo uvezi FBX"
		end
		pripremi(s, v)
		local n = 0
		for _, stara in stareIglice(v) do
			local nova = s:Clone()
			nova.Name = stara.Name -- isto ime: GranjeSavija traži "Iglice" u imenu
			nova.Size = stara.Size -- isti okvir kao v4 iglice, pa skala ostaje ista
			nova.CFrame = stara.CFrame
			nova.Anchored = true
			nova.CanCollide = stara.CanCollide
			nova.CanTouch = stara.CanTouch
			nova.CanQuery = stara.CanQuery
			nova.CastShadow = stara.CastShadow
			nova.Locked = stara.Locked
			nova.Parent = stara.Parent
			-- stara ide u rezervu sa oznakom gde je bila
			local ref = Instance.new("ObjectValue")
			ref.Name = "Bila_U"
			ref.Value = nova
			ref.Parent = stara
			stara.Parent = stareF
			n += 1
			if n % 300 == 0 then
				task.wait()
			end
		end
		ukupno += n
	end
	return "zamenjeno " .. ukupno .. " | " .. J.status()
end

function J.vrati(): string
	local stareF = ServerStorage:FindFirstChild("JeleL5_StareIglice")
	if not stareF then
		return "nema rezerve"
	end
	local n = 0
	for _, stara in stareF:GetChildren() do
		local ref = stara:FindFirstChild("Bila_U")
		if ref and ref:IsA("ObjectValue") and ref.Value and ref.Value.Parent then
			local nova = ref.Value :: Instance
			stara.Parent = nova.Parent
			nova:Destroy()
			ref:Destroy()
			n += 1
		end
	end
	return "vraćeno " .. n .. " | " .. J.status()
end


----------------------------------------------------------------------------------------------------
-- Senka Obične 33 % (11.12., nit „Ujednači senku malih jela”)
-- Nikola u probi: Obična sa senkom od trećine grana izgleda kao Velika, Mlada ostaje ista.
-- Šabloni (uvoz iz izvoz/jele_l5_senka33): ServerStorage.JeleL5_Senka sadrži
--   Drvo_Jela_Obicna_01_Iglice_L5           – trećina grana, BACA senku
--   Drvo_Jela_Obicna_01_Iglice_L5_BezSenke  – ostale grane, NE baca senku
-- Zajedno izgledaju tačno kao sadašnja L5 Obična. Svaka L5 Obična na mapi dobija ta 2 dela;
-- stari deo ide u ServerStorage.JeleL5_Senka_Stare (J.vratiSenku() vraća).
--   print(J.senkaObicne())
--   print(J.vratiSenku())
----------------------------------------------------------------------------------------------------
local OBICNA = "Drvo_Jela_Obicna_01"

local function sablonSenka(ime: string): MeshPart?
	local f = ServerStorage:FindFirstChild("JeleL5_Senka")
	local p = f and f:FindFirstChild(ime, true)
	if p and p:IsA("MeshPart") then
		return p
	end
	return nil
end

function J.senkaObicne(): string
	local sA = sablonSenka(OBICNA .. "_Iglice_L5")
	local sB = sablonSenka(OBICNA .. "_Iglice_L5_BezSenke")
	if not sA or not sB then
		return "NEMA šablona u ServerStorage.JeleL5_Senka – prvo uvezi FBX iz izvoz/jele_l5_senka33"
	end
	pripremi(sA, OBICNA)
	pripremi(sB, OBICNA)
	local stareF = folder("JeleL5_Senka_Stare")
	local izvori: { Instance } = { workspace }
	local mf = ServerStorage:FindFirstChild("Modeli_Faza5")
	if mf then
		table.insert(izvori, mf)
	end
	local lista: { MeshPart } = {}
	for _, izvor in izvori do
		for _, d in izvor:GetDescendants() do
			if d:IsA("MeshPart") and d:GetAttribute("L5") == OBICNA and d:GetAttribute("Senka33") == nil then
				table.insert(lista, d)
			end
		end
	end
	local n = 0
	for _, stara in lista do
		local a = sA:Clone()
		local b = sB:Clone()
		a.Name = stara.Name
		b.Name = stara.Name .. "_BezSenke"
		for _, nova in { a, b } do
			nova.Size = stara.Size
			nova.CFrame = stara.CFrame
			nova.Anchored = true
			nova.CanCollide = stara.CanCollide
			nova.CanTouch = stara.CanTouch
			nova.CanQuery = stara.CanQuery
			nova.Locked = stara.Locked
			nova:SetAttribute("Senka33", true)
		end
		a.CastShadow = stara.CastShadow
		b.CastShadow = false
		a.Parent = stara.Parent
		b.Parent = stara.Parent
		local ref = Instance.new("ObjectValue")
		ref.Name = "Bila_U"
		ref.Value = a
		ref.Parent = stara
		stara.Parent = stareF
		n += 1
		if n % 300 == 0 then
			task.wait()
		end
	end
	return string.format("Obična: %d jela dobilo senku od trećine grana", n)
end

function J.vratiSenku(): string
	local stareF = ServerStorage:FindFirstChild("JeleL5_Senka_Stare")
	if not stareF then
		return "nema rezerve"
	end
	local n = 0
	for _, stara in stareF:GetChildren() do
		local ref = stara:FindFirstChild("Bila_U")
		if ref and ref:IsA("ObjectValue") and ref.Value and ref.Value.Parent then
			local a = ref.Value :: Instance
			local roditelj = a.Parent
			local b = roditelj and roditelj:FindFirstChild(a.Name .. "_BezSenke")
			stara.Parent = roditelj
			if b then
				b:Destroy()
			end
			a:Destroy()
			ref:Destroy()
			n += 1
		end
	end
	return "vraćeno " .. n
end

return J
