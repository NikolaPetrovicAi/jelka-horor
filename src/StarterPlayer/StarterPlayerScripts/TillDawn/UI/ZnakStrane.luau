--!strict
--[[
	ZNAK STRANE  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.UI)

	Za koga je powerup (Nikola 2.1.2027: mora odmah da se vidi, i kad se bira, i kad se spaja, i kad se jela otvara).
	Hider = plavo, lice sa kapom. Listener = crveno, bela glava sa crnim očima. Isti znak svuda; boje i reči samo ovde.

	  Znak.ime(strana) -> string                       strana kao u KonfigPowerupa: "Tragac" | "Cuvar"
	  Znak.krug(strana, mere, roditelj, z?)            samo okrugla sličica (u uglu slike powerupa)
	  Znak.plocica(strana, x, y, visina, roditelj, z?) sličica + reč; x, y = gornji levi ugao
	  Znak.sirina(strana, visina) -> number            koliko je pločica široka
	  Znak.providnost(plocica, t)                      0 = vidi se, 1 = ne vidi se
]]

local Stil = require(script.Parent:WaitForChild("Stil"))

type Izgled = { ime: string, tamna: Color3, svetla: Color3, sirina: number }
local IZGLED: { [string]: Izgled } = {
	Tragac = { ime = "Hider", tamna = Color3.fromRGB(24, 74, 158), svetla = Color3.fromRGB(150, 205, 255), sirina = 3.5 },
	Cuvar = { ime = "Listener", tamna = Color3.fromRGB(142, 20, 26), svetla = Color3.fromRGB(255, 158, 146), sirina = 4.6 },
}

local M = {}

function M.ime(strana: string): string
	return IZGLED[strana].ime
end

function M.krug(strana: string, m: { number }, roditelj: Instance?, z: number?): ImageLabel
	return Stil.slika("znak_" .. strana, m, roditelj, { ScaleType = Enum.ScaleType.Fit, ZIndex = z or 4 })
end

function M.sirina(strana: string, visina: number): number
	return math.floor(IZGLED[strana].sirina * visina + 0.5)
end

function M.plocica(strana: string, x: number, y: number, visina: number, roditelj: Instance?, z: number?): Frame
	local v = IZGLED[strana]
	local sirina = M.sirina(strana, visina)
	local red = z or 4
	local f = Stil.napravi("Frame", {
		Name = "Znak" .. strana,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(sirina, visina),
		BackgroundColor3 = v.tamna,
		BorderSizePixel = 0,
		ZIndex = red,
	}, nil) :: Frame
	Stil.uglovi(f, UDim.new(0.5, 0))
	Stil.ivica(f, v.svetla, math.max(1, visina / 16), 0)
	local o = visina * 0.08
	M.krug(strana, { -o, -o, visina + 2 * o, visina + 2 * o }, f, red + 1)
	Stil.slovo(v.ime, { visina * 1.08, 0, sirina - visina * 1.3, visina }, math.floor(visina * 0.82), f, {
		Name = "Rec",
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = red + 1,
	})
	f.Parent = roditelj
	return f
end

function M.providnost(f: Frame, t: number)
	f.Visible = t < 1
	f.BackgroundTransparency = t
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
