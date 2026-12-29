--!strict
--[[
	RUNDA  (ModuleScript "Runda" u ServerScriptService.TillDawn.Runda) – nit R, srce skrivalice

	Tok (Nikola 19.–20.12.; nema ciklusa dan/noć):
	  Plac (dan, 40 s; čeka bar MIN_PRAVIH pravih igrača; botovi popune do MIN_UCESNIKA)  ->  Glasanje (15 s, 2 random bioma, ekran na placu)
	  ->  Noc (odjednom noć, svi u izglasan biom: čuvar na sredini, tragači raštrkani)
	  ->  Svitanje (zadnjih 30 s od 3 min)  ->  Kraj (5 s ekran pobede)  ->  svi nazad na plac (dan)
	Pobeda: bar 1 tragač nije ispao kad svane = "Tragaci"; nijedan tragač nije Aktivan = "Cuvar".
	Od KonfigRunde.POLA_OD tragača naviše čuvaru je u zoru dovoljna bar polovina (uhvaćeni + oni koji leže).
	Igrač koji uđe usred runde čeka na placu. Igrač van runde ne izlazi iz baze; u rundi ne izlazi iz bioma
	(server ga vraća). Brojke: ReplicatedStorage.TillDawn.Runda.KonfigRunde.

	API (docs/API_UGOVOR.md, Runda):
	  Runda.faza() -> "Plac"|"Glasanje"|"Noc"|"Svitanje"|"Kraj"     Runda.biom() -> string ("" van runde)
	  Runda.uloga(igrac) -> "Plac"|"Tragac"|"Cuvar"                  Runda.ucesnici() -> { Player } (još u rundi)
	  Runda.premesti(igrac, oko: Vector3?, daljina) -> Vector3?       (powerupi: prebaci tragača na slobodno tlo)
	  Runda.cuvar() -> Player?                                        Runda.ispadni(igrac, razlog?) (tragač napušta rundu -> plac)
	  Signali: Pocela(biom, cuvar: Player?, tragaci: { Player }), Svice(), Zavrsena(pobednik "Tragaci"|"Cuvar"),
	           FazaPromenjena(faza), Preskocio(igrac) (sam izašao iz runde dugmetom "Leave round")
	Atributi: vidi ReplicatedStorage.TillDawn.Runda.RundaKlijent.

	Veze sa drugim temama (sve opcione, rade i bez njih):
	  Skrivanje.Ispao(igrac) -> Runda.ispadni;  TD_Stanje (B) čita se za kraj runde.
	  Cuvar.postavi(igrac) na početku noći, Cuvar.skini(igrac) pre povratka na plac.
	  Plac.naPlac(igrac) vraća na plac. Profil polje brojacCuvar (šema v2, nit P), dok ga nema – u memoriji.

	Samo Studio: workspace atribut TD_Runda_Preskoci = true -> odmah sledeća faza (Plac kreće i sa 1 igračem;
	u noći prvo skoči na svitanje, pa na kraj). TD_Runda_Min = broj -> drugi minimum igrača za probu.
	TD_Runda_Botova = broj botova, TD_Runda_Cuvar = "Bot" | "Igrac".
	TD_Runda_Prijatelji = true -> svi pravi igrači su prijatelji (test igrači u Studiju nemaju prave naloge).
	Ili Command Bar (Server): require(game.ServerScriptService.TillDawn.Runda.Runda).preskoci()
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Provera = require(Osnova:WaitForChild("Provera"))
local RundaMapa = TD:WaitForChild("Runda")
local K = require(RundaMapa:WaitForChild("KonfigRunde"))
local L = require(RundaMapa:WaitForChild("RundaLogika"))
local Biomi = require(RS:WaitForChild("Biomi"))
local TutorijalLogika = require(TD:WaitForChild("Tutorijal"):WaitForChild("TutorijalLogika"))
local BotoviMapa = TD:WaitForChild("Botovi")
local Ucesnici = require(BotoviMapa:WaitForChild("Ucesnici"))
local BotLogika = require(BotoviMapa:WaitForChild("BotLogika"))

local SSS_TD = SSS:WaitForChild("TillDawn")
local OsnovaS = SSS_TD:WaitForChild("Osnova")
local RemotesServer = require(OsnovaS:WaitForChild("RemotesServer"))
local Profili = require(OsnovaS:WaitForChild("Profili"))

type Uloga = "Plac" | "Tragac" | "Cuvar"
type Faza = "Plac" | "Glasanje" | "Noc" | "Svitanje" | "Kraj"

local Runda = {}

Runda.Pocela = Signal.novi()
Runda.Svice = Signal.novi()
Runda.Zavrsena = Signal.novi()
Runda.FazaPromenjena = Signal.novi()
Runda.Preskocio = Signal.novi()

------------------------------------------------------------------ stanje
local faza: Faza = "Plac"
local biom = ""
local uloge: { [Player]: Uloga } = {} -- samo igrači koji su JOŠ u rundi
local cuvarIgrac: Player? = nil
local cuvarOtisao = false
local naPocetku, ispalo, otislo = 0, 0, 0 -- tragači ove runde: ukupno, uhvaćeni, sami izašli
-- svi iz ove runde, za ekran kraja (TD_Runda_Ishod); stanje = "" dok je igrač u rundi
local spisak: { { igrac: Player, id: number, ime: string, stanje: string } } = {}
local opcije: { string } = {}
local glasovi: { [Player]: string } = {}
local brojacMem: { [number]: number } = {} -- UserId -> runde bez čuvara (dok šema v2 nema polje)
local poslednjaPoz: { [Player]: Vector3 } = {}
local uPrelazu: { [Player]: boolean } = {} -- ne proveravaj granice dok se prebacuje
local umro: { [Player]: boolean } = {}
local preskoci = false
local brojRunde = 0
local pokrenut = false
local rng = Random.new()

local function sada(): number
	return workspace:GetServerTimeNow()
end

------------------------------------------------------------------ teme drugih niti (opcione, bez čekanja)
local function tema(ime: string): any
	local folder = SSS_TD:FindFirstChild(ime)
	local modul = folder and folder:FindFirstChild(ime)
	if modul and modul:IsA("ModuleScript") then
		local ok, m = pcall(require, modul)
		if ok then
			return m
		end
		warn("[TillDawn Runda] ne mogu da učitam " .. ime .. ": " .. tostring(m))
	end
	return nil
end

local function pozovi(imeTeme: string, funkcija: string, ...: any)
	local m = tema(imeTeme)
	local f = m and m[funkcija]
	if type(f) == "function" then
		local ok, greska = pcall(f, ...)
		if not ok then
			warn("[TillDawn Runda] " .. imeTeme .. "." .. funkcija .. ": " .. tostring(greska))
		end
	end
end

------------------------------------------------------------------ API

function Runda.faza(): Faza
	return faza
end

function Runda.biom(): string
	return biom
end

function Runda.uloga(igrac: Player): Uloga
	return uloge[igrac] or "Plac"
end

function Runda.ucesnici(): { Player }
	local t = {}
	for p in uloge do
		table.insert(t, p)
	end
	return t
end

function Runda.cuvar(): Player?
	return cuvarIgrac
end

function Runda.preskoci()
	if not RunService:IsStudio() then
		warn("[TillDawn Runda] preskoci() radi samo u Studiju")
		return
	end
	preskoci = true
end

------------------------------------------------------------------ atributi

local function postaviFazu(f: Faza, kraj: number)
	faza = f
	workspace:SetAttribute("TD_Runda_Faza", f)
	workspace:SetAttribute("TD_Runda_FazaKraj", kraj)
	-- stari atribut (JeleSuma, TrgLomaca, Nosenje čitaju "Dan"/"Noc"); FazaKraj ostaje 0 da se stari tajmer ne vidi
	TD:SetAttribute("Faza", if f == "Noc" or f == "Svitanje" then "Noc" else "Dan")
	Runda.FazaPromenjena:Fire(f)
end

local function postaviUlogu(igrac: Player, u: Uloga)
	if u == "Plac" then
		uloge[igrac] = nil
	else
		uloge[igrac] = u
	end
	igrac:SetAttribute("TD_Uloga", u)
end

local function stanjeIgraca(igrac: Player): string?
	local s = igrac:GetAttribute("TD_Stanje")
	return if type(s) == "string" then s else nil
end

local function stanjaTragaca(): { string? }
	local t: { string? } = {}
	for p, u in uloge do
		if u == "Tragac" then
			table.insert(t, stanjeIgraca(p) or "Aktivan")
		end
	end
	return t
end

-- Tragač nestaje iz runde. Ko sam izađe dok stoji ne računa se nikome; ko izađe dok leži računa se kao uhvaćen.
local function prebrojIspalog(igrac: Player, sam: boolean)
	local svojevoljno = sam and stanjeIgraca(igrac) ~= "Pao"
	if svojevoljno then
		otislo += 1
	else
		ispalo += 1
	end
	for _, x in spisak do
		if x.igrac == igrac then
			x.stanje = if svojevoljno then "Otisao" else "Uhvacen"
		end
	end
end

local function osveziBrojTragaca()
	local ziv = 0
	for p, u in uloge do
		if u == "Tragac" and stanjeIgraca(p) ~= "Ispao" then
			ziv += 1
		end
	end
	workspace:SetAttribute("TD_Runda_Preostalo", ziv)
	workspace:SetAttribute("TD_Runda_Uhvaceno", L.uhvaceno(stanjaTragaca(), ispalo))
	workspace:SetAttribute("TD_Runda_Treba", L.treba(naPocetku, otislo, K))
end

local function upisiGlasove()
	local broj = L.prebrojGlasove(opcije, glasovi)
	local t = {}
	for _, o in opcije do
		table.insert(t, tostring(broj[o] or 0))
	end
	workspace:SetAttribute("TD_Runda_Glasovi", table.concat(t, ","))
end

------------------------------------------------------------------ brojač za čuvara (šema v2: profil.brojacCuvar)

local function brojacZa(igrac: Player): number
	local prof: any = Profili.dohvati(igrac)
	local v = prof and prof.brojacCuvar
	if type(v) == "number" then
		return v
	end
	return brojacMem[igrac.UserId] or 0
end

local function postaviBrojac(igrac: Player, n: number)
	brojacMem[igrac.UserId] = n
	local prof: any = Profili.dohvati(igrac)
	if prof and type(prof.brojacCuvar) == "number" then
		Profili.izmeni(igrac, function(p: any)
			p.brojacCuvar = n
		end)
	end
end

------------------------------------------------------------------ prostor

local function zrakTla(): RaycastParams
	local params = RaycastParams.new()
	params.IgnoreWater = true
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	if teren then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { teren }
	else
		local iskljuci: { Instance } = {}
		for _, p in Ucesnici.svi() do
			if p.Character then
				table.insert(iskljuci, p.Character)
			end
		end
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = iskljuci
	end
	return params
end

local function zrakPrepreka(): RaycastParams
	local iskljuci: { Instance } = {}
	for _, p in Ucesnici.svi() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	local jele = workspace:FindFirstChild("TillDawn_Jele")
	if jele then
		table.insert(iskljuci, jele)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = iskljuci
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

-- Visina slobodnog tla u (x, z): nil ako nema tla ili tu stoji nešto čvrsto (stena, kuća).
local function slobodnoTlo(x: number, z: number, tlo: RaycastParams, prepreke: RaycastParams): number?
	local r = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), tlo)
	if not r then
		return nil
	end
	local y = r.Position.Y
	local gore = workspace:Raycast(Vector3.new(x, y + 60, z), Vector3.new(0, -62, 0), prepreke)
	if gore and gore.Position.Y > y + 2 then
		return nil
	end
	-- ništa čvrsto u kutiji oko igrača (zid kapele, ograda, stena pored tačke)
	local preklop = OverlapParams.new()
	preklop.FilterType = Enum.RaycastFilterType.Exclude
	preklop.FilterDescendantsInstances = prepreke.FilterDescendantsInstances
	preklop.RespectCanCollide = true
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	for _, deo in workspace:GetPartBoundsInBox(CFrame.new(x, y + 4.5, z), Vector3.new(14, 7, 14), preklop) do
		if deo:IsA("Terrain") or (teren and deo:IsDescendantOf(teren)) then
			continue
		end
		return nil
	end
	return y
