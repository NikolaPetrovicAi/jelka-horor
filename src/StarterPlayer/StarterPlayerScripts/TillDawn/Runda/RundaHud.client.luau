--!strict
--[[
	RUNDA HUD  (LocalScript u StarterPlayerScripts.TillDawn.Runda) – nit R

	Sve što igrač vidi o rundi (sav tekst na engleskom):
	  - gore u sredini: tajmer faze ("Night falls in 0:21", "Dawn in 2:31", "Dawn is breaking 0:21"),
	    ispod uloga i koliko tragača je ostalo;
	  - glasanje na placu: dva velika dugmeta sa imenima bioma i brojem glasova (šalje Runda_Glas);
	  - na početku noći veliki natpis uloge; na kraju ekran pobede;
	  - dugme "Skip next round" na placu, a u rundi "Leave round" (dva pritiska; na PC-u taster K);
	  - upozorenje kad se približiš granici bioma (server te vraća ako pređeš);
	  - zatamnjenje pri prebacivanju u šumu i nazad na plac.
	Stanje čita iz atributa (ReplicatedStorage.TillDawn.Runda.RundaKlijent).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

local TD = RS:WaitForChild("TillDawn")
local RundaMapa = TD:WaitForChild("Runda")
local K = require(RundaMapa:WaitForChild("KonfigRunde"))
local L = require(RundaMapa:WaitForChild("RundaLogika"))
local RK = require(RundaMapa:WaitForChild("RundaKlijent"))
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local glasRemote = Remotes.dogadjaj("Runda_Glas")
local preskociRemote = Remotes.dogadjaj("Runda_Preskoci")

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end

------------------------------------------------------------------ ekran
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Runda",
	DisplayOrder = 12,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LP:WaitForChild("PlayerGui")) :: ScreenGui

-- gore u sredini: tajmer + uloga
local vrh = Stil.napravi("Frame", {
	Name = "Vrh",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 0), -- traka vremena stoji uz gornju ivicu ekrana
	Size = UDim2.new(),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
}, gui) :: Frame
Stil.napravi("UIListLayout", {
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
}, vrh)
Stil.dodajSkalu(vrh)

-- traka vremena: trapez uz gornju ivicu, 4 izgleda (dan, sumrak, noć, zora); svetlo se skuplja ka sredini
local TRAKE = { "t_dan", "t_sumrak", "t_noc", "t_zora" }
local BOJA_SVETLA: { [string]: Color3 } = {
	t_dan = Color3.fromRGB(191, 230, 255),
	t_sumrak = Color3.fromRGB(255, 154, 74),
	t_noc = Color3.fromRGB(169, 166, 255),
	t_zora = Color3.fromRGB(255, 209, 138),
}
local tajmerPloca = Stil.napravi("Frame", {
	Name = "Tajmer",
	LayoutOrder = 1,
	Size = UDim2.fromOffset(460, 108),
	BackgroundTransparency = 1,
}, vrh) :: Frame
Stil.napravi("UIScale", { Scale = 0.8 }, tajmerPloca)
local trake: { [string]: ImageLabel } = {}
for _, ime in TRAKE do -- sve četiri odmah, da promena ne trepne dok se slika učitava
	trake[ime] = Stil.slika(ime, { 0, 0, 460, 108 }, tajmerPloca, { Visible = false })
