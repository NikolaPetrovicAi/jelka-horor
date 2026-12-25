--!strict
--[[
	JELE SUMA – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.JeleSuma)

	Server u workspace.TillDawn_Jele drži samo nevidljive znake (Model sa delom Koren i atributima TD_*).
	Ovde se crta sve ostalo, samo kod ovog igrača i samo blizu (folder workspace.TillDawn_JeleVid):
	  TRAGAČ: model jele v2 u boji vrste, obris najbližih, svetlo najbližih, šapat izbliza,
	    zvonce kad nova jela nikne iz snega, dugme "Pull out" (drži 3 s) i natpis "Full (3/3)".
	  ČUVAR (lik ima TD_Listener): isti oblik ali siv, bez vrha (ne zna vrstu), bez zvuka, svetla i dugmeta.
	Dugme samo šalje Jele_Vadi(jela, drzi); server meri vreme, razdaljinu i mesto u rancu.
	Highlight se pravi pa uništava, nikad se ne gasi: Roblox broji i ugašene (najviše 255).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local K = require(TD:WaitForChild("JeleSuma"):WaitForChild("KonfigSuma"))
local KonfigRanca = require(TD:WaitForChild("Ranac"):WaitForChild("KonfigRanca"))
local KonfigOtvaranja = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local KonfigBuke = require(TD:WaitForChild("Buka"):WaitForChild("KonfigBuke"))
local FX = TD:WaitForChild("OtvaranjeFX")
local KonfigFX = require(FX:WaitForChild("KonfigFX"))
local ModelJele = require(FX:WaitForChild("ModelJele"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))

local ja = Players.LocalPlayer
local playerGui = ja:WaitForChild("PlayerGui")
local rVadi = Remotes.dogadjaj("Jele_Vadi")
local folder = workspace:WaitForChild("TillDawn_Jele")

local vidovi = Instance.new("Folder")
vidovi.Name = "TillDawn_JeleVid"
vidovi.Parent = workspace

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local VISINA = 4.6 * K.VELICINA -- koliko je duboko pod snegom dok ne nikne
local DUGME_VISINA = 2.6 -- dugme i natpis su u visini grana, ne u snegu
local DUGME_DALJINA = 30 -- dugme postoji tek blizu
local NOVIH_PO_KRUGU = 3 -- toliko modela najviše po prolazu petlje, da ekran ne zastane

type Info = {
	znak: Model,
	koren: BasePart,
	vrsta: string,
	boja: Color3,
	vid: Model?,
	obris: Highlight?,
	svetlo: PointLight?,
	dugme: ProximityPrompt?,
	sidro: Attachment?,
	natpis: BillboardGui?,
	sapat: Sound?,
	sledeciSapat: number,
	sledeceGranje: number,
	drzim: boolean,
	pomerena: boolean,
}

local jele: { [Model]: Info } = {}
local rnd = Random.new()
local cuvarMod = false

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function samCuvar(): boolean
	local lik = ja.Character
	return lik ~= nil and lik:GetAttribute("TD_Listener") == true
end

------------------------------------------------------------------ zvuk
local function zvuk(id: string, regija: { number }, roditelj: Instance, glasnoca: number, domet: number, brzina: number): Sound?
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "TD_JelaZvuk"
	s.SoundId = id
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(regija[1], regija[2])
	s.Volume = glasnoca
	s.PlaybackSpeed = brzina
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = domet
	s.Parent = roditelj
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay((regija[2] - regija[1]) / brzina + 4, function()
		s:Destroy() -- ako Ended ne stigne
	end)
	s:Play()
	return s
end

local function zvukNaMestu(id: string, regija: { number }, poz: Vector3, glasnoca: number, domet: number, brzina: number)
	local a = Instance.new("Attachment")
	a.WorldPosition = poz
	a.Parent = workspace.Terrain
	zvuk(id, regija, a, glasnoca, domet, brzina)
	task.delay(4, function()
		a:Destroy()
	end)
end

------------------------------------------------------------------ izgled
local function napraviVid(info: Info): Model
	local biom = info.znak:GetAttribute("TD_Biom")
	local m = ModelJele.napravi(if type(biom) == "string" then biom else "Sever", info.vrsta, 1)
	if cuvarMod then
		local siva = rgb(K.CUVAR_BOJA)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				if string.sub(d.Name, 1, 3) == "Vrh" then
					d:Destroy() -- vrh odaje vrstu
					continue
				end
				d.Color = siva
				d.Material = Enum.Material.SmoothPlastic
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
			elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") then
				d:Destroy()
			end
		end
	end
	m:ScaleTo(K.VELICINA)
	m:PivotTo(info.koren.CFrame)
	m.Parent = vidovi
	return m
end

local function skini(info: Info, sta: "obris" | "svetlo" | "sapat" | "natpis")
	local x = (info :: any)[sta] :: Instance?
	if x then
		(info :: any)[sta] = nil
		x:Destroy()
	end
end

local function skiniDugme(info: Info)
	if info.drzim then
		info.drzim = false
		rVadi:FireServer(info.znak, false)
	end
	local a = info.sidro
	info.dugme, info.sidro = nil, nil
	if a then
		a:Destroy()
	end
end

local function skiniVid(info: Info)
	skini(info, "obris")
	skini(info, "svetlo")
	skini(info, "sapat")
	skini(info, "natpis")
	skiniDugme(info)
	local v = info.vid
	info.vid = nil
	if v then
		v:Destroy()
	end
end

local function dodajObris(info: Info, vid: Model)
	if info.obris then
		return
	end
	local h = Instance.new("Highlight")
	h.Name = "TD_ObrisJele"
	h.FillTransparency = 1
	h.OutlineColor = if cuvarMod then rgb(K.CUVAR_BOJA) else info.boja
	h.OutlineTransparency = if cuvarMod then K.CUVAR_OBRIS_PROVIDNOST else 0.15
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = vid
	h.Parent = playerGui
	info.obris = h
end

local function dodajSvetlo(info: Info, vid: Model)
	if info.svetlo or not vid.PrimaryPart then
		return
	end
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, 2.5 * K.VELICINA, 0)
	a.Parent = vid.PrimaryPart
	local l = Instance.new("PointLight")
	l.Color = info.boja
	l.Range = K.SVETLO_DOMET
	l.Brightness = K.SVETLO_JACINA
	l.Shadows = false
	l.Parent = a
	info.svetlo = l
