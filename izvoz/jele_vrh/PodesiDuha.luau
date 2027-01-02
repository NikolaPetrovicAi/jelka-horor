-- Podešavanje duha posle uvoza (Edit režim, Command Bar ili execute_luau). NIJE skripta igre. Ponovno pokretanje je bezbedno.
-- Pre toga: uvezen Vrh_Ghost.fbx bilo gde u ServerStorage.Uvoz_JeleRunda (MeshPart-ovi Vrh_Ghost i Vrh_Ghost_Sjaj).
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local KUTIJE = {
	Vrh_Ghost = { c = Vector3.new(0.1402, 0.6037, 0.1767), s = Vector3.new(0.2795, 0.4817, 0.2478) },
	Vrh_Ghost_Sjaj = { c = Vector3.new(0.0305, 0.4732, 0.0384), s = Vector3.new(0.9139, 1.0444, 0.7419) },
}
local cilj = RS.TillDawn.ModeliJela
local uvoz = SS:FindFirstChild("Uvoz_JeleRunda")
local function nadji(ime)
	for _, f in { uvoz, cilj } do
		for _, d in f:GetDescendants() do
			if d:IsA("MeshPart") and d.Name == ime then return d end
		end
	end
	error("NEMA " .. ime)
end
local izv = {}
local a, b = nadji("Vrh_Ghost"), nadji("Vrh_Ghost_Sjaj")
if a:GetAttribute("Okret") == nil then
	-- isto merenje kao PodesiJele_v2: položaj tela prema licu kaže da li je mreža okrenuta
	local k = a.Size.Y / KUTIJE.Vrh_Ghost.s.Y
	local v = (b.Position - a.Position) / k
	local e = KUTIJE.Vrh_Ghost_Sjaj.c - KUTIJE.Vrh_Ghost.c
	local g0, g180 = (v - e).Magnitude, (v - Vector3.new(-e.X, e.Y, -e.Z)).Magnitude
	local deoOkrenut = a.CFrame.LookVector.Z > 0.5
	local okret = if (g180 < g0) == deoOkrenut then 0 else 180
	table.insert(izv, string.format("razmera %.3f, greška 0° %.3f, 180° %.3f, Okret %d (folder %s)", k, g0, g180, okret, tostring(cilj:GetAttribute("Okret"))))
	if math.min(g0, g180) > 0.05 then table.insert(izv, "UPOZORENJE: okret nije jasan, proveriti okom") end
	a:SetAttribute("Okret", okret)
	b:SetAttribute("Okret", okret)
end
for ime, m in KUTIJE do
	local d = if ime == "Vrh_Ghost" then a else b
	local o = d.Size / m.s
	if math.max(o.X, o.Y, o.Z) / math.min(o.X, o.Y, o.Z) > 1.03 then table.insert(izv, "UPOZORENJE odnos strana " .. ime .. " " .. tostring(o)) end
	d.Size = m.s
	d.PivotOffset = CFrame.new()
	d.CFrame = CFrame.new(m.c)
	d.Anchored = true
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	for _, x in d:GetChildren() do x:Destroy() end
	if ime == "Vrh_Ghost_Sjaj" then
		d.Material = Enum.Material.Neon
		d.CastShadow = false
	else
		cilj.Vrh_Seeker:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = d
	end
	d.Parent = cilj
	table.insert(izv, "OK " .. ime)
end
print(table.concat(izv, "\n"))
return table.concat(izv, "\n")
