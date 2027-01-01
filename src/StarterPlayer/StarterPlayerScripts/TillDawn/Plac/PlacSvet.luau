--!strict
--[[
	PLAC SVET  (ModuleScript "PlacSvet" u StarterPlayerScripts.TillDawn.Plac) — klijent

	Crta jele i tajmere na placevima oko kamere i dugmad (ProximityPrompt) na placu, iz atributa koje piše server (PlacPrikaz).
	Model jele ima oko 10.000 trouglova, zato: samo NAJVISE_PUNIH najbližih su pravi modeli, ostale su od 3 dela,
	a iza DOMET se ne crta ništa. Tako 100 jela na serveru ne opterećuje telefon.

	  PlacSvet.pokreni(akcije)      akcije.mesto(n) / skinovi() / powerupi() / bina() / otvori(jelaId) / drug(vlasnikUserId)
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
local UIFormat = require(TD:WaitForChild("UI"):WaitForChild("UIFormat"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local BinaMamac = require(script.Parent:WaitForChild("BinaMamac"))

local DOMET = 170 -- studova od kamere: dalje se ne crta
local BLIZU = 75 -- do ovde pravi modeli i natpisi
local STOTINKE_GLATKO = 45 -- do ovde se stotinke menjaju svaki kadar, dalje 8 puta u sekundi
local NAJVISE_PUNIH = 14
local NAJVISE_SVETALA = 2 -- gotove jele bacaju svetlo, samo najbliže
local MAMAC_DOMET = 50 -- do ovde se jele na bini trzaju i senke kruže
local KORAK = 0.25 -- s između osvežavanja

export type Akcije = {
	mesto: (number) -> (),
	skinovi: () -> (),
	powerupi: () -> (),
	bina: () -> (),
	otvori: (string) -> (), -- id jele koja stoji na bini
	drug: (number) -> (),
}

type Natpis = {
	sreca: TextLabel,
	sat: Frame, -- vreme + stotinke, trese se zajedno
	vreme: TextLabel,
	stotinke: TextLabel,
	nivo: TextLabel,
	sjaj: ImageLabel,
	zraci: ImageLabel,
	mesec: ImageLabel,
	sledeci: ImageLabel, -- sledeća faza (ili sunce), pretapa se preko prve
	p: number, -- nacrtani napredak 0..1; -1 = još ništa nije nacrtano
	cilj: number, -- pravi napredak
	sunce: number, -- 0 = mesec, 1 = sunce
	gotovo: boolean,
}
type Crtez = {
	kljuc: string, -- jela + "|pun" ili "|prost"
	model: Model,
	cf: CFrame,
	natpis: BillboardGui?,
	deo: Natpis?,
	svetlo: PointLight?,
	kraj: number?, -- tajmer još teče do ovog trenutka
	ukupno: number, -- koliko traje celo spajanje (za mesec)
	d: number, -- studova od kamere
	mamac: BinaMamac.Mamac?, -- jela na bini koja čeka da je vlasnik otvori
}
-- ceka = id jele iz ranca koja stoji na bini (ne otvara se); mojPlac = plac ovog igrača
type Tacka = { izvor: Model, sidro: BasePart, jela: string, opis: L.OpisJele, d: number, ceka: string?, mojPlac: boolean }

local M = {}
local LP = Players.LocalPlayer
local folder: Folder
local crtezi: { [Model]: Crtez } = {}
local dugmadUkljucena = true

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

------------------------------------------------------------------ jele

-- na panju jela raste sa zvezdicama; na bini su tri jedna do druge, pa tamo samo malo
local function rast(naBini: boolean): number
	return if naBini then FX.VELICINA_PO_NIVOU else FX.RAST_NA_PLACU
end

local function prostaJela(o: L.OpisJele, naBini: boolean): Model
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
	komad(Vector3.new(0.6, 0.9, 0.6), 3.3, boja(FX.BOJA_BIOMA[o.biom]), Enum.Material.Neon)
	m.WorldPivot = CFrame.new()
	m:ScaleTo(1 + rast(naBini) * (o.nivo - 1))
	return m
end

local function visina(o: L.OpisJele, naBini: boolean): number
	return 4.1 * K.JELA_SKALA * (1 + rast(naBini) * (o.nivo - 1))
end

-- Tajmer "Mesec u sunce" (Nikola izabrao 27.12.): mesec se puni kako vreme ide, a gotova jela ima sunce sa zracima.
-- Slika mesec_faze: 4x4 polja po 256, polja 0-14 su mlad -> pun mesec, polje 15 je sunce. Dve susedne faze se pretapaju.
local NATPIS = 7.4 -- studova, ceo natpis sa zracima
local MESEC = 0.62 -- prečnik meseca kao deo natpisa
local FAZA = 14 -- poslednja faza (pun mesec)
local SUNCE = 15

local function polje(i: ImageLabel, broj: number)
	i.ImageRectOffset = Vector2.new(broj % 4 * 256, broj // 4 * 256)
end

local function napraviNatpis(c: Crtez, o: L.OpisJele)
	local g = Instance.new("BillboardGui")
	g.Name = "Tajmer"
	g.Size = UDim2.fromScale(NATPIS, NATPIS)
	g.StudsOffsetWorldSpace = Vector3.new(0, visina(o, false) + 0.4 + NATPIS * MESEC / 2, 0)
	g.MaxDistance = BLIZU
	g.LightInfluence = 0
	g.Adornee = c.model.PrimaryPart :: BasePart
	-- svetlije od boje jele, da se čita ispred tamne šume
	local bojaJele = (KO.BOJA_JELE[o.biom] or Stil.BOJE.tekst):Lerp(Color3.new(1, 1, 1), 0.35)
	local function sloj(ime: string, id: string, vel: number, red: number, b: Color3, prozirnost: number): ImageLabel
		return Stil.napravi("ImageLabel", {
			Name = ime,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(vel, vel),
			Image = id,
			ImageColor3 = b,
			ImageTransparency = prozirnost,
			ZIndex = red,
		}, g) :: ImageLabel
	end
	local bela = Color3.new(1, 1, 1)
	local sjaj = sloj("Sjaj", SlikeUI.id("fx_sjaj"), 1, 1, Color3.fromRGB(170, 200, 255), 0.8)
	local zraci = sloj("Zraci", FX.TEKSTURE.Zraci, 1, 2, Color3.fromRGB(255, 200, 90), 1)
	local mesec = sloj("Mesec", SlikeUI.id("mesec_faze"), MESEC, 3, bela, 0)
	local sledeci = sloj("Sledeci", SlikeUI.id("mesec_faze"), MESEC, 4, bela, 1)
	for _, i in { mesec, sledeci } do
		i.ImageRectSize = Vector2.new(256, 256)
		polje(i, 0)
	end
	local function red(y: number, h: number, b: Color3, roditelj: Instance): TextLabel
		local t = Stil.slovo("", { 0, 0, 0, 0 }, 30, roditelj, {
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, h),
			TextColor3 = b,
			ZIndex = 6,
		})
		t.TextScaled = true -- tek sada: TextSize ga inače vrati na false
		local ivica = t:FindFirstChildOfClass("UIStroke")
		if ivica then
			-- debljina prati veličinu slova, da se čita i na belom mesecu
			ivica.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
			ivica.Thickness = 0.07
			ivica.Transparency = 0.1
		end
		return t
	end
	local sat = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.15, 0.395),
		Size = UDim2.fromScale(0.7, 0.175),
		ZIndex = 6,
	}, g) :: Frame
	local vreme = red(0, 1, Color3.fromRGB(255, 250, 240), sat)
	local stotinke = red(0, 0, Color3.fromRGB(255, 250, 240), sat)
	stotinke.Size = UDim2.fromScale(0.2, 0.56)
	stotinke.Position = UDim2.fromScale(0, 0.35)
	stotinke.TextXAlignment = Enum.TextXAlignment.Left
	c.deo = {
		sreca = red(0.29, 0.085, Color3.fromRGB(168, 230, 160), g),
		sat = sat,
		vreme = vreme,
		stotinke = stotinke,
		nivo = red(0.575, 0.1, bojaJele, g),
		sjaj = sjaj,
		zraci = zraci,
		mesec = mesec,
		sledeci = sledeci,
		p = -1,
		cilj = 0,
		sunce = 0,
		gotovo = false,
	}
	c.natpis = g
	g.Parent = c.model
end

-- Svaki kadar: mesec klizi ka pravoj meri (i kad igrač plati pa vreme skoči), a na kraju svane.
local function crtajMesec(n: Natpis, dt: number)
	local prvi = n.p < 0
	local p = if prvi or math.abs(n.cilj - n.p) < 0.002 then n.cilj else n.p + (n.cilj - n.p) * math.min(1, dt * 3)
	local s = if prvi then (if n.gotovo then 1 else 0) elseif n.gotovo then math.min(1, n.sunce + dt / 0.9) else 0
	if s > 0 then
		n.zraci.Rotation = os.clock() * 10 % 360
	end
	if p == n.p and s == n.sunce then
		return
	end
	n.p, n.sunce = p, s
	if n.gotovo then
		polje(n.mesec, FAZA)
		polje(n.sledeci, SUNCE)
		n.sledeci.ImageTransparency = 1 - s
	else
		local f = math.clamp(p, 0, 1) * FAZA
		local broj = math.min(FAZA - 1, math.floor(f))
		polje(n.mesec, broj)
		polje(n.sledeci, broj + 1)
		n.sledeci.ImageTransparency = 1 - (f - broj)
	end
	local vel = MESEC * (1 + 0.14 * math.sin(s * math.pi))
	n.mesec.Size = UDim2.fromScale(vel, vel)
	n.sledeci.Size = n.mesec.Size
	n.sjaj.ImageColor3 = Color3.fromRGB(170, 200, 255):Lerp(Color3.fromRGB(255, 165, 60), s)
	n.sjaj.ImageTransparency = 0.88 - 0.35 * p * (1 - s) - 0.75 * s
	n.zraci.ImageTransparency = 1 - s
end

-- Glavni broj i stotinke su odvojeni i imaju stalno mesto, da se ništa ne pomera dok stotinke lete.
local function pisiVreme(n: Natpis, ostalo: number)
	local cele = math.floor(ostalo)
	local t = L.vreme(cele)
	if n.vreme.Text ~= t then
		n.vreme.Text = t
		local desno = if #t <= 4 then 0.61 elseif #t == 5 then 0.66 else 0.71
		n.vreme.TextXAlignment = Enum.TextXAlignment.Right
		n.vreme.Size = UDim2.fromScale(desno, 1)
		n.stotinke.Position = UDim2.fromScale(desno + 0.005, 0.32)
	end
	n.stotinke.Text = string.format(".%02d", math.floor((ostalo - cele) * 100))
end

-- Jedna reč ili ime na sredini, bez stotinki.
local function pisiTekst(n: Natpis, tekst: string, b: Color3)
	n.vreme.Text = tekst
	n.vreme.TextColor3 = b
	n.vreme.TextXAlignment = Enum.TextXAlignment.Center
	n.vreme.Size = UDim2.fromScale(1, 1)
	n.stotinke.Visible = false
	n.sat.Rotation = 0
end

local function ukloni(izvor: Model)
	local c = crtezi[izvor]
	if c then
		c.model:Destroy()
		crtezi[izvor] = nil
	end
end

-- Bina_N -> id jele koja je tu već pala, da ne pada ponovo kad se model menja (prost -> pun)
local pale: { [Model]: string } = {}

local function nacrtaj(t: Tacka, pun: boolean)
	local kljuc = t.jela .. "|" .. (t.ceka or "") .. (if pun then "|pun" else "|prost")
	local c = crtezi[t.izvor]
	if c and c.kljuc == kljuc then
		return
	end
	ukloni(t.izvor)
	local o = t.opis
	local m = if pun then MJ.napravi(o.biom, o.nivo, rast(t.ceka ~= nil)) else prostaJela(o, t.ceka ~= nil)
	m.Name = "JelaNaPlacu"
	m:ScaleTo(m:GetScale() * K.JELA_SKALA)
	-- lice jele na istu stranu kao sidro, tj. ka sredini placa (modeli gledaju JELA_OKRET u stranu)
	local cf = t.sidro.CFrame * CFrame.Angles(0, math.rad(180 + FX.JELA_OKRET), 0)
	m:PivotTo(cf)
	m.Parent = folder
	local novi: Crtez = { kljuc = kljuc, model = m, cf = cf, ukupno = 1, d = t.d }
	if t.ceka then
		if pun then
			local pada = t.mojPlac and pale[t.izvor] ~= t.ceka
			pale[t.izvor] = t.ceka
			novi.mamac = BinaMamac.napravi(m, o, tonumber(string.sub(t.izvor.Name, 6)) or 1, visina(o, true), pada)
		elseif t.mojPlac and pale[t.izvor] ~= t.ceka then
			-- pravi model stiže za tren i pada odozgo; do tada mesto ostaje prazno
			m:PivotTo(cf + Vector3.new(0, 200, 0))
		end
	elseif pun and not t.izvor:GetAttribute("TD_Otvara") then
		napraviNatpis(novi, o)
	end
	crtezi[t.izvor] = novi
end

local function osveziNatpis(t: Tacka, c: Crtez)
	local n = c.deo
	if not n then
		return
	end
	local o = t.opis
	n.sreca.Text = if o.sreca then "Lucky" else ""
	n.nivo.Text = UIFormat.zvezdice(o.nivo)
	local kraj = t.izvor:GetAttribute("TD_Kraj")
	local ime = t.izvor:GetAttribute("TD_Ime")
	local prosli = c.kraj
	c.kraj = nil
	c.d = t.d
	if type(kraj) == "number" then
		local ostalo = kraj - workspace:GetServerTimeNow()
		if ostalo > 0 then
			c.kraj = kraj
			if prosli ~= kraj then
				local pocetak = t.izvor:GetAttribute("TD_Pocetak")
				c.ukupno = if type(pocetak) == "number" then math.max(1, kraj - pocetak) else L.trajanje(o.nivo, false)
				n.vreme.TextColor3 = Color3.fromRGB(255, 250, 240)
				n.stotinke.Visible = true
				pisiVreme(n, ostalo)
			end
			n.cilj = math.clamp(1 - ostalo / c.ukupno, 0, 1)
			n.gotovo = false
		else
			n.cilj, n.gotovo = 1, true
			pisiTekst(n, "Ready!", Color3.fromRGB(255, 243, 207))
			n.nivo.TextColor3 = Color3.fromRGB(255, 243, 207)
		end
	elseif type(ime) == "string" then
		local ok = t.izvor:GetAttribute("TD_Potvrdio") == true
		pisiTekst(n, ime .. (if ok then ": ready" else ""), if ok then Stil.BOJE.keep else Stil.BOJE.tekst)
	else
		pisiTekst(n, "", Stil.BOJE.tekst)
	end
end

local function gotova(m: Model): boolean
	local kraj = m:GetAttribute("TD_Kraj")
	return type(kraj) == "number" and workspace:GetServerTimeNow() >= kraj
end

local function osveziSvetlo(c: Crtez, o: L.OpisJele, da: boolean)
	if da and not c.svetlo then
		local s = Instance.new("PointLight")
		s.Color = boja(FX.BOJA_BIOMA[o.biom])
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
		novi.Style = Enum.ProximityPromptStyle.Custom -- izgled: UI/Prompti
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
			local predmet = "Your tree"
			if stanje == "Prazno" then
				akcija, predmet = "Merge", "Empty stump"
			elseif gotova(m) then
				akcija = "Take"
			elseif stanje == "Raste" then
				akcija = "Speed up"
				local kraj = m:GetAttribute("TD_Kraj")
				local cena = if type(kraj) == "number" then L.cena(kraj - workspace:GetServerTimeNow()) else 0
				predmet = if cena == 1 then "1 coin" else cena .. " coins"
				if m:GetAttribute("TD_Skraceno") == true then
					akcija, predmet = "Look", "Your tree"
				end
			end
			dugme(m.PrimaryPart :: BasePart, akcija, predmet, function()
				akcije.mesto(n)
			end)
		end
	end
	local naBini = false
	for i = 1, #K.BINA_JELE do
		local m = f:FindFirstChild("Bina_" .. i)
		if m and m:IsA("Model") and m.PrimaryPart then
			local id = m:GetAttribute("TD_JelaId")
			local o = if id and not m:GetAttribute("TD_Otvara") then L.izTeksta(m:GetAttribute("TD_Jela")) else nil
			naBini = naBini or o ~= nil
			local ime = if o then (KO.IME_JELE[o.biom] or "Cursed tree") .. "  " .. UIFormat.zvezdice(o.nivo) else ""
			dugme(m.PrimaryPart :: BasePart, if o then "Open" else nil, ime, function()
				local sada = m:GetAttribute("TD_JelaId")
				if type(sada) == "string" then
					akcije.otvori(sada)
				end
			end)
		end
	end
	local bina, ogledalo, polica = deoU(f, "Bina"), deoU(f, "Ogledalo"), deoU(f, "Polica")
	if bina then
		dugme(bina, if naBini then nil else "Open trees", "", akcije.bina)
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
		local mojPlac = plac:GetAttribute("TD_Vlasnik") == LP.UserId
		for _, m in f:GetChildren() do
			local jela = m:GetAttribute("TD_Jela")
			local sidro = if m:IsA("Model") then m.PrimaryPart else nil
			local opis = if jela then L.izTeksta(jela) else nil
			if m:IsA("Model") and sidro and opis then
				local d = (sidro.Position - kamera).Magnitude
				if d <= DOMET then
					local id = m:GetAttribute("TD_JelaId")
					local ceka = if type(id) == "string" and not m:GetAttribute("TD_Otvara") then id else nil
					table.insert(tacke, { izvor = m, sidro = sidro, jela = jela :: string, opis = opis, d = d, ceka = ceka, mojPlac = mojPlac })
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
		cc.d = t.d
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
			pale[izvor] = nil
		end
	end
end

-- Stotinke teku, a sat se blago zatrese tačno kad se sekunda promeni.
local TRZAJ_S, TRZAJ_UGAO = 0.35, 3
local osmina = 0
local function otkucaj(dt: number)
	local sada = workspace:GetServerTimeNow()
	local daleki = math.floor(sada * 8) ~= osmina
	osmina = math.floor(sada * 8)
	for _, c in crtezi do
		local n, kraj = c.deo, c.kraj
		if n then
			crtajMesec(n, dt)
		end
		if not n or not kraj or (c.d > STOTINKE_GLATKO and not daleki) then
			continue
		end
		local ostalo = math.max(0, kraj - sada)
		pisiVreme(n, ostalo)
		local f = 1 - ostalo % 1
		n.sat.Rotation = if f < TRZAJ_S then math.sin(f / TRZAJ_S * math.pi * 4) * TRZAJ_UGAO * (1 - f / TRZAJ_S) else 0
	end
end

-- Jele na bini: mame dok čekaju, a dok ih vlasnik otvara tresu se sve jače.
local pocetakTresa: { [Model]: number } = {}
local function tresi(dt: number)
	otkucaj(dt)
	for izvor, c in crtezi do
		if c.mamac then
			-- jele padnu tek kad igrač zaista stoji na placu i gleda
			if not c.mamac.pao and (RK.uRundi() or LP:GetAttribute("TD_Uhvacen") == true) then
				BinaMamac.odlozi(c.mamac)
			end
			-- od tela igrača, ne od kamere: u trećem licu kamera je daleko iza
			local telo = LP.Character and LP.Character.PrimaryPart
			local daljina = if telo then (telo.Position - c.cf.Position).Magnitude else c.d
			BinaMamac.kadar(c.mamac, c.d < MAMAC_DOMET, daljina)
			continue
		end
		if string.sub(izvor.Name, 1, 5) ~= "Bina_" or not izvor:GetAttribute("TD_Otvara") then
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
