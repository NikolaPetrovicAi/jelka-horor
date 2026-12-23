--!strict
--[[
	SLIKE JELA  (ModuleScript "SlikeJela" u ReplicatedStorage.TillDawn.Ranac) — klijent

	Slike za polje jele u rancu i za karticu izabrane jele (stil "Mesta", izbor 23.12.).
	Redosled slojeva, svi preko celog polja: pozadina, sjaj nivoa, jela, natpis.

	  SlikeJela.pozadina(biom, vrsta) -> string     biom i vrsta kao u profilu ("Sever", "Tragac")
	  SlikeJela.jela(biom, vrsta)     -> string
	  SlikeJela.sjaj(nivo)            -> string     "" ispod nivoa 3

	Vraća "" dok slika nije uvezena (id = 0). Izvor slika: izvoz/pozadine_jela.
]]

local VRH: { [string]: string } = { Tragac = "Seeker", Cuvar = "Listener", Skin = "Wardrobe" }

local ID: { [string]: number } = {
	Poz_SeverSeeker = 0,
	Poz_SeverListener = 0,
	Poz_SeverWardrobe = 0,
	Poz_IstokSeeker = 0,
	Poz_IstokListener = 0,
	Poz_IstokWardrobe = 0,
	Poz_JugSeeker = 0,
	Poz_JugListener = 0,
	Poz_JugWardrobe = 0,
	Poz_ZapadSeeker = 0,
	Poz_ZapadListener = 0,
	Poz_ZapadWardrobe = 0,
	Jela_SeverSeeker = 0,
	Jela_SeverListener = 0,
	Jela_SeverWardrobe = 0,
	Jela_IstokSeeker = 0,
	Jela_IstokListener = 0,
	Jela_IstokWardrobe = 0,
	Jela_JugSeeker = 0,
	Jela_JugListener = 0,
	Jela_JugWardrobe = 0,
	Jela_ZapadSeeker = 0,
	Jela_ZapadListener = 0,
	Jela_ZapadWardrobe = 0,
	Nivo_1 = 0,
	Nivo_2 = 0,
	Nivo_3 = 0,
}

local function slika(ime: string): string
	local id = ID[ime]
	if id == nil or id == 0 then
		return ""
	end
	return "rbxassetid://" .. string.format("%d", id)
end

local S = {}

function S.pozadina(biom: string, vrsta: string): string
	return slika("Poz_" .. biom .. (VRH[vrsta] or ""))
end

function S.jela(biom: string, vrsta: string): string
	return slika("Jela_" .. biom .. (VRH[vrsta] or ""))
end

function S.sjaj(nivo: number): string
	if nivo >= 10 then
		return slika("Nivo_3")
	elseif nivo >= 5 then
		return slika("Nivo_2")
	elseif nivo >= 3 then
		return slika("Nivo_1")
	end
	return ""
end

return table.freeze(S)
