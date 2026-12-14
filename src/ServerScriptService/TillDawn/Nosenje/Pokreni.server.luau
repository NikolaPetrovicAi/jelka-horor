--[[
	POKRENI  (Script "Pokreni" u ServerScriptService.TillDawn.Nosenje)

	Samo pokreće temu Nošenje (nit T5). Ime nije "Nosenje" da se ne bi sudarilo sa ModuleScript-om
	istog imena u istom folderu (WaitForChild bi mogao da vrati ovu skriptu).
]]

require(script.Parent:WaitForChild("Nosenje")).pokreni()
