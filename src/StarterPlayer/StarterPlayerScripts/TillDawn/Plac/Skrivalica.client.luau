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
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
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
	otvori = function(id: string)
		local p = ProfilKlijent.pregled()
		for _, j in if p then p.ranac else {} do
			if j.id == id then
				UIDogadjaji.OtvoriJele:Fire({ j })
				return
			end
		end
	end,
	drug = Prozori.drug,
})

while not Hud.levo do
	task.wait(0.2)
end
SlikeUI.pripremi()
-- Grove: kamen, mahovina i jela; Cabin: brvna, sneg i prozor koji svetli. Broj na pečatu = koliko jela je gotovo.
local function dugme(red: number, slika: string, tekst: string, m: { number }, fn: () -> ()): ImageButton
	local d = Stil.dugmeSlika(slika, { 0, 0, 184, 96 }, "", 1, Hud.levo, fn)
	d.LayoutOrder = red
	Stil.napravi("UIScale", { Scale = 0.86 }, d)
	Stil.slovo(tekst, m, 28, d)
	return d
end
local gaj = dugme(4, "dgrove", "Grove", { 70, 30, 92, 36 }, function()
	Prozori.gaj(nil)
end)
local jela = Stil.napravi("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(12, 2),
	Size = UDim2.fromOffset(62, 82),
}, gaj) :: Frame
SlikeUI.jela(jela, "Sever", "Tragac", 1, Stil.BOJE.zlato)
local znacka = Stil.slika("znacka", { 152, 0, 36, 36 }, gaj, { ZIndex = 5 })
local broj = Stil.slovo("", { 0, 0, 36, 35 }, 18, znacka, { ZIndex = 6 })
local koliba = dugme(5, "dcabin", "Cabin", { 76, 34, 96, 36 }, function()
	Prozori.koliba("Powerupi")
end)

while true do
	local vidi = not RK.uRundi()
	gaj.Visible = vidi
	koliba.Visible = vidi
	local n = Prozori.gotovih()
	znacka.Visible = n > 0
	broj.Text = tostring(n)
	task.wait(0.5)
end
