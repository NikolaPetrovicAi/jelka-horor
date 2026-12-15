-- Till Dawn T2 v5: podešavanje uvezenih modela jela i saksija (Command Bar u Studiju, jednom posle uvoza).
-- NIJE skripta igre (ne ide u repo/Rojo). Ponovno pokretanje je bezbedno (ne pravi duplikate).
-- Pre pokretanja: upiši ID-jeve 4 slike atlasa Mladice_Prosto u SLIKE.
local SS = game:GetService("ServerStorage")
local SLIKE = { C = "rbxassetid://UPISI_Mladice_Prosto_ColorMap", N = "rbxassetid://UPISI_Mladice_Prosto_NormalMap",
	R = "rbxassetid://UPISI_Mladice_Prosto_RoughnessMap", M = "rbxassetid://UPISI_Mladice_Prosto_MetalnessMap" }
local VRSTE = {
	Blatnjava = { en = "Muddy Fir", sjaj = Color3.fromRGB(120, 128, 140), svetlo = nil, ruke = 0.932, pointLight = false, providna = false, obris = Color3.fromRGB(120, 128, 140) },
	Suva = { en = "Withered Fir", sjaj = Color3.fromRGB(120, 128, 140), svetlo = nil, ruke = 0.932, pointLight = false, providna = false, obris = Color3.fromRGB(120, 128, 140) },
	Snezna = { en = "Snowcap Fir", sjaj = Color3.fromRGB(120, 128, 140), svetlo = nil, ruke = 0.932, pointLight = false, providna = false, obris = Color3.fromRGB(120, 128, 140) },
	Sisarkasta = { en = "Pinecone Fir", sjaj = Color3.fromRGB(90, 230, 110), svetlo = nil, ruke = 1.141, pointLight = false, providna = false, obris = Color3.fromRGB(90, 230, 110) },
	Ledena = { en = "Frost Fir", sjaj = Color3.fromRGB(90, 230, 110), svetlo = nil, ruke = 1.141, pointLight = false, providna = false, obris = Color3.fromRGB(90, 230, 110) },
	Svetlucava = { en = "Flicker Fir", sjaj = Color3.fromRGB(90, 230, 110), svetlo = Color3.fromRGB(255, 170, 60), ruke = 1.141, pointLight = false, providna = false, obris = Color3.fromRGB(90, 230, 110) },
	Paucinasta = { en = "Cobweb Fir", sjaj = Color3.fromRGB(90, 230, 110), svetlo = nil, ruke = 1.141, pointLight = false, providna = false, obris = Color3.fromRGB(90, 230, 110) },
	Slatkis = { en = "Sugar Fir", sjaj = Color3.fromRGB(70, 150, 255), svetlo = Color3.fromRGB(255, 120, 160), ruke = 1.351, pointLight = false, providna = false, obris = Color3.fromRGB(70, 150, 255) },
	Testera = { en = "Sawtooth Fir", sjaj = Color3.fromRGB(70, 150, 255), svetlo = nil, ruke = 1.351, pointLight = false, providna = false, obris = Color3.fromRGB(70, 150, 255) },
	Kristalna = { en = "Crystal Fir", sjaj = Color3.fromRGB(70, 150, 255), svetlo = Color3.fromRGB(190, 110, 255), ruke = 1.351, pointLight = false, providna = false, obris = Color3.fromRGB(70, 150, 255) },
	Kostana = { en = "Bone Fir", sjaj = Color3.fromRGB(70, 150, 255), svetlo = nil, ruke = 1.351, pointLight = false, providna = false, obris = Color3.fromRGB(70, 150, 255) },
	Gljivarka = { en = "Glowcap Fir", sjaj = Color3.fromRGB(70, 150, 255), svetlo = Color3.fromRGB(120, 255, 120), ruke = 1.351, pointLight = false, providna = false, obris = Color3.fromRGB(70, 150, 255) },
	Srebrna = { en = "Silver Fir", sjaj = Color3.fromRGB(185, 90, 255), svetlo = nil, ruke = 1.664, pointLight = false, providna = false, obris = Color3.fromRGB(185, 90, 255) },
	Vostana = { en = "Candle Fir", sjaj = Color3.fromRGB(185, 90, 255), svetlo = Color3.fromRGB(255, 190, 90), ruke = 1.664, pointLight = false, providna = false, obris = Color3.fromRGB(185, 90, 255) },
	Ukleta = { en = "Haunted Fir", sjaj = Color3.fromRGB(185, 90, 255), svetlo = Color3.fromRGB(170, 225, 255), ruke = 1.664, pointLight = false, providna = true, obris = Color3.fromRGB(185, 90, 255) },
	Zlatna = { en = "Golden Fir", sjaj = Color3.fromRGB(255, 196, 60), svetlo = nil, ruke = 1.977, pointLight = true, providna = false, obris = Color3.fromRGB(255, 196, 60) },
	Aurora = { en = "Aurora Fir", sjaj = Color3.fromRGB(255, 196, 60), svetlo = Color3.fromRGB(90, 255, 180), ruke = 1.977, pointLight = true, providna = false, obris = Color3.fromRGB(255, 196, 60) },
	Meseceva = { en = "Moon Fir", sjaj = Color3.fromRGB(255, 196, 60), svetlo = Color3.fromRGB(205, 225, 255), ruke = 1.977, pointLight = true, providna = false, obris = Color3.fromRGB(255, 196, 60) },
	Senka = { en = "Shadow Fir", sjaj = Color3.fromRGB(255, 196, 60), svetlo = Color3.fromRGB(255, 255, 255), ruke = 1.977, pointLight = true, providna = false, obris = Color3.fromRGB(255, 196, 60) },
	Galaksija = { en = "Galaxy Fir", sjaj = Color3.fromRGB(255, 60, 60), svetlo = Color3.fromRGB(235, 240, 255), ruke = 2.291, pointLight = true, providna = false, obris = Color3.fromRGB(255, 60, 60) },
	Dijamantska = { en = "Diamond Fir", sjaj = Color3.fromRGB(255, 60, 60), svetlo = Color3.fromRGB(200, 245, 255), ruke = 2.291, pointLight = true, providna = false, obris = Color3.fromRGB(255, 60, 60) },
	Prastara = { en = "Elder Fir", sjaj = Color3.fromRGB(255, 255, 255), svetlo = Color3.fromRGB(255, 220, 150), ruke = 2.31, pointLight = true, providna = false, obris = Color3.fromRGB(255, 255, 255) },
}

