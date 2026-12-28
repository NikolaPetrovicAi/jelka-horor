--!strict
--[[
	TILL DAWN UI  (LocalScript "Pokreni" u StarterPlayerScripts.TillDawn.UI) — nit T8

	Pravi ScreenGui "TillDawn_UI" i pokreće delove:
	  Hud           pare + "+$/s" (gore levo), "Night falls in 1:23" / "Dawn in" + broj noći (gore sredina)
	  Kolekcija     dugme "Collection" + prozor sa 22 vrste (sakriveno, KonfigPrikaza.KOLEKCIJA)
	  Poruke        poruke servera (remote "Poruka") i lokalne (UIDogadjaji.Poruka)
	  KompasPrikaz  strelica ka čuvaru (remote "Cuvar_Smer")
	  Dugmad        Grab / Crouch / Lantern (telefon, E/C/F, gamepad X/B/Y) -> UIDogadjaji
	  KeepSell      prozor Keep / Sell (remote "Plac_PitajOdluku" -> "Plac_Odluka")
	  Hvatanje      mirno zatamnjenje kad čuvar uhvati (remote "Hvatanje")
	  Demo          samo u Studiju: dugme "UI demo" sa lažnim podacima (sakriveno, KonfigPrikaza.UI_DEMO)
	Remote-ovi se vezuju u pozadini (UI se pojavi i ako server još nije napravio Remotes).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Prikaz = require(TD:WaitForChild("UI"):WaitForChild("KonfigPrikaza"))

local Stil = require(script.Parent:WaitForChild("Stil"))
local Stanje = require(script.Parent:WaitForChild("Stanje"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Kolekcija = require(script.Parent:WaitForChild("Kolekcija"))
local Poruke = require(script.Parent:WaitForChild("Poruke"))
local KompasPrikaz = require(script.Parent:WaitForChild("KompasPrikaz"))
local Dugmad = require(script.Parent:WaitForChild("Dugmad"))
local KeepSell = require(script.Parent:WaitForChild("KeepSell"))
local Hvatanje = require(script.Parent:WaitForChild("Hvatanje"))
local Demo = require(script.Parent:WaitForChild("Demo"))

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_UI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 10,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PlayerGui) :: ScreenGui
local guiDugmad = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Dugmad",
	ResetOnSpawn = false,
	IgnoreGuiInset = true, -- pikseli kao kod Roblox TouchGui (JumpButton)
	DisplayOrder = 6,
}, PlayerGui) :: ScreenGui

------------------------------------------------------------------ klijent -> server (samo zahtevi; server odlučuje)
local odluka: RemoteEvent? = nil
task.spawn(function()
	odluka = Remotes.dogadjaj("Plac_Odluka")
end)
KeepSell.posalji = function(uid: string, izbor: string)
	if odluka then
		odluka:FireServer(uid, izbor)
	end
end

Stanje.pokreni()
Hud.pokreni(gui)
Poruke.pokreni(gui, Hud.sredina)
KompasPrikaz.pokreni(gui)
if Prikaz.KOLEKCIJA then
	Kolekcija.pokreni(gui, Hud.levo)
end
Dugmad.pokreni(gui, guiDugmad)
KeepSell.pokreni(gui)
Hvatanje.pokreni(gui)
if Prikaz.UI_DEMO then
	Demo.pokreni(gui)
end

UIDogadjaji.Poruka:Connect(function(tekst: any, vrsta: any, trajanje: any)
	Poruke.prikazi(tekst, vrsta, trajanje)
end)

------------------------------------------------------------------ remote-ovi (server -> klijent)
local function vezi(ime: string, fn: (...any) -> ())
	task.spawn(function()
		local r = Remotes.dohvati(ime)
		if r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent") then
			(r :: any).OnClientEvent:Connect(fn)
		end
	end)
end

vezi("Poruka", function(tekst, vrsta, trajanje)
	Poruke.prikazi(tekst, vrsta, trajanje)
end)
vezi("Cuvar_Smer", function(cuvar, ugao)
	KompasPrikaz.postavi(cuvar, ugao)
end)
vezi("Hvatanje", function(cuvar)
	Kolekcija.zatvori()
	Hvatanje.prikazi(cuvar)
end)
vezi("Plac_PitajOdluku", function(uid, vrstaId, cuvar, rok)
	Kolekcija.zatvori()
	KeepSell.pitaj(uid, vrstaId, cuvar, rok)
end)
