--!strict
--[[
	SLIKE JELA  (ModuleScript "SlikeJela" u ReplicatedStorage.TillDawn.Ranac) — klijent

	Slike za polje jele u rancu i za karticu izabrane jele (stil "Mesta", izbor 23.12.).
	Redosled slojeva, svi preko celog polja: pozadina, sjaj nivoa, jela, natpis.

	  SlikeJela.pozadina(biom) -> string     biom kao u profilu ("Sever")
	  SlikeJela.jela(biom)     -> string
	  SlikeJela.sjaj(nivo)     -> string     "" za nivo 1
	  SlikeJela.pripremi()                   učitaj sve unapred, da se ranac otvori ceo

	Vraća "" dok slika nije uvezena (id = 0). Izvor slika: izvoz/pozadine_jela.
]]

local ContentProvider = game:GetService("ContentProvider")

local ID: { [string]: number } = {
	Poz_Sever = 134324105638219,
	Poz_Istok = 119281866147178,
	Poz_Jug = 91604341619233,
	Poz_Zapad = 121354505266130,
	Jela_Sever = 99301837940077,
	Jela_Istok = 112150669619052,
	Jela_Jug = 121056906846702,
	Jela_Zapad = 125002965069787,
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

function S.pozadina(biom: string): string
	return slika("Poz_" .. biom)
end

function S.jela(biom: string): string
	return slika("Jela_" .. biom)
end

function S.sjaj(nivo: number): string
	return slika("Nivo_" .. nivo - 1)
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
