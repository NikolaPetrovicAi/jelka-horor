--!strict
--[[
	CUVAR LOGIKA  (ModuleScript "CuvarLogika" u ReplicatedStorage.TillDawn.Cuvar, nit L)

	Čiste funkcije (bez game/Instance), da se testiraju van Roblox-a: testovi/pokreni_cuvar.py.

	  CuvarLogika.izaberiMetu(cuvar, kandidati, k) -> indeks?   koga zgrabi (najbliži ispred, u dometu)
	  CuvarLogika.animacija(brzina, cuci, k) -> (ime, brzinaPustanja)
	  CuvarLogika.talasPoluprecnik(jacina, starost, k) -> poluprecnik?, providnost?   (nil = talas je gotov)
	  CuvarLogika.pomocNova(sada) -> Pomoc;  CuvarLogika.pomocKorak(pomoc, brzina, ometen, sada, k, tragaca, ukupno, mozeJuris) -> slusa, vremeZaTrag
	  CuvarLogika.tragPauza(tragaca, k, ukupno?) -> s   razmak između dva traga: manje tragača = duže
	      ukupno = tragača na početku runde (1-3: TRAG_MALO / HLADJENJE_MALO); tragaca = koliko ih je još u rundi
	  CuvarLogika.tragUspori(pomoc, dt, sunjaSe, k, ukupno)   najbliži tragač se šunja: znak stiže kasnije
	  CuvarLogika.tragOko(x, z, rnd, k) -> x, z   mesto blizu tragača (TRAG_MIN..TRAG_MAX)
	  CuvarLogika.uzIvicu(x, y, iza, sirina, visina, ivica) -> x, y   tačka na ekranu, ili uz ivicu ako se ne vidi
	  CuvarLogika.juriTrajanje(daljina, k.JURI), juriHladjenje(tragaca, k.JURI, ukupno?), juriPrvi(k.JURI, ukupno?), juriSpremno(sada, hladjenje, kraj, k.JURI), juriDeo(t) -> 0..1   juriš preko mape
	  CuvarLogika.uglacaj(visine) -> visine   putanja juriša: preko brda, bez trzaja
	  CuvarLogika.osaBioma(x, z, ose) -> biom;  CuvarLogika.naMapu(osa, x, z, k.MAPA) -> u, v (0..1);  CuvarLogika.saMape(osa, u, v, k.MAPA) -> x, z
	  CuvarLogika.izaberiObrise(kandidati, najvise, radijus) -> granica   (sortira i skrati listu)
	  CuvarLogika.providnostObrisa(daljina, granica, k) -> number
	  CuvarLogika.uVidnomPolju(dx, dz, pogledX, pogledZ, polaUgla, r) -> boolean
	  CuvarLogika.cvorTla(ix, iz, korak) -> x, z;  CuvarLogika.providnostTla(daljina, radijus, k) -> number
	  CuvarLogika.okretCilj(stepeniPoSekundi, k.KAMERA) -> -1..1;  CuvarLogika.opruga(x, v, cilj, w, z, dt) -> x, v
	  CuvarLogika.preseciKodKamere(az, bz, blizu) -> t?   za sečenje linije iza kamere
]]

local L = {}

export type Tacka = { x: number, y: number, z: number }
export type Kandidat = { x: number, y: number, z: number, aktivan: boolean }
export type Cuvar = { x: number, y: number, z: number, lookX: number, lookZ: number }

-- Vraća indeks kandidata koga čuvar hvata ili nil (promašaj).
-- Kandidat mora biti aktivan, u horizontalnom dometu (+ tolerancija), u visini i u uglu ispred čuvara.
-- Vrlo blizu (< 2 studa) ugao se ne gleda (stoji mu pod nogama).
function L.izaberiMetu(c: Cuvar, kandidati: { Kandidat }, k: any): number?
	local domet = k.ZGRABI_DOMET + (k.ZGRABI_TOLERANCIJA or 0)
	local cosUgao = math.cos(math.rad(k.ZGRABI_UGAO))
	local lx, lz = c.lookX, c.lookZ
	local ld = math.sqrt(lx * lx + lz * lz)
	if ld < 1e-6 then
		lx, lz, ld = 0, -1, 1
	end
	lx, lz = lx / ld, lz / ld
	local najbolji: number? = nil
	local najblize = math.huge
	for i, m in kandidati do
		if m.aktivan then
			local dx, dz = m.x - c.x, m.z - c.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= domet and math.abs(m.y - c.y) <= k.ZGRABI_VISINA then
				local ispred = d < 2 or (dx * lx + dz * lz) / d >= cosUgao
				if ispred and d < najblize then
					najblize = d
					najbolji = i
				end
			end
		end
	end
	return najbolji
