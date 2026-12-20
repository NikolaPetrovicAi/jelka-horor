--[[
	Šuma do ograde baze 4×4 (nit "Dizajniraj topli i sigurni trg", Nikola 20.12.2026)
	Jednokratni alat za Command Bar / execute_luau u EDIT modu. NIJE skripta igre.

	Popunjava prazan pojas između ograde baze (kvadrat ±138) i postojeće šume (~r345),
	da šuma počne odmah iza ograde (kontrast toplo/hladno). Samo DODAJE; ništa postojeće ne dira.
	Novo ide u workspace.Mapa.Objekti.<Biom>.Priroda_DoBaze (IndeksPrirode/GranjeSavija ih vide).
	Šabloni: ServerStorage.Modeli_Faza5 (Faza5_Postavi.stavi), isto kao raspored prirode.

	Pravila:
	  - čist pojas 8 studova odmah uz ogradu (sneg, svetlo lampiona se vidi)
	  - 4 izlaza (ose x=0 i z=0) ostaju staze: ništa bliže od 12 do ose
	  - ispred kapije svakog placa prolaz širine 16 i dubine 26, pa šuma
	  - gusto uz ogradu ("zid" sa rupama), ređe ka r345 gde se spaja sa postojećom šumom
	  - razmak od postojećih stabala i kamenja

	Upotreba:
	  _G.SB.pokreni({suvo = true})   -- samo broji (ništa ne postavlja)
	  _G.SB.pokreni()                -- postavi
	  _G.SB.izvestaj()               -- koliko je postavljeno po biomu
	  _G.SB.obrisi()                 -- briše SAMO Priroda_DoBaze (vraća stanje pre alata)
]]

local ServerStorage = game:GetService("ServerStorage")
local P = require(ServerStorage.Modeli_Faza5.Faza5_Postavi)

local SB = {}

local CFG = {
	seme = 20261220,
	ograda = 138,
	cistPojas = 8,
	rSpoj = 360, -- dokle ide novi pojas (postojeća šuma počinje oko 345)
	osaStaze = 12,
	kapijaSirina = 8, -- pola širine prolaza ispred kapije
	kapijaDubina = 26,
	gustina = 0.75, -- množilac (telefon); 1.0 = ~1280 objekata
	maksObjekata = 1100,
	nagibMin = 0.82, -- normal.Y
}

local BIOM_FOLDER = { "Biom1_CrnaSuma", "Biom2_PeciniRudnik", "Biom3_DrvosecinKamp", "Biom4_BrezovaSumaGroblje" }

-- kapije placeva (KonfigPlaca.PLACEVI): centar polja + smer ka spolja
local KAPIJE = {
	{ 36, -108, 0, -1 }, { 108, -36, 1, 0 }, { 108, 36, 1, 0 }, { 108, 108, 0, 1 }, { 36, 108, 0, 1 },
	{ -36, 108, 0, 1 }, { -108, 36, -1, 0 }, { -108, -36, -1, 0 }, { -108, -108, 0, -1 }, { -36, -108, 0, -1 },
}

