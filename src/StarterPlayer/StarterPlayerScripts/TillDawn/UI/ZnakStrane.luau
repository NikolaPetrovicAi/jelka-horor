--!strict
--[[
	ZNAK STRANE  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.UI)

	Za koga je powerup (Nikola 2.1.2027: mora odmah da se vidi, i kad se bira, i kad se spaja, i kad se jela otvara).
	Izgled "Mraz i crne suze" (Nikola izabrao 2.1.2027): Hider = plava pločica, gore grana jele sa ledenicama i kuglicama;
	Listener = crvena pločica niz koju cure crne suze. Isto svuda; boje i reči samo ovde.

	  Znak.ime(strana) -> string                       strana kao u KonfigPowerupa: "Tragac" | "Cuvar"
	  Znak.powerup(strana, slika, mere, roditelj, z?)  mala pločica i na njoj slika powerupa
	  Znak.kartica(strana) -> string                   ime slike za veliku karticu (236x262) u kolibi
	  Znak.rec(strana, mere, velicina, roditelj, naPapiru?, osobine?)   "Hider" / "Listener" u svojoj boji
	  Znak.krug(strana, mere, roditelj, z?)            lice te strane (tabovi, natpis)
	  Znak.natpis(strana, visina, roditelj, z?)        lice + velika reč, u sredini roditelja (otvaranje jele)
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
	local plocica = Stil.slika("plocica_" .. strana, m, roditelj, { ScaleType = Enum.ScaleType.Fit, ZIndex = red })
	Stil.napravi("ImageLabel", {
		Name = "Slika",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.575),
		Size = UDim2.fromScale(0.74, 0.74),
		ScaleType = Enum.ScaleType.Fit,
		Image = slika,
		ZIndex = red + 1,
	}, plocica)
	return plocica
end

function M.kartica(strana: string): string
	return "karta_" .. strana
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
	M.krug(strana, { visina * 0.08, visina * 0.08, visina * 0.84, visina * 0.84 }, f, red + 1)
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

return table.freeze(M)
