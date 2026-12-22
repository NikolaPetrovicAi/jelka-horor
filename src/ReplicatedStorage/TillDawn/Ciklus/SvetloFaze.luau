--!strict
--[[
	SVETLO FAZE  (ModuleScript "SvetloFaze" u ReplicatedStorage.TillDawn.Ciklus)

	Čisti podaci i računica za svetlo i maglu kroz dan i noć (bez `game`, testira se van Roblox-a).
	Primenjuje ih klijent: StarterPlayerScripts.TillDawn.Ciklus.Svetlo.
	Boje su {r, g, b} 0..255. Brojke za doterivanje menjaj samo ovde.

	Noc = odobreno svetlo i magla iz Faze 2 (varijanta A, magla Density 0.70, Nikola 2.12.).
	Magla je ista u svim biomima (odluka 8.12.), menja se samo sa dobom dana.
]]

export type Boja = { number }
export type Preset = {
	Brightness: number,
	Ambient: Boja,
	OutdoorAmbient: Boja,
	ColorShift_Top: Boja,
	ColorShift_Bottom: Boja,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	ExposureCompensation: number,
	MaglaGustina: number, -- Atmosphere.Density
	MaglaOffset: number,
	MaglaBoja: Boja,
	MaglaDecay: Boja,
	MaglaHaze: number,
	MaglaGlare: number,
	Mrak: number, -- 0 = dan, 1 = noć (za dodatnu ekspoziciju na telefonu)
}

export type Konfig = {
	DAN_SEKUNDI: number,
	NOC_SEKUNDI: number,
	SUMRAK_SEKUNDI: number,
	ZORA_SEKUNDI: number,
}

local S = {}

S.PRESETI = {
	-- Oblačan zimski dan: čitljivo, hladno, lagana magla.
	Dan = {
		Brightness = 2.2,
		Ambient = { 92, 96, 108 },
		OutdoorAmbient = { 140, 146, 160 },
		ColorShift_Top = { 205, 212, 225 },
		ColorShift_Bottom = { 0, 0, 0 },
		EnvironmentDiffuseScale = 1,
		EnvironmentSpecularScale = 0.8,
		ExposureCompensation = 0,
		MaglaGustina = 0.36,
		MaglaOffset = 0.2,
		MaglaBoja = { 199, 205, 215 },
		MaglaDecay = { 150, 158, 175 },
		MaglaHaze = 1.6,
		MaglaGlare = 0,
		Mrak = 0,
	} :: Preset,
	-- Sumrak: poslednjih 15 s dana, toplo-crveno nebo, magla se zgušnjava.
	Sumrak = {
		Brightness = 1.6,
		Ambient = { 52, 46, 56 },
		OutdoorAmbient = { 110, 88, 92 },
		ColorShift_Top = { 220, 140, 100 },
		ColorShift_Bottom = { 0, 0, 0 },
		EnvironmentDiffuseScale = 0.6,
		EnvironmentSpecularScale = 0.5,
		ExposureCompensation = -0.1,
		MaglaGustina = 0.52,
		MaglaOffset = 0.25,
		MaglaBoja = { 120, 94, 100 },
		MaglaDecay = { 60, 44, 54 },
		MaglaHaze = 2,
		MaglaGlare = 0.3,
		Mrak = 0.5,
	} :: Preset,
	-- Noć: Faza 2 varijanta A (Faza2_SvetloPodesavanja.Noc + Magla).
	Noc = {
		Brightness = 2,
		Ambient = { 18, 20, 30 },
		OutdoorAmbient = { 55, 65, 95 },
		ColorShift_Top = { 90, 110, 160 },
		ColorShift_Bottom = { 0, 0, 0 },
		EnvironmentDiffuseScale = 0.3,
		EnvironmentSpecularScale = 0.2,
		ExposureCompensation = 0,
		MaglaGustina = 0.7,
		MaglaOffset = 0.25,
		MaglaBoja = { 38, 46, 68 },
		MaglaDecay = { 14, 17, 28 },
		MaglaHaze = 2.2,
		MaglaGlare = 0,
		Mrak = 1,
	} :: Preset,
	-- Zora: poslednjih 10 s noći, ružičasto-zlatno svetlo (trenutak kad jela postaje Bound).
	Zora = {
		Brightness = 1.8,
		Ambient = { 62, 58, 72 },
		OutdoorAmbient = { 122, 110, 130 },
		ColorShift_Top = { 235, 170, 130 },
		ColorShift_Bottom = { 0, 0, 0 },
		EnvironmentDiffuseScale = 0.6,
		EnvironmentSpecularScale = 0.5,
		ExposureCompensation = 0,
		MaglaGustina = 0.5,
		MaglaOffset = 0.25,
		MaglaBoja = { 172, 150, 160 },
		MaglaDecay = { 110, 90, 100 },
		MaglaHaze = 1.8,
		MaglaGlare = 0.4,
		Mrak = 0.5,
	} :: Preset,
}

