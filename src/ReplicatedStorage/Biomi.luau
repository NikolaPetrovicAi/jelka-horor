--!strict
--[[
	BIOMI  (ModuleScript "Biomi" u ReplicatedStorage) — radi i na klijentu i na serveru

	Mapa bioma za celu mapu. Sve se računa iz koordinata (sopstveni šum sa celobrojnim hešom),
	bez velikih podataka. ISTI račun je u Python-u za Blender (nit G, teksture terena):
	/mnt/project-files/tlo_biomi/B_mapa_bioma/biomi_mapa.py — ako menjaš ovde, menjaj i tamo.

	Koordinate: centar (0,0), sever = -Z, istok = +X. Biomi su sektori od 90° sa nepravilnim
	granicama na dijagonalama (pojas prelaza 40–80 studova), baza do r≈360 (takođe sa šumom). OD 21.12.2026: baza = kvadrat ±146 (baza 4×4), staze od ivice trga (66).

	API:
	  Biomi.uTacki(x, z, normalaY?) -> Rezultat
	      biom        "Baza" | "Sever" | "Istok" | "Jug" | "Zapad"   (VIDLJIVI biom: šta je na tlu baš tu;
	                  u pojasu prelaza nepravilne mrlje oba bioma, isto kao teksture terena)
	      biomId      0..4 (redosled kao Biomi.BIOMI)
	      tezine      { Baza, Sever, Istok, Jug, Zapad } glatke težine 0..1, zbir 1 (za maglu/svetlo)
	      varijanta   1..3 (mrlje tla unutar bioma, vidi Biomi.VARIJANTE)
	      tipTla      jedan od Biomi.TIPOVI_TLA (za korake: otisci i zvuk)
	      sneg        0..1 koliko snega ima na tlu
	      zona        nil | "ZvezdanaCistina" | "Bara" | "Lift" | "Pilana"
	      staza       nil | ime staze ("Sever_CrnaSuma", "Istok_Rudnik", "Jug_Kamp_Makadam", "Zapad_Breze")
	    normalaY (nije obavezno): Y normale terena (npr. iz VisinaSnega); < 0.75 = strmina => tipTla "Kamen".
	  Biomi.uPoziciji(pos: Vector3, normalaY?) -> Rezultat
	  Biomi.tezine(x, z) -> wBaza, wSever, wIstok, wJug, wZapad     (bez pravljenja tabele; za svaki frejm)
	  Biomi.biom(x, z) -> string                                    (vidljivi biom)
	  Biomi.tipTla(x, z, normalaY?) -> string
	  Biomi.IMENA_EN[biom] -> ime za igrača (engleski): Blackwood, The Old Mine, ...
	  Biomi.samoTest() -> (broj tačnih, ukupno)  poređenje sa Python referencom (pokreni u Studiju)

	Cena: ~25 µs po uTacki u Studiju (procena); tezine() je oko 3x jeftiniji.
]]

local Biomi = {}

export type Tezine = { Baza: number, Sever: number, Istok: number, Jug: number, Zapad: number }
export type Rezultat = {
	biom: string,
	biomId: number,
	tezine: Tezine,
	varijanta: number,
	tipTla: string,
	sneg: number,
	zona: string?,
	staza: string?,
}

Biomi.BIOMI = { "Baza", "Sever", "Istok", "Jug", "Zapad" } -- id 0..4 = indeks 1..5
Biomi.IMENA_EN = {
	Baza = "Base",
	Sever = "Blackwood",
	Istok = "The Old Mine",
	Jug = "Abandoned Logging Camp",
	Zapad = "Dead Birch Woods",
}
Biomi.TIPOVI_TLA = { "Sneg", "DubokSneg", "UtabanSneg", "Iglice", "Zemlja", "Kamen", "Sljunak", "Led", "Blato", "Kaldrma" }

type Varijanta = { opis: string, tip: string, sneg: number }
local function V(opis: string, tip: string, sneg: number): Varijanta
	return { opis = opis, tip = tip, sneg = sneg }
