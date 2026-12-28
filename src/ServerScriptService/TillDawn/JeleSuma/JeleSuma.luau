--!strict
--[[
	JELE SUMA  (ModuleScript "JeleSuma" u ServerScriptService.TillDawn.JeleSuma) — samo server

	Jele u rundi skrivalice: niču u 4 talasa u biomu runde (KonfigSuma.TALASI), a u svakom talasu po jedna blizu svakog
	pravog tragača koji nema jelu u blizini i nije napunio torbu (KOD_IGRACA; čuvar taj zvuk ne vidi).
	Tragač drži dugme 3 s i jela ide u njegovu torbu (tema Ranac). Kad svane, sve nepokupljene nestanu.

	U svetu je jela samo nevidljiv znak: Model "Jela_<id>" u workspace.TillDawn_Jele sa delom "Koren" (pivot = dno
	grudve). Pravi model crta svaki klijent sam i samo blizu (JeleSumaKlijent), pa server ne šalje 10.000 trouglova.
	Atributi modela: TD_Vrsta ("Tragac"|"Cuvar"|"Skin"), TD_Biom, TD_Zona (1..3), TD_Talas (1..4),
	  TD_Niklo (GetServerTimeNow), TD_Vadi (UserId onog ko je vadi, nil = niko).

	API:
	  JeleSuma.pokreni()
	  JeleSuma.jele() -> { Model }             jele koje sad stoje u šumi
	  JeleSuma.slobodne() -> { Model }         isto, bez onih koje neko upravo vadi
	  JeleSuma.uzmiBot(bot, jela) -> boolean   bot kreće da vadi: isto kao igrač (3 s, buka, domet, najviše 3 po rundi)
	  JeleSuma.pusti(ko)                       prekine vađenje (bot je krenuo dalje)
	  JeleSuma.ukloni(jela)
	  JeleSuma.vadi(ko) -> Model?              jela koju igrač ili bot upravo vadi (nil = gotov ili prekinut)
	Signali: Pojavila(jela), Nestala(jela), Izvadjena(ko, { vrsta, biom })
	Remote (KS): Jele_Vadi(jela, drzi)

	Bot je tabela koja glumi Player (Character, UserId, GetAttribute). Nema profil ni ranac, pa se kod njega samo broji.
	Broj tragača je veći od: #tragaci iz Runda.Pocela, atribut TD_Runda_Ukupno (botovi se računaju).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Provera = require(Osnova:WaitForChild("Provera"))
local K = require(TD:WaitForChild("JeleSuma"):WaitForChild("KonfigSuma"))
local KonfigRanca = require(TD:WaitForChild("Ranac"):WaitForChild("KonfigRanca"))
local Raspored = require(TD:WaitForChild("JeleSuma"):WaitForChild("Raspored"))
local KonfigRunde = require(TD:WaitForChild("Runda"):WaitForChild("KonfigRunde"))
local KonfigOtvaranja = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local Biomi = require(RS:WaitForChild("Biomi"))

local TDS = SSS:WaitForChild("TillDawn")
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Ranac = require(TDS:WaitForChild("Ranac"):WaitForChild("Ranac"))
local Buka = require(TDS:WaitForChild("Buka"):WaitForChild("Buka"))

export type Opis = { vrsta: string, biom: string }
type Stanje = { opis: Opis, poz: Vector3, igrac: any, od: number, buka: number }

local M = {}
M.Pojavila = Signal.novi()
M.Nestala = Signal.novi()
M.Izvadjena = Signal.novi()

local stanja: { [Model]: Stanje } = {}
local vadjenja: { [any]: Model } = {} -- igrač ili bot -> jela
local botJele: { [any]: number } = {} -- koliko je bot izvadio ove runde
local mesta: { Raspored.Tacka } = {} -- sva mesta ove runde (i već izvađena: nova jela nikne drugde)
local ucesnici: { any } = {} -- tragači i čuvar ove runde (i botovi)
local folder: Folder
local runda = 0 -- raste na početku i kraju runde; stari talasi se po tome sami ugase
local redni = 0
local pokrenut = false
local rnd = Random.new()
local function rng(): number
	return rnd:NextNumber()
end

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function izmedju(t: { number }): number
	return t[1] + rng() * (t[2] - t[1])
end

------------------------------------------------------------------ mesto

type Zraci = { tlo: RaycastParams, prepreke: RaycastParams }
local function zraci(): Zraci
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	local prelazi = mapa and mapa:FindFirstChild("PrelaziTla")
	local iskljuci: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	for _, p in ucesnici do
		if typeof(p.Character) == "Instance" then
			table.insert(iskljuci, p.Character) -- lik bota
		end
	end
	local tlo = RaycastParams.new()
	tlo.IgnoreWater = true
	if teren then
		tlo.FilterType = Enum.RaycastFilterType.Include
		tlo.FilterDescendantsInstances = { teren }
	else
		tlo.FilterType = Enum.RaycastFilterType.Exclude
		tlo.FilterDescendantsInstances = table.clone(iskljuci)
	end
	if teren then
		table.insert(iskljuci, teren)
	end
	if prelazi then
		table.insert(iskljuci, prelazi)
	end
	local prepreke = RaycastParams.new()
	prepreke.FilterType = Enum.RaycastFilterType.Exclude
	prepreke.FilterDescendantsInstances = iskljuci
	prepreke.RespectCanCollide = false -- drveće nema koliziju, a jela ne sme u njega ni ispod grana
	prepreke.IgnoreWater = true
	return { tlo = tlo, prepreke = prepreke }
end

local function blizuIgraca(x: number, z: number): boolean
	for _, p in ucesnici do
		local koren = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if koren then
			local dx, dz = koren.Position.X - x, koren.Position.Z - z
			if dx * dx + dz * dz < K.IGRAC_RAZMAK * K.IGRAC_RAZMAK then
				return true
			end
		end
	end
	return false
end

local function tloZaJelu(biom: string, x: number, z: number, q: Zraci): Vector3?
	local b = Biomi.uTacki(x, z)
	if b.biom ~= biom or b.staza or b.zona == "Bara" or blizuIgraca(x, z) then
		return nil
	end
	local r = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), q.tlo)
	if not r or r.Normal.Y < K.MIN_NORMALA_Y then
		return nil
	end
	local start = r.Position + Vector3.new(0, K.SLOBODNO_VISINA, 0)
	if workspace:Spherecast(start, K.SLOBODNO_POLUPRECNIK, Vector3.new(0, 0.3 - K.SLOBODNO_VISINA, 0), q.prepreke) then
		return nil
	end
	return r.Position
