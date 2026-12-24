--!strict
--[[
	BARIJERA LOGIKA  (ModuleScript "BarijeraLogika" u ReplicatedStorage.TillDawn.Runda)

	Čist račun za barijeru na granici bioma (bez Roblox objekata, testira se u testovi/runda.spec.luau).
	Crta je crtana malo UNUTRA u odnosu na RundaLogika.granica, pa igrač stane na barijeri
	i server ga nikad ne mora vraćati.

	  BL.obod(biom, K) -> { Tacka }        zatvorena linija oko bioma (poslednja tačka se spaja sa prvom)
	  BL.vidljivost(daljina, K) -> 0..1    koliko se tačka barijere vidi sa te daljine
]]

local L = require(script.Parent.RundaLogika)

-- s = daljina po liniji od početka (za nastavljanje slike sa komada na komad)
export type Tacka = { x: number, z: number, s: number }

local BL = {}

function BL.obod(biom: string, k: any): { Tacka }
	local unutra, korak = k.BARIJERA_UNUTRA, k.BARIJERA_KOMAD
	local rMin, rMax = k.GRANICA_R_MIN + unutra, k.GRANICA_R_MAX - unutra
	local t: { Tacka } = {}
	local s = 0
	local function dodaj(ugao: number, r: number)
		local x, z = L.tacka(biom, ugao, r, k)
		local pre = t[#t]
		if pre then
			s += math.sqrt((x - pre.x) ^ 2 + (z - pre.z) ^ 2)
		end
		table.insert(t, { x = x, z = z, s = s })
	end
	-- ivica sektora pomerena za `unutra` studova ka sredini bioma
	local function ugaoNa(r: number): number
		return k.GRANICA_UGAO - math.deg(math.asin(unutra / r))
	end
	local nIvica = math.ceil((rMax - rMin) / korak)
	local function luk(r: number, od: number, ka: number)
		local n = math.ceil(math.rad(math.abs(ka - od)) * r / korak)
		for i = 0, n - 1 do
			dodaj(od + (ka - od) * i / n, r)
		end
	end
	for i = 0, nIvica - 1 do
		local r = rMin + (rMax - rMin) * i / nIvica
		dodaj(ugaoNa(r), r)
	end
	luk(rMax, ugaoNa(rMax), -ugaoNa(rMax))
	for i = 0, nIvica - 1 do
		local r = rMax - (rMax - rMin) * i / nIvica
		dodaj(-ugaoNa(r), r)
	end
	luk(rMin, -ugaoNa(rMin), ugaoNa(rMin))
	return t
end

function BL.vidljivost(daljina: number, k: any): number
	local t = math.clamp((k.BARIJERA_VIDI_OD - daljina) / (k.BARIJERA_VIDI_OD - k.BARIJERA_PUNA), 0, 1)
	return t * t * (3 - 2 * t)
end

return BL
