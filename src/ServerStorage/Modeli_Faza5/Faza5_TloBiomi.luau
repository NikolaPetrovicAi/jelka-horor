--!nocheck
--[[
	FAZA5_TLOBIOMI (ModuleScript u ServerStorage.Modeli_Faza5) — nit I, 11.12.2026
	Pokreće se JEDNOM u Studiju (Edit, command bar / execute_luau), rezultat se čuva u mestu.

	1) Prelazne trake preko granica tekstura terena (MeshPart-ovi Prelaz_X<i>_Y<j>_<materijal>):
	   tanka traka iznad terena sa teksturom "jačeg" tla i nepravilnom providnom ivicom.
	   Delovi idu u workspace.Mapa.PrelaziTla (NE u Mapa.Teren: PodlogaTerena i otisci gledaju Mapa.Teren).
	2) 3D modeli tla iz niti D i E po materijalu terena i uz granice (Faza5_TloBiomi_Podaci.modeli),
	   šabloni u ServerStorage.Modeli_Faza5.TloBiomi (Model po imenu, pivot sredina dna, yaw 0 = kao u Blenderu).
	   Postavljeni idu u workspace.Mapa.Objekti.TloBiomi.<Biom>.

	API (require(game.ServerStorage.Modeli_Faza5.Faza5_TloBiomi)):
	  TB.postaviTrake(izvor, teksture, oblast?) -> broj
	      izvor: Instance u kom su uvezeni MeshPart-ovi Prelaz_* (bilo gde ispod),
	      teksture: { [materijal] = { Color = "rbxassetid://..", Normal = "..", Rough = ".." } }
	  TB.postaviModele(oblast?) -> postavljeno, preskoceno (tabela razloga)
	  TB.obrisi(oblast?)            briše trake i modele (cele ili u oblasti)
	  oblast = { x0, z0, x1, z1 } (studovi), npr. { -200, 420, 100, 760 } za probu na jugu
]]

local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")

local Podaci = require(script.Parent.Faza5_TloBiomi_Podaci)
local Visina = require(RS.DetaljiOkoIgraca.VisinaSnega)
local okB, Biomi = pcall(require, RS:FindFirstChild("Biomi"))
if not okB then
	Biomi = nil
end

local TB = {}

local RAVNO = { -- komadi tla: prate nagib terena potpuno, bez senke
	Pokrivac_Iglice = true, Sljunak_Fleka = true, Lokva_Rdja = true, Blato_Fleka = true, Mrlja_Ulje = true,
	Kolotrazina = true, Smet_Talas = true, Kaldrma_Ploca = true, Kora_Svitak = true, Piljevina_Kora = true,
	Daske_Utonule = true, Sina_Rasuto = true, Koren_Izlazi = true,
}
local USPRAVNO = { Trava_Busen = true, Grob_Kamen = true, Zid_Kamen = true, Stablo_Oboreno = false }

local function uOblasti(x, z, o)
	return o == nil or (x >= o[1] and x <= o[3] and z >= o[2] and z <= o[4])
end

local function folder(roditelj, ime)
	local f = roditelj:FindFirstChild(ime)
	if not f then
		f = Instance.new("Folder")
		f.Name = ime
		f.Parent = roditelj
	end
	return f
end

local function osnova(ime)
	return (string.gsub(ime, "_%d+$", ""))
end