end

local function prebaci(igrac: Player, cilj: Vector3, gledaKa: Vector3?, cekajUcitavanje: number?)
	local lik = igrac.Character
	local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not lik or not koren then
		return
	end
	uPrelazu[igrac] = true
	local najduze = cekajUcitavanje or 6
	if najduze > 0 then
		pcall(function()
			igrac:RequestStreamAroundAsync(cilj, najduze)
		end)
	end
	if lik.Parent and igrac.Character == lik then
		local ka = gledaKa or (cilj + Vector3.new(0, 0, -1))
		local cf = CFrame.lookAt(cilj, Vector3.new(ka.X, cilj.Y, ka.Z))
		lik:PivotTo(cf)
		koren.AssemblyLinearVelocity = Vector3.zero
		poslednjaPoz[igrac] = cilj
	end
	task.delay(1.5, function()
		uPrelazu[igrac] = nil
	end)
end

local function naPlac(igrac: Player)
	if Ucesnici.jeBot(igrac) then
		uloge[igrac], poslednjaPoz[igrac], uPrelazu[igrac], umro[igrac] = nil, nil, nil, nil
		pozovi("Botovi", "ukloni", igrac) -- bot nema plac
		return
	end
	uPrelazu[igrac] = true
	local Plac = tema("Plac")
	if Plac and type(Plac.naPlac) == "function" then
		pcall(Plac.naPlac, igrac)
	end
	poslednjaPoz[igrac] = nil
	task.delay(1.5, function()
		uPrelazu[igrac] = nil
	end)
