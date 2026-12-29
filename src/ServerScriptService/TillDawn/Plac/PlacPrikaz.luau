--!strict
--[[
	PLAC PRIKAZ  (ModuleScript "PlacPrikaz" u ServerScriptService.TillDawn.Plac) — izgled placa skrivalice, samo server

	Pravi čvrste delove placa i piše atribute; jele, tajmere i dugmad crta svaki klijent sam (PlacSvet).
	  PlacPrikaz.novi(plac, naTlu)               zove Plac kad napravi parcelu; naTlu(x, z) -> CFrame na tlu (okrenut kao plac)
	  PlacPrikaz.osvezi(plac, ime, profil)       plac ima vlasnika: stepen, mesta, bina, koliba (menja samo razliku)
	  PlacPrikaz.oslobodi(plac)                  prazna parcela sa tablom "FREE GROVE"
	  PlacPrikaz.postaviDrug(plac, i, opis?, ime, potvrdio)     i = 1 vlasnik, 2 gost
	  PlacPrikaz.postaviBinu(plac, { [1..3] = { id, jela, otvara } })     jele koje čekaju ili se otvaraju

	U plac modelu:
	  Skriv/Mesto_1..10   Model, PrimaryPart "Sidro" (nevidljiv, tamo gde stoji jela). Atributi:
	                      TD_Mesto, TD_Stanje "Prazno" | "Raste" | "Zakljucano", TD_Jela (SpajanjeLogika.uTekst),
	                      TD_Pocetak, TD_Kraj (unix s; kraj = kad je gotovo)
	  Skriv/Drug_1, Drug_2   isto, TD_Jela, TD_Ime, TD_Potvrdio
	  Skriv/Bina_1..3        "Sidro" sa TD_Jela i TD_JelaId (jela iz ranca), TD_Otvara = true dok se otvara
	  Skriv/Ogledalo, Polica, Bina   nevidljiva sidra za dugmad
	Atribut placa: TD_Stepen (0 = slobodan).

	Modeli (nit za dizajn) idu u ServerStorage.TillDawn.Plac.Modeli: Plac_Stepen_1..4, Plac_Panj, Plac_Panj_Kamen, Plac_Zakljucano,
	Plac_Bina, Plac_Koliba, Plac_Sto_Ogledalo, Plac_Panj_Drug, Plac_Slobodan. Dok ih nema, prave se prosti delovi.
	Pivot: centar na tlu, napred -Z. Sudar uvek prave nevidljivi delovi (SUDAR), modeli ga nemaju. Tekst se piše na delove Tabla_Ime i Tabla_Cilj (prednja strana).
]]

local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")

local TD = RS:WaitForChild("TillDawn")
local Tipovi = require(TD:WaitForChild("Osnova"):WaitForChild("Tipovi"))
local K = require(TD:WaitForChild("Plac"):WaitForChild("KonfigPlaca"))
local KS = require(TD:WaitForChild("Plac"):WaitForChild("KonfigSpajanja"))
local L = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))

type NaTlu = (number, number) -> CFrame
type Stanje = {
	naTlu: NaTlu,
	folder: Folder, -- sve što pravi ovaj modul
	stepen: number, -- -1 = ništa nije napravljeno, 0 = slobodan plac
	vrste: { [number]: string }, -- mesto -> koji je model postavljen
}

local M = {}
local stanja: { [Model]: Stanje } = {}

local DRVO = Color3.fromRGB(92, 64, 44)
local SVETLO_DRVO = Color3.fromRGB(150, 110, 72)
local KAMEN = Color3.fromRGB(110, 110, 112)
local SNEG = Color3.fromRGB(235, 240, 248)
local TOPLO = Color3.fromRGB(255, 180, 110)

------------------------------------------------------------------ delovi

local function deo(m: Instance, ime: string, vel: Vector3, cf: CFrame, boja: Color3, mat: Enum.Material, sudar: boolean?): Part
	local p = Instance.new("Part")
	p.Name = ime
	p.Size = vel
	p.CFrame = cf
	p.Color = boja
	p.Material = mat
	p.Anchored = true
	p.CanCollide = sudar == true
	p.CanQuery = sudar == true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