end

------------------------------------------------------------------ dugme "Pull out"
local function torba(): (number, number)
	local t = ja:GetAttribute("TD_RundaJele")
	local max = ja:GetAttribute("TD_RundaMax")
	local n = 0
	if type(t) == "string" then
		for _ in string.gmatch(t, "[^,]+") do
			n += 1
		end
	end
	return n, if type(max) == "number" then max else 0
end

local function moguDaVadim(): boolean
	local f = RK.faza()
	return (f == "Noc" or f == "Svitanje") and ja:GetAttribute("TD_Uloga") == "Tragac" and ja:GetAttribute("TD_Stanje") == "Aktivan"
end

local function dodajDugme(info: Info): ProximityPrompt
	local a = Instance.new("Attachment")
	a.Name = "TD_Dugme"
	a.Position = Vector3.new(0, DUGME_VISINA, 0)
	a.Parent = info.koren
	local p = Instance.new("ProximityPrompt")
	p.Name = "TD_PullOut"
	p.ActionText = "Pull out"
	p.ObjectText = (KonfigOtvaranja.IME_JELE :: any)[info.vrsta] or "Cursed tree"
	p.HoldDuration = K.VADJENJE_SEKUNDI + 0.6 -- završava server; ovo je samo dugme
	p.MaxActivationDistance = K.DOMET_PROMPTA
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.Enabled = false
	p.Parent = a
	p.PromptButtonHoldBegan:Connect(function()
		info.drzim = true
		rVadi:FireServer(info.znak, true)
	end)
	p.PromptButtonHoldEnded:Connect(function()
		if info.drzim then
			info.drzim = false
			rVadi:FireServer(info.znak, false)
		end
	end)
	info.dugme, info.sidro = p, a
	return p
