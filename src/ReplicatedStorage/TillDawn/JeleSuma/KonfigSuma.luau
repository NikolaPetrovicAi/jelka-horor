--!strict
--[[
	KONFIG SUMA  (ModuleScript "KonfigSuma" u ReplicatedStorage.TillDawn.JeleSuma) — klijent i server

	Jele u rundi skrivalice (22.12., zamenjuje stare Till Dawn jele): koliko ih nikne, kad, gde i kako se vade.
	Predlog: https://claude.ai/artifact/Cq51R3W4oLC6Nq7ivcgBWq. Sve brojke su početne; balans menja samo ovaj fajl.
	Samo brojevi i stringovi (testovi ga učitavaju van Roblox-a).
]]

local K = {}

------------------------------------------------------------------ koliko i kad
-- vreme = s od početka noći; poTragacu = jela po tragaču; zone = udeo Blizu / Sredina / Duboko.
-- 9 tragača: 36 + 18 + 18 + 14 = 86 jela. U svitanju nema novih.
-- Nikola 28.12.: 2-3 runde bez ijedne jele. Biom je ogroman, a jela se u mraku vidi do ~90 studova, pa ih ima više
-- i svaki talas stavi po jednu blizu svakog igrača (KOD_IGRACA).
export type Talas = { vreme: number, poTragacu: number, zone: { number } }
K.TALASI = {
	{ vreme = 0, poTragacu = 4, zone = { 0.3, 0.4, 0.3 } },
	{ vreme = 45, poTragacu = 2, zone = { 0.2, 0.4, 0.4 } },
	{ vreme = 90, poTragacu = 2, zone = { 0, 0.5, 0.5 } },
	{ vreme = 130, poTragacu = 1.5, zone = { 0, 0, 1 } },
} :: { Talas }
K.NAJMANJE = 48 -- jela po rundi i kad je malo tragača (razlika ide u prvi talas)
K.UDEO_U_PARU = 0.4 -- toliki deo jela nikne po dve zajedno

------------------------------------------------------------------ vrste (interna imena iz KonfigProfila)
-- Skin je češći duboko: ukupno oko 25 % jela u rundi. Ostatak dele Tragac i Cuvar 40 : 35.
K.SKIN_PO_ZONI = { 0.12, 0.12, 0.4 } :: { number }
K.TRAGAC_PREMA_CUVAR = { 40, 35 } :: { number }

------------------------------------------------------------------ gde
-- Zone po daljini od centra mape (granice bioma su 380..1490, ulaz je kod 380)
K.ZONE = { { 500, 785 }, { 785, 1130 }, { 1130, 1440 } } :: { { number } }
K.UGAO_BIOMA = table.freeze({ Sever = 0, Istok = 90, Jug = 180, Zapad = 270 }) :: { [string]: number }
K.POLA_SEKTORA = 38 -- stepeni od ose bioma (Runda upozorava od 40)
K.MIN_RAZMAK = 60 -- studova između dva mesta (par je jedno mesto)
K.PAR_RAZMAK = { 7, 10 } :: { number } -- studova između jela u paru
K.IGRAC_RAZMAK = 45 -- ne nikne bliže igraču
K.KOD_IGRACA = { 60, 110 } :: { number } -- studova od pravog tragača: u svakom talasu jedna jela tu (ako je već nema)
K.CEKAJ_ULAZAK = 8 -- s: prvi talas čeka da igrač bude prebačen u biom
K.MIN_NORMALA_Y = 0.8 -- strmije od ~37 stepeni ne
K.SLOBODNO_POLUPRECNIK = 2.2 -- oko mesta ne sme biti drvo, kamen ni građevina (sferni zrak odozgo)
K.SLOBODNO_VISINA = 140
K.UPUSTI_U_TLO = 0.25 -- grudva malo ukopana u sneg
K.POKUSAJA = 40 -- po mestu, pa se razmak prepolovi i proba još jednom

------------------------------------------------------------------ nova jela posle prvog talasa
K.NICANJE_PAUZA = { 0.4, 1.1 } :: { number } -- s između dva nova mesta, da se zvonca čuju odvojeno
K.NICANJE_BUKA = 1 -- talas koji čuvar vidi (0..1, domet je KonfigBuke.DOMET_SLUHA * ovo)
K.NICANJE_TRAJE = 1.2 -- s rasta iz snega (klijent)
K.ZVONO_DOMET = 220
K.ZVONO_GLASNOCA = 0.8

------------------------------------------------------------------ vađenje
K.VADJENJE_SEKUNDI = 3
K.VADJENJE_BUKA = 0.35 -- kao hod (KonfigBuke.BUKA_HOD)
K.VADJENJE_BUKA_NA = 0.5 -- s između dva zvuka
K.PUCANJE_DOMET = 350 -- studova: jela glasno pukne kad izađe iz zemlje, čuvar vidi znak (Nikola 25.12.)
K.PUCANJE_ZVUK_DOMET = 160 -- dokle pucanje čuju drugi tragači
K.PUCANJE_GLASNOCA = 1.6
K.DOMET_PROMPTA = 8 -- klijent
K.DOMET_VADJENJA = 11 -- server (malo šire zbog kašnjenja)

------------------------------------------------------------------ izgled (klijent)
K.VELICINA = 1.2 -- množilac modela u šumi
K.MODEL_DALJINA = 260 -- dalje se jela ne crta (oko 10.000 trouglova po komadu)
K.SVETLO_DALJINA = 110
K.MAX_SVETALA = 5 -- PointLight bez senke samo na toliko najbližih
K.SVETLO_DOMET = 14
K.SVETLO_JACINA = 2
K.OBRIS_DALJINA = 110
K.MAX_OBRISA = 28 -- Roblox crta najviše 255 Highlight-a i broji i ugašene
K.SAPAT_DALJINA = 25
K.SAPAT_GLASNOCA = 0.5
K.SAPAT_PAUZA = { 4, 9 } :: { number }
K.MAX_SAPATA = 2
K.NATPIS_DALJINA = 14 -- "Full (3/3)" iznad jele

-- Čuvar vidi jele kao slabe sive oblike, bez vrha (ne zna vrstu)
K.CUVAR_BOJA = { 120, 126, 136 } :: { number }
K.CUVAR_MAX_OBRISA = 12 -- pogled čuvara već troši do 215
K.CUVAR_OBRIS_PROVIDNOST = 0.45

return table.freeze(K)