end

-- Powerupi (Lost Path, Last Breath): prebaci tragača na slobodno tlo u biomu runde.
-- oko = nil: bilo gde u biomu, najmanje `daljina` od čuvara. Inače na `daljina` studova od tačke oko.
-- Vraća novu poziciju ili nil (nema mesta, ništa se ne menja). Ne čeka: prebacivanje ide u pozadini.
function Runda.premesti(igrac: Player, oko: Vector3?, daljina: number): Vector3?
	if biom == "" or uPrelazu[igrac] then
		return nil
	end
	local lik = cuvarIgrac and cuvarIgrac.Character
	local kc = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tlo, prepreke = zrakTla(), zrakPrepreka()
	for i = 1, 80 do
		local x, z
		if oko then
			local a = rng:NextNumber(0, 2 * math.pi)
			local d = daljina * (if i <= 40 then 1 else rng:NextNumber(0.7, 1.3))
			x, z = oko.X + math.cos(a) * d, oko.Z + math.sin(a) * d
		else
			x, z = L.tacka(biom, rng:NextNumber(-K.TRAGAC_UGAO, K.TRAGAC_UGAO), rng:NextNumber(K.TRAGAC_R_MIN, K.TRAGAC_R_MAX), K)
			if kc and (Vector3.new(x, 0, z) - kc.Position * Vector3.new(1, 0, 1)).Magnitude < daljina then
				continue
			end
		end
		if L.granica(biom, x, z, K) == "Van" then
			continue
		end
		local y = slobodnoTlo(x, z, tlo, prepreke)
		if y then
			local cilj = Vector3.new(x, y + 3.5, z)
			-- blizu je sve već učitano; daleko čekaj najviše sekundu da se okolina učita
			task.spawn(prebaci, igrac, cilj, if oko then cilj + (cilj - oko) else nil, if oko then 0 else 1)
			return cilj
		end
	end
	return nil
