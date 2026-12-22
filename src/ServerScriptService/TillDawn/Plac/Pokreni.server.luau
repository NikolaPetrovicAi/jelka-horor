--[[
	PLAC  (Script "Pokreni" u ServerScriptService.TillDawn.Plac) — nit T7
	Samo pokreće module Plac (dodela placeva) i Spajanje (spajanje jela, ciljevi, bina). API: docs/API_UGOVOR.md, sekcija T7.
]]

require(script.Parent:WaitForChild("Plac")).pokreni()
require(script.Parent:WaitForChild("Spajanje")).pokreni()