-- Prelazi (sekunde od početka faze)
S.PRELAZ_U_DAN = 8 -- Zora -> Dan na početku dana
S.PRELAZ_U_NOC = 20 -- Sumrak -> Noc na početku noći

-- Doba dana (Lighting.ClockTime). Noću sat ide sporo oko ponoći, da mesec stoji visoko.
S.SAT = {
	DAN_POCETAK = 6.6,
	SUMRAK_POCETAK = 16.8,
	NOC_POCETAK = 18.4,
	NOC_SREDINA_OD = 20.5,
	NOC_SREDINA_DO = 27.5, -- 3:30 ujutru
	ZORA_KRAJ = 30.6, -- 6:36 ujutru
}

-- Telefon: tamna noć se lako pretvori u crn ekran (razrada, tačka 10). Dodaj ekspoziciju * Mrak.
S.MOBILNI_EKSPOZICIJA = 0.35

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function clamp01(t: number): number
	return math.clamp(t, 0, 1)
end

local function lerpBoja(a: Boja, b: Boja, t: number): Boja
	return { lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t) }
end

function S.mesaj(a: Preset, b: Preset, t: number): Preset
	t = clamp01(t)
	local izlaz: { [string]: any } = {}
	for kljuc, va in a :: any do
		local vb = (b :: any)[kljuc]
		if type(va) == "number" then
			izlaz[kljuc] = lerp(va, vb, t)
		else
			izlaz[kljuc] = lerpBoja(va, vb, t)
		end
	end
	return (izlaz :: any) :: Preset
end

-- Glatko (ease in-out), da prelazi ne deluju mehanički.
local function glatko(t: number): number
	t = clamp01(t)
	return t * t * (3 - 2 * t)
end

-- Vraća (od, do, t) preseta za fazu i vreme. `preostalo` = sekundi do kraja faze.
function S.uzorak(faza: string, preostalo: number, k: Konfig): (string, string, number)
	if faza == "Dan" then
		local proteklo = k.DAN_SEKUNDI - preostalo
		if proteklo < S.PRELAZ_U_DAN then
			return "Zora", "Dan", glatko(proteklo / S.PRELAZ_U_DAN)
		elseif preostalo > k.SUMRAK_SEKUNDI then
			return "Dan", "Dan", 0
		end
		return "Dan", "Sumrak", glatko(1 - preostalo / k.SUMRAK_SEKUNDI)
	end
	local proteklo = k.NOC_SEKUNDI - preostalo
	if proteklo < S.PRELAZ_U_NOC then
		return "Sumrak", "Noc", glatko(proteklo / S.PRELAZ_U_NOC)
	elseif preostalo > k.ZORA_SEKUNDI then
		return "Noc", "Noc", 0
	end
	return "Noc", "Zora", glatko(1 - preostalo / k.ZORA_SEKUNDI)
end

function S.preset(faza: string, preostalo: number, k: Konfig): Preset
	local od, do_, t = S.uzorak(faza, preostalo, k)
	return S.mesaj(S.PRESETI[od], S.PRESETI[do_], t)
