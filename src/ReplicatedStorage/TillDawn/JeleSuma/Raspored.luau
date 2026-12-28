--!strict
--[[
	RASPORED  (ModuleScript "Raspored" u ReplicatedStorage.TillDawn.JeleSuma)

	Čiste funkcije za jele u rundi (bez `game`). Testovi: python3 testovi/pokreni_jelesuma.py <luau>.
	Slučajnost se prosleđuje kao funkcija `rng() -> [0, 1)`.

	  Raspored.talasi(brojTragaca) -> { number }            broj jela po talasu (najmanje K.NAJMANJE ukupno)
	  Raspored.mesta(broj, talas, rng) -> { Mesto }         zone i parovi za jedan talas, izmešano
	  Raspored.vrsta(zona, rng) -> "Tragac"|"Cuvar"|"Skin"  zona 1..3; nil = prosek (nagrada čuvara)
	  Raspored.tacka(biom, zona, rng) -> (x, z)             ravnomerno po površini zone
	  Raspored.zona(biom, x, z) -> number?                  1..3; nil = van mesta gde jele niču
	  Raspored.kodIgraca(biom, x, z, rng) -> (x, z, zona)?  tačka blizu igrača (KOD_IGRACA); nil = van zona, probaj opet
	  Raspored.dovoljnoDaleko(x, z, tacke, razmak) -> boolean
]]

local K = require(script.Parent.KonfigSuma)

local Raspored = {}

export type Mesto = { zona: number, broj: number } -- broj 1 ili 2 (par)
export type Tacka = { x: number, z: number }

function Raspored.talasi(brojTragaca: number): { number }
	local n: { number } = {}
	local zbir = 0
	for i, t in K.TALASI do
		n[i] = math.ceil(math.max(1, brojTragaca) * t.poTragacu)
		zbir += n[i]
	end
	n[1] += math.max(0, K.NAJMANJE - zbir)
	return n
end

-- Ceo broj jela po zoni, zbir tačno `broj` (ostaci idu zonama sa najvećim ostatkom).
local function poZonama(broj: number, udeli: { number }): { number }
	local n: { number } = {}
	type Ostatak = { zona: number, o: number }
	local ostaci: { Ostatak } = {}
	local zbir = 0
	for i, u in udeli do
		local tacno = broj * u
		n[i] = math.floor(tacno + 1e-9)
		zbir += n[i]
		if u > 0 then
			table.insert(ostaci, { zona = i, o = tacno - n[i] })
		end
	end
	table.sort(ostaci, function(a: Ostatak, b: Ostatak): boolean
		if a.o ~= b.o then
			return a.o > b.o
		end
		return a.zona > b.zona
	end)
	for i = 1, broj - zbir do
		n[ostaci[(i - 1) % #ostaci + 1].zona] += 1
	end
	return n
end

function Raspored.mesta(broj: number, talas: number, rng: () -> number): { Mesto }
	local n = poZonama(broj, K.TALASI[talas].zone)
	local izlaz: { Mesto } = {}
	for _ = 1, math.floor(broj * K.UDEO_U_PARU / 2 + 0.5) do
		local moze: { number } = {}
		for zona, k in n do
			if k >= 2 then
				table.insert(moze, zona)
			end
		end
		if #moze == 0 then
			break
		end
		local zona = moze[1 + math.floor(rng() * #moze)]
		n[zona] -= 2
		table.insert(izlaz, { zona = zona, broj = 2 })
	end
	for zona, k in n do
		for _ = 1, k do
			table.insert(izlaz, { zona = zona, broj = 1 })
		end
	end
	for i = #izlaz, 2, -1 do
		local j = 1 + math.floor(rng() * i)
		izlaz[i], izlaz[j] = izlaz[j], izlaz[i]
	end
	return izlaz
end

function Raspored.vrsta(zona: number?, rng: () -> number): string
	local skin = if zona then K.SKIN_PO_ZONI[zona] else 0.25
	if rng() < skin then
		return "Skin"
	end
	local t, c = K.TRAGAC_PREMA_CUVAR[1], K.TRAGAC_PREMA_CUVAR[2]
	return if rng() * (t + c) < t then "Tragac" else "Cuvar"
end

-- Koordinate kao u Biomi: sever = -Z, istok = +X.
function Raspored.tacka(biom: string, zona: number, rng: () -> number): (number, number)
	local z = K.ZONE[zona]
	local ugao = math.rad(K.UGAO_BIOMA[biom] + (rng() * 2 - 1) * K.POLA_SEKTORA)
	local r = math.sqrt(z[1] * z[1] + rng() * (z[2] * z[2] - z[1] * z[1]))
	return r * math.sin(ugao), -r * math.cos(ugao)
end

function Raspored.zona(biom: string, x: number, z: number): number?
	local ugao = (math.deg(math.atan2(x, -z)) - K.UGAO_BIOMA[biom] + 180) % 360 - 180
	if math.abs(ugao) > K.POLA_SEKTORA then
		return nil
	end
	local r = math.sqrt(x * x + z * z)
	for i, granice in K.ZONE do
		if r >= granice[1] and r <= granice[2] then
			return i
		end
	end
	return nil
end

function Raspored.kodIgraca(biom: string, x: number, z: number, rng: () -> number): (number?, number?, number?)
	local a = rng() * 2 * math.pi
	local d = K.KOD_IGRACA[1] + rng() * (K.KOD_IGRACA[2] - K.KOD_IGRACA[1])
	local nx, nz = x + math.cos(a) * d, z + math.sin(a) * d
	local zona = Raspored.zona(biom, nx, nz)
	if not zona then
		return nil, nil, nil
	end
	return nx, nz, zona
end

function Raspored.dovoljnoDaleko(x: number, z: number, tacke: { Tacka }, razmak: number): boolean
	for _, t in tacke do
		local dx, dz = t.x - x, t.z - z
		if dx * dx + dz * dz < razmak * razmak then
			return false
		end
	end
	return true
end

return table.freeze(Raspored)
