--!strict
--[[
	CUVAR TLO  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Čuvar uvek lagano vidi podlogu: tanka, nepravilna mreža bledih linija leži na snegu oko njega i prati
	svako brdo i udubljenje, a ka ivici kruga nestaje. Čvorovi su uvek na istim mestima u svetu
	(linije ne klize sa igračem). Visina iz VisinaSnega (tačna visina vidljivog snega), bez zrakova.

	Tlo.osvezi(centar) (~4 puta u sekundi), Tlo.iskljuci(). Brojke: KonfigCuvara.TLO_*.
]]

local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local L = require(RS:WaitForChild("TillDawn"):WaitForChild("Cuvar"):WaitForChild("CuvarLogika"))
local Visina = (require :: any)(RS:WaitForChild("DetaljiOkoIgraca"):WaitForChild("VisinaSnega"))

local S = {}

local telefon = UIS.TouchEnabled and not UIS.KeyboardEnabled
local RADIJUS: number = if telefon then K.TLO_RADIJUS_TELEFON else K.TLO_RADIJUS
local KORAK: number = K.TLO_KORAK
local BOJA = Color3.fromRGB(K.TLO_BOJA[1], K.TLO_BOJA[2], K.TLO_BOJA[3])

type Linija = { deo: Part, x: number, z: number, vidjena: number }
local linije: { [string]: Linija } = {}
local slobodni: { Part } = {}
local folder: Folder? = nil
local poslednji: Vector3? = nil
local krug = 0

local function cvor(ix: number, iz: number): Vector3?
	local x, z = L.cvorTla(ix, iz, KORAK)
	local h = Visina.visina(x, z)
	if not h then
		return nil
	end
	local st = Visina.staza(x, z) -- staze su trake malo iznad terena
	return Vector3.new(x, h + (st or 0) + K.TLO_IZNAD, z)
end

local function novDeo(f: Folder): Part
	local p = Instance.new("Part")
	p.Name = "L"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = BOJA
	p.Transparency = 1
	p.Parent = f
	return p
end

function S.osvezi(centar: Vector3)
	local p0 = poslednji
	if p0 and (Vector3.new(centar.X, 0, centar.Z) - p0).Magnitude < 1.5 then
		return
	end
	poslednji = Vector3.new(centar.X, 0, centar.Z)
	local f = folder
	if not f then
		local novi = Instance.new("Folder")
		novi.Name = "CuvarTlo_Lokalno"
		novi.Parent = workspace
		folder = novi
		f = novi
	end
	krug += 1
	local n = math.ceil(RADIJUS / KORAK)
	local cx, cz = math.floor(centar.X / KORAK), math.floor(centar.Z / KORAK)
	local cvorovi: { [string]: Vector3 | false } = {}
	local function uzmi(ix: number, iz: number): Vector3?
		local k = ix .. ":" .. iz
		local c = cvorovi[k]
		if c == nil then
			c = cvor(ix, iz) or false
			cvorovi[k] = c :: any
		end
		return if c then c :: Vector3 else nil
	end
	for ix = cx - n, cx + n do
		for iz = cz - n, cz + n do
			for smer = 1, 2 do
				local kljuc = ix .. ":" .. iz .. ":" .. smer
				local l = linije[kljuc]
				if not l then
					local sx, sz = (ix + 0.5) * KORAK - centar.X, (iz + 0.5) * KORAK - centar.Z
					if sx * sx + sz * sz > RADIJUS * RADIJUS then
						continue
					end
					local a = uzmi(ix, iz)
					local b = if smer == 1 then uzmi(ix + 1, iz) else uzmi(ix, iz + 1)
					if not a or not b then
						continue
					end
					local deo = table.remove(slobodni) or novDeo(f :: Folder)
					local sredina = (a + b) / 2
					deo.Size = Vector3.new(K.TLO_DEBLJINA, K.TLO_DEBLJINA, (b - a).Magnitude)
					deo.CFrame = CFrame.lookAt(sredina, b)
					l = { deo = deo, x = sredina.X, z = sredina.Z, vidjena = krug }
					linije[kljuc] = l
				end
				local ll = l :: Linija
				local dx, dz = ll.x - centar.X, ll.z - centar.Z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < RADIJUS then
					ll.vidjena = krug
					ll.deo.Transparency = L.providnostTla(d, RADIJUS, K)
				end
			end
		end
	end
	for kljuc, l in linije do
		if l.vidjena ~= krug then
			linije[kljuc] = nil
			l.deo.Transparency = 1
			table.insert(slobodni, l.deo)
		end
	end
end

function S.iskljuci()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(linije)
	table.clear(slobodni)
	poslednji = nil
end

return S
