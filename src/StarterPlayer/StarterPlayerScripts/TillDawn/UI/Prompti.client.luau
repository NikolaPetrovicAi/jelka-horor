--!strict
--[[
	PROMPTI  (LocalScript u StarterPlayerScripts.TillDawn.UI) — izgled za "drži E" dugmad u svetu

	Crta svaki ProximityPrompt čiji je Style = Custom (Pull out, Help up, Merge, Open, Skins ...):
	drvena ploča, pločica sa tasterom levo, ime radnje i predmeta, a dole svetlo koje se puni dok držiš.
	Telefon: cela ploča je dugme. Radnju i dalje vodi onaj ko je napravio prompt; ovde je samo slika.
]]

local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

local Stil = require(script.Parent:WaitForChild("Stil"))

local VISINA = 64
local TASTER = 54
local POJAVI = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SKLONI = TweenInfo.new(0.12)

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Prompti",
	ResetOnSpawn = false,
}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui

local function imeTastera(k: Enum.KeyCode): string
	local t = UIS:GetStringForKeyCode(k)
	return if t ~= "" then string.upper(t) else k.Name
end

local function napravi(p: ProximityPrompt, unos: Enum.ProximityPromptInputType): () -> ()
	local veze: { RBXScriptConnection } = {}
	local drzi = p.HoldDuration > 0

	local bb = Stil.napravi("BillboardGui", {
		Name = "Prompt",
		Adornee = p.Parent,
		AlwaysOnTop = true,
		LightInfluence = 0,
		Active = true,
		ResetOnSpawn = false,
	}, nil) :: BillboardGui
	local grupa = Stil.napravi("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
	}, bb) :: CanvasGroup
	local skala = Stil.napravi("UIScale", {}, grupa) :: UIScale

	local ploca = Stil.plocaSlika("pl_koza", VISINA, { Position = UDim2.fromOffset(TASTER / 2, 3) }, grupa)
	local radnja = Stil.slovo("", { 0, 0, 0, 0 }, 24, ploca, { TextXAlignment = Enum.TextXAlignment.Left })
	local predmet = Stil.slovo("", { 0, 0, 0, 0 }, 17, ploca, {
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Stil.BOJE.zlato,
	})
	local taster = Stil.slika("nisa", { 0, 5, TASTER, 60 }, grupa, { ZIndex = 2 })
	if unos == Enum.ProximityPromptInputType.Gamepad then
		Stil.napravi("ImageLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(34, 34),
			Image = UIS:GetImageForKeyCode(p.GamepadKeyCode),
		}, taster)
	else
		local dodir = unos == Enum.ProximityPromptInputType.Touch
		local natpis = if dodir then (if drzi then "Hold" else "Tap") else imeTastera(p.KeyboardKeyCode)
		Stil.slovo(natpis, { 5, 6, TASTER - 10, 46 }, if #natpis > 2 then 19 else 32, taster)
	end
	local punjenje: Frame? = nil

	local function osvezi()
		local ima = p.ObjectText ~= ""
		local slova = math.max(#p.ActionText * 12, #p.ObjectText * 9)
		local sirina = math.clamp(slova + 62, 130, 300) -- ploča
		local cela = sirina + TASTER / 2
		grupa.Size = UDim2.fromOffset(cela, VISINA + 6)
		ploca.Size = UDim2.fromOffset(sirina, VISINA)
		radnja.Text = p.ActionText
		predmet.Text = p.ObjectText
		local x, w = TASTER / 2 + 10, sirina - TASTER / 2 - 24
		radnja.Position = UDim2.fromOffset(x, if ima then 7 else 0)
		radnja.Size = UDim2.fromOffset(w, if ima then 28 else VISINA - 2)
		predmet.Position = UDim2.fromOffset(x, 33)
		predmet.Size = UDim2.fromOffset(w, 20)
		if drzi and not punjenje then
			punjenje = Stil.linija({ x, VISINA - 13, w, 5 }, 0, Stil.BOJE.fenjer, ploca)
		end
		local f = Stil.faktor()
		skala.Scale = f
		bb.Size = UDim2.fromOffset(cela * f, (VISINA + 6) * f)
		bb.SizeOffset = Vector2.new(p.UIOffset.X / bb.Size.X.Offset, p.UIOffset.Y / bb.Size.Y.Offset)
	end
	osvezi()
	for _, ime in { "ActionText", "ObjectText", "UIOffset" } do
		table.insert(veze, p:GetPropertyChangedSignal(ime):Connect(osvezi))
	end

	-- držanje: svetlo se puni, taster utone
	table.insert(veze, p.PromptButtonHoldBegan:Connect(function()
		taster.ImageColor3 = Color3.fromRGB(255, 200, 120)
		if punjenje then
			TweenService:Create(punjenje, TweenInfo.new(p.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
		end
	end))
	table.insert(veze, p.PromptButtonHoldEnded:Connect(function()
		taster.ImageColor3 = Color3.new(1, 1, 1)
		if punjenje then
			TweenService:Create(punjenje, SKLONI, { Size = UDim2.fromScale(0, 1) }):Play()
		end
	end))

	-- dodir i klik na ploču
	if unos == Enum.ProximityPromptInputType.Touch or p.ClickablePrompt then
		local hvat = Stil.napravi("TextButton", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 5,
		}, grupa) :: TextButton
		local pritisnut = false
		local function jeste(i: InputObject): boolean
			return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
		end
		hvat.InputBegan:Connect(function(i)
			if jeste(i) and i.UserInputState ~= Enum.UserInputState.Change then
				pritisnut = true
				p:InputHoldBegin()
			end
		end)
		hvat.InputEnded:Connect(function(i)
			if pritisnut and jeste(i) then
				pritisnut = false
				p:InputHoldEnd()
			end
		end)
	end

	bb.Parent = gui
	local puna = skala.Scale
	skala.Scale = puna * 0.85
	TweenService:Create(skala, POJAVI, { Scale = puna }):Play()
	TweenService:Create(grupa, SKLONI, { GroupTransparency = 0 }):Play()

	return function()
		for _, v in veze do
			v:Disconnect()
		end
		TweenService:Create(grupa, SKLONI, { GroupTransparency = 1 }):Play()
		task.delay(0.15, function()
			bb:Destroy()
		end)
	end
end

PPS.PromptShown:Connect(function(p: ProximityPrompt, unos: Enum.ProximityPromptInputType)
	if p.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local skloni = napravi(p, unos)
	p.PromptHidden:Wait()
	skloni()
end)