end

-- Samo Studio (Cuvar/ProbaStudio): prebaci igrača na slobodno tlo oko sredine bioma, van runde.
function Runda.probaUBiom(igrac: Player, b: string)
	if not RunService:IsStudio() then
		return
	end
	local tlo, prepreke = zrakTla(), zrakPrepreka()
	local x, z = L.tacka(b, 0, K.CUVAR_R, K)
	local y = slobodnoTlo(x, z, tlo, prepreke)
	for i = 1, 60 do
		if y then
			break
		end
		x, z = L.tacka(b, rng:NextNumber(-1, 1) * i / 4, K.CUVAR_R + rng:NextNumber(-3, 3) * i, K)
		y = slobodnoTlo(x, z, tlo, prepreke)
	end
	prebaci(igrac, Vector3.new(x, (y or 60) + 3.5, z), nil)
end

------------------------------------------------------------------ ispadanje

function Runda.ispadni(igrac: Player, razlog: string?)
	if uloge[igrac] ~= "Tragac" then
		return
	end
	prebrojIspalog(igrac, razlog == "Preskocio" or razlog == "Proba")
	postaviUlogu(igrac, "Plac") -- klijent zatamni ekran i pređe u dan
	osveziBrojTragaca()
	if razlog == "Uhvacen" and not Ucesnici.jeBot(igrac) and tema("Skrivanje") then
		return -- Skrivanje već zatamni ekran i vrati igrača na plac
	end
	task.delay(K.PRELAZ_SEKUNDI, function()
		if igrac.Parent and uloge[igrac] == nil then
			naPlac(igrac)
		end
	end)
end

-- Dugme "Skip round": van runde pali/gasi preskakanje sledeće runde; u rundi (da = true) izlazak na plac.
-- Čuvar ne može da izađe (odluka: nema odbijanja uloge), osim u Studiju i vlasnika igre (proba).
local function smeKaoCuvar(igrac: Player): boolean
	return RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and igrac.UserId == game.CreatorId)
end

local function zahtevPreskoci(igrac: Player, da: any)
	if type(da) ~= "boolean" then
		return
	end
	local u = uloge[igrac]
	if u then
		if not da or (faza ~= "Noc" and faza ~= "Svitanje") then
			return
		end
		if u == "Tragac" then
			Runda.Preskocio:Fire(igrac)
			Runda.ispadni(igrac, "Preskocio")
		elseif smeKaoCuvar(igrac) then
			Runda.Preskocio:Fire(igrac)
			cuvarOtisao = true -- runda se odmah završava, tragači pobeđuju
		end
		return
	end
	igrac:SetAttribute("TD_Preskace", if da then true else nil)
	if da and glasovi[igrac] then
		glasovi[igrac] = nil
		igrac:SetAttribute("TD_Glas", "")
		if faza == "Glasanje" then
			upisiGlasove()
		end
	end
end

------------------------------------------------------------------ čekanje

local function minUcesnika(): number
	if RunService:IsStudio() then
		local m = workspace:GetAttribute("TD_Runda_Min")
		if type(m) == "number" and m >= 1 then
			return m
		end
	end
	return K.MIN_PRAVIH
end

-- Koliko botova dopunjava rundu. Studio: workspace TD_Runda_Botova = tačan broj (0 = bez botova).
local function brojBotova(pravih: number): number
	if RunService:IsStudio() then
		local n = workspace:GetAttribute("TD_Runda_Botova")
		if type(n) == "number" then
			return math.clamp(math.floor(n), 0, K.MAX_IGRACA - pravih)
		end
	end
	return BotLogika.brojBotova(pravih, K.MIN_UCESNIKA, K.MAX_IGRACA)
end

-- Studio: workspace TD_Runda_Cuvar = "Bot" | "Igrac" bira ko je čuvar (za probu).
local function probaCuvar(lista: { Player }): Player?
	local z = RunService:IsStudio() and workspace:GetAttribute("TD_Runda_Cuvar")
	if z == "Bot" or z == "Igrac" then
		for _, p in lista do
			if Ucesnici.jeBot(p) == (z == "Bot") then
				return p
			end
		end
	end
	return nil
end

local function spremni(): { Player }
	local t = {}
	for _, p in Players:GetPlayers() do
		local lik = p.Character
		local hum = lik and lik:FindFirstChildOfClass("Humanoid")
		if p:GetAttribute("TD_Proba") == true then
			continue -- Studio proba čuvara (Cuvar/ProbaStudio)
		end
		if p:GetAttribute("TD_Preskace") == true then
			continue -- igrač preskače sledeću rundu
		end
		if p:GetAttribute("TD_Plac") ~= nil and hum and hum.Health > 0 and lik:FindFirstChild("HumanoidRootPart") then
			table.insert(t, p)
		end
	end
	return t
end

