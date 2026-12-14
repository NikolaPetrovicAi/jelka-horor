--!strict
--[[
	PLAC (klijent)  (LocalScript "Plac" u StarterPlayerScripts.TillDawn.Plac) — nit T7

	1) Peddler: kad igrač pritisne "Sell" kod Peddlera -> PlacKlijent.PeddlerOtvoren (T8 otvara prozor).
	2) Prozor Peddlera (lista jela iz gaja, dugme Sell -> Plac_Prodaj). T8 ga ne pravi (dogovor u API_UGOVOR).
	3) REZERVNI prozor Keep/Sell samo dok T8 UI ne postoji (PlacKlijent.rezervniUI()); kad postoji, Keep/Sell je T8 (KeepSell).
	Samo šalju zahteve; server proverava sve.
	Sav tekst je na engleskom.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local PPS = game:GetService("ProximityPromptService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Remotes = require(Osnova:WaitForChild("Remotes"))
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local Ekonomija = require(Osnova:WaitForChild("Ekonomija"))
local C = require(Osnova:WaitForChild("KonfigCiklusa"))
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))
local PlacKlijent = require(TD:WaitForChild("Plac"):WaitForChild("PlacKlijent"))

local igrac = Players.LocalPlayer

------------------------------------------------------------------ prozori (Peddler; Keep/Sell samo dok nema T8)

local gui = Instance.new("ScreenGui")
gui.Name = "TD_PlacRezervni"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = igrac:WaitForChild("PlayerGui")

