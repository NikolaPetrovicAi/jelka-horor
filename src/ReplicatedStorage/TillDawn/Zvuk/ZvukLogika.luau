--!strict
--[[
	ZVUK LOGIKA  (ModuleScript "ZvukLogika" u ReplicatedStorage.TillDawn.Zvuk) – čiste funkcije

	  L.strah(daljina?, K) -> (srce 0..1, zice 0..1)      nil = Listener je daleko (nije ni učitan)
	  L.ciljevi(ulaz, K) -> { [ime] = glasnoća }           šta treba da svira sada; čega nema u tabeli, to je 0
	  L.korak(sada, cilj, dt, K) -> number                 glatko ka cilju
	  L.brojJela(tekst) -> number                          "Tragac,Skin" -> 2
]]

local L = {}

export type Ulaz = {
	faza: string, -- TD_Runda_Faza
	uloga: string, -- "Plac" | "Tragac" | "Cuvar"
	pobednik: string?, -- "Tragaci" | "Cuvar" (faza Kraj)
	pao: boolean,
	biom: string,
	daljina: number?, -- do Listenera; nil = nema ga blizu
	odCentra: number, -- vodoravno od centra mape
	otvaranje: boolean, -- predstava otvaranja jele traje
}

local function meko(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

function L.strah(daljina: number?, K: any): (number, number)
	if not daljina then
		return 0, 0
	end
	return math.clamp((K.SRCE_OD - daljina) / (K.SRCE_OD - K.SRCE_DO), 0, 1),
		math.clamp((K.ZICE_OD - daljina) / (K.ZICE_OD - K.ZICE_DO), 0, 1)
end

function L.ciljevi(u: Ulaz, K: any): { [string]: number }
	local G = K.GLASNOCA
	local c: { [string]: number } = {}
	if u.uloga == "Tragac" or u.uloga == "Cuvar" then
		local suma = "Suma_" .. u.biom
		local cuvar = u.uloga == "Cuvar"
		local srce, zice = 0, 0
		if not cuvar then
			srce, zice = L.strah(u.daljina, K)
		end
		if G[suma] then
			c[suma] = G[suma] * (if cuvar then K.CUVAR_SUMA else 1 - K.SUMA_UTIHNE * zice)
		end
		-- treće zvono udari baš kad počne Kraj, pa se pusti da odzvoni (osim ako je Listener sve uhvatio)
		if u.faza == "Svitanje" or (u.faza == "Kraj" and u.pobednik == "Tragaci") then
			c.Svitanje = G.Svitanje * (if cuvar then K.CUVAR_SVITANJE else 1)
		end
		if not cuvar and (u.faza == "Noc" or u.faza == "Svitanje") then
			local s = if u.pao then K.PAO_STRAH else 1
			if u.faza == "Noc" then
				c.Runda1 = G.Runda1 * (1 - 0.35 * zice)
			end
			c.Runda2 = G.Runda2 * srce * s
			c.Runda3 = G.Runda3 * zice * s
		end
		return c
	end
	local plac = meko((u.odCentra - K.TRG_R) / (K.PLAC_R - K.TRG_R))
	local tise = if u.otvaranje then K.OTVARANJE_STISAJ else 1
	c.Plac = G.Plac * plac * tise
	c.Trg = G.Trg * (1 - plac) * tise
	return c
end

function L.korak(sada: number, cilj: number, dt: number, K: any): number
	local v = sada + (cilj - sada) * (1 - math.exp(-dt / (if cilj > sada then K.PRELAZ_GORE else K.PRELAZ_DOLE)))
	return if math.abs(cilj - v) < 0.002 then cilj else v
end

function L.brojJela(tekst: any): number
	if type(tekst) ~= "string" or tekst == "" then
		return 0
	end
	local n = 0
	for _ in string.gmatch(tekst, "[^,]+") do
		n += 1
	end
	return n
end

return table.freeze(L)
