--[[
	Zamena centralnih komada terena (X4..X7, Y4..Y7) posle baze 4×4 (nit trga, 21.12.2026).
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.

	Novo: tlo bioma počinje odmah iza ograde baze (±146), staze idu od trga (66) kroz bazu do stare trake.
	FBX: izvoz/teren_baza/TerenBaza_Red04..07.fbx (upload kao Model asset, kao nit G), pozicije: izvoz/teren_baza/pozicije.json.

	Koraci:
	  1) _G.TB.izvestaj()                       -- šta će se zameniti (ništa ne menja)
	  2) za svaki uvezeni model (LoadAsset):  _G.TB.postavi(model, pozicijeJson)
	        model = Model sa MeshPart-ovima imena Teren_X?_Y?_<mat>; pozicijeJson = ceo sadržaj pozicije.json
	        Delovi idu u novi folder workspace.Mapa.Teren.Baza4x4_Novo (dok se ne potvrdi)
	  3) _G.TB.zameni()                         -- stare Teren_X{4..7}_Y{4..7}_* -> ServerStorage.Teren_Rezerva_Baza4x4,
	                                               nove na njihovo mesto; trake (PrelaziTla) sa "Baza" u r<420 -> rezerva
	  4) _G.TB.vrati()                          -- obrnuto (ako nešto ne valja)
	  Posle: alati/PodlogaTerena_napravi.luau (mapa podloge za korake), pa sačuvati mesto.
]]

local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local TB = {}

local function jeCentralni(ime: string): boolean
	local x, y = ime:match("^Teren_X(%d+)_Y(%d+)_")
	x, y = tonumber(x), tonumber(y)
	return x ~= nil and y ~= nil and x >= 4 and x <= 7 and y >= 4 and y <= 7
end

local function teren(): Instance
	return workspace.Mapa.Teren
end

-- šablon svojstava po materijalu: postojeći vidljivi deo sa istim G_Mat (ili istim MaterialVariant)
local function sablon(mat: string): MeshPart?
	for _, d in teren():GetDescendants() do
		if d:IsA("MeshPart") and (d:GetAttribute("G_Mat") == mat or d.MaterialVariant == mat) and not d.Name:match("^Kol_") then
			return d
		end
	end
	return nil
end

function TB.izvestaj()
	local stari, roditelji = 0, {}
	for _, d in teren():GetDescendants() do
		if d:IsA("MeshPart") and jeCentralni(d.Name) then
			stari += 1
			roditelji[d.Parent:GetFullName()] = (roditelji[d.Parent:GetFullName()] or 0) + 1
		end
	end
	print(("[TerenBaza] starih centralnih delova: %d"):format(stari))
	for k, v in roditelji do print("   u", k, v) end
	local pt = workspace.Mapa:FindFirstChild("PrelaziTla")
	local tr = 0
	if pt then
		for _, d in pt:GetDescendants() do
			if d:IsA("BasePart") and d.Name:find("Baza") then
				local p = d.Position
				if p.X * p.X + p.Z * p.Z < 420 * 420 then tr += 1 end
			end
		end
	end
	print(("[TerenBaza] traka sa Baza u r<420: %d"):format(tr))
	for _, mat in { "Staza_Zemlja_Koren", "Staza_Sljunak", "Staza_Makadam", "Staza_Ploce_Sneg", "Baza_Sneg_Utaban", "Baza_Kaldrma" } do
		print("   šablon", mat, sablon(mat) and sablon(mat):GetFullName() or "NEMA")
	end
	return stari, tr
end

function TB.postavi(model: Instance, pozicijeJson: string)
	local poz = HttpService:JSONDecode(pozicijeJson).pozicije
	local cilj = teren():FindFirstChild("Baza4x4_Novo") or Instance.new("Folder")
	cilj.Name = "Baza4x4_Novo"; cilj.Parent = teren()
	local n, bez = 0, {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then
			local info = poz[d.Name]
			if not info then table.insert(bez, d.Name); continue end
			local s = sablon(info.mat)
			d.Anchored = true
			d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			d.Color = Color3.new(1, 1, 1)
			if s then
				d.Material = s.Material
				d.MaterialVariant = s.MaterialVariant
				d.CastShadow = s.CastShadow
				d.DoubleSided = s.DoubleSided
				for k, v in s:GetAttributes() do d:SetAttribute(k, v) end
			else
				d.MaterialVariant = info.mat
			end
			d:SetAttribute("G_Mat", info.mat)
			d:SetAttribute("Baza4x4", true)
			d.CFrame = CFrame.new(info.p[1], info.p[2], info.p[3]) * CFrame.Angles(0, math.pi + info.yaw, 0)
			d.Parent = cilj
			n += 1
		end
	end
	print(("[TerenBaza] postavljeno %d; bez pozicije: %s"):format(n, table.concat(bez, ", ")))
	return n
end

function TB.zameni()
	local rez = ServerStorage:FindFirstChild("Teren_Rezerva_Baza4x4") or Instance.new("Folder")
	rez.Name = "Teren_Rezerva_Baza4x4"; rez.Parent = ServerStorage
	local novo = teren():FindFirstChild("Baza4x4_Novo")
	assert(novo and #novo:GetChildren() > 0, "nema novih delova (prvo TB.postavi)")
	-- gde su stari delovi stajali (folder po komadu) da novi odu na isto mesto
	local mesto = {}
	local n = 0
	for _, d in teren():GetDescendants() do
		if d:IsA("MeshPart") and jeCentralni(d.Name) and not d:IsDescendantOf(novo) then
			local komad = d.Name:match("^Teren_(X%d+_Y%d+)_")
			mesto[komad] = mesto[komad] or d.Parent
			d:SetAttribute("SklonjenoIz", d.Parent:GetFullName())
			d.Parent = rez; n += 1
		end
	end
	local m = 0
	for _, d in novo:GetChildren() do
		local komad = d.Name:match("^Teren_(X%d+_Y%d+)_")
		d.Parent = (komad and mesto[komad]) or teren()
		m += 1
	end
	novo:Destroy()
	local tr = 0
	local pt = workspace.Mapa:FindFirstChild("PrelaziTla")
	if pt then
		for _, d in pt:GetDescendants() do
			if d:IsA("BasePart") and d.Name:find("Baza") then
				local p = d.Position
				if p.X * p.X + p.Z * p.Z < 420 * 420 then
					d:SetAttribute("SklonjenoIz", d.Parent:GetFullName())
					d.Parent = rez; tr += 1
				end
			end
		end
	end
	print(("[TerenBaza] sklonjeno starih %d, traka %d; postavljeno novih %d"):format(n, tr, m))
	return n, m, tr
end

function TB.vrati()
	local rez = ServerStorage:FindFirstChild("Teren_Rezerva_Baza4x4")
	if not rez then return 0 end
	for _, d in teren():GetDescendants() do
		if d:IsA("MeshPart") and d:GetAttribute("Baza4x4") then d:Destroy() end
	end
	local n = 0
	for _, d in rez:GetChildren() do
		local put = d:GetAttribute("SklonjenoIz")
		local rod: Instance? = game
		if put then
			for deo in string.gmatch(put, "[^%.]+") do
				rod = rod and rod:FindFirstChild(deo)
			end
		end
		d.Parent = rod or teren(); n += 1
	end
	print(("[TerenBaza] vraćeno %d"):format(n))
	return n
end

_G.TB = TB
return TB
