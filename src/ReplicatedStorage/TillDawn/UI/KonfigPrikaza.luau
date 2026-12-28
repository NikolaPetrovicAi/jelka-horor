--!strict
--[[
	KONFIG PRIKAZA  (ModuleScript "KonfigPrikaza" u ReplicatedStorage.TillDawn.UI)

	Šta se vidi na ekranu. Sakriveno NIJE obrisano: stavi true i vraća se (Nikola 23.12.).
]]

return table.freeze({
	PODESAVANJE_HODA = false, -- BiracHoda: klizači hoda desno (samo Studio, F8)
	PODESAVANJE_KAMERE = false, -- "Tuning" panel (F7) i redovi "View Bobbing" / "Camera Effects" u Settings
	KOLEKCIJA = false, -- dugme "Collection" (stare 22 vrste jela)
	UI_DEMO = false, -- dugme "UI demo" sa lažnim podacima (Nikola 28.12.: skloni)
	FPS = true, -- sitan broj FPS-a dole levo
	BRZINA = false, -- sitno dugme "Speed" dole levo: meri šta usporava telefon (samo Studio i vlasnik igre)
	PREGLED_SKINOVA = false, -- dugme "All skins" (samo Studio; Nikola 28.12.: skloni)
	PROBA_JELA = false, -- dugme "Test trees" (samo Studio; Nikola 28.12.: skloni)
})
