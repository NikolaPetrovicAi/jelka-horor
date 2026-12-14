--!strict
--[[
	PROVERA  (ModuleScript "Provera" u ReplicatedStorage.TillDawn.Osnova)

	Provere argumenata koji stižu SA KLIJENTA. Server nikad ne veruje klijentu:
	svaki RemoteEvent handler prvo proveri svaki argument ovde, pa tek onda radi.
	Sve funkcije vraćaju vrednost ako je ispravna, inače nil.

	  Provera.string(v, maxDuzina?)             -- string do maxDuzina (podrazumevano 64), bez kontrolnih znakova
	  Provera.broj(v, min?, max?)               -- konačan broj u opsegu (bez NaN/inf)
	  Provera.ceoBroj(v, min?, max?)
	  Provera.bool(v)
	  Provera.izbor(v, { "Keep", "Sell" })      -- jedan od ponuđenih stringova
	  Provera.instanca(v, "Model")              -- Instance te klase (IsA), koja je još u igri
	  Provera.blizu(igrac, pozicija, maxStudova) -- da li je igračev lik dovoljno blizu (protiv teleport trikova)
]]

local P = {}

function P.string(v: any, maxDuzina: number?): string?
	if type(v) ~= "string" then
		return nil
	end
	if #v > (maxDuzina or 64) or string.find(v, "%c") then
		return nil
	end
	return v
end

function P.broj(v: any, min: number?, max: number?): number?
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return nil
	end
	if (min and v < min) or (max and v > max) then
		return nil
	end
	return v
end

function P.ceoBroj(v: any, min: number?, max: number?): number?
	local n = P.broj(v, min, max)
	if n and n == math.floor(n) then
		return n
	end
	return nil
end

function P.bool(v: any): boolean?
	if type(v) == "boolean" then
		return v
	end
	return nil
end

function P.izbor(v: any, ponudjeno: { string }): string?
	if type(v) == "string" and table.find(ponudjeno, v) then
		return v
	end
	return nil
end

function P.instanca(v: any, klasa: string): Instance?
	if typeof(v) ~= "Instance" then
		return nil
	end
	local i = v :: Instance
	if not i:IsA(klasa) or not i:IsDescendantOf(game) then
		return nil
	end
	return i
end

function P.blizu(igrac: Player, pozicija: Vector3, maxStudova: number): boolean
	local lik = igrac.Character
	local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not koren then
		return false
	end
	return (koren.Position - pozicija).Magnitude <= maxStudova
end

return table.freeze(P)
