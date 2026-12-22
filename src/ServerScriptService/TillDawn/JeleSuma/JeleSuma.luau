--!strict
--[[
	JELE SUMA  (ModuleScript "JeleSuma" u ServerScriptService.TillDawn.JeleSuma) — nit T6

	Ukleta mladica jele niče u šumi: po biomu (sada samo Sever) i po daljini od centra
	(pojasi Ivica / Suma / Duboko iz KonfigJela), danju dnevne i obične, noću noćne i više jela.
	Jele niču u LANCIMA (15.12.): idući od centra ka dubini svaka sledeća je vrednija i vidi se
	sa prethodne (Raspored.planLanca + provera vidljivosti zrakom).
	Izgubljena jela (ispuštena pa ostavljena, propala kroz mapu) se vraća na NOVO mesto u svom biomu.

	Jele su Model-i "Jela_<id>" u workspace.TillDawn_Jele, sa atributima:
	  TD_Vrsta (id), TD_Uid (GUID), TD_Biom ("Sever"...), TD_Pojas (1..3),
	  TD_Budna (bool: može da se podigne u ovo doba; klijent tad pali sjaj i šapat; danju retke spavaju).
	Model: ServerStorage.TillDawn.Jele.Jela_<id> (nit T2). Dok ga nema -> ZamenskiModel.
	Svi delovi su Anchored dok jela stoji u šumi; nit T5 (Nosenje) ih otkači kad je podigne.

	API (docs/API_UGOVOR.md, T6):
	  JeleSuma.pokreni()                     -- iz Pokreni.server.luau; bezbedno više puta
	  JeleSuma.vrati(jela) -> boolean        -- izgubljena jela na novo mesto u svom biomu (false: nosi je neko / nije iz šume)
	  JeleSuma.ukloni(jela)                  -- posađena/prodata: nestaje, na njenom mestu kasnije nikne nova
	  JeleSuma.biomJele(jela) -> string?
	  JeleSuma.jele() -> { Model }           -- sve jele koje su sad u šumi (i nošene)
	  JeleSuma.Pojavila(jela)                -- signal: nova jela ili vraćena na novo mesto
	  JeleSuma.Nestala(jela)                 -- signal: jela više nije u šumi (posađena, prodata, isteklo doba)
	  JeleSuma.stvoriProbu(vrstaId, pozicija?) -> Model?   -- SAMO Studio: jela pred nosom za probu

	Doba: čita atribut ReplicatedStorage.TillDawn.Faza ("Dan"/"Noc", piše T4). Ako postoji
	Ciklus (T4) sa signalom Sumrak, dnevne jele nestaju već u sumrak, a noćne počinju da niču.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local TD = ReplicatedStorage:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local Signal = require(Osnova:WaitForChild("Signal"))
local Deljeno = TD:WaitForChild("JeleSuma")
local K = require(Deljeno:WaitForChild("KonfigSuma"))
local Raspored = require(Deljeno:WaitForChild("Raspored"))
local Biomi = require(ReplicatedStorage:WaitForChild("Biomi"))
local ZamenskiModel = require(script.Parent:WaitForChild("ZamenskiModel"))

local JeleSuma = {}
JeleSuma.Pojavila = Signal.novi()
JeleSuma.Nestala = Signal.novi()

type Stanje = {
	model: Model,
	uid: string,
	vrsta: string,
	biom: string,
	pojas: number,
	mesto: string?, -- posebno mesto (K.MESTA) ako je niknula tu
	cf: CFrame, -- gde stoji (da se vidi da je pomerena)
	ostavljena: number?, -- os.clock() kad je primećena ispuštena van mesta
	veza: RBXScriptConnection?,
}

local stanja: { [Model]: Stanje } = {}
local blokirano: { [string]: { number } } = {} -- ključ slota -> vremena do kad je mesto prazno (ponovo nikne)
local folder: Folder? = nil
local pokrenuto = false
local sumrak = false -- između Ciklus.Sumrak i Faza = "Noc"
local prvoPunjenje = true
local rnd = Random.new()
local function rng(): number
	return rnd:NextNumber()
end

------------------------------------------------------------------ doba
local function jeDan(): boolean
	return TD:GetAttribute("Faza") ~= "Noc"
end
-- doba za ono što niče i nestaje (u sumrak se već ponaša kao noć)
local function dobaDan(): boolean
	return jeDan() and not sumrak
end

------------------------------------------------------------------ zraci
local zrakTlo = RaycastParams.new()
zrakTlo.IgnoreWater = true
local zrakVid = RaycastParams.new() -- da li se sledeća jela vidi (sve što zaklanja, i krošnje)
zrakVid.FilterType = Enum.RaycastFilterType.Exclude
zrakVid.RespectCanCollide = false
zrakVid.IgnoreWater = true
local zrakPrepreke = RaycastParams.new()
zrakPrepreke.FilterType = Enum.RaycastFilterType.Exclude
zrakPrepreke.RespectCanCollide = false -- drveće u šumi nema koliziju, a jela ne sme u njega ni ispod grana
zrakPrepreke.IgnoreWater = true

local function osveziZrake()
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	if teren then
		zrakTlo.FilterType = Enum.RaycastFilterType.Include
		zrakTlo.FilterDescendantsInstances = { teren }
	else
		zrakTlo.FilterType = Enum.RaycastFilterType.Exclude
		zrakTlo.FilterDescendantsInstances = { folder :: any }
	end
	local iskljuci: { Instance } = { folder :: any }
	if teren then
		table.insert(iskljuci, teren)
	end
	local prelazi = mapa and mapa:FindFirstChild("PrelaziTla")
	if prelazi then
		table.insert(iskljuci, prelazi)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	zrakPrepreke.FilterDescendantsInstances = iskljuci
	-- vid: teren (brda) zaklanja, prelazne trake i likovi ne
	local vid: { Instance } = {}
	for _, i in iskljuci do
		if i ~= teren then
			table.insert(vid, i)
		end
	end
	zrakVid.FilterDescendantsInstances = vid
end

------------------------------------------------------------------ pomoćno
local function kljuc(biom: string, mesto: string?): string
	return biom .. "|" .. (mesto or "")
end

local function tezinaBioma(biom: string, x: number, z: number): number
	local _, wS, wI, wJ, wZ = Biomi.tezine(x, z)
	if biom == "Sever" then
		return wS
	elseif biom == "Istok" then
		return wI
	elseif biom == "Jug" then
		return wJ
	elseif biom == "Zapad" then
		return wZ
	end
	return 0
end

local function nosiSe(m: Model): boolean
	return m:GetAttribute("TD_Nosac") ~= nil
end

local function blizuIgraca(x: number, z: number): boolean
	local m2 = K.IGRAC_RAZMAK * K.IGRAC_RAZMAK
	for _, p in Players:GetPlayers() do
		local lik = p.Character
		local root = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local dx, dz = root.Position.X - x, root.Position.Z - z
			if dx * dx + dz * dz < m2 then
				return true
			end
		end
	end
	return false
end

local function tackeJela(osim: Model?): { Raspored.Tacka }
	local t: { Raspored.Tacka } = {}
	for m, st in stanja do
		if m ~= osim then
			local p = st.cf.Position
			table.insert(t, { x = p.X, z = p.Z })
		end
	end
	return t
end

-- Da li tačka može da primi jelu. Vraća poziciju na tlu i zonu (Biomi), ili nil.
local function proveriTacku(biom: string, x: number, z: number, paziIgrace: boolean, tacke: { Raspored.Tacka }): (Vector3?, string?)
	if tezinaBioma(biom, x, z) < K.MIN_TEZINA_BIOMA then
		return nil, nil
	end
	if not Raspored.dovoljnoDaleko(x, z, tacke, K.MIN_RAZMAK) then
		return nil, nil
	end
	if paziIgrace and blizuIgraca(x, z) then
		return nil, nil
	end
	local pogodak = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), zrakTlo)
	if not pogodak or pogodak.Normal.Y < K.MIN_NORMALA_Y then
		return nil, nil
	end
	-- slobodno: sferni zrak visoko odozgo do tla ne sme da udari drvo (ni krošnju), kamen, građevinu
	local start = pogodak.Position + Vector3.new(0, K.SLOBODNO_VISINA, 0)
	local prepreka = workspace:Spherecast(start, K.SLOBODNO_POLUPRECNIK, Vector3.new(0, -(K.SLOBODNO_VISINA - 0.3), 0), zrakPrepreke)
	if prepreka then
		return nil, nil
	end
	return pogodak.Position, Biomi.uTacki(x, z).zona
