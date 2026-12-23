--!strict
--[[
	POWERUP LOGIKA  (ModuleScript "PowerupLogika" u ReplicatedStorage.TillDawn.Powerupi) — čiste funkcije, bez game

	Testovi: python3 testovi/pokreni_powerupi.py <luau>

	  smer(x, z, rezX, rezZ) -> x, z              vodoravan jedinični smer (loš ulaz = rezervni smer)
	  razlog(stanje, sada) -> string?             zašto ne može sad (nil = može)
	  jacina(vrsta, jacina, m, KB) -> number?     buka posle powerupa onog ko je pravi (nil = tišina)
	  krug(n, r, okret) -> { {x, z} }             n tačaka na krugu
	  izaberi(broj, rnd) -> number                1..broj
]]

local L = {}

export type Stanje = {
	id: string,
	pasivni: boolean,
	ostalo: number, -- pritisaka još u ovoj rundi
	do_: number, -- dok traje efekat
	spreman: number, -- od kad sme opet
}

local function konacan(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) < 1e6
end

function L.smer(x: any, z: any, rezX: number, rezZ: number): (number, number)
	if konacan(x) and konacan(z) then
		local d = math.sqrt(x * x + z * z)
		if d > 1e-3 then
			return x / d, z / d
		end
	end
	local d = math.sqrt(rezX * rezX + rezZ * rezZ)
	if d < 1e-3 then
		return 0, -1
	end
	return rezX / d, rezZ / d
end

function L.razlog(s: Stanje, sada: number): string?
	if s.pasivni then
		return "Pasivni"
	elseif sada < s.do_ then
		return "Traje"
	elseif s.ostalo <= 0 then
		return "Potroseno"
	elseif sada < s.spreman then
		return "Hladjenje"
	end
	return nil
end

-- vrsta: "Korak" | "Granje" | "Doskok" | "Vadjenje" | nil. m: šta trenutno važi za onog ko pravi zvuk.
export type Modifikatori = { tiheRuke: boolean?, lakeNoge: boolean?, brzeNoge: boolean?, zvecka: number? }
function L.jacina(vrsta: string?, jacina: number, m: Modifikatori, KB: any): number?
	if vrsta == "Vadjenje" and m.tiheRuke then
		return nil
	end
	if vrsta == "Granje" and m.lakeNoge then
		return nil
	end
	local j = jacina
	if m.brzeNoge then
		if vrsta == "Korak" then
			j = math.min(j, KB.BUKA_HOD)
		elseif vrsta == "Granje" then
			j = math.min(j, KB.GRANJE_HOD)
		end
	end
	if vrsta == "Korak" and m.zvecka then
		j = math.max(j, m.zvecka)
	end
	return j
end

function L.krug(n: number, r: number, okret: number): { { x: number, z: number } }
	local t = {}
	for i = 1, n do
		local a = okret + (i - 1) / n * 2 * math.pi
		t[i] = { x = math.cos(a) * r, z = math.sin(a) * r }
	end
	return t
end

function L.izaberi(broj: number, rnd: number): number
	return math.clamp(math.floor(rnd * broj) + 1, 1, math.max(broj, 1))
end

return table.freeze(L)
