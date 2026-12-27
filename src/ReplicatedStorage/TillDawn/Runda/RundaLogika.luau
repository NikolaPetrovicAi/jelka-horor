--!strict
--[[
	RUNDA LOGIKA  (ModuleScript "RundaLogika" u ReplicatedStorage.TillDawn.Runda) – nit R

	Čiste funkcije runde (bez `game`), testovi: python3 testovi/runda.py <luau>.
	Koristi ih server (ServerScriptService.TillDawn.Runda.Runda) i klijent (HUD, upozorenje na granici).

	  izaberiCuvara(tezine: { number }, r: number 0..1) -> indeks
	  tezinaCuvara(brojac, K) -> number
	  izaberiOpcije(biomi, r1, r2) -> (a, b)             dva različita bioma
	  prebrojGlasove(opcije, glasovi) -> { [biom]: broj }
	  pobednikGlasanja(opcije, glasovi, r) -> biom        nerešeno / bez glasova = random
	  ugaoOdOse(biom, x, z, K) -> stepeni 0..180
	  granica(biom, x, z, K) -> "Unutra" | "Upozorenje" | "Van"
	  uBazi(x, z, K) -> boolean
	  tacka(biom, ugaoStepeni, r, K) -> (x, z)
	  grupisi(n, prijatelji: (i, j) -> boolean) -> { broj }   ista vrednost = ista grupa (i preko zajedničkog prijatelja)
	  rasporedi(biom, brojTragaca, rnd, K, dozvoljeno?, grupe?) -> (cuvar {x,z}, tragaci { {x,z} })
	  treba(naPocetku, otislo, K) -> broj                koliko čuvar mora da uhvati do zore
	  uhvaceno(stanjaTragaca, ispalo) -> broj            ispali + oni koji trenutno leže
	  ishod(stanjaTragaca, imaCuvara, svanulo, ispalo?, treba?) -> "Tragaci" | "Cuvar" | nil
	  formatVreme(s) -> "2:31"
]]

export type Konfig = {
	TEZINA_PO_RUNDI: number,
	OSE: { [string]: { number } },
	GRANICA_R_MIN: number,
	GRANICA_R_MAX: number,
	GRANICA_UGAO: number,
	UPOZORENJE_UGAO: number,
	UPOZORENJE_R: number,
	BAZA_POLA: number,
	CUVAR_R: number,
	TRAGAC_R_MIN: number,
	TRAGAC_R_MAX: number,
	TRAGAC_UGAO: number,
	RAZMAK_OD_CUVARA: number,
	RAZMAK_TRAGACA: number,
	PRIJATELJ_RAZMAK: { number },
	PRIJATELJ_POKUSAJA: number,
	POKUSAJA: number,
	POLA_OD: number,
}

export type Tacka = { x: number, z: number }
export type Granica = "Unutra" | "Upozorenje" | "Van"

local L = {}

------------------------------------------------------------------ čuvar

function L.tezinaCuvara(brojac: number, k: Konfig): number
	return 1 + math.max(0, brojac) * k.TEZINA_PO_RUNDI
end

