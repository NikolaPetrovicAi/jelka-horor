--!strict
--[[
	KONFIG PROFILA SKRIVALICE  (ModuleScript "KonfigProfila" u ReplicatedStorage.TillDawn.Osnova)

	Brojke i dozvoljene vrednosti za šemu profila v2 (skrivalica, Nikola 19.–21.12.).
	Koriste ga ProfilSema (popravka podataka) i Inventar (čiste funkcije za ranac/mesta/powerupe).
	Balans menja samo ovaj fajl. Imena su interni id-jevi (ASCII), igrač ih ne vidi.
]]

local K = {}

------------------------------------------------------------------ ranac i mesta za spajanje
K.RANAC_MAX = 30 -- najviše jela u rancu
K.RANAC_MAX_PAS = 60 -- isto, sa Game Pass-om Big Backpack (prodavnica)
K.MESTA_POCETNO = 3 -- otključana mesta za spajanje na novom placu
K.MESTA_MAX = 10 -- nadogradnjom do ovoliko (KonfigPlaca.SLOTOVI ima 10 tačaka)
K.JELA_PO_MESTU = 2 -- na mesto se stavljaju 2 jele iste vrste i istog nivoa
K.SRECA_MAX = 2 -- najveći bonus sreće jele (zaštita od loših podataka)
K.NIVO_MAX = 20 -- zaštita od loših podataka (nivo = koliko puta je jela spajana, počinje od 1)

-- 3 vrste jela (odluka 4, 20.12.): za powerupe tragača, za powerupe čuvara, za skinove.
-- Izgled: telo = biom, vrh = vrsta (nit za jele). Engleska imena još nisu odlučena.
K.VRSTE_JELA = table.freeze({ "Tragac", "Cuvar", "Skin" })
K.BIOMI = table.freeze({ "Sever", "Istok", "Jug", "Zapad" })

------------------------------------------------------------------ powerupi
K.POWERUP_MAX_STAK = 999 -- najviše komada istog powerupa
K.POWERUP_MAX_UPOTREBA = 99 -- zaštita; prave brojke (1..5 po retkosti) daje konfig powerupa (talas 2)

------------------------------------------------------------------ novčići
K.NOVCICA_MAX = 1e9 -- zaštita od loših podataka

------------------------------------------------------------------ prodavnica
K.KUPOVINA_PAMTI = 200 -- toliko poslednjih kupovina se pamti, da ista nikad ne bude isporučena dvaput

------------------------------------------------------------------ skinovi (predlog 26, odobren 21.12.)
-- Mesta na koja se skin oblači. Čuvar: ListenerCulo (talasi/obris), ListenerTelo.
K.SKIN_SLOTOVI = table.freeze({ "Otisci", "Ranac", "Fenjer", "ListenerCulo", "ListenerTelo" })

------------------------------------------------------------------ id-jevi
K.ID_MAX_DUZINA = 64 -- id jele (GUID), powerupa, skina, pity ključa

local function skup(lista: { string }): { [string]: boolean }
	local s: { [string]: boolean } = {}
	for _, v in lista do
		s[v] = true
	end
	return table.freeze(s)
end

K.JE_VRSTA = skup(K.VRSTE_JELA)
K.JE_BIOM = skup(K.BIOMI)
K.JE_SKIN_SLOT = skup(K.SKIN_SLOTOVI)

return table.freeze(K)