----------------------------------------------------------------------------------------------------
-- 1) trake
----------------------------------------------------------------------------------------------------
function TB.postaviTrake(izvor, teksture, oblast)
	local cilj = folder(workspace.Mapa, "PrelaziTla")
	local n = 0
	local nema = {}
	local delovi = {}
	for _, d in ipairs(izvor:GetDescendants()) do
		if d:IsA("MeshPart") and string.sub(d.Name, 1, 7) == "Prelaz_" then
			delovi[#delovi + 1] = d
		end
	end
	for k, d in ipairs(delovi) do
		local p = Podaci.trake[d.Name]
		if not p then
			nema[#nema + 1] = d.Name
		elseif uOblasti(p[1], p[3], oblast) then
			local t = teksture[p[4]]
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Locked = true
			d.Material = Enum.Material.SmoothPlastic
			d.Color = Color3.new(1, 1, 1)
			d.CFrame = CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(0, math.pi, 0)
			d:SetAttribute("PrelazMat", p[4])
			for _, s in ipairs(d:GetChildren()) do
				if s:IsA("SurfaceAppearance") then
					s:Destroy()
				end
			end
			if t then
				local sa = Instance.new("SurfaceAppearance")
				sa.ColorMap = t.Color
				sa.NormalMap = t.Normal
				sa.RoughnessMap = t.Rough
				sa.AlphaMode = Enum.AlphaMode.Transparency
				sa.Parent = d
			end
			local stari = cilj:FindFirstChild(d.Name)
			if stari and stari ~= d then
				stari:Destroy()
			end
			d.Parent = cilj
			n += 1
		end
		if k % 50 == 0 then
			task.wait()
		end
	end
	if #nema > 0 then
		warn("[TloBiomi] trake bez pozicije: " .. #nema .. " (npr. " .. nema[1] .. ")")
	end
	return n
end

----------------------------------------------------------------------------------------------------
-- 2) modeli
----------------------------------------------------------------------------------------------------
local function sablon(ime)
	local f = SS.Modeli_Faza5:FindFirstChild("TloBiomi")
	return f and f:FindFirstChild(ime)
end

local preklop = OverlapParams.new()
preklop.FilterType = Enum.RaycastFilterType.Include

local function cfNaTlu(x, z, yawDeg, poravnaj)
	local y, n = Visina.visina(x, z)
	if not y then
		return nil
	end
	local st = Visina.staza and Visina.staza(x, z)
	if st then
		y += st
	end
	local up = Vector3.yAxis:Lerp(n, poravnaj).Unit
	local osa = Vector3.yAxis:Cross(up)
	local rot = CFrame.identity
	if osa.Magnitude > 1e-4 then
		rot = CFrame.fromAxisAngle(osa.Unit, math.acos(math.clamp(up.Y, -1, 1)))
	end
	return CFrame.new(x, y, z) * rot * CFrame.Angles(0, math.rad(yawDeg), 0), n
end

function TB.postaviModele(oblast)
	local Objekti = workspace.Mapa.Objekti
	local koren = folder(Objekti, "TloBiomi")
	local ostali = {}
	for _, c in ipairs(Objekti:GetChildren()) do
		if c ~= koren then
			ostali[#ostali + 1] = c
		end
	end
	preklop.FilterDescendantsInstances = ostali
	local stavljeno, razlozi = 0, { nema_sablona = {}, van_terena = 0, preklop = 0 }
	for k, e in ipairs(Podaci.modeli) do
		local ime, x, z, yaw, sk, vrsta = e[1], e[2], e[3], e[4], e[5], e[6]
		if uOblasti(x, z, oblast) then
			local s = sablon(ime)
			if not s then
				razlozi.nema_sablona[ime] = (razlozi.nema_sablona[ime] or 0) + 1
			else
				local b = osnova(ime)
				local por = RAVNO[b] and 1 or (USPRAVNO[b] and 0.15 or 0.6)
				local cf = cfNaTlu(x, z, yaw, por)
				if not cf then
					razlozi.van_terena += 1
				else
					local _, vel = s:GetBoundingBox()
					local r = math.max(vel.X, vel.Z) * sk * 0.3
					local pogodak = workspace:GetPartBoundsInRadius(cf.Position + Vector3.new(0, 1, 0), r, preklop)
					local smeta = false
					for _, p in ipairs(pogodak) do
						if p.CanCollide or p.Transparency < 1 then
							smeta = true
							break
						end
					end
					if smeta then
						razlozi.preklop += 1
					else
						local m = s:Clone()
						if sk ~= 1 then
							m:ScaleTo(sk)
						end
						m:PivotTo(cf)
						m:SetAttribute("TloBiomi", vrsta)
						local biom = (Biomi and Biomi.biom(x, z)) or "Ostalo"
						m.Parent = folder(koren, biom)
						stavljeno += 1
					end
				end
			end
		end
		if k % 100 == 0 then
			task.wait()
		end
	end
	return stavljeno, razlozi
end

function TB.obrisi(oblast)
	local n = 0
	local tr = workspace.Mapa:FindFirstChild("PrelaziTla")
	if tr then
		for _, d in ipairs(tr:GetChildren()) do
			local p = Podaci.trake[d.Name]
			if not oblast or (p and uOblasti(p[1], p[3], oblast)) then
				d:Destroy()
				n += 1
			end
		end
	end
	local tb = workspace.Mapa.Objekti:FindFirstChild("TloBiomi")
	if tb then
		for _, m in ipairs(tb:GetDescendants()) do
			if m:IsA("Model") and m:GetAttribute("TloBiomi") then
				local pos = m:GetPivot().Position
				if uOblasti(pos.X, pos.Z, oblast) then
					m:Destroy()
					n += 1
				end
			end
		end
	end
	return n
end

return TB
