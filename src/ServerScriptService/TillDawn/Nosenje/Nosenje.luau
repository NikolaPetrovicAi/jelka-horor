--!strict
--[[
	NOŠENJE  (ModuleScript "Nosenje" u ServerScriptService.TillDawn.Nosenje) — nit T5, samo server

	Podigni / nosi obema rukama / spusti / posadi jelu, brzina i buka po retkosti, fenjer (u ruci ili
	na pojasu dok nosiš), čučanje, nošenje u dvoje, ispuštanje pri hvatanju. Ugovor: docs/API_UGOVOR.md.

	API:
	  Nosenje.pokreni()                          -- zove Pokreni.server.luau (bezbedno više puta)
	  Nosenje.nosi(igrac) -> Model?              -- jela koju igrač nosi (sam, kao glavni ili kao pomagač)
	  Nosenje.nosioci(jela) -> { Player }        -- glavni nosač prvi, pa pomagač
	  Nosenje.glavniNosac(jela) -> Player?
	  Nosenje.ispusti(igrac, razlog)             -- "Spustio" | "Uhvacen" | "Izasao" | "Zora"
	  Nosenje.buka(igrac) -> 0..1                -- koraci + jela + čučanje (T10 The Listener)
	  Nosenje.fenjer(igrac) -> 0..1              -- jačina fenjera (0 = ugašen)
	Signali (Osnova.Signal):
	  Nosenje.Podignuta(igrac, jela, vrstaId)    -- T10 budi čuvara ako KonfigJela.budiCuvara(vrstaId)
	  Nosenje.Ispustena(igrac, jela, razlog)
	  Nosenje.Preuzeta(novi, jela, stari)        -- nosača uhvatili, pomagač nastavlja (čuvar sada juri novog)
	  Nosenje.Posadjena(igrac, jelaUGaju, slot)

	Šta se dešava pri ispuštanju:
	  "Spustio"  jela ostaje na tlu ispred igrača (i pomagač pusti).
	  "Uhvacen"/"Izasao"  ako je pomagač blizu, on preuzme jelu; inače se jela gubi:
	                      JeleSuma.vrati(jela) (T6) ili, dok T6 ne postoji, ostaje na tlu.
	  "Zora"     jela ostaje na tlu (T6/T11 odlučuju šta dalje).
	  Pomagač koji traži Spusti samo pusti; glavni nosač nastavlja sam.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local KonfigCiklusa = require(Osnova:WaitForChild("KonfigCiklusa"))
local Provera = require(Osnova:WaitForChild("Provera"))
local Signal = require(Osnova:WaitForChild("Signal"))
local Deljeno = TD:WaitForChild("Nosenje")
local K = require(Deljeno:WaitForChild("KonfigNosenja"))
local L = require(Deljeno:WaitForChild("NosenjeLogika"))

local SSS_TD = SSS:WaitForChild("TillDawn")
local OsnovaServer = SSS_TD:WaitForChild("Osnova")
local RemotesServer = require(OsnovaServer:WaitForChild("RemotesServer"))
local Profili = require(OsnovaServer:WaitForChild("Profili")) :: any

export type Razlog = "Spustio" | "Uhvacen" | "Izasao" | "Zora"

local Nosenje = {}
Nosenje.Podignuta = Signal.novi()
Nosenje.Ispustena = Signal.novi()
Nosenje.Preuzeta = Signal.novi()
Nosenje.Posadjena = Signal.novi()

local IME_FOLDERA_JELA = "TillDawn_Jele" -- T6: workspace.TillDawn_Jele
local RAZLOZI = { "Spustio", "Uhvacen", "Izasao", "Zora" }

------------------------------------------------------------------ teme drugih niti (opcione)
-- Tuđa tema možda još ne postoji: tražimo je bez čekanja i preskačemo ako je nema.
local function tema(ime: string): any
	local folder = SSS_TD:FindFirstChild(ime)
	local modul = folder and folder:FindFirstChild(ime)
	if modul and modul:IsA("ModuleScript") then
		local ok, m = pcall(require, modul)
		if ok then
			return m
		end
		warn("[TillDawn Nosenje] ne mogu da učitam " .. ime .. ": " .. tostring(m))
	end
	return nil
end

local function jeDan(): boolean
	local Ciklus: any = tema("Ciklus")
	local f = Ciklus and Ciklus.jeDan
	if type(f) == "function" then
		return f() == true
	end
	return TD:GetAttribute("Faza") ~= "Noc"
end

------------------------------------------------------------------ stanje
type Nosena = {
	jela: Model,
	vrstaId: string,
	nosac: Player,
	pomagac: Player?,
	glavni: BasePart, -- deo za koji je zavaren lik
	weld: Weld,
	veze: { Instance }, -- naši WeldConstraint-i između delova jele
	stari: { [BasePart]: { Anchored: boolean, CanCollide: boolean, Massless: boolean } },
	pomagacDalekoOd: number?,
}

local nosene: { [Model]: Nosena } = {}
local poIgracu: { [Player]: Nosena } = {} -- i nosač i pomagač

local function koren(igrac: Player): BasePart?
	local lik = igrac.Character
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoid(igrac: Player): Humanoid?
	local lik = igrac.Character
	return lik and lik:FindFirstChildOfClass("Humanoid")
end

local function ziv(igrac: Player): boolean
	local h = humanoid(igrac)
	return h ~= nil and h.Health > 0 and koren(igrac) ~= nil
end

local function cuci(igrac: Player): boolean
	return igrac:GetAttribute("TD_Cucanj") == true
end

-- Brzina (Humanoid atribut BrzinaMnozilac, čita ga KretanjeIgraca na klijentu).
local function osveziBrzinu(igrac: Player)
	local n = poIgracu[igrac]
	local m = L.brzina(if n then n.vrstaId else nil, n ~= nil and n.pomagac ~= nil, cuci(igrac), K)
	local h = humanoid(igrac)
	if h then
		h:SetAttribute("BrzinaMnozilac", m)
	end
end

------------------------------------------------------------------ fenjer na liku
-- Model: ServerStorage.TillDawn.Nosenje.Fenjer (uvezen Fenjer_Rucni_01, delovi kao u FBX-u):
--   *_SvetloTacka  nevidljiv deo, ovde ide PointLight (napravi se ako ga nema)
--   *Plamen* i *_Zar  plamen: vidljiv samo kad je fenjer upaljen
--   ostali delovi  metal, staklo, fitilj (ne menjaju se)
-- Fenjer visi o vrhu drške (vrh okvira modela). Dok modela nema u ServerStorage, pravi se jednostavan od delova.
local function jePlamen(d: Instance): boolean
	return string.find(d.Name, "Plamen") ~= nil or string.sub(d.Name, -4) == "_Zar"
end

local function jednostavanFenjer(): Model
	local m = Instance.new("Model")
	m.Name = "TD_Fenjer"
	local telo = Instance.new("Part")
	telo.Name = "Telo"
	telo.Size = Vector3.new(0.45, 0.7, 0.45)
	telo.Material = Enum.Material.Metal
	telo.Color = Color3.fromRGB(45, 42, 38)
	telo.Transparency = 0.55
	telo.Parent = m
	local plamen = Instance.new("Part")
	plamen.Name = "Plamen"
	plamen.Shape = Enum.PartType.Ball
	plamen.Size = Vector3.new(0.2, 0.2, 0.2)
	plamen.Material = Enum.Material.Neon
	plamen.Color = K.FENJER_BOJA
	plamen.Parent = m
	local drska = Instance.new("Part")
	drska.Name = "Drska"
	drska.Size = Vector3.new(0.08, 0.3, 0.08)
	drska.Material = Enum.Material.Metal
	drska.Color = Color3.fromRGB(35, 33, 30)
	drska.CFrame = CFrame.new(0, 0.5, 0)
	drska.Parent = m
	m.PrimaryPart = telo
	return m
end

-- Tačka vešanja (vrh drške) i uspravan položaj, u prostoru glavnog dela. Ne veruje orijentaciji iz uvoza
-- (FBX ume da stigne položen): "gore" = najduža osa modela, okrenuta tako da je plamen ispod sredine.
local function tackaVesanja(m: Model, g: BasePart): CFrame
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	local plamen = Vector3.zero
	local brojPlamena = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = g.CFrame:PointToObjectSpace(d.CFrame:PointToWorldSpace(h * Vector3.new(sx, sy, sz)))
						mn = mn:Min(p)
						mx = mx:Max(p)
					end
				end
			end
			if jePlamen(d) then
				plamen += g.CFrame:PointToObjectSpace(d.Position)
				brojPlamena += 1
			end
		end
	end
	local centar = (mn + mx) / 2
	local vel = mx - mn
	local ose = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
	local duzine = { vel.X, vel.Y, vel.Z }
	local i = 2 -- podrazumevano Y
	if duzine[1] > duzine[i] * 1.15 then
		i = 1
	end
	if duzine[3] > duzine[i] * 1.15 then
		i = 3
	end
	local gore = ose[i]
	if brojPlamena > 0 then
		local pl = plamen / brojPlamena
		if (pl - centar):Dot(gore) > 0 then
			gore = -gore -- plamen mora biti ispod sredine
		end
	end
	local vrh = centar + gore * (duzine[i] / 2)
	local pomocna = if math.abs(gore.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local desno = pomocna:Cross(gore).Unit:Cross(gore).Unit * -1
	return CFrame.fromMatrix(vrh, desno, gore)
end

-- skin fenjera (atribut igrača TD_Skin_Fenjer = id, tema Skinovi): ServerStorage.TillDawn.Skinovi.Fenjer.<id>
local function sablonSkinaFenjera(igrac: Player?): Instance?
	local id = igrac and igrac:GetAttribute("TD_Skin_Fenjer")
	if type(id) ~= "string" then
		return nil
	end
	local ss = ServerStorage:FindFirstChild("TillDawn")
	local skinovi = ss and ss:FindFirstChild("Skinovi")
	local fenjeri = skinovi and skinovi:FindFirstChild("Fenjer")
	return fenjeri and fenjeri:FindFirstChild(id)
end

local ZLATO = Color3.fromRGB(255, 190, 70)
local function pozlati(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and not jePlamen(d) and d.Transparency < 0.3 and not string.find(d.Name, "Staklo") then
			d.Color = ZLATO
			d.Material = Enum.Material.Metal
			local sa = d:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa:Destroy() -- tekstura je crno gvožđe: preko nje se zlato ne vidi
			end
		end
	end
end

local function napraviFenjer(igrac: Player?): Model
	local ss = ServerStorage:FindFirstChild("TillDawn")
	local folder = ss and ss:FindFirstChild("Nosenje")
	local sablon = sablonSkinaFenjera(igrac) or (folder and folder:FindFirstChild("Fenjer"))
	local m: Model
	if sablon and sablon:IsA("Model") and sablon:FindFirstChildWhichIsA("BasePart", true) then
		m = sablon:Clone()
		m.Name = "TD_Fenjer"
		if K.FENJER_SKALA ~= 1 then
			m:ScaleTo(m:GetScale() * K.FENJER_SKALA)
		end
	else
		m = jednostavanFenjer()
	end
	-- VIP bez skina: zlatan fenjer
	if igrac and igrac:GetAttribute("TD_VIP") == true and not sablonSkinaFenjera(igrac) then
		pozlati(m)
	end
	-- glavni deo = PrimaryPart ili najveći; svi ostali se zavare za njega
	local glavni: BasePart? = m.PrimaryPart
	local svetloDeo: BasePart? = nil
	local najveci = -1
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if string.find(d.Name, "SvetloTacka") then
				svetloDeo = d
				d.Transparency = 1
			elseif jePlamen(d) then
				d:SetAttribute("TD_Prozirnost", d.Transparency)
				d.CastShadow = false
			end
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if not m.PrimaryPart and v > najveci and not jePlamen(d) then
				najveci = v
				glavni = d
			end
		end
	end
	local g = glavni :: BasePart
	m.PrimaryPart = g
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= g then
			local w = Instance.new("WeldConstraint")
			w.Part0 = g
			w.Part1 = d
			w.Parent = d
		end
	end
	-- svetlo: u SvetloTacka, inače u plamenu, inače u glavnom delu
	local svetlo = m:FindFirstChildWhichIsA("PointLight", true)
	if not svetlo then
		local nosilac: BasePart = svetloDeo or g
		if not svetloDeo then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and jePlamen(d) then
					nosilac = d
					break
				end
			end
		end
		local novo = Instance.new("PointLight")
		novo.Parent = nosilac
	end
	m:SetAttribute("TD_Vesanje", tackaVesanja(m, g))
	return m
end

-- Postavi fenjer u ruku ili na pojas i jačinu svetla po stanju igrača.
local function osveziFenjer(igrac: Player)
	local lik = igrac.Character
	if not lik then
		return
	end
	local f = lik:FindFirstChild("TD_Fenjer") :: Model?
	if not f then
		return
	end
	local upaljen = igrac:GetAttribute("TD_Fenjer") == true
	-- U ruci je samo dok svetli u rundi (Nikola 29.12.). Na trgu, ugašen ili dok nosiš jelu: na pojasu.
	local uloga = igrac:GetAttribute("TD_Uloga")
	local uRundi = uloga == "Tragac" or uloga == "Cuvar"
	local naPojasu = poIgracu[igrac] ~= nil or not uRundi or not upaljen
	local svetlo = f:FindFirstChildWhichIsA("PointLight", true)
	if svetlo then
		local p = if naPojasu then K.FENJER_POJAS else K.FENJER_RUKA
		svetlo.Enabled = upaljen
		svetlo.Range = p.domet
		svetlo.Brightness = p.sjaj
		svetlo.Color = K.FENJER_BOJA
		svetlo.Shadows = K.FENJER_SENKE
		svetlo:SetAttribute("TD_Sjaj", p.sjaj) -- klijent oko ovoga pravi treperenje
	end
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") and jePlamen(d) then
			local t = d:GetAttribute("TD_Prozirnost")
			d.Transparency = if upaljen then (if type(t) == "number" then t else 0) else 1
		end
	end
	local weld = f:FindFirstChild("TD_FenjerWeld") :: Weld?
	-- U ruci: fenjer visi ispred grudi (zavaren za UpperTorso), klijent IK-om stavlja desnu šaku na dršku
	-- i njiše ga u hodu. Inače (naPojasu): na desnom kuku, ruka je slobodna.
	local grudi = lik:FindFirstChild("UpperTorso") :: BasePart?
	local pojas = lik:FindFirstChild("LowerTorso") :: BasePart?
	if weld then
		if naPojasu and pojas then
			weld.Part0 = pojas
			weld.C0 = K.FENJER_POJAS_CF
			weld:SetAttribute("TD_Rezim", "Pojas")
		elseif grudi then
			weld.Part0 = grudi
			weld.C0 = K.FENJER_ISPRED_CF
			weld:SetAttribute("TD_Rezim", "Ruka")
		end
		weld:SetAttribute("TD_OsnovaC0", weld.C0)
	end
end

local function dodajFenjer(igrac: Player, lik: Model)
	local ruka = lik:WaitForChild("UpperTorso", 10) :: BasePart?
	lik:WaitForChild("LowerTorso", 10)
	lik:WaitForChild("RightHand", 10)
	if not ruka or lik.Parent == nil or lik:FindFirstChild("TD_Fenjer") then
		return
	end
	local f = napraviFenjer(igrac)
	local glavni = f.PrimaryPart
	if not glavni then
		f:Destroy()
		return
	end
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
		end
	end
	local vesanje = f:GetAttribute("TD_Vesanje")
	local weld = Instance.new("Weld")
	weld.Name = "TD_FenjerWeld"
	weld.Part0 = ruka
	weld.Part1 = glavni
	weld.C1 = if typeof(vesanje) == "CFrame" then vesanje else CFrame.new(0, 0.5, 0)
	weld.Parent = f
	local drska = Instance.new("Attachment") -- cilj za desnu šaku (klijent, IKControl)
	drska.Name = "TD_Drska"
	drska.CFrame = weld.C1
	drska.Parent = glavni
	f.Parent = lik
	osveziFenjer(igrac)
end
Nosenje.dodajFenjer = dodajFenjer -- i za botove (tema Botovi)

------------------------------------------------------------------ zavarivanje jele za lika
local function deloviJele(jela: Model): { BasePart }
	local d = {}
	for _, x in jela:GetDescendants() do
		if x:IsA("BasePart") then
			table.insert(d, x)
		end
	end
	return d
end

local function glavniDeo(jela: Model): BasePart?
	local ruke = jela:FindFirstChild("Ruke", true)
	if ruke and ruke:IsA("Attachment") and ruke.Parent and ruke.Parent:IsA("BasePart") then
		return ruke.Parent
	end
	if jela.PrimaryPart then
		return jela.PrimaryPart
	end
	local najveci: BasePart? = nil
	local v = -1
	for _, p in deloviJele(jela) do
		local z = p.Size.X * p.Size.Y * p.Size.Z
		if z > v then
			v = z
			najveci = p
		end
	end
	return najveci
end

-- Hvatište u svetu: Attachment "Ruke" (T2) ili dno modela + udeo visine.
local function hvatiste(jela: Model): CFrame
	local ruke = jela:FindFirstChild("Ruke", true)
	if ruke and ruke:IsA("Attachment") then
		return ruke.WorldCFrame
	end
	local pivot = jela:GetPivot()
	local _, vel = jela:GetBoundingBox()
	return pivot * CFrame.new(0, vel.Y * K.HVATISTE_VISINA, 0)
end

local DRZANJE_CF = CFrame.new(K.DRZANJE_POMAK)
	* CFrame.Angles(math.rad(K.DRZANJE_NAGIB_NAZAD), 0, -math.rad(K.DRZANJE_NAGIB_DESNO))

local function zavari(n: Nosena, nosac: Player): boolean
	local hrp = koren(nosac)
	if not hrp then
		return false
	end
	n.weld.Part0 = hrp
	n.weld.Part1 = n.glavni
	n.weld.C0 = DRZANJE_CF
	n.weld.C1 = n.glavni.CFrame:ToObjectSpace(hvatiste(n.jela))
	n.weld.Parent = n.glavni
	-- vlasništvo fizike ide nosaču (jela je deo njegovog sklopa)
	pcall(function()
		n.glavni:SetNetworkOwner(nosac)
	end)
	return true
end

local function pripremi(jela: Model, vrstaId: string, nosac: Player): Nosena?
	local glavni = glavniDeo(jela)
	if not glavni then
		return nil
	end
	local stari = {}
	local veze = {}
	for _, p in deloviJele(jela) do
		stari[p] = { Anchored = p.Anchored, CanCollide = p.CanCollide, Massless = p.Massless }
		if p ~= glavni then
			local w = Instance.new("WeldConstraint")
			w.Name = "TD_NosenjeVeza"
			w.Part0 = glavni
			w.Part1 = p
			w.Parent = p
			table.insert(veze, w)
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "TD_NosenjeWeld"
	local n: Nosena = {
		jela = jela,
		vrstaId = vrstaId,
		nosac = nosac,
		pomagac = nil,
		glavni = glavni,
		weld = weld,
		veze = veze,
		stari = stari,
		pomagacDalekoOd = nil,
	}
	for p in stari do
		p.CanCollide = false
		p.Massless = true
		p.Anchored = false
	end
	return n
end

-- Pusti jelu na tlo: skini naše veze, vrati stara svojstva, usidri uspravno.
local function postaviNaTlo(n: Nosena, gde: CFrame?)
	n.weld:Destroy()
	for _, w in n.veze do
		w:Destroy()
	end
	local jela = n.jela
	if jela.Parent == nil then
		return
	end
	for p, s in n.stari do
		if p.Parent then
			p.Anchored = true -- jele u šumi stoje usidrene (T6)
			p.CanCollide = s.CanCollide
			p.Massless = s.Massless
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
		end
	end
	if gde then
		jela:PivotTo(gde)
	end
end

-- Mesto na tlu ispred igrača (zrak naniže, bez likova i same jele).
local function tackaIspred(igrac: Player, jela: Model): CFrame?
	local hrp = koren(igrac)
	if not hrp then
		return nil
	end
	local napred = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
	if napred.Magnitude < 0.01 then
		napred = Vector3.new(0, 0, -1)
	end
	napred = napred.Unit
	local iznad = hrp.Position + napred * K.SPUSTI_ISPRED + Vector3.new(0, 6, 0)
	local params = RaycastParams.new()
	local izuzmi: { Instance } = { jela }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(izuzmi, p.Character)
		end
	end
	params.FilterDescendantsInstances = izuzmi
	params.FilterType = Enum.RaycastFilterType.Exclude
	local pogodak = workspace:Raycast(iznad, Vector3.new(0, -40, 0), params)
	local tacka = if pogodak then pogodak.Position else hrp.Position - Vector3.new(0, 3, 0)
	-- pivot jele je na dnu grudve (T2); okrenuta kao igrač
	return CFrame.lookAt(tacka, tacka + napred)
end

------------------------------------------------------------------ stanje na igraču i modelu
local function postaviAtribute(n: Nosena?, jela: Model?)
	if n then
		n.jela:SetAttribute("TD_Nosac", n.nosac.UserId)
		n.jela:SetAttribute("TD_Pomagac", if n.pomagac then n.pomagac.UserId else nil)
	elseif jela then
		jela:SetAttribute("TD_Nosac", nil)
		jela:SetAttribute("TD_Pomagac", nil)
	end
end

local function postaviIgraca(igrac: Player, n: Nosena?, pomaze: boolean)
	igrac:SetAttribute("TD_Nosi", if n then n.vrstaId else nil)
	igrac:SetAttribute("TD_Pomaze", if n and pomaze then true else nil)
	osveziBrzinu(igrac)
	osveziFenjer(igrac)
end

local function pustiPomagaca(n: Nosena)
	local p = n.pomagac
	if not p then
		return
	end
	n.pomagac = nil
	n.pomagacDalekoOd = nil
	if poIgracu[p] == n then
		poIgracu[p] = nil
	end
	postaviIgraca(p, nil, false)
	postaviAtribute(n)
	osveziBrzinu(n.nosac)
end

------------------------------------------------------------------ javni API
function Nosenje.nosi(igrac: Player): Model?
	local n = poIgracu[igrac]
	return n and n.jela
end

function Nosenje.nosioci(jela: Model): { Player }
	local n = nosene[jela]
	if not n then
		return {}
	end
	local t = { n.nosac }
	if n.pomagac then
		table.insert(t, n.pomagac)
	end
	return t
end

function Nosenje.glavniNosac(jela: Model): Player?
	local n = nosene[jela]
	return n and n.nosac
end

function Nosenje.buka(igrac: Player): number
	local hrp = koren(igrac)
	if not hrp then
		return 0
	end
	local v = hrp.AssemblyLinearVelocity
	local hor = Vector3.new(v.X, 0, v.Z).Magnitude
	local n = poIgracu[igrac]
	return L.buka(hor, if n then n.vrstaId else nil, n ~= nil and n.pomagac ~= nil, cuci(igrac), K)
end

function Nosenje.fenjer(igrac: Player): number
	return L.fenjer(igrac:GetAttribute("TD_Fenjer") == true, poIgracu[igrac] ~= nil, K)
end

-- Glavni nosač predaje jelu pomagaču (bez spuštanja). true ako je uspelo.
local function predajPomagacu(n: Nosena): boolean
	local novi = n.pomagac
	local hrpStari = koren(n.nosac)
	local hrpNovi = novi and koren(novi)
	if not novi or not hrpNovi or not ziv(novi) then
		return false
	end
	if hrpStari and (hrpStari.Position - hrpNovi.Position).Magnitude > K.PREUZIMANJE_DOMET then
		return false
	end
	local stari = n.nosac
	n.nosac = novi
	n.pomagac = nil
	n.pomagacDalekoOd = nil
	if not zavari(n, novi) then
		n.nosac = stari
		return false
	end
	poIgracu[stari] = nil
	poIgracu[novi] = n
	postaviIgraca(stari, nil, false)
	postaviIgraca(novi, n, false)
	postaviAtribute(n)
	Nosenje.Ispustena:Fire(stari, n.jela, "Preuzeta")
	Nosenje.Preuzeta:Fire(novi, n.jela, stari)
	return true
end

function Nosenje.ispusti(igrac: Player, razlog: Razlog)
	local n = poIgracu[igrac]
	if not n then
		return
	end
	if not table.find(RAZLOZI, razlog) then
		razlog = "Spustio"
	end
	-- pomagač samo pusti, glavni nastavlja sam
	if n.pomagac == igrac then
		pustiPomagaca(n)
		return
	end
	if (razlog == "Uhvacen" or razlog == "Izasao") and n.pomagac and predajPomagacu(n) then
		return
	end
	local jela = n.jela
	local gde = if razlog == "Izasao" and not koren(igrac) then nil else tackaIspred(igrac, jela)
	pustiPomagaca(n)
	nosene[jela] = nil
	poIgracu[igrac] = nil
	postaviNaTlo(n, gde)
	postaviAtribute(nil, jela)
	postaviIgraca(igrac, nil, false)
	if razlog == "Uhvacen" or razlog == "Izasao" then
		-- jela je izgubljena: T6 je vraća u šumu na novo mesto
		local JeleSuma: any = tema("JeleSuma")
		local vrati = JeleSuma and JeleSuma.vrati
		if type(vrati) == "function" and jela.Parent then
			task.spawn(vrati, jela)
		end
	end
	Nosenje.Ispustena:Fire(igrac, jela, razlog)
end

------------------------------------------------------------------ zahtevi sa klijenta
local function folderJela(): Instance?
	return workspace:FindFirstChild(IME_FOLDERA_JELA)
end

-- Proveri da je to stvarno jela u šumi (ne bilo šta drugo iz workspace-a).
local function proveriJelu(v: any): (Model?, string?)
	local m = Provera.instanca(v, "Model") :: Model?
	local f = folderJela()
	if not m or not f or not m:IsDescendantOf(f) then
		return nil, nil
	end
	local id = m:GetAttribute("TD_Vrsta")
	if type(id) ~= "string" or not KonfigJela.vrsta(id) then
		return nil, nil
	end
	return m, id
end

local function mozeDaRadi(igrac: Player): boolean
	return ziv(igrac) and igrac:GetAttribute("TD_Uhvacen") ~= true
end

local function podigni(igrac: Player, v: any)
	if not K.PODIZANJE_UKLJUCENO or poIgracu[igrac] or not mozeDaRadi(igrac) then
		return
	end
	local jela, id = proveriJelu(v)
	if not jela or not id then
		return
	end
	if nosene[jela] or jela:GetAttribute("TD_Nosac") ~= nil then
		return
	end
	if not Provera.blizu(igrac, jela:GetPivot().Position, K.DOMET_PODIZANJA) then
		return
	end
	if not KonfigJela.mozeSePodici(id, jeDan()) then
		RemotesServer.poruka(igrac, "It's asleep. Come back at night.", "Info", 3)
		return
	end
	local n = pripremi(jela, id, igrac)
	if not n then
		return
	end
	if not zavari(n, igrac) then
		postaviNaTlo(n, nil)
		return
	end
	nosene[jela] = n
	poIgracu[igrac] = n
	postaviAtribute(n)
	postaviIgraca(igrac, n, false)
	Nosenje.Podignuta:Fire(igrac, jela, id)
end

local function pomozi(igrac: Player, v: any)
	if not K.PODIZANJE_UKLJUCENO or poIgracu[igrac] or not mozeDaRadi(igrac) then
		return
	end
	local m = Provera.instanca(v, "Model") :: Model?
	local n = m and nosene[m]
	if not n or n.pomagac or n.nosac == igrac then
		return
	end
	local hrpN = koren(n.nosac)
	if not hrpN or not Provera.blizu(igrac, hrpN.Position, K.DOMET_POMOCI) then
		return
	end
	n.pomagac = igrac
	n.pomagacDalekoOd = nil
	poIgracu[igrac] = n
	postaviAtribute(n)
	postaviIgraca(igrac, n, true)
	osveziBrzinu(n.nosac)
end

-- Plac (T7): igrač mora biti na svom placu.
local function naSvomPlacu(igrac: Player, Plac: any): boolean
	local f: any = Plac.placIgraca
	local rez: any = nil
	if type(f) == "function" then
		rez = (f :: any)(igrac)
	end
	local hrp = koren(igrac)
	if typeof(rez) ~= "Instance" or not hrp then
		return false
	end
	local plac = rez :: Instance
	if not plac:IsA("Model") then
		return false
	end
	local cf, vel = (plac :: Model):GetBoundingBox()
	local lok = cf:PointToObjectSpace(hrp.Position)
	local pola = vel / 2 + Vector3.new(K.PLAC_IVICA, 0, K.PLAC_IVICA)
	return math.abs(lok.X) <= pola.X and math.abs(lok.Z) <= pola.Z
end

local function slotJele(igrac: Player, uid: string): number?
	local profil = Profili.dohvati(igrac)
	if not profil then
		return nil
	end
	for k, j in profil.gaj do
		if j.uid == uid then
			return tonumber(k)
		end
	end
	return nil
end

local function posadi(igrac: Player, slotV: any)
	local n = poIgracu[igrac]
	if not n or n.nosac ~= igrac or not mozeDaRadi(igrac) then
		return
	end
	local slot: number? = nil
	if slotV ~= nil and slotV ~= 0 then
		slot = Provera.ceoBroj(slotV, 1, KonfigCiklusa.MAX_SLOTOVA)
		if not slot then
			return
		end
	end
	local Plac = tema("Plac")
	if not Plac or not Plac.posadi then
		RemotesServer.poruka(igrac, "Your grove isn't ready yet.", "Info", 3)
		return
	end
	if not naSvomPlacu(igrac, Plac) then
		RemotesServer.poruka(igrac, "Bring it to your own grove.", "Info", 3)
		return
	end
	local jela = n.jela
	local vrstaId = n.vrstaId
	local ok, jelaUGaju = pcall(Plac.posadi, igrac, vrstaId, slot)
	if not ok then
		warn("[TillDawn Nosenje] Plac.posadi: " .. tostring(jelaUGaju))
		return
	end
	if not jelaUGaju then
		RemotesServer.poruka(igrac, "No free spot in your grove.", "Upozorenje", 3)
		return
	end
	-- uspelo: jela više nije u šumi
	pustiPomagaca(n)
	nosene[jela] = nil
	poIgracu[igrac] = nil
	postaviNaTlo(n, nil)
	postaviAtribute(nil, jela)
	postaviIgraca(igrac, nil, false)
	local JeleSuma: any = tema("JeleSuma")
	local ukloni = JeleSuma and JeleSuma.ukloni
	if type(ukloni) == "function" then
		ukloni(jela)
	else
		jela:Destroy()
	end
	Nosenje.Posadjena:Fire(igrac, jelaUGaju, slot or slotJele(igrac, jelaUGaju.uid))
end

------------------------------------------------------------------ pokretanje
local pokrenut = false

local function noviLik(igrac: Player, lik: Model)
	local h = lik:WaitForChild("Humanoid", 10) :: Humanoid?
	if not h or lik.Parent == nil then
		return
	end
	-- novi lik je uvek uspravan i bez jele
	igrac:SetAttribute("TD_Cucanj", nil)
	osveziBrzinu(igrac)
	h.Died:Connect(function()
		if poIgracu[igrac] then
			Nosenje.ispusti(igrac, "Izasao")
		end
	end)
	dodajFenjer(igrac, lik)
end

local function noviIgrac(igrac: Player)
	if igrac:GetAttribute("TD_Fenjer") == nil then
		igrac:SetAttribute("TD_Fenjer", K.FENJER_POCETNO)
	end
	igrac.CharacterAdded:Connect(function(lik)
		noviLik(igrac, lik)
	end)
	igrac.CharacterRemoving:Connect(function()
		if poIgracu[igrac] then
			Nosenje.ispusti(igrac, "Izasao")
		end
	end)
	-- promena skina fenjera (ili tek kupljen VIP): stari TD_Fenjer van, novi iz skina (ili osnovni)
	local function noviFenjer()
		local lik = igrac.Character
		local stari = lik and lik:FindFirstChild("TD_Fenjer")
		if lik and stari then
			stari:Destroy()
			task.spawn(dodajFenjer, igrac, lik)
		end
	end
	igrac:GetAttributeChangedSignal("TD_Skin_Fenjer"):Connect(noviFenjer)
	igrac:GetAttributeChangedSignal("TD_VIP"):Connect(noviFenjer)
	-- ulazak u rundu / povratak na trg: ruka <-> pojas
	-- Tragač ulazi u rundu sa upaljenim fenjerom (Nikola 2.1.), gasi ga sam ako hoće; na trgu se sam ugasi.
	igrac:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
		local uloga = igrac:GetAttribute("TD_Uloga")
		if uloga == "Tragac" then
			igrac:SetAttribute("TD_Fenjer", true)
		elseif uloga == "Plac" then
			igrac:SetAttribute("TD_Fenjer", false)
		end
		osveziFenjer(igrac)
	end)
	if igrac.Character then
		task.spawn(noviLik, igrac, igrac.Character)
	end
end

-- 5x u sekundi: pomagač daleko pusti, slomljen weld (jela uništena, lik nestao) = ispusti.
local akum = 0
local function nadzor(dt: number)
	akum += dt
	if akum < 0.2 then
		return
	end
	akum = 0
	local sada = os.clock()
	for jela, n in nosene do
		if jela.Parent == nil then
			-- neko je uništio jelu (T6 ukloni, prodaja...)
			if n.pomagac then
				pustiPomagaca(n)
			end
			nosene[jela] = nil
			poIgracu[n.nosac] = nil
			postaviIgraca(n.nosac, nil, false)
			Nosenje.Ispustena:Fire(n.nosac, jela, "Nestala")
			continue
		end
		local p = n.pomagac
		if p then
			local a, b = koren(n.nosac), koren(p)
			local daleko = not a or not b or not ziv(p) or (a.Position - b.Position).Magnitude > K.POMAGAC_PUSTA_NA
			if daleko then
				n.pomagacDalekoOd = n.pomagacDalekoOd or sada
				if sada - (n.pomagacDalekoOd :: number) > K.POMAGAC_PUSTA_POSLE then
					pustiPomagaca(n)
				end
			else
				n.pomagacDalekoOd = nil
			end
		end
	end
end

function Nosenje.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	RemotesServer.slusaj("Nosenje_Podigni", podigni, { poSekundi = 4 })
	RemotesServer.slusaj("Nosenje_Pomozi", pomozi, { poSekundi = 4 })
	RemotesServer.slusaj("Nosenje_Spusti", function(igrac: Player)
		Nosenje.ispusti(igrac, "Spustio")
	end, { poSekundi = 4 })
	RemotesServer.slusaj("Nosenje_Posadi", posadi, { poSekundi = 2 })
	RemotesServer.slusaj("Fenjer_Stanje", function(igrac: Player, v: any)
		local upaljen = Provera.bool(v)
		if upaljen == nil then
			return
		end
		igrac:SetAttribute("TD_Fenjer", upaljen)
		osveziFenjer(igrac)
	end, { poSekundi = 4, trebaProfil = false })
	RemotesServer.slusaj("Kretanje_Cucanj", function(igrac: Player, v: any)
		local c = Provera.bool(v)
		if c == nil or not ziv(igrac) then
			return
		end
		if c and igrac:GetAttribute("TD_Stanje") == "Pao" then
			return -- oboren puzi (Skrivanje), ne čuči
		end
		igrac:SetAttribute("TD_Cucanj", if c then true else nil)
		osveziBrzinu(igrac)
	end, { poSekundi = 6, trebaProfil = false })

	for _, p in Players:GetPlayers() do
		noviIgrac(p)
	end
	Players.PlayerAdded:Connect(noviIgrac)
	Players.PlayerRemoving:Connect(function(igrac)
		if poIgracu[igrac] then
			Nosenje.ispusti(igrac, "Izasao")
		end
	end)
	RunService.Heartbeat:Connect(nadzor)
end

return Nosenje
