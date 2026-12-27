--!strict
--[[
	CUVAR  (ModuleScript "Cuvar" u ServerScriptService.TillDawn.Cuvar, nit L talasa 1 skrivalice)

	The Listener kao igrač: pretvaranje igrača u čuvara, animacije, zgrabi.
	Pogled čuvara (crn ekran, obrisi, talasi) je na klijentu: StarterPlayerScripts.TillDawn.Cuvar.

	API (server):
	  Cuvar.pokreni()                 -- zove Pokreni.server.luau
	  Cuvar.postavi(igrac) -> boolean -- igrač postaje The Listener (zove Runda na početku runde)
	  Cuvar.skini(igrac)              -- vraća običan izgled (zove Runda na kraju / pre vraćanja na plac)
	  Cuvar.jeCuvar(igrac) -> boolean
	  Cuvar.cuvari() -> { Player }
	  Cuvar.zgrabi(igrac)             -- pokušaj hvatanja (remote i bot čuvar); server bira metu
	  Cuvar.omami(igrac, sekundi)     -- stoji i ne hvata toliko dugo (powerup Deafening Bell)
	  Cuvar.sledeciDomet(igrac, mnozilac)  -- sledeće hvatanje ima veći domet (Long Reach); atribut igrača TD_CuvarDomet
	  Cuvar.podZemlju(igrac, da, zgrabiPosle?)  -- Burrow: model se ne vidi i ne hvata; atribut lika TD_PodZemljom
	  Cuvar.juri(igrac, da, zgrabiPosle?)       -- juriš preko mape (Jurnjava): isto, i usidren je; atribut lika TD_Juri
	  Signali: Cuvar.Zgrabio(cuvar, tragac), Cuvar.Promasio(cuvar)
	  Samo Studio: Cuvar.proba(igrac?), Cuvar.probaTalas(pozicija, jacina)
	    ili atribut Cuvar_Proba = true na ReplicatedStorage.TillDawn (prvi igrač postaje čuvar; false = skini)

	Kako izgleda: lik igrača ostaje (kolizija, kretanje, KretanjeIgraca), ali je nevidljiv svima;
	model ServerStorage.TillDawn.Cuvar.TheListener je zavaren za HumanoidRootPart (bez kolizije, Massless).
	Dok modela nema, pravi se zamenski od delova. Animacije pušta server (AnimationController u modelu).

	Zgrabi (remote Cuvar_Zgrabi, bez argumenata): server bira metu (CuvarLogika.izaberiMetu: Tragac sa
	TD_Stanje "Aktivan", u dometu i ispred). Pogodak -> Skrivanje.obori(meta, cuvar) (nit B); čuvar stoji
	ZGRABI_TRAJANJE. Promašaj -> stoji PROMASAJ_STOJI (2 s). Stajanje = Anchored koren (ne može da se zaobiđe
	sa klijenta). Player atribut TD_CuvarStojiDo = GetServerTimeNow() do kad stoji (klijent prikazuje).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local RemotesServer = require(SSS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Deljeno = TD:WaitForChild("Cuvar")
local K = require(Deljeno:WaitForChild("KonfigCuvara"))
local L = require(Deljeno:WaitForChild("CuvarLogika"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local Cuvar = {}
Cuvar.Zgrabio = Signal.novi()
Cuvar.Promasio = Signal.novi()

type Sacuvano = { inst: Instance, svojstvo: string, vrednost: any }
type Stanje = {
	lik: Model?,
	model: Model?,
	animator: Animator?,
	trake: { [string]: AnimationTrack },
	trenutna: string?,
	stojiDo: number,
	sledeci: number,
	sacuvano: { Sacuvano },
	veze: { RBXScriptConnection },
	dometMn: number,
	podZemljom: boolean,
	juri: boolean,
	skriveni: { Sacuvano }, -- delovi modela dok je pod zemljom ili juri
}

local poIgracu: { [Player]: Stanje } = {}
local pokrenut = false

------------------------------------------------------------------ pomoćno
local function koren(lik: Model?): BasePart?
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoid(lik: Model?): Humanoid?
	return lik and lik:FindFirstChildOfClass("Humanoid")
end

local function modul(tema: string): any?
	local td = SSS:FindFirstChild("TillDawn")
	local f = td and td:FindFirstChild(tema)
	local m = f and f:FindFirstChild(tema)
	if m and m:IsA("ModuleScript") then
		local ok, rez = pcall(require, m)
		if ok then
			return rez
		end
	end
	return nil
end

local function sacuvaj(s: Stanje, inst: Instance, svojstvo: string, nova: any)
	table.insert(s.sacuvano, { inst = inst, svojstvo = svojstvo, vrednost = (inst :: any)[svojstvo] })
	;(inst :: any)[svojstvo] = nova
end

------------------------------------------------------------------ model
-- Zamenski Listener od delova (dok uvezeni model ne postoji): visok, tamno telo, bela glava.
local function zamenskiModel(): Model
	local m = Instance.new("Model")
	m.Name = K.MODEL
	local function deo(ime: string, vel: Vector3, poz: Vector3, boja: Color3): Part
		local p = Instance.new("Part")
		p.Name = ime
		p.Size = vel
		p.CFrame = CFrame.new(poz)
		p.Color = boja
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local crna = Color3.fromRGB(18, 16, 16)
	local telo = deo("Telo", Vector3.new(2.6, 4.6, 1.6), Vector3.new(0, 6.6, 0), crna)
	deo("Plast", Vector3.new(3.2, 4, 2), Vector3.new(0, 6.2, 0.15), Color3.fromRGB(30, 27, 25))
	deo("Glava", Vector3.new(1.7, 2.1, 1.7), Vector3.new(0, 10.1, -0.4), Color3.fromRGB(225, 222, 212))
	deo("UvoL", Vector3.new(0.3, 1.6, 0.8), Vector3.new(-1.0, 10.9, -0.3), Color3.fromRGB(225, 222, 212))
	deo("UvoR", Vector3.new(0.3, 1.6, 0.8), Vector3.new(1.0, 10.9, -0.3), Color3.fromRGB(225, 222, 212))
	deo("RukaL", Vector3.new(0.6, 6.2, 0.6), Vector3.new(-1.8, 5.6, -0.2), crna)
	deo("RukaR", Vector3.new(0.6, 6.2, 0.6), Vector3.new(1.8, 5.6, -0.2), crna)
	deo("NogaL", Vector3.new(0.8, 4.4, 0.8), Vector3.new(-0.6, 2.2, 0), crna)
	deo("NogaR", Vector3.new(0.8, 4.4, 0.8), Vector3.new(0.6, 2.2, 0), crna)
	m.PrimaryPart = telo
	m:SetAttribute("TD_Zamena", true)
	return m
end

-- skin tela (atribut igrača TD_Skin_ListenerTelo = id, tema Skinovi): ServerStorage.TillDawn.Skinovi.ListenerTelo.<id>
local function sablonSkina(igrac: Player): Instance?
	local id = igrac:GetAttribute("TD_Skin_ListenerTelo")
	if type(id) ~= "string" then
		return nil
	end
	local f = ServerStorage:FindFirstChild("TillDawn")
	f = f and f:FindFirstChild("Skinovi")
	f = f and f:FindFirstChild("ListenerTelo")
	return f and f:FindFirstChild(id)
end

local function sablon(igrac: Player): Model
	local f = ServerStorage:FindFirstChild("TillDawn")
	f = f and f:FindFirstChild("Cuvar")
	local skin = sablonSkina(igrac)
	local m = if skin and skin:IsA("Model") then skin else f and f:FindFirstChild(K.MODEL)
	if m and m:IsA("Model") then
		return m:Clone()
	end
	return zamenskiModel()
end

-- Van sveta Motor6D ne drži delove, pa mreže u šablonu mogu da stoje daleko od RootPart-a (izmereno 23.12.: ~43 studa).
-- Zato ih pre merenja stavi tamo gde će ih spojevi držati. Polazi od dela sa kostima; vraća ga.
local function poravnajSpojeve(model: Model): BasePart?
	local osnova: BasePart? = nil
	local spojevi: { JointInstance } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			table.insert(spojevi, d)
		elseif not osnova and d:IsA("BasePart") and d:FindFirstChildWhichIsA("Bone", true) then
			osnova = d
		end
	end
	if not osnova then
		return nil
	end
	local gotov: { [BasePart]: boolean } = { [osnova] = true }
	local dalje = true
	while dalje do
		dalje = false
		for _, j in spojevi do
			local a, b = j.Part0 :: BasePart, j.Part1 :: BasePart
			if gotov[a] and not gotov[b] then
				b.CFrame = a.CFrame * j.C0 * j.C1:Inverse()
				gotov[b], dalje = true, true
			elseif gotov[b] and not gotov[a] then
				a.CFrame = b.CFrame * j.C1 * j.C0:Inverse()
				gotov[a], dalje = true, true
			end
		end
	end
	return osnova
end

-- Postavi model tako da mu je dno na tlu ispod lika, okrenut kao koren, i zavari ga za koren.
local function zavari(model: Model, lik: Model, kor: BasePart, hum: Humanoid)
	local nogeY = kor.Position.Y - kor.Size.Y / 2 - hum.HipHeight
	local look = kor.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local cilj = CFrame.new(kor.Position.X, nogeY, kor.Position.Z)
		* CFrame.Angles(0, yaw + math.rad(K.OKRET_MODELA_STEPENI), 0)
	local osnova = poravnajSpojeve(model)
	model:PivotTo(cilj)
	local cf, vel = model:GetBoundingBox()
	local sredina = if osnova then osnova.Position else cf.Position -- plašt i rogovi ne smeju da pomere telo u stranu
	local dno = Vector3.new(sredina.X, cf.Position.Y - vel.Y / 2, sredina.Z)
	model:PivotTo(model:GetPivot() + (cilj.Position - dno))

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end
	-- Weld sa zapisanim razmakom, NE WeldConstraint: njegov razmak se računa iz trenutnih položaja,
	-- pa ne zavisi od nas kad runda prebaci lika (PivotTo) ili igrač hoda dok model stiže.
	-- Delovi koje već drže spojevi modela (Motor6D) ne dobijaju svoj zavar.
	local vezan: { [BasePart]: boolean } = {}
	local susedi: { [BasePart]: { BasePart } } = {}
	for _, j in model:GetDescendants() do
		if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
			local a, b = j.Part0, j.Part1
			if a and b and a:IsDescendantOf(model) and b:IsDescendantOf(model) then
				susedi[a] = susedi[a] or {}
				susedi[b] = susedi[b] or {}
				table.insert(susedi[a], b)
				table.insert(susedi[b], a)
			end
		end
	end
	local function obidji(d: BasePart)
		vezan[d] = true
		for _, x in susedi[d] or {} do
			if not vezan[x] then
				obidji(x)
			end
		end
	end
	local function zavariDeo(d: BasePart)
		local w = Instance.new("Weld")
		w.Name = "TD_CuvarZavar"
		w.Part0 = kor
		w.Part1 = d
		w.C0 = kor.CFrame:ToObjectSpace(d.CFrame)
		w.Parent = d
		obidji(d)
	end
	-- prvo deo sa kostima: on nosi ostale
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not vezan[d] and d:FindFirstChildWhichIsA("Bone", true) then
			zavariDeo(d)
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not vezan[d] then
			zavariDeo(d)
		end
	end
	model.Parent = lik
end

local function animatorZa(model: Model): Animator
	local ac = model:FindFirstChildWhichIsA("AnimationController", true)
	if not ac then
		local novi = Instance.new("AnimationController")
		novi.Parent = model
		ac = novi
	end
	local an = (ac :: Instance):FindFirstChildOfClass("Animator")
	if not an then
		local novi = Instance.new("Animator")
		novi.Parent = ac
		an = novi
	end
	return an :: Animator
end

local function traka(s: Stanje, ime: string): AnimationTrack?
	local t = s.trake[ime]
	if t then
		return t
	end
	local opis = K.ANIMACIJE[ime]
	if not opis or opis.id == "" or not s.animator then
		return nil
	end
	local a = Instance.new("Animation")
	a.AnimationId = opis.id
	local ok, nova = pcall(function()
		return (s.animator :: Animator):LoadAnimation(a)
	end)
	if not ok or not nova then
		return nil
	end
	nova.Looped = opis.petlja
	nova.Priority = if opis.petlja then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action
	s.trake[ime] = nova
	return nova
end

local function pustiKretanje(s: Stanje, ime: string, brzina: number)
	if s.trenutna ~= ime then
		if s.trenutna then
			local stara = s.trake[s.trenutna]
			if stara then
				stara:Stop(0.25)
			end
		end
		s.trenutna = ime
		local t = traka(s, ime)
		if t then
			t:Play(0.25)
		end
	end
	local t = s.trake[ime]
	if t then
		t:AdjustSpeed(brzina)
	end
end

local function pustiJednom(s: Stanje, ime: string)
	local t = traka(s, ime)
	if t then
		t:Play(0.1)
	end
end

------------------------------------------------------------------ sakrivanje lika
local function sakrij(s: Stanje, d: Instance)
	local model = s.model
	if model and d:IsDescendantOf(model) then
		return
	end
	if d:IsA("BasePart") then
		if d.Transparency < 1 then
			sacuvaj(s, d, "Transparency", 1)
		end
	elseif d:IsA("Decal") then
		if d.Transparency < 1 then
			sacuvaj(s, d, "Transparency", 1)
		end
	elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
		if (d :: any).Enabled then
			sacuvaj(s, d, "Enabled", false)
		end
	end
end

local function vrati(s: Stanje)
	for i = #s.sacuvano, 1, -1 do
		local z = s.sacuvano[i]
		if z.inst.Parent then
			pcall(function()
				(z.inst :: any)[z.svojstvo] = z.vrednost
			end)
		end
	end
	table.clear(s.sacuvano)
end

------------------------------------------------------------------ pretvaranje
local svuci: (s: Stanje) -> ()

local function obuci(igrac: Player, s: Stanje): boolean
	local lik = igrac.Character
	local kor = koren(lik)
	local hum = humanoid(lik)
	if not lik or not kor or not hum or hum.Health <= 0 then
		return false
	end
	-- dva poziva jedan za drugim (runda + novi lik) ne smeju da ostave dva modela na liku
	if s.model then
		svuci(s)
	end
	for _, d in lik:GetChildren() do
		if d.Name == K.MODEL then
			d:Destroy()
		end
	end
	s.lik = lik
	for _, d in lik:GetDescendants() do
		sakrij(s, d)
	end
	table.insert(
		s.veze,
		lik.DescendantAdded:Connect(function(d)
			sakrij(s, d)
		end)
	)
	sacuvaj(s, hum, "DisplayDistanceType", Enum.HumanoidDisplayDistanceType.None)

	local model = sablon(igrac)
	model.Name = K.MODEL -- i skin (zove se po svom id-ju): klijent ga traži po ovom imenu (1. lice ga krije, 3. lice boji)
	s.model = model
	zavari(model, lik, kor, hum)
	s.animator = animatorZa(model)
	table.clear(s.trake)
	s.trenutna = nil

	hum:SetAttribute("BrzinaMnozilac", K.BRZINA_MNOZILAC)
	-- Nosenje (čučanj) prepisuje BrzinaMnozilac; kad čučanj prestane vrati čuvarevu brzinu.
	table.insert(
		s.veze,
		hum:GetAttributeChangedSignal("BrzinaMnozilac"):Connect(function()
			if igrac:GetAttribute("TD_Cucanj") ~= true and hum:GetAttribute("BrzinaMnozilac") ~= K.BRZINA_MNOZILAC then
				hum:SetAttribute("BrzinaMnozilac", K.BRZINA_MNOZILAC)
			end
		end)
	)
	lik:SetAttribute("TD_Listener", true)
	return true
end

function svuci(s: Stanje)
	for _, v in s.veze do
		v:Disconnect()
	end
	table.clear(s.veze)
	for _, t in s.trake do
		t:Stop(0)
	end
	table.clear(s.trake)
	s.trenutna = nil
	table.clear(s.skriveni)
	s.podZemljom = false
	s.juri = false
	if s.model then
		s.model:Destroy()
		s.model = nil
	end
	s.animator = nil
	vrati(s)
	local lik = s.lik
	if lik and lik.Parent then
		lik:SetAttribute("TD_Listener", nil)
		lik:SetAttribute("TD_PodZemljom", nil)
		lik:SetAttribute("TD_Juri", nil)
		local hum = humanoid(lik)
		if hum then
			hum:SetAttribute("BrzinaMnozilac", 1)
		end
		local kor = koren(lik)
		if kor then
			kor.Anchored = false
		end
	end
	s.lik = nil
end

function Cuvar.postavi(igrac: Player): boolean
	local s = poIgracu[igrac]
	if s then
		svuci(s)
	else
		s = {
			lik = nil,
			model = nil,
			animator = nil,
			trake = {},
			trenutna = nil,
			stojiDo = 0,
			sledeci = 0,
			sacuvano = {},
			veze = {},
			dometMn = 1,
			podZemljom = false,
			juri = false,
			skriveni = {},
		}
		poIgracu[igrac] = s
	end
	local stanje = s :: Stanje
	stanje.stojiDo = 0
	stanje.sledeci = 0
	stanje.dometMn = 1
	igrac:SetAttribute("TD_CuvarStojiDo", nil)
	igrac:SetAttribute("TD_CuvarDomet", nil)
	return obuci(igrac, stanje)
end

function Cuvar.skini(igrac: Player)
	local s = poIgracu[igrac]
	if not s then
		return
	end
	poIgracu[igrac] = nil
	svuci(s)
	igrac:SetAttribute("TD_CuvarStojiDo", nil)
	igrac:SetAttribute("TD_CuvarDomet", nil)
end

function Cuvar.jeCuvar(igrac: Player): boolean
	return poIgracu[igrac] ~= nil
end

function Cuvar.cuvari(): { Player }
	local lista = {}
	for p in poIgracu do
		table.insert(lista, p)
	end
	return lista
end

------------------------------------------------------------------ zgrabi
local function stani(igrac: Player, s: Stanje, sekundi: number)
	local kor = koren(s.lik)
	if not kor then
		return
	end
	local sada = os.clock()
	s.stojiDo = sada + sekundi
	s.sledeci = s.stojiDo + K.ZGRABI_PAUZA
	igrac:SetAttribute("TD_CuvarStojiDo", workspace:GetServerTimeNow() + sekundi)
	kor.Anchored = true
	local kraj = s.stojiDo
	task.delay(sekundi, function()
		if poIgracu[igrac] == s and s.stojiDo == kraj and kor.Parent and not s.juri then
			kor.Anchored = false
		end
	end)
end

function Cuvar.omami(igrac: Player, sekundi: number)
	local s = poIgracu[igrac]
	if s and os.clock() + sekundi > s.stojiDo then
		stani(igrac, s, sekundi)
	end
end

function Cuvar.sledeciDomet(igrac: Player, mnozilac: number)
	local s = poIgracu[igrac]
	if s then
		s.dometMn = mnozilac
		igrac:SetAttribute("TD_CuvarDomet", if mnozilac ~= 1 then mnozilac else nil)
	end
end

local function nevidljiv(s: Stanje, da: boolean, zgrabiPosle: number?)
	if da and s.model then
		for _, d in s.model:GetDescendants() do
			local svojstvo, nova: any = nil :: string?, nil
			if d:IsA("BasePart") or d:IsA("Decal") then
				svojstvo, nova = "Transparency", 1
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
				svojstvo, nova = "Enabled", false
			end
			if svojstvo then
				table.insert(s.skriveni, { inst = d, svojstvo = svojstvo, vrednost = (d :: any)[svojstvo] })
				;(d :: any)[svojstvo] = nova
			end
		end
	else
		for _, z in s.skriveni do
			if z.inst.Parent then
				(z.inst :: any)[z.svojstvo] = z.vrednost
			end
		end
		table.clear(s.skriveni)
		s.sledeci = math.max(s.sledeci, os.clock() + (zgrabiPosle or 0))
	end
end

function Cuvar.podZemlju(igrac: Player, da: boolean, zgrabiPosle: number?)
	local s = poIgracu[igrac]
	if not s or s.podZemljom == da or s.juri or not s.model or not s.lik then
		return
	end
	s.podZemljom = da
	s.lik:SetAttribute("TD_PodZemljom", if da then true else nil)
	nevidljiv(s, da, zgrabiPosle)
end

function Cuvar.juri(igrac: Player, da: boolean, zgrabiPosle: number?)
	local s = poIgracu[igrac]
	if not s or s.juri == da or s.podZemljom or not s.lik then
		return
	end
	s.juri = da
	s.lik:SetAttribute("TD_Juri", if da then true else nil)
	nevidljiv(s, da, zgrabiPosle)
	local kor = koren(s.lik)
	if kor then
		kor.Anchored = da or os.clock() < s.stojiDo -- omamljen usred juriša: odsidri ga stani()
	end
end

local function jeTragac(p: Player): boolean
	local u = p:GetAttribute("TD_Uloga")
	if u == nil then
		-- bez teme Runda (proba): svako ko nije čuvar
		return poIgracu[p] == nil
	end
	return u == "Tragac"
end

function Cuvar.zgrabi(igrac: Player)
	local s = poIgracu[igrac]
	if not s then
		return
	end
	if os.clock() < s.sledeci or s.podZemljom or s.juri then
		return
	end
	local kor = koren(s.lik)
	local hum = humanoid(s.lik)
	if not kor or not hum or hum.Health <= 0 then
		return
	end

	local igraci: { Player } = {}
	local kandidati: { L.Kandidat } = {}
	for _, p in Ucesnici.svi() do
		if p ~= igrac and jeTragac(p) then
			local k2 = koren(p.Character)
			local h2 = humanoid(p.Character)
			if k2 and h2 and h2.Health > 0 then
				local st = p:GetAttribute("TD_Stanje")
				table.insert(igraci, p)
				table.insert(kandidati, {
					x = k2.Position.X,
					y = k2.Position.Y,
					z = k2.Position.Z,
					aktivan = st == nil or st == "Aktivan",
				})
			end
		end
	end
	local look = kor.CFrame.LookVector
	local mere = K :: any
	if s.dometMn ~= 1 then
		mere = {
			ZGRABI_DOMET = K.ZGRABI_DOMET * s.dometMn,
			ZGRABI_TOLERANCIJA = K.ZGRABI_TOLERANCIJA,
			ZGRABI_VISINA = K.ZGRABI_VISINA,
			ZGRABI_UGAO = K.ZGRABI_UGAO,
		}
		Cuvar.sledeciDomet(igrac, 1) -- važi za jedno hvatanje, i promašeno
	end
	local i = L.izaberiMetu({
		x = kor.Position.X,
		y = kor.Position.Y,
		z = kor.Position.Z,
		lookX = look.X,
		lookZ = look.Z,
	}, kandidati, mere)

	if i then
		local meta = igraci[i]
		local Skrivanje = modul("Skrivanje")
		local oboren = false
		if Skrivanje and Skrivanje.obori then
			local ok, rez = pcall(Skrivanje.obori, meta, igrac)
			oboren = ok and rez ~= false
		else
			-- bez teme Skrivanje (proba): samo oznaka da je pao
			meta:SetAttribute("TD_Stanje", "Pao")
			oboren = true
		end
		if oboren then
			pustiJednom(s, "Hvatanje")
			stani(igrac, s, K.ZGRABI_TRAJANJE)
			Cuvar.Zgrabio:Fire(igrac, meta)
			return
		end
	end
	stani(igrac, s, K.PROMASAJ_STOJI)
	Cuvar.Promasio:Fire(igrac)
end

------------------------------------------------------------------ animacije kretanja
local proteklo = 0
local function korakAnimacija(dt: number)
	proteklo += dt
	if proteklo < 0.1 then
		return
	end
	proteklo = 0
	local sada = os.clock()
	for igrac, s in poIgracu do
		local kor = koren(s.lik)
		if kor and s.animator then
			if sada < s.stojiDo then
				pustiKretanje(s, "Osluskivanje", 1)
			else
				local v = kor.AssemblyLinearVelocity
				local brzina = Vector3.new(v.X, 0, v.Z).Magnitude
				local ime, b = L.animacija(brzina, igrac:GetAttribute("TD_Cucanj") == true, K)
				pustiKretanje(s, ime, b)
			end
		end
	end
end

------------------------------------------------------------------ Studio probe
function Cuvar.proba(igrac: Player?): boolean
	local p = igrac or Players:GetPlayers()[1]
	if not p then
		return false
	end
	return Cuvar.postavi(p)
end

-- Pošalje talas svim čuvarima (proba crtanja bez teme Buka).
function Cuvar.probaTalas(pozicija: Vector3, jacina: number)
	local remotes = TD:FindFirstChild("Remotes")
	local r = remotes and remotes:FindFirstChild("BukaTalas")
	if not r or not r:IsA("UnreliableRemoteEvent") then
		warn("[Cuvar] nema remote-a BukaTalas (pravi ga tema Buka)")
		return
	end
	for p in poIgracu do
		if typeof(p) == "Instance" then -- bot čuvar je tabela i nema ekran
			r:FireClient(p, pozicija, jacina)
		end
	end
end

------------------------------------------------------------------ pokretanje
function Cuvar.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	RemotesServer.slusaj("Cuvar_Zgrabi", Cuvar.zgrabi, { poSekundi = 4, rafal = 4, trebaProfil = false })

	local function pratiIgraca(p: Player)
		p.CharacterAdded:Connect(function(lik)
			local s = poIgracu[p]
			if not s then
				return
			end
			-- novi lik (smrt, LoadCharacter): stari model je otišao sa starim likom
			svuci(s)
			lik:WaitForChild("HumanoidRootPart", 10)
			lik:WaitForChild("Humanoid", 10)
			task.wait() -- da Nosenje/Telo stignu da dodaju svoje
			if poIgracu[p] == s then
				obuci(p, s)
			end
		end)
		-- skin tela promenjen dok je čuvar: presvuci odmah
		p:GetAttributeChangedSignal("TD_Skin_ListenerTelo"):Connect(function()
			local s = poIgracu[p]
			if s then
				svuci(s)
				obuci(p, s)
			end
		end)
		p:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
			local u = p:GetAttribute("TD_Uloga")
			if u ~= nil and u ~= "Cuvar" and poIgracu[p] then
				Cuvar.skini(p)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		pratiIgraca(p)
	end
	Players.PlayerAdded:Connect(pratiIgraca)
	Players.PlayerRemoving:Connect(function(p)
		local s = poIgracu[p]
		if s then
			poIgracu[p] = nil
			svuci(s)
		end
	end)

	RunService.Heartbeat:Connect(korakAnimacija)

	if RunService:IsStudio() then
		TD:GetAttributeChangedSignal("Cuvar_Proba"):Connect(function()
			local v = TD:GetAttribute("Cuvar_Proba")
			local p = Players:GetPlayers()[1]
			if not p then
				return
			end
			if v == true then
				Cuvar.postavi(p)
			elseif v == false then
				Cuvar.skini(p)
			end
		end)
	end
end

return Cuvar
