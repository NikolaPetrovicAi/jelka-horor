--!strict
--[[
	FPS PRIKAZ  (LocalScript "FpsPrikaz" u StarterPlayerScripts.TillDawn.UI)

	Sitan broj FPS-a dole levo (KonfigPrikaza.FPS). Zamenio stari Faza2_TestPanel (23.12.).
	Levi Alt oslobodi / zaključa miš u prvom licu, da na PC-u mogu da se kliknu dugmad sa strane.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local Prikaz = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("KonfigPrikaza"))
local Stil = require(script.Parent:WaitForChild("Stil"))

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Fps",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 5,
}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui

local mis = Stil.napravi("TextButton", {
	Name = "SlobodanMis",
	Modal = true,
	Visible = false,
	BackgroundTransparency = 1,
	Text = "",
	Size = UDim2.fromOffset(1, 1),
}, gui) :: TextButton
UIS.InputBegan:Connect(function(ulaz: InputObject, obradjeno: boolean)
	if not obradjeno and ulaz.KeyCode == Enum.KeyCode.LeftAlt then
		mis.Visible = not mis.Visible
	end
end)

if not Prikaz.FPS then
	return
end
local tekst = Stil.tekst({
	Name = "Fps",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 6, 1, -3),
	Size = UDim2.fromOffset(60, 14),
	TextSize = 12,
	TextTransparency = 0.35,
	TextStrokeTransparency = 0.7,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextWrapped = false,
	Text = "",
}, gui)
local kadrova, vreme = 0, 0
RunService.RenderStepped:Connect(function(dt: number)
	kadrova += 1
	vreme += dt
	if vreme >= 1 then
		tekst.Text = ("%d FPS"):format(math.floor(kadrova / vreme + 0.5))
		kadrova, vreme = 0, 0
	end
end)
