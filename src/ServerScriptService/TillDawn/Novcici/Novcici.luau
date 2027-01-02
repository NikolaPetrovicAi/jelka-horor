--!strict
--[[
	NOVCICI  (ModuleScript "Novcici" u ServerScriptService.TillDawn.Novcici) — samo server

	Novčići (profil.novcici) se zarade na dva načina:
	  1) sa poda: na početku runde ih server rasporedi po biomu; tragač koji pretrči preko novčića ga uzme (ko prvi).
	  2) na kraju runde: svako ko je igrao, više ko preživi; Listener po tome koliki deo tragača je uhvatio.
	Troše se na placu (Plac.Spajanje, Plac_Ubrzaj). Brojke: Novcici.KonfigNovcica.

	Nađeni novčići stoje u atributu TD_RundaNovcici dok igrač ne izađe iz runde, pa tek onda idu u profil
	(jedan upis umesto trideset). Ko ispadne ili izađe zadržava ono što je našao.
	U svetu nema delova: klijent dobije spisak mesta i crta samo bliske. Dodir meri server, klijent ništa ne traži.

	  Novcici.pokreni()
	  Novcici.dodajBlizu(igrac) -> boolean      još jedna grupa blizu tragača (Tutorijal: nov igrač uči da ih skuplja)
	Remote (SK): Novcici_Mesta({ Vector3 }) samo tragačima ({} = nema ih), Novcici_Jos({ Vector3 }) dopuna na kraj, Novcici_Uzet(redni broj, userId)
	Botovi ne skupljaju. Listener ih ne vidi.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Novcici"):WaitForChild("KonfigNovcica"))
local L = require(TD:WaitForChild("Novcici"):WaitForChild("NovciciLogika"))
local Raspored = require(TD:WaitForChild("JeleSuma"):WaitForChild("Raspored"))
local Biomi = require(RS:WaitForChild("Biomi"))

local TDS = SSS:WaitForChild("TillDawn")
local Profili = require(TDS:WaitForChild("Osnova"):WaitForChild("Profili"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))

local M = {}

local mesta: { Vector3 } = {}
local uzeto: { [number]: boolean } = {}
local nadjeno: { [Player]: number } = {} -- postoji samo dok je igrač tragač u rundi
local ucesnici: { [Player]: "Tragac" | "Cuvar" } = {} -- pravi igrači; ko sam izađe, nema nagradu na kraju
local uhvaceni: { [any]: boolean } = {} -- tragači (i botovi) koje je Listener bar jednom oborio
local ukupnoTragaca = 0
local runda = 0 -- raste na početku i kraju runde; staro raspoređivanje se po tome samo ugasi
local pokrenut = false
local rnd = Random.new()
local function rng(): number
	return rnd:NextNumber()
end

local function pravi(p: any): boolean
	return typeof(p) == "Instance" and p.Parent ~= nil
end

------------------------------------------------------------------ raspoređivanje

type Zraci = { tlo: RaycastParams, prepreke: OverlapParams }
local function zraci(): Zraci
	local mapa = workspace:FindFirstChild("Mapa")
	local iskljuci: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	local tlo = RaycastParams.new()
	tlo.IgnoreWater = true
	local teren = mapa and mapa:FindFirstChild("Teren")
	if teren then
		tlo.FilterType = Enum.RaycastFilterType.Include
		tlo.FilterDescendantsInstances = { teren }
		table.insert(iskljuci, teren)
	else
		tlo.FilterType = Enum.RaycastFilterType.Exclude
		tlo.FilterDescendantsInstances = table.clone(iskljuci)
	end
	local prelazi = mapa and mapa:FindFirstChild("PrelaziTla")
	if prelazi then
		table.insert(iskljuci, prelazi)
	end
	local prepreke = OverlapParams.new()
	prepreke.FilterType = Enum.RaycastFilterType.Exclude
	prepreke.FilterDescendantsInstances = iskljuci
	prepreke.MaxParts = 1
	return { tlo = tlo, prepreke = prepreke }
end

local function mesto(biom: string, x: number, z: number, q: Zraci): Vector3?
	local b = Biomi.uTacki(x, z)
	if b.biom ~= biom or b.zona == "Bara" then
		return nil
	end
	local r = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), q.tlo)
	if not r or r.Normal.Y < 0.75 then
		return nil
	end
	local poz = r.Position + Vector3.new(0, K.VISINA, 0)
	-- u deblu, kamenu ili kući ga niko ne bi našao
	if #workspace:GetPartBoundsInRadius(poz, K.PRECNIK / 2, q.prepreke) > 0 then
		return nil
	end
	return poz