end

local function ogranici(v: number, a: number, b: number): number
	return math.max(a, math.min(b, v))
end

-- Koja animacija kretanja i kojom brzinom (AdjustSpeed).
function L.animacija(brzina: number, cuci: boolean, k: any): (string, number)
	local A = k.ANIMACIJE
	if brzina < k.ANIM_STOJI_ISPOD then
		return "Osluskivanje", 1
	end
	local ime = if cuci then "Sunjanje" elseif brzina >= k.ANIM_TRK_OD then "Trk" else "Hod"
	local prirodna = A[ime].prirodna
	local b = if prirodna > 0 then brzina / prirodna else 1
	return ime, ogranici(b, k.ANIM_BRZINA_MIN, k.ANIM_BRZINA_MAX)
end

-- Talas: brzo naraste do poluprečnika po jačini, pa izbledi. nil kad je gotov.
function L.talasPoluprecnik(jacina: number, starost: number, k: any): (number?, number?)
	if starost < 0 or starost >= k.TALAS_TRAJANJE then
		return nil, nil
	end
	local j = ogranici(jacina, 0, 1)
	local pun = k.TALAS_MIN + (k.TALAS_MAX - k.TALAS_MIN) * j
	local rast = ogranici(starost / k.TALAS_RAST, 0, 1)
	local r = pun * (1 - (1 - rast) * (1 - rast)) -- ease-out
	-- tiši talas je i bleđi; bledi od početka do kraja
	local osnova = 0.55 - 0.5 * j -- 0.55 (tih) .. 0.05 (glasan)
	local p = osnova + (1 - osnova) * (starost / k.TALAS_TRAJANJE)
	return math.max(r, 0.2), ogranici(p, 0, 1)
end

-- Slušanje i trag jednog čuvara. tisinaOd pomera onaj ko javi da je nešto čuo, tragOd i javljeno onaj ko pošalje trag.
-- javljeno = trag je već stigao otkad je juriš otključan.
export type Pomoc = { stojiOd: number?, tisinaOd: number, tragOd: number, slusa: boolean, javljeno: boolean }

function L.pomocNova(sada: number): Pomoc
	return { stojiOd = nil, tisinaOd = sada, tragOd = sada, slusa = false, javljeno = false }
end

function L.tragPauza(tragaca: number, k: any, ukupno: number?): number
	return k.TRAG_MALO[ukupno or 0] or math.max(k.TRAG_NAJMANJE, k.TRAG_PAUZA - k.TRAG_PO_TRAGACU * math.max(0, tragaca - 1))
end

function L.pomocKorak(p: Pomoc, brzina: number, ometen: boolean, sada: number, k: any, tragaca: number, ukupno: number, mozeJuris: boolean): (boolean, boolean)
	if ometen or brzina >= k.SLUSA_BRZINA then
		p.stojiOd = nil
	elseif not p.stojiOd then
		p.stojiOd = sada
	end
	local od = p.stojiOd
	p.slusa = od ~= nil and sada - od >= k.SLUSA_POSLE
	if not mozeJuris then
		p.javljeno = false
		return p.slusa, false
	elseif not p.javljeno then
		return p.slusa, true -- juriš se upravo otključao
	end
	local preko = sada - p.tragOd - L.tragPauza(tragaca, k, ukupno)
	return p.slusa, preko >= 0 and (sada - p.tisinaOd >= k.TRAG_TISINA or preko >= k.TRAG_KASNI)
end

function L.tragUspori(p: Pomoc, dt: number, sunjaSe: boolean, k: any, ukupno: number)
	if sunjaSe and k.TRAG_MALO[ukupno] then
		p.tragOd += dt * (1 - k.TRAG_SUNJANJE)
	end
end

function L.tragOko(x: number, z: number, rnd: () -> number, k: any): (number, number)
	local r = k.TRAG_MIN + (k.TRAG_MAX - k.TRAG_MIN) * rnd()
	local a = rnd() * math.pi * 2
	return x + math.cos(a) * r, z + math.sin(a) * r
end