-- {šablon, minSkala, maxSkala, težina, R (zauzeto mesto)}
local MIX = {
	Biom1_CrnaSuma = {
		big = { { "Drvo_Jela_Obicna_01", 1.3, 2.1, 4, 3.5 }, { "Drvo_Jela_Velika_01", 0.85, 1.15, 2, 6.5 }, { "Drvo_Jela_Mlada_01", 1.4, 2.4, 2, 1.8 } },
		small = { { "Zbun_Kleka_01", 0.8, 1.5, 2, 1.4 }, { "Zbun_Snezni_01", 0.8, 1.5, 2, 2.4 }, { "Grana_Pala_02", 0.8, 1.3, 1, 1.5 }, { "Panj_Truli_01", 0.9, 1.3, 1, 1.4 } },
	},
	Biom2_PeciniRudnik = {
		big = { { "Drvo_Jela_Obicna_01", 1.3, 2.0, 4, 3.5 }, { "Drvo_Jela_Suva_01", 0.9, 1.4, 2, 3.5 }, { "Drvo_Jela_Mlada_01", 1.4, 2.4, 2, 1.8 } },
		small = { { "Kamen_Mali_01", 0.8, 1.6, 2, 1.4 }, { "Kamen_Srednji_01", 0.7, 1.3, 1, 3.4 }, { "Zbun_Suvi_01", 0.8, 1.4, 2, 1.4 } },
	},
	Biom3_DrvosecinKamp = {
		big = { { "Drvo_Jela_Obicna_01", 1.3, 2.0, 4, 3.5 }, { "Drvo_Jela_Mlada_01", 1.4, 2.4, 3, 1.8 }, { "Drvo_Jela_Velika_01", 0.85, 1.1, 1, 6.5 } },
		small = { { "Panj_Obicni_01", 0.9, 1.4, 3, 1.4 }, { "Zbun_Snezni_01", 0.8, 1.4, 2, 2.4 }, { "Grana_Pala_02", 0.8, 1.3, 1, 1.5 } },
	},
	Biom4_BrezovaSumaGroblje = {
		big = { { "Drvo_Breza_01", 1.0, 1.45, 3, 2.6 }, { "Drvo_Breza_02", 1.0, 1.3, 3, 2.8 }, { "Drvo_Jela_Suva_01", 0.9, 1.4, 1, 3.5 } },
		small = { { "Zbun_Suvi_01", 0.8, 1.5, 3, 1.4 }, { "Kamen_Mali_01", 0.8, 1.5, 1, 1.4 }, { "Grana_Pala_02", 0.8, 1.2, 1, 1.5 } },
	},
}

