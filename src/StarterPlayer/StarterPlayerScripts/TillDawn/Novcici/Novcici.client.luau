--!strict
--[[
	NOVCICI – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Novcici)

	Crta novčiće u snegu: okrugla ploča sa slikom novčića iz interfejsa sa obe strane, okreće se i lebdi.
	Server pošalje spisak mesta (Novcici_Mesta), ovde se crta samo K.NAJVISE najbližih. Ko je novčić uzeo javlja
	server (Novcici_Uzet); kad sam to ja, novčić poleti uvis i zazvoni, svaki sledeći u nizu malo više.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local K = require(TD:WaitForChild("Novcici"):WaitForChild("KonfigNovcica"))
local KonfigFX = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("KonfigFX"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))

local LP = Players.LocalPlayer
local ZLATO = Color3.fromRGB(196, 146, 62)
local SJAJ = Color3.fromRGB(255, 200, 110)
local LETI_S = 0.45
local NIZ_S = 1.6 -- novčići uzeti u ovom razmaku su niz

type Vid = { deo: Part, svetlo: PointLight?, faza: number }
type Let = { vid: Vid, od: number, poz: Vector3 }

local mesta: { Vector3 } = {}
local uzeto: { [number]: boolean } = {}
local vidovi: { [number]: Vid } = {}
local letovi: { Let } = {}
local bazen: { Vid } = {} -- sklonjeni delovi za ponovnu upotrebu

local folder = Instance.new("Folder")
folder.Name = "TillDawn_NovciciVid"
folder.Parent = workspace

------------------------------------------------------------------ izgled
local function strana(deo: Part, lice: Enum.NormalId)
	local g = Instance.new("SurfaceGui")
	g.Face = lice
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(167, 167)
	g.LightInfluence = 0.25 -- vidi se i u mraku, bez fenjera
	g.MaxDistance = K.VIDI_SE
	g.Parent = deo
	SlikeUI.novcic(g)
end

local function napravi(): Vid
	local deo = Instance.new("Part")
	deo.Name = "Novcic"
	deo.Shape = Enum.PartType.Cylinder -- osa valjka je X, pa su lica Left i Right
	deo.Size = Vector3.new(K.DEBLJINA, K.PRECNIK, K.PRECNIK)
	deo.Color = ZLATO
	deo.Material = Enum.Material.Metal
	deo.Anchored = true
	deo.CanCollide = false
	deo.CanQuery = false
	deo.CanTouch = false
	deo.CastShadow = false
	strana(deo, Enum.NormalId.Left)
	strana(deo, Enum.NormalId.Right)
	-- mek sjaj iza, da se u snegu primeti izdaleka
	local b = Instance.new("BillboardGui")
	b.Name = "Sjaj"
	b.Size = UDim2.fromScale(K.PRECNIK * 2.6, K.PRECNIK * 2.6)
	b.LightInfluence = 0
	b.MaxDistance = K.VIDI_SE
	b.StudsOffset = Vector3.new(0, 0, -1) -- iza novčića, gledano iz kamere
	local s = Instance.new("ImageLabel")
	s.BackgroundTransparency = 1
	s.Size = UDim2.fromScale(1, 1)
	s.Image = SlikeUI.id("fx_sjaj")
	s.ImageColor3 = SJAJ
	s.ImageTransparency = 0.55
	s.Parent = b
	b.Parent = deo
	return { deo = deo, svetlo = nil, faza = math.random() * 6.28 }
end

local function svetli(v: Vid, da: boolean)
	if da and not v.svetlo then
		local s = Instance.new("PointLight")
		s.Color = SJAJ
		s.Range = 9
		s.Brightness = 1.2
		s.Shadows = false
		s.Parent = v.deo
		v.svetlo = s
	elseif not da and v.svetlo then
		v.svetlo:Destroy()
		v.svetlo = nil
	end
end

local function skloni(v: Vid)
	svetli(v, false)
	v.deo.Parent = nil
	if #bazen < K.NAJVISE then
		table.insert(bazen, v)
	else
		v.deo:Destroy()
	end
end

local function pokazi(): Vid
	local v = table.remove(bazen) or napravi()
	v.deo.Size = Vector3.new(K.DEBLJINA, K.PRECNIK, K.PRECNIK)
	v.deo.Parent = folder
	return v
end

