--!nocheck
--[[
	GranjeSavija  (LocalScript u StarterPlayer.StarterPlayerScripts)

	Granje jelki se razmiče oko igrača. Radi samo na telefonu igrača (klijent), ništa ne šalje serveru.

	Kako radi:
	  - Sva drveća na mapi ostaju obična i nepomična.
	  - Kad igrač priđe Mladoj, Običnoj ili Velikoj jeli, skripta joj sakrije iglice (samo kod sebe)
	    i na isto mesto stavi kopiju iglica SA KOSTIMA (ReplicatedStorage.DetaljiOkoIgraca.Savijanje.<Vrsta>).
	  - 12 kostiju po jeli (donji pojas grana) se guraju od igrača i vraćaju kao opruga.
	  - Kad igrač ode i grane se smire, vraća se obična jela, a kopija ide nazad u bazen.
	  - Na prvi dodir grane spadne malo snega.
	  - Najviše CFG.maksAktivnih jela je "živo" u isto vreme.
	  - Bez treptanja (5.12.): šabloni se učitaju unapred (PreloadAsync), kopije u bazenu stalno stoje
	    u svetu daleko iznad mape (ne Parent = nil), obična jela se sakrije tek kad je kopija nacrtana
	    (CFG.frejmovaPre frejmova + mesh preuzet), a pri povratku se kopija skloni tek CFG.frejmovaPre
	    frejmova posle vraćanja obične jele. Aktivna jela ostaje bar CFG.minVreme s i ustupa mesto
	    samo jeli koja je bar CFG.prednost bliža (nema menjanja tamo-vamo).
	  - Senka (10.12.): pri zameni obična jela se sakrije (LTM) i isključi joj se CastShadow, a senku
	    u istom frejmu preuzme kopija; pri povratku obrnuto (senku uvek baca tačno jedna krošnja).
	    Merenje u Play-u: dve senke nema, ali kopija VELIKE baca primetno tamniju senku od Velike na
	    mapi (isti oblik i teksture; razlika je samo što je kopija mesh sa kostima). Mlada i Obična
	    nemaju taj problem. Zato se Velika podrazumevano NE menja (atribut SavijaVeliku = true vraća).
	    Atribut SenkaKopije = false: kopija ne baca senku (proba).
	  - Senka Obične (11.12.): šablon i jela na mapi mogu imati iglice u 2 dela: glavni (…_Iglice_N4 /
	    …_Iglice, baca senku) i …_BezSenke (nikad ne baca senku). Tako Obična baca senku samo od
	    trećine grana, kao Velika. Kopija preuzima senku samo na glavnom delu.
	  - Nivo 4 (5.12.): ako šablon ima iglice čije ime sadrži "_N4" (detaljna jela od 3D grančica),
	    ta vrsta se menja UVEK kad je jela bliže od DetaljKrug studova (ne samo pri dodiru),
	    da bi najbliže jele izgledale detaljno. Ostale vrste rade kao ranije (samo pri dodiru).

	Zavisi od: ReplicatedStorage.DetaljiOkoIgraca.IndeksPrirode (zna gde je koje drvo).

	Atributi na ReplicatedStorage.DetaljiOkoIgraca.Savijanje (svi opcioni):
	  Ukljuceno (bool), Jacina (broj, 1 = normalno), MaksAktivnih (broj), Proba (bool: ne sakriva
	  obične iglice, crta tačke kostiju; samo za proveru poravnanja u Studiju), SnegSaGrane (bool),
	  DetaljKrug (broj, studova od debla, podrazumevano 100; 0 = nivo 4 samo pri dodiru),
	  Pretapanje (broj, sekundi: kopija se postepeno pojavi/nestane; 0 = bez pretapanja),
	  SenkaKopije (bool, podrazumevano false: da li kopija baca senku kad je obična jela baca).

	U konzoli klijenta: print(_G.GRANJE.izvestaj())
]]

local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Koren = ReplicatedStorage:WaitForChild("DetaljiOkoIgraca")
local Sablon = Koren:WaitForChild("Savijanje", 30)
if not Sablon then
	warn("[GranjeSavija] nema ReplicatedStorage.DetaljiOkoIgraca.Savijanje, skripta ne radi")
	return
