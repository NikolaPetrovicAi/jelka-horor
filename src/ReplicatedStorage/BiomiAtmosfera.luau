--!strict
--[[
	BIOMI ATMOSFERA (ModuleScript u ReplicatedStorage)  – nit C plana "tlo po biomima"

	Profili magle (Atmosphere), svetla (Lighting) i boje slike (ColorCorrection) po biomu, za noć i dan,
	i čestice po biomu. Koristi ih klijentska skripta StarterPlayerScripts.BiomAtmosfera.

	Biomi (ključevi):
	  Baza    = centar sa tajkunima (r < ~400), vrednosti kao do sada (Faza2_SvetloPodesavanja)
	  S       = sever, Blackwood: gusta, skoro crna zelenkasta magla, padaju iglice
	  I       = istok, The Old Mine: hladna sivo-plava, ledeni kristali u vazduhu
	  J       = jug, Abandoned Logging Camp: topla smeđa, slab dim pri tlu, piljevina/pepeo
	  Z       = zapad, Dead Birch Woods: mlečno bela, najsvetlija, gust sneg
	  Cistina = Zvezdana čistina na severu (0, -1306): retka magla, vidi se nebo

	M.tezine(x, z) vraća težine bioma (zbir 1). Ako postoji ReplicatedStorage.Biomi (nit B), koristi
	Biomi.tezine(x, z) (prelaz ka bazi već uračunat); inače rezerva po uglu
	(ista formula sa šumom kao PrirodaPolja.biomZa, da se poklopi sa rasporedom drveća).
]]

local M = {}

export type Profil = {
	-- Atmosphere
	gustina: number,
	pomak: number, -- Atmosphere.Offset
	boja: Color3,
	opadanje: Color3, -- Atmosphere.Decay
	izmaglica: number, -- Atmosphere.Haze
	-- Lighting
	ambijent: Color3,
	spoljniAmbijent: Color3,
	nijansaGore: Color3, -- ColorShift_Top
	-- ColorCorrection
	ton: Color3,
	zasicenost: number,
	kontrast: number,
	osvetljenje: number,
	-- čestice (0 = nema) i množilac snega iz SnegCestice
	iglice: number,
	kristali: number,
	pepeo: number,
	dim: number,
	sneg: number,
}

export type Tezine = { [string]: number }

local rgb = Color3.fromRGB

M.BIOMI = { "Baza", "S", "I", "J", "Z", "Cistina" }