end
local natpisVremena = Stil.slovo("", { 60, 2, 340, 18 }, 17, tajmerPloca, { ZIndex = 3 })
local tajmer = Stil.slovo("", { 130, 15, 200, 48 }, 42, tajmerPloca, { Name = "Tekst", ZIndex = 3, TextColor3 = Color3.fromRGB(255, 250, 240) })
local samoTekst = Stil.slovo("", { 80, 6, 300, 52 }, 25, tajmerPloca, { ZIndex = 3 })
local svetlo = Stil.napravi("Frame", {
	Name = "Svetlo",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(230, 66),
	Size = UDim2.fromOffset(238, 4),
	BorderSizePixel = 0,
	ZIndex = 2,
}, tajmerPloca) :: Frame
Stil.napravi("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.14, 0.1),
		NumberSequenceKeypoint.new(0.86, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, svetlo)

local fazaTrake, najviseSekundi = "", 1 -- najduže preostalo vreme viđeno u ovoj fazi = puna traka
local otkucaj = 0 -- os.clock() poslednje promene sekunde
-- ime = nil sakriva traku; sekundi = nil je samo tekst (bez odbrojavanja)
local function postaviTraku(ime: string?, tekst: string, sekundi: number?, faza: string)
	tajmerPloca.Visible = ime ~= nil
	if not ime then
		return
	end
	for k, t in trake do
		t.Visible = k == ime
	end
	natpisVremena.Visible = sekundi ~= nil
	tajmer.Visible = sekundi ~= nil
	svetlo.Visible = sekundi ~= nil
	samoTekst.Visible = sekundi == nil
	if not sekundi then
		samoTekst.Text = tekst
		return
	end
	if faza ~= fazaTrake or sekundi > najviseSekundi then
		fazaTrake = faza
		najviseSekundi = math.max(1, sekundi)
	end
	natpisVremena.Text = tekst
	local v = L.formatVreme(sekundi)
	if v ~= tajmer.Text then
		tajmer.Text = v
		otkucaj = os.clock()
	end
	svetlo.BackgroundColor3 = BOJA_SVETLA[ime]
	svetlo.Size = UDim2.fromOffset(238 * math.clamp(sekundi / najviseSekundi, 0, 1), 4)
end
-- broj se blago zatrese na svaku sekundu
RunService.RenderStepped:Connect(function()
	local t = (os.clock() - otkucaj) / 0.3
	tajmer.Rotation = if t < 1 then math.sin(t * math.pi * 4) * 1.6 * (1 - t) else 0
end)

local podnaslov = Stil.tekst({
	Name = "Uloga",
	LayoutOrder = 2,
	Size = UDim2.new(),
	AutomaticSize = Enum.AutomaticSize.XY,
	TextWrapped = false,
	TextSize = 16,
	TextColor3 = B.tekstSlab,
	TextStrokeTransparency = 0.5,
}, vrh)

-- preskakanje runde
local preskociDugme = Stil.dugme({
	Name = "Preskoci",
	LayoutOrder = 3,
	Size = UDim2.fromOffset(190, 34),
	TextSize = 15,
	Text = "",
	Visible = false,
}, vrh)
local PITANJE_SEKUNDI = 3 -- "Leave round" traži drugi pritisak u ovom roku
local pitanjeDo = 0
-- Isto pravilo kao na serveru: čuvar ne može da izađe, osim u Studiju i vlasnika igre.
local cuvarSme = RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and LP.UserId == game.CreatorId)

local function mozePreskok(): boolean
	local f = RK.faza()
	if RK.uRundi() then
		return (f == "Noc" or f == "Svitanje") and (RK.uloga() == "Tragac" or cuvarSme)
	end
	return true
end

local function pritisnutPreskok()
	if not mozePreskok() then
		return
	end
	if not RK.uRundi() then
		preskociRemote:FireServer(LP:GetAttribute("TD_Preskace") ~= true)
	elseif os.clock() < pitanjeDo then
		pitanjeDo = 0
		preskociRemote:FireServer(true)
	else
		pitanjeDo = os.clock() + PITANJE_SEKUNDI
	end
end
preskociDugme.Activated:Connect(pritisnutPreskok)
UIS.InputBegan:Connect(function(ulaz: InputObject, obradjeno: boolean)
	if not obradjeno and ulaz.KeyCode == Enum.KeyCode.K then
		pritisnutPreskok()
	end
end)

