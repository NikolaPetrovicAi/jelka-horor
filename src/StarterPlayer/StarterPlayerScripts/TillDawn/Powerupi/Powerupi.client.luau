--!strict
--[[
	POWERUPI – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Powerupi)

	Dugme za powerup koji nosim u rundi (Q, L1, dodir) i prijem efekata (crta ih VizEfekti).
	Dugme samo šalje Powerup_Upotrebi(smer kamere); server odlučuje. Stanje čita iz atributa TD_PU*.
	Izgled (tegla iz kolibe) crta PowerupTegla. Papir sa opisom se pokaže sam na početku runde, kad nestane natpis uloge.
	Pritisak na pasivni ili potrošeni powerup ponovo pokaže papir.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

local TD = RS:WaitForChild("TillDawn")
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KE = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigEfekata"))
local L = require(TD:WaitForChild("Powerupi"):WaitForChild("PowerupLogika"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Tegla = require(script.Parent:WaitForChild("PowerupTegla"))
local Viz = require(script.Parent:WaitForChild("VizEfekti"))

local ja = Players.LocalPlayer
local rUpotrebi = Remotes.dogadjaj("Powerup_Upotrebi")

------------------------------------------------------------------ dugme
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Powerup",
	ResetOnSpawn = false,
	DisplayOrder = 7,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
}, ja:WaitForChild("PlayerGui")) :: ScreenGui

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

local PAPIR_POSLE, PAPIR_TRAJE = 7, 7 -- s; natpis uloge (RundaHud) stoji do ~6,8 s
local tegla: Tegla.Tegla
local papirBroj = 0
local function pokaziPapir(posle: number)
	papirBroj += 1
	local moj = papirBroj
	task.delay(posle, function()
		if moj == papirBroj then
			tegla.papir(true)
		end
	end)
	task.delay(posle + PAPIR_TRAJE, function()
		if moj == papirBroj then
			tegla.papir(false)
		end
	end)
end
local function skloniPapir()
	papirBroj += 1
	tegla.papir(false)
end

local function prikaz(p: KP.Powerup): L.Prikaz
	local e = KE.EFEKTI[p.id] or {}
	return L.prikaz({
		id = p.id,
		pasivni = p.pasivni,
		ostalo = broj("TD_PU_Ostalo"),
		do_ = broj("TD_PU_Do"),
		spreman = broj("TD_PU_Spreman"),
	}, sada(), e.traje or 0, e.hladjenje or KE.HLADJENJE, p.id == "LongReach" and ja:GetAttribute("TD_CuvarDomet") ~= nil)
end

local function upotrebi()
	local p = mojPowerup()
	local kam = workspace.CurrentCamera
	if not p or not gui.Enabled or not kam then
		return
	end
	local v = prikaz(p).vrsta
	if v == "Spreman" or (v == "Traje" and p.id == "Burrow") then
		skloniPapir()
		rUpotrebi:FireServer(kam.CFrame.LookVector)
	elseif v == "Stalno" or v == "Prazno" then
		pokaziPapir(0)
	else
		tegla.odbij()
	end
end
tegla = Tegla.napravi(gui, UIS.TouchEnabled and not UIS.KeyboardEnabled, upotrebi)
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
	return if string.sub(t.Name, 1, 7) == "Gamepad" then "L1" else "Q"
end

local prikazan: string? = nil -- id powerupa koji je u tegli
local function osvezi()
	local p = mojPowerup()
	if (p and p.id) ~= prikazan then
		prikazan = p and p.id
		skloniPapir()
		if p then
			tegla.postavi(p)
			pokaziPapir(PAPIR_POSLE)
		end
	end
	gui.Enabled = p ~= nil and ja:GetAttribute("TD_Stanje") ~= "Pao" and ja:GetAttribute("TD_Stanje") ~= "Ispao"
	if p and gui.Enabled then
		tegla.crtaj(prikaz(p), broj("TD_PU_Ostalo"), taster())
	end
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
