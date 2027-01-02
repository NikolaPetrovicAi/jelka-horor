--!strict
--[[
	PRODAVNICA LOGIKA  (ModuleScript "ProdavnicaLogika" u ReplicatedStorage.TillDawn.Prodavnica) — čiste funkcije

	Test: python3 testovi/pokreni_prodavnica.py <luau>

	  L.slucajno(kljuc) -> boolean                   plaćena slučajna nagrada (Roblox je nekim igračima zabranjuje)
	  L.brojJela(kljuc) -> number
	  L.smeDaKupi(profil, kljuc, okolnosti) -> string?     nil = sme; inače razlog: "Runda" | "Zabranjeno" | "Ima" | "RanacPun" | "RedPun"
	  L.isporuci(profil, kljuc, kupovinaId, sada, noviId) -> "Novo" | "Vec" | "Nepoznato"     MENJA profil; ista kupovina samo jednom
	  L.red(cekaju) -> { T }                         ko čeka "Be The Listener", prvi je kupio najranije
	  L.sansa(procenat) -> string                    "17.39%", sitne "0.013%"
	  L.usteda(cena, redovna) -> number              popust u celim %, naniže; 0 = nema popusta
	  L.visak(kol, cena, kol1, cena1) -> number      koliko % više dobija po Robuxu nego u prvom paketu, naniže
]]

local Osnova = script.Parent.Parent.Osnova
local K = require(script.Parent.KonfigProdavnice)
local KP = require(Osnova.KonfigProfila)
local Inventar = require(Osnova.Inventar)
local Tipovi = require(Osnova.Tipovi)

export type Okolnosti = { uRundi: boolean, sreca: boolean, uRedu: number }
type Stanje = { ranac: { any }, velikiRanac: boolean, starterKupljen: boolean, cuvarZeton: number }

local L = {}

function L.brojJela(kljuc: string): number
	local x = K.PROIZVODI[kljuc]
	return if x then x.jele else 0
end

-- Be The Listener takođe: posle runde čuvar uvek dobije 3 jele, a u njima je slučajna nagrada.
function L.slucajno(kljuc: string): boolean
	local x = K.PROIZVODI[kljuc]
	-- "Finish now" takođe: plaća se da jela sa slučajnom nagradom stigne ranije
	-- novčići takođe: njima se ubrzavaju iste te jele
	return x ~= nil and (x.cuvar or x.zavrsi == true or x.novcici ~= nil or x.jele > 0)
end

function L.smeDaKupi(p: Stanje, kljuc: string, o: Okolnosti): string?
	if o.uRundi then
		return "Runda"
	end
	if L.slucajno(kljuc) and not o.sreca then
		return "Zabranjeno"
	end
	local x = K.PROIZVODI[kljuc]
	if not x then
		return if kljuc == "VelikiRanac" and p.velikiRanac then "Ima" else nil
	end
	if (x.jednom and p.starterKupljen) or (x.cuvar and p.cuvarZeton > 0) then
		return "Ima"
	end
	if x.cuvar and o.uRedu >= K.RED_NAJVISE then
		return "RedPun"
	end
	if x.jele > 0 and #p.ranac + x.jele > Inventar.ranacMax(p) then
		return "RanacPun"
	end
	return nil
end

local function zaboraviStare(kupovine: { [string]: number })
	local ids: { string } = {}
	for id in kupovine do
		table.insert(ids, id)
	end
	if #ids <= KP.KUPOVINA_PAMTI then
		return
	end
	table.sort(ids, function(a: string, b: string): boolean
		return kupovine[a] < kupovine[b]
	end)
	for i = 1, #ids - KP.KUPOVINA_PAMTI do
		kupovine[ids[i]] = nil
	end
end

function L.isporuci(p: Tipovi.Profil, kljuc: string, kupovinaId: string, sada: number, noviId: () -> string): string
	local x = K.PROIZVODI[kljuc]
	if not x then
		return "Nepoznato"
	end
	if p.kupovine[kupovinaId] then
		return "Vec"
	end
	for i = 1, x.jele do
		local biom = if x.sviBiomi then KP.BIOMI[(i - 1) % #KP.BIOMI + 1] else p.prodavnicaBiom
		-- plaćeno se isporučuje i kad se ranac u međuvremenu napunio
		table.insert(p.ranac, { id = noviId(), biom = biom, nivo = K.NIVO, kupljena = true })
	end
	if x.novcici then
		p.novcici = math.min(KP.NOVCICA_MAX, p.novcici + x.novcici)
	end
	if x.jednom then
		p.starterKupljen = true
	end
	if x.cuvar and p.cuvarZeton == 0 then
		p.cuvarZeton = sada
	end
	if x.zavrsi then
		p.zavrsenja += 1
	end
	p.kupovine[kupovinaId] = sada
	zaboraviStare(p.kupovine)
	return "Novo"
end

function L.red<T>(cekaju: { { ko: T, od: number } }): { T }
	table.sort(cekaju, function(a: { ko: T, od: number }, b: { ko: T, od: number }): boolean
		return a.od < b.od
	end)
	local izlaz: { T } = {}
	for i, x in cekaju do
		izlaz[i] = x.ko
	end
	return izlaz
end

function L.sansa(procenat: number): string
	return (if procenat >= 0.1 then "%.2f" else "%.2g"):format(procenat) .. "%"
end

function L.usteda(cena: number, redovna: number): number
	return if redovna > cena and cena > 0 then math.floor((1 - cena / redovna) * 100) else 0
end

function L.visak(kol: number, cena: number, kol1: number, cena1: number): number
	if cena <= 0 or cena1 <= 0 or kol1 <= 0 then
		return 0
	end
	return math.max(0, math.floor(((kol * cena1) / (cena * kol1) - 1) * 100))
end

return table.freeze(L)