local function pick(rng: Random, list)
	local tot = 0
	for _, e in list do tot += e[4] end
	local r = rng:NextNumber() * tot
	for _, e in list do
		r -= e[4]
		if r <= 0 then return e end
	end
	return list[#list]
end

local function biomIndeks(x: number, z: number, rng: Random): number
	local a = math.deg(math.atan2(z, x)) + rng:NextNumber(-8, 8)
	if a > 180 then a -= 360 elseif a < -180 then a += 360 end
	if a >= -45 and a < 45 then return 2 end
	if a >= 45 and a < 135 then return 3 end
	if a >= -135 and a < -45 then return 1 end
	return 4
end

-- da li je tačka dozvoljena (van baze, van staza, van prolaza kapija)
local function slobodno(x: number, z: number, rng: Random): boolean
	local kv = math.max(math.abs(x), math.abs(z))
	if kv < CFG.ograda + CFG.cistPojas + rng:NextNumber(0, 4) then return false end
	if math.sqrt(x * x + z * z) > CFG.rSpoj then return false end
	if math.abs(x) < CFG.osaStaze + rng:NextNumber(0, 6) or math.abs(z) < CFG.osaStaze + rng:NextNumber(0, 6) then return false end
	for _, k in KAPIJE do
		local gx, gz = k[1] + k[3] * 30, k[2] + k[4] * 30 -- tačka kapije na ogradi
		local dx, dz = x - gx, z - gz
		local duz = dx * k[3] + dz * k[4] -- napred od kapije
		local pop = math.abs(dx * k[4] - dz * k[3]) -- popreko
		if duz > -2 and duz < CFG.kapijaDubina and pop < CFG.kapijaSirina + rng:NextNumber(0, 3) then return false end
	end
	return true
end

-- gustina: 1 uz ogradu, pada ka rSpoj; šum da bude nepravilno (rupe u zidu)
local function gustina(x: number, z: number): number
	local kv = math.max(math.abs(x), math.abs(z))
	local t = math.clamp((kv - CFG.ograda) / (CFG.rSpoj - CFG.ograda), 0, 1)
	local osnovna = 1 - 0.65 * t
	local sum = math.noise(x / 45, z / 45, 3.7) -- -0.5..0.5
	return math.clamp(osnovna * (0.75 + 1.1 * sum), 0, 1.2) * CFG.gustina
end

-- postojeće stvari u blizini (stabla, kamenje), da se ne preklapa
local function postojece(): { { number } }
	local lista = {}
	local O = workspace.Mapa:FindFirstChild("Objekti")
	if not O then return lista end
	for _, d in O:GetDescendants() do
		if d:IsA("Model") and d.Parent and not d.Parent:IsA("Model") then
			local p = d:GetPivot().Position
			if p.X * p.X + p.Z * p.Z < 440 * 440 then
				local e = d:GetExtentsSize()
				table.insert(lista, { p.X, p.Z, math.min(math.max(e.X, e.Z) * 0.35, 12) })
			end
		end
	end
	return lista
end

local function zauzeto(lista, x: number, z: number, r: number): boolean
	for _, e in lista do
		local dx, dz = x - e[1], z - e[2]
		local m = r + e[3]
		if dx * dx + dz * dz < m * m then return true end
	end
	return false
end

local stanje = { postavljeno = 0, poBiomu = { 0, 0, 0, 0 }, gotovo = false }

function SB.pokreni(opcije: { suvo: boolean? }?)
	local suvo = opcije and opcije.suvo or false
	local rng = Random.new(CFG.seme)
	local lista = postojece()
	local pre = #lista
	stanje = { postavljeno = 0, poBiomu = { 0, 0, 0, 0 }, gotovo = false }
	local folderi = {}
	if not suvo then
		for i, b in BIOM_FOLDER do
			local bf = workspace.Mapa.Objekti:FindFirstChild(b)
			if not bf then bf = Instance.new("Folder"); bf.Name = b; bf.Parent = workspace.Mapa.Objekti end
			local f = bf:FindFirstChild("Priroda_DoBaze") or Instance.new("Folder")
			f.Name = "Priroda_DoBaze"; f.Parent = bf
			folderi[i] = f
		end
	end
	-- kandidati: mreža 9×9 sa pomakom (Poisson-lik razmak preko provere zauzetosti)
	local K = 9
	local br = 0
	for gx = -CFG.rSpoj, CFG.rSpoj, K do
		for gz = -CFG.rSpoj, CFG.rSpoj, K do
			if stanje.postavljeno >= CFG.maksObjekata then break end
			local x, z = gx + rng:NextNumber(0, K), gz + rng:NextNumber(0, K)
			if not slobodno(x, z, rng) then continue end
			local g = gustina(x, z)
			local bi = biomIndeks(x, z, rng)
			local mix = MIX[BIOM_FOLDER[bi]]
			local e
			if rng:NextNumber() < 0.62 * g then
				e = pick(rng, mix.big)
			elseif rng:NextNumber() < 0.35 * g then
				e = pick(rng, mix.small)
			else
				continue
			end
			local s = rng:NextNumber(e[2], e[3])
			local r = e[5] * s * 0.8
			if zauzeto(lista, x, z, r) then continue end
			local y, n = P.tlo(x, z)
			if n.Y < CFG.nagibMin then continue end
			if not suvo then
				local ok = pcall(P.stavi, e[1], x, z, folderi[bi], {
					yaw = rng:NextNumber(0, 360), scale = s, y = y, sink = (e[5] > 2.5) and 0.5 or 0.1,
				})
				if not ok then continue end
			end
			table.insert(lista, { x, z, r })
			stanje.postavljeno += 1
			stanje.poBiomu[bi] += 1
			br += 1
			if br % 40 == 0 then task.wait() end
		end
	end
	stanje.gotovo = true
	print(("[SumaDoBaze] %s: %d (sever %d, istok %d, jug %d, zapad %d); postojećih u r440: %d"):format(
		suvo and "SUVO (ništa nije postavljeno)" or "postavljeno", stanje.postavljeno,
		stanje.poBiomu[1], stanje.poBiomu[2], stanje.poBiomu[3], stanje.poBiomu[4], pre))
	return stanje.postavljeno
end

function SB.izvestaj()
	local n = 0
	for _, b in BIOM_FOLDER do
		local bf = workspace.Mapa.Objekti:FindFirstChild(b)
		local f = bf and bf:FindFirstChild("Priroda_DoBaze")
		local k = f and #f:GetChildren() or 0
		n += k
		print(("[SumaDoBaze] %s: %d"):format(b, k))
	end
	print(("[SumaDoBaze] ukupno: %d"):format(n))
	return n
end

function SB.obrisi()
	local n = 0
	for _, b in BIOM_FOLDER do
		local bf = workspace.Mapa.Objekti:FindFirstChild(b)
		local f = bf and bf:FindFirstChild("Priroda_DoBaze")
		if f then n += #f:GetChildren(); f:Destroy() end
	end
	print(("[SumaDoBaze] obrisano: %d"):format(n))
	return n
end

SB.CFG = CFG
_G.SB = SB
return SB