-- Čeka do `kraj` (ili preskoci / uslov()). Vraća true ako je uslov prekinuo čekanje.
local function cekaj(kraj: number, uslov: (() -> boolean)?): boolean
	while sada() < kraj do
		if preskoci then
			preskoci = false
			return false
		end
		if uslov and uslov() then
			return true
		end
		task.wait(0.2)
	end
	return false
end

------------------------------------------------------------------ prijatelji (tragači prijatelji se stvore zajedno)

local prijatelji: { [string]: boolean } = {} -- "manjiUserId_veciUserId" -> jesu prijatelji

local function kljucPara(a: Player, b: Player): string
	return string.format("%d_%d", math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId))
end

-- Pita Roblox za svaki par na serveru. Poziva se na početku glasanja: odgovori stignu do početka noći, a noć nikad
-- ne čeka na njih. Par za koji pitanje ne uspe zadrži stari odgovor.
local function osveziPrijatelje()
	local igraci = Players:GetPlayers()
	local stari = prijatelji
	local novi: { [string]: boolean } = {}
	prijatelji = novi
	for i, a in igraci do
		for j = i + 1, #igraci do
			local b = igraci[j]
			local k = kljucPara(a, b)
			novi[k] = stari[k]
			if a.UserId > 0 and b.UserId > 0 then
				task.spawn(function()
					local ok, da = pcall(function()
						return a:IsFriendsWith(b.UserId)
					end)
					if ok then
						novi[k] = da
					end
				end)
			end
		end
	end
end

local function jesuPrijatelji(a: Player, b: Player): boolean
	if Ucesnici.jeBot(a) or Ucesnici.jeBot(b) then
		return false
	end
	if RunService:IsStudio() and workspace:GetAttribute("TD_Runda_Prijatelji") == true then
		return true
	end
	return prijatelji[kljucPara(a, b)] == true
end

------------------------------------------------------------------ faze

local function fazaPlac()
	biom = ""
	workspace:SetAttribute("TD_Runda_Biom", "")
	workspace:SetAttribute("TD_Runda_Pobednik", "")
	workspace:SetAttribute("TD_Runda_Opcije", "")
	workspace:SetAttribute("TD_Runda_Glasovi", "")
	postaviFazu("Plac", 0)
	local kraj: number? = nil
	while true do
		local n = #spremni()
		local min = minUcesnika()
		if n < min and not (preskoci and n >= 1) then
			workspace:SetAttribute("TD_Runda_Cekanje", string.format("%d/%d", n, min))
			if kraj then
				kraj = nil
				workspace:SetAttribute("TD_Runda_FazaKraj", 0)
			end
			task.wait(0.5)
		else
			workspace:SetAttribute("TD_Runda_Cekanje", "")
			if preskoci then
				preskoci = false
				break
			end
			if not kraj then
				kraj = sada() + K.PLAC_SEKUNDI
				workspace:SetAttribute("TD_Runda_FazaKraj", kraj)
			end
			if sada() >= (kraj :: number) then
				break
			end
			task.wait(0.2)
		end
	end
end

local function fazaGlasanje()
	osveziPrijatelje()
	local a, b = L.izaberiOpcije(K.BIOMI, rng:NextNumber(), rng:NextNumber())
	opcije = { a, b }
	table.clear(glasovi)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("TD_Glas", "")
	end
	workspace:SetAttribute("TD_Runda_Opcije", a .. "," .. b)
	upisiGlasove()
	postaviFazu("Glasanje", sada() + K.GLASANJE_SEKUNDI)
	cekaj(sada() + K.GLASANJE_SEKUNDI)
	biom = L.pobednikGlasanja(opcije, glasovi, rng:NextNumber())
	workspace:SetAttribute("TD_Runda_Biom", biom)
	opcije = {}
end

-- "Be The Listener" iz prodavnice: ko je na redu (kupovina se time troši), nil = niko
local function kupljeniCuvar(lista: { Player }): Player?
	local Prodavnica = tema("Prodavnica")
	if not Prodavnica then
		return nil
	end
	local ok, igrac = pcall(Prodavnica.uzmiCuvara, lista)
	if not ok then
		warn("[TillDawn Runda] Prodavnica.uzmiCuvara: " .. tostring(igrac))
		return nil
	end
	return igrac
end

