--!strict
--[[
	UI FORMAT  (ModuleScript "UIFormat" u ReplicatedStorage.TillDawn.UI) — čiste funkcije za tekst, T8

	Sav tekst ovde je za igrača, zato je na engleskom. Bez `game` (testovi/ui.spec.luau).

	  UIFormat.vreme(sekundi) -> "1:05"
	  UIFormat.faza(faza, preostalo, sumrakSekundi, zoraSekundi) -> (tekst, stanje)
	      stanje: "Dan" | "Sumrak" | "Noc" | "PredZoru"
	  UIFormat.novcici(1250) -> "1,250"
	  UIFormat.zvezdice(3) -> "★★★"                         nivo jele
	  UIFormat.poSekundi(iznos) -> "+$12/s"
]]

local F = {}

function F.zvezdice(nivo: number): string
	return string.rep("★", nivo)
end

function F.vreme(sekundi: number): string
	if sekundi ~= sekundi or sekundi < 0 then
		sekundi = 0
	end
	local s = math.ceil(sekundi)
	return string.format("%d:%02d", s // 60, s % 60)
end

export type StanjeFaze = "Dan" | "Sumrak" | "Noc" | "PredZoru"

function F.faza(faza: string, preostalo: number, sumrakSekundi: number, zoraSekundi: number): (string, StanjeFaze)
	if faza == "Noc" then
		if preostalo <= zoraSekundi then
			return "Dawn in " .. F.vreme(preostalo), "PredZoru"
		end
		return "Dawn in " .. F.vreme(preostalo), "Noc"
	end
	if preostalo <= sumrakSekundi then
		return "Night falls in " .. F.vreme(preostalo), "Sumrak"
	end
	return "Night falls in " .. F.vreme(preostalo), "Dan"
end

-- formatPara dolazi iz Osnova.Ekonomija (da format para bude isti svuda).
function F.poSekundi(iznos: number, formatPara: (number) -> string): string
	return "+" .. formatPara(iznos) .. "/s"
end

function F.novcici(n: number): string
	local t = string.format("%d", math.max(0, math.floor(n)))
	local s = string.gsub(string.reverse(t), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(s), "^,", ""))
end

return table.freeze(F)