end

-- Traži mesto za jelu u pojasu (ili posebnom mestu). Vraća poziciju na tlu i zonu, ili nil.
local function nadjiMesto(biom: string, pojas: number, mestoIme: string?, paziIgrace: boolean, osim: Model?): (Vector3?, string?)
	local mesto = if mestoIme then K.MESTA[mestoIme] else nil
	local tacke = tackeJela(osim)
	for _ = 1, K.POKUSAJA_PO_JELI do
		local x, z
		if mesto then
			x, z = Raspored.tackaUMestu(mesto, rng)
		else
			x, z = Raspored.tackaUPojasu(biom, pojas, rng)
		end
		local poz, zona = proveriTacku(biom, x, z, paziIgrace, tacke)
		if poz then
			return poz, zona
		end
	end
	return nil, nil
end

-- Vidi li igrač koji stoji kod jele na `od` sledeću jelu na `ka` (visine `visinaKa`)?
local function vidiSe(od: Vector3, ka: Vector3, visinaKa: number): boolean
	local oko = od + Vector3.new(0, K.VISINA_OCIJU, 0)
	local cilj = ka + Vector3.new(0, visinaKa * K.VIDLJIVO_VISINA, 0)
	return workspace:Raycast(oko, cilj - oko, zrakVid) == nil
