--!strict
--[[
	KOMPAS  (ModuleScript "Kompas" u ReplicatedStorage.TillDawn.UI) — čista matematika, T8

	Ugao za remote "Cuvar_Smer" (cuvar, ugaoStepeni). Ugovor:
	  ugaoStepeni = SVETSKI smer od igrača ka čuvaru u ravni XZ, u stepenima 0..360,
	  0 = sever (-Z), 90 = istok (+X), 180 = jug (+Z), 270 = zapad (-X)  (kao Biomi: sever = -Z, istok = +X).
	Server (T10/T11) ga računa sa Kompas.svetskiUgao(igracPoz, cuvarPoz); klijent (T8) ga okreće
	prema kameri sa Kompas.naEkranu(ugao, pogledKamere).

	Bez `game`: testira se van Roblox-a (testovi/ui.spec.luau).
]]

local K = {}

local function normalizuj360(u: number): number
	u = u % 360
	if u < 0 then
		u += 360
	end
	return u
end

local function normalizuj180(u: number): number
	u = normalizuj360(u)
	if u > 180 then
		u -= 360
	end
	return u
end

K.normalizuj360 = normalizuj360
K.normalizuj180 = normalizuj180

-- Svetski smer (0 = -Z sever, 90 = +X istok) iz vektora dx, dz.
function K.ugaoVektora(dx: number, dz: number): number
	if dx == 0 and dz == 0 then
		return 0
	end
	return normalizuj360(math.deg(math.atan2(dx, -dz)))
end

-- Od tačke (odX, odZ) ka tački (doX, doZ). Prima i Vector3 preko .X/.Z (vidi svetskiUgao).
function K.ugaoIzmedju(odX: number, odZ: number, doX: number, doZ: number): number
	return K.ugaoVektora(doX - odX, doZ - odZ)
end

-- Roblox zgodna verzija: od, do su Vector3 (ili bilo šta sa X i Z).
function K.svetskiUgao(od: { X: number, Z: number }, ka: { X: number, Z: number }): number
	return K.ugaoIzmedju(od.X, od.Z, ka.X, ka.Z)
end

-- Ugao na ekranu u odnosu na pogled kamere: -180..180, 0 = pravo napred, + = desno, - = levo.
-- pogledX/pogledZ = LookVector kamere (X, Z).
function K.naEkranu(svetski: number, pogledX: number, pogledZ: number): number
	local kamera = K.ugaoVektora(pogledX, pogledZ)
	return normalizuj180(svetski - kamera)
end

-- Tekst smera za igrača (engleski), npr. "behind you", "to your left".
function K.opisSmera(naEkranu: number): string
	local a = math.abs(naEkranu)
	if a <= 30 then
		return "ahead"
	elseif a >= 140 then
		return "behind you"
	elseif naEkranu > 0 then
		return "to your right"
	else
		return "to your left"
	end
end

return table.freeze(K)
