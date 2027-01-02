--!strict
--[[
	REMOTES  (ModuleScript "Remotes" u ReplicatedStorage.TillDawn.Osnova) — spisak svih mrežnih poruka

	JEDINO mesto gde se dodaje novi remote. Server (ServerScriptService.TillDawn.Osnova.RemotesServer)
	ih pravi pri pokretanju u folderu ReplicatedStorage.TillDawn.Remotes. Klijent ih uzima sa
	Remotes.dohvati(ime) (čeka da se pojave).

	Smer: "KS" = klijent -> server (server MORA da proveri sve argumente, vidi Provera),
	      "SK" = server -> klijent.
	Vrsta: "RE" = RemoteEvent, "URE" = UnreliableRemoteEvent (česte, nebitne ako se izgube), "RF" = RemoteFunction (samo KS).
	Vlasnik = nit koja piše handler (server za KS, klijent za SK). Detalji: docs/API_UGOVOR.md.

	Nova nit treba novi remote? Dodaj red ovde u istom commit-u gde ga koristi i upiši ga u API_UGOVOR.md.
]]

export type Opis = { vrsta: "RE" | "URE" | "RF", smer: "KS" | "SK", vlasnik: string, argumenti: string }

local LISTA: { [string]: Opis } = {
	-------------------------------------------------- T1 Osnova
	Profil_Stanje = { vrsta = "RE", smer = "SK", vlasnik = "T1", argumenti = "(pregled: Tipovi.ProfilPregled)" },
	Profil_Zahtev = { vrsta = "RF", smer = "KS", vlasnik = "T1", argumenti = "() -> Tipovi.ProfilPregled?" },
	Poruka = { vrsta = "RE", smer = "SK", vlasnik = "T8", argumenti = "(tekst: string, vrsta: VrstaPoruke, trajanje: number?)" },

	-------------------------------------------------- T5 Nosenje
	Nosenje_Podigni = { vrsta = "RE", smer = "KS", vlasnik = "T5", argumenti = "(jela: Model)" },
	Nosenje_Spusti = { vrsta = "RE", smer = "KS", vlasnik = "T5", argumenti = "()" },
	Nosenje_Posadi = { vrsta = "RE", smer = "KS", vlasnik = "T5", argumenti = "(slot: number)" },
	Nosenje_Pomozi = { vrsta = "RE", smer = "KS", vlasnik = "T5", argumenti = "(jela: Model)" },
	Fenjer_Stanje = { vrsta = "RE", smer = "KS", vlasnik = "T5", argumenti = "(upaljen: boolean)" },
	Kretanje_Cucanj = { vrsta = "RE", smer = "KS", vlasnik = "T5", argumenti = "(cuci: boolean)" },

	-------------------------------------------------- T7 Plac
	Plac_Kupi = { vrsta = "RE", smer = "KS", vlasnik = "T7", argumenti = "(dugmeId: string)" },
	Plac_Odluka = { vrsta = "RE", smer = "KS", vlasnik = "T7", argumenti = "(uid: string, izbor: \"Keep\" | \"Sell\")" },
	Plac_PitajOdluku = {
		vrsta = "RE",
		smer = "SK",
		vlasnik = "T8",
		argumenti = "(uid: string, vrstaId: string, cuvar: string, rokSekundi: number)",
	},
	Plac_Prodaj = { vrsta = "RE", smer = "KS", vlasnik = "T7", argumenti = "(uid: string)" },
	Plac_Spoji = { vrsta = "RF", smer = "KS", vlasnik = "Spajanje", argumenti = "(mesto: number, idA: string, idB: string) -> (ok: boolean, razlog: string?)" },
	Plac_SpojiSve = { vrsta = "RF", smer = "KS", vlasnik = "Spajanje", argumenti = "() -> (koliko: number, razlog: string?)" },
	Plac_Uzmi = { vrsta = "RF", smer = "KS", vlasnik = "Spajanje", argumenti = "(mesto: number, otvori: boolean) -> (jela: Tipovi.Jela?, razlog: string?)" },
	Plac_Ubrzaj = { vrsta = "RF", smer = "KS", vlasnik = "Spajanje", argumenti = "(mesto: number) -> (ok: boolean, razlog: string?)" },
	Plac_DrugStavi = { vrsta = "RE", smer = "KS", vlasnik = "Spajanje", argumenti = "(vlasnikUserId: number, jelaId: string) \"\" = skini" },
	Plac_DrugPotvrdi = { vrsta = "RE", smer = "KS", vlasnik = "Spajanje", argumenti = "(vlasnikUserId: number, potvrda: boolean)" },
	Plac_Powerup = { vrsta = "RE", smer = "KS", vlasnik = "Spajanje", argumenti = "(strana: \"Tragac\" | \"Cuvar\", id: string) \"\" = nijedan" },
	Skin_Kupi = { vrsta = "RF", smer = "KS", vlasnik = "Skinovi", argumenti = "(id: string) -> (ok: boolean, razlog: string?)" },
	Skin_Obuci = { vrsta = "RE", smer = "KS", vlasnik = "Skinovi", argumenti = "(slot: string, id: string) \"\" = skini" },
	Oprema_Opremi = { vrsta = "RE", smer = "KS", vlasnik = "T7", argumenti = "(opremaId: string)" },

	-------------------------------------------------- Skrivalica nit B: Buka i Skrivanje
	BukaTalas = { vrsta = "URE", smer = "SK", vlasnik = "L", argumenti = "(pozicija: Vector3, jacina: number)" },
	Cuvar_Znak = { vrsta = "RE", smer = "SK", vlasnik = "L", argumenti = "(vrsta: \"Pucanje\" | \"Trag\", pozicija: Vector3) samo čuvaru" },
	Buka_Granje = { vrsta = "URE", smer = "SK", vlasnik = "B", argumenti = "(jacina: number, pozicija: Vector3, izvorUserId: number)" },
	Skrivanje_Pomoc = { vrsta = "RE", smer = "KS", vlasnik = "B", argumenti = "(oboren: Player, drzi: boolean)" },

	-------------------------------------------------- Skrivalica nit R: Runda
	Runda_Preskoci = { vrsta = "RE", smer = "KS", vlasnik = "R", argumenti = "(da: boolean) van runde: preskoči sledeću; u rundi: true = izađi" },
	Runda_Glas = { vrsta = "RE", smer = "KS", vlasnik = "R", argumenti = "(biom: string)" },

	-------------------------------------------------- Skrivalica: jele u rundi i ranac
	Jele_Vadi = { vrsta = "RE", smer = "KS", vlasnik = "JeleSuma", argumenti = "(jela: Model, drzi: boolean)" },
	Ranac_Nagrada = { vrsta = "RE", smer = "SK", vlasnik = "Ranac", argumenti = "(jele: { Tipovi.Jela }, razlog: \"Zora\" | \"Ispao\" | \"Cuvar\", nijeStalo: number)" },

	-------------------------------------------------- Skrivalica: novčići
	Novcici_Mesta = { vrsta = "RE", smer = "SK", vlasnik = "Novcici", argumenti = "(mesta: { Vector3 }) {} = nema ih" },
	Novcici_Jos = { vrsta = "RE", smer = "SK", vlasnik = "Novcici", argumenti = "({ Vector3 }) dopuna na kraj spiska mesta" },
	Novcici_Uzet = { vrsta = "RE", smer = "SK", vlasnik = "Novcici", argumenti = "(redniBroj: number, userId: number)" },
	Novcici_Nagrada = { vrsta = "RE", smer = "SK", vlasnik = "Novcici", argumenti = "(iznos: number) ukupno upisano posle runde" },

	-------------------------------------------------- Skrivalica: prodavnica za Robux
	Prodavnica_Kupi = { vrsta = "RF", smer = "KS", vlasnik = "Prodavnica", argumenti = "(kljuc: string, biom: string) -> (ok: boolean, razlog: string?)" },
	Prodavnica_Zavrsi = { vrsta = "RF", smer = "KS", vlasnik = "Prodavnica", argumenti = "(mesto: number) -> (ok: boolean, razlog: string?)" },

	-------------------------------------------------- Skrivalica: tutorijal
	Tutorijal_Preskoci = { vrsta = "RE", smer = "KS", vlasnik = "Tutorijal", argumenti = "()" },
	Tutorijal_Proba = { vrsta = "RE", smer = "KS", vlasnik = "Tutorijal", argumenti = "(da: boolean) samo Studio i vlasnik igre" },

	-------------------------------------------------- Skrivalica: powerupi u rundi
	Powerup_Upotrebi = { vrsta = "RE", smer = "KS", vlasnik = "Powerupi", argumenti = "(smerKamere: Vector3)" },
	Powerup_Efekat = { vrsta = "RE", smer = "SK", vlasnik = "Powerupi", argumenti = "(efekat: string, podaci: { [string]: any })" },
	Powerup_Pozicije = { vrsta = "URE", smer = "SK", vlasnik = "Powerupi", argumenti = "(vrsta: string, mesta: { Vector3 })" },

	-------------------------------------------------- L Cuvar (skrivalica: The Listener kao igrač)
	Cuvar_Zgrabi = { vrsta = "RE", smer = "KS", vlasnik = "L", argumenti = "()" },
	Cuvar_Juri = { vrsta = "RE", smer = "KS", vlasnik = "L", argumenti = "(x: number, z: number) juriš na mesto sa mape" },
	Cuvar_JuriPut = { vrsta = "RE", smer = "SK", vlasnik = "L", argumenti = "(put: { Vector3 }, od: number, trajanje: number) samo čuvaru" },
	Cuvar_ProbaStudio = { vrsta = "RE", smer = "KS", vlasnik = "L", argumenti = "(sta: \"Listener\" | \"Biom\") samo Studio" },

	-------------------------------------------------- Skrivalica: Otvaranje jela
	Otvaranje_Otvori = { vrsta = "RF", smer = "KS", vlasnik = "Otvaranje", argumenti = "(ids: { string }) -> OtvaranjeLogika odgovor" },
	Otvaranje_Vidjeno = { vrsta = "RE", smer = "KS", vlasnik = "Otvaranje", argumenti = "(jelaId: string)" },
	Otvaranje_Objava = {
		vrsta = "RE",
		smer = "SK",
		vlasnik = "Otvaranje",
		argumenti = "(objava: { igrac: string, userId: number, retkost: string, ime: string, plac: number?, drugiServer: boolean })",
	},
	Otvaranje_ProbaStudio = { vrsta = "RE", smer = "KS", vlasnik = "Otvaranje", argumenti = "(vrsta: string, retkost: string) samo Studio" },

	-------------------------------------------------- T10 Cuvari / T11 Noc / T12 Napetost (server -> klijent)
	Cuvar_Smer = { vrsta = "URE", smer = "SK", vlasnik = "T8", argumenti = "(cuvar: string, ugaoStepeni: number?)" },
	Hvatanje = { vrsta = "RE", smer = "SK", vlasnik = "T8", argumenti = "(cuvar: string)" },
	Napetost_Nivo = { vrsta = "URE", smer = "SK", vlasnik = "T12", argumenti = "(nivo: number)" },
}

