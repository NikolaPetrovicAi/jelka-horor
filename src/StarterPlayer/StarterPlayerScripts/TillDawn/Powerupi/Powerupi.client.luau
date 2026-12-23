--!strict
--[[
	POWERUPI – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Powerupi)

	Dugme za powerup koji nosim u rundi (Q, L1, dodir) i prijem efekata (crta ih VizEfekti).
	Dugme samo šalje Powerup_Upotrebi(smer kamere); server odlučuje. Stanje čita iz atributa TD_PU*.
	Izgled je privremeno jednostavan; šareni izgled dolazi sa ostalim interfejsom.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Viz = require(script.Parent:WaitForChild("VizEfekti"))

local ja = Players.LocalPlayer
local rUpotrebi = Remotes.dogadjaj("Powerup_Upotrebi")

------------------------------------------------------------------ dugme
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Powerup",
	ResetOnSpawn = false,
	DisplayOrder = 7,
	Enabled = false,
}, ja:WaitForChild("PlayerGui")) :: ScreenGui

local dugme = Stil.dugme({
	Name = "Upotrebi",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.42, 0),
	Size = UDim2.fromOffset(128, 58),
	Text = "",
	ClipsDescendants = true,
}, gui)
Stil.dodajSkalu(dugme)
local traka = Stil.napravi("Frame", {
	Name = "Traka",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(0, 0, 0, 5),
	BorderSizePixel = 0,
	BackgroundColor3 = Stil.BOJE.fenjer,
}, dugme) :: Frame
local ime = Stil.tekst({ Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 0, 24), TextSize = 17, FontFace = Stil.FONT_JAK }, dugme)
local ispod = Stil.tekst({ Position = UDim2.fromOffset(4, 30), Size = UDim2.new(1, -8, 0, 18), TextSize = 14, TextColor3 = Stil.BOJE.tekstSlab }, dugme)

local function broj(ime_: string): number
	local v = ja:GetAttribute(ime_)
	return if type(v) == "number" then v else 0
end

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function mojPowerup(): KP.Powerup?
	return KP.powerup(ja:GetAttribute("TD_PU"))
end

local function upotrebi()
	local p = mojPowerup()
	local kam = workspace.CurrentCamera
	if p and not p.pasivni and gui.Enabled and kam then
		rUpotrebi:FireServer(kam.CFrame.LookVector)
	end
end
dugme.Activated:Connect(upotrebi)
UIS.InputBegan:Connect(function(ulaz, zauzet)
	if zauzet then
		return
	end
	if ulaz.KeyCode == Enum.KeyCode.Q or ulaz.KeyCode == Enum.KeyCode.ButtonL1 then
		upotrebi()
	end
end)

local function taster(): string
	local t = UIS:GetLastInputType()
	if t == Enum.UserInputType.Touch then
		return ""
	end
	return if string.sub(t.Name, 1, 7) == "Gamepad" then "[L1] " else "[Q] "
end

local pocetak, kraj = 0, 0 -- trenutni efekat, za traku
local function osvezi()
	local p = mojPowerup()
	gui.Enabled = p ~= nil and ja:GetAttribute("TD_Stanje") ~= "Pao" and ja:GetAttribute("TD_Stanje") ~= "Ispao"
	if not p or not gui.Enabled then
		return
	end
	ime.Text = p.ime
	local t = sada()
	local ostalo, do_, spreman = broj("TD_PU_Ostalo"), broj("TD_PU_Do"), broj("TD_PU_Spreman")
	if do_ ~= kraj then
		pocetak, kraj = t, do_
	end
	local moze = false
	if p.pasivni then
		ispod.Text = if ostalo > 0 then "Always on" else "Used up"
	elseif t < do_ then
		ispod.Text = if p.id == "Burrow" then taster() .. "Come up" else "Active"
		moze = p.id == "Burrow"
	elseif ostalo <= 0 then
		ispod.Text = "Used up"
	elseif p.id == "LongReach" and ja:GetAttribute("TD_CuvarDomet") ~= nil then
		ispod.Text = "Next grab"
	elseif t < spreman then
		ispod.Text = ("Ready in %d"):format(math.ceil(spreman - t))
	else
		ispod.Text = ("%sx%d"):format(taster(), ostalo)
		moze = true
	end
	ime.TextTransparency = if moze or t < do_ or (p.pasivni and ostalo > 0) then 0 else 0.5
	traka.Size = UDim2.new(if t < do_ and do_ > pocetak then (do_ - t) / (do_ - pocetak) else 0, 0, 0, 5)
end

------------------------------------------------------------------ efekti
Remotes.dogadjaj("Powerup_Efekat").OnClientEvent:Connect(Viz.primi)
Remotes.nepouzdan("Powerup_Pozicije").OnClientEvent:Connect(Viz.pozicije)
ja:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
	if ja:GetAttribute("TD_Uloga") == "Plac" then
		Viz.ugasi()
	end
end)

while true do
	osvezi()
	local b = Viz.buka()
	if ja:GetAttribute("TD_BukaNajvise") ~= b then
		ja:SetAttribute("TD_BukaNajvise", b) -- merač buke (BukaZnak)
	end
	task.wait(0.1)
end