end

local function cfZa(m: Model, vrstaId: string, poz: Vector3): CFrame
	local lebdi = K.LEBDI[vrstaId] or (if m:GetAttribute("Lebdi") == true then K.LEBDI_PODRAZUMEVANO else 0)
	local y = poz.Y - K.UPUSTI_U_TLO + lebdi
	return CFrame.new(poz.X, y, poz.Z) * CFrame.Angles(0, rng() * 2 * math.pi, 0)
end

local function usidri(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

-- Roblox crta najviše 255 Highlight-a po igraču i broji i ugašene, a jela ima preko 250. Zato jela u šumi
-- NEMA Highlight, nego samo opis obrisa u atributima; klijent (JeleSumaKlijent) ga pravi za najbliže.
local function obrisUAtribute(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("Highlight") then
			if d.Name == "Obris" then
				m:SetAttribute("TD_ObrisBoja", d.OutlineColor)
				m:SetAttribute("TD_ObrisProvidnost", d.OutlineTransparency)
				m:SetAttribute("TD_ObrisIspuna", d.FillColor)
				m:SetAttribute("TD_ObrisIspunaProvidnost", d.FillTransparency)
				m:SetAttribute("TD_ObrisKrozSve", d.DepthMode == Enum.HighlightDepthMode.AlwaysOnTop)
			end
			d:Destroy()
		end
	end
end

local function napraviModel(vrstaId: string): Model
	local td = ServerStorage:FindFirstChild("TillDawn")
	local jele = td and td:FindFirstChild("Jele")
	local sablon = jele and jele:FindFirstChild("Jela_" .. vrstaId)
	local m: Model
	if sablon and sablon:IsA("Model") then
		m = sablon:Clone()
	else
		m = ZamenskiModel.napravi(vrstaId)
	end
	m.Name = "Jela_" .. vrstaId
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	usidri(m)
	obrisUAtribute(m)
	return m
end

------------------------------------------------------------------ nestajanje
local function blokiraj(st: Stanje)
	local k = kljuc(st.biom, st.mesto)
	local lista = blokirano[k] or {}
	blokirano[k] = lista
	table.insert(lista, os.clock() + K.PONOVO_NIKNE[1] + rng() * (K.PONOVO_NIKNE[2] - K.PONOVO_NIKNE[1]))
end

-- Skloni jelu iz šume. saPauzom = na tom mestu nova nikne tek posle PONOVO_NIKNE.
local function skloni(m: Model, saPauzom: boolean)
	local st = stanja[m]
	if not st then
		return
	end
	stanja[m] = nil
	if st.veza then
		st.veza:Disconnect()
	end
	if saPauzom then
		blokiraj(st)
	end
	JeleSuma.Nestala:Fire(m)
	if m.Parent then
		m:Destroy()
	end
end

------------------------------------------------------------------ nicanje
local function stvori(vrstaId: string, biom: string, pojas: number, poz: Vector3, mestoIme: string?): Model
	local m = napraviModel(vrstaId)
	local cf = cfZa(m, vrstaId, poz)
	m:SetAttribute("TD_Vrsta", vrstaId)
	m:SetAttribute("TD_Uid", HttpService:GenerateGUID(false))
	m:SetAttribute("TD_Biom", biom)
	m:SetAttribute("TD_Pojas", pojas)
	m:SetAttribute("TD_Budna", KonfigJela.mozeSePodici(vrstaId, jeDan()))
	m:PivotTo(cf)
	local st: Stanje = {
		model = m,
		uid = m:GetAttribute("TD_Uid") :: string,
		vrsta = vrstaId,
		biom = biom,
		pojas = pojas,
		mesto = mestoIme,
		cf = cf,
		ostavljena = nil,
		veza = nil,
	}
	stanja[m] = st
	-- neko drugi uništio model (npr. pogrešan Destroy) -> čisto stanje i kasnije nova
	st.veza = m.Destroying:Connect(function()
		if stanja[m] then
			skloni(m, true)
		end
	end)
	m.Parent = folder
	JeleSuma.Pojavila:Fire(m)
	return m
end

local function brojPoVrsti(): { [string]: number }
	local b: { [string]: number } = {}
	for _, st in stanja do
		b[st.vrsta] = (b[st.vrsta] or 0) + 1
	end
	return b
end

local function nikni(biom: string, pojas: number, mestoIme: string?, paziIgrace: boolean): Model?
	local poz, zona = nadjiMesto(biom, pojas, mestoIme, paziIgrace, nil)
	if not poz then
		return nil
	end
	local id = Raspored.izaberiVrstu(biom, pojas, dobaDan(), rng, { zona = zona, brojPoVrsti = brojPoVrsti() })
	if not id then
		return nil
	end
	return stvori(id, biom, pojas, poz, mestoIme)
end

-- Jedan lanac: vrh na slučajnom mestu u svom pojasu, pa ka centru jeftinije jele, svaka na
-- mestu odakle se vidi prethodno postavljena (vrednija). Vraća koliko jela je niklo.
local function rastiLanac(biom: string, paziIgrace: boolean, maxNovih: number): number
	local pojasVrha = Raspored.pojasVrha(rng)
	local poz = nadjiMesto(biom, pojasVrha, nil, paziIgrace, nil)
	if not poz then
		return 0
	end
	-- bez zone: vrste posebnih mesta (Galaxy Fir) niču samo u svom mestu (K.MESTA), ne u lancima.
	-- 16.12. proba: lanci na čistini dali su 3 Galaxy Fir odjednom.
	local vrh, jeftinije = Raspored.planLanca(biom, pojasVrha, dobaDan(), rng, { zona = nil, brojPoVrsti = brojPoVrsti() })
	if not vrh then
		return 0
	end
	stvori(vrh, biom, pojasVrha, poz, nil)
	local n = 1
	local naslednik: Vector3 = poz
	local visina = (KonfigJela.retkost(vrh) :: KonfigJela.Retkost).visina
	local tacke = tackeJela(nil)
	for i = #jeftinije, 1, -1 do
		if n >= maxNovih then
			break
		end
		local id = jeftinije[i]
		local v = KonfigJela.VRSTE[id]
		local nadjeno: Vector3? = nil
		local nadjenPojas = 1
		for _ = 1, K.POKUSAJA_PO_JELI do
			local x, z = Raspored.sledecaTacka(naslednik.X, naslednik.Z, rng, -1)
			local pojas = KonfigJela.pojasZaDaljinu(math.sqrt(x * x + z * z))
			if not pojas or pojas < v.pojasOd then
				continue
			end
			local p = proveriTacku(biom, x, z, paziIgrace, tacke)
			if p and vidiSe(p, naslednik, visina) then
				nadjeno = p
				nadjenPojas = pojas
				break
			end
		end
		if not nadjeno then
			break -- dalje ka centru nema mesta sa pogledom; lanac je kraći
		end
		local p = nadjeno :: Vector3
		stvori(id, biom, nadjenPojas, p, nil)
		table.insert(tacke, { x = p.X, z = p.Z })
		naslednik = p
		visina = KonfigJela.RETKOSTI[v.retkost].visina
		n += 1
	end
	return n
end

-- Popuni šumu do ciljanog broja. budzet = najviše novih jela sad (nil = koliko treba).
local function popuni(budzet: number?)
	osveziZrake()
	local sad = os.clock()
	local brojac: { [string]: number } = {}
	for _, st in stanja do
		local k = kljuc(st.biom, st.mesto)
		brojac[k] = (brojac[k] or 0) + 1
	end
	local function slobodno(k: string, cilj: number): number
		local cekaju = 0
		local lista = blokirano[k]
		if lista then
			for i = #lista, 1, -1 do
				if lista[i] <= sad then
					table.remove(lista, i)
				else
					cekaju += 1
				end
			end
		end
		return cilj - (brojac[k] or 0) - cekaju
	end

	local igraca = math.max(1, #Players:GetPlayers())
	local paziIgrace = not prvoPunjenje
	local ostalo = budzet or math.huge
	for _, biom in K.AKTIVNI_BIOMI do
		for ime, mesto in K.MESTA do
			if mesto.biom == biom then
				local n = slobodno(kljuc(biom, ime), mesto.broj)
				for _ = 1, math.min(n, ostalo) do
					if nikni(biom, mesto.pojas, ime, paziIgrace) then
						ostalo -= 1
					end
				end
			end
		end
		local cilj = 0
		for pojas = 1, #KonfigJela.POJASI do
			cilj += Raspored.ciljaniBroj(pojas, dobaDan(), igraca)
		end
		local n = slobodno(kljuc(biom, nil), cilj)
		local promasaji = 0
		while n > 0 and ostalo > 0 and promasaji < 5 do
			local novih = rastiLanac(biom, paziIgrace, math.min(n, ostalo))
			if novih == 0 then
				promasaji += 1
			end
			n -= novih
			ostalo -= novih
		end
	end
	prvoPunjenje = false
end

------------------------------------------------------------------ javni API
function JeleSuma.biomJele(jela: Model): string?
	local st = stanja[jela]
	if st then
		return st.biom
	end
	local b = jela:GetAttribute("TD_Biom")
	return if type(b) == "string" then b else nil
end

function JeleSuma.jele(): { Model }
	local t = {}
	for m in stanja do
		table.insert(t, m)
	end
	return t
end

function JeleSuma.ukloni(jela: Model)
	skloni(jela, true)
end

function JeleSuma.vrati(jela: Model): boolean
	local st = stanja[jela]
	if not st or nosiSe(jela) then
		return false
	end
	-- isteklo joj doba (noćna u zoru): ne vraća se, na njenom mestu nikne nova
	if not Raspored.pripadaDobu(st.vrsta, dobaDan()) then
		skloni(jela, false)
		return true
	end
	osveziZrake()
	local poz = nadjiMesto(st.biom, st.pojas, st.mesto, true, jela)
	if not poz then
		skloni(jela, true)
		return true
	end
	usidri(jela)
	local cf = cfZa(jela, st.vrsta, poz)
	jela:PivotTo(cf)
	st.cf = cf
	st.ostavljena = nil
	if jela.Parent ~= folder then
		jela.Parent = folder
	end
	JeleSuma.Pojavila:Fire(jela)
	return true
end

function JeleSuma.stvoriProbu(vrstaId: string, pozicija: Vector3?): Model?
	if not RunService:IsStudio() or not KonfigJela.vrsta(vrstaId) then
		return nil
	end
	local poz: Vector3
	if pozicija then
		poz = pozicija
	else
		local p = Players:GetPlayers()[1]
		local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		osveziZrake()
		local napred = root.Position + root.CFrame.LookVector * 8
		local pog = workspace:Raycast(napred + Vector3.new(0, 50, 0), Vector3.new(0, -200, 0), zrakTlo)
		poz = if pog then pog.Position else napred - Vector3.new(0, 3, 0)
	end
	local biom = Biomi.biom(poz.X, poz.Z)
	local pojas = KonfigJela.pojasZaDaljinu(math.sqrt(poz.X * poz.X + poz.Z * poz.Z)) or 1
	return stvori(vrstaId, if biom == "Baza" then "Sever" else biom, pojas, poz, nil)
end

------------------------------------------------------------------ doba i provera
local function promenaDoba()
	local dan = dobaDan()
	local budnaDan = jeDan()
	for m, st in stanja do
		if not Raspored.pripadaDobu(st.vrsta, dan) and not nosiSe(m) then
			skloni(m, false)
		else
			m:SetAttribute("TD_Budna", KonfigJela.mozeSePodici(st.vrsta, budnaDan))
		end
	end
	popuni(nil)
end

local function proveri()
	local sad = os.clock()
	local dan = dobaDan()
	for m, st in stanja do
		if m.Parent == nil then
			skloni(m, true)
			continue
		end
		if nosiSe(m) then
			st.ostavljena = nil
			continue
		end
		local poz = m:GetPivot().Position
		if poz.Y < K.PALA_ISPOD_Y then
			JeleSuma.vrati(m)
		elseif not Raspored.pripadaDobu(st.vrsta, dan) then
			skloni(m, false) -- ispuštena posle kraja svog doba
		elseif (poz - st.cf.Position).Magnitude > K.POMERENA_STUDOVA then
			if not st.ostavljena then
				st.ostavljena = sad
			elseif sad - st.ostavljena >= K.VRATI_POSLE_SEKUNDI then
				JeleSuma.vrati(m)
			end
		else
			st.ostavljena = nil
		end
	end
	popuni(K.MAX_NOVIH_PO_PROVERI)
end

local function poveziCiklus()
	-- T4 možda još ne postoji: čekaj ga kratko, bez blokiranja
	local tdS = ServerScriptService:FindFirstChild("TillDawn")
	local f = tdS and tdS:WaitForChild("Ciklus", 30)
	local modul = f and f:WaitForChild("Ciklus", 10)
	if not (modul and modul:IsA("ModuleScript")) then
		return
	end
	local ok, Ciklus = pcall(require, modul)
	if ok and type(Ciklus) == "table" and type((Ciklus :: any).Sumrak) == "table" then
		(Ciklus :: any).Sumrak:Connect(function()
			sumrak = true
			promenaDoba()
		end)
	end
end

function JeleSuma.pokreni()
	if pokrenuto then
		return
	end
	pokrenuto = true

	local f = workspace:FindFirstChild("TillDawn_Jele")
	if not f then
		local novi = Instance.new("Folder")
		novi.Name = "TillDawn_Jele"
		novi.Parent = workspace
		f = novi
	end
	folder = f :: Folder

	TD:GetAttributeChangedSignal("Faza"):Connect(function()
		sumrak = false
		promenaDoba()
	end)
	task.spawn(poveziCiklus)

	popuni(nil)
	task.spawn(function()
		while true do
			task.wait(K.PROVERA_SEKUNDI)
			local ok, greska = pcall(proveri)
			if not ok then
				warn("JeleSuma.proveri: " .. tostring(greska))
			end
		end
	end)
end

return JeleSuma
