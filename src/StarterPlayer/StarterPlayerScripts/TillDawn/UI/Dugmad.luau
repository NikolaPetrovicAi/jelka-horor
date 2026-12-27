--!strict
--[[
	DUGMAD  (ModuleScript u StarterPlayerScripts.TillDawn.UI) — Run / Grab / Crouch / Lantern NA TELEFONU

	Dugmad na pločama levo i iznad dugmeta za skok (Roblox JumpButton); raspored se računa iz njegovog
	STVARNOG položaja. "Run" sluša KretanjeIgraca, crveno "Grab" (samo The Listener) sluša Cuvar.client.
	Dugmad samo okidaju UIDogadjaji signale; T5 Nosenje (klijent) ih sluša i šalje remote serveru.
	Tastatura i gamepad (E/G/C/F, X/B/R3/Y) i ProximityPrompt "Pick up" su T5-ovi, ovde se NE vezuju.

	Grab: vidi se samo dok nosiš jelu (atribut TD_Nosi): "Drop" (T5 na tvom placu radi Plant).
	      Podizanje ide preko T5 prompta "Pick up" (na telefonu ima svoje dugme).
	Crouch / Lantern: stanje iz atributa TD_Cucanj / TD_Fenjer (piše server preko T5).
	Dole u sredini piše šta nosiš ("Carrying Moon Fir").
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local TD = RS:WaitForChild("TillDawn")
local KonfigJela = require(TD:WaitForChild("Osnova"):WaitForChild("KonfigJela"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Stil = require(script.Parent:WaitForChild("Stil"))

local B = Stil.BOJE
local LP = Players.LocalPlayer

local M = {}

------------------------------------------------------------------ stanje
local cuciLokalno = false
local fenjerLokalno = false
local dodir = UIS.TouchEnabled and not UIS.KeyboardEnabled

local function nosi(): string?
	local n = LP:GetAttribute("TD_Nosi")
	return if type(n) == "string" and n ~= "" then n else nil
end

local function cuci(): boolean
	local a = LP:GetAttribute("TD_Cucanj")
	return if type(a) == "boolean" then a elseif TD:FindFirstChild("Nosenje") then false else cuciLokalno
end

local function fenjer(): boolean
	local a = LP:GetAttribute("TD_Fenjer")
	return if type(a) == "boolean" then a elseif TD:FindFirstChild("Nosenje") then false else fenjerLokalno
end

------------------------------------------------------------------ akcije dugmadi (T5 sluša signale; nil atribut uz T5 = isključeno)
local function akcijaGrab()
	if nosi() then
		UIDogadjaji.Grab:Fire(nil)
	end
end

local function akcijaCrouch()
	local novo = not cuci()
	cuciLokalno = novo
	UIDogadjaji.Crouch:Fire(novo)
end

local function akcijaLantern()
	local novo = not fenjer()
	fenjerLokalno = novo
	UIDogadjaji.Lantern:Fire(novo)
end

------------------------------------------------------------------ raspored dugmadi na telefonu
type Pravougaonik = { x: number, y: number, w: number, h: number }

local function seku(a: Pravougaonik, b: Pravougaonik): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- AbsolutePosition je u prostoru svog ScreenGui-ja; prevodimo sve u ceo ekran (0,0 = gornji levi ugao),
-- jer naš TillDawn_Dugmad ima IgnoreGuiInset = true.
local function pomak(o: Instance): Vector2
	local sg = o:FindFirstAncestorOfClass("ScreenGui")
	if not sg or sg.IgnoreGuiInset or sg.ScreenInsets == Enum.ScreenInsets.None then
		return Vector2.zero
	end
	local gore = GuiService:GetGuiInset()
	return gore
end

local function dugmeSkoka(): (Vector2, number)
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	local tg = pg and pg:FindFirstChild("TouchGui")
	local skok = tg and tg:FindFirstChild("JumpButton", true) :: GuiObject?
	local kamera = workspace.CurrentCamera
	local ekran = if kamera then kamera.ViewportSize else Vector2.new(800, 400)
	if skok and skok.AbsoluteSize.X > 0 then
		return skok.AbsolutePosition + pomak(skok) + skok.AbsoluteSize / 2, skok.AbsoluteSize.X
	end
	-- isto kao Roblox TouchJump: mali ekran 70 px, veliki 120 px
	if math.min(ekran.X, ekran.Y) <= 500 then
		return Vector2.new(ekran.X - 95 + 35, ekran.Y - 90 + 35), 70
	end
	return Vector2.new(ekran.X - 170 + 60, ekran.Y - 210 + 60), 120
end

-- Pravougaonici tuđih dugmadi na dodir (npr. "Run" iz KretanjeIgraca preko ContextActionService)
local function zauzeto(): { Pravougaonik }
	local lista: { Pravougaonik } = {}
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	local cag = pg and pg:FindFirstChild("ContextActionGui")
	if cag then
		for _, o in cag:GetDescendants() do
			if o:IsA("ImageButton") and o.Visible and o.AbsoluteSize.X > 0 then
				local p, s = o.AbsolutePosition + pomak(o), o.AbsoluteSize
				table.insert(lista, { x = p.X, y = p.Y, w = s.X, h = s.Y })
			end
		end
	end
	return lista
end

------------------------------------------------------------------
function M.pokreni(gui: ScreenGui, guiDugmad: ScreenGui)
	-- dugmad na dodir ("pilule"): poseban ScreenGui BEZ UIScale (pozicije su pravi pikseli, kao JumpButton)
	local ploce: { [ImageButton]: string } = {}
	local function okruglo(ime: string, tekst: string, fn: () -> ()): ImageButton
		local b = Stil.dugmePloca("pl_koza", 50, {
			Name = ime,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Visible = false,
		}, tekst, 16, guiDugmad, fn)
		ploce[b] = "pl_koza"
		return b
	end
	-- uključeno = zlatna ploča (Run, Lantern, Crouch)
	local function oboji(d: ImageButton, ploca: string)
		if ploce[d] ~= ploca then
			ploce[d] = ploca
			Stil.obuci(d, ploca, math.max(d.Size.Y.Offset, 30))
		end
	end
	local dRun = okruglo("Run", "Run", function()
		UIDogadjaji.Run:Fire()
	end)
	local dZgrabi = okruglo("Zgrabi", "Grab", function()
		UIDogadjaji.Zgrabi:Fire()
	end)
	ploce[dZgrabi] = "pl_crvena"
	local dMapa = okruglo("Mapa", "Map", function()
		UIDogadjaji.Mapa:Fire()
	end)
	local dGrab = okruglo("Grab", "Drop", akcijaGrab)
	local dCrouch = okruglo("Crouch", "Crouch", akcijaCrouch)
	local dLantern = okruglo("Lantern", "Lantern", akcijaLantern)

	local function rasporedi()
		local centar, j = dugmeSkoka()
		local kamera = workspace.CurrentCamera
		local ekran = if kamera then kamera.ViewportSize else Vector2.new(800, 400)
		local zauz = zauzeto()
		table.insert(zauz, { x = centar.X - j / 2, y = centar.Y - j / 2, w = j, h = j })
		-- Dugmad su "pilule" (šira nego viša), da reč stane sa većim slovima (Stil.uvecanje()).
		-- Kandidati: centar dugmeta u odnosu na centar dugmeta za skok, u jedinicama j; redom po želji.
		-- Zbijeno oko palca (Nikola 27.12.: što bolja vidljivost): dve kolone, bez rupa između.
		local W, H = 1.4, 0.7
		local kandidati = {
			Vector2.new(-1.4, 0), Vector2.new(0.05, -1.0), Vector2.new(-1.4, -0.85),
			Vector2.new(-1.4, -1.7), Vector2.new(-2.9, 0), Vector2.new(-2.9, -0.85),
			Vector2.new(0.05, -1.85), Vector2.new(-2.9, -1.7), Vector2.new(-1.4, 0.85),
		}
		local dugmad = { dRun, dZgrabi, dMapa, dGrab, dCrouch, dLantern }
		local iskorisceno: { [number]: boolean } = {}
		local w, h = math.floor(j * W), math.floor(j * H)
		for _, d in dugmad do
			if not d.Visible then
				continue -- mesto ostaje sledećem
			end
			local izabran: Vector2? = nil
			for i, k in kandidati do
				if not iskorisceno[i] then
					local p = centar + k * j
					local r = { x = p.X - w / 2, y = p.Y - h / 2, w = w, h = h }
					local slobodno = r.x >= 4 and r.y >= 4 and r.x + r.w <= ekran.X - 4 and r.y + r.h <= ekran.Y - 4
					if slobodno then
						for _, z in zauz do
							if seku(r, z) then
								slobodno = false
								break
							end
						end
					end
					if slobodno then
						iskorisceno[i] = true
						izabran = p
						table.insert(zauz, r)
						break
					end
				end
			end
			local p = izabran or (centar + Vector2.new(-1.55, 0) * j)
			d.Size = UDim2.fromOffset(w, h)
			d.Position = UDim2.fromOffset(p.X, p.Y)
			Stil.obuci(d, ploce[d], h)
			-- prva verzija (j * 0.78 * 0.24) puta uvećanje, ali reč mora da stane u dugme
			Stil.natpisDugmeta(d).TextSize = math.clamp(math.floor(j * 0.78 * 0.33 * Stil.uvecanje()), 12, math.floor(h * 0.62))
		end
	end

	------------------------------------------------------------------ "Carrying ..." dole u sredini
	local nosiTraka = Stil.napravi("Frame", {
		BackgroundTransparency = 1,
		Name = "Nosi",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -62),
		Size = UDim2.fromOffset(300, 34),
		Visible = false,
	}, gui)
	Stil.dodajSkalu(nosiTraka)
	local nosiTekst = Stil.cist("", { 0, 0, 300, 33 }, 18, nosiTraka)

	------------------------------------------------------------------ osvežavanje
	local function osvezi()
		local bilo = { dRun.Visible, dZgrabi.Visible, dGrab.Visible }
		local n = nosi()
		-- traka "Carrying"
		if n then
			local v = KonfigJela.vrsta(n)
			nosiTraka.Visible = true
			local pomaze = LP:GetAttribute("TD_Pomaze") == true
			nosiTekst.Text = (if pomaze then "Helping carry " else "Carrying ") .. (if v then v.ime else "a fir")
				.. (if dodir then "" elseif pomaze then "  ·  [G] Let go" else "  ·  [G] Drop  ·  [E] Plant at home")
		else
			nosiTraka.Visible = false
		end
		-- dugmad na dodir
		dGrab.Visible = dodir and n ~= nil
		Stil.natpisDugmeta(dGrab).Text = if LP:GetAttribute("TD_Pomaze") == true then "Let go" else "Drop"
		dCrouch.Visible = dodir
		Stil.natpisDugmeta(dCrouch).Text = if cuci() then "Stand" else "Crouch"
		oboji(dCrouch, if cuci() then "pl_zlatna" else "pl_koza")
		dLantern.Visible = dodir and LP:GetAttribute("TD_CuvarLovi") ~= true -- Listener nema fenjer
		oboji(dLantern, if fenjer() then "pl_zlatna" else "pl_koza")
		dRun.Visible = dodir
		dZgrabi.Visible = dodir and LP:GetAttribute("TD_CuvarLovi") == true
		dMapa.Visible = dZgrabi.Visible
		Stil.natpisDugmeta(dZgrabi).Text = if LP:GetAttribute("TD_CuvarStoji") == true then "..." else "Grab"
		if bilo[1] ~= dRun.Visible or bilo[2] ~= dZgrabi.Visible or bilo[3] ~= dGrab.Visible then
			rasporedi()
		end
	end

	local function tipUnosa(t: Enum.UserInputType)
		if t == Enum.UserInputType.Touch then
			dodir = true
		elseif t.Name:sub(1, 7) == "Gamepad" or t == Enum.UserInputType.Keyboard or t.Name:sub(1, 5) == "Mouse" then
			dodir = false
		end
	end
	tipUnosa(UIS:GetLastInputType())
	UIS.LastInputTypeChanged:Connect(function(t)
		tipUnosa(t)
		osvezi()
	end)
	for _, ime in { "TD_Nosi", "TD_Pomaze", "TD_Cucanj", "TD_Fenjer", "TD_CuvarLovi", "TD_CuvarStoji" } do
		LP:GetAttributeChangedSignal(ime):Connect(osvezi)
	end

	local tRaspored = 0
	RunService.Heartbeat:Connect(function(dt)
		if dodir then
			local lik = LP.Character
			local hum = lik and lik:FindFirstChildOfClass("Humanoid")
			local spremno = LP:GetAttribute("TD_JuriSpremno")
			local ceka = if type(spremno) == "number" then math.ceil(spremno - workspace:GetServerTimeNow()) else 0
			Stil.natpisDugmeta(dMapa).Text = if ceka > 0 then ceka .. "s" else "Map"
			oboji(dRun, if hum and hum:GetAttribute("Trci") == true then "pl_zlatna" else "pl_koza")
		end
		tRaspored += dt
		if dodir and tRaspored >= 1 then
			tRaspored = 0
			rasporedi()
		end
	end)
	rasporedi()
	osvezi()
	Stil.Promenjeno:Connect(rasporedi)
end

return M
