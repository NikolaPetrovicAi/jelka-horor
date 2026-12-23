--!strict
-- PROBA ČUVARA (samo Studio): taster L = postani The Listener / vrati se, N = sledeći biom.
-- Isto i klikom na natpis dole desno. Server: ServerScriptService.TillDawn.Cuvar.ProbaStudio.

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

local igrac = Players.LocalPlayer
local Remotes = require(RS:WaitForChild("TillDawn"):WaitForChild("Osnova"):WaitForChild("Remotes"))
local remote = Remotes.dogadjaj("Cuvar_ProbaStudio")

local gui = Instance.new("ScreenGui")
gui.Name = "TillDawn_ProbaCuvara"
gui.DisplayOrder = 50
gui.ResetOnSpawn = false

local dugme = Instance.new("TextButton")
dugme.AnchorPoint = Vector2.new(1, 1) -- dole desno, da ne pokrije sat i "Skip next round"
dugme.Position = UDim2.new(1, -8, 1, -4)
dugme.Size = UDim2.fromOffset(280, 24)
dugme.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
dugme.BackgroundTransparency = 0.25
dugme.BorderSizePixel = 0
dugme.Font = Enum.Font.GothamMedium
dugme.TextSize = 13
dugme.TextColor3 = Color3.fromRGB(225, 232, 245)
dugme.Parent = gui

local function osvezi()
	dugme.Text = if igrac:GetAttribute("TD_Proba") == true
		then "TEST: L = back to camp   |   N = next biome"
		else "TEST: press L to be The Listener"
end
osvezi()
igrac:GetAttributeChangedSignal("TD_Proba"):Connect(osvezi)

dugme.Activated:Connect(function()
	remote:FireServer("Listener")
end)
UIS.InputBegan:Connect(function(ulaz, obradjen)
	if obradjen then
		return -- piše u čet
	end
	if ulaz.KeyCode == Enum.KeyCode.L then
		remote:FireServer("Listener")
	elseif ulaz.KeyCode == Enum.KeyCode.N then
		remote:FireServer("Biom")
	end
end)

gui.Parent = igrac:WaitForChild("PlayerGui")