local function osveziPreskok()
	preskociDugme.Visible = mozePreskok()
	local taster = if UIS.KeyboardEnabled then "  [K]" else ""
	local preskace = LP:GetAttribute("TD_Preskace") == true
	local pita = false
	if RK.uRundi() then
		pita = os.clock() < pitanjeDo
		preskociDugme.Text = (if pita then "Leave? Press again" else "Leave round") .. taster
	else
		pitanjeDo = 0
		preskociDugme.Text = (if preskace then "Join next round" else "Skip next round") .. taster
	end
	preskociDugme.TextColor3 = if pita then B.opasnost elseif preskace then B.fenjer else B.tekst
end

-- glasanje
local glasanje = Stil.ploca({
	Name = "Glasanje",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.fromOffset(440, 170),
	Visible = false,
}, gui)
Stil.dodajSkalu(glasanje, Vector2.new(440, 170))
Stil.tekst({
	Name = "Naslov",
	Position = UDim2.fromOffset(0, 8),
	Size = UDim2.new(1, 0, 0, 30),
	FontFace = Stil.FONT_NASLOV,
	TextSize = 26,
	Text = "Where does the night fall?",
}, glasanje)
type Dugme = { dugme: TextButton, ime: TextLabel, glasovi: TextLabel, ivica: UIStroke, biom: string }
local dugmad: { Dugme } = {}
for i = 1, 2 do
	local d = Stil.dugme({
		Name = "Biom" .. i,
		Position = UDim2.new(if i == 1 then 0 else 0.5, if i == 1 then 14 else 6, 0, 48),
		Size = UDim2.new(0.5, -20, 0, 106),
		Text = "",
		Modal = true, -- u prvom licu oslobodi miš dok traje glasanje
	}, glasanje)
	local ime = Stil.tekst({
		Name = "Ime",
		Position = UDim2.fromOffset(6, 14),
		Size = UDim2.new(1, -12, 0, 50),
		FontFace = Stil.FONT_JAK,
		TextSize = 22,
	}, d)
	local g = Stil.tekst({
		Name = "Glasovi",
		Position = UDim2.new(0, 6, 1, -36),
		Size = UDim2.new(1, -12, 0, 28),
		TextSize = 17,
		TextColor3 = B.tekstSlab,
	}, d)
	local ivica = d:FindFirstChildOfClass("UIStroke") :: UIStroke
	local unos: Dugme = { dugme = d, ime = ime, glasovi = g, ivica = ivica, biom = "" }
	d.Activated:Connect(function()
		if RK.faza() == "Glasanje" and unos.biom ~= "" then
			glasRemote:FireServer(unos.biom)
		end
	end)
	dugmad[i] = unos
end

-- velik natpis u sredini (uloga na početku noći, pobeda na kraju)
local sredina = Stil.napravi("Frame", {
	Name = "Sredina",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromOffset(620, 150),
	BackgroundTransparency = 1,
	Visible = false,
}, gui) :: Frame
Stil.dodajSkalu(sredina, Vector2.new(620, 150))
local velikNaslov = Stil.tekst({
	Name = "Naslov",
	Size = UDim2.new(1, 0, 0, 70),
	FontFace = Stil.FONT_NASLOV,
	TextSize = 50,
	TextStrokeTransparency = 0.4,
}, sredina)
local velikOpis = Stil.tekst({
	Name = "Opis",
	Position = UDim2.fromOffset(0, 74),
	Size = UDim2.new(1, 0, 0, 70),
	TextSize = 21,
	TextStrokeTransparency = 0.5,
}, sredina)

-- upozorenje na granici
local upozorenje = Stil.tekst({
	Name = "Granica",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.62),
	Size = UDim2.fromOffset(560, 40),
	FontFace = Stil.FONT_JAK,
	TextSize = 22,
	TextColor3 = B.opasnost,
	TextStrokeTransparency = 0.3,
	Text = "Turn back. The woods won't let you leave.",
	Visible = false,
}, gui)
Stil.dodajSkalu(upozorenje, Vector2.new(560, 40))

-- zatamnjenje (preko svega)
local mrak = Stil.napravi("Frame", {
	Name = "Zatamnjenje",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 50,
	Active = false,
}, gui) :: Frame

