--!strict
--[[
	KONFIG RANCA  (ModuleScript "KonfigRanca" u ReplicatedStorage.TillDawn.Ranac) — klijent i server

	Koliko jela igrač iznese iz runde i šta dobije na kraju. Veličina ranca (30) je u Osnova.KonfigProfila.
]]

local K = {}

K.PO_RUNDI = 3 -- tragač najviše izvadi po rundi (neparan broj je namerno)
-- Uhvaćen tragač zadržava najviše ovoliko jela iz te runde (one koje je prve izvadio).
-- Nikola 19.12. (kasnija odluka): zadržava sve što je imao, zato je isto kao PO_RUNDI. Ranija odluka je bila 1.
K.UHVACEN_ZADRZI = 3
K.CUVAR_JELA = 3 -- čuvar posle runde dobije toliko jela
K.CUVAR_NIVO = 2 -- već spojene

return table.freeze(K)
