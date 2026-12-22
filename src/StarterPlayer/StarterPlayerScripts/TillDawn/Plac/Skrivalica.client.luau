--!strict
--[[
	PLAC SKRIVALICA  (LocalScript "Skrivalica" u StarterPlayerScripts.TillDawn.Plac)

	Pokreće PlacSvet (jele, tajmeri i dugmad na placu) i PlacProzori, i dodaje dugmad "Grove" i "Cabin" u levu kolonu.
	Dugmad se vide van runde.
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local ProfilKlijent = require(TD:WaitForChild("Osnova"):WaitForChild("ProfilKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Stil = require(UI:WaitForChild("Stil"))
local Hud = require(UI:WaitForChild("Hud"))
local PlacSvet = require(script.Parent:WaitForChild("PlacSvet"))
local Prozori = require(script.Parent:WaitForChild("PlacProzori"))

PlacSvet.pokreni({
	mesto = function(n: number)
		local p = ProfilKlijent.pregled()
		if p and p.mesta[tostring(n)] then
			Prozori.uzmi(n)
		else
			Prozori.gaj(n)
		end
	end,
	skinovi = function()
		Prozori.koliba("Skinovi")
	end,
	powerupi = function()
		Prozori.koliba("Powerupi")
	end,
	bina = function()
		UIDogadjaji.TraziProzor:Fire("Otvaranje")
	end,
	drug = Prozori.drug,
})

while not Hud.levo do
	task.wait(0.2)
end
local function dugme(red: number, tekst: string, fn: () -> ()): TextButton
	local d = Stil.dugme({
		LayoutOrder = red,
		Size = UDim2.fromOffset(150, 40),
		TextSize = 17,
		Text = tekst,
	}, Hud.levo)
	d.Activated:Connect(function()
		fn()
	end)
	return d
end
local gaj = dugme(4, "Grove", function()
	Prozori.gaj(nil)
end)
local koliba = dugme(5, "Cabin", function()
	Prozori.koliba("Powerupi")
end)

while true do
	local vidi = not RK.uRundi()
	gaj.Visible = vidi
	koliba.Visible = vidi
	local n = Prozori.gotovih()
	gaj.Text = if n > 0 then ("Grove (%d ready)"):format(n) else "Grove"
	gaj.TextColor3 = if n > 0 then Stil.BOJE.keep else Stil.BOJE.tekst
	task.wait(0.5)
end
