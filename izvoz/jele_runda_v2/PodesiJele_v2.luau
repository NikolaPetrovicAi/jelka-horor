-- Jele v2: podešavanje posle uvoza FBX-ova (Command Bar ili execute_luau u Studiju, u Edit režimu).
-- NIJE skripta igre, ne ide u src/. Ponovno pokretanje je bezbedno.
-- Pre toga: uvezene modele (8 FBX) staviti u ServerStorage.Uvoz_JeleRunda, bilo kako ugnježdene. Imena MeshPart-ova ne menjati.
-- Rezultat: ReplicatedStorage.TillDawn.ModeliJela (19 MeshPart-ova, atlas, Neon, tačna veličina).
-- PRIKAZ = Vector3 mesto: složi svih 12 jela u workspace.Proba_Jele_v2 (samo za snimak, posle OBRISATI pre čuvanja); nil = bez prikaza.
local PRIKAZ: Vector3? = nil

local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local SLIKE = { C = "rbxassetid://116211232002607", N = "rbxassetid://103551453972381", R = "rbxassetid://137701466776959", M = "rbxassetid://94643591743023" }
local BOJA = { Seeker = Color3.fromRGB(255, 190, 30), Listener = Color3.fromRGB(255, 28, 40), Wardrobe = Color3.fromRGB(20, 225, 255) }
-- centar i veličina od pivota modela, studovi, Roblox ose (mere_v2.py)
local KUTIJE = {
	Prsten_Nivo = { c = { 0, 0, 0 }, s = { 2.0621, 0.06, 2.0621 } },
	Telo_Istok_Deblo = { c = { 0, 1.2671, 0 }, s = { 1.2869, 2.5943, 1.2869 } },
	Telo_Istok_Iglice = { c = { 0.0607, 1.6724, 0.008 }, s = { 2.5389, 2.553, 2.6108 } },
	Telo_Istok_Sjaj = { c = { 0.0261, 1.4661, 0.0476 }, s = { 2.8692, 2.2403, 2.4898 } },
	Telo_Jug_Deblo = { c = { 0, 1.2684, 0 }, s = { 1.2495, 2.5969, 1.2495 } },
	Telo_Jug_Iglice = { c = { 0.076, 1.9535, 0.0756 }, s = { 2.526, 1.9908, 2.3423 } },
	Telo_Jug_Sjaj = { c = { 0.2966, 1.5876, 0.0724 }, s = { 2.4266, 2.4822, 1.909 } },
	Telo_Sever_Deblo = { c = { 0, 1.269, 0 }, s = { 1.2502, 2.5981, 1.2502 } },
	Telo_Sever_Iglice = { c = { 0.0554, 1.5755, -0.0168 }, s = { 2.1316, 2.747, 2.2388 } },
	Telo_Sever_Sjaj = { c = { 0.0615, 1.3871, -0.0286 }, s = { 2.1526, 2.2182, 2.3016 } },
	Telo_Zapad_Deblo = { c = { 0, 1.2677, 0 }, s = { 1.257, 2.5954, 1.257 } },
	Telo_Zapad_Iglice = { c = { -0.1788, 1.5324, 0.0926 }, s = { 2.4933, 2.8331, 2.3477 } },
	Telo_Zapad_Sjaj = { c = { -0.2614, 1.6099, 0.0118 }, s = { 2.6259, 2.7433, 2.4532 } },
	Vrh_Listener = { c = { 0.0144, 0.3969, 0.0248 }, s = { 0.6216, 0.8919, 0.6423 } },
	Vrh_Listener_Sjaj = { c = { 0, 0.4702, 0 }, s = { 1.2318, 1.0102, 0.9903 } },
	Vrh_Seeker = { c = { 0, 0.4755, 0 }, s = { 0.7404, 0.9511, 0.7404 } },
	Vrh_Seeker_Sjaj = { c = { 0, 0.3261, 0 }, s = { 0.496, 0.5148, 0.496 } },
	Vrh_Wardrobe = { c = { 0, 0.4766, 0 }, s = { 0.9744, 0.8355, 0.8231 } },
	Vrh_Wardrobe_Sjaj = { c = { 0, 0.7077, 0 }, s = { 0.9636, 1.2809, 0.8082 } },
}
-- gde na telo ide pivot vrha
local VRH = {
	Sever = { 0.05, 2.94, 0.005 },
	Istok = { 0.06, 2.94, 0.034 },
	Jug = { 0.01, 2.94, 0.066 },
	Zapad = { -0.041, 2.94, 0.039 },
}

local td = RS:WaitForChild("TillDawn")
local cilj = td:FindFirstChild("ModeliJela") or Instance.new("Folder")
cilj.Name = "ModeliJela"
cilj.Parent = td
local uvoz = SS:FindFirstChild("Uvoz_JeleRunda")
local izv = {}
local function pisi(s) table.insert(izv, s) end

local function nadji(ime)
	for _, f in { cilj, uvoz } do
		for _, d in f:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == ime then return d end
		end
	end
	return nil
end

