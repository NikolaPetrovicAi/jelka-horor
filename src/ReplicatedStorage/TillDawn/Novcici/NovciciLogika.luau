--!strict
--[[
	NOVCICI LOGIKA  (ModuleScript "NovciciLogika" u ReplicatedStorage.TillDawn.Novcici) — čiste funkcije

	Slučajnost se prosleđuje kao funkcija `rng() -> [0, 1)`. Testovi: python3 testovi/pokreni_novcici.py <luau>

	  L.brojGrozdova(tragaca) -> number
	  L.zona(rng) -> 1 | 2 | 3
	  L.grozd(x, z, rng) -> { Tacka }                 mesta novčića jedne grupe, u blagom luku; (x, z) je prvi
	  L.nagradaTragaca(preziveo) -> number
	  L.nagradaCuvara(uhvaceno, ukupno) -> number
]]

local K = require(script.Parent.KonfigNovcica)

export type Tacka = { x: number, z: number }

local L = {}

function L.brojGrozdova(tragaca: number): number
	return K.GROZDOVA + K.GROZDOVA_PO_TRAGACU * math.max(0, tragaca)
end

function L.zona(rng: () -> number): number
	local r = rng()
	for i, udeo in K.ZONE do
		r -= udeo
		if r < 0 then
			return i
		end
	end
	return #K.ZONE
end

function L.grozd(x: number, z: number, rng: () -> number): { Tacka }
	local broj = K.GROZD[1] + math.floor(rng() * (K.GROZD[2] - K.GROZD[1] + 1))
	local ugao = rng() * 2 * math.pi
	local skreni = math.rad((rng() * 2 - 1) * K.SKRETANJE)
	local t: { Tacka } = {}
	for i = 1, broj do
		t[i] = { x = x, z = z }
		x += math.cos(ugao) * K.KORAK
		z += math.sin(ugao) * K.KORAK
		ugao += skreni
	end
	return t
end

function L.nagradaTragaca(preziveo: boolean): number
	return K.ODIGRAO + (if preziveo then K.PREZIVEO else 0)
end

function L.nagradaCuvara(uhvaceno: number, ukupno: number): number
	if ukupno <= 0 then
		return K.ODIGRAO
	end
	local n = math.clamp(uhvaceno, 0, ukupno)
	return K.ODIGRAO + math.floor(K.LOV * n / ukupno + 0.5) + (if n == ukupno then K.LOV_SVI else 0)
end

return table.freeze(L)
