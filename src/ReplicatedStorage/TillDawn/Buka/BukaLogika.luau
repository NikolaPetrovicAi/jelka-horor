--!strict
--[[
	BUKA LOGIKA  (ModuleScript "BukaLogika" u ReplicatedStorage.TillDawn.Buka) — čiste funkcije, bez game

	Koristi ih server (Buka) i klijent (merač buke). K = KonfigBuke (ili ista tabela u testu).
	Testovi: python3 testovi/pokreni_buka.py <luau>

	  jacinaKoraka(brzina, cuci, K) -> 0..1      buka jednog koraka
	  duzinaKoraka(brzina, cuci, K) -> studovi    posle ovoliko pređenog puta ide sledeći korak
	  domet(jacina, K) -> studovi                 dokle čuvar čuje
	  cuje(odX, odY, odZ, kaX, kaY, kaZ, jacina, K) -> boolean
	  jacinaGranja(brzina, cuci, K) -> 0..1       0 = stoji u granju (tišina)
	  uGranju(dx, dz, vrsta, skala, K) -> boolean lik je u granju te vrste (dx, dz od debla)
]]

local L = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Čučanj važi samo dok je lik zaista spor: varalica koja javi "čučim" a trči je glasna kao trk.
local function stvarnoCuci(brzina: number, cuci: boolean, K: any): boolean
	return cuci and brzina <= K.CUCANJ_MAX_BRZINA
end

function L.jacinaKoraka(brzina: number, cuci: boolean, K: any): number
	if brzina < K.MIN_BRZINA then
		return 0
	end
	if stvarnoCuci(brzina, cuci, K) then
		return K.BUKA_CUCANJ
	end
	if brzina <= K.BRZINA_HOD then
		-- sporiji hod (palac na telefonu): tiše, ali nikad tiše od čučnja
		local t = math.clamp((brzina - K.BRZINA_HOD * 0.5) / (K.BRZINA_HOD * 0.5), 0, 1)
		return lerp(K.BUKA_SPORO, K.BUKA_HOD, t)
	end
	local t = math.clamp((brzina - K.BRZINA_HOD) / math.max(K.BRZINA_TRK - K.BRZINA_HOD, 1), 0, 1)
	return lerp(K.BUKA_HOD, K.BUKA_TRK, t)
end

function L.duzinaKoraka(brzina: number, cuci: boolean, K: any): number
	if stvarnoCuci(brzina, cuci, K) then
		return K.KORAK_CUCANJ
	end
	local t = math.clamp((brzina - K.BRZINA_HOD) / math.max(K.BRZINA_TRK - K.BRZINA_HOD, 1), 0, 1)
	return lerp(K.KORAK_HOD, K.KORAK_TRK, t)
end

function L.domet(jacina: number, K: any): number
	return K.DOMET_SLUHA * math.clamp(jacina, 0, 1)
end

function L.cuje(odX: number, odY: number, odZ: number, kaX: number, kaY: number, kaZ: number, jacina: number, K: any): boolean
	local d = L.domet(jacina, K)
	local dx, dy, dz = kaX - odX, kaY - odY, kaZ - odZ
	return dx * dx + dy * dy + dz * dz <= d * d
end

function L.jacinaGranja(brzina: number, cuci: boolean, K: any): number
	if brzina < K.GRANJE_MIN_BRZINA then
		return 0
	end
	if stvarnoCuci(brzina, cuci, K) then
		return K.GRANJE_CUCANJ
	end
	local t = math.clamp((brzina - K.BRZINA_HOD) / math.max(K.BRZINA_TRK - K.BRZINA_HOD, 1), 0, 1)
	return lerp(K.GRANJE_HOD, K.GRANJE_TRK, t)
end

function L.uGranju(dx: number, dz: number, vrsta: string, skala: number, K: any): boolean
	local r = K.GRANJE_VRSTE[vrsta]
	if not r then
		return false
	end
	local d = r * skala + K.GRANJE_LIK
	return dx * dx + dz * dz <= d * d
end

return table.freeze(L)
