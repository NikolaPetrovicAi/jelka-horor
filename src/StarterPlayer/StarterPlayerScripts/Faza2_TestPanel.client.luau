-- Faza 2: test panel za telefon. Prikazuje FPS, memoriju i ping,
-- menja nacin svetla (A/B) i teleportuje na test komad. Brise se posle Faze 2.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local RS = game:GetService("ReplicatedStorage")
local S = require(RS:WaitForChild("Faza2_SvetloPodesavanja"))
local plr = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "Faza2_TestPanel"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(230, 150)
frame.Position = UDim2.new(0, 10, 0, 60)
frame.BackgroundColor3 = Color3.new(0, 0, 0)
frame.BackgroundTransparency = 0.35
frame.Parent = gui

local info = Instance.new("TextLabel")
info.Size = UDim2.new(1, -10, 0, 70)
info.Position = UDim2.fromOffset(5, 4)
info.BackgroundTransparency = 1
info.TextColor3 = Color3.new(1, 1, 1)
info.Font = Enum.Font.GothamBold
info.TextSize = 15
info.TextXAlignment = Enum.TextXAlignment.Left
info.TextYAlignment = Enum.TextYAlignment.Top
info.Text = "..."
info.Parent = frame

local function dugme(tekst, y)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -10, 0, 32)
	b.Position = UDim2.fromOffset(5, y)
	b.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.Text = tekst
	b.Parent = frame
	return b
end

local bTele = dugme("Idi na test komad", 76)
frame.Size = UDim2.fromOffset(230, 114)

local var = "A" -- Nikola izabrao A (2026-12-02); B dugme uklonjeno

bTele.Activated:Connect(function()
	local ch = plr.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.CFrame = CFrame.new(0, 12, -330) * CFrame.Angles(0, 0, 0)
	end
end)

gui.Parent = plr:WaitForChild("PlayerGui")

-- FPS: prosek u poslednjoj sekundi, plus najgori frejm
local frames, acc, worst = 0, 0, 0
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	acc += dt
	if dt > worst then worst = dt end
	if acc >= 1 then
		local fps = frames / acc
		local mem = Stats:GetTotalMemoryUsageMb()
		local ping = math.floor(plr:GetNetworkPing() * 1000)
		info.Text = string.format("FPS: %d  (najsporiji %d ms)\nMemorija: %d MB\nPing: %d ms   Svetlo: %s", math.floor(fps + 0.5), math.floor(worst * 1000), math.floor(mem), ping, var)
		frames, acc, worst = 0, 0, 0
	end
end)
