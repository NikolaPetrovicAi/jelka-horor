--!nocheck
-- IndeksPrirode: telefon pamti gde stoje stabla/kamenje/panjevi (modeli sa atributom "Vrsta") kad ih streaming donese.
local Polja = require(script.Parent:WaitForChild("PrirodaPolja"))

local I = {}
local CELIJA = 32
local celije = {}
local poKljucu = {}
local slusaoci = {}
I.CELIJA = CELIJA

local function kljuc(cx, cz)
	return cx * 65536 + cz
end
I.kljuc = kljuc

local function dodaj(model)
	local vrsta = model:GetAttribute("Vrsta")
	local opis = vrsta and Polja.VRSTE[vrsta]
	if not opis then
		return
	end
	local ok, pivot = pcall(model.GetPivot, model)
	if not ok then
		return
	end
	local p = pivot.Position
	local pk = math.floor(p.X * 2 + 0.5) .. ":" .. math.floor(p.Z * 2 + 0.5)
	local z = poKljucu[pk]
	if z then
		z.model = model
		return
	end
	local sk = 1
	if model:IsA("Model") then
		local okS, s = pcall(model.GetScale, model)
		if okS and s and s > 0 then
			sk = s
		end
	end
	z = {
		x = p.X, y = p.Y, z = p.Z,
		vrsta = vrsta, opis = opis, sk = sk,
		R = opis.R * sk, deblo = (opis.deblo or 0) * sk,
		model = model,
	}
	poKljucu[pk] = z
	local cx, cz = math.floor(p.X / CELIJA), math.floor(p.Z / CELIJA)
	local k = kljuc(cx, cz)
	local c = celije[k]
	if not c then
		c = {}
		celije[k] = c
	end
	c[#c + 1] = z
	for _, f in ipairs(slusaoci) do
		task.spawn(f, z, cx, cz)
	end
end

function I.naNovo(f)
	slusaoci[#slusaoci + 1] = f
end

function I.uKrugu(x, z, r, filter)
	local rez = {}
	local cx0, cx1 = math.floor((x - r) / CELIJA), math.floor((x + r) / CELIJA)
	local cz0, cz1 = math.floor((z - r) / CELIJA), math.floor((z + r) / CELIJA)
	for cx = cx0, cx1 do
		for cz = cz0, cz1 do
			local c = celije[kljuc(cx, cz)]
			if c then
				for _, o in ipairs(c) do
					local dx, dz = o.x - x, o.z - z
					if dx * dx + dz * dz <= r * r and (filter == nil or filter(o)) then
						rez[#rez + 1] = o
					end
				end
			end
		end
	end
	return rez
end

function I.uCeliji(cx, cz)
	return celije[kljuc(cx, cz)] or {}
end

local pokrenuto = false
function I.pokreni()
	if pokrenuto then
		return
	end
	pokrenuto = true
	local Mapa = workspace:WaitForChild("Mapa")
	local Objekti = Mapa:WaitForChild("Objekti")
	local function pogledaj(d)
		if d:IsA("Model") and d:GetAttribute("Vrsta") then
			dodaj(d)
		end
	end
	Objekti.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(pogledaj, d)
		end
	end)
	local sve = Objekti:GetDescendants()
	for i, d in ipairs(sve) do
		pogledaj(d)
		if i % 2000 == 0 then
			task.wait()
		end
	end
end

return I
