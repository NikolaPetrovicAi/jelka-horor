--!strict
--[[
	SLIKE JELA  (ModuleScript "SlikeJela" u ReplicatedStorage.TillDawn.Ranac) — klijent

	Slike za polje jele u rancu i za karticu izabrane jele (stil "Mesta", izbor 23.12.).
	Redosled slojeva, svi preko celog polja: pozadina, sjaj nivoa, jela, natpis.

	  SlikeJela.pozadina(biom, vrsta) -> string     biom i vrsta kao u profilu ("Sever", "Tragac")
	  SlikeJela.jela(biom, vrsta)     -> string
	  SlikeJela.sjaj(nivo)            -> string     "" ispod nivoa 3
	  SlikeJela.pripremi()                          učitaj sve unapred, da se ranac otvori ceo

	Vraća "" dok slika nije uvezena (id = 0). Izvor slika: izvoz/pozadine_jela.
]]

local ContentProvider = game:GetService("ContentProvider")

local VRH: { [string]: string } = { Tragac = "Seeker", Cuvar = "Listener", Skin = "Wardrobe" }

local ID: { [string]: number } = {
	Poz_SeverSeeker = 134324105638219,
	Poz_SeverListener = 93907711647613,
	Poz_SeverWardrobe = 140185339296353,
	Poz_IstokSeeker = 119281866147178,
	Poz_IstokListener = 113054730939586,
	Poz_IstokWardrobe = 131218233701219,
	Poz_JugSeeker = 119934408642506,
	Poz_JugListener = 91604341619233,
	Poz_JugWardrobe = 128726869151579,
	Poz_ZapadSeeker = 102861096620151,
	Poz_ZapadListener = 77136819500311,
	Poz_ZapadWardrobe = 121354505266130,
	Jela_SeverSeeker = 97173003428192,
	Jela_SeverListener = 103072335701737,
	Jela_SeverWardrobe = 99301837940077,
	Jela_IstokSeeker = 112150669619052,
	Jela_IstokListener = 83624857844835,
	Jela_IstokWardrobe = 103163177378780,
	Jela_JugSeeker = 121056906846702,
	Jela_JugListener = 82880466716605,
	Jela_JugWardrobe = 115618794560312,
	Jela_ZapadSeeker = 129763069518193,
	Jela_ZapadListener = 125002965069787,
	Jela_ZapadWardrobe = 95020493926698,
	Nivo_1 = 126700781966022,
	Nivo_2 = 79559469206944,
	Nivo_3 = 101778383264210,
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

function S.pripremi()
	local slike: { string } = {}
	for ime in ID do
		table.insert(slike, slika(ime))
	end
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, slike :: any)
	end)
end

return table.freeze(S)