-- r u [0, 1). Vraća indeks izabranog (1..#tezine), 0 ako je lista prazna.
function L.izaberiCuvara(tezine: { number }, r: number): number
	local zbir = 0
	for _, t in tezine do
		zbir += math.max(0, t)
	end
	if #tezine == 0 then
		return 0
	end
	if zbir <= 0 then
		return math.clamp(math.floor(r * #tezine) + 1, 1, #tezine)
	end
	local cilj = r * zbir
	local acc = 0
	for i, t in tezine do
		acc += math.max(0, t)
		if cilj < acc then
			return i
		end
	end
	return #tezine
end

------------------------------------------------------------------ glasanje

function L.izaberiOpcije(biomi: { string }, r1: number, r2: number): (string, string)
	local n = #biomi
	local i = math.clamp(math.floor(r1 * n) + 1, 1, n)
	local j = math.clamp(math.floor(r2 * (n - 1)) + 1, 1, n - 1)
	if j >= i then
		j += 1
	end
	return biomi[i], biomi[j]
end

function L.prebrojGlasove(opcije: { string }, glasovi: { [any]: string }): { [string]: number }
	local broj: { [string]: number } = {}
	for _, o in opcije do
		broj[o] = 0
	end
	for _, g in glasovi do
		if broj[g] ~= nil then
			broj[g] += 1
		end
	end
	return broj
end

function L.pobednikGlasanja(opcije: { string }, glasovi: { [any]: string }, r: number): string
	local broj = L.prebrojGlasove(opcije, glasovi)
	local najvise = -1
	local najbolji: { string } = {}
	for _, o in opcije do
		local b = broj[o]
		if b > najvise then
			najvise = b
			najbolji = { o }
		elseif b == najvise then
			table.insert(najbolji, o)
		end
	end
	return najbolji[math.clamp(math.floor(r * #najbolji) + 1, 1, #najbolji)]
end

------------------------------------------------------------------ prostor

function L.ugaoOdOse(biom: string, x: number, z: number, k: Konfig): number
	local osa = k.OSE[biom]
	local r = math.sqrt(x * x + z * z)
	if not osa or r < 1e-6 then
		return 0
	end
	local cos = (x * osa[1] + z * osa[2]) / r
	return math.deg(math.acos(math.clamp(cos, -1, 1)))
end

function L.granica(biom: string, x: number, z: number, k: Konfig): Granica
	local r = math.sqrt(x * x + z * z)
	local ugao = L.ugaoOdOse(biom, x, z, k)
	if r < k.GRANICA_R_MIN or r > k.GRANICA_R_MAX or ugao > k.GRANICA_UGAO then
		return "Van"
	end
	if r < k.GRANICA_R_MIN + k.UPOZORENJE_R or r > k.GRANICA_R_MAX - k.UPOZORENJE_R or ugao > k.UPOZORENJE_UGAO then
		return "Upozorenje"
	end
	return "Unutra"
end

function L.uBazi(x: number, z: number, k: Konfig): boolean
	return math.abs(x) <= k.BAZA_POLA and math.abs(z) <= k.BAZA_POLA
end

-- Tačka na uglu (stepeni, + = u smeru kazaljke gledano odozgo) od ose bioma i daljini r.
function L.tacka(biom: string, ugaoStepeni: number, r: number, k: Konfig): (number, number)
	local osa = k.OSE[biom] or { 0, -1 }
	local a = math.rad(ugaoStepeni)
	local c, s = math.cos(a), math.sin(a)
	local x = osa[1] * c - osa[2] * s
	local z = osa[1] * s + osa[2] * c
	return x * r, z * r
end

local function daljina(a: Tacka, b: Tacka): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- Grupa = najmanji indeks u njoj. A i B su u istoj grupi i kad se ne znaju, ako obojica imaju prijatelja C.
function L.grupisi(n: number, prijatelji: (i: number, j: number) -> boolean): { number }
	local g: { number } = {}
	for i = 1, n do
		g[i] = i
	end
	for i = 1, n do
		for j = i + 1, n do
			local a, b = math.min(g[i], g[j]), math.max(g[i], g[j])
			if a ~= b and prijatelji(i, j) then
				for k = 1, n do
					if g[k] == b then
						g[k] = a
					end
				end
			end
		end
	end
	return g
end

-- Tačka pored prvog iz grupe. Prva polovina pokušaja je tik uz njega, posle se krug širi do 2,5 puta.
-- nil = nema mesta (stene, voda, granica): igrač onda dobije običnu tačku.
local function poredPrijatelja(
	biom: string,
	tragaci: { Tacka },
	grupe: { number },
	cuvar: Tacka,
	rnd: () -> number,
	k: Konfig,
	dozvoljeno: ((x: number, z: number) -> boolean)?
): Tacka?
	local moja = grupe[#tragaci + 1]
	local prvi = if moja then table.find(grupe, moja) else nil
	local uz = if prvi then tragaci[prvi] else nil
	if not uz then
		return nil
	end
	local od, do_ = k.PRIJATELJ_RAZMAK[1], k.PRIJATELJ_RAZMAK[2]
	for i = 1, k.PRIJATELJ_POKUSAJA do
		local sire = 1 + 1.5 * math.max(0, 2 * i / k.PRIJATELJ_POKUSAJA - 1)
		local a, d = rnd() * 2 * math.pi, od + rnd() * (do_ * sire - od)
		local t: Tacka = { x = uz.x + math.cos(a) * d, z = uz.z + math.sin(a) * d }
		local ok = daljina(t, cuvar) >= k.RAZMAK_OD_CUVARA and L.granica(biom, t.x, t.z, k) == "Unutra"
		if ok then
			for j, x in tragaci do
				if daljina(t, x) < (if grupe[j] == moja then od else k.RAZMAK_TRAGACA) then
					ok = false
					break
				end
			end
		end
		if ok and (not dozvoljeno or dozvoljeno(t.x, t.z)) then
			return t
		end
	end
	return nil
end

-- Čuvar na sredini bioma, tragači raštrkani (najmanje RAZMAK_OD_CUVARA od čuvara, RAZMAK_TRAGACA međusobno).
-- rnd() -> [0, 1). dozvoljeno(x, z) (nije obavezno): npr. da li je tačka zaista u biomu i na tlu.
-- grupe (nije obavezno, iz L.grupisi): tragači iste grupe se stvore jedan pored drugog.
-- Ako posle POKUSAJA nema mesta, razmak se prepolovi (igra uvek dobije tačke).
function L.rasporedi(
	biom: string,
	brojTragaca: number,
	rnd: () -> number,
	k: Konfig,
	dozvoljeno: ((x: number, z: number) -> boolean)?,
	grupe: { number }?
): (Tacka, { Tacka })
	local cx, cz = L.tacka(biom, 0, k.CUVAR_R, k)
	local cuvar: Tacka = { x = cx, z = cz }
	if dozvoljeno and not dozvoljeno(cx, cz) then
		-- pomeri čuvara malo dok ne nađe tlo
		for i = 1, 40 do
			local x, z = L.tacka(biom, (rnd() - 0.5) * 20, k.CUVAR_R + (rnd() - 0.5) * 160, k)
			if dozvoljeno(x, z) then
				cuvar = { x = x, z = z }
				break
			end
		end
	end
	local tragaci: { Tacka } = {}
	for _ = 1, brojTragaca do
		local razmakC, razmakT = k.RAZMAK_OD_CUVARA, k.RAZMAK_TRAGACA
		local nadjena: Tacka? = if grupe then poredPrijatelja(biom, tragaci, grupe, cuvar, rnd, k, dozvoljeno) else nil
		for krug = 1, 4 do
			if nadjena then
				break
			end
			for _ = 1, k.POKUSAJA do
				local ugao = (rnd() * 2 - 1) * k.TRAGAC_UGAO
				local r = k.TRAGAC_R_MIN + rnd() * (k.TRAGAC_R_MAX - k.TRAGAC_R_MIN)
				local x, z = L.tacka(biom, ugao, r, k)
				local t: Tacka = { x = x, z = z }
				local ok = daljina(t, cuvar) >= razmakC
				if ok then
					for _, d in tragaci do
						if daljina(t, d) < razmakT then
							ok = false
							break
						end
					end
				end
				if ok and (krug == 4 or not dozvoljeno or (dozvoljeno :: any)(x, z)) then
					nadjena = t
					break
				end
			end
			razmakC, razmakT = razmakC * 0.5, razmakT * 0.5
		end
		if not nadjena then
			local x, z = L.tacka(biom, (rnd() * 2 - 1) * k.TRAGAC_UGAO, k.TRAGAC_R_MIN, k)
			nadjena = { x = x, z = z }
		end
		table.insert(tragaci, nadjena :: Tacka)
	end
	return cuvar, tragaci
end

------------------------------------------------------------------ ishod

-- naPocetku = tragača na početku noći, otislo = oni koji su sami izašli (ne računaju se nikome).
function L.treba(naPocetku: number, otislo: number, k: { POLA_OD: number }): number
	local n = math.max(1, naPocetku - otislo)
	return if naPocetku >= k.POLA_OD then math.ceil(n / 2) else n
end

function L.uhvaceno(stanjaTragaca: { string? }, ispalo: number): number
	local n = ispalo
	for _, s in stanjaTragaca do
		if s == "Pao" then
			n += 1
		end
	end
	return n
end

-- stanjaTragaca: TD_Stanje svakog tragača koji je još u rundi ("Aktivan" | "Pao" | "Ispao"; nil = Aktivan).
-- Tragači pobeđuju ako je svanulo, a bar jedan nije ispao. Čuvar pobeđuje kad nijedan tragač nije Aktivan
-- (svi su pali ili ispali: niko ne može da digne drugara), i u zoru ako je uhvatio bar `treba`. Bez čuvara (proba) runda traje do zore.
function L.ishod(stanjaTragaca: { string? }, imaCuvara: boolean, svanulo: boolean, ispalo: number?, treba: number?): string?
	local aktivnih, ziv = 0, 0
	for _, s in stanjaTragaca do
		if s ~= "Ispao" then
			ziv += 1
			if s ~= "Pao" then
				aktivnih += 1
			end
		end
	end
	if svanulo and imaCuvara and treba and L.uhvaceno(stanjaTragaca, ispalo or 0) >= treba then
		return "Cuvar"
	end
	if svanulo then
		return if ziv > 0 then "Tragaci" else "Cuvar"
	end
	if imaCuvara and aktivnih == 0 then
		return "Cuvar"
	end
	return nil
end

function L.formatVreme(s: number): string
	local ukupno = math.max(0, math.ceil(s))
	return string.format("%d:%02d", ukupno // 60, ukupno % 60)
end

return L