end

local function postaviNatpis(info: Info, tekst: string?)
	if not tekst then
		skini(info, "natpis")
		return
	end
	local bb = info.natpis
	if not bb then
		local novi = Instance.new("BillboardGui")
		novi.Name = "TD_JelaNatpis"
		novi.Size = UDim2.fromOffset(200, 32)
		novi.StudsOffsetWorldSpace = Vector3.new(0, DUGME_VISINA + 1, 0)
		novi.AlwaysOnTop = true
		novi.LightInfluence = 0
		novi.Adornee = info.koren
		local t = Instance.new("TextLabel")
		t.Name = "Tekst"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.FontFace = FONT
		t.TextSize = 20
		t.TextColor3 = Color3.fromRGB(232, 228, 218)
		t.TextStrokeTransparency = 0.3
		t.Parent = novi
		novi.Parent = playerGui
		info.natpis = novi
		bb = novi
	end
	((bb :: any).Tekst :: TextLabel).Text = tekst
end

------------------------------------------------------------------ dolazak i odlazak
type Odlazi = { vid: Model, cf: CFrame, od: number, gore: boolean }
local odlaze: { Odlazi } = {}

local function dodaj(znak: Instance): Info?
	if not znak:IsA("Model") then
		return nil
	end
	local koren = znak:FindFirstChild("Koren")
	local vrsta = znak:GetAttribute("TD_Vrsta")
	if not koren or not koren:IsA("BasePart") or type(vrsta) ~= "string" then
		return nil -- još stiže sa servera; petlja proba ponovo
	end
	local info: Info = {
		znak = znak,
		koren = koren,
		vrsta = vrsta,
		boja = rgb(KonfigFX.BOJA_VRSTE[vrsta] or KonfigFX.BOJA_VRSTE.Tragac),
		vid = nil,
		obris = nil,
		svetlo = nil,
		dugme = nil,
		sidro = nil,
		natpis = nil,
		sapat = nil,
		sledeciSapat = os.clock() + rnd:NextNumber(1, K.SAPAT_PAUZA[2]),
		sledeceGranje = 0,
		drzim = false,
		pomerena = false,
	}
	jele[znak] = info
	-- nova jela u talasu 2 i 3 zazvoni; čuvar umesto toga vidi talas zvuka
	local niklo, talas = znak:GetAttribute("TD_Niklo"), znak:GetAttribute("TD_Talas")
	if
		not samCuvar()
		and ja:GetAttribute("TD_Uloga") == "Tragac"
		and type(talas) == "number"
		and talas > 1
		and type(niklo) == "number"
		and workspace:GetServerTimeNow() - niklo < 3
	then
		zvuk(KonfigFX.ZVUK_ID, KonfigFX.REGIJE.Zvoncici, koren, K.ZVONO_GLASNOCA, K.ZVONO_DOMET, rnd:NextNumber(0.8, 0.95))
	end
	return info
end

folder.ChildAdded:Connect(function(z)
	task.defer(function()
		if z.Parent == folder and not jele[z :: Model] then
			dodaj(z)
		end
	end)
end)

-- Quiet Hands (tema Powerupi): ovaj igrač vadi bez zvuka
local function tihoVadi(userId: any): boolean
	local p = if type(userId) == "number" and userId > 0 then Players:GetPlayerByUserId(userId) else nil
	return p ~= nil and p:GetAttribute("TD_TiheRuke") == true
end

