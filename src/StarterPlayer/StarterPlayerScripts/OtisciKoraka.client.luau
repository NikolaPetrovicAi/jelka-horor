--!nocheck
--[[
	OTISCI KORAKA U SNEGU  (LocalScript "OtisciKoraka" u StarterPlayer.StarterPlayerScripts)

	Svaki igrač ostavlja prave 3D otiske čizme (udubljenje sa obodom gurnutog snega), ne ravne slike.
	- Radi za SVE igrače: svaki telefon sam crta otiske likova koje vidi (ništa ne ide preko mreže).
	- Otisak nastaje na signal ReplicatedStorage.Kretanje.SatKoraka.Korak (Faza 6: zajednički ritam
	  koraka). Staro merenje dodira stopala (ispod) ostaje samo kao rezerva kad SatKoraka nema:
	  stopalo (LeftFoot/RightFoot, ili Left/Right Leg kod R6) dotakne sneg i
	  pomeri se dovoljno od prethodnog otiska iste noge. Leva noga -> Otisak_L_*, desna -> Otisak_D_*.
	- Trčanje (brzina > BrzinaTrk) -> Otisak_Trk_*: prsti dublji, sneg izbačen unazad.
	- Doskok posle pada (brzina naniže > BrzinaDoskok) -> Otisak_Doskok_01 (obe noge).
	- Otisak prati nagib tla (normala) i smer lika, malo nasumično okrenut.
	- Posle Trajanje sekundi sneg ga polako zatrpa (spljošti se za Nestajanje sekundi), pa nestaje.
	- Samo na snegu: zrak gađa nevidljive Kol_ delove (svi su Snow), a PodlogaTerena kaže koji je
	  VIDLJIVI materijal (G_Mat) na toj tački. Otisak nastaje samo ako su sredina i 4 tačke na 1 stud
	  oko nje na snežnom materijalu (Nikola 11.12.: nema otisaka na kamenu, blatu, iglicama, zemlji).
	  Snežni materijali: atribut SnegMaterijali na folderu Otisci (imena odvojena zarezom).
	  Deo sa atributom BezTragova = true se preskače. Na 4 staze (trake iz VisinaSnega.staza) nema
	  otisaka, osim ako je atribut NaStazama = true.

	Modeli: ReplicatedStorage.DetaljiOkoIgraca.Otisci (Folder) sa MeshPart-ovima Otisak_* (traži se po prefiksu).
	Atributi na tom folderu (svi opcioni):
	  Ukljuceno (bool, true), Trajanje (90), Nestajanje (12), MaxPoIgracu (250), MaxUkupno (900),
	  Daljina (220: dalje od kamere se ne prave), MinKorak (3.0 studa), BrzinaTrk (19), BrzinaDoskok (28),
	  Okret (rad, math.pi: ako su prsti okrenuti unazad, stavi 0), NaStazama (bool, false)
	Atribut CentarY na svakom modelu = visina sredine modela iznad tla (postavlja ga Postavi_Sneg.luau).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")

local Koren = RS:WaitForChild("DetaljiOkoIgraca")
local Folder = Koren:WaitForChild("Otisci")

local function atr(ime, rez)
	local v = Folder:GetAttribute(ime)
	if v == nil then
		return rez
	end
	return v
end

local CFG = {
	trajanje = atr("Trajanje", 90),
	nestajanje = atr("Nestajanje", 12),
	maxPoIgracu = atr("MaxPoIgracu", 250),
	maxUkupno = atr("MaxUkupno", 900),
	daljina = atr("Daljina", 220),
	minKorak = atr("MinKorak", 3.0),
	brzinaTrk = atr("BrzinaTrk", 19),
	brzinaDoskok = atr("BrzinaDoskok", 28),
	okret = atr("Okret", math.pi),
	dodir = 0.45, -- stopalo je "na tlu" ako mu je dno ovoliko blizu snega
	hz = 30, -- provera stopala u sekundi
}
Folder:GetAttributeChangedSignal("Okret"):Connect(function()
	CFG.okret = atr("Okret", math.pi)
end)

----------------------------------------------------------------------------------------------------
-- modeli po prefiksu
----------------------------------------------------------------------------------------------------
local MODELI = { L = {}, D = {}, TrkL = {}, TrkD = {}, Doskok = {} }
local function razvrstaj(m)
	if not m:IsA("BasePart") then
		return
	end
	local n = m.Name
	local grupa
	if n:find("^Otisak_Trk_L_") then
		grupa = "TrkL"
	elseif n:find("^Otisak_Trk_D_") then
		grupa = "TrkD"
	elseif n:find("^Otisak_Doskok_") then
		grupa = "Doskok"
	elseif n:find("^Otisak_L_") then
		grupa = "L"
	elseif n:find("^Otisak_D_") then
		grupa = "D"
	end
	if grupa then
		table.insert(MODELI[grupa], m)
	end
end
for _, m in ipairs(Folder:GetChildren()) do
	razvrstaj(m)
end
Folder.ChildAdded:Connect(razvrstaj)

-- skin otisaka (atribut igrača TD_Skin_Otisci = id): delovi iz ReplicatedStorage.TillDawn.Skinovi.Otisci.<id>
-- (server tema Skinovi ih kopira tamo). Imena se razvrstavaju po delu imena: Trk_L_, Trk_D_, Doskok_, _L_01, _D_01
-- (npr. Otisak_Hobnail_L_01, OtisakVrana_Trk_D_01).
local SKIN_MODELI = {} -- id -> {L=..., D=..., ...} ili false (nema modela)
local function grupaSkina(n)
	if n:find("Trk_L_") then
		return "TrkL"
	elseif n:find("Trk_D_") then
		return "TrkD"
	elseif n:find("Doskok_") then
		return "Doskok"
	elseif n:find("_L_%d") then
		return "L"
	elseif n:find("_D_%d") then
		return "D"
	end
	return nil
end
local function modeliSkina(id)
	local m = SKIN_MODELI[id]
	if m ~= nil then
		return m or nil
	end
	local td = RS:FindFirstChild("TillDawn")
	local sk = td and td:FindFirstChild("Skinovi")
	local ot = sk and sk:FindFirstChild("Otisci")
	local izvor = ot and ot:FindFirstChild(id)
	if not izvor then
		return nil -- možda još nije stiglo; probaj opet sledeći korak
	end
	local t = { L = {}, D = {}, TrkL = {}, TrkD = {}, Doskok = {} }
	local ima = false
	for _, d in ipairs(izvor:GetDescendants()) do
		local g = d:IsA("BasePart") and grupaSkina(d.Name)
		if g then
			table.insert(t[g], d)
			ima = true
		end
	end
	SKIN_MODELI[id] = ima and t or false
	return ima and t or nil
end

local function izaberi(grupa, rezerva, vlasnik)
	local izvor = MODELI
	local id = vlasnik and vlasnik:GetAttribute("TD_Skin_Otisci")
	if type(id) == "string" then
		izvor = modeliSkina(id) or MODELI
	end
	local t = izvor[grupa]
	if #t == 0 then
		t = izvor[rezerva or "L"]
	end
	if #t == 0 then
		return nil
	end
	return t[math.random(1, #t)]
end

----------------------------------------------------------------------------------------------------
-- tlo: samo vidljivi sneg terena
----------------------------------------------------------------------------------------------------
local Teren = workspace:WaitForChild("Mapa"):WaitForChild("Teren")
local tloDelovi = {}
local zrak = RaycastParams.new()
zrak.FilterType = Enum.RaycastFilterType.Include
zrak.RespectCanCollide = false
zrak.IgnoreWater = true
local function jeSneg(p)
	-- vidljivi teren ima CanQuery = false, pa zrak gađa nevidljive Kol_ delove (Snow) po kojima lik hoda
	return p:IsA("BasePart") and p.CanQuery and p.Material == Enum.Material.Snow
		and p:GetAttribute("BezTragova") ~= true
end
local prepravi = false
local function osvezi()
	local lista = {}
	for _, d in ipairs(Teren:GetDescendants()) do
		if jeSneg(d) then
			lista[#lista + 1] = d
		end
	end
	tloDelovi = lista
	zrak.FilterDescendantsInstances = lista
end
osvezi()
Teren.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") then
		prepravi = true
	end
end)

-- tačna visina VIDLJIVOG snega (kolizija Kol_ je mestimično do ~0,3 studa iznad njega)
local okV, Visina = pcall(require, Koren:WaitForChild("VisinaSnega", 20))
if not okV then
	Visina = nil
	warn("OtisciKoraka: nema VisinaSnega, otisci idu na koliziju")
end
-- staze su posebne trake 0,07-0,8 iznad terena; visina trake dolazi iz VisinaSnega.staza
-- (kolizija staza je netačna i do ~1 stud, pa se zrak na staze ne koristi)

-- vidljiva podloga (novi teren po biomima): kolizija je svuda Snow, pa se pita mapa podloge
local okP, Podloga = pcall(require, Koren:WaitForChild("PodlogaTerena", 20))
if not okP then
	Podloga = nil
	warn("OtisciKoraka: nema PodlogaTerena, otisci idu svuda po koliziji")
end
local SNEG = {}
local function snegMaterijali()
	SNEG = {}
	local s = Folder:GetAttribute("SnegMaterijali")
		or "Baza_Sneg_Utaban,Zapad_Sneg_Dubok,Zapad_Sneg_Kamen,Zapad_Sneg_Trava,Jug_Sneg_Prljav,Jug_Kolotrazine,Istok_Kamen_Sneg,Sever_Iglice_Sneg"
	for _, ime in ipairs(string.split(s, ",")) do
		SNEG[(ime:gsub("^%s+", ""):gsub("%s+$", ""))] = true
	end
end
snegMaterijali()
Folder:GetAttributeChangedSignal("SnegMaterijali"):Connect(snegMaterijali)
local function podlogaSneg(x, z)
	if not Podloga then
		return true
	end
	local function s(a, b)
		local m = Podloga.materijal(a, b)
		return m ~= nil and SNEG[m] == true
	end
	return s(x, z) and s(x + 1, z) and s(x - 1, z) and s(x, z + 1) and s(x, z - 1)
end

local DOLE = Vector3.new(0, -3, 0)
local function snegIspod(p)
	local r = workspace:Raycast(p + Vector3.new(0, 1.2, 0), DOLE, zrak)
	if not (r and r.Material == Enum.Material.Snow) then
		return nil
	end
	local pos, nor = r.Position, r.Normal
	if not podlogaSneg(pos.X, pos.Z) then
		return nil
	end
	if Visina then
		local h, n = Visina.visina(pos.X, pos.Z)
		if h then
			local st = Visina.staza and Visina.staza(pos.X, pos.Z)
			-- Nikola 5.12.: na 4 staze se ne ostavljaju otisci (atribut NaStazama = true ih vraća);
			-- ni uz samu ivicu trake (0,8 studa), da otisak ne viri na stazu
			if Folder:GetAttribute("NaStazama") ~= true and Visina.staza then
				local x, z = pos.X, pos.Z
				if st or Visina.staza(x + 0.8, z) or Visina.staza(x - 0.8, z)
					or Visina.staza(x, z + 0.8) or Visina.staza(x, z - 0.8) then
					return nil
				end
			end
			if st then
				h += st
			end
			pos, nor = Vector3.new(pos.X, h, pos.Z), n
		end
	end
	return { Position = pos, Normal = nor, Kol = r.Position }
end

----------------------------------------------------------------------------------------------------
-- otisci: postavljanje, zatrpavanje, reciklaža
----------------------------------------------------------------------------------------------------
local Svet = Instance.new("Folder")
Svet.Name = "OtisciKoraka_Lokalno"
Svet.Parent = workspace

local ukupno = {} -- red svih otisaka (najstariji prvi)
local INFO = setmetatable({}, { __mode = "k" }) -- otisak -> {vlasnik, cf, size, cy, tween}

local function ukloni(o)
	local i = INFO[o]
	if i and i.tween then
		i.tween:Cancel()
	end
	INFO[o] = nil
	o:Destroy()
end

local function zatrpaj(o)
	local i = INFO[o]
	if not i or not o.Parent then
		return
	end
	-- spljošti po visini oko nivoa tla (dno ostaje na tlu): sneg ga polako zatrpa
	local s = 0.12
	local cilj = i.cf * CFrame.new(0, i.cy * s, 0)
	local tw = TweenService:Create(
		o,
		TweenInfo.new(CFG.nestajanje, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
		{ Size = Vector3.new(i.size.X, i.size.Y * s, i.size.Z), CFrame = cilj * i.rot }
	)
	i.tween = tw
	tw.Completed:Connect(function(st)
		if st == Enum.PlaybackState.Completed then
			ukloni(o)
		end
	end)
	tw:Play()
end

local function postavi(vlasnik, sablon, hit, napred)
	local up = hit.Normal
	local f = napred - up * napred:Dot(up)
	if f.Magnitude < 0.05 then
		return
	end
	f = f.Unit
	local desno = f:Cross(up)
	local cf = CFrame.fromMatrix(hit.Position, desno, up, -f)
	local rot = CFrame.Angles(0, CFG.okret + (math.random() - 0.5) * 0.12, 0)
	local cy = sablon:GetAttribute("CentarY") or 0.05
	local o = sablon:Clone()
	o.Anchored = true
	o.CanCollide = false
	o.CanQuery = false
	o.CanTouch = false
	o.CastShadow = false
	o.CFrame = cf * CFrame.new(0, cy, 0) * rot
	o.Parent = Svet
	INFO[o] = { vlasnik = vlasnik, cf = cf, rot = rot, size = o.Size, cy = cy }
	table.insert(ukupno, o)
	-- ograničenja: po igraču i ukupno (najstariji odlazi)
	local mojih = 0
	for k = #ukupno, 1, -1 do
		local x = ukupno[k]
		local ix = INFO[x]
		if ix and ix.vlasnik == vlasnik then
			mojih += 1
			if mojih > CFG.maxPoIgracu then
				table.remove(ukupno, k)
				ukloni(x)
			end
		end
	end
	while #ukupno > CFG.maxUkupno do
		ukloni(table.remove(ukupno, 1))
	end
	task.delay(CFG.trajanje, function()
		if o.Parent then
			zatrpaj(o)
			local k = table.find(ukupno, o)
			if k then
				table.remove(ukupno, k)
			end
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- praćenje likova
----------------------------------------------------------------------------------------------------
local likovi = {} -- lik -> stanje
local Sat = nil

local function prati(lik, igracX)
	local hum = lik:WaitForChild("Humanoid", 10)
	local root = lik:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then
		return
	end
	local function noga(a, b)
		return lik:FindFirstChild(a) or lik:FindFirstChild(b)
	end
	likovi[lik] = {
		vlasnik = igracX,
		hum = hum,
		root = root,
		L = { deo = noga("LeftFoot", "Left Leg"), posl = nil },
		D = { deo = noga("RightFoot", "Right Leg"), posl = nil },
		vy = 0,
		pauza = 0,
	}
	lik.AncestryChanged:Connect(function(_, p)
		if not p then
			likovi[lik] = nil
		end
	end)
end

local function dodajIgraca(p)
	if p.Character then
		task.spawn(prati, p.Character, p)
	end
	p.CharacterAdded:Connect(function(c)
		task.spawn(prati, c, p)
	end)
end
for _, p in ipairs(Players:GetPlayers()) do
	dodajIgraca(p)
end
Players.PlayerAdded:Connect(dodajIgraca)
-- botovi (tema TillDawn.Botovi): isti otisci kao kod igrača
task.spawn(function()
	local td = RS:WaitForChild("TillDawn", 60)
	local f = td and td:WaitForChild("Botovi", 60)
	if f then
		require(f:WaitForChild("Ucesnici")).pratiBotove(function(bot)
			dodajIgraca(bot)
		end)
	end
end)

local function dnoStopala(deo)
	local cf, sz = deo.CFrame, deo.Size
	return cf.Position - cf.UpVector * (sz.Y / 2)
end

local function korak(st, strana, trci, sad)
	local n = st[strana]
	local deo = n.deo
	if not deo or not deo.Parent then
		return
	end
	local p = dnoStopala(deo)
	if n.posl and (Vector3.new(p.X - n.posl.X, 0, p.Z - n.posl.Z)).Magnitude < CFG.minKorak then
		return
	end
	local hit = snegIspod(p)
	if not hit or (p.Y - hit.Kol.Y) > CFG.dodir then
		return
	end
	local grupa = trci and ("Trk" .. strana) or strana
	local sablon = izaberi(grupa, strana, st.vlasnik)
	if not sablon then
		return
	end
	n.posl = p
	local napred = st.root.CFrame.LookVector
	-- otisak ide tačno ispod stopala (sredina stopala malo ispred dna pete)
	postavi(st.vlasnik, sablon, hit, napred)
end

-- Faza 6: otisci po satu koraka (SatKoraka.Korak), za sve likove
local KretanjeF = RS:WaitForChild("Kretanje", 15)
local okS, SatM = false, nil
if KretanjeF and KretanjeF:FindFirstChild("SatKoraka") then
	okS, SatM = pcall(require, KretanjeF.SatKoraka)
end
Sat = okS and SatM or nil
if Sat then
	Sat.Korak:Connect(function(lik, stopalo, poz, brzina)
		if Folder:GetAttribute("Ukljuceno") == false or lik:GetAttribute("TD_PodZemljom") == true or lik:GetAttribute("TD_Juri") == true then
			return
		end
		local st = likovi[lik]
		if not st or not st.root.Parent or os.clock() < st.pauza then
			return
		end
		local kam = workspace.CurrentCamera
		if kam and (st.root.Position - kam.CFrame.Position).Magnitude > CFG.daljina then
			return
		end
		local strana = stopalo == "L" and "L" or "D"
		-- XZ od stopala, visina od lika (animacija stopala ne mora tačno da prati sat)
		local dno = st.root.Position.Y - (st.hum.HipHeight + st.root.Size.Y / 2)
		local hit = snegIspod(Vector3.new(poz.X, dno, poz.Z))
		if not hit then
			return
		end
		-- trčanje 20 × sneg u šumi 0,9 = 18, hod 12: granica 14,5
		local trci = brzina > math.min(CFG.brzinaTrk, 14.5)
		local sablon = izaberi(trci and ("Trk" .. strana) or strana, strana, st.vlasnik)
		if not sablon then
			return
		end
		st[strana].posl = poz
		postavi(st.vlasnik, sablon, hit, st.root.CFrame.LookVector)
	end)
end

local akum = 0
local osvezenoOd = 0
RunService.Heartbeat:Connect(function(dt)
	if Folder:GetAttribute("Ukljuceno") == false then
		return
	end
	akum += dt
	if akum < 1 / CFG.hz then
		return
	end
	local korakDt = akum
	akum = 0
	-- dok se trči, delovi terena stižu stalno; pregled celog terena najviše jednom u sekundi
	if prepravi and os.clock() - osvezenoOd >= 1 then
		prepravi = false
		osvezenoOd = os.clock()
		osvezi()
	end
	local kam = workspace.CurrentCamera
	if not kam or #tloDelovi == 0 then
		return
	end
	local kp = kam.CFrame.Position
	local sad = os.clock()
	for lik, st in pairs(likovi) do
		local root = st.root
		if root.Parent and st.hum.Health > 0 and (root.Position - kp).Magnitude < CFG.daljina then
			local v = root.AssemblyLinearVelocity
			local hor = Vector3.new(v.X, 0, v.Z).Magnitude
			-- doskok: brzo padao, sad stao na sneg
			if st.vy < -CFG.brzinaDoskok and v.Y > -6 then
				local hit = snegIspod(root.Position - Vector3.new(0, st.hum.HipHeight + root.Size.Y / 2 - 0.6, 0))
				if hit then
					local s = izaberi("Doskok", nil, st.vlasnik)
					if s then
						postavi(st.vlasnik, s, hit, root.CFrame.LookVector)
					end
					st.pauza = sad + 0.35
					st.L.posl = hit.Position
					st.D.posl = hit.Position
				end
			end
			st.vy = v.Y
			if not Sat and sad >= st.pauza and hor > 1.5 then
				local trci = hor > CFG.brzinaTrk
				korak(st, "L", trci, sad)
				korak(st, "D", trci, sad)
			end
		end
	end
end)
