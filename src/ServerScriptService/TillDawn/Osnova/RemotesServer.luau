--!strict
--[[
	REMOTES SERVER  (ModuleScript "RemotesServer" u ServerScriptService.TillDawn.Osnova)

	Pravi sve remote-ove iz ReplicatedStorage.TillDawn.Osnova.Remotes i daje bezbedne omotače:
	  - ograničenje broja poruka po igraču (token bucket; višak se tiho baca),
	  - pcall oko handler-a (greška jedne poruke ne ruši server),
	  - po želji: ignoriši igrača dok mu se profil ne učita (trebaProfil = true, podrazumevano).

	API (samo server):
	  RemotesServer.pokreni()                                           -- zove Osnova.server.luau
	  RemotesServer.slusaj(ime, handler(igrac, ...), opcije?)            -- KS RE/URE
	  RemotesServer.odgovaraj(ime, handler(igrac, ...) -> ..., opcije?)  -- KS RF
	      opcije = { poSekundi: number? (podr. 8), rafal: number? (podr. 2*poSekundi), trebaProfil: boolean? (podr. true) }
	  RemotesServer.posalji(ime, igrac, ...)                             -- SK jednom igraču
	  RemotesServer.posaljiSvima(ime, ...)                               -- SK svima
	  RemotesServer.poruka(igrac?, tekst, vrsta?, trajanje?)            -- Poruka (engleski tekst!); igrac nil = svima

	Handler MORA sam da proveri argumente (ReplicatedStorage.TillDawn.Osnova.Provera).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Osnova = RS:WaitForChild("TillDawn"):WaitForChild("Osnova")
local Remotes = require(Osnova:WaitForChild("Remotes"))

export type Opcije = { poSekundi: number?, rafal: number?, trebaProfil: boolean? }

local M = {}

local folder: Folder? = nil
local zauzeto: { [string]: boolean } = {} -- jedan handler po KS remote-u

local function napravi(): Folder
	if folder then
		return folder
	end
	local td = RS:WaitForChild("TillDawn")
	local f = td:FindFirstChild(Remotes.IME_FOLDERA) :: Folder?
	if not f then
		local novi = Instance.new("Folder")
		novi.Name = Remotes.IME_FOLDERA
		novi.Parent = td
		f = novi
	end
	local ff = f :: Folder
	for ime in Remotes.LISTA do
		local klasa = Remotes.klasa(ime)
		local postojeci = ff:FindFirstChild(ime)
		if postojeci and postojeci.ClassName ~= klasa then
			postojeci:Destroy()
			postojeci = nil
		end
		if not postojeci then
			local r = Instance.new(klasa)
			r.Name = ime
			r.Parent = ff
		end
	end
	folder = ff
	return ff
end

function M.pokreni()
	napravi()
end

local function instanca(ime: string): Instance
	assert(Remotes.LISTA[ime], "RemotesServer: nepoznat remote " .. ime)
	return napravi():WaitForChild(ime)
end

-- Token bucket po igraču i remote-u.
type Kofa = { tokeni: number, vreme: number }
local kofe: { [Player]: { [string]: Kofa } } = {}
Players.PlayerRemoving:Connect(function(p)
	kofe[p] = nil
end)

local function dozvoljeno(igrac: Player, ime: string, poSekundi: number, rafal: number): boolean
	local poIgracu = kofe[igrac]
	if not poIgracu then
		poIgracu = {}
		kofe[igrac] = poIgracu
	end
	local sada = os.clock()
	local k = poIgracu[ime]
	if not k then
		k = { tokeni = rafal, vreme = sada }
		poIgracu[ime] = k
	end
	k.tokeni = math.min(rafal, k.tokeni + (sada - k.vreme) * poSekundi)
	k.vreme = sada
	if k.tokeni < 1 then
		return false
	end
	k.tokeni -= 1
	return true
end

local function profilSpreman(igrac: Player): boolean
	return igrac:GetAttribute("TD_Ucitan") == true
end

local function proveriKS(ime: string)
	local o = Remotes.LISTA[ime]
	assert(o and o.smer == "KS", "RemotesServer: " .. ime .. " nije klijent -> server")
	assert(not zauzeto[ime], "RemotesServer: " .. ime .. " već ima handler")
	zauzeto[ime] = true
end

function M.slusaj(ime: string, handler: (Player, ...any) -> (), opcije: Opcije?)
	proveriKS(ime)
	local o = opcije or {}
	local poSekundi = o.poSekundi or 8
	local rafal = o.rafal or poSekundi * 2
	local trebaProfil = o.trebaProfil ~= false
	local r = instanca(ime) :: any -- RemoteEvent ili UnreliableRemoteEvent
	r.OnServerEvent:Connect(function(igrac: Player, ...)
		if trebaProfil and not profilSpreman(igrac) then
			return
		end
		if not dozvoljeno(igrac, ime, poSekundi, rafal) then
			return
		end
		local ok, greska = pcall(handler, igrac, ...)
		if not ok then
			warn(("[TillDawn] %s od %s: %s"):format(ime, igrac.Name, tostring(greska)))
		end
	end)
end

function M.odgovaraj(ime: string, handler: (Player, ...any) -> ...any, opcije: Opcije?)
	proveriKS(ime)
	local o = opcije or {}
	local poSekundi = o.poSekundi or 4
	local rafal = o.rafal or poSekundi * 2
	local trebaProfil = o.trebaProfil ~= false
	local rf = instanca(ime) :: RemoteFunction
	rf.OnServerInvoke = function(igrac: Player, ...)
		if trebaProfil and not profilSpreman(igrac) then
			return nil
		end
		if not dozvoljeno(igrac, ime, poSekundi, rafal) then
			return nil
		end
		local rez = table.pack(pcall(handler, igrac, ...))
		if not rez[1] then
			warn(("[TillDawn] %s od %s: %s"):format(ime, igrac.Name, tostring(rez[2])))
			return nil
		end
		return table.unpack(rez, 2, rez.n)
	end
end

local function proveriSK(ime: string)
	local o = Remotes.LISTA[ime]
	assert(o and o.smer == "SK", "RemotesServer: " .. ime .. " nije server -> klijent")
end

function M.posalji(ime: string, igrac: Player, ...: any)
	proveriSK(ime)
	if typeof(igrac) ~= "Instance" then
		return -- bot (tabela koja glumi Player, tema Botovi) nema ekran
	end
	local r = instanca(ime) :: any
	r:FireClient(igrac, ...)
end

function M.posaljiSvima(ime: string, ...: any)
	proveriSK(ime)
	local r = instanca(ime) :: any
	r:FireAllClients(...)
end

-- Poruka igraču (ili svima kad je igrac nil). Tekst MORA biti na engleskom.
function M.poruka(igrac: Player?, tekst: string, vrsta: string?, trajanje: number?)
	local v = vrsta or "Info"
	if igrac then
		M.posalji("Poruka", igrac, tekst, v, trajanje)
	else
		M.posaljiSvima("Poruka", tekst, v, trajanje)
	end
end

return M