folder.ChildRemoved:Connect(function(z)
	local info = jele[z :: Model]
	if not info then
		return
	end
	jele[info.znak] = nil
	info.drzim = false -- jele više nema, nema šta da se pusti
	local ko = info.znak:GetAttribute("TD_Vadi")
	local izvadjena = ko ~= nil
	-- pucanje korena; Listener ga čuje uz svoj znak (Cuvar.client), da powerupi važe i za zvuk
	if izvadjena and not cuvarMod and not tihoVadi(ko) then
		local r = KonfigBuke.GRANJE_ZVUK_REGIJE.Trk
		zvukNaMestu(KonfigBuke.GRANJE_ZVUK_ID, r[rnd:NextInteger(1, #r)], info.koren.Position, K.PUCANJE_GLASNOCA, K.PUCANJE_ZVUK_DOMET, 0.6)
	end
	local vid = info.vid
	info.vid = nil
	skiniVid(info)
	if vid then
		-- izvađena iskoči iz snega, ostale u zoru potonu
		table.insert(odlaze, { vid = vid, cf = info.koren.CFrame, od = os.clock(), gore = izvadjena })
		if izvadjena and not cuvarMod then
			zvukNaMestu(KonfigFX.ZVUK_ID, KonfigFX.REGIJE.Zamah, info.koren.Position, 0.7, 50, 1)
		end
	end
end)

------------------------------------------------------------------ svaki kadar: nicanje, tresenje, odlazak
RunService.RenderStepped:Connect(function()
	local sada = workspace:GetServerTimeNow()
	for znak, info in jele do
		local vid = info.vid
		if not vid then
			continue
		end
		local niklo = znak:GetAttribute("TD_Niklo")
		local rast = if type(niklo) == "number" then math.clamp((sada - niklo) / K.NICANJE_TRAJE, 0, 1) else 1
		local vadi = znak:GetAttribute("TD_Vadi") ~= nil
		if rast < 1 or vadi then
			local cf = info.koren.CFrame
			if rast < 1 then
				cf *= CFrame.new(0, -VISINA * (1 - rast) ^ 3, 0)
			end
			local t = os.clock()
			local jacina = if vadi then 0.09 else 0.05 * (1 - rast)
			cf *= CFrame.Angles(math.sin(t * 23) * jacina, 0, math.cos(t * 19) * jacina)
			vid:PivotTo(cf)
			info.pomerena = true
		elseif info.pomerena then
			info.pomerena = false
			vid:PivotTo(info.koren.CFrame)
		end
	end
	for i = #odlaze, 1, -1 do
		local o = odlaze[i]
		local k = (os.clock() - o.od) / (if o.gore then 0.35 else 1.5)
		if k >= 1 then
			o.vid:Destroy()
			table.remove(odlaze, i)
		elseif o.gore then
			o.vid:ScaleTo(K.VELICINA * math.max(0.05, 1 - k))
			o.vid:PivotTo(o.cf * CFrame.new(0, 3 * k, 0))
		else
			o.vid:PivotTo(o.cf * CFrame.new(0, -VISINA * k * k, 0))
		end
	end
end)

------------------------------------------------------------------ petlja po daljini (4 puta u sekundi)
type Blizu = { info: Info, d: number }

local function poDaljini(a: Blizu, b: Blizu): boolean
	return a.d < b.d
end

local function granje(info: Info, t: number)
	if t >= info.sledeceGranje then
		info.sledeceGranje = t + 0.55
		local r = KonfigBuke.GRANJE_ZVUK_REGIJE.Hod
		zvuk(KonfigBuke.GRANJE_ZVUK_ID, r[rnd:NextInteger(1, #r)], info.koren, KonfigBuke.GRANJE_ZVUK_GLASNOCA, KonfigBuke.GRANJE_ZVUK_DOMET, rnd:NextNumber(0.85, 1.05))
	end
end

local function osvezi()
	local kamera = workspace.CurrentCamera
	if not kamera then
		return
	end
	local mod = samCuvar()
	if mod ~= cuvarMod then
		cuvarMod = mod
		for _, info in jele do
			skiniVid(info) -- drugi izgled
		end
	end
	for _, z in folder:GetChildren() do
		if not jele[z :: Model] then
			dodaj(z)
		end
	end

	local oko = kamera.CFrame.Position
	-- Grave Whisper (lokalni atributi, piše tema Powerupi): jele u krugu se vide kroz sve
	local gd, gk = ja:GetAttribute("TD_VidiJeleDo"), ja:GetAttribute("TD_VidiJeleKrug")
	local grobDo = if type(gd) == "number" and not cuvarMod then gd else 0
	local grobKrug = if type(gk) == "number" then gk else 0
	local lista: { Blizu } = {}
	for _, info in jele do
		local d = (info.koren.Position - oko).Magnitude
		if d <= K.MODEL_DALJINA then
			table.insert(lista, { info = info, d = d })
		elseif info.vid then
			skiniVid(info)
		end
	end
	table.sort(lista, poDaljini)

	local t = os.clock()
	local novih, sapuce = 0, 0
	local mogu = not cuvarMod and moguDaVadim()
	local n, max = torba()
	local lik = ja.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ja3 = if hrp then hrp.Position else oko -- u 3. licu kamera je daleko, dugme i natpis idu od lika
	local maxObrisa = if cuvarMod then K.CUVAR_MAX_OBRISA else K.MAX_OBRISA
	for i, b in lista do
		local info = b.info
		local vid = info.vid
		if not vid then
			if novih >= NOVIH_PO_KRUGU then
				continue
			end
			novih += 1
			vid = napraviVid(info)
			info.vid = vid
			info.pomerena = true
		end
		local v = vid :: Model
		local krozSve = grobDo > workspace:GetServerTimeNow() and b.d <= grobKrug
		if (i <= maxObrisa and b.d <= K.OBRIS_DALJINA) or krozSve then
			dodajObris(info, v)
			if info.obris then
				info.obris.DepthMode = if krozSve then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
				info.obris.FillTransparency = if krozSve then 0.6 else 1
				info.obris.FillColor = info.boja
			end
		else
			skini(info, "obris")
		end
		if cuvarMod then
			continue
		end
		if i <= K.MAX_SVETALA and b.d <= K.SVETLO_DALJINA then
			dodajSvetlo(info, v)
		else
			skini(info, "svetlo")
		end

		local vadi = info.znak:GetAttribute("TD_Vadi")
		if vadi ~= nil and not tihoVadi(vadi) and b.d <= KonfigBuke.GRANJE_ZVUK_DOMET then
			granje(info, t)
		end
		if b.d <= K.SAPAT_DALJINA and sapuce < K.MAX_SAPATA then
			sapuce += 1
			if t >= info.sledeciSapat then
				local r = KonfigFX.REGIJE.Sapat
				skini(info, "sapat")
				info.sapat = zvuk(KonfigFX.ZVUK_ID, r, info.koren, K.SAPAT_GLASNOCA, K.SAPAT_DALJINA + 10, rnd:NextNumber(0.85, 1.1))
				info.sledeciSapat = t + (r[2] - r[1]) + rnd:NextNumber(K.SAPAT_PAUZA[1], K.SAPAT_PAUZA[2])
			end
		end

		local odLika = (info.koren.Position - ja3).Magnitude
		if mogu and odLika <= DUGME_DALJINA then
			local puno = n >= max
			local slobodna = vadi == nil or vadi == ja.UserId
			local dugme = info.dugme or dodajDugme(info)
			local treba = slobodna and not puno
			if dugme.Enabled ~= treba then
				dugme.Enabled = treba
			end
			local tekst: string? = nil
			if odLika <= K.NATPIS_DALJINA then
				if puno then
					tekst = if n >= KonfigRanca.PO_RUNDI then ("Full (%d/%d)"):format(n, KonfigRanca.PO_RUNDI) else "Backpack full"
				elseif not slobodna then
					tekst = "Someone is pulling it out"
				end
			end
			postaviNatpis(info, tekst)
		else
			skiniDugme(info)
			skini(info, "natpis")
		end
	end
end

while true do
	task.wait(0.25)
	osvezi()
end
