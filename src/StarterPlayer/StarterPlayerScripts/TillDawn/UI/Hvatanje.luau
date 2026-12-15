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
local tekst: TextLabel? = nil
local tekst2: TextLabel? = nil
local brojac = 0
local nosioDo = -math.huge -- kad je poslednji put nosio jelu (T5 ispusti jelu PRE remote-a Hvatanje)

local function skoroNosio(): boolean
	return LP:GetAttribute("TD_Nosi") ~= nil or os.clock() - nosioDo < 2
end

function M.prikazi(cuvar: any)
	local c, t1, t2 = crno, tekst, tekst2
	if not c or not t1 or not t2 then
		return
	end
	local ime = if type(cuvar) == "string" and cuvar ~= "" then string.sub(cuvar, 1, 40) else "Something"
	brojac += 1
	local moj = brojac
	t1.Text = ime .. " found you."
	t2.Text = if skoroNosio() then "You wake up back at camp. The fir is gone." else "You wake up back at camp."
	c.Visible = true
	local info = TweenInfo.new(ZATAMNI, Enum.EasingStyle.Sine)
	TweenService:Create(c, info, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(t1, TweenInfo.new(ZATAMNI * 1.5), { TextTransparency = 0 }):Play()
	task.delay(ZATAMNI + 0.6, function()
		if moj == brojac then
			TweenService:Create(t2, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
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
		TweenService:Create(t1, vrati, { TextTransparency = 1 }):Play()
		local tw = TweenService:Create(t2, vrati, { TextTransparency = 1 })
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
		IgnoreGuiInset = true,
		DisplayOrder = 100,
	}, gui.Parent) :: ScreenGui
	local c = Stil.napravi("Frame", {
		BackgroundColor3 = Color3.fromRGB(4, 5, 8),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, g) :: Frame
	local t1 = Stil.tekst({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -40),
		Size = UDim2.new(0.92, 0, 0, 80),
		FontFace = Stil.FONT_NASLOV,
		TextScaled = true, -- duplo (68), a manje ako ne staje u širinu ekrana
		TextTransparency = 1,
		TextColor3 = Stil.BOJE.tekst,
	}, c)
	local t2 = Stil.tekst({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 34),
		Size = UDim2.new(0.92, 0, 0, 48),
		TextScaled = true, -- duplo (40), a manje ako ne staje
		TextTransparency = 1,
		TextColor3 = Stil.BOJE.tekstSlab,
	}, c)
	local o1 = Stil.napravi("UITextSizeConstraint", {}, t1) :: UITextSizeConstraint
	local o2 = Stil.napravi("UITextSizeConstraint", {}, t2) :: UITextSizeConstraint
	local function velicina()
		local u = Stil.uvecanje()
		o1.MaxTextSize = math.floor(34 * u)
		o2.MaxTextSize = math.floor(20 * u)
		t1.Size = UDim2.new(0.92, 0, 0, math.floor(40 * u))
		t1.Position = UDim2.new(0.5, 0, 0.5, -math.floor(20 * u))
		t2.Size = UDim2.new(0.92, 0, 0, math.floor(24 * u))
		t2.Position = UDim2.new(0.5, 0, 0.5, math.floor(17 * u))
	end
	velicina()
	Stil.Promenjeno:Connect(velicina)
	crno, tekst, tekst2 = c, t1, t2
	LP:GetAttributeChangedSignal("TD_Nosi"):Connect(function()
		if LP:GetAttribute("TD_Nosi") == nil then
			nosioDo = os.clock()
		end
	end)
end

return M
