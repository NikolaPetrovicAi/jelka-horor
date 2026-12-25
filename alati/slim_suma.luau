--[[
	SLIM šuma (nit "Ubrzaj igru na telefonu", 25.12.2026)
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.

	Drveće se grupiše u kvadrate od 128 studova: Mapa.Objekti.<Biom>.<Priroda...>.Slim_<x>_<z> (Model,
	LevelOfDetail = SLIM). Roblox od svakog kvadrata sam napravi laganu sliku, koju telefon crta u daljini
	umesto pojedinačnih stabala. Zato StreamingTargetRadius može da bude manji a da se šuma i dalje vidi.
	Drveće se ne pomera, samo menja roditelja. Atribut "Vrsta" ostaje, pa ga IndeksPrirode i Buka nalaze.

	Mlada i Obična idu u posebne kvadrate (SlimM_...), jer ih GranjeSavija blizu igrača sakriva i menja
	kopijom, a SLIM ne voli modele koji se menjaju u igri. Mogu se isključiti: grupisi({ mlade = false }).

	  _G.SLIM.grupisi()                    -- napravi kvadrate (ponovo pokretanje je bezbedno)
	  _G.SLIM.vrati()                      -- vrati sve kako je bilo (rastavi kvadrate, stari LevelOfDetail)
	  _G.SLIM.krug(320)                    -- StreamingTargetRadius
	  _G.SLIM.izvestaj()
]]

local CELIJA = 128
local STABLA = { Velika = true, Div1 = true, Div2 = true, Breza1 = true, Breza2 = true, Suva = true, Silueta = true }
local MLADE = { Mlada = true, Obicna = true }
-- Priroda_DoBaze nema atribut "Vrsta" (GranjeSavija ih ne vidi i ne menja), pa sve ide u običan kvadrat
local PO_IMENU = {
	Drvo_Jela_Velika_01 = true, Drvo_Jela_Suva_01 = true, Drvo_Breza_01 = true, Drvo_Breza_02 = true,
	Drvo_Jela_Obicna_01 = true, Drvo_Jela_Mlada_01 = true,
}
local LOD = Enum.ModelLevelOfDetail

local S = {}

local function kvadrat(m: Instance): boolean
	return m:IsA("Model") and m:GetAttribute("SlimKvadrat") == true
end

-- folderi prirode u svim biomima
local function folderi(): { Instance }
	local l = {}
	for _, biom in workspace.Mapa.Objekti:GetChildren() do
		for _, f in biom:GetChildren() do
			if f:IsA("Folder") and string.sub(f.Name, 1, 7) == "Priroda" then
				table.insert(l, f)
			end
		end
	end
	return l
end

function S.grupisi(opcije: { mlade: boolean? }?)
	local mlade = not (opcije and opcije.mlade == false)
	local stabala, kvadrata = 0, 0
	for _, f in folderi() do
		local grupe: { [string]: { Model } } = {}
		for _, m in f:GetChildren() do
			local v = m:GetAttribute("Vrsta")
			local pref = if STABLA[v] or (v == nil and PO_IMENU[m.Name]) then "Slim" elseif mlade and MLADE[v] then "SlimM" else nil
			if pref and m:IsA("Model") and not kvadrat(m) then
				local p = m:GetPivot().Position
				local ime = ("%s_%d_%d"):format(pref, math.floor(p.X / CELIJA), math.floor(p.Z / CELIJA))
				grupe[ime] = grupe[ime] or {}
				table.insert(grupe[ime], m)
			end
		end
		local i = 0
		for ime, lista in grupe do
			local k = f:FindFirstChild(ime)
			if not k then
				k = Instance.new("Model")
				k.Name = ime
				k:SetAttribute("SlimKvadrat", true)
				k.Parent = f
				kvadrata += 1
			end
			for _, m in lista do
				m:SetAttribute("StariLOD", m.LevelOfDetail.Name)
				m.LevelOfDetail = LOD.Disabled -- lagana slika postoji samo za ceo kvadrat
				m.Parent = k
				stabala += 1
			end
			k.LevelOfDetail = LOD.SLIM
			i += 1
			if i % 10 == 0 then
				task.wait()
			end
		end
	end
	return ("stabala %d u %d novih kvadrata"):format(stabala, kvadrata)
end

function S.vrati()
	local n = 0
	for _, f in folderi() do
		for _, k in f:GetChildren() do
			if kvadrat(k) then
				for _, m in k:GetChildren() do
					local stari = m:GetAttribute("StariLOD")
					if stari then
						m.LevelOfDetail = LOD[stari]
						m:SetAttribute("StariLOD", nil)
					end
					m.Parent = f
					n += 1
				end
				k:Destroy()
				task.wait()
			end
		end
	end
	return ("vraćeno %d stabala"):format(n)
end

function S.krug(r: number)
	local pre = workspace.StreamingTargetRadius
	workspace.StreamingTargetRadius = r
	return ("StreamingTargetRadius %d -> %d"):format(pre, r)
end

function S.izvestaj()
	local k, st, najvise = 0, 0, 0
	for _, f in folderi() do
		for _, m in f:GetChildren() do
			if kvadrat(m) then
				local n = #m:GetChildren()
				k += 1
				st += n
				najvise = math.max(najvise, n)
			end
		end
	end
	return ("kvadrata %d, stabala %d (najviše %d u jednom), krug %d"):format(k, st, najvise, workspace.StreamingTargetRadius)
end

_G.SLIM = S
return S