local function okvir(ime: string, vel: UDim2, poz: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = ime
	f.Size = vel
	f.Position = poz
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
	f.BackgroundTransparency = 0.15
	f.Visible = false
	f.Parent = gui
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(0, 10)
	u.Parent = f
	return f
end

local function tekst(roditelj: Instance, t: string, vel: UDim2, poz: UDim2, velicina: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = vel
	l.Position = poz
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = velicina == nil
	if velicina then
		l.TextSize = velicina
	end
	l.TextWrapped = true
	l.Text = t
	l.Parent = roditelj
	return l
end

local function dugme(roditelj: Instance, t: string, vel: UDim2, poz: UDim2, boja: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = vel
	b.Position = poz
	b.BackgroundColor3 = boja
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	b.Text = t
	b.Parent = roditelj
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(0, 8)
	u.Parent = b
	return b
end

-- Keep / Sell
local odluka = okvir("Odluka", UDim2.new(0.5, 0, 0, 170), UDim2.new(0.5, 0, 0.72, 0))
local odlukaUI = Instance.new("UISizeConstraint")
odlukaUI.MinSize = Vector2.new(300, 170)
odlukaUI.MaxSize = Vector2.new(520, 170)
odlukaUI.Parent = odluka
local odlukaTekst = tekst(odluka, "", UDim2.new(1, -20, 0, 70), UDim2.fromOffset(10, 8))
local keepDugme = dugme(odluka, "Keep", UDim2.new(0.5, -15, 0, 60), UDim2.new(0, 10, 0, 95), Color3.fromRGB(60, 140, 80))
local sellDugme = dugme(odluka, "Sell", UDim2.new(0.5, -15, 0, 60), UDim2.new(0.5, 5, 0, 95), Color3.fromRGB(150, 100, 40))

local tekuciUid: string? = nil
local tekuciRok = 0

local function zatvoriOdluku()
	tekuciUid = nil
	odluka.Visible = false
end

keepDugme.Activated:Connect(function()
	if tekuciUid then
		Remotes.dogadjaj("Plac_Odluka"):FireServer(tekuciUid, "Keep")
	end
	zatvoriOdluku()
end)
sellDugme.Activated:Connect(function()
	if tekuciUid then
		Remotes.dogadjaj("Plac_Odluka"):FireServer(tekuciUid, "Sell")
	end
	zatvoriOdluku()
end)

Remotes.dogadjaj("Plac_PitajOdluku").OnClientEvent:Connect(function(uid: any, vrstaId: any, cuvar: any, rok: any)
	if not PlacKlijent.rezervniUI() or type(uid) ~= "string" then
		return
	end
	local v = KonfigJela.vrsta(vrstaId)
	if not v then
		return
	end
	tekuciUid = uid
	tekuciRok = os.clock() + (if type(rok) == "number" then rok else 20)
	keepDugme.Text = "Keep (" .. Ekonomija.formatPara(v.zarada * C.KEEP_MNOZILAC) .. "/s tonight)"
	sellDugme.Text = "Sell (" .. Ekonomija.formatPara(Ekonomija.cenaProdaje(v.id)) .. ")"
	local ime = if type(cuvar) == "string" then cuvar else "Something"
	odluka.Visible = true
	task.spawn(function()
		while tekuciUid == uid do
			local ostalo = math.max(0, math.ceil(tekuciRok - os.clock()))
			odlukaTekst.Text = ime .. " will come for your " .. v.ime .. " tonight.\nKeep it till dawn, or sell it? (" .. ostalo .. ")"
			if ostalo <= 0 then
				zatvoriOdluku()
				break
			end
			task.wait(0.5)
		end
	end)
end)

-- Peddler
local peddler = okvir("Peddler", UDim2.new(0.5, 0, 0.6, 0), UDim2.fromScale(0.5, 0.5))
local peddlerUI = Instance.new("UISizeConstraint")
peddlerUI.MinSize = Vector2.new(300, 250)
peddlerUI.MaxSize = Vector2.new(520, 600)
peddlerUI.Parent = peddler
tekst(peddler, "Peddler: sell a fir", UDim2.new(1, -60, 0, 34), UDim2.fromOffset(10, 8))
local zatvori = dugme(peddler, "X", UDim2.fromOffset(40, 34), UDim2.new(1, -48, 0, 8), Color3.fromRGB(110, 40, 40))
local lista = Instance.new("ScrollingFrame")
lista.Size = UDim2.new(1, -20, 1, -56)
lista.Position = UDim2.fromOffset(10, 48)
lista.BackgroundTransparency = 1
lista.ScrollBarThickness = 6
lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
lista.CanvasSize = UDim2.new()
lista.Parent = peddler
local raspored = Instance.new("UIListLayout")
raspored.Padding = UDim.new(0, 6)
raspored.SortOrder = Enum.SortOrder.LayoutOrder
raspored.Parent = lista

local function popuniPeddlera()
	for _, d in lista:GetChildren() do
		if d:IsA("Frame") or d:IsA("TextLabel") then
			d:Destroy()
		end
	end
	local p = ProfilKlijent.pregled()
	local stavke = {}
	if p then
		for _, j in p.gaj do
			table.insert(stavke, j)
		end
	end
	table.sort(stavke, function(a, b)
		return Ekonomija.zaradaJele(a) > Ekonomija.zaradaJele(b)
	end)
	if #stavke == 0 then
		local l = tekst(lista, "Your grove is empty.", UDim2.new(1, 0, 0, 40), UDim2.new())
		l.Font = Enum.Font.Gotham
		return
	end
	for i, j in stavke do
		local v = KonfigJela.vrsta(j.vrsta)
		if v then
			local red = Instance.new("Frame")
			red.Size = UDim2.new(1, -8, 0, 44)
			red.BackgroundTransparency = 1
			red.LayoutOrder = i
			red.Parent = lista
			local opis = v.ime .. "  " .. Ekonomija.formatPara(Ekonomija.zaradaJele(j)) .. "/s" .. (if j.bound then "  BOUND" else "")
			local l = tekst(red, opis, UDim2.new(0.6, 0, 1, 0), UDim2.new())
			l.TextXAlignment = Enum.TextXAlignment.Left
			local b = dugme(red, "Sell " .. Ekonomija.formatPara(Ekonomija.cenaProdaje(v.id)), UDim2.new(0.4, -4, 1, -6), UDim2.new(0.6, 4, 0, 3), Color3.fromRGB(150, 100, 40))
			local potvrda = false
			b.Activated:Connect(function()
				if j.bound and not potvrda then
					potvrda = true
					b.Text = "Sure? It is Bound"
					return
				end
				Remotes.dogadjaj("Plac_Prodaj"):FireServer(j.uid)
				red:Destroy()
			end)
		end
	end
end

zatvori.Activated:Connect(function()
	peddler.Visible = false
end)

PPS.PromptTriggered:Connect(function(prompt: ProximityPrompt, ko: Player)
	if ko ~= igrac or prompt:GetAttribute("TD_Peddler") ~= true then
		return
	end
	PlacKlijent.PeddlerOtvoren:Fire()
	popuniPeddlera()
	peddler.Visible = true
end)

PPS.PromptHidden:Connect(function(prompt: ProximityPrompt)
	if prompt:GetAttribute("TD_Peddler") == true then
		peddler.Visible = false
	end
end)
