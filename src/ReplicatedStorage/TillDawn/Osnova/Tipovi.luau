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
	runde: number, -- odigrane runde (skrivalica, v2)
	pobede: number, -- runde koje je njegova strana dobila (v2)
	uhvacen: number, -- koliko puta ga je čuvar uhvatio
	uhvatio: number, -- koliko je tragača uhvatio kao čuvar (v2)
	noci: number, -- NASLEĐENO (Till Dawn): preživljene noći
	odbranjeno: number, -- NASLEĐENO (Till Dawn): pomogao u odbrani tuđe jele
	prodato: number, -- NASLEĐENO (Till Dawn): jele prodate Peddleru
	-- ciljevi za mesta 4–10 (22.12.)
	prezivljeno: number, -- runde koje je preživeo kao tragač
	spojeno: number, -- pokupljena spajanja (i ona sa drugom)
	spojenoDrug: number, -- pokupljena spajanja sa drugom
	najveciNivo: number, -- najviši nivo jele koju je spajanjem napravio
}

------------------------------------------------------------------ skrivalica (šema v2)

-- Jela u rancu ili na mestu za spajanje. Nema retkost; loot iz nje ima.
export type Jela = {
	id: string, -- jedinstven (HttpService:GenerateGUID(false))
	vrsta: string, -- KonfigProfila.VRSTE_JELA: "Tragac" | "Cuvar" | "Skin"
	biom: string, -- KonfigProfila.BIOMI: "Sever" | "Istok" | "Jug" | "Zapad"
	nivo: number, -- 1.. (koliko puta je spajana + 1)
	sreca: number?, -- bonus sreće (u nivoima, samo za šanse) od spajanja sa drugom; nil = nema
	kupljena: boolean?, -- za Robux (ili spojena od takve): ne spaja se sa drugom; nil = nije
}

-- Mesto za spajanje na placu: 2 jele iste vrste i nivoa, spajanje gotovo u os.time() >= kraj (radi i offline).
export type Mesto = {
	jele: { Jela },
	pocetak: number, -- os.time()
	kraj: number, -- os.time()
	drug: boolean?, -- spajanje sa drugom: jele[2] je drugova (kopija, svako dobija svoju novu jelu)
	skraceno: boolean?, -- novčići su već skratili čekanje (jednom po jeli)
}

-- Stak jednog powerupa: broj komada + koliko upotreba je ostalo na komadu koji je načet.
export type PowerupStak = {
	broj: number, -- komada (>= 1), uključujući načet
	upotrebe: number, -- preostale upotrebe trenutnog komada (>= 1)
}

export type Skinovi = {
	posedovani: { [string]: number }, -- id skina -> koliko puta dobijen (>= 1)
	obuceni: { [string]: string }, -- KonfigProfila.SKIN_SLOTOVI -> id skina
}

-- Ceo profil igrača (DataStore). Menja ga SAMO server preko modula Profili.
-- Šema v2 (21.12.): polja skrivalice gore; polja označena NASLEĐENO su iz Till Dawn tycoon-a,
-- čuvaju se (stari profili bez gubitka), ali ih nova igra ne koristi.
export type Profil = {
	verzija: number, -- verzija šeme (ProfilSema.VERZIJA)
	-- skrivalica (v2)
	ranac: { Jela }, -- najviše Inventar.ranacMax(profil)
	brojMesta: number, -- otključana mesta za spajanje (3..10)
	mesta: { [string]: Mesto }, -- ključ = broj mesta kao string ("1".."10"); nema ključa = prazno
	powerupi: { [string]: PowerupStak }, -- id powerupa -> stak
	izabraniPowerup: string?, -- 1 powerup koji nosi u rundu kad je tragač (mora postojati u powerupi)
	izabraniCuvar: string?, -- 1 powerup koji nosi kad je čuvar (uloga se zna tek kad runda krene)
	pity: { [string]: number }, -- ključ (npr. "Powerup_Legendary", "Skin_Mythic") -> otvaranja bez pogotka
	skinovi: Skinovi,
	novcici: number, -- valuta skrivalice (25.12.): nađeni u šumi + nagrada za rundu; ubrzavaju spajanje
	brojacCuvar: number, -- runde zaredom bez uloge čuvara (Runda računa šansu)
	-- prodavnica za Robux (28.12.)
	kupovine: { [string]: number }, -- PurchaseId -> os.time(); isporučene kupovine
	starterKupljen: boolean, -- Starter Pack se kupuje jednom
	velikiRanac: boolean, -- ima Game Pass Big Backpack
	cuvarZeton: number, -- os.time() kupovine "Be The Listener" koja čeka rundu; 0 = nema
	zavrsenja: number, -- plaćena "Finish now" (Robux) koja još nisu iskorišćena
	prodavnicaBiom: string, -- biom izabran pri poslednjoj kupovini jele (kupovina može da stigne i posle ponovnog ulaska)
	-- NASLEĐENO (Till Dawn tycoon)
	pare: number,
	ukupnoZaradjeno: number,
	brojSlotova: number, -- NASLEĐENO: koliko mesta ima gaj (za skrivalicu: brojMesta)
	gaj: { [string]: JelaUGaju }, -- ključ = broj slota kao string ("1", "2", ...)
	kolekcija: { [string]: KolekcijaUnos }, -- ključ = id vrste
	kupljeno: { [string]: boolean }, -- dugmići placa (id iz T7, npr. "Fence"); true = kupljeno
	oprema: { [string]: boolean }, -- oprema igrača (id iz T7, npr. "QuietBoots"); true = ima
	opremljeno: { [string]: string }, -- mesto -> id opreme (npr. Noge = "QuietBoots")
	dubina: { [string]: number }, -- biom -> najdublji pojas (0..3) do kog je stigao
	-- zajedničko (obe igre)
	statistika: Statistika,
	poslednjiIzlazak: number, -- os.time() kad je poslednji put sačuvan pri izlasku (0 = nikad)
	prviUlazak: number, -- os.time() prvog ulaska
	tutorijal: { [string]: boolean }, -- koraci "prvog minuta" (T13), npr. PrvaJela = true
}

-- Ono što klijent dobija (Remotes "ProfilStanje"). Isto kao Profil, bez internih polja.
export type ProfilPregled = {
	ranac: { Jela },
	brojMesta: number,
	mesta: { [string]: Mesto },
	powerupi: { [string]: PowerupStak },
	izabraniPowerup: string?,
	izabraniCuvar: string?,
	pity: { [string]: number },
	skinovi: Skinovi,
	novcici: number,
	starterKupljen: boolean,
	velikiRanac: boolean,
	cuvarZeton: number,
	zavrsenja: number,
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
