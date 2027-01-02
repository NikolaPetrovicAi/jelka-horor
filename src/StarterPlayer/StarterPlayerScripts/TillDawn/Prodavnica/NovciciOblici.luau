--!strict
--[[
	NOVČIĆI – OBLICI  (ModuleScript u StarterPlayerScripts.TillDawn.Prodavnica) — čisti podaci, bez Roblox objekata

	4 modela za pakete novčića (Nikola 2.1.2027: ne piramida nego nešto zanimljivije):
	1 kesa, 2 bure, 3 kovčeg sa blagom, 4 jela okićena novčićima. Svaki je spisak delova koji NovciciModel pravi u prozoru.

	  O.napravi(1..4) -> { delovi = { Deo }, visina, sirina, vrh }   vrh = odakle iskaču novčići (0..1 odozgo)
	Deo: o = "Kocka" | "Valjak" (osa X) | "Lopta" | "Novcic" (valjak sa svetlim licem); v = veličina; p = mesto; u = uglovi (rad, X pa Y pa Z)
]]

export type Deo = { o: string, v: { number }, p: { number }, u: { number }, b: { number }, sija: boolean? }
export type Model = { delovi: { Deo }, visina: number, sirina: number, vrh: number }

local PI = math.pi
local ZLATO = { 255, 184, 28 }
local KOZA, KOZA_T, KOZA_S = { 158, 88, 40 }, { 112, 58, 26 }, { 190, 116, 58 }
local DRVO, DRVO_T, DRVO_S = { 150, 86, 40 }, { 122, 66, 30 }, { 176, 106, 54 }
local GVOZDJE = { 74, 80, 98 }
local CRVENA, PLAVA, ZELENA, LJUBICASTA = { 255, 48, 72 }, { 50, 160, 255 }, { 50, 230, 110 }, { 200, 80, 255 }

local O = {}

