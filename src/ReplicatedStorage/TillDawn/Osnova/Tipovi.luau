--!strict
--[[
	TIPOVI  (ModuleScript "Tipovi" u ReplicatedStorage.TillDawn.Osnova)

	Zajednički tipovi za sve TillDawn module. Samo tipovi, bez logike.
	local Tipovi = require(RS.TillDawn.Osnova.Tipovi)
	type Profil = Tipovi.Profil
]]

-- Jela posađena u gaju (čuva se u DataStore-u).
export type JelaUGaju = {
	uid: string, -- jedinstven id jele (HttpService:GenerateGUID(false)); ključ za Keep/Sell, Bound, napad
	vrsta: string, -- id iz KonfigJela (npr. "Meseceva")
	bound: boolean, -- preživela noć: zlatna saksija, +50% zauvek, više se ne napada
	posadjena: number, -- os.time() kad je posađena
	mutacija: string?, -- rezervisano za kasnije (npr. "Zaledjena"), sada uvek nil
}

-- Unos u kolekciji (22 vrste): da li je igrač ikad doneo ovu vrstu.
export type KolekcijaUnos = {
	prvi: number, -- os.time() prvog donošenja
	broj: number, -- koliko puta doneta u gaj
	bound: number, -- koliko puta postala Bound
}

export type Statistika = {
	noci: number, -- preživljene noći (bio u igri u zoru)
	uhvacen: number, -- koliko puta ga je čuvar uhvatio
	odbranjeno: number, -- koliko puta je pomogao u odbrani tuđe jele
	prodato: number, -- jele prodate Peddleru
}

-- Ceo profil igrača (DataStore). Menja ga SAMO server preko modula Profili.
export type Profil = {
	verzija: number, -- verzija šeme (ProfilSema.VERZIJA)
	pare: number,
	ukupnoZaradjeno: number,
	brojSlotova: number, -- koliko mesta ima gaj
	gaj: { [string]: JelaUGaju }, -- ključ = broj slota kao string ("1", "2", ...)
	kolekcija: { [string]: KolekcijaUnos }, -- ključ = id vrste
	kupljeno: { [string]: boolean }, -- dugmići placa (id iz T7, npr. "Fence"); true = kupljeno
	oprema: { [string]: boolean }, -- oprema igrača (id iz T7, npr. "QuietBoots"); true = ima
	opremljeno: { [string]: string }, -- mesto -> id opreme (npr. Noge = "QuietBoots")
	dubina: { [string]: number }, -- biom -> najdublji pojas (0..3) do kog je stigao
	statistika: Statistika,
	poslednjiIzlazak: number, -- os.time() kad je poslednji put sačuvan pri izlasku (0 = nikad)
	prviUlazak: number, -- os.time() prvog ulaska
	tutorijal: { [string]: boolean }, -- koraci "prvog minuta" (T13), npr. PrvaJela = true
}

-- Ono što klijent dobija (Remotes "ProfilStanje"). Isto kao Profil, bez internih polja.
export type ProfilPregled = {
	pare: number,
	brojSlotova: number,
	gaj: { [string]: JelaUGaju },
	kolekcija: { [string]: KolekcijaUnos },
	kupljeno: { [string]: boolean },
	oprema: { [string]: boolean },
	opremljeno: { [string]: string },
	dubina: { [string]: number },
	statistika: Statistika,
	tutorijal: { [string]: boolean },
}

export type Faza = "Dan" | "Noc"

return {}
