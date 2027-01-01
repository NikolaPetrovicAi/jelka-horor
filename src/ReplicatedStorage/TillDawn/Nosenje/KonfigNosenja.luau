--!strict
--[[
	KONFIG NOŠENJA  (ModuleScript "KonfigNosenja" u ReplicatedStorage.TillDawn.Nosenje) — klijent i server

	Brojke za nošenje jele, fenjer i čučanje (nit T5). Brzina i buka SAME JELE su po retkosti u
	Osnova.KonfigJela (brzinaNosenja, buka, NOSENJE_U_DVOJE*). Ovde je sve ostalo.
	Sve brojke su početne; balans (T13) menja samo ovaj fajl.
]]

local K = {}

------------------------------------------------------------------ podizanje / spuštanje / sadnja
-- Skrivalica (21.12.): jele se ne nose nego idu u ranac (talas 2), pa je podizanje ugašeno.
-- Čučanj i fenjer rade i dalje. true vraća stari Till Dawn tok (prompt "Pick up", sadnja).
K.PODIZANJE_UKLJUCENO = false
K.DOMET_PODIZANJA = 10 -- studova od korena lika do dna jele (server; malo širi od prompta zbog kašnjenja)
K.DOMET_PROMPTA = 8 -- ProximityPrompt na klijentu
K.DOMET_POMOCI = 10 -- koliko blizu nosača mora biti pomagač kad se uhvati
K.POMAGAC_PUSTA_NA = 14 -- pomagač koji se udalji više od ovoga duže od POMAGAC_PUSTA_POSLE s sam pusti
K.POMAGAC_PUSTA_POSLE = 1.5
K.PREUZIMANJE_DOMET = 16 -- kad nosača uhvate, pomagač bliži od ovoga preuzme jelu
-- Koliko dugo se drži dugme za podizanje (s), po retkosti 1..7 (teža jela = duže; napetost).
K.DRZANJE_PODIZANJA = { 0.35, 0.5, 0.7, 0.9, 1.2, 1.5, 2.0 }
K.DRZANJE_POMOCI = 0.4
K.SPUSTI_ISPRED = 3 -- spuštena jela pada ovoliko studova ispred lika
K.PLAC_IVICA = 6 -- sadnja dozvoljena do ovoliko studova van ivice placa

------------------------------------------------------------------ kako se jela drži (u odnosu na HumanoidRootPart)
-- Hvatište jele (Attachment "Ruke" u modelu T2, inače dno + HVATISTE_VISINA * visina) ide ovde.
-- Grudva je ispred grudi malo udesno, vrh jele nagnut unazad preko desnog ramena da se u prvom licu vidi put.
K.DRZANJE_POMAK = Vector3.new(0.7, 0.3, -1.4) -- X desno, Y gore, -Z napred
K.DRZANJE_NAGIB_NAZAD = 35 -- stepeni, vrh jele ide unazad
K.DRZANJE_NAGIB_DESNO = 18 -- stepeni, vrh jele ide udesno
K.HVATISTE_VISINA = 0.12 -- udeo visine modela iznad dna ako nema Attachment "Ruke"
K.POMAGAC_HVATISTE = 0.5 -- pomagač hvata jelu na ovom udelu visine (ili Attachment "Ruke2")
K.RUKE_RAZMAK = 0.55 -- šake levo/desno od hvatišta
-- U prvom licu delovi jele bliže kameri od ovoga postaju providni (da grane ne zaklone ekran).
K.PROVIDNO_BLIZU_KAMERE = 3.5
K.PROVIDNOST_BLIZU = 0.75

------------------------------------------------------------------ buka (0..1, čita je čuvar The Listener, T10)
K.BUKA_STOJI = 0.03
K.BUKA_HOD = 0.35
K.BUKA_TRK = 0.85
K.BUKA_CUCANJ = 0.35 -- koraci * ovo dok čučiš
K.BUKA_JELA_CUCANJ = 0.8 -- šapat jele * ovo dok čučiš (jela šapuće i kad si tih)
K.BRZINA_HOD = 12 -- isto kao Kretanje.Podesavanja (server ne čita klijentski modul)
K.BRZINA_TRK = 20

------------------------------------------------------------------ čučanje
K.CUCANJ_BRZINA = 0.55 -- množilac brzine
K.CUCANJ_SPUST = 0.85 -- studova niže (telo i kamera)
K.CUCANJ_PRELAZ = 10 -- brzina prelaza poze (veće = brže)

------------------------------------------------------------------ fenjer
-- Jačina (0..1) za čuvare (Nosenje.fenjer): u ruci 1, na pojasu dok nosiš jelu slabiji.
K.FENJER_JACINA_RUKA = 1
K.FENJER_JACINA_POJAS = 0.5
K.FENJER_RUKA = { domet = 24, sjaj = 1.6 } -- PointLight Range / Brightness
K.FENJER_POJAS = { domet = 13, sjaj = 0.8 }
K.FENJER_BOJA = Color3.fromRGB(255, 196, 120)
K.FENJER_SENKE = false -- senke od svetla su skupe na telefonu
K.FENJER_POCETNO = false -- upaljen pri ulasku u igru
-- Gde visi vrh drške: ispred grudi (UpperTorso; desna šaka ga drži preko IK) i na desnom kuku
-- (LowerTorso: na trgu, ugašen ili dok nosiš jelu). Ispred grudi je visoko i malo desno, da se u prvom licu vidi dole desno.
K.FENJER_ISPRED_CF = CFrame.new(0.5, 1.0, -1.55) -- Nikola 22.12.: ruka više, da se fenjer (skin) bolje vidi (bilo y 0.55, z -1.45)
-- Samo na ekranu onoga ko ga nosi (prvo lice, Nikola 1.1.): fenjer i rame idu napred, da se vidi ceo fenjer a ne
-- samo šaka. Ostali igrači ga vide na FENJER_ISPRED_CF. Sve u prostoru UpperTorso.
K.FENJER_PRVO_LICE = {
	mesto = Vector3.new(0.8, 1.75, -2.75), -- vrh drške
	rame = Vector3.new(0.8, -0.3, -1.6), -- pomeraj desnog ramena (ruka inače ne dohvata)
	saka = Vector3.new(-0.2, 0.15, -0.5), -- cilj šake u odnosu na dršku (ruka stane malo ranije, pa ispadne na dršci)
	pogled = 0.9, -- koliko se diže/spušta kad gledaš gore/dole
}
K.FENJER_SKALA = 1.25 -- uvećanje uvezenog modela (Nikola 20.12.: malo veći)
K.FENJER_NJIHANJE = 7 -- stepeni njihanja u hodu (samo izgled, klijent)
K.FENJER_POJAS_CF = CFrame.new(0.72, 0.2, 0.72) * CFrame.Angles(0, math.rad(-35), 0) -- desno pozadi: sa strane je ulazio u šaku
K.FENJER_TREPERENJE = 0.12 -- koliko svetlo treperi (udeo sjaja), samo na klijentu

return table.freeze(K)
