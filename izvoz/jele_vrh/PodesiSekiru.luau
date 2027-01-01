-- Podešavanje sekire posle uvoza (Edit režim, Command Bar ili execute_luau). NIJE skripta igre. Ponovno pokretanje je bezbedno.
-- Pre toga: uvezen Vrh_Axe.fbx bilo gde u ServerStorage.Uvoz_JeleRunda (MeshPart-ovi Vrh_Axe i Vrh_Axe_Sjaj).
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local KUTIJE = {
	Vrh_Axe = { c = Vector3.new(0.0968, 0.5423, -0.0712), s = Vector3.new(0.7951, 1.2317, 0.6681) },
	Vrh_Axe_Sjaj = { c = Vector3.new(0.2994, 0.6659, -0.1968), s = Vector3.new(0.6034, 1.2492, 0.5699) },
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
local a, b = nadji("Vrh_Axe"), nadji("Vrh_Axe_Sjaj")
if a:GetAttribute("Okret") == nil then
	-- isto merenje kao PodesiJele_v2: položaj oštrice prema dršci kaže da li je mreža okrenuta
	local k = a.Size.Y / KUTIJE.Vrh_Axe.s.Y
	local v = (b.Position - a.Position) / k
	local e = KUTIJE.Vrh_Axe_Sjaj.c - KUTIJE.Vrh_Axe.c
	local g0, g180 = (v - e).Magnitude, (v - Vector3.new(-e.X, e.Y, -e.Z)).Magnitude
	local deoOkrenut = a.CFrame.LookVector.Z > 0.5
	local okret = if (g180 < g0) == deoOkrenut then 0 else 180
	table.insert(izv, string.format("razmera %.3f, greška 0° %.3f, 180° %.3f, Okret %d (folder %s)", k, g0, g180, okret, tostring(cilj:GetAttribute("Okret"))))
	if math.min(g0, g180) > 0.05 then table.insert(izv, "UPOZORENJE: okret nije jasan, proveriti okom") end
	a:SetAttribute("Okret", okret)
	b:SetAttribute("Okret", okret)
end
for ime, m in KUTIJE do
	local d = if ime == "Vrh_Axe" then a else b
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
	if ime == "Vrh_Axe_Sjaj" then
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
