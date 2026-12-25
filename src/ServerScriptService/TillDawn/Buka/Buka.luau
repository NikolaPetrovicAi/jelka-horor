--!strict
--[[
	BUKA  (ModuleScript "Buka" u ServerScriptService.TillDawn.Buka) — nit B skrivalice, samo server

	Server računa buku tragača iz PREĐENOG PUTA lika (pozicija svakih 0,1 s), ne veruje klijentu:
	korak se broji posle svakih ~5 studova puta, jačina po brzini (trk > hod > čučanj = skoro ništa).
	Čučanj važi samo ako je atribut TD_Cucanj (T5) I lik zaista ide sporo.
	Granje: server zna gde su mlade/obične jele i žbunje (workspace.Mapa.Objekti, atribut "Vrsta");
	kad tragač ide kroz njih, šuška (buka za čuvara + remote Buka_Granje: zvuk šuškanja i skok merača buke).
	Brojke: ReplicatedStorage.TillDawn.Buka.KonfigBuke, čiste funkcije: BukaLogika.

	API:
	  Buka.pokreni()
	  Buka.prijavi(pozicija: Vector3, jacina: number 0..1, izvor: Player?, vrsta: string?, domet: number?) -> boolean
	      -- bilo koji zvuk. vrsta: "Korak" | "Granje" | "Doskok" | "Vadjenje" | "Pucanje" | "Powerup" | nil; domet = studova umesto po jačini;
	      -- false = zvuka nema (utišao ga powerup)
	  Buka.filter = fn(pozicija, jacina, izvor, vrsta) -> (pozicija?, jacina, izvor)   -- postavlja tema Powerupi; nil = tišina
	  Buka.sluh = fn(cuvar) -> number          -- množilac dometa sluha, postavlja PomocCuvara (slušanje u mestu)
	  Buka.cuje(cuvar, pozCuvara, pozicija, jacina, domet?) -> boolean   -- jedino pravilo ko šta čuje (i bot čuvar)
	  Buka.poslednja(igrac) -> number          -- jačina poslednjeg koraka tog igrača (0 = tih)
	  Buka.brzina(igrac) -> number             -- horizontalna brzina koju server meri (studova/s)
	Signal (Osnova.Signal):
	  Buka.Zvuk(pozicija, jacina, izvor: Player?, domet: number?)
	Remote BukaTalas (URE) ide SAMO klijentima čuvara (TD_Uloga == "Cuvar") koji su u dometu:
	  (pozicija: Vector3, jacina: number); "Pucanje" umesto toga ide kao Cuvar_Znak. Zvuk samog čuvara se ne šalje.

	Ko pravi buku: igrači i botovi (Ucesnici.svi) sa TD_Uloga == "Tragac" i TD_Stanje "Aktivan" (oboren "Pao" puzi tiho).
	Dok runda ne postoji (workspace atribut TD_Runda_Faza == nil): svi koji nisu čuvar (proba u Studiju).
	Studio: workspace:SetAttribute("TD_BukaProba", true) -> svaki zvuk se vidi kao providna kugla dometa.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Deljeno = TD:WaitForChild("Buka")
local K = require(Deljeno:WaitForChild("KonfigBuke"))
local L = require(Deljeno:WaitForChild("BukaLogika"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local OsnovaServer = SSS:WaitForChild("TillDawn"):WaitForChild("Osnova")
local RemotesServer = require(OsnovaServer:WaitForChild("RemotesServer"))

local Buka = {}
Buka.Zvuk = Signal.novi()
Buka.filter = nil :: ((Vector3, number, Player?, string?) -> (Vector3?, number, Player?))?
Buka.sluh = nil :: ((Player) -> number)?

------------------------------------------------------------------ uloge
local function cuvari(): { Player }
	local l = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("TD_Uloga") == "Cuvar" then
			l[#l + 1] = p
		end
	end
	return l
end

-- "Aktivan" | "Pao" | nil (ne pravi buku)
local function stanjeBuke(igrac: Player): string?
	local uloga = igrac:GetAttribute("TD_Uloga")
	local stanje = igrac:GetAttribute("TD_Stanje")
	if workspace:GetAttribute("TD_Runda_Faza") == nil then
		-- nema runde (proba): svi osim čuvara
		if uloga == "Cuvar" or stanje == "Ispao" then
			return nil
		end
		return if stanje == "Pao" then "Pao" else "Aktivan"
	end
	if uloga ~= "Tragac" then
		return nil
	end
	if stanje == "Aktivan" or stanje == "Pao" then
		return stanje :: string
	end
	return nil
end

------------------------------------------------------------------ prikaz za probu u Studiju
local function kuglaProbe(pozicija: Vector3, jacina: number)
	local d = L.domet(jacina, K)
	if d < 0.5 then
		return
	end
	local p = Instance.new("Part")
	p.Name = "TD_BukaProba"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * d * 2
	p.Position = pozicija
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.ForceField
	p.Color = Color3.fromHSV(0.12 - 0.12 * jacina, 0.9, 1)
	p.Transparency = 0.4
	p.Parent = workspace
	Debris:AddItem(p, 0.6)
end

------------------------------------------------------------------ prijava zvuka
function Buka.cuje(cuvar: Player, ja: Vector3, pozicija: Vector3, jacina: number, domet: number?): boolean
	local sluh = Buka.sluh
	local d = domet or L.domet(jacina, K) * (if sluh then sluh(cuvar) else 1)
	return (ja - pozicija).Magnitude <= d
end

function Buka.prijavi(pozicija: Vector3, jacina: number, izvor: Player?, vrsta: string?, domet: number?): boolean
	if typeof(pozicija) ~= "Vector3" or type(jacina) ~= "number" or jacina ~= jacina then
		return false
	end
	local filter = Buka.filter
	if filter then
		local p, j, i = filter(pozicija, jacina, izvor, vrsta)
		if not p then
			return false
		end
		pozicija, jacina, izvor = p, j, i
	end
	jacina = math.clamp(jacina, 0, 1)
	if jacina <= 0 then
		return false
	end
	Buka.Zvuk:Fire(pozicija, jacina, izvor, domet)
	for _, c in cuvari() do
		if c == izvor then
			continue
		end
		local lik = c.Character
		local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			if Buka.cuje(c, hrp.Position, pozicija, jacina, domet) then
				if vrsta == "Pucanje" then
					RemotesServer.posalji("Cuvar_Znak", c, vrsta, pozicija)
				else
					RemotesServer.posalji("BukaTalas", c, pozicija, jacina)
				end
			end
		end
	end
	if RunService:IsStudio() and workspace:GetAttribute("TD_BukaProba") == true then
		kuglaProbe(pozicija, jacina)
	end
	return true
end

------------------------------------------------------------------ granje: gde su (server zna celu mapu)
type Grana = { x: number, z: number, vrsta: string, sk: number, model: Instance }
local CELIJA = 32
local celije: { [number]: { Grana } } = {}
local poModelu: { [Instance]: boolean } = {}
local brojGrana = 0

local function kljuc(cx: number, cz: number): number
	return cx * 65536 + cz
end

local function dodajGranu(m: Instance)
	if poModelu[m] or not m:IsA("Model") then
		return
	end
	local vrsta = m:GetAttribute("Vrsta")
	if type(vrsta) ~= "string" or not K.GRANJE_VRSTE[vrsta] then
		return
	end
	local model = m :: Model
	local ok, pivot = pcall(model.GetPivot, model)
	if not ok then
		return
	end
	local okS, s = pcall(model.GetScale, model)
	local sk = if okS and type(s) == "number" and s > 0 then s else 1
	local p = (pivot :: CFrame).Position
	local g: Grana = { x = p.X, z = p.Z, vrsta = vrsta, sk = sk, model = model }
	local k = kljuc(math.floor(p.X / CELIJA), math.floor(p.Z / CELIJA))
	local c = celije[k]
	if not c then
		c = {}
		celije[k] = c
	end
	table.insert(c, g)
	poModelu[model] = true
	brojGrana += 1
end

local function indeksiraj()
	local mapa = workspace:WaitForChild("Mapa", 60)
	local objekti = mapa and mapa:WaitForChild("Objekti", 60)
	if not objekti then
		warn("[TillDawn Buka] nema workspace.Mapa.Objekti: granje ne pravi buku")
		return
	end
	objekti.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(dodajGranu, d)
		end
	end)
	for i, d in objekti:GetDescendants() do
		if d:IsA("Model") then
			dodajGranu(d)
		end
		if i % 4000 == 0 then
			task.wait()
		end
	end
	print(("[TillDawn Buka] granje: %d jela i žbunova"):format(brojGrana))
end

local function uGranju(x: number, z: number): boolean
	local cx0, cx1 = math.floor((x - 20) / CELIJA), math.floor((x + 20) / CELIJA)
	local cz0, cz1 = math.floor((z - 20) / CELIJA), math.floor((z + 20) / CELIJA)
	for cx = cx0, cx1 do
		for cz = cz0, cz1 do
			local c = celije[kljuc(cx, cz)]
			if c then
				for _, g in c do
					if L.uGranju(x - g.x, z - g.z, g.vrsta, g.sk, K) and g.model.Parent ~= nil then
						return true
					end
				end
			end
		end
	end
	return false
end

------------------------------------------------------------------ merenje kretanja
type Pracenje = {
	poz: Vector3?,
	brzina: number,
	put: number, -- pređeno od poslednjeg koraka
	pad: number, -- slobodan pad koji traje
	granjeDo: number, -- os.clock do kad ne šuška ponovo
	poslednja: number,
}
local pracenje: { [Player]: Pracenje } = {}

local function stanjeZa(igrac: Player): Pracenje
	local s = pracenje[igrac]
	if not s then
		s = { poz = nil, brzina = 0, put = 0, pad = 0, granjeDo = 0, poslednja = 0 }
		pracenje[igrac] = s
	end
	return s
end

function Buka.poslednja(igrac: Player): number
	local s = pracenje[igrac]
	return if s then s.poslednja else 0
end

function Buka.brzina(igrac: Player): number
	local s = pracenje[igrac]
	return if s then s.brzina else 0
end

local function uzorak(igrac: Player, s: Pracenje, dt: number)
	local st = stanjeBuke(igrac)
	local lik = igrac.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	if not st or not hrp or not hum or hum.Health <= 0 then
		s.poz, s.brzina, s.put, s.pad, s.poslednja = nil, 0, 0, 0, 0
		return
	end
	local poz = hrp.Position
	local stara = s.poz
	s.poz = poz
	if not stara then
		return
	end
	local d = poz - stara
	local hor = Vector3.new(d.X, 0, d.Z).Magnitude
	if hor > K.TELEPORT_PRAG or math.abs(d.Y) > K.TELEPORT_PRAG then
		s.put, s.pad = 0, 0 -- teleport (spawn, prebacivanje u biom)
		return
	end
	s.brzina += (hor / dt - s.brzina) * K.GLATKOST
	local brzina = s.brzina
	local cuci = igrac:GetAttribute("TD_Cucanj") == true

	-- doskok posle slobodnog pada
	local vy = d.Y / dt
	if vy < -20 then
		s.pad += -d.Y
	else
		if s.pad >= K.DOSKOK_PAD and st == "Aktivan" then
			Buka.prijavi(poz, K.BUKA_DOSKOK, igrac, "Doskok")
			s.poslednja = K.BUKA_DOSKOK
		end
		s.pad = 0
	end

	-- koraci (puzanje je sporo: niži prag i kraći korak)
	local minBrzina = if st == "Pao" then K.MIN_BRZINA_PUZANJE else K.MIN_BRZINA
	if brzina < minBrzina then
		s.put = 0
		s.poslednja = 0
	else
		s.put += hor
		local duz = if st == "Pao" then K.KORAK_PUZANJE else L.duzinaKoraka(brzina, cuci, K)
		if s.put >= duz then
			s.put -= duz
			if s.put > duz then
				s.put = 0
			end
			local j = if st == "Pao" then K.BUKA_PUZANJE else L.jacinaKoraka(brzina, cuci, K)
			s.poslednja = j
			Buka.prijavi(poz - Vector3.new(0, 2.5, 0), j, igrac, "Korak")
		end
	end

	-- granje
	if st == "Aktivan" and brojGrana > 0 then
		local sada = os.clock()
		if sada >= s.granjeDo then
			local j = L.jacinaGranja(brzina, cuci, K)
			if j > 0 and uGranju(poz.X, poz.Z) then
				s.granjeDo = sada + K.GRANJE_PAUZA
				if not Buka.prijavi(poz, j, igrac, "Granje") then
					return -- powerup: granje se ne čuje nikome
				end
				-- zvuk šuškanja: igrač koji prolazi + drugi tragači blizu (čuvar ga ne dobija, on ima talas)
				for _, p in Players:GetPlayers() do
					if p == igrac then
						RemotesServer.posalji("Buka_Granje", p, j, poz, igrac.UserId)
					elseif p:GetAttribute("TD_Uloga") ~= "Cuvar" then
						local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if h and (h.Position - poz).Magnitude <= K.GRANJE_ZVUK_DOMET then
							RemotesServer.posalji("Buka_Granje", p, j, poz, igrac.UserId)
						end
					end
				end
			end
		end
	end
end

local akum = 0
local function korak(dt: number)
	akum += dt
	if akum < K.UZORAK_SEKUNDI then
		return
	end
	local proteklo = akum
	akum = 0
	for _, p in Ucesnici.svi() do
		uzorak(p, stanjeZa(p), proteklo)
	end
end

------------------------------------------------------------------ pokretanje
local pokrenut = false
function Buka.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	Players.PlayerRemoving:Connect(function(p)
		pracenje[p] = nil
	end)
	Ucesnici.BotUklonjen:Connect(function(p)
		pracenje[p] = nil
	end)
	RunService.Heartbeat:Connect(korak)
	task.spawn(indeksiraj)
end

return Buka
