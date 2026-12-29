--!strict
--[[
	KAMERA PO RUNDI  (LocalScript "KameraRunde" u StarterPlayerScripts.TillDawn.Kamera)

	Nikola 29.12.: na trgu (TD_Uloga "Plac") igrač sme i u treće lice, a dok je u rundi
	(Tragac ili Cuvar) mora prvo lice. Posle runde kamera se vraća na daljinu koju je imao pre runde.
]]

local Players = game:GetService("Players")

local RK = require(game:GetService("ReplicatedStorage"):WaitForChild("TillDawn"):WaitForChild("Runda"):WaitForChild("RundaKlijent"))

local LP = Players.LocalPlayer
local PODRAZUMEVANA_DALJINA = 10 -- kad ne znamo daljinu pre runde
local PRVO_LICE = 1.5 -- bliže od ovoga = igrač je i na trgu bio u prvom licu

local zakljucano = false
local daljina = PODRAZUMEVANA_DALJINA

local function osvezi()
	local uRundi = RK.uRundi(LP)
	if uRundi == zakljucano then
		return
	end
	zakljucano = uRundi
	if uRundi then
		local kam = workspace.CurrentCamera
		-- dok predstava (otvaranje jele) drži kameru, daljina nije igračeva
		daljina = if kam and kam.CameraType == Enum.CameraType.Custom
			then (kam.CFrame.Position - kam.Focus.Position).Magnitude
			else PODRAZUMEVANA_DALJINA
		LP.CameraMode = Enum.CameraMode.LockFirstPerson
		return
	end
	LP.CameraMode = Enum.CameraMode.Classic
	if daljina < PRVO_LICE then
		return
	end
	-- Roblox kamera nema "postavi zum": kratko podignut minimum je odgurne unazad
	local stariMin = LP.CameraMinZoomDistance
	LP.CameraMinZoomDistance = math.clamp(daljina, stariMin, LP.CameraMaxZoomDistance)
	task.wait(0.3)
	LP.CameraMinZoomDistance = stariMin
end

LP:GetAttributeChangedSignal("TD_Uloga"):Connect(osvezi)
osvezi()