end
Biomi.VARIJANTE = {
	Baza = { V("Utaban sneg", "UtabanSneg", 0.70), V("Kaldrma (trg)", "Kaldrma", 0.20) },
	Sever = { V("Iglice gusto", "Iglice", 0.20), V("Zemlja i koren", "Zemlja", 0.10), V("Iglice sa snegom", "Iglice", 0.50) },
	Istok = {
		V("Kamen i sljunak", "Sljunak", 0.35),
		V("Ledena kora preko kamena", "Led", 0.25),
		V("Kamen sa snegom u pukotinama", "Kamen", 0.60),
	},
	Jug = { V("Utaban prljav sneg", "UtabanSneg", 0.60), V("Blato sa piljevinom", "Blato", 0.15), V("Kolotrazine", "Blato", 0.35) },
	Zapad = { V("Dubok sneg", "DubokSneg", 1.00), V("Sneg sa suvom travom", "Sneg", 0.80), V("Sneg uz kamen", "Sneg", 0.75) },
} :: { [string]: { Varijanta } }

-- pragovi šuma za varijante (iz kvantila u Python-u: 45% / 30% / 25%)
local PRAGOVI: { [number]: { number } } = {
	[1] = { 0.4892, 0.605 },
	[2] = { 0.4857, 0.5821 },
	[3] = { 0.4854, 0.6084 },
	[4] = { 0.487, 0.6109 },
}

-- 21.12.2026 baza 4×4 (nit trga): baza = kvadrat do ograde, tlo bioma počinje odmah iza nje; staze do trga
local BAZA_KV = 146 -- pola stranice kvadrata baze (ograda 138 + 8)
local TRG_KV = 66 -- trg (kaldrma) = kvadrat |x|,|z| < 66
local STAZA_POCETAK = 66 -- staze počinju na ivici trga
local CIST_X, CIST_Z, CIST_R = 0, -1306, (70 + 105) / 2
local BARA_X, BARA_Z, BARA_R = -333, 1243, 40
local ZONE_RAVNE = {
	{ ime = "Lift", x = 721, z = 127, r = 45 },
	{ ime = "Pilana", x = -110, z = 1232, r = 55 },
}
type Staza = { ime: string, osaZ: boolean, znak: number, kraj: number, hw: number, tip: string }
local STAZE: { Staza } = {
	{ ime = "Sever_CrnaSuma", osaZ = true, znak = -1, kraj = 980, hw = 6, tip = "Zemlja" },
	{ ime = "Istok_Rudnik", osaZ = false, znak = 1, kraj = 800, hw = 6, tip = "Sljunak" },
	{ ime = "Jug_Kamp_Makadam", osaZ = true, znak = 1, kraj = 1100, hw = 10, tip = "Sljunak" },
	{ ime = "Zapad_Breze", osaZ = false, znak = -1, kraj = 980, hw = 6, tip = "Kamen" },
}
local KAMEN_NY = 0.75
local SQ = 0.7071067811865476
local M32 = 4294967296

------------------------------------------------------------------ šum (bit-isti kao Python)
local function mul32(a: number, b: number): number
	local alo = a % 65536
	local ahi = (a - alo) / 65536
	return ((ahi * b) % 65536 * 65536 + alo * b) % M32
end

local function hes(ix: number, iy: number, seed: number): number
	local h = (mul32(seed % M32, 0x9E3779B1) + mul32(ix % M32, 0x85EBCA77) + mul32(iy % M32, 0xC2B2AE3D)) % M32
	h = bit32.bxor(h, bit32.rshift(h, 15))
	h = mul32(h, 0x2C1B3C6D)
	h = bit32.bxor(h, bit32.rshift(h, 12))
	h = mul32(h, 0x297A2D39)
	h = bit32.bxor(h, bit32.rshift(h, 15))
	return h / M32
end