-- NOĆ (igra je trenutno stalno noću). Baza = tačno vrednosti iz Faza2_SvetloPodesavanja.
M.Noc = {
	Baza = {
		gustina = 0.70, pomak = 0.25, boja = rgb(38, 46, 68), opadanje = rgb(14, 17, 28), izmaglica = 2.2,
		ambijent = rgb(18, 20, 30), spoljniAmbijent = rgb(55, 65, 95), nijansaGore = rgb(90, 110, 160),
		ton = rgb(255, 255, 255), zasicenost = 0, kontrast = 0, osvetljenje = 0,
		iglice = 0, kristali = 0, pepeo = 0, dim = 0, sneg = 1,
	},
	S = {
		gustina = 0.84, pomak = 0.08, boja = rgb(16, 27, 21), opadanje = rgb(5, 10, 7), izmaglica = 2.9,
		ambijent = rgb(9, 13, 10), spoljniAmbijent = rgb(28, 40, 32), nijansaGore = rgb(55, 85, 66),
		ton = rgb(214, 236, 220), zasicenost = -0.2, kontrast = 0.1, osvetljenje = -0.04,
		iglice = 1, kristali = 0, pepeo = 0, dim = 0, sneg = 0.45,
	},
	I = {
		gustina = 0.66, pomak = 0.32, boja = rgb(58, 71, 94), opadanje = rgb(24, 33, 50), izmaglica = 1.7,
		ambijent = rgb(17, 22, 34), spoljniAmbijent = rgb(62, 78, 112), nijansaGore = rgb(120, 148, 195),
		ton = rgb(218, 232, 255), zasicenost = -0.35, kontrast = 0.12, osvetljenje = 0,
		iglice = 0, kristali = 1, pepeo = 0, dim = 0, sneg = 0.6,
	},
	J = {
		gustina = 0.73, pomak = 0.2, boja = rgb(62, 47, 34), opadanje = rgb(25, 16, 9), izmaglica = 2.4,
		ambijent = rgb(24, 19, 14), spoljniAmbijent = rgb(72, 58, 46), nijansaGore = rgb(145, 112, 80),
		ton = rgb(255, 234, 208), zasicenost = -0.12, kontrast = 0.05, osvetljenje = 0,
		iglice = 0, kristali = 0, pepeo = 1, dim = 1, sneg = 0.75,
	},
	Z = {
		gustina = 0.78, pomak = 0.48, boja = rgb(118, 124, 138), opadanje = rgb(62, 66, 78), izmaglica = 3.1,
		ambijent = rgb(30, 32, 40), spoljniAmbijent = rgb(96, 102, 122), nijansaGore = rgb(155, 165, 195),
		ton = rgb(242, 245, 255), zasicenost = -0.45, kontrast = -0.04, osvetljenje = 0.05,
		iglice = 0, kristali = 0, pepeo = 0, dim = 0, sneg = 2.2,
	},
	Cistina = {
		gustina = 0.42, pomak = 0.05, boja = rgb(28, 35, 60), opadanje = rgb(10, 12, 24), izmaglica = 1.0,
		ambijent = rgb(16, 19, 30), spoljniAmbijent = rgb(70, 82, 125), nijansaGore = rgb(110, 130, 200),
		ton = rgb(228, 234, 255), zasicenost = -0.05, kontrast = 0.05, osvetljenje = 0.02,
		iglice = 0.15, kristali = 0, pepeo = 0, dim = 0, sneg = 1.3,
	},
} :: { [string]: Profil }

-- DAN (za budući ciklus dan/noć). Isti karakter, svetlije i ređe.
M.Dan = {
	Baza = {
		gustina = 0.38, pomak = 0.2, boja = rgb(190, 198, 212), opadanje = rgb(120, 130, 150), izmaglica = 1.4,
		ambijent = rgb(90, 95, 105), spoljniAmbijent = rgb(140, 145, 155), nijansaGore = rgb(220, 225, 235),
		ton = rgb(255, 255, 255), zasicenost = 0, kontrast = 0, osvetljenje = 0,
		iglice = 0, kristali = 0, pepeo = 0, dim = 0, sneg = 1,
	},
	S = {
		gustina = 0.6, pomak = 0.06, boja = rgb(92, 112, 98), opadanje = rgb(40, 56, 46), izmaglica = 2.2,
		ambijent = rgb(50, 60, 52), spoljniAmbijent = rgb(90, 104, 94), nijansaGore = rgb(160, 185, 165),
		ton = rgb(225, 240, 228), zasicenost = -0.15, kontrast = 0.08, osvetljenje = -0.05,
		iglice = 1, kristali = 0, pepeo = 0, dim = 0, sneg = 0.45,
	},
	I = {
		gustina = 0.42, pomak = 0.3, boja = rgb(170, 184, 205), opadanje = rgb(105, 122, 150), izmaglica = 1.2,
		ambijent = rgb(80, 90, 110), spoljniAmbijent = rgb(130, 142, 165), nijansaGore = rgb(200, 215, 240),
		ton = rgb(228, 238, 255), zasicenost = -0.3, kontrast = 0.1, osvetljenje = 0,
		iglice = 0, kristali = 1, pepeo = 0, dim = 0, sneg = 0.6,
	},
	J = {
		gustina = 0.45, pomak = 0.18, boja = rgb(185, 165, 140), opadanje = rgb(120, 98, 75), izmaglica = 1.8,
		ambijent = rgb(100, 88, 74), spoljniAmbijent = rgb(150, 135, 118), nijansaGore = rgb(235, 215, 185),
		ton = rgb(255, 240, 220), zasicenost = -0.08, kontrast = 0.04, osvetljenje = 0,
		iglice = 0, kristali = 0, pepeo = 1, dim = 1, sneg = 0.75,
	},
	Z = {
		gustina = 0.55, pomak = 0.45, boja = rgb(225, 228, 235), opadanje = rgb(185, 190, 200), izmaglica = 2.6,
		ambijent = rgb(110, 114, 124), spoljniAmbijent = rgb(165, 170, 182), nijansaGore = rgb(235, 240, 250),
		ton = rgb(245, 248, 255), zasicenost = -0.35, kontrast = -0.05, osvetljenje = 0.04,
		iglice = 0, kristali = 0, pepeo = 0, dim = 0, sneg = 2.2,
	},
	Cistina = {
		gustina = 0.3, pomak = 0.05, boja = rgb(190, 200, 220), opadanje = rgb(120, 135, 160), izmaglica = 1.0,
		ambijent = rgb(90, 96, 110), spoljniAmbijent = rgb(145, 152, 168), nijansaGore = rgb(220, 228, 245),
		ton = rgb(250, 252, 255), zasicenost = -0.05, kontrast = 0.03, osvetljenje = 0.02,
		iglice = 0.15, kristali = 0, pepeo = 0, dim = 0, sneg = 1.3,
	},
} :: { [string]: Profil }