end

local function grozd(biom: string, centri: { Raspored.Tacka }, q: Zraci): { Vector3 }?
	for _ = 1, K.POKUSAJA do
		local x, z = Raspored.tacka(biom, L.zona(rng), rng)
		if not Raspored.dovoljnoDaleko(x, z, centri, K.MIN_RAZMAK) then
			continue
		end
		local t: { Vector3 } = {}
		for _, m in L.grozd(x, z, rng) do
			local poz = mesto(biom, m.x, m.z, q)
			if poz and (#t == 0 or math.abs(poz.Y - t[#t].Y) <= K.MAX_SKOK) then
				table.insert(t, poz)
			end
		end
		if #t >= K.NAJMANJE_U_GROZDU then
			table.insert(centri, { x = x, z = z })
			return t
		end
	end
	return nil
end

local function rasporedi(biom: string, moja: number)
	local q = zraci()
	local centri: { Raspored.Tacka } = {}
	local nova: { Vector3 } = {}
	for i = 1, L.brojGrozdova(ukupnoTragaca) do
		for _, poz in grozd(biom, centri, q) or {} do
			table.insert(nova, poz)
		end
		if i % 4 == 0 then
			task.wait() -- na više kadrova, da server ne zastane
			if moja ~= runda then
				return
			end
		end
	end
	mesta = nova
	for igrac in nadjeno do
		RemotesServer.posalji("Novcici_Mesta", igrac, nova)
	end
end

-- Mesta se samo dodaju na kraj, pa redni brojevi kod klijenata ostaju isti.
function M.dodajBlizu(igrac: Player): boolean
	local koren = igrac.Character and igrac.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not nadjeno[igrac] or #mesta == 0 or not koren then
		return false -- nije tragač ili raspored još nije gotov
	end
	local p = koren.Position
	local biom = Biomi.uTacki(p.X, p.Z).biom
	local q = zraci()
	for _ = 1, K.POKUSAJA * 2 do
		local ugao, d = rng() * 2 * math.pi, K.BLIZU[1] + rng() * (K.BLIZU[2] - K.BLIZU[1])
		local t: { Vector3 } = {}
		for _, m in L.grozd(p.X + math.cos(ugao) * d, p.Z + math.sin(ugao) * d, rng) do
			local poz = mesto(biom, m.x, m.z, q)
			if poz and math.abs(poz.Y - (if #t == 0 then p.Y else t[#t].Y)) <= (if #t == 0 then K.BLIZU_VISINA else K.MAX_SKOK) then
				table.insert(t, poz)
			end
		end
		if #t >= K.NAJMANJE_U_GROZDU then
			table.move(t, 1, #t, #mesta + 1, mesta)
			for ko in nadjeno do
				RemotesServer.posalji("Novcici_Jos", ko, t)
			end
			return true
		end
	end
	return false
end

------------------------------------------------------------------ skupljanje

local function uzmi(igrac: Player, i: number)
	uzeto[i] = true
	nadjeno[igrac] += 1
	igrac:SetAttribute("TD_RundaNovcici", nadjeno[igrac])
	for p in nadjeno do
		RemotesServer.posalji("Novcici_Uzet", p, i, igrac.UserId)
	end
end

local akum = 0
local function nadzor(dt: number)
	akum += dt
	if akum < K.PROVERA then
		return
	end
	akum = 0
	if #mesta == 0 then
		return
	end
	for igrac in nadjeno do
		if igrac:GetAttribute("TD_Stanje") ~= "Aktivan" then
			continue
		end
		local koren = igrac.Character and igrac.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not koren then
			continue
		end
		local p = koren.Position
		for i, m in mesta do
			if uzeto[i] then
				continue
			end
			local dx, dz = m.X - p.X, m.Z - p.Z
			if dx * dx + dz * dz <= K.DOMET * K.DOMET and math.abs(m.Y - p.Y) <= K.DOMET_VISINA then
				uzmi(igrac, i)
			end
		end
	end
end

------------------------------------------------------------------ u profil

-- Skida nađeno (posle ovoga ga nema, pa ne može dva puta u profil).
local function skiniNadjeno(igrac: Player): number
	local n = nadjeno[igrac] or 0
	nadjeno[igrac] = nil
	return n
end

local function upisi(igrac: Player, iznos: number)
	if iznos > 0 then
		Profili.izmeni(igrac, function(p)
			p.novcici += iznos
		end)
	end
	igrac:SetAttribute("TD_RundaNovcici", nil)
end

-- Tragač više nije u rundi pre kraja (ispao ili sam izašao).
local function izasaoIzRunde(igrac: Player)
	if not nadjeno[igrac] then
		return
	end
	local n = skiniNadjeno(igrac)
	upisi(igrac, n)
	RemotesServer.posalji("Novcici_Mesta", igrac, {})
	if n > 0 then
		RemotesServer.posalji("Novcici_Nagrada", igrac, n)
	end
end

local function kraj(pobednik: string?, uloga: ((Player) -> string)?)
	runda += 1
	mesta = {}
	table.clear(uzeto)
	if pobednik and uloga then
		local uhvaceno = 0
		for _ in uhvaceni do
			uhvaceno += 1
		end
		for igrac, kao in ucesnici do
			if not igrac.Parent then
				continue
			end
			local n = skiniNadjeno(igrac)
			local iznos: number
			if kao == "Cuvar" then
				iznos = L.nagradaCuvara(uhvaceno, ukupnoTragaca)
			else
				-- ko je ispao više nema ulogu
				-- čuvar može da pobedi i sa pola uhvaćenih: ko u zoru stoji na nogama je preživeo
				local stanje = igrac:GetAttribute("TD_Stanje")
				local preziveo = uloga(igrac) == "Tragac" and stanje ~= "Ispao" and (pobednik == "Tragaci" or stanje ~= "Pao")
				iznos = L.nagradaTragaca(preziveo)
			end
			upisi(igrac, n + iznos)
			RemotesServer.posalji("Novcici_Mesta", igrac, {})
			RemotesServer.posalji("Novcici_Nagrada", igrac, n + iznos)
		end
	end
	for igrac in table.clone(nadjeno) do
		izasaoIzRunde(igrac) -- runda je pukla usred noći
	end
	table.clear(ucesnici)
	table.clear(uhvaceni)
	ukupnoTragaca = 0
end

------------------------------------------------------------------ pokretanje

local function poveziRundu()
	local Runda = require(TDS:WaitForChild("Runda"):WaitForChild("Runda")) :: any
	Runda.Pocela:Connect(function(biom: string, cuvar: any, tragaci: { any })
		kraj(nil, nil)
		ukupnoTragaca = #tragaci
		if pravi(cuvar) then
			ucesnici[cuvar] = "Cuvar"
		end
		for _, p in tragaci do
			if pravi(p) and Runda.uloga(p) == "Tragac" then
				ucesnici[p] = "Tragac"
				nadjeno[p] = 0
				p:SetAttribute("TD_RundaNovcici", 0)
			end
		end
		rasporedi(biom, runda)
	end)
	Runda.Preskocio:Connect(function(igrac: Player)
		ucesnici[igrac] = nil
	end)
	Runda.Zavrsena:Connect(function(pobednik: string)
		kraj(pobednik, Runda.uloga)
	end)
	Runda.FazaPromenjena:Connect(function(faza: string)
		if faza == "Plac" then
			kraj(nil, nil) -- i kad runda pukne usred noći
		end
	end)

	local Skrivanje = require(TDS:WaitForChild("Skrivanje"):WaitForChild("Skrivanje")) :: any
	Skrivanje.Oboren:Connect(function(igrac: any)
		if ukupnoTragaca > 0 then
			uhvaceni[igrac] = true -- jednom po tragaču: obaranje i dizanje istog druga ne donosi više
		end
	end)
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	-- izlazak iz igre usred runde: nađeno ide u profil pre poslednjeg čuvanja
	Profili.preIzlaska(function(igrac, profil)
		profil.novcici += skiniNadjeno(igrac)
		ucesnici[igrac] = nil
	end)

	local function prati(igrac: Player)
		igrac:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
			if igrac:GetAttribute("TD_Uloga") ~= "Tragac" then
				izasaoIzRunde(igrac)
			end
		end)
	end
	Players.PlayerAdded:Connect(prati)
	for _, p in Players:GetPlayers() do
		prati(p)
	end

	RunService.Heartbeat:Connect(nadzor)
	task.spawn(poveziRundu)
end

return M
