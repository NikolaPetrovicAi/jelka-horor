--!strict
--[[
	TOK FX  (ModuleScript "TokFX" u ReplicatedStorage.TillDawn.OtvaranjeFX) — čista matematika predstave

	Nema Roblox objekata, pa se testira van Studija (python3 testovi/pokreni_otvaranje_fx.py).
	  T.tok(retkost, brzo)            -> Tok      kad se koja boja upali, kad pukne, kad zvoni, kad se nagrada otkrije
	  T.boja(tok, t)                  -> number   nivo boje (1..7) u trenutku t od početka lestvice; 0 = mrak
	  T.brojLampica(nivoJele)         -> number
	  T.izaberiLampice(ukupno, broj)  -> { number }  ravnomerno raspoređeni indeksi
	  T.sum(t, seme)                  -> -1..1    glatko podrhtavanje
	  T.komad(i, n, seme)             -> Komad    početna brzina i okret jednog komada
	  T.putanja(komad, t, pod)        -> x, y, z, ugao
	  T.usporeno(t, s)                -> number   vreme komada kad je početak usporen
	  T.nota(i)                       -> polutonovi, dobe
]]

local K = require(script.Parent.KonfigFX)

local T = {}

export type Korak = { od: number, nivo: number }
export type Tok = {
	koraci: { Korak },
	mrakOd: number?, -- Secret: početak mraka
	sjajOd: number?, -- Secret: početak crno-belog sjaja
	tisinaOd: number,
	pukne: number,
	zvona: { number }, -- udarci zvonca dok je nagrada crna
	otkrij: number, -- nagrada se vidi
	karta: number, -- nagrada mirna, sme dugmad
}
export type Komad = { vx: number, vy: number, vz: number, spin: number, ox: number, oy: number, oz: number, visina: number, r: number }

