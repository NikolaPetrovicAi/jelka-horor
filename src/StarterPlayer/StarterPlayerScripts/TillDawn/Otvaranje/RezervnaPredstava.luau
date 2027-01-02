--!strict
--[[
	REZERVNA PREDSTAVA  (ModuleScript u StarterPlayerScripts.TillDawn.Otvaranje)

	Prosta karta nagrade sa istim API-jem kao OtvaranjeFX. Koristi se samo dok OtvaranjeFX ne postoji
	ili ako u njemu pukne greška: igrač uvek vidi šta je dobio.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Signal = require(TD:WaitForChild("Osnova"):WaitForChild("Signal"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Znak = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ZnakStrane"))

local M = {}

function M.pusti(_podaci: any): any
	local gui = Stil.napravi("ScreenGui", {
		Name = "TillDawn_OtvaranjeRezerva",
		DisplayOrder = 90,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui
	Stil.napravi("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, gui)

	local p = { Karta = Signal.novi(), Kraj = Signal.novi() }
	local gotovo = false
	local function kraj(razlog: string)
		if gotovo then
			return
		end
		gotovo = true
		gui:Destroy()
		p.Kraj:Fire(razlog)
	end

	function p.postaviNagradu(_: any, n: any)
		task.delay(0.6, function()
			if gotovo then
				return
			end
			local boja = if n.retkost == "Secret" then Color3.fromRGB(205, 195, 230) else KS.BOJA_RETKOSTI[n.retkost]
			local karta = Stil.ploca({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromOffset(300, 200),
				BackgroundTransparency = 0.05,
			}, gui)
			Stil.dodajSkalu(karta, Vector2.new(300, 200))
			local ivica = karta:FindFirstChildOfClass("UIStroke") :: UIStroke
			ivica.Color = boja
			ivica.Thickness = 3
			local function red(y: number, visina: number, velicina: number, tekst: string, b: Color3?, font: Font?)
				Stil.tekst({
					Position = UDim2.fromOffset(14, y),
					Size = UDim2.new(1, -28, 0, visina),
					Text = tekst,
					TextSize = velicina,
					TextColor3 = b or Stil.BOJE.tekst,
					FontFace = font or Stil.FONT,
				}, karta)
			end
			red(14, 22, 16, string.upper(n.retkost) .. (if n.nov then "  ·  NEW" else ""), boja, Stil.FONT_JAK)
			red(42, 44, 32, n.ime, nil, Stil.FONT_NASLOV)
			red(94, 90, 17, n.opis, Stil.BOJE.tekstSlab)
			local x = KP.powerup(n.id)
			if x then
				Znak.plocica(x.strana, 150 - Znak.sirina(x.strana, 30) / 2, 184, 30, karta)
			end
			p.Karta:Fire()
		end)
	end
	function p.otkazi(_: any)
		kraj("Otkazano")
	end
	function p.zatvori(_: any)
		kraj("Zatvoreno")
	end
	return p
end

function M.stub(_centar: Vector3, _retkost: string) end

return M
