--!strict
--[[
	CUVAR LOGIKA  (ModuleScript "CuvarLogika" u ReplicatedStorage.TillDawn.Cuvar, nit L)

	Čiste funkcije (bez game/Instance), da se testiraju van Roblox-a: testovi/pokreni_cuvar.py.

	  CuvarLogika.izaberiMetu(cuvar, kandidati, k) -> indeks?   koga zgrabi (najbliži ispred, u dometu)
	  CuvarLogika.animacija(brzina, cuci, k) -> (ime, brzinaPustanja)
	  CuvarLogika.talasPoluprecnik(jacina, starost, k) -> poluprecnik?, providnost?   (nil = talas je gotov)
	  CuvarLogika.izaberiObrise(kandidati, najvise, radijus) -> granica   (sortira i skrati listu)
	  CuvarLogika.providnostObrisa(daljina, granica, k) -> number
	  CuvarLogika.ispredKamere(dx, dz, pogledX, pogledZ, iza) -> boolean
	  CuvarLogika.preseciKodKamere(az, bz, blizu) -> t?   za sečenje linije iza kamere
]]

local L = {}

export type Tacka = { x: number, y: number, z: number }
export type Kandidat = { x: number, y: number, z: number, aktivan: boolean }
export type Cuvar = { x: number, y: number, z: number, lookX: number, lookZ: number }

-- Vraća indeks kandidata koga čuvar hvata ili nil (promašaj).
-- Kandidat mora biti aktivan, u horizontalnom dometu (+ tolerancija), u visini i u uglu ispred čuvara.
-- Vrlo blizu (< 2 studa) ugao se ne gleda (stoji mu pod nogama).
function L.izaberiMetu(c: Cuvar, kandidati: { Kandidat }, k: any): number?
	local domet = k.ZGRABI_DOMET + (k.ZGRABI_TOLERANCIJA or 0)
	local cosUgao = math.cos(math.rad(k.ZGRABI_UGAO))
	local lx, lz = c.lookX, c.lookZ
	local ld = math.sqrt(lx * lx + lz * lz)
	if ld < 1e-6 then
		lx, lz, ld = 0, -1, 1
	end
	lx, lz = lx / ld, lz / ld
	local najbolji: number? = nil
	local najblize = math.huge
	for i, m in kandidati do
		if m.aktivan then
			local dx, dz = m.x - c.x, m.z - c.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= domet and math.abs(m.y - c.y) <= k.ZGRABI_VISINA then
				local ispred = d < 2 or (dx * lx + dz * lz) / d >= cosUgao
				if ispred and d < najblize then
					najblize = d
					najbolji = i
				end
			end
		end
	end
	return najbolji
end

local function ogranici(v: number, a: number, b: number): number
	return math.max(a, math.min(b, v))
end

-- Koja animacija kretanja i kojom brzinom (AdjustSpeed).
function L.animacija(brzina: number, cuci: boolean, k: any): (string, number)
	local A = k.ANIMACIJE
	if brzina < k.ANIM_STOJI_ISPOD then
		return "Osluskivanje", 1
	end
	local ime = if cuci then "Sunjanje" elseif brzina >= k.ANIM_TRK_OD then "Trk" else "Hod"
	local prirodna = A[ime].prirodna
	local b = if prirodna > 0 then brzina / prirodna else 1
	return ime, ogranici(b, k.ANIM_BRZINA_MIN, k.ANIM_BRZINA_MAX)
end

-- Talas: brzo naraste do poluprečnika po jačini, pa izbledi. nil kad je gotov.
function L.talasPoluprecnik(jacina: number, starost: number, k: any): (number?, number?)
	if starost < 0 or starost >= k.TALAS_TRAJANJE then
		return nil, nil
	end
	local j = ogranici(jacina, 0, 1)
	local pun = k.TALAS_MIN + (k.TALAS_MAX - k.TALAS_MIN) * j
	local rast = ogranici(starost / k.TALAS_RAST, 0, 1)
	local r = pun * (1 - (1 - rast) * (1 - rast)) -- ease-out
	-- tiši talas je i bleđi; bledi od početka do kraja
	local osnova = 0.55 - 0.5 * j -- 0.55 (tih) .. 0.05 (glasan)
	local p = osnova + (1 - osnova) * (starost / k.TALAS_TRAJANJE)
	return math.max(r, 0.2), ogranici(p, 0, 1)
end

-- Najbližih `najvise` u radijusu, ostali se izbace. Vraća granicu: daljina na kojoj obris potpuno nestane.
-- Kad ima više kandidata nego mesta, granica je prvi izostavljeni, pa obrisi blede umesto da iskaču.
function L.izaberiObrise(kandidati: { any }, najvise: number, radijus: number): number
	table.sort(kandidati, function(a: any, b: any): boolean
		return a.d < b.d
	end)
	local n = 0
	for i, x in kandidati do
		if i > najvise or x.d >= radijus then
			break
		end
		n = i
	end
	local granica = radijus
	if #kandidati > n then
		granica = math.min(radijus, kandidati[n + 1].d)
	end
	for i = #kandidati, n + 1, -1 do
		kandidati[i] = nil
	end
	return granica
end

-- Obrisi: bliže = jasnije, na granici potpuno providno.
function L.providnostObrisa(daljina: number, granica: number, k: any): number
	local t = ogranici(daljina / math.max(granica, 1), 0, 1)
	return k.OBRIS_PROVIDNOST_BLIZU + (1 - k.OBRIS_PROVIDNOST_BLIZU) * t * t
end

-- Da li je tačka (dx, dz od kamere) ispred kamere, ili najviše `iza` studova iza nje.
function L.ispredKamere(dx: number, dz: number, pogledX: number, pogledZ: number, iza: number): boolean
	local d = math.sqrt(pogledX * pogledX + pogledZ * pogledZ)
	if d < 0.2 then
		return true -- gleda pravo gore ili dole
	end
	return (dx * pogledX + dz * pogledZ) / d >= -iza
end

-- Linija od A do B u prostoru kamere (kamera gleda ka -Z). Vraća:
--   nil  = cela linija je iza kamere (ne crta se)
--   (ta, tb) = deo linije koji se crta, kao parametri 0..1 duž A->B
function L.preseciKodKamere(az: number, bz: number, blizu: number): (number?, number?)
	-- tačka je ispred kamere ako je z <= -blizu
	local aIspred = az <= -blizu
	local bIspred = bz <= -blizu
	if aIspred and bIspred then
		return 0, 1
	end
	if not aIspred and not bIspred then
		return nil, nil
	end
	local t = (-blizu - az) / (bz - az)
	if aIspred then
		return 0, t
	end
	return t, 1
end

return L
