--!strict
--[[
	JELE SUMA – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.JeleSuma) — nit T6

	Samo izgled i zvuk jela u šumi (server odlučuje o svemu ostalom):
	  - SJAJ: čestice u boji retkosti iz dela "_Iglice" (ili "_Sjaj"); PointLight-ovi modela (T2) gore
	    samo blizu (ako ih nema, a retkost.svetlo, napravi ga). Samo MAX_SJAJA najbližih, do SJAJ_DALJINA (telefon).
	  - OBRIS: Highlight se PRAVI na MAX_OBRISA najbližih jela (do OBRIS_DALJINA, i danju) i uništi kad jela
	    više nije među njima: Roblox broji i ugašene (najviše 255). Boje su u atributima TD_Obris* (server ih
	    prepiše iz Highlight-a "Obris" iz T2 modela). Dok sam čuvar, obrisa jela nema (ne vidi ih).
	  - ŠAPAT: 3D zvuk iz jele, samo MAX_SAPATA najbližih, domet i glasnoća po retkosti.
	    Zvuci: SoundService.TillDawn_Sapat (folder sa Sound-ovima; atribut "Regije" = "od-do;od-do").
	    Bez tog foldera nema šapata (ostalo radi).
	  - Danju retke jele SPAVAJU (atribut TD_Budna = false): nema čestica ni šapata, "_Sjaj" skoro providan.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local TD = ReplicatedStorage:WaitForChild("TillDawn")
local KonfigJela = require(TD:WaitForChild("Osnova"):WaitForChild("KonfigJela"))
local K = require(TD:WaitForChild("JeleSuma"):WaitForChild("KonfigSuma"))

local folder = workspace:WaitForChild("TillDawn_Jele")
local igrac = game:GetService("Players").LocalPlayer

type Info = {
	model: Model,
	nivo: number,
	boja: Color3,
	svetlo: boolean,
	sidro: BasePart?,
	cesticeSidro: BasePart?,
	svetla: { PointLight },
	imaObris: boolean,
	obris: Highlight?,
	sjajDelovi: { BasePart },
	efekti: { Instance }?,
	zvuk: Sound?,
	sledeciSapat: number,
	veze: { RBXScriptConnection },
}

local jele: { [Model]: Info } = {}
local rnd = Random.new()

------------------------------------------------------------------ zvuci šapata
type Snimak = { sound: Sound, od: number, ["do"]: number }
local snimci: { Snimak } = {}

local function ucitajSnimke(f: Instance)
	table.clear(snimci)
	for _, s in f:GetDescendants() do
		if s:IsA("Sound") and s.SoundId ~= "" then
			local regije = s:GetAttribute("Regije")
			local dodato = false
			if type(regije) == "string" then
				for od, dokle in string.gmatch(regije, "([%d%.]+)%-([%d%.]+)") do
					local a, b = tonumber(od), tonumber(dokle)
					if a and b and b > a then
						table.insert(snimci, { sound = s, od = a, ["do"] = b })
						dodato = true
					end
				end
			end
			if not dodato then
				table.insert(snimci, { sound = s, od = 0, ["do"] = 0 })
			end
		end
	end
end

task.spawn(function()
	local f = SoundService:WaitForChild("TillDawn_Sapat", 60)
	if not f then
		return
	end
	ucitajSnimke(f)
	f.DescendantAdded:Connect(function()
		ucitajSnimke(f)
	end)
end)

------------------------------------------------------------------ sjaj
local function budna(m: Model): boolean
	return m:GetAttribute("TD_Budna") == true
end

local function osveziSjajDelove(info: Info)
	local t = if budna(info.model) then K.SJAJ_BUDNA else K.SJAJ_SPAVA
	for _, d in info.sjajDelovi do
		d.Transparency = t
	end
end

local function skiniEfekte(info: Info)
	for _, l in info.svetla do
		l.Enabled = false
	end
	if info.efekti then
		for _, e in info.efekti do
			e:Destroy()
		end
		info.efekti = nil
	end
end

local function dodajEfekte(info: Info)
	if info.efekti or not info.sidro then
		return
	end
	local sidro = info.sidro :: BasePart
	local efekti: { Instance } = {}
	local rate = K.CESTICE[info.nivo] or 0
	if info.nivo >= K.SJAJ_OD_RETKOSTI and rate > 0 then
		local c = Instance.new("ParticleEmitter")
		c.Name = "TD_SjajKlijent"
		c.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		c.Color = ColorSequence.new(info.boja)
		c.LightEmission = 1
		c.LightInfluence = 0
		c.Rate = rate
		c.Lifetime = NumberRange.new(1.5, 3)
		c.Speed = NumberRange.new(0.2, 0.7)
		c.SpreadAngle = Vector2.new(180, 180)
		c.Acceleration = Vector3.new(0, 0.25, 0)
		c.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.2, 0.18 + info.nivo * 0.03),
			NumberSequenceKeypoint.new(1, 0),
		})
		c.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		local deo = info.cesticeSidro
		if deo then
			c.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			c.Parent = deo -- iz celih iglica
		else
			local a = Instance.new("Attachment")
			a.Name = "TD_SjajKlijent"
			a.Parent = sidro
			c.Parent = a
			table.insert(efekti, a)
		end
		table.insert(efekti, c)
	end
	for _, l in info.svetla do
		l.Enabled = true
	end
	local domet = K.SVETLO_DOMET[info.nivo] or 0
	if #info.svetla == 0 and info.svetlo and domet > 0 then
		local l = Instance.new("PointLight")
		l.Name = "TD_SvetloKlijent"
		l.Color = info.boja
		l.Range = domet
		l.Brightness = K.SVETLO_JACINA
		l.Shadows = false
		l.Parent = sidro
		table.insert(efekti, l)
	end
	info.efekti = efekti
