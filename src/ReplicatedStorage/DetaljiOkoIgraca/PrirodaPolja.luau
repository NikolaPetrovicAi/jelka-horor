--!nocheck
-- PrirodaPolja: ista polja kao u Raspored_Prirode_v2 (gustina, ivica, staze, sečine, biom), za telefon.
local M = {}

M.rMin = 345
M.rMax = 1440
M.stazaMin = 14
M.stazaDrvo = 18

M.PRICE = {
	{ 18, -470 }, { 150, -700 }, { -160, -820 }, { -30, -1240 }, { 4, -1300 },
	{ 690, 140 }, { 745, 110 }, { 700, 170 }, { 1010, -330 }, { 1070, -300 }, { 1150, 400 },
	{ -39, 553 }, { -10, 575 }, { 260, 665 }, { -310, 795 }, { -318, 1253 },
	{ -470, 18 }, { -700, 30 }, { -980, -35 }, { -1100, 40 }, { -1150, -25 },
}
M.VELIKA = {
	{ 726, 128, 45 },
	{ -1282, 0, 95 },
	{ -110, 1232, 45 },
}
M.PILANA = { -110, 1232 }

local function clamp(v, a, b)
	return v < a and a or (v > b and b or v)
end
local function sstep(a, b, v)
	local t = clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function N(x, z, skala, kanal)
	return math.noise(x / skala, z / skala, kanal + 0.5)
end
M.clamp, M.sstep, M.N = clamp, sstep, N

function M.biomZa(x, z)
	local ugao = math.deg(math.atan2(x, -z)) % 360
	ugao = (ugao + 14 * N(x, z, 240, 5) * 1.6) % 360
	return math.floor(((ugao + 45) % 360) / 90) + 1
end

function M.staza(x, z)
	local d, duz, strana = math.huge, 0, 0
	if z < 0 and math.abs(x) < d then
		d, duz, strana = math.abs(x), -z, (x > 0 and 1 or 2)
	end
	if z > 0 and math.abs(x) < d then
		d, duz, strana = math.abs(x), z, (x > 0 and 3 or 4)
	end
	if x > 0 and math.abs(z) < d then
		d, duz, strana = math.abs(z), x, (z > 0 and 5 or 6)
	end
	if x < 0 and math.abs(z) < d then
		d, duz, strana = math.abs(z), -x, (z > 0 and 7 or 8)
	end
	return d, duz, strana
end

function M.info(x, z)
	local r = math.sqrt(x * x + z * z)
	local makro = N(x, z, 430, 1) + 0.5 * N(x, z, 190, 2)
	local D = clamp((makro + 0.4) / 0.5, 0, 1)
	local pro = N(x, z, 140, 13)
	if pro > 0.36 then
		D *= clamp(1 - (pro - 0.36) / 0.08, 0.05, 1)
	end
	local rupa = N(x, z, 48, 3)
	if rupa > 0.38 then
		D *= 0.25
	end
	D = math.max(D, sstep(1270, 1360, r))
	local E = clamp(1 - math.abs(D - 0.35) / 0.3, 0, 1)
	local starost = clamp(0.45 + 1.1 * N(x, z, 320, 4) + (r - 750) / 1500, 0, 1)
	local dS, duz, strana = M.staza(x, z)
	local sirina = M.stazaDrvo + 14 * clamp(N(duz, strana * 37, 55, 6) + 0.5, 0, 1)
	return { r = r, D = D, E = E, starost = starost, dS = dS, sirinaStaze = sirina }
end

function M.secina(x, z)
	return clamp((N(x, z, 210, 11) - 0.12) / 0.2, 0, 1)
end

M.VRSTE = {
	Div1 = { R = 12, deblo = 5.6, jela = true, veliko = true },
	Div2 = { R = 11, deblo = 5.0, jela = true, veliko = true },
	Velika = { R = 6.5, deblo = 2.4, jela = true, veliko = true },
	Obicna = { R = 3.2, deblo = 1.0, jela = true },
	Mlada = { R = 1.6, deblo = 0.4, jela = true, mala = true },
	Suva = { R = 3.5, deblo = 1.3, jela = true, suva = true },
	Breza1 = { R = 2.4, deblo = 0.77, breza = true },
	Breza2 = { R = 2.8, deblo = 1.4, breza = true },
	KamenM = { R = 1.4, kamen = true },
	KamenS = { R = 3.4, kamen = true },
	KamenV = { R = 8.5, kamen = true },
	Siljak = { R = 4.5, kamen = true },
	Ploca = { R = 10, kamen = true },
	Litica = { R = 22, kamen = true },
	ZbunS = { R = 2.4, zbun = true },
	ZbunK = { R = 1.4, zbun = true },
	ZbunSuvi = { R = 1.4, zbun = true },
	PanjO = { R = 1.4, panj = true },
	PanjS = { R = 2.2, panj = true },
	PanjT = { R = 1.4, panj = true },
	Grana = { R = 1.5, grana = true },
	Balvan = { R = 4, balvan = true },
}

return M
