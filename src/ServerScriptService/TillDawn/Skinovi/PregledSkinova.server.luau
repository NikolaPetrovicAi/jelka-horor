--!strict
--[[
	PREGLED SKINOVA — server  (Script u ServerScriptService.TillDawn.Skinovi) — SAMO U STUDIJU

	Klijentski panel "All skins" prikazuje 3D modele skinova, a klijent ne vidi ServerStorage.
	Ova skripta pri pokretanju potraži model svakog skina iz KonfigSkinova (po imenu = id skina,
	bilo gde ispod ServerStorage.TillDawn.Skinovi) i kopiju stavi u
	ReplicatedStorage.TillDawn.Skinovi.PregledModeli (pravi se samo dok traje Play u Studiju).
	Modeli koji su već u ReplicatedStorage.TillDawn.Skinovi se ne kopiraju (klijent ih sam nađe).
]]

local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local folder = RS:WaitForChild("TillDawn"):WaitForChild("Skinovi")
local K = require(folder:WaitForChild("KonfigSkinova"))

local pregled = Instance.new("Folder")
pregled.Name = "PregledModeli"

local function nadji(koren: Instance?, id: string): Instance?
	if not koren then
		return nil
	end
	for _, d in koren:GetDescendants() do
		if d.Name == id and (d:IsA("Model") or d:IsA("BasePart") or d:IsA("Accessory")) then
			return d
		end
	end
	return nil
end

local td = ServerStorage:FindFirstChild("TillDawn")
local izvor = td and td:FindFirstChild("Skinovi")
local nadjeno = 0
local vecTu = 0 -- npr. otisci koje Skinovi.server već kopira u ReplicatedStorage.TillDawn.Skinovi.Otisci
for _, skin in K.SKINOVI do
	local prikaz = nadji(izvor, "Prikaz_" .. skin.id) -- otisci: poseban model za prikaz
	if not prikaz and nadji(folder, skin.id) then
		vecTu += 1
	else
		local m = prikaz or nadji(izvor, skin.id)
		if m then
			local ok, kopija = pcall(function()
				return m:Clone()
			end)
			if ok and kopija then
				kopija.Name = skin.id
				kopija.Parent = pregled
				nadjeno += 1
			end
		end
	end
end
pregled.Parent = folder
print(("[Skinovi] pregled: %d modela u igri (%d kopirano iz ServerStorage, %d već u ReplicatedStorage)"):format(nadjeno + vecTu, nadjeno, vecTu))
