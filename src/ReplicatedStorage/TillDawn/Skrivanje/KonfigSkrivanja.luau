--!strict
--[[
	KONFIG SKRIVANJA  (ModuleScript "KonfigSkrivanja" u ReplicatedStorage.TillDawn.Skrivanje) — klijent i server

	Oboren tragač (nit B, skrivalica 21.12.): padne i puzi PUZANJE_SEKUNDI; drugi tragač ga digne
	(drži dugme PODIZANJE_SEKUNDI blizu njega) i on nastavlja bez posledica; inače ispada i vraća se na plac.
	Samo brojevi (testovi ga učitavaju van Roblox-a).
]]

local K = {}

K.PUZANJE_SEKUNDI = 20 -- koliko dugo oboren puzi pre nego što ispadne
K.PUZANJE_BRZINA = 0.45 -- množilac brzine dok puzi (WalkSpeed 5,4; proba 22.12.: sa 0.3 lik je stvarno išao ~2 studa/s)
K.PODIZANJE_SEKUNDI = 2.5 -- koliko dugo drugar drži "Help up"
K.DOMET_POMOCI = 9 -- studova od pomagača do oborenog (server; prompt na klijentu je 7)
K.DOMET_PROMPTA = 7
K.POMOC_TOLERANCIJA = 3 -- dok diže sme da se odmakne još ovoliko
K.ZATAMNI_PRE_PLACA = 1.2 -- s zatamnjenja pre prebacivanja na plac kad ispadne
K.ZATAMNJENJE_POSLE = 1.6 -- s koliko ekran ostaje taman posle prebacivanja

-- Poza puzanja (stepeni / studova), samo izgled na klijentu
K.POZA_SPUST = 1.75
K.POZA_NAGIB = 72
K.KAMERA_SPUST = 2.3
K.POZA_PRELAZ = 8

return table.freeze(K)
