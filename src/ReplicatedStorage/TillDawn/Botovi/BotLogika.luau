--!strict
--[[
	BOT LOGIKA  (ModuleScript "BotLogika" u ReplicatedStorage.TillDawn.Botovi)

	Čiste funkcije (bez game), testovi: python3 testovi/pokreni_botovi.py <luau>.

	  brojBotova(pravih, najmanje, najvise) -> koliko botova treba
	  ime(redni, K) -> "[BOT] Twig"
	  unutra(osa, x, z, K) -> boolean                       da li bot sme da ide na tu tačku bioma
	  slucajna(osa, rnd, K) -> x, z                          bilo gde u biomu
	  okoTacke(osa, x, z, min, max, rnd, K) -> x, z          tačka u prstenu oko (x, z), u biomu
	  beg(osa, x, z, cx, cz, duzina, rnd, K) -> x, z         što dalje od čuvara, u biomu
	  greska(daljina, rnd, K.CUVAR) -> dx, dz                čuvar ne čuje savršeno
	  vaznost(jacina, daljina, starost, K.CUVAR) -> number   koji zvuk čuvar prati (0 = zaboravljen)
	  ideDaPomogne(daljina, cuvarDoOborenog, dizeGaDrugi, K.TRAGAC) -> boolean
	  snaga(sada, trci, iscrpljen, dt, K) -> snaga, iscrpljen
	osa = KonfigRunde.OSE[biom] = { x, z }; rnd() -> [0, 1).
]]

local L = {}

type Rnd = () -> number

function L.brojBotova(pravih: number, najmanje: number, najvise: number): number
	if pravih < 1 then
		return 0
	end
	return math.clamp(najmanje - pravih, 0, math.max(0, najvise - pravih))
end

function L.ime(redni: number, k: any): string
	return k.PREDZNAK .. k.IMENA[(redni - 1) % #k.IMENA + 1]
end

function L.unutra(osa: { number }, x: number, z: number, k: any): boolean
	local r = math.sqrt(x * x + z * z)
	if r < k.R_MIN or r > k.R_MAX then
		return false
	end
	local cos = (x * osa[1] + z * osa[2]) / r
	return cos >= math.cos(math.rad(k.UGAO_MAX))
end

function L.slucajna(osa: { number }, rnd: Rnd, k: any): (number, number)
	local a = math.rad((rnd() * 2 - 1) * k.UGAO_MAX)
	-- koren: ravnomerno po površini, ne gušće ka centru mape
	local r = math.sqrt(k.R_MIN ^ 2 + rnd() * (k.R_MAX ^ 2 - k.R_MIN ^ 2))
	local c, s = math.cos(a), math.sin(a)
	return (osa[1] * c - osa[2] * s) * r, (osa[1] * s + osa[2] * c) * r
end

function L.okoTacke(osa: { number }, x: number, z: number, min: number, max: number, rnd: Rnd, k: any): (number, number)
	for _ = 1, 12 do
		local a = rnd() * math.pi * 2
		local r = min + rnd() * (max - min)
		local nx, nz = x + math.cos(a) * r, z + math.sin(a) * r
		if L.unutra(osa, nx, nz, k) then
			return nx, nz
		end
	end
	return L.slucajna(osa, rnd, k)
end

function L.beg(osa: { number }, x: number, z: number, cx: number, cz: number, duzina: number, rnd: Rnd, k: any): (number, number)
	local dx, dz = x - cx, z - cz
	local osnova = if dx * dx + dz * dz < 1e-6 then rnd() * math.pi * 2 else math.atan2(dz, dx)
	local strana = if rnd() < 0.5 then 1 else -1
	-- pravo od čuvara (malo krivo), pa sve šire u stranu ako tamo nije biom
	for i, ugao in { 15, -30, 55, -65, 90, -95 } do
		local a = osnova + math.rad(ugao * strana)
		local d = if i > 4 then duzina * 0.7 else duzina
		local nx, nz = x + math.cos(a) * d, z + math.sin(a) * d
		if L.unutra(osa, nx, nz, k) then
			return nx, nz
		end
	end
	return L.slucajna(osa, rnd, k)
end

function L.greska(daljina: number, rnd: Rnd, c: any): (number, number)
	local r = math.clamp(daljina * c.GRESKA, c.GRESKA_MIN, c.GRESKA_MAX) * math.sqrt(rnd())
	local a = rnd() * math.pi * 2
	return math.cos(a) * r, math.sin(a) * r
end

function L.vaznost(jacina: number, daljina: number, starost: number, c: any): number
	if starost >= c.PAMTI then
		return 0
	end
	return (0.2 + jacina) / (1 + daljina / 40) * (1 - starost / c.PAMTI)
end

function L.ideDaPomogne(daljina: number, cuvarDoOborenog: number, dizeGaDrugi: boolean, t: any): boolean
	return not dizeGaDrugi and daljina <= t.POMOC_DOMET and cuvarDoOborenog >= t.POMOC_CUVAR
end

function L.snaga(sada: number, trci: boolean, iscrpljen: boolean, dt: number, k: any): (number, boolean)
	if trci then
		sada = math.max(0, sada - k.SNAGA_TRK * dt)
		if sada <= 0 then
			iscrpljen = true
		end
	else
		sada = math.min(k.SNAGA_MAX, sada + k.SNAGA_ODMOR * dt)
		if sada >= k.SNAGA_OPET then
			iscrpljen = false
		end
	end
	return sada, iscrpljen
end

return L