end
local Indeks = require(Koren:WaitForChild("IndeksPrirode"))
Indeks.pokreni()

local function atr(ime, rez)
	local v = Sablon:GetAttribute(ime)
	if v == nil then
		return rez
	end
	return v
end

local CFG = {
	vrste = { Mlada = true, Obicna = true }, -- Velika samo uz atribut SavijaVeliku (vidi „Senka” gore)
	maksAktivnih = atr("MaksAktivnih", 6),
	jacina = atr("Jacina", 1),
	pomak = 3.2, -- studova, najveći pomak vrha grane (pri skali 1)
	spusti = 0.5, -- grana se malo i spusti
	dodir = 1.6, -- poluprečnik lika
	dodirSk = 2.6, -- + ovoliko * sqrt(skala)
	opruga = 55, -- krutost
	trenje = 7, -- prigušenje (manje = više se njiše)
	-- poluprečnik donjeg granja pri skali 1 (iz Blendera, rig_granje.py)
	domet = { Mlada = 4.4, Obicna = 9.4, Velika = 18.9 },
	proveraSvakih = 0.15, -- sekundi između traženja bliskih jela
	traziKrug = 26, -- najveći domet (Velika 18.9 * 1.25 + 2)
	detaljKrug = atr("DetaljKrug", 100), -- nivo 4: menja se uvek unutar ovog kruga
	pretapanje = atr("Pretapanje", 0.6), -- sekundi pretapanja obične jele u detaljnu i nazad
	zadrzi = 1.15, -- već zamenjena jela ostaje dok je bliže od detaljKrug * zadrzi
	smiren = 0.03, -- ispod ovog pomaka grana se smatra mirnom
	snegPauza = 1.6,
	frejmovaPre = 3, -- toliko frejmova se kopija i obična jela vide zajedno pri zameni
	cekajMesh = 2, -- najduže sekundi čeka da se mesh kopije preuzme pre sakrivanja obične jele
	minVreme = 2, -- sekundi: aktivna jela ostaje bar ovoliko
	prednost = 1.15, -- nova jela zamenjuje aktivnu samo ako je ovoliko puta bliža (ocena)
	rezervaBazena = 1, -- kopija po vrsti unapred, pored MaksAktivnih
}

local SAKRIVENO = CFrame.new(0, 10000, 0) -- kopije u bazenu stoje ovde (u svetu, daleko iznad mape, van vidika)

if atr("SavijaVeliku", false) then
	CFG.vrste.Velika = true
end

local igrac = Players.LocalPlayer

----------------------------------------------------------------------------------------------------
-- Šabloni
----------------------------------------------------------------------------------------------------
local function nadjiIglice(model)
	local najbolji, broj = nil, -1
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") then
			local n = 0
			for _, b in ipairs(d:GetDescendants()) do
				if b:IsA("Bone") then
					n += 1
				end
			end
			if string.find(d.Name, "Iglice") then
				n += 1000
				if string.find(d.Name, "BezSenke") then
					n -= 500 -- deo bez senke nije glavni deo iglica (11.12.)
				end
			end
			if n > broj then
				najbolji, broj = d, n
			end
		end
	end
	return najbolji
end

local SABLONI = {} -- vrsta -> {model, iglice, velicina}
for vrsta in pairs(CFG.vrste) do
	local m = Sablon:FindFirstChild(vrsta)
	if m and m:IsA("Model") then
		local ig = nadjiIglice(m)
		local imaKosti = false
		for _, b in ipairs(m:GetDescendants()) do
			if b:IsA("Bone") and string.sub(b.Name, 1, 6) == "Grana_" then
				imaKosti = true
				break
			end
		end
		if ig and imaKosti then
			SABLONI[vrsta] = {
				model = m,
				iglice = ig,
				velicina = ig.Size.Magnitude,
				nivo4 = string.find(ig.Name, "_N4", 1, true) ~= nil,
			}
		else
			warn("[GranjeSavija] šablon " .. vrsta .. " nema MeshPart sa kostima Grana_*")
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Sneg sa grane (mali pad kad igrač prvi put dotakne granu)
----------------------------------------------------------------------------------------------------
local function tekstura(atribut, rezerva)
	local t = Koren:GetAttribute(atribut)
	if typeof(t) == "string" and t ~= "" then
		return t
	end
	return rezerva
