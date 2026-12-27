--!strict
--[[
	MARKERI MAPE  (Script u ServerScriptService)

	Radni natpisi iz blokauta ("Kamion u ledu", "Koliba", "Groblje"...) su samo za editor.
	U igri ih nema: igrač ne sme da ih vidi (i na srpskom su). U Studiju, u Edit-u, ostaju.
]]

local markeri = workspace:WaitForChild("Mapa"):FindFirstChild("Blokaut")
markeri = markeri and markeri:FindFirstChild("Markeri")
if markeri then
	for _, d in markeri:GetDescendants() do
		if d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
end
