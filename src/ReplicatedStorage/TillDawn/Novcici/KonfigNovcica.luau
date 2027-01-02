--!strict
--[[
	KONFIG NOVCICA  (ModuleScript "KonfigNovcica" u ReplicatedStorage.TillDawn.Novcici) — klijent i server

	Novčići: koliko ih ima u snegu, gde stoje i kolika je nagrada na kraju runde (Nikola 25.12.: sa poda + nagrada za rundu).
	Cilj: dobra runda daje oko 50. Koliko ubrzavaju spajanje je u Plac.KonfigSpajanja (SEKUNDI_PO_NOVCICU).
	Samo brojevi (testovi ga učitavaju van Roblox-a).
]]

local K = {}

------------------------------------------------------------------ koliko i gde (zone i sektor su iz JeleSuma.KonfigSuma)
K.GROZDOVA = 40 -- grupa novčića u biomu runde
K.GROZDOVA_PO_TRAGACU = 3 -- još toliko po tragaču
K.GROZD = { 3, 5 } :: { number } -- novčića u grupi (od, do)
K.ZONE = { 0.3, 0.35, 0.35 } :: { number } -- Blizu / Sredina / Duboko
K.MIN_RAZMAK = 70 -- studova između dve grupe
K.KORAK = 5.5 -- studova između novčića u grupi (stoje u blagom luku)
K.SKRETANJE = 22 -- najviše stepeni skretanja po novčiću
K.POKUSAJA = 25 -- po grupi
K.NAJMANJE_U_GROZDU = 2 -- manje slobodnih mesta = grupa se traži drugde
K.VISINA = 2.2 -- sredina novčića iznad snega
K.BLIZU = { 22, 45 } :: { number } -- studova od igrača (od, do) za dodatnu grupu u tutorijalu
K.BLIZU_VISINA = 12 -- najviše toliko iznad ili ispod igrača
K.MAX_SKOK = 3 -- visinska razlika između dva susedna novčića

------------------------------------------------------------------ skupljanje (server)
K.DOMET = 5.5 -- studova vodoravno od tela
K.DOMET_VISINA = 8
K.PROVERA = 0.15 -- s

------------------------------------------------------------------ nagrada na kraju runde
K.ODIGRAO = 10 -- svako ko je bio u rundi i nije sam izašao
K.PREZIVEO = 15 -- tragač koji dočeka zoru
K.LOV = 40 -- Listener: deo ovoga, koliko je tragača uhvatio od svih (5 od 10 = 20)
K.LOV_SVI = 15 -- Listener: uhvatio baš sve

------------------------------------------------------------------ izgled (klijent)
K.VIDI_SE = 100 -- studova od kamere
K.NAJVISE = 28 -- crta se najviše toliko najbližih
K.PRECNIK = 2
K.DEBLJINA = 0.28
K.OKRET = 1.6 -- radijana u sekundi
K.LEBDI = 0.22
K.NAJVISE_SVETALA = 3 -- PointLight bez senke samo na najbližim

return table.freeze(K)
