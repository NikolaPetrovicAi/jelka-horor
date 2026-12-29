--!strict
--[[
	RUNDA KLIJENT  (ModuleScript "RundaKlijent" u ReplicatedStorage.TillDawn.Runda) – nit R

	Čitanje stanja runde iz atributa (radi i na klijentu i na serveru; nema remote-a).
	Atributi pišu samo server (ServerScriptService.TillDawn.Runda.Runda):

	workspace:
	  TD_Runda_Faza        "Plac" | "Glasanje" | "Noc" | "Svitanje" | "Kraj"
	  TD_Runda_FazaKraj    GetServerTimeNow() kad se trenutna faza završava (0 = čeka igrače)
	  TD_Runda_Biom        "Sever" | "Istok" | "Jug" | "Zapad" | ""   (biom runde koja traje ili je izglasan)
	  TD_Runda_Kraj        GetServerTimeNow() kad sviće potpuno (kraj noći)
	  TD_Runda_SvitanjeOd  GetServerTimeNow() kad kreće svitanje
	  TD_Runda_Opcije      "Sever,Jug" (dva bioma za glasanje)
	  TD_Runda_Glasovi     "3,2" (broj glasova za opcije, istim redom)
	  TD_Runda_Pobednik    "" | "Tragaci" | "Cuvar"
	  TD_Runda_Preostalo   tragača koji nisu ispali   TD_Runda_Ukupno  tragača na početku
	  TD_Runda_Uhvaceno    ispali + oni koji leže      TD_Runda_Treba   koliko čuvar mora da ima u zoru da pobedi
	  TD_Runda_Cekanje     "1/2" dok nema dovoljno igrača, inače ""
	  TD_Runda_Broj        redni broj runde na serveru   TD_Runda_CuvarBot  true = čuvar ove runde je bot
	  TD_Runda_Ishod       JSON spisak za ekran kraja: { { id, ime, stanje } }, čuvar prvi (piše se pred fazu "Kraj")
	Player:
	  TD_Uloga  "Plac" | "Tragac" | "Cuvar"      TD_Glas  biom za koji je glasao ("" = nije)
	  TD_Preskace  true = preskače sledeću rundu (ostaje na placu)
	  TD_Stanje (piše nit B) "Aktivan" | "Pao" | "Ispao"

	API:
	  RK.faza(), RK.biom(), RK.uloga(igrac?), RK.preostalo() (do kraja faze), RK.doZore(),
	  RK.opcije() -> { string }, RK.glasovi() -> { number }, RK.pobednik() -> string?
	  RK.uRundi(igrac?) -> boolean (Tragac ili Cuvar)
	  RK.ishod() -> { Ishod }  ko je preživeo rundu (važi u fazi "Kraj"); id < 0 = bot
	  RK.Promena:Connect(fn(ime)) – kad se promeni bilo koji TD_Runda_* atribut (samo klijent/server lokalno)
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Signal = require(RS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("Signal"))

-- stanje: "Cuvar" | "Preziveo" | "Uhvacen" | "Otisao"
export type Ishod = { id: number, ime: string, stanje: string }

local RK = {}

RK.Promena = Signal.novi()

local function atr(ime: string): any
	return workspace:GetAttribute(ime)
end

local function str(ime: string): string
	local v = atr(ime)
	return if type(v) == "string" then v else ""
end

local function broj(ime: string): number
	local v = atr(ime)
	return if type(v) == "number" then v else 0
end

local function sada(): number
	return workspace:GetServerTimeNow()
end

function RK.faza(): string
	local f = str("TD_Runda_Faza")
	return if f == "" then "Plac" else f
end

function RK.biom(): string
	return str("TD_Runda_Biom")
end

function RK.preostalo(): number
	local kraj = broj("TD_Runda_FazaKraj")
	return if kraj <= 0 then 0 else math.max(0, kraj - sada())
end

function RK.doZore(): number
	local kraj = broj("TD_Runda_Kraj")
	return if kraj <= 0 then 0 else math.max(0, kraj - sada())
end

function RK.svitanjeOd(): number
	return broj("TD_Runda_SvitanjeOd")
end

function RK.kraj(): number
	return broj("TD_Runda_Kraj")
end

function RK.opcije(): { string }
	local t = {}
	for deo in string.gmatch(str("TD_Runda_Opcije"), "[^,]+") do
		table.insert(t, deo)
	end
	return t
end

function RK.glasovi(): { number }
	local t = {}
	for deo in string.gmatch(str("TD_Runda_Glasovi"), "[^,]+") do
		table.insert(t, tonumber(deo) or 0)
	end
	return t
end

function RK.pobednik(): string?
	local p = str("TD_Runda_Pobednik")
	return if p == "" then nil else p
end

function RK.cekanje(): string
	return str("TD_Runda_Cekanje")
end

function RK.preostaloTragaca(): (number, number)
	return broj("TD_Runda_Preostalo"), broj("TD_Runda_Ukupno")
end

-- (uhvaceno, treba): čuvar pobeđuje ako je u zoru uhvaceno >= treba
function RK.uhvacenoTragaca(): (number, number)
	return broj("TD_Runda_Uhvaceno"), broj("TD_Runda_Treba")
end

function RK.ishod(): { Ishod }
	local tekst = str("TD_Runda_Ishod")
	if tekst == "" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, tekst)
	return if ok and type(t) == "table" then t :: any else {}
end

function RK.uloga(igrac: Player?): string
	local p = igrac or Players.LocalPlayer
	local u = p and p:GetAttribute("TD_Uloga")
	return if type(u) == "string" then u else "Plac"
end

function RK.uRundi(igrac: Player?): boolean
	local u = RK.uloga(igrac)
	return u == "Tragac" or u == "Cuvar"
end

workspace.AttributeChanged:Connect(function(ime: string)
	if string.sub(ime, 1, 9) == "TD_Runda_" then
		RK.Promena:Fire(ime)
	end
end)

return RK
