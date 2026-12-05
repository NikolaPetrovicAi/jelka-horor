-- TeloServer (Script) -> ServerScriptService
-- Prima pravac pogleda od klijenta i upisuje ga kao atribut "Pogled" na lik (vide ga svi).
-- Provera: samo Vector3, konačan, dužine ~1, najviše 20 puta u sekundi po igraču.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local telo = ReplicatedStorage:FindFirstChild("Telo") or Instance.new("Folder")
telo.Name = "Telo"
telo.Parent = ReplicatedStorage
local dogadjaj = telo:FindFirstChild("Pogled") :: UnreliableRemoteEvent?
if not dogadjaj then
	local d = Instance.new("UnreliableRemoteEvent")
	d.Name = "Pogled"
	d.Parent = telo
	dogadjaj = d
end

local MAKS_PO_SEKUNDI = 20
local brojac: {[Player]: {n: number, t: number}} = {}

local function okrugli(x: number): number
	return math.round(x * 100) / 100
end

local ev = dogadjaj :: UnreliableRemoteEvent
ev.OnServerEvent:Connect(function(igrac: Player, pravac: any)
	if typeof(pravac) ~= "Vector3" then return end
	local m = pravac.Magnitude
	if m ~= m or m < 0.5 or m > 1.5 then return end -- NaN ili čudna dužina
	local sada = os.clock()
	local b = brojac[igrac]
	if not b or sada - b.t >= 1 then
		b = {n = 0, t = sada}
		brojac[igrac] = b
	end
	b.n += 1
	if b.n > MAKS_PO_SEKUNDI then return end
	local lik = igrac.Character
	if not lik then return end
	local u = pravac.Unit
	lik:SetAttribute("Pogled", Vector3.new(okrugli(u.X), okrugli(u.Y), okrugli(u.Z)))
end)

Players.PlayerRemoving:Connect(function(igrac) brojac[igrac] = nil end)