function T.tok(retkost: string, brzo: boolean?): Tok
	local r = K.RETKOST[retkost] or K.RETKOST.Common
	local f = if brzo and r.nivo < 5 then K.BRZO else 1
	local pukne = r.lestvica * f
	local tisina = pukne - K.TISINA
	local sjajOd: number? = if r.sjaj > 0 then tisina - r.sjaj else nil
	local mrakOd: number? = if r.mrak > 0 then (sjajOd or tisina) - r.mrak else nil
	local koraci: { Korak } = {}
	local t = 0
	for n = 1, math.min(r.nivo, 6) do
		table.insert(koraci, { od = t, nivo = n })
		t += K.KORAK[n] * f
	end
	if sjajOd then
		table.insert(koraci, { od = sjajOd, nivo = 7 })
	end
	local C = K.CRNO
	local zvona: { number } = {}
	for i = 1, r.zvona do
		table.insert(zvona, pukne + C.prvo + (i - 1) * C.razmak * f)
	end
	local otkrij = zvona[#zvona] + C.tisina
	return { koraci = koraci, mrakOd = mrakOd, sjajOd = sjajOd, tisinaOd = tisina, pukne = pukne, zvona = zvona, otkrij = otkrij, karta = otkrij + C.mirno }
end

-- trzaj na zvonce, t = s od udarca: naglo ode u stranu, pa se smiri (-1..1)
function T.trzaj(t: number): number
	return if t < 0 then 0 else math.exp(-t * K.TRZAJ.gasi) * math.sin(math.min(t * K.TRZAJ.brzina, math.pi * 5)) * 1.3
end

function T.boja(tok: Tok, t: number): number
	if tok.mrakOd and tok.sjajOd and t >= tok.mrakOd and t < tok.sjajOd then
		return 0
	end
	local n = 1
	for _, k in tok.koraci do
		if t >= k.od then
			n = k.nivo
		end
	end
	return n
end

function T.brojLampica(nivoJele: number): number
	return math.min(K.LAMPICA_NAJVISE, K.LAMPICA_OSNOVNO + K.LAMPICA_PO_NIVOU * (math.max(1, nivoJele) - 1))
end

function T.izaberiLampice(ukupno: number, broj: number): { number }
	local l: { number } = {}
	broj = math.min(broj, ukupno)
	for i = 1, broj do
		table.insert(l, if broj == 1 then 1 else 1 + math.floor((i - 1) * (ukupno - 1) / (broj - 1) + 0.5))
	end
	return l
end

function T.sum(t: number, seme: number): number
	return (math.sin(t * 13.1 + seme * 1.7) + 0.7 * math.sin(t * 21.7 + seme * 4.1) + 0.45 * math.sin(t * 34.3 + seme * 2.3)) / 2.15
end

-- pseudo-slučajno 0..1, isto u Luau-u i u pregledu
function T.kocka(a: number, b: number): number
	local s = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return s - math.floor(s)
end

-- Svaki treći komad leti ka kameri (+Z scene), ostali u krug. visina 0..1 = odakle sa jele kreće.
function T.komad(i: number, n: number, seme: number): Komad
	local a = (i + T.kocka(i, seme) * 0.9) / n * math.pi * 2
	local kaKameri = i % 3 == 0
	local h = T.kocka(i, seme + 1)
	local br = 5 + 6 * T.kocka(i, seme + 2)
	local vx, vz = math.cos(a) * br, math.sin(a) * br
	if kaKameri then
		vx = (T.kocka(i, seme + 3) - 0.5) * 7
		vz = 7 + 5 * T.kocka(i, seme + 4)
	end
	return {
		vx = vx,
		vy = 4.5 + 7 * T.kocka(i, seme + 5),
		vz = vz,
		spin = (T.kocka(i, seme + 6) - 0.5) * 22,
		ox = T.kocka(i, seme + 7) * 2 - 1,
		oy = T.kocka(i, seme + 8) * 2 - 1,
		oz = T.kocka(i, seme + 9) * 2 - 1,
		visina = h,
		r = 0.25 + 0.75 * (1 - h),
	}
end

function T.putanja(k: Komad, t: number, y0: number, pod: number): (number, number, number, number)
	local e = (1 - math.exp(-K.OTPOR * t)) / K.OTPOR
	local y = y0 + k.vy * e - 0.5 * K.GRAVITACIJA * t * t * 0.8
	local ugao = k.spin * e
	if y < pod then
		-- pao: ostaje gde je pao (vreme pada nađeno deljenjem, dovoljno tačno za oko)
		local a, b = 0, t
		for _ = 1, 12 do
			local m = (a + b) / 2
			local em = (1 - math.exp(-K.OTPOR * m)) / K.OTPOR
			if y0 + k.vy * em - 0.5 * K.GRAVITACIJA * m * m * 0.8 < pod and m > 0.02 then
				b = m
			else
				a = m
			end
		end
		e = (1 - math.exp(-K.OTPOR * b)) / K.OTPOR
		y = pod
		ugao = k.spin * e
	end
	return k.vx * e, y, k.vz * e, ugao
end

-- Prvih s sekundi komadi idu na 22 % brzine, pa normalno.
function T.usporeno(t: number, s: number): number
	local spor = 0.22
	-- prvih 0,12 s pucanja je punom brzinom, da se vidi da je puklo
	if s <= 0 or t <= 0.12 then
		return t
	end
	return 0.12 + math.min(t - 0.12, s) * spor + math.max(0, t - 0.12 - s)
end

function T.nota(i: number): (number, number)
	local n = K.MELODIJA[(i - 1) % #K.MELODIJA + 1]
	return n[1] + K.ISKRIVLJENO[(i - 1) % #K.ISKRIVLJENO + 1], n[2]
end

-- glatko 0..1
function T.glatko(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- izađe malo preko 1 pa se vrati
function T.odskok(x: number): number
	x = math.clamp(x, 0, 1)
	local c = 1.70158
	local u = x - 1
	return 1 + (c + 1) * u * u * u + c * u * u
end

return table.freeze(T)