-- iza = tačka je iza kamere (x, y su tada već okrenuti na pravu stranu).
function L.uzIvicu(x: number, y: number, iza: boolean, sirina: number, visina: number, ivica: number): (number, number)
	local dx, dy = x - sirina / 2, y - visina / 2
	local px, py = math.max(sirina / 2 - ivica, 1), math.max(visina / 2 - ivica, 1)
	local m = math.max(math.abs(dx) / px, math.abs(dy) / py)
	if m < 1e-6 then
		return x, if iza then visina - ivica else y
	end
	if iza or m > 1 then
		return sirina / 2 + dx / m, visina / 2 + dy / m
	end
	return x, y
end

------------------------------------------------------------------ juriš preko mape
function L.juriTrajanje(daljina: number, j: any): number
	return ogranici(daljina / j.BRZINA, j.NAJKRACE, j.NAJDUZE)
end

function L.juriHladjenje(tragaca: number, j: any, ukupno: number?): number
	return j.HLADJENJE_MALO[ukupno or 0] or math.max(j.HLADJENJE_NAJMANJE, j.HLADJENJE - j.HLADJENJE_PO_TRAGACU * math.max(0, tragaca - 1))
end

function L.juriPrvi(j: any, ukupno: number?): number
	return if j.HLADJENJE_MALO[ukupno or 0] then j.PRVI_MALO else j.PRVI
end

-- Kad juriš posle hlađenja opet sme. Ako bi to bilo pred sam kraj runde, pomera se ranije, da čuvar stigne da ga iskoristi.
function L.juriSpremno(sada: number, hladjenje: number, kraj: number, j: any): number
	local spremno = sada + hladjenje
	local najkasnije = kraj - j.POSLEDNJI
	if spremno > najkasnije and spremno < kraj and sada < najkasnije then
		return najkasnije
	end
	return spremno
end

-- Pređeni deo puta u delu vremena t (0..1): ubrza u prvoj petini, uspori u poslednjoj.
function L.juriDeo(t: number): number
	t = ogranici(t, 0, 1)
	local r = 0.2
	local brzina = 1 / (1 - r)
	if t < r then
		return brzina * t * t / (2 * r)
	elseif t > 1 - r then
		return 1 - brzina * (1 - t) * (1 - t) / (2 * r)
	end
	return brzina * (t - r / 2)
end

-- Prvo najviša od suseda (da ne prođe kroz brdo), pa dva puta prosek. Krajevi ostaju tačni.
function L.uglacaj(v: { number }): { number }
	local n = #v
	local a: { number } = table.clone(v)
	for i = 2, n - 1 do
		a[i] = math.max(v[i - 1], v[i], v[i + 1])
	end
	for _ = 1, 2 do
		local b = table.clone(a)
		for i = 2, n - 1 do
			b[i] = (a[i - 1] + a[i] + a[i + 1]) / 3
		end
		a = b
	end
	return a
end

-- Biom čija je osa najbliža tački (ose = KonfigRunde.OSE).
function L.osaBioma(x: number, z: number, ose: { [string]: { number } }): string
	local naj, najvise = "", -math.huge
	for biom, o in ose do
		local d = x * o[1] + z * o[2]
		if d > najvise then
			naj, najvise = biom, d
		end
	end
	return naj
end

-- Mapa: gore je dalje od baze, desno je u smeru kazaljke. u, v = 0..1 od gornjeg levog ugla.
function L.naMapu(osa: { number }, x: number, z: number, m: any): (number, number)
	local desno = -x * osa[2] + z * osa[1]
	local napred = x * osa[1] + z * osa[2]
	return (desno + m.POLA) / (2 * m.POLA), (m.DO - napred) / (m.DO - m.OD)
end

function L.saMape(osa: { number }, u: number, v: number, m: any): (number, number)
	local desno = u * 2 * m.POLA - m.POLA
	local napred = m.DO - v * (m.DO - m.OD)
	return napred * osa[1] - desno * osa[2], napred * osa[2] + desno * osa[1]
end

