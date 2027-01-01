--!strict
--[[
	UI DOGAĐAJI  (ModuleScript "UIDogadjaji" u ReplicatedStorage.TillDawn.UI) — samo klijent, T8

	Veza između dugmadi/tastera (T8 UI) i klijentskog koda drugih tema (T5 Nosenje).
	UI NE šalje Nosenje_*, Fenjer_Stanje ni Kretanje_Cucanj na server: samo okida ove signale.
	T5 na klijentu sluša signale, radi animaciju/svetlo i šalje remote serveru (server odlučuje).

	Isti signal dolazi i sa telefona (dugme), i sa tastature, i sa gamepada:
	  Grab     E      / ButtonX     Grab(jela: Model?)   jela = najbliža jela u dometu (nil = ništa blizu);
	                                                      ako igrač već nosi jelu (TD_Nosi), Grab znači "spusti/posadi" (T5 odlučuje)
	  Crouch   C      / ButtonB     Crouch(cuci: boolean)        željeno stanje (suprotno od TD_Cucanj)
	  Lantern  F      / ButtonY     Lantern(upaljen: boolean)    željeno stanje (suprotno od TD_Fenjer)

	  Run      samo dugme na telefonu: uključi/isključi trčanje (KretanjeIgraca)
	  Zgrabi   samo dugme na telefonu: čuvar zamahne (Cuvar.client)
	  Mapa     samo dugme na telefonu: čuvar otvori/zatvori mapu za juriš (CuvarMapa)

	  local UIDogadjaji = require(RS.TillDawn.UI.UIDogadjaji)
	  UIDogadjaji.Grab:Connect(function(jela: Model?) ... end)

	Ostalo što UI nudi drugim klijentskim temama:
	  UIDogadjaji.OtvorenProzor(ime: string?)   -- "Kolekcija" / "KeepSell" / nil kad se zatvori (npr. T5 ne pomera kameru dok je prozor otvoren)
	  UIDogadjaji.Poruka:Fire(tekst, vrsta?, trajanje?)   -- lokalna poruka na ekranu (isti izgled kao serverska "Poruka")
	  UIDogadjaji.OtvoriJele:Fire({ jela })               -- Plac "Open now" -> Otvaranje odmah pušta predstavu za te jele
	  UIDogadjaji.TraziProzor:Fire(ime)                    -- otvori prozor druge teme: "Otvaranje" = ranac (bina na placu), "Spajanje", biom, nivo = spoji dve takve jele (ranac)
]]

local RS = game:GetService("ReplicatedStorage")
local Signal = require(RS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("Signal"))

local M = {
	Grab = Signal.novi(),
	Crouch = Signal.novi(),
	Lantern = Signal.novi(),
	Run = Signal.novi(),
	Zgrabi = Signal.novi(),
	Mapa = Signal.novi(),
	OtvorenProzor = Signal.novi(),
	Poruka = Signal.novi(),
	OtvoriJele = Signal.novi(),
	TraziProzor = Signal.novi(),
}

return M
