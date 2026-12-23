--!strict
--[[
	PLAC SVET  (ModuleScript "PlacSvet" u StarterPlayerScripts.TillDawn.Plac) — klijent

	Crta jele i tajmere na placevima oko kamere i dugmad (ProximityPrompt) na placu, iz atributa koje piše server (PlacPrikaz).
	Model jele ima oko 10.000 trouglova, zato: samo NAJVISE_PUNIH najbližih su pravi modeli, ostale su od 3 dela,
	a iza DOMET se ne crta ništa. Tako 100 jela na serveru ne opterećuje telefon.

	  PlacSvet.pokreni(akcije)      akcije.mesto(n) / skinovi() / powerupi() / bina() / drug(vlasnikUserId)
	  PlacSvet.dugmad(da)           sakrij dugmad dok je prozor otvoren
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Plac"):WaitForChild("KonfigPlaca"))
local L = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local FX = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("KonfigFX"))
local MJ = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("ModelJele"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local DOMET = 170 -- studova od kamere: dalje se ne crta
local BLIZU = 75 -- do ovde pravi modeli i natpisi
local NAJVISE_PUNIH = 14
local NAJVISE_SVETALA = 2 -- gotove jele bacaju svetlo, samo najbliže
local KORAK = 0.25 -- s između osvežavanja

export type Akcije = {
	mesto: (number) -> (),
	skinovi: () -> (),
	powerupi: () -> (),
	bina: () -> (),
	drug: (number) -> (),
}

type Crtez = {
	kljuc: string, -- jela + "|pun" ili "|prost"
	model: Model,
	cf: CFrame,
	natpis: BillboardGui?,
	gore: TextLabel?,
	dole: TextLabel?,
	svetlo: PointLight?,
	kraj: number?, -- tajmer još teče do ovog trenutka
	sekunda: number?,
}
type Tacka = { izvor: Model, sidro: BasePart, jela: string, opis: L.OpisJele, d: number }

local M = {}
local LP = Players.LocalPlayer
local folder: Folder
local crtezi: { [Model]: Crtez } = {}
local dugmadUkljucena = true

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

------------------------------------------------------------------ jele

local function prostaJela(o: L.OpisJele): Model
	local m = Instance.new("Model")
	local function komad(vel: Vector3, y: number, b: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size = vel
		p.CFrame = CFrame.new(0, y, 0)
		p.Color = b
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = m
		return p
	end
	m.PrimaryPart = komad(Vector3.new(0.6, 1, 0.6), 0.5, Color3.fromRGB(70, 50, 38), Enum.Material.Wood)
	komad(Vector3.new(1.9, 2, 1.9), 1.9, boja(FX.BOJA_IGLICA[o.biom]), Enum.Material.SmoothPlastic)
	komad(Vector3.new(0.6, 0.9, 0.6), 3.3, boja(FX.BOJA_VRSTE[o.vrsta]), Enum.Material.Neon)
	m.WorldPivot = CFrame.new()
	m:ScaleTo(1 + 0.15 * (o.nivo - 1))
	return m
end

local function visina(o: L.OpisJele): number
	return 4.1 * K.JELA_SKALA * (1 + 0.15 * (o.nivo - 1))
end

local function napraviNatpis(c: Crtez, o: L.OpisJele)
	local g = Instance.new("BillboardGui")
	g.Name = "Tajmer"
	g.Size = UDim2.fromScale(6, 2.4)
	g.StudsOffsetWorldSpace = Vector3.new(0, visina(o) + 1.4, 0)
	g.MaxDistance = BLIZU
	g.LightInfluence = 0
	g.Adornee = c.model.PrimaryPart :: BasePart
	local function red(y: number, h: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromScale(0, y)
		t.Size = UDim2.fromScale(1, h)
		t.BackgroundTransparency = 1
		t.FontFace = Stil.FONT_JAK
		t.TextScaled = true
		t.TextColor3 = Stil.BOJE.tekst
		t.TextStrokeTransparency = 0.35
		t.Parent = g
		return t
	end
	c.gore = red(0, 0.44)
	c.dole = red(0.44, 0.56)
	c.natpis = g
	g.Parent = c.model
end

local function ukloni(izvor: Model)
	local c = crtezi[izvor]
	if c then
		c.model:Destroy()
		crtezi[izvor] = nil
	end
end

local function nacrtaj(t: Tacka, pun: boolean)
	local kljuc = t.jela .. (if pun then "|pun" else "|prost")
	local c = crtezi[t.izvor]
	if c and c.kljuc == kljuc then
		return
	end
	ukloni(t.izvor)
	local o = t.opis
	local m = if pun then MJ.napravi(o.biom, o.vrsta, o.nivo) else prostaJela(o)
	m.Name = "JelaNaPlacu"
	m:ScaleTo(m:GetScale() * K.JELA_SKALA)
	-- lice jele na istu stranu kao sidro, tj. ka sredini placa (modeli gledaju JELA_OKRET u stranu)
	local cf = t.sidro.CFrame * CFrame.Angles(0, math.rad(180 + FX.JELA_OKRET), 0)
	m:PivotTo(cf)
	m.Parent = folder
	local novi: Crtez = { kljuc = kljuc, model = m, cf = cf }
	if pun then
		napraviNatpis(novi, o)
	end
	crtezi[t.izvor] = novi
end

local function osveziNatpis(t: Tacka, c: Crtez)
	local gore, dole = c.gore, c.dole
	if not gore or not dole then
		return
	end
	local o = t.opis
	gore.Text = ("Lv %d%s"):format(o.nivo, if o.sreca then " Lucky" else "")
	gore.TextColor3 = KO.BOJA_JELE[o.vrsta] or Stil.BOJE.tekst
	local kraj = t.izvor:GetAttribute("TD_Kraj")
	local ime = t.izvor:GetAttribute("TD_Ime")
	c.kraj = nil
	if type(kraj) == "number" then
		c.kraj = if kraj > workspace:GetServerTimeNow() then kraj else nil
		local ostalo = kraj - workspace:GetServerTimeNow()
		dole.Text = if ostalo > 0 then L.vreme(ostalo) else "READY"
		dole.TextColor3 = if ostalo > 0 then Stil.BOJE.tekst else Stil.BOJE.keep
	elseif type(ime) == "string" then
		local ok = t.izvor:GetAttribute("TD_Potvrdio") == true
		dole.Text = ime .. (if ok then ": ready" else "")
		dole.TextColor3 = if ok then Stil.BOJE.keep else Stil.BOJE.tekst
	else
		dole.Text = ""
	end
end

local function gotova(m: Model): boolean
	local kraj = m:GetAttribute("TD_Kraj")
	return type(kraj) == "number" and workspace:GetServerTimeNow() >= kraj
end

local function osveziSvetlo(c: Crtez, o: L.OpisJele, da: boolean)
	if da and not c.svetlo then
		local s = Instance.new("PointLight")
		s.Color = boja(FX.BOJA_VRSTE[o.vrsta])
		s.Range = 14
		s.Brightness = 1.5
		s.Shadows = false
		s.Parent = c.model.PrimaryPart
		c.svetlo = s
	elseif not da and c.svetlo then
		c.svetlo:Destroy()
		c.svetlo = nil
	end
end

------------------------------------------------------------------ dugmad na placu

local dugmici: { [Instance]: ProximityPrompt } = {}

-- Dugme na sidru; akcija = nil ga gasi.
local function dugme(sidro: BasePart, akcija: string?, predmet: string, fn: () -> ())
	local p = dugmici[sidro]
	if not akcija then
		if p then
			p.Enabled = false
		end
		return
	end
	if not p then
		local novi = Instance.new("ProximityPrompt")
		novi.Name = "TD_PlacDugme"
		novi.HoldDuration = 0
		novi.RequiresLineOfSight = false
		novi.MaxActivationDistance = 9
		novi.Triggered:Connect(function()
			fn()
		end)
		novi.Parent = sidro
		dugmici[sidro] = novi
		sidro.Destroying:Once(function()
			dugmici[sidro] = nil
		end)
		p = novi
	end
	local pp = p :: ProximityPrompt
	pp.ActionText = akcija
	pp.ObjectText = predmet
	pp.Enabled = dugmadUkljucena and not RK.uRundi()
end

local function deoU(f: Instance, ime: string): BasePart?
	local d = f:FindFirstChild(ime)
	return if d and d:IsA("BasePart") then d else nil
end

local function osveziDugmad(plac: Instance, f: Instance, akcije: Akcije)
	local vlasnik = plac:GetAttribute("TD_Vlasnik")
	if type(vlasnik) ~= "number" or vlasnik == 0 then
		return
	end
	local moj = vlasnik == LP.UserId
	local mojPanj = f:FindFirstChild(if moj then "Drug_1" else "Drug_2")
	if mojPanj and mojPanj:IsA("Model") and mojPanj.PrimaryPart then
		dugme(mojPanj.PrimaryPart :: BasePart, "Merge with a friend", "", function()
			akcije.drug(vlasnik)
		end)
	end
	if not moj then
		return
	end
	for n = 1, #K.SLOTOVI do
		local m = f:FindFirstChild("Mesto_" .. n)
		if m and m:IsA("Model") and m.PrimaryPart then
			local stanje = m:GetAttribute("TD_Stanje")
			local akcija: string? = nil
			if stanje == "Prazno" then
				akcija = "Merge"
			elseif gotova(m) then
				akcija = "Take"
			end
			dugme(m.PrimaryPart :: BasePart, akcija, if akcija == "Merge" then "Empty stump" else "Your fir", function()
				akcije.mesto(n)
			end)
		end
	end
	local bina, ogledalo, polica = deoU(f, "Bina"), deoU(f, "Ogledalo"), deoU(f, "Polica")
	if bina then
		dugme(bina, "Open trees", "", akcije.bina)
	end
	if ogledalo then
		dugme(ogledalo, "Skins", "", akcije.skinovi)
	end
	if polica then
		dugme(polica, "Powerups", "", akcije.powerupi)
	end
end

function M.dugmad(da: boolean)
	dugmadUkljucena = da
	for _, p in dugmici do
		if not da then
			p.Enabled = false
		end
	end
end

------------------------------------------------------------------ petlja

local function skupi(placevi: Instance, kamera: Vector3, akcije: Akcije): { Tacka }
	local tacke: { Tacka } = {}
	for _, plac in placevi:GetChildren() do
		local f = plac:FindFirstChild("Skriv")
		if not f or not plac:IsA("Model") or (plac:GetPivot().Position - kamera).Magnitude > DOMET + K.VELICINA then
			continue
		end
		osveziDugmad(plac, f, akcije)
		for _, m in f:GetChildren() do
			local jela = m:GetAttribute("TD_Jela")
			local sidro = if m:IsA("Model") then m.PrimaryPart else nil
			local opis = if jela then L.izTeksta(jela) else nil
			if m:IsA("Model") and sidro and opis then
				local d = (sidro.Position - kamera).Magnitude
				if d <= DOMET then
					table.insert(tacke, { izvor = m, sidro = sidro, jela = jela :: string, opis = opis, d = d })
				end
			end
		end
	end
	table.sort(tacke, function(a: Tacka, b: Tacka): boolean
		return a.d < b.d
	end)
	return tacke
end

local function osvezi(akcije: Akcije)
	local placevi = workspace:FindFirstChild("TillDawn_Placevi")
	local kam = workspace.CurrentCamera
	if not placevi or not kam then
		return
	end
	local ostaje: { [Model]: boolean } = {}
	local svetala, novih = 0, 0
	for i, t in skupi(placevi, kam.CFrame.Position, akcije) do
		ostaje[t.izvor] = true
		local c = crtezi[t.izvor]
		-- malo šira granica za već nacrtane, da ne trepere na ivici
		local jePun = c ~= nil and string.sub(c.kljuc, -4) == "|pun"
		local pun = i <= NAJVISE_PUNIH and t.d <= (if jePun then BLIZU + 8 else BLIZU)
		-- najviše 2 nova prava modela po koraku, da nema trzaja kad se igrač pojavi
		if pun and not jePun then
			novih += 1
			if novih > 2 then
				pun = false
			end
		end
		nacrtaj(t, pun)
		local cc = crtezi[t.izvor]
		osveziNatpis(t, cc)
		local svetli = pun and svetala < NAJVISE_SVETALA and gotova(t.izvor)
		if svetli then
			svetala += 1
		end
		osveziSvetlo(cc, t.opis, svetli)
	end
	for izvor in table.clone(crtezi) do
		if not ostaje[izvor] then
			ukloni(izvor)
		end
	end
end

-- Sat iznad jele se blago zatrese na svaku sekundu, tačno kad se broj promeni.
local TRZAJ_S, TRZAJ_UGAO = 0.35, 5
local function otkucaj()
	local sada = workspace:GetServerTimeNow()
	local f = sada % 1
	local ugao = if f < TRZAJ_S then math.sin(f / TRZAJ_S * math.pi * 4) * TRZAJ_UGAO * (1 - f / TRZAJ_S) else 0
	for _, c in crtezi do
		local dole = c.dole
		if not dole then
			continue
		end
		local kraj = c.kraj
		dole.Rotation = if kraj then ugao else 0
		if kraj and kraj > sada and c.sekunda ~= math.floor(sada) then
			c.sekunda = math.floor(sada)
			dole.Text = L.vreme(kraj - sada)
		end
	end
end

-- Jele na bini se tresu dok ih vlasnik otvara, sve jače.
local pocetakTresa: { [Model]: number } = {}
local function tresi()
	otkucaj()
	for izvor, c in crtezi do
		if string.sub(izvor.Name, 1, 5) ~= "Bina_" then
			continue
		end
		local od = pocetakTresa[c.model]
		if not od then
			od = os.clock()
			pocetakTresa[c.model] = od
			c.model.Destroying:Once(function()
				pocetakTresa[c.model] = nil
			end)
		end
		local t = os.clock() - od
		local jacina = math.rad(math.min(1 + t * 0.9, 7)) * (0.5 + 0.5 * math.sin(t * 2.3))
		c.model:PivotTo(c.cf * CFrame.Angles(math.sin(t * 31) * jacina, 0, math.cos(t * 27) * jacina))
	end
end

function M.pokreni(akcije: Akcije)
	folder = Instance.new("Folder")
	folder.Name = "TD_JeleNaPlacu"
	folder.Parent = workspace
	RunService.Heartbeat:Connect(tresi)
	task.spawn(function()
		while true do
			local ok, greska = pcall(osvezi, akcije)
			if not ok then
				warn("[TillDawn] PlacSvet: " .. tostring(greska))
				task.wait(2)
			end
			task.wait(KORAK)
		end
	end)
end

return M
