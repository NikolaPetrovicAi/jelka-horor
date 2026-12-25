--!strict
--[[
	HVATANJE  (ModuleScript u StarterPlayerScripts.TillDawn.UI)

	Remote "Hvatanje" (cuvar) od T10: Mild hvatanje = mirno zatamnjenje ekrana (bez jump scare-a,
	bez krvi, bez treskanja), kratka rečenica, pa se ekran polako vrati (igrač je već u bazi; to radi server).
	Zvuk hvatanja pušta T10/T12; ovde je samo slika.
	Dok traje, atribut igrača TD_Uhvacen (T10) može da produži zatamnjenje.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Stil = require(script.Parent:WaitForChild("Stil"))

local LP = Players.LocalPlayer

local M = {}

local ZATAMNI = 0.8
local DRZI = 2.6
local VRATI = 1.6

local crno: Frame? = nil
local natpis: Stil.VelikiNatpis? = nil
local brojac = 0
local nosioDo = -math.huge -- kad je poslednji put nosio jelu (T5 ispusti jelu PRE remote-a Hvatanje)

local function skoroNosio(): boolean
	return LP:GetAttribute("TD_Nosi") ~= nil or os.clock() - nosioDo < 2
end

function M.prikazi(cuvar: any)
	local c, n = crno, natpis
	if not c or not n then
		return
	end
	local ime = if type(cuvar) == "string" and cuvar ~= "" then string.sub(cuvar, 1, 40) else "Something"
	brojac += 1
	local moj = brojac
	n.postavi(
		ime .. " found you",
		if skoroNosio() then "You wake up back at camp. The fir is gone." else "You wake up back at camp.",
		Color3.fromRGB(255, 122, 100)
	)
	n.papir.ImageTransparency = 1
	local opis = n.papir:FindFirstChildOfClass("TextLabel") :: TextLabel
	opis.TextTransparency = 1
	c.Visible = true
	local info = TweenInfo.new(ZATAMNI, Enum.EasingStyle.Sine)
	TweenService:Create(c, info, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(n.okvir, TweenInfo.new(ZATAMNI * 1.5), { GroupTransparency = 0 }):Play()
	task.delay(ZATAMNI + 0.6, function()
		if moj == brojac then
			TweenService:Create(n.papir, TweenInfo.new(0.8), { ImageTransparency = 0 }):Play()
			TweenService:Create(opis, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		end
	end)
	task.delay(ZATAMNI + DRZI, function()
		-- čekaj da server pusti (TD_Uhvacen), najviše još 4 s
		local cekaj = 0
		while LP:GetAttribute("TD_Uhvacen") == true and cekaj < 4 and moj == brojac do
			cekaj += task.wait(0.1)
		end
		if moj ~= brojac then
			return
		end
		local vrati = TweenInfo.new(VRATI, Enum.EasingStyle.Sine)
		TweenService:Create(c, vrati, { BackgroundTransparency = 1 }):Play()
		local tw = TweenService:Create(n.okvir, vrati, { GroupTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		if moj == brojac then
			c.Visible = false
		end
	end)
end

function M.pokreni(gui: ScreenGui)
	local g = Stil.napravi("ScreenGui", {
		Name = "TillDawn_Hvatanje",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None, -- crno ide preko celog ekrana, i pored izreza na telefonu
		DisplayOrder = 100,
	}, gui.Parent) :: ScreenGui
	local c = Stil.napravi("Frame", {
		BackgroundColor3 = Color3.fromRGB(4, 5, 8),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, g) :: Frame
	local n = Stil.velikiNatpis({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		GroupTransparency = 1,
	}, c)
	Stil.dodajSkalu(n.okvir, Stil.VELIKI_NATPIS)
	crno, natpis = c, n
	LP:GetAttributeChangedSignal("TD_Nosi"):Connect(function()
		if LP:GetAttribute("TD_Nosi") == nil then
			nosioDo = os.clock()
		end
	end)
end

return M