end

local function nadjiMesto(biom: string, zona: number, q: Zraci): Vector3?
	for _, razmak in { K.MIN_RAZMAK, K.MIN_RAZMAK / 2 } do
		for _ = 1, K.POKUSAJA do
			local x, z = Raspored.tacka(biom, zona, rng)
			if Raspored.dovoljnoDaleko(x, z, mesta, razmak) then
				local poz = tloZaJelu(biom, x, z, q)
				if poz then
					return poz
				end
			end
		end
	end
	return nil
end

local function drugaUParu(biom: string, prva: Vector3, q: Zraci): Vector3?
	for _ = 1, K.POKUSAJA do
		local a, d = rng() * 2 * math.pi, izmedju(K.PAR_RAZMAK)
		local poz = tloZaJelu(biom, prva.X + math.cos(a) * d, prva.Z + math.sin(a) * d, q)
		if poz and math.abs(poz.Y - prva.Y) < 5 then
			return poz
		end
	end
	return nil
end

local function koren(p: any): BasePart?
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Pravi igrači koji još traže jelu (botovi sami znaju gde su).
local function traze(): { Player }
	local t: { Player } = {}
	for _, p in ucesnici do
		if typeof(p) == "Instance" and p.Parent and p:GetAttribute("TD_Uloga") == "Tragac" and Ranac.mozeDaUzme(p) then
			table.insert(t, p)
		end
	end
	return t
end

