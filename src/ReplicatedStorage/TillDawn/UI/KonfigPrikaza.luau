--!strict
--[[
	KONFIG PRIKAZA  (ModuleScript "KonfigPrikaza" u ReplicatedStorage.TillDawn.UI)

	Šta se vidi na ekranu. Sakriveno NIJE obrisano: stavi true i vraća se (Nikola 23.12.).
]]

return table.freeze({
	PODESAVANJE_HODA = false, -- BiracHoda: klizači hoda desno (samo Studio, F8)
	PODESAVANJE_KAMERE = false, -- "Tuning" panel (F7) i redovi "View Bobbing" / "Camera Effects" u Settings
	KOLEKCIJA = false, -- dugme "Collection" (stare 22 vrste jela)
	FPS = true, -- sitan broj FPS-a dole levo
	FONTOVI = true, -- sitno dugme "Aa" dole levo: lista fontova za probu (samo Studio i vlasnik igre)
	BRZINA = true, -- sitno dugme "Speed" dole levo: meri šta usporava telefon (samo Studio i vlasnik igre)
})
