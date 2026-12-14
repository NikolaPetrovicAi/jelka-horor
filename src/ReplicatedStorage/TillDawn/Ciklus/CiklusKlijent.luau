--!strict
--[[
	CIKLUS KLIJENT  (ModuleScript "CiklusKlijent" u ReplicatedStorage.TillDawn.Ciklus) – nit T4

	Tajmer dana i noći za UI (T8) i ostale klijent skripte. Samo čita atribute koje piše server
	(ReplicatedStorage.TillDawn: Faza, FazaKraj, BrojNoci); nema remote-a.

	local CK = require(ReplicatedStorage.TillDawn.Ciklus.CiklusKlijent)
	CK.faza() -> "Dan" | "Noc"       CK.jeDan() -> boolean
	CK.preostalo() -> sekundi         CK.brojNoci() -> number
	CK.tekstTajmera() -> "Night falls in 1:35" / "Dawn in 4:12"  (engleski, za UI)
	CK.formatVreme(95) -> "1:35"
	CK.Promenjena:Connect(function(faza, brojNoci) end)  -- kad server promeni fazu
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TD = ReplicatedStorage:WaitForChild("TillDawn")
local Signal = require(TD:WaitForChild("Osnova"):WaitForChild("Signal"))
local Logika = require(script.Parent:WaitForChild("CiklusLogika"))

local CK = {}

CK.Promenjena = Signal.novi()
CK.formatVreme = Logika.formatVreme

function CK.faza(): Logika.Faza
	return if TD:GetAttribute("Faza") == "Noc" then "Noc" else "Dan"
end

function CK.jeDan(): boolean
	return CK.faza() == "Dan"
end

function CK.preostalo(): number
	local kraj = TD:GetAttribute("FazaKraj")
	if type(kraj) ~= "number" or kraj <= 0 then
		return 0
	end
	return math.max(0, kraj - workspace:GetServerTimeNow())
end

function CK.brojNoci(): number
	local n = TD:GetAttribute("BrojNoci")
	return if type(n) == "number" then n else 0
end

function CK.tekstTajmera(): string
	local vreme = Logika.formatVreme(CK.preostalo())
	return if CK.jeDan() then "Night falls in " .. vreme else "Dawn in " .. vreme
end

TD:GetAttributeChangedSignal("Faza"):Connect(function()
	CK.Promenjena:Fire(CK.faza(), CK.brojNoci())
end)

return CK
