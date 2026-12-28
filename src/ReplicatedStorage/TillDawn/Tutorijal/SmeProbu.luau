--!strict
--[[
	SME PROBU  (ModuleScript "SmeProbu" u ReplicatedStorage.TillDawn.Tutorijal)

	Ko vidi dugme "Test tutorial" i sme da ga koristi: samo Studio i vlasnik igre (Nikola 28.12., privremeno).
	Pre izlaska igre: PROBA_DUGME = false u KonfigTutorijala.

	  SmeProbu(igrac) -> boolean
]]

local RunService = game:GetService("RunService")
local K = require(script.Parent:WaitForChild("KonfigTutorijala"))

return function(igrac: Player): boolean
	return K.PROBA_DUGME
		and (RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and igrac.UserId == game.CreatorId))
end