end

-- Lighting.ClockTime (0..24) za fazu i vreme.
function S.sat(faza: string, preostalo: number, k: Konfig): number
	local sat = S.SAT
	local vreme: number
	if faza == "Dan" then
		local proteklo = k.DAN_SEKUNDI - preostalo
		local danBez = k.DAN_SEKUNDI - k.SUMRAK_SEKUNDI
		if proteklo < danBez then
			vreme = lerp(sat.DAN_POCETAK, sat.SUMRAK_POCETAK, clamp01(proteklo / danBez))
		else
			vreme = lerp(sat.SUMRAK_POCETAK, sat.NOC_POCETAK, clamp01((proteklo - danBez) / k.SUMRAK_SEKUNDI))
		end
	else
		local proteklo = k.NOC_SEKUNDI - preostalo
		local sredina = k.NOC_SEKUNDI - S.PRELAZ_U_NOC - k.ZORA_SEKUNDI
		if proteklo < S.PRELAZ_U_NOC then
			vreme = lerp(sat.NOC_POCETAK, sat.NOC_SREDINA_OD, proteklo / S.PRELAZ_U_NOC)
		elseif preostalo > k.ZORA_SEKUNDI then
			vreme = lerp(sat.NOC_SREDINA_OD, sat.NOC_SREDINA_DO, clamp01((proteklo - S.PRELAZ_U_NOC) / sredina))
		else
			vreme = lerp(sat.NOC_SREDINA_DO, sat.ZORA_KRAJ, clamp01(1 - preostalo / k.ZORA_SEKUNDI))
		end
	end
	return vreme % 24
end

------------------------------------------------------------------ runda skrivalice (nit R, 21.12.)
-- Nema više ciklusa dan/noć: runda počne odjednom noću, zadnjih SVITANJE s sviće, na placu je uvek dan.
-- Svetlo je lično (klijent): igrač koji nije u rundi (na placu) ima dan i dok drugi igraju noć.
S.RUNDA_SAT = {
	PLAC = 13, -- podne na placu
	NOC_OD = 0, -- ponoć na početku runde
	NOC_DO = 3.8, -- pred svitanje
	ZORA_KRAJ = 7.4,
}
S.RUNDA_ZORA_UDEO = 0.55 -- prvi deo svitanja Noc -> Zora, ostatak Zora -> Dan

-- t = GetServerTimeNow(), kraj = kad sviće potpuno (TD_Runda_Kraj). Vraća (preset, Lighting.ClockTime).
function S.runda(
	faza: string,
	uRundi: boolean,
	t: number,
	kraj: number,
	svitanjeSekundi: number,
	nocSekundi: number,
	pobednik: string?
): (Preset, number)
	local sat = S.RUNDA_SAT
	if not uRundi or faza == "Plac" or faza == "Glasanje" or kraj <= 0 then
		return S.PRESETI.Dan, sat.PLAC
	end
	local svitanjeOd = kraj - svitanjeSekundi
	local pocetak = kraj - nocSekundi
	if t < svitanjeOd and not (faza == "Kraj" and pobednik == "Tragaci") then
		local p = clamp01((t - pocetak) / math.max(1, svitanjeOd - pocetak))
		return S.PRESETI.Noc, lerp(sat.NOC_OD, sat.NOC_DO, p)
	end
	local p = clamp01((t - svitanjeOd) / math.max(1, svitanjeSekundi))
	if faza == "Kraj" and pobednik == "Tragaci" then
		p = 1
	end
	local vreme = lerp(sat.NOC_DO, sat.ZORA_KRAJ, p)
	local u = S.RUNDA_ZORA_UDEO
	if p < u then
		return S.mesaj(S.PRESETI.Noc, S.PRESETI.Zora, glatko(p / u)), vreme
	end
	return S.mesaj(S.PRESETI.Zora, S.PRESETI.Dan, glatko((p - u) / (1 - u))), vreme
end

return S
