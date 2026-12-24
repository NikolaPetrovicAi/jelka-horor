--!strict
--[[
	BARIJERA  (LocalScript u StarterPlayerScripts.TillDawn.Runda)

	Ledena barijera na granici bioma tokom runde. Bez teksta: ne vidi se dok igrač ne priđe na
	KonfigRunde.BARIJERA_VIDI_OD studova, pa se led pojavi oko mesta gde je najbliži i bledi ka krajevima.
	Čvrsta je samo za ovog igrača (delovi postoje samo kod njega), pa igrač stane na njoj; ako ipak prođe,
	server ga vrati kao i do sada (Runda.proveriGranice).

	Svaki komad (8 studova, prati teren) = nevidljiv čvrst deo + dva Beam-a: led i veo koji polako klizi.
	Komadi postoje samo blizu igrača i ponovo se koriste.
	Slike: izvoz/barijera (pravi ih alati/barijera_tekstura.py).
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RundaMapa = RS:WaitForChild("TillDawn"):WaitForChild("Runda")
local K = require(RundaMapa:WaitForChild("KonfigRunde"))
local L = require(RundaMapa:WaitForChild("RundaLogika"))
local BL = require(RundaMapa:WaitForChild("BarijeraLogika"))
local RK = require(RundaMapa:WaitForChild("RundaKlijent"))

local LP = Players.LocalPlayer

local SLIKA_LED = "rbxassetid://103780746813346"
local SLIKA_DAH = "rbxassetid://130447354691107"
local UKOPANO = 2 -- donja ivica je ovoliko ispod tla, da se na nagibu ne vidi rupa
local SIRINA = K.BARIJERA_VISINA + UKOPANO
local DUZINA_SLIKE = SIRINA * 2 -- slike su 2:1
local KLIZANJE = 0.02 -- veo: delova slike u sekundi
local ZID_VISINA, ZID_DEBLJINA = 200, 2
local PROVERA_DALEKO = 0.25 -- s između provera dok je igrač daleko od granice

local folder = Instance.new("Folder")
folder.Name = "TD_Barijera_Lokalno"
folder.Parent = workspace

-- Beam bez učitane slike je pun beo zid, pa se crta tek kad je slika stigla
local ucitano: { [string]: boolean } = {}
for _, slika in { SLIKA_LED, SLIKA_DAH } do
	task.spawn(function()
		while not ucitano[slika] do
			ContentProvider:PreloadAsync({ slika }, function(_, stanje: Enum.AssetFetchStatus)
				if stanje == Enum.AssetFetchStatus.Success then
					ucitano[slika] = true
				end
			end)
			if not ucitano[slika] then
				task.wait(10)
			end
		end
	end)
end

type Komad = { deo: Part, a0: Attachment, a1: Attachment, led: Beam, dah: Beam, pomak: number }

local obod: { BL.Tacka } = {}
local obodBiom = ""
local tlo: { [number]: number } = {} -- visina tla po tački oboda
local aktivni: { [number]: Komad } = {}
local bazen: { Komad } = {}

local function zrak(ime: string, slika: string, sjaj: number, deo: Part, a0: Attachment, a1: Attachment): Beam
	local b = Instance.new("Beam")
	b.Name = ime
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = false
	b.Segments = 1
	b.CurveSize0, b.CurveSize1 = 0, 0
	b.Width0, b.Width1 = SIRINA, SIRINA
	b.Texture = slika
	b.TextureMode = Enum.TextureMode.Wrap
	b.TextureLength = DUZINA_SLIKE
	b.TextureSpeed = 0
	b.LightInfluence = 0 -- vidi se i noću i u pogledu čuvara
	b.LightEmission = sjaj
	b.Parent = deo
	return b
end

local function noviKomad(): Komad
	local deo = Instance.new("Part")
	deo.Name = "Barijera"
	deo.Anchored = true
	deo.Transparency = 1
	deo.CastShadow = false
	deo.CanTouch = false
	deo.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 0) -- klizi se uz nju, ne lepi se
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = deo, deo
	return {
		deo = deo,
		a0 = a0,
		a1 = a1,
		led = zrak("Led", SLIKA_LED, 0.6, deo, a0, a1),
		dah = zrak("Dah", SLIKA_DAH, 0.3, deo, a0, a1),
		pomak = 0,
	}
end

local zrakParametri = RaycastParams.new()
zrakParametri.FilterType = Enum.RaycastFilterType.Include
zrakParametri.IgnoreWater = true

-- nil dok se teren na tom mestu ne učita
local function visinaTla(i: number): number?
	local y = tlo[i]
	if y then
		return y
	end
	local t = obod[i]
	local r = workspace:Raycast(Vector3.new(t.x, 1500, t.z), Vector3.new(0, -3000, 0), zrakParametri)
	if r then
		tlo[i] = r.Position.Y
		return r.Position.Y
	end
	return nil
end

local function postavi(i: number, sredina: Vector3): Komad?
	local j = i % #obod + 1
	local y0, y1 = visinaTla(i), visinaTla(j)
	if not y0 or not y1 then
		return nil
	end
	local p0 = Vector3.new(obod[i].x, y0, obod[i].z)
	local p1 = Vector3.new(obod[j].x, y1, obod[j].z)
	local duz = (p1 - p0) * Vector3.new(1, 0, 1)
	local smer = duz.Unit
	local napolje = smer:Cross(Vector3.yAxis)
	if napolje:Dot(p0 - sredina) < 0 then
		napolje = -napolje
	end
	local k = table.remove(bazen) or noviKomad()
	k.deo.Size = Vector3.new(duz.Magnitude + ZID_DEBLJINA, ZID_VISINA, ZID_DEBLJINA)
	k.deo.CFrame = CFrame.fromMatrix((p0 + p1) / 2 + napolje * (ZID_DEBLJINA / 2), smer, Vector3.yAxis)
	k.deo.Parent = folder
	-- širina Beam-a ide po Y osi attachment-a
	local gore = Vector3.new(0, SIRINA / 2 - UKOPANO, 0)
	k.a0.WorldCFrame = CFrame.fromMatrix(p0 + gore, smer, Vector3.yAxis)
	k.a1.WorldCFrame = CFrame.fromMatrix(p1 + gore, smer, Vector3.yAxis)
	-- da se slika nastavlja sa komada na komad: Beam je broji od KRAJA komada, a na nagibu je komad duži
	k.pomak = (obod[i].s + duz.Magnitude) / DUZINA_SLIKE
	local duzina = DUZINA_SLIKE * (p1 - p0).Magnitude / duz.Magnitude
	k.led.TextureLength, k.dah.TextureLength = duzina, duzina
	return k
end

local function skloni(i: number)
	local k = aktivni[i]
	aktivni[i] = nil
	k.deo.Parent = nil
	table.insert(bazen, k)
end

local function skloniSve()
	for i in table.clone(aktivni) do
		skloni(i)
	end
end

local function spremiObod(biom: string)
	if biom == obodBiom then
		return
	end
	skloniSve()
	table.clear(tlo)
	obodBiom = biom
	obod = BL.obod(biom, K)
end

local function uSumi(): boolean
	local f = RK.faza()
	return RK.uRundi() and RK.biom() ~= "" and (f == "Noc" or f == "Svitanje" or f == "Kraj")
end

local function osvezi(): boolean
	local lik = LP.Character
	local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not koren or not uSumi() then
		skloniSve()
		return false
	end
	local biom = RK.biom()
	spremiObod(biom)
	local poz = koren.Position
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	if not teren or L.granica(biom, poz.X, poz.Z, K) == "Van" then -- npr. još nije prebačen u šumu
		skloniSve()
		return false
	end
	zrakParametri.FilterDescendantsInstances = { teren }

	local sx, sz = L.tacka(biom, 0, K.CUVAR_R, K)
	local sredina = Vector3.new(sx, 0, sz)
	local doseg = K.BARIJERA_VIDI_OD + K.BARIJERA_KOMAD
	local sada = os.clock() * KLIZANJE
	local function vidi(t: BL.Tacka): number
		return BL.vidljivost(math.sqrt((t.x - poz.X) ^ 2 + (t.z - poz.Z) ^ 2), K)
	end
	for i, t in obod do
		local blizu = math.abs(t.x - poz.X) < doseg and math.abs(t.z - poz.Z) < doseg
		local k: Komad? = aktivni[i]
		if blizu and not k then
			k = postavi(i, sredina)
			if k then
				aktivni[i] = k
			end
		elseif not blizu and k then
			skloni(i)
			k = nil
		end
		if k then
			local v0, v1 = vidi(t), vidi(obod[i % #obod + 1])
			k.led.Transparency = NumberSequence.new(1 - v0, 1 - v1)
			k.dah.Transparency = NumberSequence.new(1 - v0, 1 - v1)
			k.led.Enabled = ucitano[SLIKA_LED] == true
			k.dah.Enabled = ucitano[SLIKA_DAH] == true
			-- pomak zadat pre nego što se Beam upali ne važi, zato svaki put
			k.led:SetTextureOffset(k.pomak % 1)
			k.dah:SetTextureOffset((k.pomak + sada) % 1)
		end
	end
	return next(aktivni) ~= nil
end

local cekaj = 0
RunService.Heartbeat:Connect(function(dt)
	cekaj -= dt
	if cekaj <= 0 then
		cekaj = if osvezi() then 0 else PROVERA_DALEKO
	end
end)