-- Vraća false ako nema dovoljno igrača (nazad na plac).
local function fazaNoc(): boolean
	local lista = spremni()
	if #lista > K.MAX_IGRACA then
		-- (Players.MaxPlayers je 10, ovo je samo zaštita)
		while #lista > K.MAX_IGRACA do
			table.remove(lista, rng:NextInteger(1, #lista))
		end
	end
	if #lista < 1 or (not RunService:IsStudio() and #lista < minUcesnika()) then
		RemotesServer.poruka(nil, "Not enough players. Waiting...", "Info", 4)
		return false
	end

	-- botovi popune do MIN_UCESNIKA; ulogu dobijaju isto kao igrači
	local dopuna = brojBotova(#lista)
	if dopuna > 0 then
		local Botovi = tema("Botovi")
		if Botovi then
			for _, b in Botovi.stvori(dopuna) do
				table.insert(lista, b)
			end
		end
	end

	-- čuvar: random, šansa raste svaku rundu bez čuvara (bez čuvara samo kad je 1 igrač, proba u Studiju)
	local cuvar: Player? = nil
	if #lista >= 2 then
		local tezine = {}
		for i, p in lista do
			-- prva runda u životu: uvek tragač (tutorijal); samo ako su svi novi, bira se bilo ko
			local prof = Profili.dohvati(p)
			local nov = prof ~= nil and TutorijalLogika.prvaRunda(prof.tutorijal)
			tezine[i] = if nov then 0 else L.tezinaCuvara(brojacZa(p), K)
		end
		local i = L.izaberiCuvara(tezine, rng:NextNumber())
		cuvar = probaCuvar(lista) or kupljeniCuvar(lista) or lista[i]
	end
	cuvarIgrac = cuvar
	cuvarOtisao = false
	for _, p in Players:GetPlayers() do
		p:SetAttribute("TD_Preskace", nil) -- preskakanje važi za jednu rundu
	end

	local tragaci: { Player } = {}
	for _, p in lista do
		umro[p] = nil
		if p == cuvar then
			postaviUlogu(p, "Cuvar")
		else
			postaviUlogu(p, "Tragac")
			table.insert(tragaci, p)
		end
		uPrelazu[p] = true
		p:SetAttribute("TD_Glas", "")
	end
	-- brojač: čuvar kreće od 0, ostali +1
	for _, p in lista do
		postaviBrojac(p, if p == cuvar then 0 else brojacZa(p) + 1)
	end

	brojRunde += 1
	local kraj = sada() + K.NOC_SEKUNDI
	local svitanjeOd = kraj - K.SVITANJE_SEKUNDI
	workspace:SetAttribute("TD_Runda_Broj", brojRunde)
	workspace:SetAttribute("TD_Runda_Kraj", kraj)
	workspace:SetAttribute("TD_Runda_SvitanjeOd", svitanjeOd)
	workspace:SetAttribute("TD_Runda_Ukupno", #tragaci)
	naPocetku, ispalo, otislo = #tragaci, 0, 0
	table.clear(spisak)
	for _, p in lista do
		local unos = { igrac = p, id = p.UserId, ime = p.DisplayName, stanje = if p == cuvar then "Cuvar" else "" }
		table.insert(spisak, if p == cuvar then 1 else #spisak + 1, unos)
	end
	workspace:SetAttribute("TD_Runda_Pobednik", "")
	TD:SetAttribute("BrojNoci", brojRunde)
	workspace:SetAttribute("TD_Runda_CuvarBot", cuvar ~= nil and Ucesnici.jeBot(cuvar))
	osveziBrojTragaca()
	postaviFazu("Noc", svitanjeOd) -- klijenti odmah zatamne ekran i pređu u noć

	-- tačke ulaska
	local tlo, prepreke = zrakTla(), zrakPrepreka()
	local visine: { [string]: number } = {}
	local function dozvoljeno(x: number, z: number): boolean
		if Biomi.biom(x, z) ~= biom or L.granica(biom, x, z, K) ~= "Unutra" then
			return false
		end
		local y = slobodnoTlo(x, z, tlo, prepreke)
		if y then
			visine[string.format("%.2f,%.2f", x, z)] = y
		end
		return y ~= nil
	end
	local tc, tt = L.rasporedi(biom, #tragaci, function()
		return rng:NextNumber()
	end, K, dozvoljeno, L.grupisi(#tragaci, function(i, j)
		return jesuPrijatelji(tragaci[i], tragaci[j])
	end))
	local function naTlu(t: L.Tacka): Vector3
		local y = visine[string.format("%.2f,%.2f", t.x, t.z)] or slobodnoTlo(t.x, t.z, tlo, prepreke) or 60
		return Vector3.new(t.x, y + 3.5, t.z)
	end
	local centar = naTlu(tc)

	task.wait(K.PRELAZ_SEKUNDI)
	if cuvar then
		task.spawn(prebaci, cuvar, centar, centar + Vector3.new(-tc.x, 0, -tc.z)) -- gleda ka bazi
	end
	for i, p in tragaci do
		local poz = naTlu(tt[i])
		-- tragač gleda od čuvara (da vidi šumu, ne čuvara)
		task.spawn(prebaci, p, poz, poz + (poz - centar) * Vector3.new(1, 0, 1))
	end
	if cuvar then
		pozovi("Cuvar", "postavi", cuvar)
	end
	Runda.Pocela:Fire(biom, cuvar, table.clone(tragaci))
	return true
end

local function imaPravih(): boolean
	for p in uloge do
		if not Ucesnici.jeBot(p) then
			return true
		end
	end
	return false
end

-- Noć i svitanje. Vraća pobednika.
local function tokNoci(): string
	local kraj = workspace:GetAttribute("TD_Runda_Kraj") :: number
	local svitanjeOd = workspace:GetAttribute("TD_Runda_SvitanjeOd") :: number
	while true do
		local t = sada()
		if preskoci then
			preskoci = false
			if faza == "Noc" then
				svitanjeOd = t
				kraj = t + K.SVITANJE_SEKUNDI
			else
				kraj = t
			end
			workspace:SetAttribute("TD_Runda_Kraj", kraj)
			workspace:SetAttribute("TD_Runda_SvitanjeOd", svitanjeOd)
			if faza == "Noc" then
				workspace:SetAttribute("TD_Runda_FazaKraj", svitanjeOd)
			else
				workspace:SetAttribute("TD_Runda_FazaKraj", kraj)
			end
		end
		if faza == "Noc" and t >= svitanjeOd then
			postaviFazu("Svitanje", kraj)
			Runda.Svice:Fire()
		end
		-- tragač koga je B označio kao ispalog (ako signal nije stigao)
		for p, u in uloge do
			if u == "Tragac" and stanjeIgraca(p) == "Ispao" then
				Runda.ispadni(p, "Uhvacen")
			end
		end
		osveziBrojTragaca()

		if cuvarOtisao then
			RemotesServer.poruka(nil, "The Listener has left. The hiders win.", "Server", 5)
			return "Tragaci"
		end
		if next(uloge) == nil then
			return "Cuvar" -- svi su otišli
		end
		if not imaPravih() then
			return "Cuvar" -- ostali su samo botovi: igrači ne čekaju da se oni dovijaju
		end
		local ishod = L.ishod(stanjaTragaca(), cuvarIgrac ~= nil, t >= kraj, ispalo, L.treba(naPocetku, otislo, K))
		if ishod then
			return ishod
		end
		task.wait(0.2)
	end
end

local function upisiIshod()
	local t = {}
	for _, x in spisak do
		local s = x.stanje
		if s == "" then
			local st = stanjeIgraca(x.igrac)
			s = if st == "Pao" or st == "Ispao" then "Uhvacen" else "Preziveo"
		end
		table.insert(t, { id = x.id, ime = x.ime, stanje = s })
	end
	workspace:SetAttribute("TD_Runda_Ishod", HttpService:JSONEncode(t))
end

local function fazaKraj(pobednik: string)
	upisiIshod()
	workspace:SetAttribute("TD_Runda_Pobednik", pobednik)
	postaviFazu("Kraj", sada() + K.KRAJ_SEKUNDI)
	Runda.Zavrsena:Fire(pobednik)
	cekaj(sada() + K.KRAJ_SEKUNDI)

	-- svi nazad na plac (klijent zatamni kad uloga postane "Plac")
	local vracaju: { Player } = {}
	for p in uloge do
		table.insert(vracaju, p)
	end
	local cuvar = cuvarIgrac
	for _, p in vracaju do
		postaviUlogu(p, "Plac")
		uPrelazu[p] = true
	end
	task.wait(K.PRELAZ_SEKUNDI)
	if cuvar and cuvar.Parent then
		pozovi("Cuvar", "skini", cuvar)
	end
	for _, p in vracaju do
		if p.Parent then
			task.spawn(naPlac, p)
		end
	end
	cuvarIgrac = nil
	workspace:SetAttribute("TD_Runda_Preostalo", 0)
	workspace:SetAttribute("TD_Runda_Ukupno", 0)
end

------------------------------------------------------------------ granice (svakih GRANICA_PROVERA s)

local function proveriGranice()
	local f = faza
	local uSumi = f == "Noc" or f == "Svitanje" or f == "Kraj"
	for _, p in Ucesnici.svi() do
		if uPrelazu[p] then
			continue
		end
		local lik = p.Character
		local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not lik or not koren or lik:GetAttribute("TD_Juri") == true then -- juriš preko mape sme da okrzne ivicu
			continue
		end
		local poz = koren.Position
		local u = uloge[p]
		if u and uSumi and biom ~= "" then
			local g = L.granica(biom, poz.X, poz.Z, K)
			if g == "Van" or poz.Y < -300 then
				local nazad = poslednjaPoz[p]
				if not nazad then
					local x, z = L.tacka(biom, 0, K.CUVAR_R, K)
					nazad = Vector3.new(x, 80, z)
				end
				local n = nazad :: Vector3
				-- uvek na tlo (zapamćena tačka može biti u vazduhu, a nikad ispod mape)
				local tlo = workspace:Raycast(Vector3.new(n.X, 1500, n.Z), Vector3.new(0, -3000, 0), zrakTla())
				if tlo then
					n = Vector3.new(n.X, tlo.Position.Y + 3.5, n.Z)
				end
				poslednjaPoz[p] = n
				lik:PivotTo(CFrame.new(n) * koren.CFrame.Rotation)
				koren.AssemblyLinearVelocity = Vector3.zero
			else
				-- pamti samo dok stoji na nečemu (ne dok pada kroz teren ili skače)
				local hum = lik:FindFirstChildOfClass("Humanoid")
				if hum and hum.FloorMaterial ~= Enum.Material.Air and poz.Y > -250 then
					poslednjaPoz[p] = poz
				end
			end
		elseif not u and p:GetAttribute("TD_Plac") ~= nil and p:GetAttribute("TD_Proba") ~= true then
			if not L.uBazi(poz.X, poz.Z, K) or poz.Y < -300 then
				naPlac(p)
				RemotesServer.poruka(p, "Stay at camp until the next night.", "Info", 3)
			end
		end
	end
end

------------------------------------------------------------------ igrači

local function likDosao(igrac: Player, lik: Model)
	local hum = lik:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			if igrac.Character ~= lik then
				return
			end
			umro[igrac] = true
			if uloge[igrac] == "Tragac" then
				Runda.ispadni(igrac, "Umro")
			end
		end)
	end
	-- čuvar koji je umro (pao sa litice) vraća se na sredinu bioma; zamena modela (Cuvar tema) ne pomera ga
	if uloge[igrac] == "Cuvar" and umro[igrac] and biom ~= "" then
		umro[igrac] = nil
		lik:WaitForChild("HumanoidRootPart", 10)
		local x, z = L.tacka(biom, 0, K.CUVAR_R, K)
		local y = slobodnoTlo(x, z, zrakTla(), zrakPrepreka()) or 60
		prebaci(igrac, Vector3.new(x, y + 3.5, z), nil)
	end
end

local function igracUsao(igrac: Player)
	igrac:SetAttribute("TD_Uloga", "Plac")
	igrac:SetAttribute("TD_Glas", "")
	igrac.CharacterAdded:Connect(function(lik)
		likDosao(igrac, lik)
	end)
	if igrac.Character then
		task.spawn(likDosao, igrac, igrac.Character)
	end
	if faza == "Noc" or faza == "Svitanje" or faza == "Kraj" then
		task.delay(5, function()
			if igrac.Parent and (faza == "Noc" or faza == "Svitanje") then
				RemotesServer.poruka(igrac, "A night is in progress. You'll join the next round.", "Info", 6)
			end
		end)
	end
end

local function igracIzasao(igrac: Player)
	glasovi[igrac] = nil
	if faza == "Glasanje" then
		upisiGlasove()
	end
	if igrac == cuvarIgrac and uloge[igrac] then
		cuvarOtisao = true
	end
	if uloge[igrac] == "Tragac" then
		prebrojIspalog(igrac, true)
	end
	uloge[igrac] = nil
	poslednjaPoz[igrac] = nil
	uPrelazu[igrac] = nil
	umro[igrac] = nil
	osveziBrojTragaca()
end

------------------------------------------------------------------ pokretanje

function Runda.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	workspace:SetAttribute("TD_Runda_Broj", 0)
	workspace:SetAttribute("TD_Runda_Kraj", 0)
	workspace:SetAttribute("TD_Runda_SvitanjeOd", 0)
	workspace:SetAttribute("TD_Runda_Preostalo", 0)
	workspace:SetAttribute("TD_Runda_Ukupno", 0)
	workspace:SetAttribute("TD_Runda_Cekanje", "")
	TD:SetAttribute("FazaKraj", 0) -- stari tajmer dana/noći (T8 Hud) se ne prikazuje

	RemotesServer.slusaj("Runda_Glas", function(igrac: Player, izbor: any)
		if faza ~= "Glasanje" or igrac:GetAttribute("TD_Preskace") == true then
			return
		end
		local b = Provera.izbor(izbor, opcije)
		if not b then
			return
		end
		glasovi[igrac] = b
		igrac:SetAttribute("TD_Glas", b)
		upisiGlasove()
	end, { poSekundi = 4, rafal = 6 })

	RemotesServer.slusaj("Runda_Preskoci", zahtevPreskoci, { poSekundi = 2, rafal = 4 })

	Players.PlayerAdded:Connect(igracUsao)
	for _, p in Players:GetPlayers() do
		igracUsao(p)
	end
	Players.PlayerRemoving:Connect(igracIzasao)

	-- Skrivanje (nit B): uhvaćen tragač koji nije podignut ispada
	task.spawn(function()
		for _ = 1, 30 do
			local Skrivanje = tema("Skrivanje")
			if Skrivanje and type(Skrivanje.Ispao) == "table" then
				Skrivanje.Ispao:Connect(function(igrac: Player)
					Runda.ispadni(igrac, "Uhvacen")
				end)
				return
			end
			task.wait(2)
		end
	end)

	if RunService:IsStudio() then
		workspace:SetAttribute("TD_Runda_Preskoci", false)
		workspace:GetAttributeChangedSignal("TD_Runda_Preskoci"):Connect(function()
			if workspace:GetAttribute("TD_Runda_Preskoci") == true then
				workspace:SetAttribute("TD_Runda_Preskoci", false)
				preskoci = true
			end
		end)
	end

	task.spawn(function()
		while true do
			task.wait(K.GRANICA_PROVERA)
			local ok, greska = pcall(proveriGranice)
			if not ok then
				warn("[TillDawn Runda] granice: " .. tostring(greska))
			end
		end
	end)

	task.spawn(function()
		while true do
			local ok, greska = pcall(function()
				fazaPlac()
				fazaGlasanje()
				if fazaNoc() then
					fazaKraj(tokNoci())
				end
			end)
			if not ok then
				warn("[TillDawn Runda] greška u toku runde: " .. tostring(greska))
				-- sigurnost: svi nazad na plac, pa ispočetka
				for p in table.clone(uloge) do
					postaviUlogu(p, "Plac")
					task.spawn(naPlac, p)
				end
				cuvarIgrac = nil
				pozovi("Botovi", "ukloniSve")
				task.wait(2)
			end
		end
	end)
end

return Runda