-- Stigao je sa placa u šumu (biom počinje na GRANICA_R_MIN).
local function naTerenu(p: Vector3): boolean
	return p.X * p.X + p.Z * p.Z >= KonfigRunde.GRANICA_R_MIN ^ 2
end

-- Slobodno mesto blizu igrača; nil = već ima jelu blizu ili nema mesta.
local function mestoKodIgraca(biom: string, igrac: Player, moja: number, rok: number, q: Zraci): (Vector3?, number?)
	-- na početku runde igrača još prebacuju sa placa (rok je zajednički za sve)
	local k = koren(igrac)
	while moja == runda and sada() < rok and not (k and naTerenu(k.Position)) do
		task.wait(0.1)
		k = koren(igrac)
	end
	if not k or moja ~= runda then
		return nil, nil
	end
	local px, pz = k.Position.X, k.Position.Z
	for _, st in stanja do
		local dx, dz = st.poz.X - px, st.poz.Z - pz
		if dx * dx + dz * dz <= K.KOD_IGRACA[2] * K.KOD_IGRACA[2] then
			return nil, nil
		end
	end
	for _ = 1, K.POKUSAJA * 2 do
		local x, z, zona = Raspored.kodIgraca(biom, px, pz, rng)
		if x and z then
			local poz = tloZaJelu(biom, x, z, q)
			if poz then
				return poz, zona
			end
		end
	end
	return nil, nil
end

------------------------------------------------------------------ jela

local function prekini(m: Model)
	local st = stanja[m]
	if st and st.igrac then
		vadjenja[st.igrac] = nil
		st.igrac = nil
		m:SetAttribute("TD_Vadi", nil)
	end
end

local function skloni(m: Model)
	local st = stanja[m]
	if not st then
		return
	end
	if st.igrac then
		vadjenja[st.igrac] = nil
	end
	stanja[m] = nil
	M.Nestala:Fire(m)
	m:Destroy()
end

local function stvori(opis: Opis, zona: number, talas: number, poz: Vector3)
	redni += 1
	local dno = poz - Vector3.new(0, K.UPUSTI_U_TLO, 0)
	local koren = Instance.new("Part")
	koren.Name = "Koren"
	koren.Size = Vector3.new(1, 1, 1)
	koren.CFrame = CFrame.new(dno) * CFrame.Angles(0, rng() * 2 * math.pi, 0)
	koren.Transparency = 1
	koren.Anchored = true
	koren.CanCollide = false
	koren.CanQuery = false
	koren.CanTouch = false
	koren.CastShadow = false
	local m = Instance.new("Model")
	m.Name = "Jela_" .. redni
	koren.Parent = m
	m.PrimaryPart = koren
	-- uvek kod svih klijenata (jedan mali deo): zvonce nove jele se čuje i sa daljine preko streaming-a
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:SetAttribute("TD_Vrsta", opis.vrsta)
	m:SetAttribute("TD_Biom", opis.biom)
	m:SetAttribute("TD_Zona", zona)
	m:SetAttribute("TD_Talas", talas)
	m:SetAttribute("TD_Niklo", sada())
	stanja[m] = { opis = opis, poz = dno, igrac = nil, od = 0, buka = 0 }
	m.Parent = folder
	M.Pojavila:Fire(m)
end

