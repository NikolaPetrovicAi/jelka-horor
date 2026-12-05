--!nocheck
--[[
	VISINA SNEGA (ModuleScript "VisinaSnega" u ReplicatedStorage.DetaljiOkoIgraca)

	Tačna visina VIDLJIVOG terena (ne kolizije) u bilo kojoj tački mape, iz istih tačaka od kojih je
	napravljen teren u Blenderu (Faza 3: mreža 4 studa, 769 x 769 tačaka, svaka malo pomerena).
	Podaci: ReplicatedStorage.VisineSnega (Folder) sa 144 StringValue "T_<ti>_<tj>" (base64).
	Po tački 4 bajta: visina uint16 (0,01 studa, +10), pomak X i Z int8 (0,01 studa).
	Komad se dekodira tek kad zatreba (prvi otisak na njemu).

	M.visina(x, z) -> visina, normala   (nil ako je tačka van terena ili podaci nisu tu)
	M.staza(x, z)  -> koliko je traka staze iznad terena u toj tački (nil ako tu nema staze)
	  Staze: StringValue "S_<ime staze>" u istom folderu, mreža 1 stud (atributi X0, Z0, NX, NZ),
	  1 bajt po ćeliji = visina staze iznad terena u 0,01 studa (0 = nema staze).
	  Napravljeno u Studiju iz pravih mesh-eva staza (kolizija staza je netačna i do ~1 stud).
]]

local RS = game:GetService("ReplicatedStorage")
local Podaci = RS:WaitForChild("VisineSnega", 30)

local M = {}
local HALF, STEP, NPT = 1536, 4, 65

-- base64 -> buffer
local MAPA = {}
do
	local a = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for k = 1, 64 do
		MAPA[string.byte(a, k)] = k - 1
	end
end
local function dekodiraj(s)
	local n = #s
	local pad = 0
	if string.byte(s, n) == 61 then
		pad += 1
	end
	if string.byte(s, n - 1) == 61 then
		pad += 1
	end
	local out = buffer.create(n // 4 * 3 - pad)
	local o = 0
	local len = buffer.len(out)
	for k = 1, n, 4 do
		local b1, b2, b3, b4 = string.byte(s, k, k + 3)
		local v = MAPA[b1] * 262144 + MAPA[b2] * 4096 + (MAPA[b3] or 0) * 64 + (MAPA[b4] or 0)
		buffer.writeu8(out, o, v // 65536)
		if o + 1 < len then
			buffer.writeu8(out, o + 1, (v // 256) % 256)
		end
		if o + 2 < len then
			buffer.writeu8(out, o + 2, v % 256)
		end
		o += 3
	end
	return out
end

local komadi = {} -- "ti_tj" -> buffer | false
local function komad(ti, tj)
	local key = ti * 16 + tj
	local b = komadi[key]
	if b == nil then
		local sv = Podaci and Podaci:FindFirstChild("T_" .. ti .. "_" .. tj)
		b = sv and dekodiraj(sv.Value) or false
		komadi[key] = b
	end
	return b
end

-- tačka mreže (i, j) -> x, h, z
local function tacka(i, j)
	local ti = math.min(i // 64, 11)
	local tj = math.min(j // 64, 11)
	local b = komad(ti, tj)
	if not b then
		return nil
	end
	local o = ((j - tj * 64) * NPT + (i - ti * 64)) * 4
	local h = buffer.readu16(b, o) / 100 - 10
	local jx = buffer.readi8(b, o + 2) / 100
	local jz = buffer.readi8(b, o + 3) / 100
	return -HALF + i * STEP + jx, h, -HALF + j * STEP + jz
end

local function trougao(x, z, ax, ay, az, bx, by, bz, cx, cy, cz)
	local d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
	if math.abs(d) < 1e-9 then
		return nil
	end
	local w1 = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / d
	local w2 = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / d
	local w3 = 1 - w1 - w2
	if w1 < -1e-6 or w2 < -1e-6 or w3 < -1e-6 then
		return nil
	end
	local h = w1 * ay + w2 * by + w3 * cy
	local n = (Vector3.new(bx - ax, by - ay, bz - az)):Cross(Vector3.new(cx - ax, cy - ay, cz - az))
	if n.Y < 0 then
		n = -n
	end
	return h, n.Unit
end

local SUSEDI = { { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }
function M.visina(x, z)
	local i0 = (x + HALF) // STEP
	local j0 = (z + HALF) // STEP
	for _, s in ipairs(SUSEDI) do
		local i, j = i0 + s[1], j0 + s[2]
		if i >= 0 and j >= 0 and i <= 767 and j <= 767 then
			local ax, ay, az = tacka(i, j)
			if ax then
				local bx, by, bz = tacka(i + 1, j)
				local cx, cy, cz = tacka(i + 1, j + 1)
				local dx, dy, dz = tacka(i, j + 1)
				local h, n
				if (i + j) % 2 == 0 then
					h, n = trougao(x, z, ax, ay, az, cx, cy, cz, bx, by, bz)
					if not h then
						h, n = trougao(x, z, ax, ay, az, dx, dy, dz, cx, cy, cz)
					end
				else
					h, n = trougao(x, z, ax, ay, az, dx, dy, dz, bx, by, bz)
					if not h then
						h, n = trougao(x, z, bx, by, bz, dx, dy, dz, cx, cy, cz)
					end
				end
				if h then
					return h, n
				end
			end
		end
	end
	return nil
end

-- staze: visina trake iznad terena
local staze = nil -- lista {x0, z0, nx, nz, b}
local function ucitajStaze()
	staze = {}
	if not Podaci then
		return
	end
	for _, sv in ipairs(Podaci:GetChildren()) do
		if sv:IsA("StringValue") and string.sub(sv.Name, 1, 2) == "S_" then
			table.insert(staze, {
				x0 = sv:GetAttribute("X0"),
				z0 = sv:GetAttribute("Z0"),
				nx = sv:GetAttribute("NX"),
				nz = sv:GetAttribute("NZ"),
				sv = sv,
				b = nil,
			})
		end
	end
end
function M.staza(x, z)
	if not staze then
		ucitajStaze()
	end
	for _, s in ipairs(staze) do
		local fx, fz = x - s.x0, z - s.z0
		if fx >= 0 and fz >= 0 and fx <= s.nx - 1 and fz <= s.nz - 1 then
			if not s.b then
				s.b = dekodiraj(s.sv.Value)
			end
			local b, nx = s.b, s.nx
			local ix, iz = math.min(fx // 1, s.nx - 2), math.min(fz // 1, s.nz - 2)
			local tx, tz = fx - ix, fz - iz
			local v00 = buffer.readu8(b, iz * nx + ix)
			local v10 = buffer.readu8(b, iz * nx + ix + 1)
			local v01 = buffer.readu8(b, (iz + 1) * nx + ix)
			local v11 = buffer.readu8(b, (iz + 1) * nx + ix + 1)
			if v00 > 0 and v10 > 0 and v01 > 0 and v11 > 0 then
				local v = (v00 * (1 - tx) + v10 * tx) * (1 - tz) + (v01 * (1 - tx) + v11 * tx) * tz
				return v / 100
			end
			-- ivica staze: najbliža ćelija
			local nv = (tz < 0.5) and ((tx < 0.5) and v00 or v10) or ((tx < 0.5) and v01 or v11)
			if nv > 0 then
				return nv / 100
			end
			-- ova staza tu nema traku: probaj sledeću (pravougaonici staza mogu da se preklapaju)
		end
	end
	return nil
end

return M
