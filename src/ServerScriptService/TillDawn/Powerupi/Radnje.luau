--!strict
--[[
	RADNJE  (ModuleScript "Radnje" u ServerScriptService.TillDawn.Powerupi) — zajednički deo efekata, samo server

	Radnja = efekat koji traje. Sve radnje se gase na kraju runde, pa ništa ne ostaje za sledeću.
	  Radnje.pokreni({ vlasnik?, traje, svakih?, korak?(t), kraj?() }) -> Radnja    korak se zove odmah pa svakih `svakih` s
	  Radnje.prekini(radnja)                     zove kraj()
	  Radnje.prekiniVlasnika(igrac)              kad padne, ispadne ili izađe
	  Radnje.prekiniSve()
	  Radnje.otkucaj()                           zove Powerupi ~10x u sekundi

	  Radnje.brzina(igrac, kljuc, mnozilac?, bezTrka?)   množi se sa drugim efektima; nil, nil = skini
	  Radnje.koren(igrac), Radnje.aktivan(igrac), Radnje.tragaci(osim?), Radnje.podNogama(igrac) -> Vector3?, Radnje.naTlu(x, z, y)
	  Radnje.znak(vrsta, poz) -> Part            nevidljiv znak u workspace.TillDawn_Powerupi (klijent crta zamku/vranu)
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local M = {}

export type Opis = { vlasnik: Player?, traje: number, svakih: number?, korak: ((number) -> ())?, kraj: (() -> ())? }
export type Radnja = { opis: Opis, do_: number, sledeci: number, gotova: boolean }

local radnje: { Radnja } = {}

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function zovi(fn: any, ...: any)
	local ok, greska = pcall(fn, ...)
	if not ok then
		warn("[TillDawn Powerupi] efekat: " .. tostring(greska))
	end
end

function M.prekini(r: Radnja)
	if r.gotova then
		return
	end
	r.gotova = true
	local i = table.find(radnje, r)
	if i then
		table.remove(radnje, i)
	end
	if r.opis.kraj then
		zovi(r.opis.kraj)
	end
end

function M.pokreni(opis: Opis): Radnja
	local t = sada()
	local r: Radnja = { opis = opis, do_ = t + opis.traje, sledeci = t + (opis.svakih or 0), gotova = false }
	table.insert(radnje, r)
	if opis.korak then
		zovi(opis.korak, t)
	end
	return r
end

function M.prekiniVlasnika(igrac: Player)
	for _, r in table.clone(radnje) do
		if r.opis.vlasnik == igrac then
			M.prekini(r)
		end
	end
end

function M.otkucaj()
	local t = sada()
	for _, r in table.clone(radnje) do
		if r.gotova then
			continue
		end
		if t >= r.do_ then
			M.prekini(r)
		elseif r.opis.korak and t >= r.sledeci then
			r.sledeci = math.max(r.sledeci + (r.opis.svakih or 0), t)
			zovi(r.opis.korak, t)
		end
	end
end

------------------------------------------------------------------ brzina
type Uticaj = { mn: number, bezTrka: boolean }
local uticaji: { [Player]: { [string]: Uticaj } } = {}

function M.brzina(igrac: Player, kljuc: string, mnozilac: number?, bezTrka: boolean?)
	local u = uticaji[igrac] or {}
	uticaji[igrac] = u
	u[kljuc] = if mnozilac or bezTrka then { mn = mnozilac or 1, bezTrka = bezTrka == true } else nil :: any
	local mn, bez = 1, false
	for _, x in u do
		mn *= x.mn
		bez = bez or x.bezTrka
	end
	if next(u) == nil then
		uticaji[igrac] = nil
	end
	local lik = igrac.Character
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetAttribute("PowerupBrzina", if mn ~= 1 then mn else nil)
		hum:SetAttribute("PowerupBezTrka", if bez then true else nil)
	end
end

function M.prekiniSve()
	for _ = 1, 5 do -- kraj jedne radnje ume da pokrene drugu
		for _, r in table.clone(radnje) do
			M.prekini(r)
		end
	end
	for igrac, u in table.clone(uticaji) do
		for kljuc in table.clone(u) do
			M.brzina(igrac, kljuc, nil, nil)
		end
	end
	table.clear(uticaji)
	local f = workspace:FindFirstChild("TillDawn_Powerupi")
	if f then
		f:ClearAllChildren()
	end
end

------------------------------------------------------------------ igrači i mesto
function M.koren(igrac: Player): BasePart?
	local lik = igrac.Character
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function M.aktivan(igrac: Player): boolean
	return igrac:GetAttribute("TD_Uloga") == "Tragac" and igrac:GetAttribute("TD_Stanje") == "Aktivan" and M.koren(igrac) ~= nil
end

function M.tragaci(osim: Player?): { Player }
	local t = {}
	for _, p in Ucesnici.svi() do
		if p ~= osim and M.aktivan(p) then
			table.insert(t, p)
		end
	end
	return t
end

local function bezLikova(): RaycastParams
	local iskljuci: { Instance } = {}
	for _, p in Ucesnici.svi() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = iskljuci
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

-- Tlo (i pod kuće) ispod tačke koja je u visini lika.
function M.naTlu(x: number, z: number, y: number): Vector3?
	local r = workspace:Raycast(Vector3.new(x, y + 6, z), Vector3.new(0, -40, 0), bezLikova())
	return if r then r.Position else nil
end

function M.podNogama(igrac: Player): Vector3?
	local k = M.koren(igrac)
	if not k then
		return nil
	end
	local r = workspace:Raycast(k.Position, Vector3.new(0, -30, 0), bezLikova())
	return if r then r.Position else nil
end

function M.znak(vrsta: string, poz: Vector3): Part
	local f = workspace:FindFirstChild("TillDawn_Powerupi")
	if not f then
		local novi = Instance.new("Folder")
		novi.Name = "TillDawn_Powerupi"
		novi.Parent = workspace
		f = novi
	end
	local p = Instance.new("Part")
	p.Name = vrsta
	p.Size = Vector3.one
	p.CFrame = CFrame.new(poz) * CFrame.Angles(0, math.random() * 2 * math.pi, 0)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = f
	return p
end

return M