end
local Svet = Instance.new("Folder")
Svet.Name = "GranjeSavija_Lokalno"
Svet.Parent = workspace

local snegDeo = Instance.new("Part")
snegDeo.Name = "SnegSaGrane"
snegDeo.Size = Vector3.new(2, 0.5, 2)
snegDeo.Transparency = 1
snegDeo.Anchored = true
snegDeo.CanCollide = false
snegDeo.CanTouch = false
snegDeo.CanQuery = false
snegDeo.CastShadow = false
snegDeo.CFrame = CFrame.new(0, 10000, 0)
snegDeo.Parent = Svet

local grumen = Instance.new("ParticleEmitter")
grumen.Texture = tekstura("TeksturaPahulje", "rbxasset://textures/particles/sparkles_main.dds")
grumen.Enabled = false
grumen.Shape = Enum.ParticleEmitterShape.Box
grumen.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
grumen.EmissionDirection = Enum.NormalId.Bottom
grumen.Speed = NumberRange.new(0.5, 2.5)
grumen.SpreadAngle = Vector2.new(40, 40)
grumen.Acceleration = Vector3.new(0, -22, 0)
grumen.Drag = 0.6
grumen.Lifetime = NumberRange.new(1, 1.8)
grumen.Rotation = NumberRange.new(0, 360)
grumen.RotSpeed = NumberRange.new(-120, 120)
grumen.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.26, 0.1),
	NumberSequenceKeypoint.new(1, 0.2, 0.08),
})
grumen.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.1),
	NumberSequenceKeypoint.new(0.85, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
grumen.LightInfluence = 1
grumen.Parent = snegDeo

local prah = Instance.new("ParticleEmitter")
prah.Texture = tekstura("TeksturaPrah", "rbxasset://textures/particles/smoke_main.dds")
prah.Enabled = false
prah.Shape = Enum.ParticleEmitterShape.Box
prah.EmissionDirection = Enum.NormalId.Bottom
prah.Speed = NumberRange.new(0.3, 1.5)
prah.SpreadAngle = Vector2.new(60, 60)
prah.Acceleration = Vector3.new(0, -4, 0)
prah.Drag = 1.5
prah.Lifetime = NumberRange.new(1.5, 2.5)
prah.Rotation = NumberRange.new(0, 360)
prah.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.8, 0.3),
	NumberSequenceKeypoint.new(1, 2.4, 0.5),
})
prah.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.6),
	NumberSequenceKeypoint.new(1, 1),
})
prah.Color = ColorSequence.new(Color3.fromRGB(235, 240, 248))
prah.LightInfluence = 1
prah.Parent = snegDeo

local function snegNa(tacka, jak)
	if not atr("SnegSaGrane", true) then
		return
	end
	snegDeo.CFrame = CFrame.new(tacka)
	grumen:Emit(math.floor(6 + 14 * jak))
	prah:Emit(math.random(2, 4))
end

----------------------------------------------------------------------------------------------------
-- Bazen kopija
----------------------------------------------------------------------------------------------------
local bazen = {} -- vrsta -> lista slobodnih kopija

