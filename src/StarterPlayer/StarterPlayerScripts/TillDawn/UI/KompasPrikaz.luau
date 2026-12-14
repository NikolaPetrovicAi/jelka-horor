--!strict
--[[
	KOMPAS PRIKAZ  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — smer čuvara

	Remote "Cuvar_Smer" (cuvar, ugaoStepeni?) stiže od T10/T11 (nepouzdan, više puta u sekundi).
	ugaoStepeni je SVETSKI ugao (vidi ReplicatedStorage.TillDawn.UI.Kompas); ovde se okreće prema kameri.
	Na elipsi oko sredine ekrana stoji strelica (chevron) koja pokazuje ka čuvaru, sa imenom i
	"behind you" / "to your left"... Nil ugao = sakrij. Bez nove poruke 3 s = polako nestaje.
	Mild: nema crvenih fleševa ni treskanja ekrana, samo spor puls.
]]

local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kompas = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("Kompas"))
local Stil = require(script.Parent:WaitForChild("Stil"))

local M = {}

local ISTEK = 3 -- s bez vesti -> nestaje
local ZAGLADI = 10 -- brzina praćenja ugla

local cuvarIme: string? = nil
local svetski: number? = nil
local zadnjaVest = -math.huge

function M.postavi(cuvar: string?, ugao: number?)
	if type(cuvar) ~= "string" or type(ugao) ~= "number" or ugao ~= ugao then
		svetski = nil
		return
	end
	cuvarIme = string.sub(cuvar, 1, 40)
	svetski = Kompas.normalizuj360(ugao)
	zadnjaVest = os.clock()
end

function M.pokreni(gui: ScreenGui)
	local sloj = Stil.napravi("Frame", {
		Name = "KompasCuvara",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, gui) :: Frame

	local znak = Stil.napravi("CanvasGroup", {
		Name = "Znak",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(150, 96),
		GroupTransparency = 1,
	}, sloj) :: CanvasGroup
	Stil.dodajSkalu(znak)

	-- strelica: chevron od dve trake, okreće se ka čuvaru
	local strelica = Stil.napravi("Frame", {
		Name = "Strelica",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(75, 30),
		Size = UDim2.fromOffset(44, 44),
		BackgroundTransparency = 1,
	}, znak) :: Frame
	for _, strana in { -1, 1 } do
		local traka = Stil.napravi("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(22 + strana * 8, 24),
			Size = UDim2.fromOffset(6, 26),
			Rotation = -strana * 40, -- "^": vrhovi se sastaju u sredini
			BackgroundColor3 = Stil.BOJE.opasnost,
			BorderSizePixel = 0,
		}, strelica)
		Stil.uglovi(traka, UDim.new(1, 0))
	end
	local ime = Stil.tekst({
		Name = "Ime",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 20),
		FontFace = Stil.FONT_NASLOV,
		TextSize = 19,
		TextColor3 = Stil.BOJE.tekst,
		TextStrokeTransparency = 0.4,
		Text = "",
	}, znak)
	local opis = Stil.tekst({
		Name = "Opis",
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 14,
		TextColor3 = Stil.BOJE.tekstSlab,
		TextStrokeTransparency = 0.5,
		Text = "",
	}, znak)

	local prikazan: number? = nil -- ugao na ekranu (zaglađen)
	local vidljivost = 0

	RunService.RenderStepped:Connect(function(dt)
		local kamera = workspace.CurrentCamera
		local aktivan = svetski ~= nil and (os.clock() - zadnjaVest) < ISTEK
		vidljivost = math.clamp(vidljivost + (if aktivan then dt * 3 else -dt * 1.5), 0, 1)
		if vidljivost <= 0 then
			znak.GroupTransparency = 1
			prikazan = nil
			return
		end
		if aktivan and kamera and svetski then
			local look = kamera.CFrame.LookVector
			local cilj = Kompas.naEkranu(svetski, look.X, look.Z)
			if prikazan == nil then
				prikazan = cilj
			else
				local razlika = Kompas.normalizuj180(cilj - (prikazan :: number))
				prikazan = Kompas.normalizuj180((prikazan :: number) + razlika * math.min(1, dt * ZAGLADI))
			end
		end
		local a = prikazan or 0
		local vel = sloj.AbsoluteSize
		local rx, ry = vel.X * 0.40, vel.Y * 0.34
		local rad = math.rad(a)
		znak.Position = UDim2.new(0.5, math.sin(rad) * rx, 0.5, -math.cos(rad) * ry)
		strelica.Rotation = a
		ime.Text = cuvarIme or ""
		opis.Text = Kompas.opisSmera(a)
		local puls = 0.15 + 0.15 * math.sin(os.clock() * 2.2)
		znak.GroupTransparency = 1 - vidljivost * (0.85 - puls)
	end)
end

return M
