--!strict
--[[
	CUVAR OKRET  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Prvo lice čuvara: kad naglo okrene glavu, slika se na kratko iskrivi (nagne, razvuče ukoso i raširi),
	pa se opruga vrati i malo prebaci na drugu stranu. Mirno gledanje okolo (ispod PRAG) ne krivi ništa.
	Brojke: KonfigCuvara.OKRET. Poštuje podešavanja igrača: CameraEffects = false gasi, TD_ManjeTresenja smanjuje.

	Okret.pre()               -- pre kamere: vrati FOV, da ga KameraLjuljanje ne uzme kao novu bazu
	Okret.kadar(prvoLice, dt) -- posle kamere: nagib + FOV
	Okret.razvuci()           -- na samom kraju kadra: ukošenje slike (matrica kamere više nije prav ugao)
	Okret.ugasi()
	Pravac gledanja (LookVector) se nikad ne menja, pa ni kretanje ni nišanjenje.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Deljeno = RS:WaitForChild("TillDawn"):WaitForChild("Cuvar")
local K = require(Deljeno:WaitForChild("KonfigCuvara"))
local L = require(Deljeno:WaitForChild("CuvarLogika"))
local igrac = Players.LocalPlayer

local S = {}

local x, v = 0, 0 -- opruga: -1..1 (malo preko pri prebacivanju)
local brzina = 0 -- uglađena brzina okreta, stepeni/s (+ = ulevo)
local prosliYaw: number? = nil
local fovDodat = 0

local function jacina(): number
	if igrac:GetAttribute("CameraEffects") == false then
		return 0
	end
	return if igrac:GetAttribute("TD_ManjeTresenja") == true then K.OKRET.MANJE_TRESENJA else 1
end

function S.pre()
	if fovDodat ~= 0 then
		workspace.CurrentCamera.FieldOfView -= fovDodat
		fovDodat = 0
	end
end

function S.kadar(prvoLice: boolean, dt: number)
	local O = K.OKRET
	local kam = workspace.CurrentCamera
	local look = kam.CFrame.LookVector
	if not prvoLice then
		x, v, brzina, prosliYaw = 0, 0, 0, nil
		return
	end
	-- gleda skoro pravo gore/dole: yaw nema smisla, zadrži stari
	if look.X * look.X + look.Z * look.Z > 0.02 then
		local yaw = math.atan2(-look.X, -look.Z)
		local stari = prosliYaw
		if stari then
			local d = math.deg((yaw - stari + math.pi) % (2 * math.pi) - math.pi)
			brzina += (d / math.max(dt, 1e-3) - brzina) * (1 - math.exp(-dt / O.UGLADI))
		end
		prosliYaw = yaw
	end
	x, v = L.opruga(x, v, L.okretCilj(brzina, O), O.OPRUGA, O.PRIGUSENJE, dt)
	local j = x * jacina()
	if math.abs(j) < 1e-3 then
		return
	end
	kam.CFrame *= CFrame.Angles(0, 0, math.rad(O.NAGIB) * j)
	fovDodat = O.FOV * math.min(math.abs(j), 1)
	kam.FieldOfView += fovDodat
end

function S.razvuci()
	local j = x * jacina() * K.OKRET.UKOSI
	if math.abs(j) < 1e-3 then
		return
	end
	-- X i Y osa slike se naginju jedna ka drugoj; treća kolona (pravac gledanja) ostaje ista
	workspace.CurrentCamera.CFrame *= CFrame.new(0, 0, 0, 1, j, 0, j, 1, 0, 0, 0, 1)
end

function S.ugasi()
	S.pre()
	x, v, brzina, prosliYaw = 0, 0, 0, nil
end

return S