local function novaKopija(vrsta)
	local s = SABLONI[vrsta]
	local m = s.model:Clone()
	-- Humanoid iz uvoza (rig sa kostima) tera Roblox da crta okruglu senku ispod modela, kao ispod
	-- lika (8.12.); kostima ne treba, pa se briše iz kopije
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	local ig = nadjiIglice(m)
	local kosti = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			if d ~= ig and not string.find(d.Name, "BezSenke") then
				d.Transparency = 1 -- pomoćni delovi iz uvoza (koren armature)
			end
		elseif d:IsA("Bone") then
			if string.sub(d.Name, 1, 6) == "Grana_" then
				kosti[#kosti + 1] = { kost = d }
			end
		end
	end
	-- mere kostiju pri skali 1 (Position u odnosu na roditelja)
	local poz = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") then
			poz[d] = d.Position
		end
	end
	ig.CastShadow = false -- kopija ne baca senku (vidi „Senka” gore)
	-- deo iglica koji nikad ne baca senku (11.12.: Obična baca senku samo od trećine grana)
	local ostale = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("MeshPart") and d ~= ig and string.find(d.Name, "BezSenke") then
			d.CastShadow = false
			ostale[#ostale + 1] = d
		end
	end
	-- odmah u svet, daleko iznad mape: Roblox je tako pripremi za crtanje pre prve upotrebe
	m:PivotTo(SAKRIVENO)
	m.Parent = Svet
	return { vrsta = vrsta, model = m, iglice = ig, ostale = ostale, kosti = kosti, poz = poz }
end

local function uzmi(vrsta)
	local l = bazen[vrsta]
	if l and #l > 0 then
		return table.remove(l)
	end
	return novaKopija(vrsta)
end

local function vrati(k)
	for _, b in ipairs(k.kosti) do
		b.kost.Transform = CFrame.identity
	end
	for _, d in ipairs(k.model:GetChildren()) do
		if d.Name == "ProbaTacka" then
			d:Destroy()
		end
	end
	k.model:PivotTo(SAKRIVENO) -- ostaje u svetu (ne Parent = nil), da sledeći put odmah bude nacrtana
	bazen[k.vrsta] = bazen[k.vrsta] or {}
	table.insert(bazen[k.vrsta], k)
end

-- Učitavanje unapred: mesh i slike šablona, pa po MaksAktivnih + rezerva kopija po vrsti
task.spawn(function()
	local spisak = {}
	for _, s in pairs(SABLONI) do
		spisak[#spisak + 1] = s.model
	end
	local ok, greska = pcall(function()
		ContentProvider:PreloadAsync(spisak)
	end)
	if not ok then
		warn("[GranjeSavija] PreloadAsync: " .. tostring(greska))
	end
	for vrsta in pairs(SABLONI) do
		bazen[vrsta] = bazen[vrsta] or {}
		local treba = atr("MaksAktivnih", 6) + CFG.rezervaBazena
		while #bazen[vrsta] < treba do
			table.insert(bazen[vrsta], novaKopija(vrsta))
			task.wait() -- po jedna kopija u frejmu, da start ne zastane
		end
	end
end)

-- da li je mesh kopije preuzet (ako ne može da se proveri, smatra se da jeste)
local function meshSpreman(ig)
	local ok, st = pcall(function()
		return ContentProvider:GetAssetFetchStatus(ig.MeshId)
	end)
	if not ok or st == nil then
		return true
	end
	return st == Enum.AssetFetchStatus.Success or st == Enum.AssetFetchStatus.Failure
		or st == Enum.AssetFetchStatus.TimedOut
end

----------------------------------------------------------------------------------------------------
-- Aktivne jele
----------------------------------------------------------------------------------------------------
local aktivne = {} -- zapis indeksa -> stanje
local frejm = 0 -- broj Heartbeat frejmova

-- providnost kopije (glavni deo iglica + delovi bez senke)
local function providnost(k, t)
	k.iglice.Transparency = t
	for _, d in ipairs(k.ostale) do
		d.Transparency = t
	end
end

local function obicneIglice(model)
	local l = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") and string.find(d.Name, "Iglice") then
			l[#l + 1] = d
		end
	end
	return l
end

local function ukljuci(z)
	local s = SABLONI[z.vrsta]
	local staticne = obicneIglice(z.model)
	if #staticne == 0 then
		return nil
	end
	local st = staticne[1]
	local k = uzmi(z.vrsta)
	-- senka kao kod obične jele na mapi (6.12.): šablon sa kostima može imati CastShadow drugačiji
	-- od statične jele, pa bi se posle zamene ispod drveta pojavila senka koje ranije nije bilo
	local senka = false
	for _, p in ipairs(staticne) do
		if p.CastShadow then
			senka = true
			break
		end
	end
	-- dok se obična jela vidi, senku baca samo ona (inače bi se senka udvostručila i potamnela);
	-- kopija preuzima senku tek u frejmu kad se obična jela sakrije
	k.iglice.CastShadow = false
	local sk = st.Size.Magnitude / s.velicina
	if math.abs(k.model:GetScale() - sk) > 0.001 then
		k.model:ScaleTo(sk)
	end
	for b, p in pairs(k.poz) do
		b.Position = p * sk -- isto što i ScaleTo, za svaki slučaj
		b.Transform = CFrame.identity
	end
	local rel = k.iglice.CFrame:Inverse() * k.model:GetPivot()
	k.model:PivotTo(st.CFrame * rel)
	-- pretapanje: kopija kreće nevidljiva i postepeno se pojavi preko obične jele
	providnost(k, CFG.pretapanje > 0 and 1 or s.iglice.Transparency)
	if k.model.Parent ~= Svet then
		k.model.Parent = Svet
	end
	local proba = atr("Proba", false)
	-- obična jela se NE sakriva ovde: sakrije se u petlji tek kad je kopija sigurno nacrtana
	-- stanje kostiju (u miru, Transform = identitet)
	local centar = Vector3.new(z.x, 0, z.z)
	for _, b in ipairs(k.kosti) do
		local w = b.kost.WorldCFrame
		local glava = w.Position
		local rad = Vector3.new(glava.X, 0, glava.Z) - centar
		local rh = rad.Magnitude
		b.mir = w.Rotation
		b.glava = glava
		b.osa = rh > 1e-3 and rad / rh or Vector3.new(1, 0, 0)
		b.duz = rh / 0.3 * 0.5 -- kost ide od 0.3R do 0.8R pojasa
		b.off = Vector3.zero
		b.brz = Vector3.zero
		b.dirnuta = false
		if proba then
			local t = Instance.new("Part")
			t.Shape = Enum.PartType.Ball
			t.Size = Vector3.new(0.6, 0.6, 0.6)
			t.Color = Color3.fromRGB(255, 60, 60)
			t.Material = Enum.Material.Neon
			t.Anchored = true
			t.CanCollide = false
			t.CanQuery = false
			t.CanTouch = false
			t.Position = glava + b.osa * b.duz
			t.Name = "ProbaTacka"
			t.Parent = k.model
		end
	end
	return {
		zapis = z,
		kopija = k,
		staticne = staticne,
		sk = sk,
		snegVreme = 0,
		trazena = true,
		pocetak = os.clock(),
		sakrijFrejm = frejm + CFG.frejmovaPre, -- obična jela se sakriva od ovog frejma
		sakrivena = false,
		proba = proba,
		vid = CFG.pretapanje > 0 and 0 or 1, -- 0 = kopija nevidljiva, 1 = potpuno vidljiva
		senka = senka, -- da li obična jela baca senku (kopija je preuzima dok je obična sakrivena)
	}
end

local odlaze = {} -- kopije koje čekaju da se obična jela ponovo nacrta: {kopija, frejm}

-- odmah = true kad obične jele više nema (npr. streaming), pa nema šta da se čeka
local function iskljuci(a, odmah)
	local vidljiva = false
	-- u ISTOM frejmu: kopija gubi senku, obična jela je vraća (senku uvek baca tačno jedna krošnja)
	a.kopija.iglice.CastShadow = false
	for _, p in ipairs(a.staticne) do
		if p.Parent then
			p.LocalTransparencyModifier = 0
			local cs = a.staraSenka and a.staraSenka[p]
			if cs ~= nil then
				p.CastShadow = cs
			end
			vidljiva = true
		end
	end
	a.staraSenka = nil
	if odmah or not vidljiva or not a.sakrivena then
		vrati(a.kopija)
	else
		-- kopija ostaje još par frejmova, dok se obična jela ne nacrta
		odlaze[#odlaze + 1] = { kopija = a.kopija, frejm = frejm + CFG.frejmovaPre, vid = 1 }
	end
end

local function trazi(pos)
	if not atr("Ukljuceno", true) or next(SABLONI) == nil then
		return {}
	end
	local krug4 = CFG.detaljKrug * CFG.zadrzi
	local kand = Indeks.uKrugu(pos.X, pos.Z, math.max(CFG.traziKrug, krug4), function(o)
		return SABLONI[o.vrsta] ~= nil and o.model ~= nil and o.model.Parent ~= nil
	end)
	local l = {}
	for _, o in ipairs(kand) do
		local dx, dz = o.x - pos.X, o.z - pos.Z
		local d = math.sqrt(dx * dx + dz * dz)
		-- domet granja: poluprečnik donjeg granja * skala + lik
		local domet = (CFG.domet[o.vrsta] or o.R) * (o.sk or 1) + 2
		if SABLONI[o.vrsta].nivo4 and CFG.detaljKrug > 0 then
			-- nivo 4: uvek unutar kruga (ocena < 1 = ulazi, do zadrzi = ostaje ako je već zamenjena)
			domet = math.max(domet, CFG.detaljKrug)
		end
		local ocena = d / domet
		if ocena < CFG.zadrzi then
			l[#l + 1] = { o = o, d = ocena }
		end
	end
	table.sort(l, function(a, b)
		return a.d < b.d
	end)
	return l
end

----------------------------------------------------------------------------------------------------
-- Glavna petlja
----------------------------------------------------------------------------------------------------
local sledecaProvera = 0
local brojKostiju = 0

RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 1 / 30)
	local lik = igrac.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local pos = hrp.Position
	debug.profilebegin("GranjeSavija")
	frejm += 1

	-- kopije koje odlaze: sklanjaju se tek kad se obična jela već par frejmova vidi
	for i = #odlaze, 1, -1 do
		local o = odlaze[i]
		if frejm >= o.frejm then
			-- pretapanje: kopija postepeno nestaje, obična jela se već vidi ispod nje
			if CFG.pretapanje > 0 and o.vid > 0 then
				o.vid = math.max(0, o.vid - dt / CFG.pretapanje)
				local baza = SABLONI[o.kopija.vrsta].iglice.Transparency
				providnost(o.kopija, baza + (1 - baza) * (1 - o.vid))
			else
				vrati(o.kopija)
				table.remove(odlaze, i)
			end
		end
	end

	local sad = os.clock()
	if sad >= sledecaProvera then
		sledecaProvera = sad + CFG.proveraSvakih
		CFG.maksAktivnih = atr("MaksAktivnih", 6)
		CFG.pretapanje = atr("Pretapanje", 0.6)
		CFG.jacina = atr("Jacina", 1)
		CFG.detaljKrug = atr("DetaljKrug", 100)
		for _, a in pairs(aktivne) do
			a.trazena = false
		end
		local l = trazi(pos)
		local n = 0
		for _, a in pairs(aktivne) do
			n += 1
		end
		local maks = CFG.maksAktivnih
		-- granica: ocena poslednje jele koja bi ušla u prvih maks
		local granica = math.huge
		if #l > maks then
			granica = l[maks].d
		end
		local noviZvani = 0
		for i, e in ipairs(l) do
			local a = aktivne[e.o]
			if a then
				-- aktivna ostaje ako je u prvih maks, ako je skoro uključena,
				-- ili ako sledeća nije bar CFG.prednost puta bliža
				if i <= maks or sad - a.pocetak < CFG.minVreme or e.d <= granica * CFG.prednost then
					a.trazena = true
				end
			elseif i <= maks and n < maks and e.d < 1 and noviZvani < 1 then
				-- najviše jedna nova zamena po proveri
				local ok, nova = pcall(ukljuci, e.o)
				if ok and nova then
					aktivne[e.o] = nova
					n += 1
					noviZvani += 1
				elseif not ok then
					warn("[GranjeSavija] " .. tostring(nova))
				end
			end
		end
	end

	brojKostiju = 0
	local dno, vrh = pos.Y - 3, pos.Y + 2.6 -- telo lika
	for z, a in pairs(aktivne) do
		local k = a.kopija
		if z.model == nil or z.model.Parent == nil or k.iglice.Parent == nil then
			iskljuci(a, true)
			aktivne[z] = nil
			continue
		end
		-- obična jela se sakrije tek kad je kopija već nacrtana (par frejmova + mesh preuzet)
		local spremna = meshSpreman(k.iglice) or sad - a.pocetak > CFG.cekajMesh
		-- pretapanje: kopija se postepeno pojavi preko obične jele (tek kad je mesh preuzet)
		if a.vid < 1 and spremna and frejm >= a.sakrijFrejm then
			a.vid = CFG.pretapanje > 0 and math.min(1, a.vid + dt / CFG.pretapanje) or 1
			local baza = SABLONI[a.zapis.vrsta].iglice.Transparency
			providnost(k, baza + (1 - baza) * (1 - a.vid))
		end
		if not a.sakrivena and not a.proba and a.vid >= 1 and frejm >= a.sakrijFrejm and spremna then
			-- obična jela se sakrije (LTM) i u ISTOM frejmu prestane da baca senku, a senku preuzme
			-- kopija. Ranije je obična jela i sakrivena bacala senku, pa su dve krošnje na istom mestu
			-- davale punu okruglu mrlju (10.12.).
			a.staraSenka = {}
			for _, p in ipairs(a.staticne) do
				if p.Parent then
					a.staraSenka[p] = p.CastShadow
					p.CastShadow = false
					p.LocalTransparencyModifier = 1
				end
			end
			k.iglice.CastShadow = a.senka and atr("SenkaKopije", true)
			a.sakrivena = true
		end
		local rsk = math.sqrt(a.sk)
		local pomak = CFG.pomak * rsk * CFG.jacina
		local domet = CFG.dodir + CFG.dodirSk * rsk
		local mirno = true
		for _, b in ipairs(k.kosti) do
			-- najbliža tačka grane (vodoravno) do lika
			local g = b.glava
			local rel = Vector3.new(pos.X - g.X, 0, pos.Z - g.Z)
			local t = math.clamp(rel:Dot(b.osa), 0, b.duz * 1.25)
			local bliz = Vector3.new(g.X, 0, g.Z) + b.osa * t
			local dv = Vector3.new(bliz.X - pos.X, 0, bliz.Z - pos.Z)
			local dist = dv.Magnitude
			-- visina: grana mora biti u visini tela (pojas grana je oko kosti, +- 3 studa * skala)
			local dy = 0
			if g.Y < dno then
				dy = dno - g.Y
			elseif g.Y > vrh then
				dy = g.Y - vrh
			end
			local jak = 0
			if dist < domet and dy < 3.5 * a.sk then
				jak = 1 - dist / domet
				jak = jak * jak * (3 - 2 * jak)
				jak *= 1 - math.clamp(dy / (3.5 * a.sk), 0, 1)
			end
			local cilj = Vector3.zero
			if jak > 0.001 then
				local perp = Vector3.new(-b.osa.Z, 0, b.osa.X)
				if perp:Dot(dv) < 0 then
					perp = -perp
				end
				local smer = (perp * 0.85 + b.osa * 0.15).Unit
				cilj = smer * (pomak * jak) - Vector3.new(0, CFG.spusti * rsk * jak, 0)
				if not b.dirnuta and jak > 0.35 then
					b.dirnuta = true
					if sad - a.snegVreme > CFG.snegPauza then
						a.snegVreme = sad
						snegNa(Vector3.new(bliz.X, g.Y + 1, bliz.Z), jak)
					end
				end
			elseif jak <= 0.05 then
				b.dirnuta = false
			end
			-- opruga
			local sila = (cilj - b.off) * CFG.opruga - b.brz * CFG.trenje
			b.brz += sila * dt
			local novo = b.off + b.brz * dt
			local promena = (novo - b.off).Magnitude
			b.off = novo
			if b.off.Magnitude > CFG.smiren or b.brz.Magnitude > 0.2 or jak > 0 then
				mirno = false
			end
			if promena > 0.0005 then
				b.kost.Transform = CFrame.new(b.mir:VectorToObjectSpace(b.off))
				brojKostiju += 1
			end
		end
		if mirno and not a.trazena and (a.sakrivena or a.proba or sad - a.pocetak > CFG.cekajMesh) then
			iskljuci(a)
			aktivne[z] = nil
		end
	end
	debug.profileend()
end)

_G.GRANJE = {
	izvestaj = function()
		local n = 0
		for _ in pairs(aktivne) do
			n += 1
		end
		local b = 0
		for _, l in pairs(bazen) do
			b += #l
		end
		local s = {}
		for v in pairs(SABLONI) do
			s[#s + 1] = v
		end
		return string.format(
			"GranjeSavija: šabloni [%s], aktivnih jela %d, kostiju pomereno ovog frejma %d, u bazenu %d, odlaze %d",
			table.concat(s, ","), n, brojKostiju, b, #odlaze
		)
	end,
	aktivne = aktivne,
}