local function sum(x: number, y: number, seed: number): number
	local ix = math.floor(x)
	local iy = math.floor(y)
	local fx = x - ix
	local fy = y - iy
	local ux = fx * fx * (3 - 2 * fx)
	local uy = fy * fy * (3 - 2 * fy)
	local a = hes(ix, iy, seed)
	local b = hes(ix + 1, iy, seed)
	local c = hes(ix, iy + 1, seed)
	local d = hes(ix + 1, iy + 1, seed)
	local ab = a + (b - a) * ux
	local cd = c + (d - c) * ux
	return ab + (cd - ab) * uy
end

local function fbm(x: number, y: number, seed: number, okt: number): number
	local s, amp, uk, f = 0, 1, 0, 1
	for o = 0, okt - 1 do
		s += sum(x * f, y * f, seed + o * 101) * amp
		uk += amp
		amp *= 0.5
		f *= 2
	end
	return s / uk
end

local function ss(a: number, b: number, x: number): number
	local t = (x - a) / (b - a)
	if t < 0 then
		t = 0
	elseif t > 1 then
		t = 1
	end
	return t * t * (3 - 2 * t)
end

local function rastegni(v: number): number
	v = 0.5 + (v - 0.5) * 2.2 -- granice 0,0001..0,9999: težina 0 ili 1 nikad ne "pobedi" pogrešno
	if v < 0.0001 then
		return 0.0001
	elseif v > 0.9999 then
		return 0.9999
	end
	return v
end

local function meander(s: number, k: number): number
	return (7 * math.sin(s / 97 + k * 1.7) + 4 * math.sin(s / 41 + k * 2.9) + 1.5 * math.sin(s / 17 + k)) * ss(300, 420, s)
end

------------------------------------------------------------------ račun
-- vraća: wB (baza), wx (deo van baze koji pripada X-biomu), ix, iz (id biomâ sa strane X i Z)
local function osnova(x: number, z: number): (number, number, number, number)
	local ax, az = math.abs(x), math.abs(z)
	local kv = math.max(ax, az) + 3 * (2 * fbm(x / 40, z / 40, 13, 2) - 1)
	local wB = 1 - ss(BAZA_KV - 3, BAZA_KV + 3, kv)
	local t = (ax - az) * SQ
	local a = (ax + az) * SQ
	local q = (if x >= 0 then 0 else 1) + (if z < 0 then 0 else 2)
	local off = 75 * (2 * fbm(a / 170, q * 7.3, 20, 3) - 1) + 14 * (2 * fbm(x / 28, z / 28, 30, 2) - 1)
	local w = 40 + 40 * fbm(a / 220, q * 5.1 + 50, 21, 2)
	local wx = ss(-w / 2, w / 2, t + off)
	local ix = if x >= 0 then 2 else 4 -- Istok / Zapad
	local iz = if z < 0 then 1 else 3 -- Sever / Jug
	return wB, wx, ix, iz
end

function Biomi.tezine(x: number, z: number): (number, number, number, number, number)
	local wB, wx, ix, iz = osnova(x, z)
	local a = (1 - wB) * wx -- X strana (Istok ili Zapad)
	local b = (1 - wB) * (1 - wx) -- Z strana (Sever ili Jug)
	return wB,
		if iz == 1 then b else 0,
		if ix == 2 then a else 0,
		if iz == 3 then b else 0,
		if ix == 4 then a else 0
end

local function vidljivi(x: number, z: number, wB: number, wx: number, ix: number, iz: number): number
	local d1 = rastegni(fbm(x / 18, z / 18, 40, 2))
	if wB > d1 then
		return 0
	end
	local d2 = rastegni(fbm(x / 18, z / 18, 41, 2))
	return if wx > d2 then ix else iz
end

local function stazaU(x: number, z: number): (string?, string?)
	local best: Staza? = nil
	local bp = 0
	for k, st in STAZE do
		local s, lat
		if st.osaZ then
			s, lat = z * st.znak, x
		else
			s, lat = x * st.znak, z
		end
		if s >= STAZA_POCETAK - 10 and s <= st.kraj + 30 then
			lat -= meander(s, k - 1)
			local hwe = 1.5 + (st.hw - 1.5) * ss(BAZA_KV, BAZA_KV + 30, s) -- u bazi uže (ulica 12)
			local p = (1 - ss(hwe, hwe + 8, math.abs(lat)))
				* ss(STAZA_POCETAK - 6, STAZA_POCETAK + 6, s)
				* (1 - ss(st.kraj - 40, st.kraj + 20, s))
			if p > bp then
				bp = p
				best = st
			end
		end
	end
	if best and bp > 0.5 then
		return best.ime, best.tip
	end
	return nil, nil
