--!strict
--[[
	KONFIG TUTORIJALA  (ModuleScript "KonfigTutorijala" u ReplicatedStorage.TillDawn.Tutorijal)

	Tekstovi koje nov igrač vidi (engleski) i brojke. Redosled koraka je u TutorijalLogika.
	{taster} se menja prema uređaju: tastatura / dodir / gamepad (TASTERI).
]]

local K = {}

K.PROBA_DUGME = true -- privremeno dugme "Test tutorial" (samo Studio i vlasnik igre)
K.NAGRADA_NOVCICA = 20 -- na kraju; dovoljno da se skrate bar 2 spajanja do Lv 2 (najviše 8 po jeli)
K.BLIZU_JELE = 16 -- studova: odavde kartica kaže "Pull it out"
K.NOVCICA = 2 -- toliko novčića iz snega završava korak "Novcici"
K.NOVCICI_KRUG = 250 -- studova: dalje od ovoga ne šaljemo igrača po novčiće
-- s najduže po koraku u prvoj rundi, da tekst ne stoji celu noć (Nikola 2.1.)
K.TRAJE = table.freeze({ Novcici = 40, Zasto = 8, Cucni = 15, Prezivi = 6 })
K.CUVAR_OD = 14 -- s posle početka runde (natpis uloge do ~6,8 s, pa uputstvo iz Cuvar.client još 7 s)
K.CUVAR_SAVET = 9 -- s po jednom savetu za Listener-a
K.POSLE_ULOGE = 4 -- s posle promene uloge dok server ne upiše stanje (poklon, jele u šumi)
K.KVACICA = 0.9 -- s koliko stoji kvačica kad je korak gotov
K.GOTOVO = 9 -- s koliko stoji poslednja kartica

-- Ključevi u profil.tutorijal
K.POKLON = "Tut_Poklon" -- dobio prvu jelu (nov igrač, tutorijal traje)
K.RUNDA = "Tut_Runda" -- odigrao prvu rundu kao tragač
K.CUVAR = "Tut_Cuvar" -- bio Listener bar jednom
K.KRAJ = "Tut_Kraj" -- tutorijal gotov ili preskočen
K.PRVO_OTVARANJE = "Otvaranje_Prvo" -- piše Otvaranje

export type Tekst = { naslov: string, opis: string }
K.TEKST = table.freeze({
	Otvori = { naslov = "Open your first tree", opis = "Follow the arrow. {otvori}" },
	Powerup = { naslov = "Pick a powerup", opis = "It waits on the shelf in your cabin." },
	Glasaj = { naslov = "Vote for the woods", opis = "The night falls where most vote." },
	Cekaj = { naslov = "Get ready", opis = "The night starts when the clock hits zero." },
	CekaNoc = { naslov = "A night is on", opis = "You join the next one." },
	Nadji = { naslov = "Find a cursed tree", opis = "Follow the arrow. They glow." },
	Izvadi = { naslov = "Pull it out", opis = "{drzi}" },
	Novcici = { naslov = "Grab the coins", opis = "Follow the arrow. Run through them." },
	Zasto = { naslov = "Coins buy skins", opis = "Spend them in your cabin. They also make your trees grow faster." },
	Cucni = { naslov = "Crouch to stay quiet", opis = "{cucni} Running is loud." },
	Prezivi = { naslov = "Stay alive until dawn", opis = "You can carry 3 trees. Stay quiet." },
	Spoji = { naslov = "Merge 2 trees", opis = "Put a pair on an empty stump. More stars, stronger powerups." },
	Gotovo = { naslov = "You know the woods now", opis = "You got 20 coins. Save them up to buy skins in your cabin!" },
	CuvarSlusaj = { naslov = "Stand still and listen", opis = "You hear farther when you don't move." },
	CuvarTalasi = { naslov = "Rings are sounds", opis = "Louder hiders make bigger rings." },
	CuvarZgrabi = { naslov = "Grab them up close", opis = "{zgrabi} If you miss, you freeze for 2 seconds." },
}) :: { [string]: Tekst }

type Uredjaj = "Tastatura" | "Dodir" | "Gamepad"
K.TASTERI = table.freeze({
	Tastatura = { otvori = "Press E.", drzi = "Hold E for 3 seconds.", cucni = "Press C.", zgrabi = "Click or press E." },
	Dodir = { otvori = "Tap Open.", drzi = "Hold the button for 3 seconds.", cucni = "Tap Crouch.", zgrabi = "Tap Grab." },
	Gamepad = { otvori = "Press X.", drzi = "Hold X for 3 seconds.", cucni = "Press the right stick.", zgrabi = "Pull the right trigger." },
}) :: { [Uredjaj]: { [string]: string } }

return table.freeze(K)