local function nikni(biom: string, talas: number, broj: number, moja: number)
	local q = zraci()
	local zaIgrace = traze()
	for i, mesto in Raspored.mesta(math.max(0, broj - #zaIgrace), talas, rng) do
		if talas > 1 then
			task.wait(izmedju(K.NICANJE_PAUZA))
		elseif i % 4 == 0 then
			task.wait() -- traženje mesta raspoređeno na više frejmova
		end
		if moja ~= runda then
			return
		end
		local prva = nadjiMesto(biom, mesto.zona, q)
		if not prva then
			warn(("[TillDawn JeleSuma] nema mesta: %s, zona %d"):format(biom, mesto.zona))
			continue
		end
		table.insert(mesta, { x = prva.X, z = prva.Z })
		stvori({ vrsta = Raspored.vrsta(mesto.zona, rng), biom = biom }, mesto.zona, talas, prva)
		if mesto.broj == 2 then
			local druga = drugaUParu(biom, prva, q)
			if not druga then
				druga = nadjiMesto(biom, mesto.zona, q)
				if druga then
					table.insert(mesta, { x = druga.X, z = druga.Z })
				end
			end
			if druga then
				stvori({ vrsta = Raspored.vrsta(mesto.zona, rng), biom = biom }, mesto.zona, talas, druga)
			end
		end
		if talas > 1 then
			Buka.prijavi(prva, K.NICANJE_BUKA, nil)
		end
	end
	-- na kraju po jedna blizu svakog igrača. Bez Buka.prijavi: talas zvuka bi čuvaru odao gde se igrač krije.
	local rok = sada() + K.CEKAJ_ULAZAK
	for _, igrac in zaIgrace do
		if talas > 1 then
			task.wait(izmedju(K.NICANJE_PAUZA))
		end
		local poz, zona = mestoKodIgraca(biom, igrac, moja, rok, q)
		if moja ~= runda then
			return
		end
		if not poz then -- ima jelu blizu (ili tu nema mesta): nikne u zoni talasa, da ukupan broj ostane isti
			zona = Raspored.mesta(1, talas, rng)[1].zona
			poz = nadjiMesto(biom, zona :: number, q)
		end
		if poz and zona then
			table.insert(mesta, { x = poz.X, z = poz.Z })
			stvori({ vrsta = Raspored.vrsta(zona, rng), biom = biom }, zona, talas, poz)
		end
	end
end

------------------------------------------------------------------ runda

local function pocetak(biom: string, tragaca: number)
	runda += 1
	local moja = runda
	table.clear(mesta)
	task.wait() -- da tema Ranac prva otvori torbe (sluša isti signal; redosled nije zagarantovan)
	if moja ~= runda then
		return
	end
	local ukupno = workspace:GetAttribute("TD_Runda_Ukupno")
	local broj = Raspored.talasi(math.max(tragaca, if type(ukupno) == "number" then ukupno else 0))
	local kraj = workspace:GetAttribute("TD_Runda_Kraj")
	local od = (if type(kraj) == "number" then kraj else sada() + KonfigRunde.NOC_SEKUNDI) - KonfigRunde.NOC_SEKUNDI
	for talas, t in K.TALASI do
		while moja == runda and sada() < od + t.vreme do
			task.wait(0.25)
		end
		if moja ~= runda or workspace:GetAttribute("TD_Runda_Faza") ~= "Noc" then
			return -- svitanje: nema novih
		end
		if talas > 1 then
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("TD_Uloga") == "Tragac" then
					local tekst = if talas == #K.TALASI then "Bells ring deep in the woods. The last trees have risen." else "Bells ring in the woods. New trees have risen."
					RemotesServer.poruka(p, tekst, "Info", 5)
				end
			end
		end
		nikni(biom, talas, broj[talas], moja)
	end
end

local function krajRunde()
	runda += 1
	for m in table.clone(stanja) do
		skloni(m)
	end
	table.clear(botJele)
	ucesnici = {}
end

------------------------------------------------------------------ vađenje

local function jeBot(ko: any): boolean
	return typeof(ko) ~= "Instance"
end

local function imaMesta(ko: any): boolean
	if jeBot(ko) then
		return (botJele[ko] or 0) < KonfigRanca.PO_RUNDI
	end
	return (Ranac.mozeDaUzme(ko))
end

local function mozeDaVadi(igrac: any, st: Stanje): boolean
	local faza = workspace:GetAttribute("TD_Runda_Faza")
	if faza ~= "Noc" and faza ~= "Svitanje" then
		return false
	end
	if igrac:GetAttribute("TD_Uloga") ~= "Tragac" or igrac:GetAttribute("TD_Stanje") ~= "Aktivan" then
		return false
	end
	local hum = igrac.Character and igrac.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and Provera.blizu(igrac, st.poz, K.DOMET_VADJENJA)
end

local function kreni(ko: any, jela: Model): boolean
	local st = stanja[jela]
	if not st or st.igrac or not mozeDaVadi(ko, st) or not imaMesta(ko) then
		return false
	end
	local stara = vadjenja[ko]
	if stara then
		prekini(stara)
	end
	st.igrac = ko
	st.od = sada()
	st.buka = 0
	vadjenja[ko] = jela
	jela:SetAttribute("TD_Vadi", ko.UserId)
	return true
end

local function zahtev(igrac: Player, vJela: any, vDrzi: any)
	local jela = Provera.instanca(vJela, "Model") :: Model?
	local drzi = Provera.bool(vDrzi)
	if drzi == nil then
		return
	end
	local stara = vadjenja[igrac]
	if not drzi then
		-- pušteno; jela je možda već nestala, pa se ne traži da argument bude ispravan
		if stara and (jela == nil or jela == stara) then
			prekini(stara)
		end
		return
	end
	if jela then
		kreni(igrac, jela)
	end
end

local function zavrsi(ko: any, m: Model, st: Stanje)
	if jeBot(ko) then
		botJele[ko] = (botJele[ko] or 0) + 1
	elseif Ranac.dodaj(ko, st.opis) then
		local ime = (KonfigOtvaranja.IME_JELE :: any)[st.opis.vrsta] or "Cursed tree"
		RemotesServer.poruka(ko, ime .. " is in your backpack.", "Nagrada", 3)
	else
		prekini(m)
		return
	end
	Buka.prijavi(st.poz, 1, if jeBot(ko) then nil else ko, "Pucanje", K.PUCANJE_DOMET)
	skloni(m)
	M.Izvadjena:Fire(ko, st.opis)
end

local akum = 0
local function nadzor(dt: number)
	akum += dt
	if akum < 0.1 then
		return
	end
	akum = 0
	local t = sada()
	for igrac, m in table.clone(vadjenja) do
		local st = stanja[m]
		if not st or (not jeBot(igrac) and igrac.Parent == nil) or not mozeDaVadi(igrac, st) then
			vadjenja[igrac] = nil
			prekini(m)
			continue
		end
		if t >= st.buka then
			st.buka = t + K.VADJENJE_BUKA_NA
			Buka.prijavi(st.poz, K.VADJENJE_BUKA, if jeBot(igrac) then nil else igrac, "Vadjenje")
		end
		if t - st.od >= K.VADJENJE_SEKUNDI then
			zavrsi(igrac, m, st)
		end
	end
end

------------------------------------------------------------------ API

function M.jele(): { Model }
	local t = {}
	for m in stanja do
		table.insert(t, m)
	end
	return t
end

function M.ukloni(jela: Model)
	skloni(jela)
end

function M.slobodne(): { Model }
	local t = {}
	for m, st in stanja do
		if not st.igrac then
			table.insert(t, m)
		end
	end
	return t
end

function M.uzmiBot(bot: any, jela: Model): boolean
	return kreni(bot, jela)
end

function M.pusti(ko: any)
	local m = vadjenja[ko]
	if m then
		prekini(m)
	end
end

function M.vadi(ko: any): Model?
	return vadjenja[ko]
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	local f = workspace:FindFirstChild("TillDawn_Jele")
	if not f then
		f = Instance.new("Folder")
		f.Name = "TillDawn_Jele"
		f.Parent = workspace
	end
	folder = f :: Folder

	RemotesServer.slusaj("Jele_Vadi", zahtev, { poSekundi = 6, rafal = 12 })
	RunService.Heartbeat:Connect(nadzor)

	task.spawn(function()
		local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda")) :: any
		Runda.Pocela:Connect(function(biom: string, cuvar: any, tragaci: { any })
			krajRunde()
			ucesnici = table.clone(tragaci)
			if cuvar then
				table.insert(ucesnici, cuvar)
			end
			pocetak(biom, #tragaci)
		end)
		Runda.Zavrsena:Connect(krajRunde)
		Runda.FazaPromenjena:Connect(function(faza: string)
			if faza == "Plac" then
				krajRunde() -- i kad runda pukne usred noći
			end
		end)
	end)
end

return M