end

function Biomi.uTacki(x: number, z: number, normalaY: number?): Rezultat
	local wB, wx, ix, iz = osnova(x, z)
	local bid = vidljivi(x, z, wB, wx, ix, iz)
	local biom = Biomi.BIOMI[bid + 1]
	local var
	if bid == 0 then
		var = if math.max(math.abs(x), math.abs(z)) < TRG_KV then 2 else 1
	else
		local v = fbm(x / 60, z / 60, 100 + bid * 13, 3)
		local p = PRAGOVI[bid]
		var = if v < p[1] then 1 elseif v < p[2] then 2 else 3
	end
	local vd = Biomi.VARIJANTE[biom][var]
	local tip, sneg = vd.tip, vd.sneg
	local zona: string? = nil
	local cx, cz = x - CIST_X, z - CIST_Z
	local dc = math.sqrt(cx * cx + cz * cz) + 12 * (2 * fbm(x / 20, z / 20, 60, 2) - 1)
	if dc < CIST_R and bid == 1 then
		zona, tip, sneg = "ZvezdanaCistina", "DubokSneg", 1
	end
	local bx, bz = x - BARA_X, z - BARA_Z
	if math.sqrt(bx * bx + bz * bz) < BARA_R then
		zona, tip, sneg = "Bara", "Led", 0.1
	end
	for _, zr in ZONE_RAVNE do
		local dx, dz = x - zr.x, z - zr.z
		if dx * dx + dz * dz < zr.r * zr.r then
			zona = zr.ime
		end
	end
	local imeStaze, tipStaze = stazaU(x, z)
	if imeStaze then
		tip = tipStaze :: string
	elseif normalaY and normalaY < KAMEN_NY then
		tip = "Kamen"
	end
	local t: Tezine = { Baza = wB, Sever = 0, Istok = 0, Jug = 0, Zapad = 0 }
	local tz = t :: any
	tz[Biomi.BIOMI[ix + 1]] = (1 - wB) * wx
	tz[Biomi.BIOMI[iz + 1]] = (1 - wB) * (1 - wx)
	return {
		biom = biom,
		biomId = bid,
		tezine = t,
		varijanta = var,
		tipTla = tip,
		sneg = sneg,
		zona = zona,
		staza = imeStaze,
	}
end

function Biomi.uPoziciji(pos: Vector3, normalaY: number?): Rezultat
	return Biomi.uTacki(pos.X, pos.Z, normalaY)
end

function Biomi.biom(x: number, z: number): string
	local wB, wx, ix, iz = osnova(x, z)
	return Biomi.BIOMI[vidljivi(x, z, wB, wx, ix, iz) + 1]
end

function Biomi.tipTla(x: number, z: number, normalaY: number?): string
	return Biomi.uTacki(x, z, normalaY).tipTla
end

