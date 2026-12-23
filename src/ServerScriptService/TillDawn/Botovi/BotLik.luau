--!strict
--[[
	BOT LIK  (ModuleScript "BotLik" u ServerScriptService.TillDawn.Botovi) – samo server

	Pravi telo bota (običan R15 lik, drvena koža, jakna u boji, "[BOT] Ime" iznad glave) i pušta osnovne animacije.
	Pozu čučnja i puzanja, korake, otiske i fenjer u ruci crta klijent, isto kao za igrače.

	  BotLik.pripremi()                      -- unapred napravi šablone (čeka mrežu)
	  BotLik.novi(id: number, ime) -> Model? -- usidren, još nije u workspace-u
	  BotLik.animacije(lik) -> (brzina) -> ()
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Botovi"):WaitForChild("KonfigBota"))
local TP = require(RS:WaitForChild("Telo"):WaitForChild("TeloPodesavanja")) :: any

local M = {}

local sabloni: { [number]: Model } = {}
local pravi: { [number]: boolean } = {}

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function napravi(i: number): Model?
	local izgled = K.IZGLEDI[i]
	local koza, jakna, pantalone = boja(K.KOZA), boja(izgled[1]), boja(izgled[2])
	local opis = Instance.new("HumanoidDescription")
	opis.HeadColor = koza
	opis.TorsoColor = jakna
	opis.LeftArmColor = jakna
	opis.RightArmColor = jakna
	opis.LeftLegColor = pantalone
	opis.RightLegColor = pantalone
	local ok, m = pcall(function(): Model
		return (Players :: any):CreateHumanoidModelFromDescriptionAsync(opis, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		ok, m = pcall(function(): Model
			return (Players :: any):CreateHumanoidModelFromDescription(opis, Enum.HumanoidRigType.R15)
		end)
	end
	if not ok then
		warn("[TillDawn Botovi] ne mogu da napravim lik: " .. tostring(m))
		return nil
	end
	local lik = m :: Model
	for _, d in lik:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local hum = lik:FindFirstChildOfClass("Humanoid")
	local koren = lik:FindFirstChild("HumanoidRootPart")
	if not hum or not koren or not koren:IsA("BasePart") then
		lik:Destroy()
		return nil
	end
	-- isto telo i kretanje kao igrač
	hum.BreakJointsOnDeath = false
	hum.UseJumpPower = StarterPlayer.CharacterUseJumpPower
	hum.JumpHeight = StarterPlayer.CharacterJumpHeight
	hum.JumpPower = StarterPlayer.CharacterJumpPower
	hum.MaxSlopeAngle = StarterPlayer.CharacterMaxSlopeAngle
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.NameDisplayDistance = 60
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	koren.Anchored = true
	lik.PrimaryPart = koren
	lik.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return lik
end

local function sablon(i: number): Model?
	while pravi[i] do
		task.wait(0.1)
	end
	if not sabloni[i] then
		pravi[i] = true
		local ok, m = pcall(napravi, i)
		pravi[i] = nil
		if ok and m then
			sabloni[i] = m
		end
	end
	return sabloni[i]
end

function M.pripremi()
	for i = 1, #K.IZGLEDI do
		sablon(i)
	end
end

function M.novi(id: number, ime: string): Model?
	local s = sablon((id - 1) % #K.IZGLEDI + 1)
	if not s then
		return nil
	end
	local lik = s:Clone()
	lik.Name = "Bot_" .. id
	lik:SetAttribute("TD_BotId", -id)
	lik:SetAttribute("TD_BotIme", ime)
	local hum = lik:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = ime
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false) -- ispada samo kad ga čuvar uhvati (Clone ovo ne prenosi)
	return lik
end

function M.animacije(lik: Model): (brzina: number) -> ()
	local hum = lik:FindFirstChildOfClass("Humanoid") :: Humanoid
	local animator = hum:FindFirstChildOfClass("Animator") :: Animator
	local paket = TP.PAKETI[TP.GLAVNI_PAKET]
	local function traka(id: string, prioritet: Enum.AnimationPriority): AnimationTrack?
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, t = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if not ok then
			return nil
		end
		t.Looped = true
		t.Priority = prioritet
		return t
	end
	local trake: { [string]: AnimationTrack? } = {
		idle = traka(paket.idle[1], Enum.AnimationPriority.Idle),
		walk = traka(paket.walk, Enum.AnimationPriority.Movement),
		run = traka(paket.run, Enum.AnimationPriority.Movement),
	}
	local trenutna = ""
	local poslata = 1
	return function(brzina: number)
		local ime = if brzina < 0.6 then "idle" elseif brzina > 15 then "run" else "walk"
		if ime ~= trenutna then
			local stara = trake[trenutna]
			if stara then
				stara:Stop(0.2)
			end
			trenutna = ime
			poslata = 1
			local nova = trake[ime]
			if nova then
				nova:Play(0.2)
			end
		end
		local t = trake[ime]
		if t and ime ~= "idle" then
			local s = math.clamp(brzina / TP.PRIRODNO[ime], TP.MIN_SKALA, TP.MAX_SKALA)
			if math.abs(s - poslata) > 0.08 then
				poslata = s
				t:AdjustSpeed(s)
			end
		end
	end
end

return M