------------------------------------------------------------------ zatamnjenje pri prebacivanju
local mrakBroj = 0
local function zatamni(gotovo: () -> boolean, najduze: number)
	mrakBroj += 1
	local moj = mrakBroj
	mrak.BackgroundTransparency = 0
	task.spawn(function()
		local pocetak = os.clock()
		task.wait(K.PRELAZ_SEKUNDI + 0.3)
		while os.clock() - pocetak < najduze and not gotovo() do
			task.wait(0.1)
		end
		if moj ~= mrakBroj then
			return
		end
		task.wait(0.25)
		TweenService:Create(mrak, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end)
end

local function pozicija(): Vector3?
	local lik = LP.Character
	local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if koren then koren.Position else nil
end

------------------------------------------------------------------ natpisi
local natpisBroj = 0
local function natpis(naslov: string, opis: string, boja: Color3, trajanje: number?)
	natpisBroj += 1
	local moj = natpisBroj
	velikNaslov.Text = naslov
	velikNaslov.TextColor3 = boja
	velikOpis.Text = opis
	sredina.Visible = true
	velikNaslov.TextTransparency = 1
	velikOpis.TextTransparency = 1
	local info = TweenInfo.new(0.6)
	TweenService:Create(velikNaslov, info, { TextTransparency = 0 }):Play()
	TweenService:Create(velikOpis, info, { TextTransparency = 0 }):Play()
	if trajanje then
		task.delay(trajanje, function()
			if moj ~= natpisBroj then
				return
			end
			TweenService:Create(velikNaslov, info, { TextTransparency = 1 }):Play()
			TweenService:Create(velikOpis, info, { TextTransparency = 1 }):Play()
			task.wait(0.6)
			if moj == natpisBroj then
				sredina.Visible = false
			end
		end)
	end
end

local function skloniNatpis()
	natpisBroj += 1
	sredina.Visible = false
end

------------------------------------------------------------------ uloga
local ulogaURundi = "" -- uloga u rundi koja traje ili se upravo završila (za ekran pobede)
local poslednjaUloga = RK.uloga()

local function ulogaPromenjena()
	local u = RK.uloga()
	local bila = poslednjaUloga
	poslednjaUloga = u
	if u == "Tragac" or u == "Cuvar" then
		ulogaURundi = u
		-- u šumu: crno dok ne stigneš u biom
		zatamni(function()
			local p = pozicija()
			local b = RK.biom()
			return p ~= nil and b ~= "" and L.granica(b, p.X, p.Z, K) ~= "Van"
		end, 5)
		task.delay(K.PRELAZ_SEKUNDI + 0.6, function()
			while LP:GetAttribute("TD_Otvara") == true do
				task.wait(0.2) -- još otvara jele: ulogu vidi kad završi
			end
			if RK.uloga() ~= u then
				return
			end
			if u == "Cuvar" then
				natpis("You are The Listener", "You are blind. Hunt them by sound until dawn.", B.opasnost, 5)
			else
				natpis("Hide", "The Listener hunts by sound. Stay quiet and survive until dawn.", B.fenjer, 5)
			end
		end)
	elseif bila == "Tragac" or bila == "Cuvar" then
		-- nazad na plac: crno dok ne stigneš u bazu
		zatamni(function()
			local p = pozicija()
			return p ~= nil and L.uBazi(p.X, p.Z, K)
		end, 4)
	end
end
LP:GetAttributeChangedSignal("TD_Uloga"):Connect(ulogaPromenjena)

------------------------------------------------------------------ faze
local function fazaPromenjena()
	local f = RK.faza()
	if f == "Plac" then
		ulogaURundi = ""
		skloniNatpis()
	elseif f == "Kraj" then
		local p = RK.pobednik()
		local opis: string
		if ulogaURundi == "Cuvar" then
			opis = if p == "Cuvar" then "You caught them all." else "They escaped you."
		elseif ulogaURundi == "Tragac" and RK.uloga() == "Tragac" then
			opis = if p == "Tragaci" then "You made it to dawn." else "No one made it to dawn."
		else
			opis = if p == "Tragaci" then "The hiders survived the night." else "No one made it to dawn."
		end
		if p == "Tragaci" then
			natpis("Dawn breaks", opis, B.pare, K.KRAJ_SEKUNDI + 1)
		else
			natpis("The Listener wins", opis, B.opasnost, K.KRAJ_SEKUNDI + 1)
		end
	elseif f == "Svitanje" and RK.uRundi() then
		natpis("Dawn is coming", "Hold on for 30 more seconds.", B.dan, 3)
	end
end
RK.Promena:Connect(function(ime: string)
	if ime == "TD_Runda_Faza" then
		fazaPromenjena()
	end
end)

------------------------------------------------------------------ svaki frejm (10x u sekundi)
local function osvezi()
	osveziPreskok()
	local f = RK.faza()
	local uRundi = RK.uRundi()
	local ostalo, ukupno = RK.preostaloTragaca()

	-- traka vremena
	if f == "Plac" then
		local c = RK.cekanje()
		if c ~= "" and LP:GetAttribute("TD_Preskace") == true then
			postaviTraku("t_dan", "You're sitting out", nil, f)
		elseif c ~= "" then
			postaviTraku("t_dan", "Waiting for players (" .. c .. ")", nil, f)
		else
			local s = RK.preostalo()
			postaviTraku(if s <= 10 then "t_sumrak" else "t_dan", "Night falls in", s, f)
		end
	elseif f == "Glasanje" then
		postaviTraku("t_sumrak", "Vote for tonight's woods", RK.preostalo(), f)
	elseif f == "Noc" then
		postaviTraku("t_noc", if uRundi then "Dawn in" else "Night in " .. imeBioma(RK.biom()), RK.doZore(), f)
	elseif f == "Svitanje" then
		postaviTraku("t_zora", "Dawn is breaking", RK.doZore(), f)
	elseif f == "Kraj" then
		postaviTraku("t_zora", if RK.pobednik() == "Tragaci" then "Dawn" else "Night is over", nil, f)
	else
		postaviTraku(nil, "", nil, f)
	end

	-- podnaslov
	local pod = ""
	if f == "Noc" or f == "Svitanje" then
		local u = RK.uloga()
		local tragaci = string.format("Hiders left: %d/%d", ostalo, ukupno)
		if u == "Cuvar" then
			pod = "The Listener  ·  " .. tragaci
		elseif u == "Tragac" then
			pod = "Hider  ·  " .. imeBioma(RK.biom()) .. "  ·  " .. tragaci
		else
			pod = "Waiting at camp for the next night  ·  " .. tragaci
		end
	end
	podnaslov.Text = pod
	podnaslov.Visible = pod ~= ""

	-- glasanje
	local opcije = RK.opcije()
	local glasaj = f == "Glasanje" and #opcije == 2 and LP:GetAttribute("TD_Preskace") ~= true
	glasanje.Visible = glasaj
	if glasaj then
		local glasovi = RK.glasovi()
		local moj = LP:GetAttribute("TD_Glas")
		for i, d in dugmad do
			d.biom = opcije[i]
			d.ime.Text = imeBioma(opcije[i])
			local n = glasovi[i] or 0
			d.glasovi.Text = if n == 1 then "1 vote" else tostring(n) .. " votes"
			local izabran = moj == opcije[i]
			d.ivica.Color = if izabran then B.fenjer else B.ivica
			d.ivica.Thickness = if izabran then 3 else 1.5
		end
	end

	-- granica bioma
	local blizu = false
	if uRundi and (f == "Noc" or f == "Svitanje") and RK.biom() ~= "" then
		local p = pozicija()
		if p then
			blizu = L.granica(RK.biom(), p.X, p.Z, K) ~= "Unutra"
		end
	end
	upozorenje.Visible = blizu
end

local akumulirano = 1
RunService.Heartbeat:Connect(function(dt)
	akumulirano += dt
	if akumulirano < 0.1 then
		return
	end
	akumulirano = 0
	osvezi()
end)
fazaPromenjena()