-- Najbližih `najvise` u radijusu, ostali se izbace. Vraća granicu: daljina na kojoj obris potpuno nestane.
-- Kad ima više kandidata nego mesta, granica je prvi izostavljeni, pa obrisi blede umesto da iskaču.
function L.izaberiObrise(kandidati: { any }, najvise: number, radijus: number): number
	table.sort(kandidati, function(a: any, b: any): boolean
		return a.d < b.d
	end)
	local n = 0
	for i, x in kandidati do
		if i > najvise or x.d >= radijus then
			break
		end
		n = i
	end
	local granica = radijus
	if #kandidati > n then
		granica = math.min(radijus, kandidati[n + 1].d)
	end
	for i = #kandidati, n + 1, -1 do
		kandidati[i] = nil
	end
	return granica
end

-- Obrisi: bliže = jasnije; do 80% granice ostaju čitljivi, pa meko nestanu.
function L.providnostObrisa(daljina: number, granica: number, k: any): number
	local t = ogranici(daljina / math.max(granica, 1), 0, 1)
	local p = k.OBRIS_PROVIDNOST_BLIZU + (k.OBRIS_PROVIDNOST_DALEKO - k.OBRIS_PROVIDNOST_BLIZU) * math.min(t / 0.8, 1)
	if t > 0.8 then
		p += (1 - p) * (t - 0.8) / 0.2
	end
	return p
end

-- Da li je predmet poluprečnika r (dx, dz od kamere) u vidnom polju. polaUgla = pola širine ekrana u radijanima.
function L.uVidnomPolju(dx: number, dz: number, pogledX: number, pogledZ: number, polaUgla: number, r: number): boolean
	local dp = math.sqrt(pogledX * pogledX + pogledZ * pogledZ)
	if dp < 0.5 then
		return true -- gleda strmo gore ili dole
	end
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= r then
		return true
	end
	local cosU = ogranici((dx * pogledX + dz * pogledZ) / (d * dp), -1, 1)
	return math.acos(cosU) <= polaUgla + math.asin(r / d)
end

-- Čvor mreže tla: tačka polja (ix, iz) pomerena nasumično, ali uvek isto za isto polje.
function L.cvorTla(ix: number, iz: number, korak: number): (number, number)
	local a = math.sin(ix * 127.1 + iz * 311.7) * 43758.5453
	local b = math.sin(ix * 269.5 + iz * 183.3) * 43758.5453
	a -= math.floor(a)
	b -= math.floor(b)
	return (ix + 0.2 + 0.6 * a) * korak, (iz + 0.2 + 0.6 * b) * korak
end

function L.providnostTla(daljina: number, radijus: number, k: any): number
	local t = ogranici(daljina / radijus, 0, 1)
	return k.TLO_PROVIDNOST + (1 - k.TLO_PROVIDNOST) * t * t
end

-- Koliko nagli okret glave krivi sliku: 0 ispod praga, meko do ±1 na punoj brzini.
function L.okretCilj(brzina: number, o: any): number
	local t = ogranici((math.abs(brzina) - o.PRAG) / (o.PUN - o.PRAG), 0, 1)
	t = t * (2 - t)
	return if brzina < 0 then -t else t
end

-- Udarac stopala: p = deo koraka (0 = stopalo dodirne tlo). Brzo propadne, polako se vrati; 0 na oba kraja.
function L.udarKoraka(p: number): number
	if p < 0.12 then
		return math.sin(p / 0.12 * math.pi / 2)
	end
	local t = (p - 0.12) / 0.88
	return (1 - t) * (1 - t) * (1 + 2 * t)
end

-- Prigušena opruga (w = rad/s, z = prigušenje), u malim koracima da bude stabilna i pri niskom FPS.
function L.opruga(x: number, v: number, cilj: number, w: number, z: number, dt: number): (number, number)
	local n = math.max(1, math.ceil(dt / 0.008))
	local h = dt / n
	for _ = 1, n do
		v += (w * w * (cilj - x) - 2 * z * w * v) * h
		x += v * h
	end
	return x, v
end

-- Linija od A do B u prostoru kamere (kamera gleda ka -Z). Vraća:
--   nil  = cela linija je iza kamere (ne crta se)
--   (ta, tb) = deo linije koji se crta, kao parametri 0..1 duž A->B
function L.preseciKodKamere(az: number, bz: number, blizu: number): (number?, number?)
	-- tačka je ispred kamere ako je z <= -blizu
	local aIspred = az <= -blizu
	local bIspred = bz <= -blizu
	if aIspred and bIspred then
		return 0, 1
	end
	if not aIspred and not bIspred then
		return nil, nil
	end
	local t = (-blizu - az) / (bz - az)
	if aIspred then
		return 0, t
	end
	return t, 1
end

return L