------------------------------------------------------------------ zvuk: zvonce iz atlasa otvaranja, više i kraće
local LESTVICA = { 0, 2, 4, 7, 9, 12 }
local uNizu, zadnji = 0, 0
local function zazvoni()
	if KonfigFX.ZVUK_ID == "" then
		return
	end
	local t = os.clock()
	uNizu = if t - zadnji < NIZ_S then math.min(uNizu + 1, #LESTVICA) else 1
	zadnji = t
	local r = KonfigFX.REGIJE.Nota
	local s = Instance.new("Sound")
	s.Name = "TD_Novcic"
	s.SoundId = KonfigFX.ZVUK_ID
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r[1], r[1] + 1.2)
	s.PlaybackSpeed = 1.5 * 2 ^ (LESTVICA[uNizu] / 12)
	s.Volume = 0.45
	s.Parent = SoundService
	s:Play()
	task.delay(2, s.Destroy, s)
end

------------------------------------------------------------------ poruke servera
local function ocisti()
	for _, v in vidovi do
		skloni(v)
	end
	table.clear(vidovi)
	table.clear(uzeto)
end

Remotes.dogadjaj("Novcici_Mesta").OnClientEvent:Connect(function(nova: { Vector3 })
	ocisti()
	mesta = nova
end)

Remotes.dogadjaj("Novcici_Jos").OnClientEvent:Connect(function(jos: { Vector3 })
	mesta = table.clone(mesta)
	table.move(jos, 1, #jos, #mesta + 1, mesta)
end)

Remotes.dogadjaj("Novcici_Uzet").OnClientEvent:Connect(function(i: number, userId: number)
	uzeto[i] = true
	local v = vidovi[i]
	vidovi[i] = nil
	if userId == LP.UserId then
		zazvoni()
		if v then
			table.insert(letovi, { vid = v, od = os.clock(), poz = v.deo.Position })
			return
		end
	end
	if v then
		skloni(v)
	end
end)

------------------------------------------------------------------ koji su blizu (4 puta u sekundi)
type Blizak = { i: number, d: number }
local function osvezi()
	local kam = workspace.CurrentCamera
	if not kam then
		return
	end
	local oko = kam.CFrame.Position
	local blizu: { Blizak } = {}
	for i, m in mesta do
		if not uzeto[i] then
			local d = (m - oko).Magnitude
			if d <= K.VIDI_SE then
				table.insert(blizu, { i = i, d = d })
			end
		end
	end
	table.sort(blizu, function(a: Blizak, b: Blizak): boolean
		return a.d < b.d
	end)
	local ostaje: { [number]: number } = {}
	for red = 1, math.min(#blizu, K.NAJVISE) do
		ostaje[blizu[red].i] = red
	end
	for i, v in table.clone(vidovi) do
		if not ostaje[i] then
			vidovi[i] = nil
			skloni(v)
		end
	end
	for i, red in ostaje do
		local v = vidovi[i]
		if not v then
			v = pokazi()
			v.deo.CFrame = CFrame.new(mesta[i])
			vidovi[i] = v
		end
		svetli(v, red <= K.NAJVISE_SVETALA)
	end
end

local proslo = 0
RunService.RenderStepped:Connect(function(dt)
	proslo += dt
	if proslo >= 0.25 then
		proslo = 0
		if #mesta > 0 then
			osvezi()
		end
	end
	local t = os.clock()
	for i, v in vidovi do
		v.deo.CFrame = CFrame.new(mesta[i] + Vector3.new(0, math.sin(t * 2 + v.faza) * K.LEBDI, 0)) * CFrame.Angles(0, t * K.OKRET + v.faza, 0)
	end
	-- uzeti: uvis, brzo se okreće i smanji
	for j = #letovi, 1, -1 do
		local l = letovi[j]
		local f = (t - l.od) / LETI_S
		if f >= 1 then
			table.remove(letovi, j)
			skloni(l.vid)
			continue
		end
		local vel = 1 - f * f
		l.vid.deo.Size = Vector3.new(K.DEBLJINA, K.PRECNIK, K.PRECNIK) * math.max(0.05, vel)
		l.vid.deo.CFrame = CFrame.new(l.poz + Vector3.new(0, 3 * (1 - (1 - f) ^ 2), 0)) * CFrame.Angles(0, t * 14, 0)
	end
end)