-- Geometrija (studovi). Koordinate: sever = -Z, istok = +X, ugao θ od severa u smeru kazaljke.
M.R_BAZA_KRAJ = 360 -- do ovde čista baza
M.R_BAZA_PRELAZ = 470 -- od ovde čist biom (prelaz baza -> biom 110 studova)
M.SIRINA_PRELAZA = 70 -- pola širine pojasa mešanja na granici dva bioma (ukupno ~140, magla mekša od tla)
M.CISTINA = Vector3.new(0, 0, -1306) -- isto kao Biomi (CIST_X, CIST_Z)
M.CISTINA_R = { 60, 150 } -- pun efekat do 60, nestaje do 150 studova (čistina r≈87)

local SEKTORI = { "S", "I", "J", "Z" } -- θ 0, 90, 180, 270

local function clamp(v: number, a: number, b: number): number
	return if v < a then a elseif v > b then b else v
end
local function sstep(a: number, b: number, v: number): number
	local t = clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
M.sstep = sstep

-- Privremeno po uglu (dok nit B ne završi modul Biomi). Šum isti kao PrirodaPolja.biomZa.
function M.tezinePoUglu(x: number, z: number): Tezine
	local r = math.sqrt(x * x + z * z)
	local ugao = math.deg(math.atan2(x, -z)) % 360
	ugao = (ugao + 14 * math.noise(x / 240, z / 240, 5.5) * 1.6) % 360
	local idx = math.floor(((ugao + 45) % 360) / 90) + 1
	local uSektoru = ((ugao + 45) % 90) - 45 -- -45..45 od sredine sektora
	local rr = math.max(r, 1)
	local doDesne = rr * math.rad(45 - uSektoru) -- studovi do granice ka sledećem sektoru
	local doLeve = rr * math.rad(45 + uSektoru)
	local W = M.SIRINA_PRELAZA
	local wD = 0.5 * (1 - sstep(0, W, doDesne))
	local wL = 0.5 * (1 - sstep(0, W, doLeve))
	local t: Tezine = { Baza = 0, S = 0, I = 0, J = 0, Z = 0, Cistina = 0 }
	t[SEKTORI[idx]] = 1 - wD - wL
	t[SEKTORI[idx % 4 + 1]] += wD
	t[SEKTORI[(idx + 2) % 4 + 1]] += wL
	return t
end

-- Prevod ključeva iz modula Biomi (nit B) u naše.
local ALIAS: { [string]: string } = {
	S = "S", Sever = "S", sever = "S", Blackwood = "S",
	I = "I", Istok = "I", istok = "I", OldMine = "I",
	J = "J", Jug = "J", jug = "J", LoggingCamp = "J",
	Z = "Z", Zapad = "Z", zapad = "Z", DeadBirch = "Z",
	B = "Baza", Baza = "Baza", baza = "Baza", Staza = "", staza = "",
	Cistina = "Cistina", cistina = "Cistina",
}

