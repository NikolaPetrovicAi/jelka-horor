--!strict
--[[
	ZNAK STRANE  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.UI)

	Za koga je powerup (Nikola 2.1.2027: mora odmah da se vidi, i kad se bira, i kad se spaja, i kad se jela otvara).
	Iza slike powerupa stoji medalja: Hider = plav krug, Listener = crvena i nazubljena (drugi oblik, da se vidi i kad je
	slika mala). Isto svuda; boje i reči samo ovde.

	  Znak.ime(strana) -> string                       strana kao u KonfigPowerupa: "Tragac" | "Cuvar"
	  Znak.powerup(strana, slika, mere, roditelj, z?)  medalja i na njoj slika powerupa
	  Znak.rec(strana, mere, velicina, roditelj, naPapiru?, osobine?)   "Hider" / "Listener" u svojoj boji
	  Znak.krug(strana, mere, roditelj, z?)            lice te strane (tabovi, natpis)
	  Znak.natpis(strana, visina, roditelj, z?)        lice + velika reč, u sredini roditelja (otvaranje jele)
	  Znak.traka(strana, slika, ime, opis?, mere, roditelj, z?)  široka kartica: slika i tekst na pozadini te strane
	  Znak.providnost(natpis, t)                       0 = vidi se, 1 = ne vidi se
]]

local Stil = require(script.Parent:WaitForChild("Stil"))

type Izgled = { ime: string, svetla: Color3, naPapiru: Color3, sirina: number }
local IZGLED: { [string]: Izgled } = {
	Tragac = { ime = "Hider", svetla = Color3.fromRGB(159, 210, 255), naPapiru = Color3.fromRGB(22, 76, 168), sirina = 2.75 },
	Cuvar = { ime = "Listener", svetla = Color3.fromRGB(255, 156, 142), naPapiru = Color3.fromRGB(160, 20, 26), sirina = 3.25 },
}

local M = {}

function M.ime(strana: string): string
	return IZGLED[strana].ime
end

function M.krug(strana: string, m: { number }, roditelj: Instance?, z: number?): ImageLabel
	return Stil.slika("znak_" .. strana, m, roditelj, { ScaleType = Enum.ScaleType.Fit, ZIndex = z or 4 })
end

function M.powerup(strana: string, slika: string, m: { number }, roditelj: Instance?, z: number?): ImageLabel
	local red = z or 3
	local medalja = Stil.slika("medalja_" .. strana, m, roditelj, { ScaleType = Enum.ScaleType.Fit, ZIndex = red })
	Stil.napravi("ImageLabel", {
		Name = "Slika",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.49),
		Size = UDim2.fromScale(0.7, 0.7),
		ScaleType = Enum.ScaleType.Fit,
		Image = slika,
		ZIndex = red + 1,
	}, medalja)
	return medalja
end

function M.rec(strana: string, m: { number }, velicina: number, roditelj: Instance?, naPapiru: boolean?, osobine: { [string]: any }?): TextLabel
	local v = IZGLED[strana]
	local o: { [string]: any } = { Name = "Rec", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if naPapiru then v.naPapiru else v.svetla }
	if osobine then
		for k, x in osobine do
			o[k] = x
		end
	end
	local t = Stil.slovo(v.ime, m, velicina, roditelj, o, not naPapiru)
	return if naPapiru then Stil.debelo(t) else t
end

function M.natpis(strana: string, visina: number, roditelj: Instance?, z: number?): Frame
	local red = z or 4
	local f = Stil.napravi("Frame", {
		Name = "Znak" .. strana,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(IZGLED[strana].sirina * visina, visina),
		BackgroundTransparency = 1,
		ZIndex = red,
	}, nil) :: Frame
	Stil.slika("medalja_" .. strana, { 0, 0, visina, visina }, f, { ZIndex = red })
	M.krug(strana, { visina * 0.18, visina * 0.18, visina * 0.64, visina * 0.64 }, f, red + 1)
	local x = visina * 1.15
	M.rec(strana, { x, 0, IZGLED[strana].sirina * visina - x, visina }, math.floor(visina * 0.8), f, false, { ZIndex = red + 1 })
	f.Parent = roditelj
	return f
end

function M.providnost(f: Frame, t: number)
	f.Visible = t < 1
	for _, d in f:GetDescendants() do
		if d:IsA("UIStroke") then
			d.Transparency = t
		elseif d:IsA("ImageLabel") then
			d.ImageTransparency = t
		elseif d:IsA("TextLabel") then
			d.TextTransparency = t
		end
	end
end

-- Pozadina strane ide i iza teksta, ne samo iza slike (Nikola 2.1.2027, ekran za spajanje). Dve slike: 290x112 i uža
-- 214x112; visina je uvek 112, širina bira sliku. opis = nil: ime sme u dva reda.
local BOJA_REC = { Tragac = Color3.fromRGB(198, 240, 158), Cuvar = Color3.fromRGB(255, 172, 158) } :: { [string]: Color3 }
function M.traka(strana: string, slika: string, ime: string, opis: string?, m: { number }, roditelj: Instance?, z: number?): ImageLabel
	local red = z or 3
	local siroka = m[3] >= 250
	local f = Stil.slika((if siroka then "traka_" else "trakica_") .. strana, m, roditelj, { ZIndex = red })
	Stil.slika("Slika", if siroka then { 14, 23, 78, 78 } else { 11, 26, 74, 74 }, f, { Image = slika, ScaleType = Enum.ScaleType.Fit, ZIndex = red + 1 })
	local x = if siroka then 100 else 90
	local sirina = m[3] - x - 12
	local LEVO = { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = red + 1 }
	M.rec(strana, { x, if opis then 21 else 18, sirina, 28 }, if opis or not siroka then 24 else 30, f, false, { ZIndex = red + 1, TextColor3 = BOJA_REC[strana] })
	if opis then
		Stil.stani(Stil.slovo(ime, { x, 45, sirina, 32 }, 31, f, LEVO))
		Stil.stani(Stil.slovo(opis, { x, 75, sirina, 26 }, 25, f, LEVO))
	else
		local t = Stil.slovo(ime, { x, 45, sirina, 58 }, if siroka then 30 else 25, f, LEVO)
		t.TextWrapped = true
		t.TextYAlignment = Enum.TextYAlignment.Top
	end
	return f
end

return table.freeze(M)