local function sa(deo)
	local x = deo:FindFirstChildOfClass("SurfaceAppearance") or Instance.new("SurfaceAppearance")
	x.ColorMap = SLIKE.C; x.NormalMap = SLIKE.N; x.RoughnessMap = SLIKE.R; x.MetalnessMap = SLIKE.M
	x.AlphaMode = Enum.AlphaMode.Overlay
	x.Parent = deo
end

local function neon(s, boja, prov)
	s.Material = Enum.Material.Neon; s.Color = boja; s.Transparency = prov
	s.CastShadow = false; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false
end

local function pivotIRuke(model, deblo, ruke)
	model.PrimaryPart = deblo
	-- okvir _Deblo je centriran oko ose stabla (2 sićušna trougla 0.03 ispod dna grudve)
	local dno = deblo.CFrame * CFrame.new(0, -deblo.Size.Y / 2, 0)
	model.WorldPivot = CFrame.new(dno.Position) * (dno - dno.Position)
	-- sa PrimaryPart Roblox koristi PivotOffset dela; FBX donosi PivotOffset okrenut 90° -> uspravan pivot na dnu grudve
	deblo.PivotOffset = deblo.CFrame:ToObjectSpace(CFrame.new(dno.Position))
	if ruke then
		local a = deblo:FindFirstChild("Ruke") or Instance.new("Attachment")
		a.Name = "Ruke"; a.Position = Vector3.new(0, -deblo.Size.Y / 2 + ruke, 0); a.Parent = deblo
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if d ~= deblo and not d:FindFirstChild("Zavar") then
				local w = Instance.new("WeldConstraint"); w.Name = "Zavar"; w.Part0 = deblo; w.Part1 = d; w.Parent = d
			end
		end
	end
end

local jele = SS:WaitForChild("TillDawn"):WaitForChild("Jele")
local izvestaj = {}
for id, p in VRSTE do
	local m = jele:FindFirstChild("Jela_" .. id)
	if not m then table.insert(izvestaj, "NEMA Jela_" .. id); continue end
	local function deo(suf) return m:FindFirstChild("Jela_" .. id .. "_" .. suf, true) end
	local deblo = deo("Deblo")
	if not deblo then table.insert(izvestaj, "NEMA _Deblo u " .. id); continue end
	sa(deblo)
	deblo.CollisionFidelity = Enum.CollisionFidelity.Box
	local ig = deo("Iglice")
	if ig then
		sa(ig)
		ig.CanCollide = false; ig.CanQuery = false; ig.CanTouch = false
	end
	local sj = deo("Sjaj")
	if sj then
		neon(sj, p.sjaj, 0.55)   -- T6 menja budna 0.55 / spava 0.92
		if p.pointLight and not sj:FindFirstChildOfClass("PointLight") then
			local l = Instance.new("PointLight"); l.Color = p.sjaj; l.Range = 12; l.Brightness = 1; l.Shadows = false; l.Parent = sj
		end
	end
	local sv = deo("Svetlo")
	if sv then neon(sv, p.svetlo or Color3.new(1, 1, 1), 0.05) end
	if p.providna then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon then d.Transparency = 0.45 end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then d.RenderFidelity = Enum.RenderFidelity.Automatic end
	end
	-- obris u boji retkosti: Highlight je ugašen u šablonu; skripta jela u šumi pali ga samo na ~30 najbližih (Roblox limit 31)
	local h = m:FindFirstChild("Obris") or Instance.new("Highlight")
	h.Name = "Obris"; h.Adornee = m; h.FillTransparency = 1; h.OutlineTransparency = 0; h.OutlineColor = p.obris
	h.DepthMode = Enum.HighlightDepthMode.Occluded; h.Enabled = false; h.Parent = m
	m:SetAttribute("ObrisBoja", p.obris)
	m:SetAttribute("Lebdi", p.providna)
	m:SetAttribute("ImeEn", p.en)
	pivotIRuke(m, deblo, p.ruke)
	table.insert(izvestaj, "OK " .. id)
end
-- saksije: ServerStorage.TillDawn.Saksije.Saksija_Obicna / Saksija_Bound (jedinična veličina: grudva poluprečnika 1)
local sak = SS.TillDawn:FindFirstChild("Saksije")
if sak then
	for _, ime in { "Saksija_Obicna", "Saksija_Bound" } do
		local m = sak:FindFirstChild(ime)
		local d = m and m:FindFirstChild(ime, true)
		if d then
			sa(d)
			d.CollisionFidelity = Enum.CollisionFidelity.Box
			local s = m:FindFirstChild(ime .. "_Sjaj", true)
			if s then neon(s, Color3.fromRGB(255, 200, 90), 0.2) end
			pivotIRuke(m, d, nil)
			table.insert(izvestaj, "OK " .. ime)
		end
	end
end
print(table.concat(izvestaj, "\n"))