------------------------------------------------------------------ provera prema Python referenci
-- { x, z, biomId, varijanta, tipTla, tezina Sever (4 dec.), zona, staza }  (iz test_tacke.json)
local TEST: { { any } } = {
	{ 821.87, 505.21, 2, 3, "Kamen", 0.0, "", "" },
	{ -183.36, -86.71, 4, 2, "Sneg", 0.0, "", "" },
	{ 1075.79, 195.71, 2, 1, "Sljunak", 0.0, "", "" },
	{ 592.1, 795.0, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ -1217.47, 404.15, 4, 3, "Sneg", 0.0, "", "" },
	{ 1426.87, 160.74, 2, 3, "Kamen", 0.0, "", "" },
	{ 783.42, 177.62, 2, 3, "Kamen", 0.0, "", "" },
	{ 858.19, -588.15, 2, 3, "Kamen", 0.0, "", "" },
	{ -1115.66, -1407.55, 1, 2, "Zemlja", 1.0, "", "" },
	{ -148.84, -189.85, 1, 1, "Iglice", 1.0, "", "" },
	{ -387.61, -856.25, 1, 1, "Iglice", 1.0, "", "" },
	{ 1280.29, -274.41, 2, 1, "Sljunak", 0.0, "", "" },
	{ 431.6, 1060.21, 3, 2, "Blato", 0.0, "", "" },
	{ 968.28, -798.18, 2, 3, "Kamen", 0.0, "", "" },
	{ -169.76, -1325.09, 1, 3, "Iglice", 1.0, "", "" },
	{ -818.28, -655.85, 4, 1, "DubokSneg", 0.0, "", "" },
	{ 163.75, -619.22, 1, 1, "Iglice", 1.0, "", "" },
	{ -1308.55, 485.75, 4, 3, "Sneg", 0.0, "", "" },
	{ 982.89, 171.1, 2, 3, "Kamen", 0.0, "", "" },
	{ 394.99, 851.69, 3, 3, "Blato", 0.0, "", "" },
	{ 774.26, 492.94, 2, 3, "Kamen", 0.0, "", "" },
	{ -436.42, -280.84, 4, 1, "DubokSneg", 0.0, "", "" },
	{ 1412.09, 942.06, 2, 3, "Kamen", 0.0, "", "" },
	{ 1179.36, -999.08, 2, 1, "Sljunak", 0.0, "", "" },
	{ 835.15, -1431.86, 1, 2, "Zemlja", 1.0, "", "" },
	{ -916.08, -1229.86, 1, 2, "Zemlja", 1.0, "", "" },
	{ -99.84, 667.08, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ -1368.59, -114.37, 4, 2, "Sneg", 0.0, "", "" },
	{ -1037.13, -1016.18, 4, 3, "Sneg", 0.0176, "", "" },
	{ 549.15, 3.13, 2, 3, "Sljunak", 0.0, "", "Istok_Rudnik" },
	{ 734.29, -1043.06, 1, 1, "Iglice", 1.0, "", "" },
	{ 1402.53, 588.96, 2, 3, "Kamen", 0.0, "", "" },
	{ -522.52, -161.53, 4, 3, "Sneg", 0.0, "", "" },
	{ -388.62, -356.94, 1, 1, "Iglice", 0.246, "", "" },
	{ -91.33, -595.46, 1, 3, "Iglice", 1.0, "", "" },
	{ -931.59, 390.85, 4, 1, "DubokSneg", 0.0, "", "" },
	{ -1110.24, -414.56, 4, 1, "DubokSneg", 0.0, "", "" },
	{ -72.89, -1237.05, 1, 2, "Zemlja", 1.0, "", "" },
	{ -819.27, -1145.98, 1, 1, "Iglice", 1.0, "", "" },
	{ 509.44, 1385.69, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ -188.54, 1225.74, 3, 3, "Blato", 0.0, "", "" },
	{ 998.03, 599.12, 2, 1, "Sljunak", 0.0, "", "" },
	{ 600.8, -702.39, 1, 3, "Iglice", 1.0, "", "" },
	{ -562.9, 1407.53, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ 996.78, 836.25, 2, 2, "Led", 0.0, "", "" },
	{ 914.29, 650.67, 2, 1, "Sljunak", 0.0, "", "" },
	{ -337.56, -151.92, 4, 2, "Sneg", 0.0, "", "" },
	{ -635.02, -683.28, 1, 1, "Iglice", 0.8453, "", "" },
	{ 547.49, -1210.83, 1, 3, "Iglice", 1.0, "", "" },
	{ -1080.74, 1207.81, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ -900.28, -132.67, 4, 1, "DubokSneg", 0.0, "", "" },
	{ -1477.91, -892.91, 4, 2, "Sneg", 0.0, "", "" },
	{ 860.77, -582.13, 2, 2, "Led", 0.0, "", "" },
	{ 494.55, 237.66, 2, 1, "Sljunak", 0.0, "", "" },
	{ 615.5, -969.68, 1, 1, "Iglice", 1.0, "", "" },
	{ 842.19, 1069.84, 3, 3, "Blato", 0.0, "", "" },
	{ -123.25, 775.56, 3, 3, "Blato", 0.0, "", "" },
	{ 206.22, 658.39, 3, 2, "Blato", 0.0, "", "" },
	{ -1080.61, -203.72, 4, 1, "DubokSneg", 0.0, "", "" },
	{ -1156.41, 381.93, 4, 2, "Sneg", 0.0, "", "" },
	{ 0, -1306, 1, 3, "DubokSneg", 1.0, "ZvezdanaCistina", "" },
	{ -333, 1243, 3, 2, "Led", 0.0, "Bara", "" },
	{ 721, 127, 2, 3, "Kamen", 0.0, "Lift", "" },
	{ 0, -600, 1, 1, "Zemlja", 1.0, "", "Sever_CrnaSuma" },
	{ 400, 400, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ -300, -310, 4, 1, "DubokSneg", 0.3697, "", "" },
	{ 5, 50, 0, 2, "Kaldrma", 0.0, "", "" },
	{ 600, -610, 1, 2, "Zemlja", 0.3347, "", "" },
	{ -700, 690, 4, 1, "DubokSneg", 0.0, "", "" },
	{ -900, -880, 1, 1, "Iglice", 0.0093, "", "" },
	{ 1000, 1010, 2, 3, "Kamen", 0.0, "", "" },
	{ 380, 15, 2, 1, "Sljunak", 0.0, "", "" },
	{ -20, 355, 3, 1, "UtabanSneg", 0.0, "", "" },
	{ 250, -262, 1, 2, "Zemlja", 0.9562, "", "" },
	{ 820, -790, 2, 1, "Sljunak", 0.0, "", "" },
	{ 0, 1000, 3, 1, "Sljunak", 0.0, "", "Jug_Kamp_Makadam" },
	{ 0, -100, 0, 1, "Zemlja", 0.0, "", "Sever_CrnaSuma" },
	{ 0, -200, 1, 2, "Zemlja", 1.0, "", "Sever_CrnaSuma" },
	{ 150, 0, 2, 1, "Sljunak", 0.0, "", "Istok_Rudnik" },
	{ -170, 90, 4, 1, "DubokSneg", 0.0, "", "" },
	{ -200, -200, 1, 1, "Iglice", 0.8123, "", "" },
	{ 120, -120, 0, 1, "UtabanSneg", 0.0, "", "" },
	{ 5, -120, 0, 1, "Zemlja", 0.0, "", "Sever_CrnaSuma" },
	{ 30, -120, 0, 1, "UtabanSneg", 0.0, "", "" },
	{ -250, 0, 4, 1, "Kamen", 0.0, "", "Zapad_Breze" },
	{ 0, 250, 3, 2, "Sljunak", 0.0, "", "Jug_Kamp_Makadam" },
}

function Biomi.samoTest(): (number, number)
	local ok = 0
	for _, t in TEST do
		local r = Biomi.uTacki(t[1], t[2])
		local dobro = r.biomId == t[3]
			and r.varijanta == t[4]
			and r.tipTla == t[5]
			and math.abs(r.tezine.Sever - t[6]) < 0.0002
			and (r.zona or "") == t[7]
			and (r.staza or "") == t[8]
		if dobro then
			ok += 1
		else
			warn(
				("Biomi.samoTest: razlika u (%g, %g): biom %d/%d var %d/%d tlo %s/%s Sever %.4f/%.4f zona %s/%s staza %s/%s"):format(
					t[1], t[2], r.biomId, t[3], r.varijanta, t[4], r.tipTla, t[5], r.tezine.Sever, t[6],
					r.zona or "-", t[7], r.staza or "-", t[8]
				)
			)
		end
	end
	return ok, #TEST
end

return Biomi