-- 1. da li je uvoz okrenuo modele za 180°: položaj _Sjaj prema _Deblo iz fajla i iz Studija
if uvoz and cilj:GetAttribute("Okret") == nil then
	local za, protiv = 0, 0
	for biom in VRH do
		local d, s = nadji(`Telo_{biom}_Deblo`), nadji(`Telo_{biom}_Sjaj`)
		if d and s and d.Parent == s.Parent then
			local k = d.Size.Y / KUTIJE[`Telo_{biom}_Deblo`].s[2]
			local v = (s.Position - d.Position) / k
			local a, b = KUTIJE[`Telo_{biom}_Sjaj`].c, KUTIJE[`Telo_{biom}_Deblo`].c
			local e = Vector3.new(a[1] - b[1], a[2] - b[2], a[3] - b[3])
			local g0, g180 = (v - e).Magnitude, (v - Vector3.new(-e.X, e.Y, -e.Z)).Magnitude
			pisi(string.format("%s: razmera uvoza %.3f, greška za 0° %.3f, za 180° %.3f", biom, k, g0, g180))
			-- posle ovoga delovi dobijaju CFrame bez okreta, pa se okret samog dela oduzima: ostaje okret mreže
			local deoOkrenut = d.CFrame.LookVector.Z > 0.5
			pisi(string.format("   CFrame dela: pogled %.1f %.1f %.1f", d.CFrame.LookVector.X, d.CFrame.LookVector.Y, d.CFrame.LookVector.Z))
			if (g180 < g0) == deoOkrenut then za += 1 else protiv += 1 end
		end
	end
	if za + protiv == 0 or (za > 0 and protiv > 0) then
		pisi("UPOZORENJE: okret nije jasan, proveriti okom pre upotrebe")
	else
		cilj:SetAttribute("Okret", if protiv > 0 then 180 else 0)
	end
end
pisi("Okret = " .. tostring(cilj:GetAttribute("Okret")))

-- 2. delovi: provera veličine, atlas ili Neon, pa u ModeliJela
for ime, m in KUTIJE do
	local d = nadji(ime)
	if not d then pisi("NEMA " .. ime); continue end
	local s = Vector3.new(m.s[1], m.s[2], m.s[3])
	local o = d.Size / s
	local mn, mx = math.min(o.X, o.Y, o.Z), math.max(o.X, o.Y, o.Z)
	if mx / mn > 1.03 then pisi(string.format("UPOZORENJE %s: odnos strana ne odgovara (%.3f %.3f %.3f)", ime, o.X, o.Y, o.Z)) end
	d.Size = s
	d.PivotOffset = CFrame.new()
	d.CFrame = CFrame.new(m.c[1], m.c[2], m.c[3])
	d.Anchored = true
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	d.RenderFidelity = Enum.RenderFidelity.Automatic
	if ime:find("_Sjaj") or ime == "Prsten_Nivo" then
		d.Material = Enum.Material.Neon
		d.CastShadow = false
	else
		local x = d:FindFirstChildOfClass("SurfaceAppearance") or Instance.new("SurfaceAppearance")
		x.ColorMap = SLIKE.C
		x.NormalMap = SLIKE.N
		x.RoughnessMap = SLIKE.R
		x.MetalnessMap = SLIKE.M
		x.AlphaMode = Enum.AlphaMode.Overlay
		x.Parent = d
	end
	d.Parent = cilj
	pisi("OK " .. ime)
end

-- 3. prikaz 12 jela
if PRIKAZ then
	local stari = workspace:FindFirstChild("Proba_Jele_v2")
	if stari then stari:Destroy() end
	local grupa = Instance.new("Folder")
	grupa.Name = "Proba_Jele_v2"
	grupa.Parent = workspace
	local okret = CFrame.Angles(0, math.rad(cilj:GetAttribute("Okret") or 0), 0)
	local red = 0
	for _, biom in { "Sever", "Istok", "Jug", "Zapad" } do
		for kol, vrsta in { "Seeker", "Listener", "Wardrobe" } do
			local jela = Instance.new("Model")
			jela.Name = `Jela_{biom}_{vrsta}`
			local dno = CFrame.new(PRIKAZ + Vector3.new((kol - 2) * 6, 0, red * 6))
			local v = VRH[biom]
			local function stavi(ime, osnova)
				local sab = cilj:FindFirstChild(ime)
				if not sab then return nil end
				local d = sab:Clone()
				local c = KUTIJE[ime].c
				d.CFrame = osnova * CFrame.new(c[1], c[2], c[3]) * okret
				if d.Material == Enum.Material.Neon then d.Color = BOJA[vrsta] end
				d.Parent = jela
				return d
			end
			for _, suf in { "Deblo", "Iglice", "Sjaj" } do stavi(`Telo_{biom}_{suf}`, dno) end
			local vrh = dno * CFrame.new(v[1], v[2], v[3])
			stavi(`Vrh_{vrsta}`, vrh)
			local sjaj = stavi(`Vrh_{vrsta}_Sjaj`, vrh)
			if sjaj then
				local l = Instance.new("PointLight")
				l.Color = BOJA[vrsta]
				l.Range = 14
				l.Brightness = 2
				l.Shadows = false
				l.Parent = sjaj
			end
			local h = Instance.new("Highlight")
			h.Name = "Obris"
			h.FillTransparency = 1
			h.OutlineColor = BOJA[vrsta]
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Parent = jela
			jela.Parent = grupa
		end
		red += 1
	end
	pisi("PRIKAZ: 12 jela u workspace.Proba_Jele_v2, obrisati pre čuvanja")
end
print(table.concat(izv, "\n"))
return table.concat(izv, "\n")