-- uspravan valjak: visina v, prečnik d, dno na cf
local function valjak(m: Instance, ime: string, d: number, v: number, cf: CFrame, boja: Color3, mat: Enum.Material, sudar: boolean?): Part
	local p = deo(m, ime, Vector3.new(v, d, d), cf * CFrame.new(0, v / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), boja, mat, sudar)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sidro(m: Instance, ime: string, cf: CFrame): Part
	local p = deo(m, ime, Vector3.new(0.4, 0.4, 0.4), cf, Color3.new(), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local function pisi(m: Instance, tabla: string, tekst: string)
	-- u uvezenim modelima deo se zove "<Model>__Tabla_Ime"
	local p: BasePart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == tabla or string.sub(d.Name, -#tabla - 2) == "__" .. tabla) then
			p = d
			break
		end
	end
	if not p then
		return
	end
	local g = p:FindFirstChild("Tekst") :: SurfaceGui?
	if not g then
		local novi = Instance.new("SurfaceGui")
		novi.Name = "Tekst"
		novi.Face = Enum.NormalId.Front
		novi.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		novi.PixelsPerStud = 40
		novi.LightInfluence = 0.4
		novi.MaxDistance = 90
		local t = Instance.new("TextLabel")
		t.Name = "T"
		t.Size = UDim2.fromScale(0.94, 0.9)
		t.Position = UDim2.fromScale(0.03, 0.05)
		t.BackgroundTransparency = 1
		t.FontFace = Font.new("rbxasset://fonts/families/Fondamento.json")
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 238, 205)
		t.Parent = novi
		novi.Parent = p
		g = novi
	end
	((g :: SurfaceGui):FindFirstChild("T") :: TextLabel).Text = tekst
end

------------------------------------------------------------------ prosti modeli, dok nema pravih

local function tabla(m: Instance, ime: string, tekst: string, cf: CFrame, sirina: number, visina: number)
	for _, s in { -1, 1 } do
		deo(m, "Noga", Vector3.new(0.3, 3.4, 0.3), cf * CFrame.new(s * (sirina / 2 - 0.4), 1.7, 0.2), DRVO, Enum.Material.Wood)
	end
	deo(m, ime, Vector3.new(sirina, visina, 0.25), cf * CFrame.new(0, 3, 0), SVETLO_DRVO, Enum.Material.WoodPlanks)
	pisi(m, ime, tekst)
end

local function ograda(m: Instance, cf: CFrame)
	local r = K.VELICINA / 2 - 0.5
	local bocna = r - 7
	for _, z in { { 0, r, r * 2, 0 }, { r, 0, r * 2, 90 }, { -r, 0, r * 2, 90 }, { -7 - bocna / 2, -r, bocna, 0 }, { 7 + bocna / 2, -r, bocna, 0 } } do
		local o = cf * CFrame.new(z[1], 0, z[2]) * CFrame.Angles(0, math.rad(z[4]), 0)
		for _, y in { 1.2, 2.6 } do
			deo(m, "Letva", Vector3.new(z[3], 0.35, 0.3), o * CFrame.new(0, y, 0), DRVO, Enum.Material.Wood)
		end
	end
end

local function lampion(m: Instance, cf: CFrame, svetli: boolean)
	deo(m, "Stub", Vector3.new(0.35, 5, 0.35), cf * CFrame.new(0, 2.5, 0), DRVO, Enum.Material.Wood)
	local f = deo(m, "Lampion", Vector3.new(0.8, 1, 0.8), cf * CFrame.new(0, 5.4, 0), TOPLO, Enum.Material.Neon)
	if svetli then
		local s = Instance.new("PointLight")
		s.Range = 22
		s.Brightness = 1.1
		s.Color = TOPLO
		s.Shadows = false
		s.Parent = f
	end
end

local PROSTI: { [string]: (Instance, CFrame) -> () } = {
	Plac_Stepen_1 = function(m, cf)
		ograda(m, cf)
		for _, s in { -1, 1 } do
			deo(m, "Stub", Vector3.new(0.8, 10, 0.8), cf * CFrame.new(s * 7, 5, -29.5), DRVO, Enum.Material.Wood, true)
		end
		deo(m, "Greda", Vector3.new(16, 0.8, 0.8), cf * CFrame.new(0, 9.8, -29.5), DRVO, Enum.Material.Wood)
		deo(m, "Tabla_Ime", Vector3.new(9, 1.8, 0.3), cf * CFrame.new(0, 8.2, -29.7), SVETLO_DRVO, Enum.Material.WoodPlanks)
	end,
	Plac_Stepen_2 = function(m, cf)
		deo(m, "Staza", Vector3.new(5, 0.2, 22), cf * CFrame.new(0, 0.05, -18), SVETLO_DRVO, Enum.Material.WoodPlanks)
		lampion(m, cf * CFrame.new(5.6, 0, -28), true)
		lampion(m, cf * CFrame.new(-5.6, 0, -28), true)
	end,
	Plac_Stepen_3 = function(m, cf)
		for _, x in { -15, 15 } do
			lampion(m, cf * CFrame.new(x, 0, 3), false)
		end
	end,
	Plac_Stepen_4 = function(m, cf)
		for _, xz in { { -15, -19 }, { 15, -19 } } do
			lampion(m, cf * CFrame.new(xz[1], 0, xz[2]), false)
		end
	end,
	Plac_Panj = function(m, cf)
		valjak(m, "Panj", 3.6, K.VISINA_PANJ, cf, DRVO, Enum.Material.Wood, true)
	end,
	Plac_Panj_Kamen = function(m, cf)
		valjak(m, "Kamen", 5.2, 0.4, cf, KAMEN, Enum.Material.Cobblestone)
	end,
	Plac_Zakljucano = function(m, cf)
		valjak(m, "Sneg", 4.8, 1, cf, SNEG, Enum.Material.Snow, true)
		tabla(m, "Tabla_Cilj", "", cf * CFrame.new(0, 0, -2.4), 5.6, 2)
	end,
	Plac_Bina = function(m, cf)
		valjak(m, "Bina", K.BINA.r * 2, K.VISINA_BINA, cf, SVETLO_DRVO, Enum.Material.WoodPlanks, true)
		deo(m, "Stepenik", Vector3.new(5, 0.45, 2), cf * CFrame.new(0, 0.22, -7.6), DRVO, Enum.Material.WoodPlanks, true)
	end,
	Plac_Koliba = function(m, cf)
		deo(m, "Pod", Vector3.new(13, 0.3, 7), cf * CFrame.new(0, 0.15, 0), SVETLO_DRVO, Enum.Material.WoodPlanks, true)
		deo(m, "Zadnji", Vector3.new(13, 7, 0.6), cf * CFrame.new(0, 3.5, 3.4), DRVO, Enum.Material.Wood, true)
		for _, s in { -1, 1 } do
			deo(m, "Bocni", Vector3.new(0.6, 7, 4), cf * CFrame.new(s * 6.4, 3.5, 1.6), DRVO, Enum.Material.Wood, true)
		end
		deo(m, "Krov", Vector3.new(14.5, 0.6, 8.5), cf * CFrame.new(0, 7.4, 0), SNEG, Enum.Material.Snow, true)
		deo(m, "Ogledalo", Vector3.new(3, 5, 0.2), cf * CFrame.new(3.2, 3.4, 3), Color3.fromRGB(180, 200, 215), Enum.Material.Glass)
		deo(m, "Polica", Vector3.new(4.4, 0.3, 1), cf * CFrame.new(-3.2, 3, 2.6), SVETLO_DRVO, Enum.Material.WoodPlanks)
	end,
	Plac_Sto_Ogledalo = function(m, cf)
		deo(m, "Ogledalo", Vector3.new(3, 5, 0.2), cf * CFrame.new(3.2, 2.8, 1), Color3.fromRGB(180, 200, 215), Enum.Material.Glass)
		deo(m, "Sto", Vector3.new(4.6, 1.5, 1.8), cf * CFrame.new(-3.2, 0.75, 1), SVETLO_DRVO, Enum.Material.WoodPlanks, true)
	end,
	Plac_Panj_Drug = function(m, cf)
		valjak(m, "Panj", 2.8, K.VISINA_PANJ_DRUG, cf, DRVO, Enum.Material.Wood, true)
	end,
	Plac_Slobodan = function(m, cf)
		ograda(m, cf)
		tabla(m, "Tabla", "FREE GROVE", cf * CFrame.new(0, 0, -26), 5.5, 2)
	end,
}

------------------------------------------------------------------ sudar: nevidljivi delovi, isti za proste i prave modele
-- Pravi modeli su spojeni u velike mreže, pa bi njihov sudar zatvorio ceo plac. Mere: nit za dizajn (izvoz plac_v2).

local function blok(m: Instance, vel: Vector3, cf: CFrame, mat: Enum.Material?): Part
	local p = deo(m, "Sudar", vel, cf, DRVO, mat or Enum.Material.Wood, true)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

local function krug(m: Instance, r: number, v: number, cf: CFrame, mat: Enum.Material?)
	local p = blok(m, Vector3.new(v, r * 2, r * 2), cf * CFrame.new(0, v / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), mat)
	p.Shape = Enum.PartType.Cylinder
end

-- Ograda na ±30, otvor napred |x| < 7. Zid je visok kao ograda (gornja letva ~2,8), pa se preskače običnim skokom (7,2).
local function sudarOgrade(m: Instance, cf: CFrame)
	local r, otvor, v = K.VELICINA / 2, 7, 3
	local bocna = r - otvor
	local zidovi = {
		blok(m, Vector3.new(r * 2, v, 0.6), cf * CFrame.new(0, v / 2, r)),
		blok(m, Vector3.new(0.6, v, r * 2), cf * CFrame.new(r, v / 2, 0)),
		blok(m, Vector3.new(0.6, v, r * 2), cf * CFrame.new(-r, v / 2, 0)),
		blok(m, Vector3.new(bocna, v, 0.6), cf * CFrame.new(otvor + bocna / 2, v / 2, -r)),
		blok(m, Vector3.new(bocna, v, 0.6), cf * CFrame.new(-otvor - bocna / 2, v / 2, -r)),
	}
	for _, z in zidovi do
		z.CanQuery = false
	end
end

local function sudarStubova(m: Instance, cf: CFrame, z: number)
	for _, x in { -15, 15 } do
		krug(m, 0.4, 6, cf * CFrame.new(x, 0, z))
	end
end

local SUDAR: { [string]: (Instance, CFrame) -> () } = {
	Plac_Stepen_1 = function(m, cf)
		sudarOgrade(m, cf)
		for _, x in { -7, 7 } do
			krug(m, 0.5, 10.5, cf * CFrame.new(x, 0, -30))
		end
	end,
	Plac_Stepen_3 = function(m, cf)
		krug(m, 7.8, K.VISINA_BINA, cf * CFrame.new(K.BINA.x, 0, K.BINA.z), Enum.Material.Cobblestone)
		sudarStubova(m, cf, 4)
	end,
	Plac_Stepen_4 = function(m, cf)
		sudarStubova(m, cf, -19)
		blok(m, Vector3.new(5, 1.6, 1.6), cf * CFrame.new(-15.6, 0.8, -24.3)) -- klupa
		krug(m, 1.4, 4, cf * CFrame.new(-24.6, 0, -23.6), Enum.Material.Snow) -- sneško
	end,
	Plac_Panj = function(m, cf)
		krug(m, 1.95, K.VISINA_PANJ, cf)
	end,
	Plac_Panj_Drug = function(m, cf)
		krug(m, 1.5, K.VISINA_PANJ_DRUG, cf)
	end,
	Plac_Zakljucano = function(m, cf)
		krug(m, 2.3, 2.2, cf, Enum.Material.Snow)
		blok(m, Vector3.new(4.8, 3.2, 0.3), cf * CFrame.new(0, 1.6, -2.7))
	end,
	Plac_Bina = function(m, cf)
		krug(m, K.BINA.r, K.VISINA_BINA, cf)
		blok(m, Vector3.new(5.2, 0.42, 1.4), cf * CFrame.new(0, 0.21, -K.BINA.r - 0.5))
	end,
	Plac_Koliba = function(m, cf)
		blok(m, Vector3.new(13.6, 0.62, 7.5), cf * CFrame.new(0, 0.31, 0))
		blok(m, Vector3.new(5.4, 0.37, 1), cf * CFrame.new(0, 0.185, -4.35))
		blok(m, Vector3.new(13.6, 7.5, 0.85), cf * CFrame.new(0, 3.75, 3.4))
		for _, x in { -6.6, 6.6 } do
			blok(m, Vector3.new(0.85, 7.5, 7), cf * CFrame.new(x, 3.75, 0.6))
			krug(m, 0.4, 7.5, cf * CFrame.new(x, 0, -3.45))
		end
	end,
	Plac_Sto_Ogledalo = function(m, cf)
		blok(m, Vector3.new(10.6, 5, 1.8), cf * CFrame.new(-0.2, 2.5, 0.3))
	end,
	Plac_Slobodan = function(m, cf)
		sudarOgrade(m, cf)
		blok(m, Vector3.new(5.5, 4.5, 0.4), cf * CFrame.new(0, 2.25, -26))
	end,
}

local function postavi(roditelj: Instance, ime: string, cf: CFrame, novoIme: string?): Model
	local td = SS:FindFirstChild("TillDawn")
	local plac = td and td:FindFirstChild("Plac")
	local modeli = plac and plac:FindFirstChild("Modeli")
	local s = modeli and modeli:FindFirstChild(ime)
	local m: Model
	if s and s:IsA("Model") then
		m = s:Clone()
		m:PivotTo(cf)
	else
		m = Instance.new("Model")
		m:SetAttribute("TD_Privremeno", true)
		PROSTI[ime](m, cf)
		m.WorldPivot = cf
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	local sudar = SUDAR[ime]
	if sudar then
		sudar(m, cf)
	end
	m.Name = novoIme or ime
	m.Parent = roditelj
	return m
end

------------------------------------------------------------------ parcela

function M.novi(plac: Model, naTlu: NaTlu)
	local f = Instance.new("Folder")
	f.Name = "Skriv"
	f.Parent = plac
	stanja[plac] = { naTlu = naTlu, folder = f, stepen = -1, vrste = {} }
	M.oslobodi(plac)
end

function M.oslobodi(plac: Model)
	local s = stanja[plac]
	if not s or s.stepen == 0 then
		return
	end
	s.folder:ClearAllChildren()
	table.clear(s.vrste)
	s.stepen = 0
	plac:SetAttribute("TD_Stepen", 0)
	postavi(s.folder, "Plac_Slobodan", s.naTlu(0, 0))
end

-- Sidro na kome stoji jela, sa atributima koje čita klijent.
local function sidroModel(f: Instance, ime: string, cf: CFrame, visina: number): Model
	local m = Instance.new("Model")
	m.Name = ime
	m.PrimaryPart = sidro(m, "Sidro", cf * CFrame.new(0, visina, 0))
	-- ceo model mora da stigne odjednom (StreamingEnabled), da klijent ne čita pola
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.Parent = f
	return m
end

local function osveziMesto(s: Stanje, profil: Tipovi.Profil, n: number, stepen: number)
	local f = s.folder
	local ime = "Mesto_" .. n
	local otkljucano = n <= profil.brojMesta
	local vrsta = if not otkljucano then "Zakljucano" elseif stepen >= 2 then "Panj_Kamen" else "Panj"
	local m = f:FindFirstChild(ime) :: Model?
	if s.vrste[n] ~= vrsta or not m then
		if m then
			m:Destroy()
		end
		local x = K.SLOTOVI[n]
		local cf = s.naTlu(x[1], x[2]) * CFrame.Angles(0, math.rad(x[3]), 0)
		local novi = sidroModel(f, ime, cf, K.VISINA_PANJ)
		novi:SetAttribute("TD_Mesto", n)
		if otkljucano then
			postavi(novi, "Plac_Panj", cf)
			if vrsta == "Panj_Kamen" then
				postavi(novi, "Plac_Panj_Kamen", cf)
			end
		else
			postavi(novi, "Plac_Zakljucano", cf)
		end
		s.vrste[n] = vrsta
		m = novi
	end
	local mm = m :: Model
	if not otkljucano then
		local ima, treba = L.napredak(profil.statistika, n)
		mm:SetAttribute("TD_Stanje", "Zakljucano")
		-- ciljevi se otvaraju redom: ispunjen cilj čeka prethodno mesto
		-- pravi model već ima natpis LOCKED na svojoj tablici
		local model = mm:FindFirstChild("Plac_Zakljucano")
		local zaglavlje = if model and model:GetAttribute("TD_Privremeno") then "LOCKED\n" else ""
		pisi(mm, "Tabla_Cilj", zaglavlje .. ("%s\n%s"):format(KS.CILJEVI[n].tekst, if ima >= treba then `Done! Unlock spot {n - 1} first` else `{ima} / {treba}`))
		return
	end
	local mesto = profil.mesta[tostring(n)]
	mm:SetAttribute("TD_Pocetak", if mesto then mesto.pocetak else nil)
	mm:SetAttribute("TD_Kraj", if mesto then mesto.kraj else nil)
	mm:SetAttribute("TD_Skraceno", if mesto then mesto.skraceno else nil)
	mm:SetAttribute("TD_Jela", if mesto then L.uTekst(L.nova(mesto.jele, mesto.drug)) else nil)
	mm:SetAttribute("TD_Stanje", if mesto then "Raste" else "Prazno")
end

function M.osvezi(plac: Model, ime: string, profil: Tipovi.Profil)
	local s = stanja[plac]
	if not s then
		return
	end
	local f = s.folder
	local stepen = L.stepen(profil.brojMesta)
	if s.stepen <= 0 then
		f:ClearAllChildren()
		table.clear(s.vrste)
		s.stepen = 0
		local bina = s.naTlu(K.BINA.x, K.BINA.z)
		postavi(f, "Plac_Bina", bina)
		sidro(f, "Bina", bina * CFrame.new(0, K.VISINA_BINA + 1, -4))
		for i, x in K.BINA_JELE do
			sidroModel(f, "Bina_" .. i, bina * CFrame.new(x, 0, K.BINA_JELE_Z), K.VISINA_BINA_JELE)
		end
		for i, xz in K.PANJEVI_DRUG do
			local cf = s.naTlu(xz[1], xz[2]) * CFrame.Angles(0, math.pi, 0) -- lice ka sredini placa
			postavi(sidroModel(f, "Drug_" .. i, cf, K.VISINA_PANJ_DRUG), "Plac_Panj_Drug", cf)
		end
		sidro(f, "Ogledalo", s.naTlu(K.OGLEDALO.x, K.OGLEDALO.z) * CFrame.new(0, 3, 0))
		sidro(f, "Polica", s.naTlu(K.POLICA.x, K.POLICA.z) * CFrame.new(0, 3, 0))
	end
	if stepen ~= s.stepen then
		-- svaki stepen dodaje na prethodni
		for i = s.stepen + 1, stepen do
			postavi(f, "Plac_Stepen_" .. i, s.naTlu(0, 0))
		end
		local koliba = if stepen >= K.KOLIBA_OD then "Plac_Koliba" else "Plac_Sto_Ogledalo"
		if not f:FindFirstChild(koliba) then
			local staro = f:FindFirstChild("Plac_Sto_Ogledalo")
			if staro then
				staro:Destroy()
			end
			postavi(f, koliba, s.naTlu(K.KOLIBA.x, K.KOLIBA.z))
		end
		s.stepen = stepen
		plac:SetAttribute("TD_Stepen", stepen)
		pisi(f, "Tabla_Ime", string.upper(ime) .. "'S GROVE")
	end
	for n = 1, #K.SLOTOVI do
		osveziMesto(s, profil, n, stepen)
	end
end

------------------------------------------------------------------ spajanje sa drugom i bina

function M.postaviDrug(plac: Model, i: number, opis: L.OpisJele?, ime: string?, potvrdio: boolean)
	local s = stanja[plac]
	local m = s and s.folder:FindFirstChild("Drug_" .. i)
	if m then
		m:SetAttribute("TD_Jela", if opis then L.uTekst(opis) else nil)
		m:SetAttribute("TD_Ime", ime)
		m:SetAttribute("TD_Potvrdio", potvrdio)
	end
end

export type NaBini = { id: string, jela: L.OpisJele, otvara: boolean }
function M.postaviBinu(plac: Model, jele: { [number]: NaBini })
	local s = stanja[plac]
	if not s then
		return
	end
	for i = 1, #K.BINA_JELE do
		local m = s.folder:FindFirstChild("Bina_" .. i)
		local j = jele[i]
		if m then
			m:SetAttribute("TD_Otvara", if j and j.otvara then true else nil)
			m:SetAttribute("TD_JelaId", if j then j.id else nil)
			m:SetAttribute("TD_Jela", if j then L.uTekst(j.jela) else nil)
		end
	end
end

return M