end

------------------------------------------------------------------ šapat
local function sapni(info: Info, sada: number)
	if #snimci == 0 or not info.sidro then
		info.sledeciSapat = sada + 3
		return
	end
	local s = snimci[rnd:NextInteger(1, #snimci)]
	local z = info.zvuk
	if not z then
		local novi = Instance.new("Sound")
		novi.Name = "TD_Sapat"
		novi.RollOffMode = Enum.RollOffMode.InverseTapered
		novi.RollOffMinDistance = 4
		novi.Parent = info.sidro
		info.zvuk = novi
		z = novi
	end
	local zvuk = z :: Sound
	zvuk.SoundId = s.sound.SoundId
	zvuk.RollOffMaxDistance = K.SAPAT_DALJINA[info.nivo] or 30
	zvuk.Volume = (K.SAPAT_GLASNOCA[info.nivo] or 0.4) * s.sound.Volume
	local ton = K.SAPAT_TON[1] + rnd:NextNumber() * (K.SAPAT_TON[2] - K.SAPAT_TON[1])
	zvuk.PlaybackSpeed = ton
	local trajanje
	if s["do"] > s.od then
		zvuk.PlaybackRegionsEnabled = true
		zvuk.PlaybackRegion = NumberRange.new(s.od, s["do"])
		trajanje = (s["do"] - s.od) / ton
	else
		zvuk.PlaybackRegionsEnabled = false
		trajanje = (if s.sound.TimeLength > 0 then s.sound.TimeLength else 2) / ton
	end
	zvuk.TimePosition = s.od
	zvuk:Play()
	info.sledeciSapat = sada + trajanje + K.SAPAT_PAUZA[1] + rnd:NextNumber() * (K.SAPAT_PAUZA[2] - K.SAPAT_PAUZA[1])
end

local function utisaj(info: Info)
	if info.zvuk then
		info.zvuk:Destroy()
		info.zvuk = nil
	end
end

------------------------------------------------------------------ obris
local function skiniObris(info: Info)
	if info.obris then
		info.obris:Destroy()
		info.obris = nil
	end
end

local function napraviObris(info: Info)
	if info.obris then
		return
	end
	local m = info.model
	local h = Instance.new("Highlight")
	h.Name = "TD_ObrisJele"
	h.OutlineColor = m:GetAttribute("TD_ObrisBoja") :: Color3
	h.OutlineTransparency = m:GetAttribute("TD_ObrisProvidnost") :: number
	h.FillColor = m:GetAttribute("TD_ObrisIspuna") :: Color3
	h.FillTransparency = m:GetAttribute("TD_ObrisIspunaProvidnost") :: number
	h.DepthMode = if m:GetAttribute("TD_ObrisKrozSve") == true
		then Enum.HighlightDepthMode.AlwaysOnTop
		else Enum.HighlightDepthMode.Occluded
	h.Adornee = m
	h.Parent = igrac:WaitForChild("PlayerGui")
	info.obris = h
end

------------------------------------------------------------------ jele
local function ukloni(m: Model)
	local info = jele[m]
	if not info then
		return
	end
	jele[m] = nil
	for _, v in info.veze do
		v:Disconnect()
	end
	skiniEfekte(info)
	utisaj(info)
	skiniObris(info)
end

local function dodaj(m: Instance)
	if not m:IsA("Model") or jele[m] then
		return
	end
	local r = KonfigJela.retkost(m:GetAttribute("TD_Vrsta"))
	if not r then
		return
	end
	local sjaj = m:FindFirstChild("_Sjaj", true)
	local sidro: BasePart? = nil
	if sjaj and sjaj:IsA("BasePart") then
		sidro = sjaj
	else
		sidro = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	end
	local sjajDelovi: { BasePart } = {}
	local svetla: { PointLight } = {}
	for _, d in m:GetDescendants() do
		if d.Name == "_Sjaj" and d:IsA("BasePart") then
			table.insert(sjajDelovi, d)
		elseif d:IsA("PointLight") then
			d.Enabled = false
			table.insert(svetla, d)
		end
	end
	local ig = m:FindFirstChild("_Iglice", true)
	local info: Info = {
		model = m,
		nivo = r.nivo,
		boja = Color3.fromRGB(r.boja[1], r.boja[2], r.boja[3]),
		svetlo = r.svetlo,
		sidro = sidro,
		cesticeSidro = if ig and ig:IsA("BasePart") then ig else nil,
		svetla = svetla,
		imaObris = typeof(m:GetAttribute("TD_ObrisBoja")) == "Color3",
		obris = nil,
		sjajDelovi = sjajDelovi,
		efekti = nil,
		zvuk = nil,
		sledeciSapat = os.clock() + rnd:NextNumber() * K.SAPAT_PAUZA[2],
		veze = {},
	}
	jele[m] = info
	osveziSjajDelove(info)
	table.insert(info.veze, m:GetAttributeChangedSignal("TD_Budna"):Connect(function()
		osveziSjajDelove(info)
		if not budna(m) then
			skiniEfekte(info)
			utisaj(info)
		end
	end))
end

for _, m in folder:GetChildren() do
	dodaj(m)
end
folder.ChildAdded:Connect(dodaj)
folder.ChildRemoved:Connect(function(m)
	-- nošena jela može da pređe u lik igrača (T5): pratimo je dok postoji
	if m.Parent == nil and m:IsA("Model") then
		ukloni(m)
	end
end)

------------------------------------------------------------------ petlja (4 puta u sekundi)
type Blizu = { info: Info, d: number }
local blizu: { Blizu } = {}
local obrisi: { Blizu } = {}
local function poDaljini(a: Blizu, b: Blizu): boolean
	return a.d < b.d
end

while true do
	task.wait(0.25)
	local kam = workspace.CurrentCamera
	if not kam then
		continue
	end
	local oko = kam.CFrame.Position
	local sada = os.clock()
	table.clear(blizu)
	table.clear(obrisi)
	local lik = igrac.Character
	local samCuvar = lik ~= nil and lik:GetAttribute("TD_Listener") == true
	for m, info in jele do
		if m.Parent == nil then
			ukloni(m)
			continue
		end
		local sidro = info.sidro
		if not sidro or not sidro.Parent then
			skiniEfekte(info)
			skiniObris(info)
			utisaj(info)
			continue
		end
		local d = (sidro.Position - oko).Magnitude
		if info.imaObris then
			if d <= K.OBRIS_DALJINA and not samCuvar then
				table.insert(obrisi, { info = info, d = d })
			else
				skiniObris(info)
			end
		end
		if d <= K.SJAJ_DALJINA and budna(m) then
			table.insert(blizu, { info = info, d = d })
		else
			skiniEfekte(info)
			utisaj(info)
		end
	end
	table.sort(blizu, poDaljini)
	table.sort(obrisi, poDaljini)
	for i, b in obrisi do
		if i > K.MAX_OBRISA then
			skiniObris(b.info)
		end
	end
	for i, b in obrisi do
		if i > K.MAX_OBRISA then
			break
		end
		napraviObris(b.info)
	end
	local sapuce = 0
	for i, b in blizu do
		local info = b.info
		if i <= K.MAX_SJAJA then
			dodajEfekte(info)
		else
			skiniEfekte(info)
		end
		local mozeSapat = info.nivo >= K.SAPAT_OD_RETKOSTI and b.d <= (K.SAPAT_DALJINA[info.nivo] or 0)
		if mozeSapat and sapuce < K.MAX_SAPATA then
			sapuce += 1
			if sada >= info.sledeciSapat then
				sapni(info, sada)
			end
		elseif info.zvuk and not info.zvuk.IsPlaying then
			utisaj(info)
		end
	end
end
