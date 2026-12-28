--!strict
--[[
	PROBA TUTORIJALA  (LocalScript "Proba" u StarterPlayerScripts.TillDawn.Tutorijal) — PRIVREMENO

	Dugme desno "Test tutorial" (Nikola 28.12.): igraš kao nov igrač, sa praznim profilom koji se ne čuva.
	"Stop test" vraća tvoj pravi profil. Vide ga samo Studio i vlasnik igre (SmeProbu), i samo na placu.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local LP = Players.LocalPlayer
if not require(TD:WaitForChild("Tutorijal"):WaitForChild("SmeProbu"))(LP) then
	return
end
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local rProba = Remotes.dogadjaj("Tutorijal_Proba")

local gui = Stil.napravi("ScreenGui", { Name = "TillDawn_TutorijalProba", ResetOnSpawn = false, DisplayOrder = 9 }, LP:WaitForChild("PlayerGui")) :: ScreenGui
local d = Stil.dugmePloca("pl_koza", 38, {
	Name = "Proba",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.35, 0),
	Size = UDim2.fromOffset(136, 38),
}, "", 18, gui, function()
	rProba:FireServer(LP:GetAttribute("TD_TutProba") ~= true)
end)
Stil.dodajSkalu(d)

local function osvezi()
	local traje = LP:GetAttribute("TD_TutProba") == true
	Stil.natpisDugmeta(d).Text = if traje then "Stop test" else "Test tutorial"
	Stil.obuci(d, if traje then "pl_crvena" else "pl_koza", 38)
	d.Visible = (LP:GetAttribute("TD_Uloga") or "Plac") == "Plac" and LP:GetAttribute("TD_Otvara") ~= true
end
LP:GetAttributeChangedSignal("TD_TutProba"):Connect(osvezi)
LP:GetAttributeChangedSignal("TD_Uloga"):Connect(osvezi)
LP:GetAttributeChangedSignal("TD_Otvara"):Connect(osvezi)
osvezi()