function O.napravi(vrsta: number): Model
	local delovi: { Deo } = {}
	local seme = 7 + vrsta
	local function rnd(a: number, b: number): number -- isti raspored svaki put
		seme = (seme * 16807) % 2147483647
		return a + (b - a) * (seme / 2147483647)
	end
	local function deo(o: string, v: { number }, p: { number }, u: { number }, b: { number }, sija: boolean?)
		table.insert(delovi, { o = o, v = v, p = p, u = u, b = b, sija = sija })
	end
	local function novcic(d: number, p: { number }, u: { number })
		deo("Novcic", { d * 0.16, d, d }, p, u, ZLATO)
	end
	local function lezi(d: number, x: number, y: number, z: number, nagib: number)
		novcic(d, { x, y, z }, { rnd(-nagib, nagib), 0, PI / 2 + rnd(-nagib, nagib) })
	end
	local function uspravno(d: number, x: number, y: number, z: number, okret: number) -- lice ka kameri (+Z)
		novcic(d, { x, y, z }, { 0, PI / 2 + okret, 0 })
	end
	local function valjak(precnik: number, h: number, y: number, b: { number })
		deo("Valjak", { h, precnik, precnik }, { 0, y, 0 }, { 0, 0, PI / 2 }, b)
	end
	-- kupola od novčića: sredina viša, spolja niže
	local function gomila(n: number, d: number, rx: number, rz: number, y: number, h: number)
		for i = n, 1, -1 do
			local r = math.sqrt((i - 0.5) / n)
			local a = i * 2.39996
			lezi(d, math.cos(a) * r * rx, y + h * (1 - r * r), math.sin(a) * r * rz, 0.5)
		end
	end
	local function oko(n: number, d: number, r: number, od: number, do_: number) -- rasuti po podu, napred
		for i = 1, n do
			local a = od + (do_ - od) * (i - 0.5) / n + rnd(-0.08, 0.08)
			local rr = r + rnd(-0.12, 0.3)
			lezi(d, math.cos(a) * rr, 0.08, math.sin(a) * rr, 0.06)
			if i % 3 == 1 then
				lezi(d, math.cos(a) * rr + 0.12, 0.22, math.sin(a) * rr - 0.05, 0.16)
			end
		end
	end

	if vrsta == 1 then
		deo("Lopta", { 3.3, 2.7, 3 }, { 0, 1.3, 0 }, { 0, 0, 0 }, KOZA)
		deo("Lopta", { 2.5, 2.6, 2.3 }, { 0, 1.9, 0 }, { 0, 0, 0 }, KOZA)
		valjak(1.35, 0.7, 3.05, KOZA_T)
		valjak(1.62, 0.26, 2.98, ZLATO)
		for i = 0, 8 do -- nabori oko otvora
			local a = i / 9 * 2 * PI
			deo("Lopta", { 0.85, 0.95, 0.85 }, { math.cos(a) * 0.68, 3.5, math.sin(a) * 0.68 }, { 0, 0, 0 }, if i % 2 == 0 then KOZA_S else KOZA)
		end
		gomila(8, 0.95, 0.5, 0.5, 3.85, 0.35)
		uspravno(1.35, 0, 1.5, 1.52, 0)
		oko(7, 0.95, 1.95, 0.1, PI - 0.1)
		return { delovi = delovi, visina = 4.5, sirina = 4.9, vrh = 0.12 }
	elseif vrsta == 2 then
		valjak(2.75, 2.7, 1.4, DRVO_T)
		for i = 0, 13 do
			local a = i / 14 * 2 * PI
			for s = -1, 1 do -- daske su u sredini ispupčene
				local r = if s == 0 then 1.5 else 1.4
				deo("Kocka", { 0.66, 1.02, 0.2 }, { math.cos(a) * r, 1.45 + s * 0.95, math.sin(a) * r }, { 0, PI / 2 - a, 0 }, if i % 2 == 0 then DRVO else DRVO_S)
			end
		end
		valjak(3.12, 0.28, 0.5, GVOZDJE)
		valjak(3.12, 0.28, 2.42, GVOZDJE)
		gomila(20, 1.05, 1.05, 1.05, 2.95, 0.95)
		uspravno(1.25, 0, 1.47, 1.68, 0)
		uspravno(1.05, 1.15, 3.35, 0.85, 0.5)
		oko(8, 1, 2.05, 0, PI)
		return { delovi = delovi, visina = 4.5, sirina = 5.1, vrh = 0.14 }
	elseif vrsta == 3 then
		deo("Kocka", { 4, 1.8, 2.5 }, { 0, 0.95, 0 }, { 0, 0, 0 }, DRVO)
		for i = 0, 2 do -- šare dasaka
			deo("Kocka", { 4.04, 0.06, 2.54 }, { 0, 0.5 + i * 0.45, 0 }, { 0, 0, 0 }, DRVO_T)
		end
		for _, x in { -1.85, 1.85 } do
			deo("Kocka", { 0.42, 1.9, 2.64 }, { x, 0.95, 0 }, { 0, 0, 0 }, ZLATO)
		end
		deo("Kocka", { 4.1, 0.26, 2.66 }, { 0, 1.8, 0 }, { 0, 0, 0 }, ZLATO)
		deo("Kocka", { 4.1, 0.24, 2.62 }, { 0, 0.14, 0 }, { 0, 0, 0 }, ZLATO)
		deo("Kocka", { 0.8, 0.95, 0.2 }, { 0, 1.5, 1.36 }, { 0, 0, 0 }, ZLATO)
		deo("Lopta", { 0.34, 0.34, 0.2 }, { 0, 1.55, 1.47 }, { 0, 0, 0 }, { 40, 20, 14 })
		-- otvoren poklopac: luk od dasaka, šarka je pozadi
		local F = -math.rad(104)
		local function poklopac(x: number, sirina: number, R: number, debljina: number, boja: (number) -> { number })
			for i = 0, 6 do
				local a = (i + 0.5) / 7 * PI
				local y, z = R * math.sin(a), 1.25 + R * math.cos(a)
				deo("Kocka", { sirina, debljina, R * 0.47 }, { x, 1.9 + y * math.cos(F) - z * math.sin(F), -1.25 + y * math.sin(F) + z * math.cos(F) }, { PI / 2 - a + F, 0, 0 }, boja(i))
			end
		end
		poklopac(0, 3.9, 1.2, 0.18, function(i)
			return if i % 2 == 0 then DRVO else DRVO_S
		end)
		for _, x in { -1.85, 1.85 } do
			poklopac(x, 0.42, 1.24, 0.3, function()
				return ZLATO
			end)
		end
		gomila(26, 1.05, 1.5, 0.95, 1.95, 1)
		for i, b in { CRVENA, PLAVA, ZELENA, LJUBICASTA } do
			deo("Lopta", { 0.52, 0.52, 0.52 }, { -1.35 + (i - 1) * 0.9, 2.5 + (if i == 2 or i == 3 then 0.3 else 0), 0.72 }, { 0, 0, 0 }, b, true)
		end
		uspravno(1.1, -1.2, 2.5, 0.95, -0.35)
		uspravno(1.1, 1.05, 2.45, 1, 0.4)
		oko(9, 1, 2.35, 0.15, PI - 0.15)
		return { delovi = delovi, visina = 4.7, sirina = 5.4, vrh = 0.4 }
	end

	-- 4: jela okićena novčićima, zvezda na vrhu, blago ispod
	valjak(0.7, 1.4, 0.6, DRVO_T)
	local SPRATOVI = { { 0.95, 4.9, 9 }, { 2.05, 3.9, 7 }, { 3.1, 2.9, 5 }, { 4.05, 1.9, 4 } } -- y, prečnik, novčića
	for s, x in SPRATOVI do
		for i = 0, 4 do
			local k = i / 5
			local svetlo = 1 - 0.07 * (4 - i)
			valjak(x[2] * (1 - k * 0.85), 0.27, x[1] + i * 0.25, { 16 * svetlo, (132 + s * 12) * svetlo, 82 * svetlo })
		end
		for i = 1, x[3] do
			local a = (i + s * 0.5) / x[3] * 2 * PI
			local r = x[2] / 2 + 0.06
			novcic(0.9, { math.cos(a) * r, x[1] - 0.06, math.sin(a) * r }, { 0, -a, 0 })
		end
		for i = 1, x[3] - 2 do -- lampice
			local a = (i + s * 0.5 + 0.25) / (x[3] - 2) * 2 * PI
			local r = x[2] / 2 * 0.72
			deo("Lopta", { 0.26, 0.26, 0.26 }, { math.cos(a) * r, x[1] + 0.66, math.sin(a) * r }, { 0, 0, 0 }, ({ CRVENA, PLAVA, LJUBICASTA })[i % 3 + 1], true)
		end
	end
	for i = 0, 3 do -- zvezda
		deo("Kocka", { 0.3, 1.8, 0.24 }, { 0, 5.75, 0 }, { 0, 0, i * PI / 4 }, { 255, 226, 70 }, true)
	end
	gomila(16, 1.05, 2.1, 1.7, 0.1, 0.35)
	oko(10, 1.05, 2.55, 0, PI)
	return { delovi = delovi, visina = 6.5, sirina = 5.9, vrh = 0.08 }
end

return table.freeze(O)