local Remotes = {}

Remotes.LISTA = table.freeze(LISTA)
Remotes.IME_FOLDERA = "Remotes" -- ReplicatedStorage.TillDawn.Remotes
Remotes.VRSTE_PORUKA = table.freeze({ "Info", "Upozorenje", "Server", "Nagrada" })

local KLASA = { RE = "RemoteEvent", URE = "UnreliableRemoteEvent", RF = "RemoteFunction" }

function Remotes.klasa(ime: string): string
	local o = LISTA[ime]
	assert(o, "Remotes: nepoznat remote " .. ime)
	return KLASA[o.vrsta]
end

local function folder(): Instance
	local td = script.Parent.Parent -- ReplicatedStorage.TillDawn
	return td:WaitForChild(Remotes.IME_FOLDERA)
end

-- Klijent i server: vraća instancu (na klijentu čeka dok je server ne napravi).
function Remotes.dohvati(ime: string): Instance
	assert(LISTA[ime], "Remotes: nepoznat remote " .. ime .. " (dodaj ga u Remotes.LISTA)")
	return folder():WaitForChild(ime)
end

function Remotes.dogadjaj(ime: string): RemoteEvent
	return Remotes.dohvati(ime) :: RemoteEvent
end

function Remotes.nepouzdan(ime: string): UnreliableRemoteEvent
	return Remotes.dohvati(ime) :: UnreliableRemoteEvent
end

function Remotes.funkcija(ime: string): RemoteFunction
	return Remotes.dohvati(ime) :: RemoteFunction
end

return table.freeze(Remotes)
