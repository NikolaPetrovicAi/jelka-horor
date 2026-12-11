--!nocheck
--[[
	DETALJI OKO IGRAČA (LocalScript u StarterPlayer.StarterPlayerScripts)
	Sitna priroda na tlu koju telefon pravi sam, samo u krugu ~120 studova oko igrača:
	A3 grudve snega, B1 fleke iglica, B2 fleke zemlje (piljevina kod pilane), B3 šišarke,
	C1 suva trava, C2 paprat, D5 sitno granje (kora breze na zapadu), E1 kamenčići.
	Polja 32x32, seme po polju (isti raspored za sve igrače), bazen do CFG.maks komada,
	najsitnije stvari samo bliže, FPS čuvar spušta gustinu ispod ~28 FPS.
	Atributi na ReplicatedStorage.DetaljiOkoIgraca: Ukljuceno, Gustina. Na igraču: DetaljiGustina.
	Modeli: ReplicatedStorage.DetaljiOkoIgraca.Modeli (po prefiksu), dok ih nema: privremene kocke.
	Provera: print(_G.DOI.izvestaj()) na klijentu.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local Koren = RS:WaitForChild("DetaljiOkoIgraca")
local Polja = require(Koren:WaitForChild("PrirodaPolja"))
local Indeks = require(Koren:WaitForChild("IndeksPrirode"))
local igrac = Players.LocalPlayer

-- Biom i vidljivi materijal tla po tački (nit I, 11.12.): umesto starog ugla (Polja.biomZa)
-- koristi se modul Biomi i mapa PodlogaTerena; ako ih nema, ostaje stari račun.
local okB, Biomi = pcall(require, RS:WaitForChild("Biomi", 10))
if not okB then
	Biomi = nil
end
local okPT, PodlogaT = pcall(require, Koren:WaitForChild("PodlogaTerena", 10))
if not okPT then
	PodlogaT = nil
end
local BIOM_BROJ = { Sever = 1, Istok = 2, Jug = 3, Zapad = 4 }
local function biomTacke(x, z, rezerva)
	if Biomi then
		local ok, ime = pcall(Biomi.biom, x, z)
		if ok and BIOM_BROJ[ime] then
			return BIOM_BROJ[ime]
		end
	end
	return rezerva
end
local function materijalTacke(x, z)
	if PodlogaT then
		local ok, m = pcall(PodlogaT.materijal, x, z)
		if ok then
			return m
		end
	end
	return nil
end
-- množioci težina po vidljivom materijalu tla (ono što se vidi na tlu treba da odgovara detaljima)
local MAT_TEZINE = {
	Sever_Iglice_Gusto = { Iglice = 2.0, Sisarke = 1.5, Trava = 0.4 },
	Sever_Zemlja_Koren = { Zemlja = 2.5, Granje = 1.8, Iglice = 0.6, Grudve = 0.4 },
	Sever_Iglice_Sneg = { Grudve = 1.8, Iglice = 1.2 },
	Istok_Kamen_Sljunak = { Kamencici = 2.0, Grudve = 0.4, Trava = 0.4 },
	Istok_Led_Kamen = { Kamencici = 1.2, Trava = 0.2, Paprat = 0.2, Zemlja = 0.3 },
	Istok_Kamen_Sneg = { Kamencici = 1.5, Grudve = 1.4 },
	Jug_Sneg_Prljav = { Grudve = 1.4, Piljevina = 1.5 },
	Jug_Blato_Piljevina = { Zemlja = 2.0, Piljevina = 3.0, Granje = 1.5, Grudve = 0.3, Trava = 0.4 },
	Jug_Kolotrazine = { Grudve = 0.6, Trava = 0.3, Paprat = 0.2 },
	Zapad_Sneg_Dubok = { Grudve = 2.0, Trava = 0.6, Zemlja = 0.2 },
	Zapad_Sneg_Trava = { Trava = 2.0, KoraBreze = 1.5 },
	Zapad_Sneg_Kamen = { Kamencici = 1.8, Grudve = 1.2 },
}
local SNEZNI = {
	Baza_Sneg_Utaban = true, Zapad_Sneg_Dubok = true, Zapad_Sneg_Trava = true, Zapad_Sneg_Kamen = true,
	Jug_Sneg_Prljav = true, Jug_Kolotrazine = true, Sever_Iglice_Sneg = true, Istok_Kamen_Sneg = true,
}
-- šta prikriva granicu dva materijala (sitno, pored traka i većih modela)
local function detaljGranice(m1, m2)
	if SNEZNI[m1] or SNEZNI[m2] then
		return "Grudve"
	end
	local p = string.sub(m1 or "", 1, 5)
	if p == "Istok" then
		return "Kamencici"
	elseif p == "Sever" then
		return "Iglice"
	elseif p == "Jug_B" then
		return "Piljevina"
	end
	return "Grudve"
end

local CFG = {
	seme = 20261204,
	S = 32,
	radijus = 120,
	histereza = 20,
	maks = 600,
	gustina = 1.0,
	maksPoPolju = 34,
	budzetMs = 1.2,
	nagibMax = 38,
	sakriveno = CFrame.new(0, 10000, 0),
	fpsDole = 28,
	fpsGore = 45,
}

local E = {
	Grudve = { prefiks = "Sneg_Grudve_", dalj = 70, poravnaj = 0.7, sk = { 0.6, 1.4 }, utone = { 0.05, 0.25 }, nagni = 8,
		pr = { Vector3.new(1.6, 0.5, 1.2), Color3.fromRGB(240, 244, 250) } },
	Iglice = { prefiks = "Fleka_Iglice_", dalj = 120, poravnaj = 1, sk = { 0.8, 1.7 }, utone = { 0.0, 0.03 }, nagni = 0, ravno = true,
		pr = { Vector3.new(5, 0.08, 4), Color3.fromRGB(92, 70, 48) } },
	Zemlja = { prefiks = "Fleka_Zemlja_", dalj = 120, poravnaj = 1, sk = { 0.7, 1.5 }, utone = { 0.0, 0.03 }, nagni = 0, ravno = true,
		pr = { Vector3.new(4, 0.08, 3), Color3.fromRGB(84, 74, 58) } },
	Piljevina = { prefiks = "Fleka_Piljevina_", rezerva = "Zemlja", dalj = 120, poravnaj = 1, sk = { 0.8, 1.6 }, utone = { 0.0, 0.03 }, nagni = 0, ravno = true,
		pr = { Vector3.new(4, 0.08, 4), Color3.fromRGB(196, 160, 112) } },
	Sisarke = { prefiks = "Sisarke_", dalj = 45, poravnaj = 0.8, sk = { 0.8, 1.3 }, utone = { 0.02, 0.1 }, nagni = 10,
		pr = { Vector3.new(0.7, 0.35, 0.7), Color3.fromRGB(96, 62, 36) } },
	Trava = { prefiks = "Trava_Suva_", dalj = 110, poravnaj = 0.35, sk = { 0.7, 1.4 }, utone = { 0.1, 0.35 }, nagni = 8,
		pr = { Vector3.new(0.8, 1.4, 0.8), Color3.fromRGB(176, 150, 92) } },
	Paprat = { prefiks = "Paprat_", dalj = 100, poravnaj = 0.5, sk = { 0.7, 1.3 }, utone = { 0.1, 0.3 }, nagni = 6,
		pr = { Vector3.new(2.2, 0.8, 2.2), Color3.fromRGB(122, 84, 52) } },
	Granje = { prefiks = "Granje_Sitno_", dalj = 55, poravnaj = 0.9, sk = { 0.7, 1.4 }, utone = { 0.02, 0.12 }, nagni = 6,
		pr = { Vector3.new(2.4, 0.2, 0.3), Color3.fromRGB(70, 52, 38) } },
	KoraBreze = { prefiks = "Kora_Breza_Komad_", rezerva = "Granje", dalj = 50, poravnaj = 0.9, sk = { 0.7, 1.3 }, utone = { 0.02, 0.1 }, nagni = 10,
		pr = { Vector3.new(1.2, 0.15, 0.6), Color3.fromRGB(226, 222, 210) } },
	KoraBor = { prefiks = "Kora_Komad_", rezerva = "Granje", dalj = 50, poravnaj = 0.9, sk = { 0.7, 1.3 }, utone = { 0.02, 0.1 }, nagni = 10,
		pr = { Vector3.new(1.0, 0.15, 0.6), Color3.fromRGB(88, 60, 40) } },
	Kamencici = { prefiks = "Kamencici_", dalj = 70, poravnaj = 0.8, sk = { 0.7, 1.5 }, utone = { 0.05, 0.2 }, nagni = 12,
		pr = { Vector3.new(1.5, 0.4, 1.2), Color3.fromRGB(104, 108, 116) } },
}

local Svet = Instance.new("Folder")
Svet.Name = "DetaljiOkoIgraca_Lokalno"
Svet.Parent = workspace

local sabloni = {}

local function pripremiDeo(d)
	d.Anchored = true
	d.CanCollide = false
	d.CanTouch = false
	d.CanQuery = false
	d.CastShadow = false
	d.Locked = true
end

local function opisSablona(inst, privremeno)
	local s = { inst = inst, privremeno = privremeno }
	if inst:IsA("BasePart") then
		s.deo = true
		s.vel = inst.Size
		s.offset = inst.PivotOffset
		pripremiDeo(inst)
	else
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				pripremiDeo(d)
			end
		end
	end
	return s
end

local function privremeni(kljuc)
	local e = E[kljuc]
	local p = Instance.new("Part")
	p.Name = "Privremeno_" .. kljuc
	p.Size = e.pr[1]
	p.Color = e.pr[2]
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.PivotOffset = CFrame.new(0, -e.pr[1].Y / 2, 0)
	return opisSablona(p, true)
end

local function ucitajSablone()
	local folder = Koren:FindFirstChild("Modeli")
	local sve = folder and folder:GetDescendants() or {}
	for kljuc, e in pairs(E) do
		local lista = {}
		for _, d in ipairs(sve) do
			if (d:IsA("BasePart") or d:IsA("Model")) and string.sub(d.Name, 1, #e.prefiks) == e.prefiks
				and not (d.Parent and d.Parent:IsA("Model") and string.sub(d.Parent.Name, 1, #e.prefiks) == e.prefiks) then
				lista[#lista + 1] = d
			end
		end
		table.sort(lista, function(a, b)
			return a.Name < b.Name
		end)
		local s = {}
		for _, d in ipairs(lista) do
			s[#s + 1] = opisSablona(d, false)
		end
		sabloni[kljuc] = s
	end
	for kljuc, e in pairs(E) do
		if #sabloni[kljuc] == 0 and e.rezerva and #sabloni[e.rezerva] > 0 then
			sabloni[kljuc] = sabloni[e.rezerva]
		end
	end
	for kljuc in pairs(E) do
		if #sabloni[kljuc] == 0 then
			sabloni[kljuc] = { privremeni(kljuc) }
		end
	end
end

local bazen = {}
local aktivno = 0
local napravljeno = 0

local function uzmi(s)
	local stek = bazen[s]
	if stek and #stek > 0 then
		aktivno += 1
		return table.remove(stek)
	end
	if aktivno >= CFG.maks then
		return nil
	end
	local inst = s.inst:Clone()
	inst.Parent = Svet
	napravljeno += 1
	aktivno += 1
	return inst
end

local sakrijDelovi, sakrijCF = {}, {}
local function vrati(s, inst)
	local stek = bazen[s]
	if not stek then
		stek = {}
		bazen[s] = stek
	end
	stek[#stek + 1] = inst
	aktivno -= 1
	if s.deo then
		sakrijDelovi[#sakrijDelovi + 1] = inst
		sakrijCF[#sakrijCF + 1] = CFG.sakriveno
	else
		inst:PivotTo(CFG.sakriveno)
	end
end

local Mapa = workspace:WaitForChild("Mapa")
local Teren = Mapa:WaitForChild("Teren")
local zrak = RaycastParams.new()
zrak.FilterType = Enum.RaycastFilterType.Include
zrak.FilterDescendantsInstances = { Teren }
zrak.RespectCanCollide = true
zrak.IgnoreWater = true

local function tlo(x, z)
	local r = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1900, 0), zrak)
	if r then
		return r.Position.Y, r.Normal
	end
	return nil
end

local zone = {}
for _, t in ipairs(Polja.PRICE) do
	zone[#zone + 1] = { x = t[1], z = t[2], r = 12 }
end
for _, t in ipairs(Polja.VELIKA) do
	zone[#zone + 1] = { x = t[1], z = t[2], r = t[3] }
end
local function dodajZonuIzModela(m, cistina)
	local ok, cf, sz = pcall(function()
		if m:IsA("BasePart") then
			return m.CFrame, m.Size
		end
		return m:GetBoundingBox()
	end)
	if ok and cf and cf.Position.Y > -100 then
		zone[#zone + 1] = { x = cf.Position.X, z = cf.Position.Z, r = math.max(sz.X, sz.Z) / 2 + 2, cistina = cistina }
		return zone[#zone]
	end
end
local function zonaZa(x, z)
	for _, zz in ipairs(zone) do
		local dx, dz = x - zz.x, z - zz.z
		if dx * dx + dz * dz < zz.r * zz.r then
			return zz
		end
	end
	return nil
end

local polja = {}
local function kljucPolja(ix, iz)
	return ix * 65536 + iz
end

local function semePolja(ix, iz)
	local a = (ix * 73856093) % 4294967296
	local b = (iz * 19349663) % 4294967296
	return bit32.bxor(a, b, CFG.seme % 4294967296)
end

local function izaberi(rng, tabela)
	local s = 0
	for _, t in ipairs(tabela) do
		s += t[2]
	end
	if s <= 0 then
		return nil
	end
	local x = rng:NextNumber() * s
	for _, t in ipairs(tabela) do
		x -= t[2]
		if x <= 0 then
			return t[1]
		end
	end
	return tabela[#tabela][1]
end

local function blizuPrepreke(x, z, susedi)
	for _, o in ipairs(susedi) do
		local dx, dz = o.x - x, o.z - z
		local d2 = dx * dx + dz * dz
		local m
		if o.opis.deblo then
			m = o.deblo + 0.5
		elseif o.opis.kamen then
			m = o.R * 0.75
		elseif o.opis.zbun or o.opis.panj then
			m = o.R * 0.6
		elseif o.opis.balvan then
			m = 2.2 * o.sk
		else
			m = 0
		end
		if d2 < m * m then
			return true
		end
	end
	return false
end

local function generisi(ix, iz)
	local S = CFG.S
	local x0, z0 = ix * S, iz * S
	local cx, cz = x0 + S / 2, z0 + S / 2
	local rC = math.sqrt(cx * cx + cz * cz)
	local lista = {}
	if rC < Polja.rMin - S or rC > Polja.rMax + S then
		return lista
	end
	local rng = Random.new(semePolja(ix, iz))
	local susedi = Indeks.uKrugu(cx, cz, S * 0.75 + 24)
	local pilana = Polja.PILANA

	local function dodaj(kljuc, x, z, sk)
		if #lista >= CFG.maksPoPolju then
			return
		end
		if x < x0 or x >= x0 + S or z < z0 or z >= z0 + S then
			return
		end
		local r = math.sqrt(x * x + z * z)
		if r < Polja.rMin or r > Polja.rMax then
			return
		end
		local dS = Polja.staza(x, z)
		if dS < Polja.stazaMin + rng:NextNumber() * 3 then
			return
		end
		local zz = zonaZa(x, z)
		if zz and (not zz.cistina or E[kljuc].ravno or kljuc == "Granje" or kljuc == "Sisarke") then
			return
		end
		if blizuPrepreke(x, z, susedi) then
			return
		end
		local e = E[kljuc]
		local s = sabloni[kljuc]
		lista[#lista + 1] = {
			e = kljuc,
			var = 1 + math.floor(rng:NextNumber() * #s),
			x = x, z = z,
			sk = sk or (e.sk[1] + (e.sk[2] - e.sk[1]) * rng:NextNumber()),
			yaw = rng:NextNumber() * math.pi * 2,
			nag = (rng:NextNumber() - 0.5) * 2 * math.rad(e.nagni),
			nagSmer = rng:NextNumber() * math.pi * 2,
			utone = e.utone[1] + (e.utone[2] - e.utone[1]) * rng:NextNumber(),
			prag = rng:NextNumber(),
		}
	end

	for _, o in ipairs(susedi) do
		if o.x >= x0 and o.x < x0 + S and o.z >= z0 and o.z < z0 + S then
			local op = o.opis
			local krug = math.max(o.R * 0.9, 2)
			local function oko(od, do_)
				local a = rng:NextNumber() * math.pi * 2
				local d = o.deblo + od + (do_ - od) * rng:NextNumber()
				return o.x + math.cos(a) * d, o.z + math.sin(a) * d
			end
			if op.jela and not op.mala then
				if rng:NextNumber() < (op.veliko and 0.85 or 0.55) then
					local x, z = oko(0.7, 0.7 + krug * 0.4)
					dodaj("Iglice", x, z, op.veliko and 1.3 + 0.5 * rng:NextNumber() or nil)
				end
				if not op.suva then
					for _ = 1, (op.veliko and 3 or 1) do
						if rng:NextNumber() < 0.6 then
							local x, z = oko(0.5, krug * 0.8)
							dodaj("Sisarke", x, z)
						end
					end
					if rng:NextNumber() < (op.veliko and 0.7 or 0.4) then
						local x, z = oko(krug * 0.55, krug * 1.0)
						dodaj("Grudve", x, z)
					end
				end
				if rng:NextNumber() < (op.suva and 0.7 or 0.25) then
					local x, z = oko(0.5, krug * 0.9)
					dodaj("Granje", x, z)
				end
				if rng:NextNumber() < (op.veliko and 0.35 or 0.15) then
					local x, z = oko(0.3, 2)
					dodaj("KoraBor", x, z)
				end
			elseif op.breza then
				if rng:NextNumber() < 0.55 then
					local x, z = oko(0.3, 2.5)
					dodaj("KoraBreze", x, z)
				end
				if rng:NextNumber() < 0.45 then
					local x, z = oko(0.2, 1.2)
					dodaj("Trava", x, z)
				end
			elseif op.kamen then
				for _ = 1, (o.R > 5 and 2 or 1) do
					if rng:NextNumber() < 0.55 then
						local x, z = oko(o.R * 0.75, o.R * 1.15)
						dodaj("Kamencici", x, z)
					end
				end
			elseif op.panj or op.balvan then
				if rng:NextNumber() < 0.5 then
					local x, z = oko(o.R * 0.6, o.R * 1.2)
					dodaj(rng:NextNumber() < 0.5 and "Granje" or "Trava", x, z)
				end
			end
		end
	end

	local inf = Polja.info(cx, cz)
	local b = Polja.biomZa(cx, cz)
	local sec = b == 3 and Polja.secina(cx, cz) or 0
	local broj = math.floor(6 + 8 * (0.5 + 0.5 * inf.E) + rng:NextNumber() * 4)
	for _ = 1, broj do
		local x, z = x0 + rng:NextNumber() * S, z0 + rng:NextNumber() * S
		local i = Polja.info(x, z)
		local D = i.D
		local b = biomTacke(x, z, b)
		local mat = materijalTacke(x, z)
		local mt = (mat and MAT_TEZINE[mat]) or {}
		local uzStazu = (i.dS < i.sirinaStaze + 12) and 1 or 0
		local dp = math.huge
		if b == 3 then
			local dx, dz = x - pilana[1], z - pilana[2]
			dp = math.sqrt(dx * dx + dz * dz)
		end
		local izbor = izaberi(rng, {
			{ "Trava", ((1 - D) * ({ 0.6, 1.0, 1.4, 3.0 })[b] + 0.6 * i.E + 0.5 * uzStazu) * (mt.Trava or 1) },
			{ "Paprat", D * ({ 1.0, 0.25, 0.45, 0.2 })[b] * (mt.Paprat or 1) },
			{ "Iglice", D * ({ 0.7, 0.3, 0.35, 0.05 })[b] * (mt.Iglice or 1) },
			{ "Zemlja", (0.25 + ({ 0.2, 0.3, 0.9, 0.3 })[b] * (0.4 + uzStazu) + 0.8 * sec) * (mt.Zemlja or 1) },
			{ "Kamencici", ({ 0.35, 2.2, 0.4, 0.5 })[b] * (mt.Kamencici or 1) },
			{ "Grudve", (0.25 + 0.8 * D) * (mt.Grudve or 1) },
			{ "Granje", (0.2 + 2.0 * sec + 0.4 * D) * (mt.Granje or 1) },
			{ "KoraBreze", (b == 4 and 0.5 or 0) * (mt.KoraBreze or 1) },
			{ "Piljevina", ((dp < 70 and 3 * (1 - dp / 70) or 0) + (mt.Piljevina and 0.3 or 0)) * (mt.Piljevina or 1) },
			{ "Sisarke", (mt.Sisarke and 0.4 or 0) * (mt.Sisarke or 1) },
		})
		-- granica dva materijala tla u blizini: još jedan sitan detalj koji je prikriva
		if mat then
			local a = rng:NextNumber() * math.pi * 2
			local m2 = materijalTacke(x + math.cos(a) * 3, z + math.sin(a) * 3)
			if m2 and m2 ~= mat and rng:NextNumber() < 0.8 then
				local t = 0.3 + 0.4 * rng:NextNumber()
				dodaj(detaljGranice(mat, m2), x + math.cos(a) * 3 * t, z + math.sin(a) * 3 * t)
			end
		end
		if izbor then
			dodaj(izbor, x, z)
			if izbor == "Trava" or izbor == "Paprat" then
				for _ = 1, math.floor(rng:NextNumber() * (izbor == "Trava" and 4 or 3)) do
					local a = rng:NextNumber() * math.pi * 2
					local d = 0.8 + rng:NextNumber() * (izbor == "Trava" and 2.2 or 3.2)
					dodaj(izbor, x + math.cos(a) * d, z + math.sin(a) * d)
				end
			end
		end
	end
	return lista
end

local gustinaAuto = 1.0
local function gustina()
	if Koren:GetAttribute("Ukljuceno") == false then
		return 0
	end
	local g = Koren:GetAttribute("Gustina") or CFG.gustina
	local lg = igrac:GetAttribute("DetaljiGustina")
	if typeof(lg) == "number" then
		g *= lg
	end
	local ok, kvalitet = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if ok and kvalitet and kvalitet > 0 then
		if kvalitet <= 1 then
			return 0
		elseif kvalitet <= 3 then
			g *= 0.5
		elseif kvalitet <= 5 then
			g *= 0.8
		end
	end
	return g * gustinaAuto
end

local function cfZa(spec, y, normal)
	local e = E[spec.e]
	local up = Vector3.yAxis:Lerp(normal, e.poravnaj)
	if up.Magnitude < 1e-3 then
		up = Vector3.yAxis
	end
	up = up.Unit
	local osa = Vector3.yAxis:Cross(up)
	local rot = CFrame.identity
	if osa.Magnitude > 1e-4 then
		rot = CFrame.fromAxisAngle(osa.Unit, math.acos(math.clamp(up.Y, -1, 1)))
	end
	local nagib = CFrame.identity
	if spec.nag ~= 0 then
		nagib = CFrame.fromAxisAngle(Vector3.new(math.cos(spec.nagSmer), 0, math.sin(spec.nagSmer)), spec.nag)
	end
	local pos = Vector3.new(spec.x, y, spec.z) - up * spec.utone * spec.sk
	return CFrame.new(pos) * rot * nagib * CFrame.Angles(0, spec.yaw, 0)
end

local pomeriDelovi, pomeriCF = {}, {}
local oslobodiNajdalje

local function ukljuci(spec, d)
	if spec.y == nil then
		local y, n = tlo(spec.x, spec.z)
		if not y then
			return false, true
		end
		if n.Y < math.cos(math.rad(CFG.nagibMax)) and spec.e ~= "Kamencici" then
			spec.y = false
			return false
		end
		spec.y, spec.n = y, n
	end
	if spec.y == false then
		return false
	end
	local lista = sabloni[spec.e]
	local s = lista[((spec.var - 1) % #lista) + 1]
	local inst = uzmi(s)
	if not inst and oslobodiNajdalje(d) then
		inst = uzmi(s)
	end
	if not inst then
		return false, true
	end
	spec.s, spec.inst = s, inst
	local cf = cfZa(spec, spec.y, spec.n)
	if s.deo then
		inst.Size = s.vel * spec.sk
		local off = s.offset
		if off ~= CFrame.identity then
			off = CFrame.new(off.Position * spec.sk) * off.Rotation
			inst.PivotOffset = off
		end
		pomeriDelovi[#pomeriDelovi + 1] = inst
		pomeriCF[#pomeriCF + 1] = cf * off:Inverse()
	else
		pcall(inst.ScaleTo, inst, spec.sk)
		inst:PivotTo(cf)
	end
	return true
end

local function iskljuci(spec)
	if spec.inst then
		vrati(spec.s, spec.inst)
		spec.inst, spec.s = nil, nil
	end
end

local function isprazniPomeranja()
	if #sakrijDelovi > 0 then
		workspace:BulkMoveTo(sakrijDelovi, sakrijCF, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(sakrijDelovi)
		table.clear(sakrijCF)
	end
	if #pomeriDelovi > 0 then
		workspace:BulkMoveTo(pomeriDelovi, pomeriCF, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(pomeriDelovi)
		table.clear(pomeriCF)
	end
end

local red = {}
local tacka = Vector3.zero
local stat = { generisano = 0, oslobodjeno = 0, nemaTla = 0 }

function oslobodiNajdalje(d)
	local naj
	for _, p in pairs(polja) do
		if p.specs and p.d > d + 10 and (naj == nil or p.d > naj.d) then
			for _, s in ipairs(p.specs) do
				if s.inst then
					naj = p
					break
				end
			end
		end
	end
	if not naj then
		return false
	end
	for _, s in ipairs(naj.specs) do
		iskljuci(s)
	end
	naj.nedovrseno = true
	return true
end

local function oslobodi(p)
	if p.specs then
		for _, s in ipairs(p.specs) do
			iskljuci(s)
		end
	end
	polja[p.k] = nil
	stat.oslobodjeno += 1
end

local function uskladi(p, g, kraj)
	if not p.specs then
		p.specs = generisi(p.ix, p.iz)
		stat.generisano += 1
	end
	local gotovo = true
	for _, s in ipairs(p.specs) do
		if os.clock() > kraj then
			return false
		end
		local treba = s.prag < g and p.d <= E[s.e].dalj
		if treba and not s.inst and s.y ~= false then
			local ok, kasnije = ukljuci(s, p.d)
			if not ok and kasnije then
				gotovo = false
			end
		elseif not treba and s.inst then
			iskljuci(s)
		end
	end
	return gotovo
end

local function pozicijaIgraca()
	local lik = igrac.Character
	local hrp = lik and lik:FindFirstChild("HumanoidRootPart")
	if hrp then
		return hrp.Position
	end
	local cam = workspace.CurrentCamera
	return cam and cam.Focus.Position or Vector3.zero
end

local poslednjaG = -1
local function osvezi()
	tacka = pozicijaIgraca()
	local g = gustina()
	local S, R = CFG.S, CFG.radijus
	local px, pz = tacka.X, tacka.Z
	for ix = math.floor((px - R) / S), math.floor((px + R) / S) do
		for iz = math.floor((pz - R) / S), math.floor((pz + R) / S) do
			local dx, dz = ix * S + S / 2 - px, iz * S + S / 2 - pz
			if dx * dx + dz * dz <= (R + S * 0.5) ^ 2 then
				local k = kljucPolja(ix, iz)
				if not polja[k] then
					polja[k] = { k = k, ix = ix, iz = iz, d = 0, nivo = -1 }
				end
			end
		end
	end
	table.clear(red)
	for k, p in pairs(polja) do
		local dx, dz = p.ix * S + S / 2 - px, p.iz * S + S / 2 - pz
		p.d = math.max(0, math.sqrt(dx * dx + dz * dz) - S * 0.5)
		if p.d > R + CFG.histereza then
			oslobodi(p)
		else
			local nivo = (p.d <= 45 and 4) or (p.d <= 55 and 3) or (p.d <= 70 and 2) or (p.d <= 100 and 1) or 0
			if nivo ~= p.nivo or g ~= poslednjaG or p.nedovrseno then
				p.nivo = nivo
				red[#red + 1] = p
			end
		end
	end
	poslednjaG = g
	table.sort(red, function(a, b)
		return a.d < b.d
	end)
end

Indeks.naNovo(function(z)
	local S = CFG.S
	local ix0, iz0 = math.floor(z.x / S), math.floor(z.z / S)
	for ix = ix0 - 1, ix0 + 1 do
		for iz = iz0 - 1, iz0 + 1 do
			local p = polja[kljucPolja(ix, iz)]
			if p and p.specs then
				for _, s in ipairs(p.specs) do
					iskljuci(s)
				end
				p.specs = nil
				p.nedovrseno = true
			end
		end
	end
end)

local frejmovi, vremeF, losih, dobrih = 0, 0, 0, 0
local function fpsCuvar(dt)
	frejmovi += 1
	vremeF += dt
	if vremeF >= 2 then
		local fps = frejmovi / vremeF
		frejmovi, vremeF = 0, 0
		if fps < CFG.fpsDole then
			losih += 1
			dobrih = 0
			if losih >= 2 and gustinaAuto > 0.4 then
				gustinaAuto = math.max(0.4, gustinaAuto - 0.15)
				losih = 0
			end
		elseif fps > CFG.fpsGore then
			dobrih += 1
			losih = 0
			if dobrih >= 5 and gustinaAuto < 1 then
				gustinaAuto = math.min(1, gustinaAuto + 0.1)
				dobrih = 0
			end
		else
			losih, dobrih = 0, 0
		end
	end
end

local function izvestaj()
	local poE = {}
	local nPolja = 0
	for _, p in pairs(polja) do
		nPolja += 1
		if p.specs then
			for _, s in ipairs(p.specs) do
				if s.inst then
					poE[s.e] = (poE[s.e] or 0) + 1
				end
			end
		end
	end
	local t = {
		("DOI: aktivno %d / maks %d, napravljeno %d, polja %d, gustina %.2f (auto %.2f)"):format(
			aktivno, CFG.maks, napravljeno, nPolja, gustina(), gustinaAuto),
	}
	for k, n in pairs(poE) do
		local s = sabloni[k]
		t[#t + 1] = ("  %s %d%s"):format(k, n, (s and s[1] and s[1].privremeno) and " (privremene kocke)" or "")
	end
	t[#t + 1] = ("generisano polja %d, oslobodjeno %d"):format(stat.generisano, stat.oslobodjeno)
	return table.concat(t, "\n")
end

ucitajSablone()
local modeli = Koren:FindFirstChild("Modeli")
if modeli then
	local zakazano = false
	modeli.DescendantAdded:Connect(function()
		if zakazano then
			return
		end
		zakazano = true
		task.delay(1, function()
			zakazano = false
			for _, p in pairs(polja) do
				oslobodi(p)
			end
			for _, stek in pairs(bazen) do
				for _, inst in ipairs(stek) do
					inst:Destroy()
				end
			end
			bazen = {}
			napravljeno = 0
			ucitajSablone()
		end)
	end)
end

task.spawn(function()
	local Objekti = Mapa:WaitForChild("Objekti")
	local function pogledajPricu(m)
		if m.Parent and m.Parent.Name == "Price" and (m:IsA("Model") or m:IsA("BasePart")) then
			task.defer(dodajZonuIzModela, m, false)
		end
	end
	for _, d in ipairs(Objekti:GetDescendants()) do
		pogledajPricu(d)
	end
	Objekti.DescendantAdded:Connect(pogledajPricu)
	local blok = Mapa:FindFirstChild("Blokaut")
	local Markeri = blok and blok:FindFirstChild("Markeri")
	if Markeri then
		local function marker(m)
			local ime = string.lower(m.Name)
			if ime:find("cistin") or ime:find("zvezd") then
				local z = dodajZonuIzModela(m, true)
				if z then
					z.r = math.max(z.r, 70)
				end
			end
		end
		for _, m in ipairs(Markeri:GetChildren()) do
			marker(m)
		end
		Markeri.ChildAdded:Connect(marker)
	end
end)

Indeks.pokreni()

local sledeceOsvezavanje = 0
RunService.Heartbeat:Connect(function(dt)
	fpsCuvar(dt)
	local sad = os.clock()
	if sad >= sledeceOsvezavanje then
		sledeceOsvezavanje = sad + 0.25
		osvezi()
	end
	if #red == 0 then
		return
	end
	local kraj = sad + CFG.budzetMs / 1000
	local g = gustina()
	while #red > 0 and os.clock() < kraj do
		local p = red[1]
		if polja[p.k] ~= p then
			table.remove(red, 1)
		else
			local gotovo = uskladi(p, g, kraj)
			if gotovo then
				p.nedovrseno = nil
				table.remove(red, 1)
			else
				p.nedovrseno = true
				if os.clock() < kraj then
					table.remove(red, 1)
				end
			end
		end
	end
	isprazniPomeranja()
end)

_G.DOI = {
	izvestaj = izvestaj,
	CFG = CFG,
	E = E,
	polja = polja,
}