local biomiModul: any = nil
local biomiProvereno = false
local pocetak = os.clock()
local function modulBiomi(): any
	if not biomiProvereno then
		local RS = game:GetService("ReplicatedStorage")
		local m = RS:FindFirstChild("Biomi")
		if m and m:IsA("ModuleScript") then
			local ok, rez = pcall(require, m)
			if ok and type(rez) == "table" and (type(rez.tezine) == "function" or type(rez.uTacki) == "function") then
				biomiModul = rez
			end
			biomiProvereno = true
		elseif os.clock() - pocetak > 20 then
			biomiProvereno = true -- nema ga ni posle 20 s: ostaje po uglu
		end
	end
	return biomiModul
end

local function izModula(x: number, z: number): Tezine?
	local mod = modulBiomi()
	if not mod then
		return nil
	end
	-- Biomi.tezine(x, z) -> wBaza, wSever, wIstok, wJug, wZapad (zbir 1, prelaz ka bazi već uračunat)
	if type(mod.tezine) == "function" then
		local ok, b, s, i, j, zz = pcall(mod.tezine, x, z)
		if ok and type(b) == "number" and type(s) == "number" and type(i) == "number"
			and type(j) == "number" and type(zz) == "number" then
			local zbir = b + s + i + j + zz
			if zbir > 0 then
				return { Baza = b / zbir, S = s / zbir, I = i / zbir, J = j / zbir, Z = zz / zbir, Cistina = 0 }
			end
		end
	end
	-- rezerva: uTacki(x, z) -> { biom, tezine = { Baza, Sever, Istok, Jug, Zapad }, ... }
	if type(mod.uTacki) ~= "function" then
		return nil
	end
	local ok, rez = pcall(mod.uTacki, x, z)
	if not ok or type(rez) ~= "table" then
		return nil
	end
	local t: Tezine = { Baza = 0, S = 0, I = 0, J = 0, Z = 0, Cistina = 0 }
	local zbir = 0
	if type(rez.tezine) == "table" then
		for k, v in pairs(rez.tezine) do
			local kljuc = ALIAS[tostring(k)]
			if kljuc and kljuc ~= "" and type(v) == "number" and v > 0 then
				t[kljuc] += v
				zbir += v
			end
		end
	end
	if zbir <= 0 then
		local kljuc = ALIAS[tostring(rez.biom)]
		if not kljuc or kljuc == "" then
			return nil
		end
		t[kljuc] = 1
		zbir = 1
	end
	for k, v in pairs(t) do
		t[k] = v / zbir
	end
	return t
end

-- Težine u tački (zbir 1): biom (modul ili ugao) + prelaz ka bazi + Zvezdana čistina.
function M.tezine(x: number, z: number): Tezine
	local t = izModula(x, z)
	if not t then
		t = M.tezinePoUglu(x, z)
		local r = math.sqrt(x * x + z * z)
		local baza = 1 - sstep(M.R_BAZA_KRAJ, M.R_BAZA_PRELAZ, r)
		for k, v in pairs(t) do
			t[k] = v * (1 - baza)
		end
		t.Baza += baza
	end
	local c = 1 - sstep(M.CISTINA_R[1], M.CISTINA_R[2], math.sqrt((x - M.CISTINA.X) ^ 2 + (z - M.CISTINA.Z) ^ 2))
	c *= t.S -- čistina je samo u severu
	if c > 0 then
		for k, v in pairs(t) do
			t[k] = v * (1 - c)
		end
		t.Cistina += c
	end
	return t
end

-- 0 = dan, 1 = noć, mekano oko svitanja (5–7 h) i sumraka (17–19 h).
function M.nocnost(sat: number): number
	local dan = sstep(5, 7, sat) * (1 - sstep(17, 19, sat))
	return 1 - dan
end

return M
