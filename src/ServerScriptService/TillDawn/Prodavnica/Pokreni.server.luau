-- Samo pokreće modul Prodavnica (kupovina za Robux).
require(script.Parent:WaitForChild("Prodavnica")).pokreni()

-- Kartica VIP prikazuje pravi fenjer u 3D, a klijent ne vidi ServerStorage: kopija ide u ReplicatedStorage.
local td = game:GetService("ServerStorage"):FindFirstChild("TillDawn")
local nosenje = td and td:FindFirstChild("Nosenje")
local fenjer = nosenje and nosenje:FindFirstChild("Fenjer")
if fenjer and fenjer:IsA("Model") then
	local k = fenjer:Clone()
	k.Name = "FenjerPrikaz"
	for _, d in k:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	k.Parent = game:GetService("ReplicatedStorage"):WaitForChild("TillDawn"):WaitForChild("Prodavnica")
end
