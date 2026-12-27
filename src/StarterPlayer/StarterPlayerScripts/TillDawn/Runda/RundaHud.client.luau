--!strict
--[[
	RUNDA HUD  (LocalScript u StarterPlayerScripts.TillDawn.Runda) – nit R

	Sve što igrač vidi o rundi (sav tekst na engleskom):
	  - gore u sredini: tajmer faze ("Night falls in 0:21", "Dawn in 2:31", "Dawn is breaking 0:21"),
	    ispod uloga i koliko tragača je ostalo;
	  - glasanje na placu (modul Glasanje pored ove skripte);
	  - na početku noći veliki natpis uloge; na kraju ekran pobede;
	  - dugme "Skip next round" na placu, a u rundi "Leave round" (dva pritiska; na PC-u taster K);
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
local Glasanje = require(script.Parent:WaitForChild("Glasanje"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local preskociRemote = Remotes.dogadjaj("Runda_Preskoci")

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end

------------------------------------------------------------------ ekran
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Runda",
	DisplayOrder = 12,
	ScreenInsets = Enum.ScreenInsets.None, -- crno ide preko celog ekrana, i pored izreza na telefonu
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
Stil.napravi("UIScale", { Scale = if Stil.telefon() then 0.66 else 0.8 }, tajmerPloca)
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

-- uloga i preostali tragači: čist tekst bez podloge
local podnaslov = Stil.cist("", { 0, 0, 440, 22 }, 18, vrh, { Name = "Uloga", LayoutOrder = 2, Visible = false })

-- preskakanje runde
local preskociDugme = Stil.dugmePloca("pl_koza", 38, {
	Name = "Preskoci",
	LayoutOrder = 4,
	Size = if Stil.telefon() then UDim2.fromOffset(158, 36) else UDim2.fromOffset(204, 38),
	Visible = false,
}, "", if Stil.telefon() then 17 else 18, vrh)
local preskociTekst = Stil.natpisDugmeta(preskociDugme)
local preskociPloca = "pl_koza"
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
		preskociTekst.Text = (if pita then "Leave? Press again" else "Leave round") .. taster
	else
		pitanjeDo = 0
		preskociTekst.Text = (if preskace then "Join next round" else "Skip next round") .. taster
	end
	local ploca = if pita then "pl_crvena" elseif preskace then "pl_zlatna" else "pl_koza"
	if ploca ~= preskociPloca then
		preskociPloca = ploca
		Stil.obuci(preskociDugme, ploca, 38)
	end
end

-- glasanje: prozor u ovoj koloni, između uloge i dugmeta za preskakanje
local glasanje = Glasanje.napravi(vrh, 3)
preskociDugme.Activated:Connect(function()
	if not glasanje.tekSkupljeno() then
		pritisnutPreskok()
	end
end)

-- velik natpis u sredini (uloga na početku noći, pobeda na kraju)
local veliki = Stil.velikiNatpis({
	Name = "Sredina",
	AnchorPoint = Vector2.new(0.5, 0),
	Visible = false,
}, gui)
local sredina = veliki.okvir
Stil.dodajSkalu(sredina, Stil.VELIKI_NATPIS)
-- Natpis stoji ispod cele kolone (sat, uloga, "Leave round") i ispod jedne poruke, koja ide odmah posle kolone.
local MESTO_PORUKE = 46
local poruke: GuiObject? = nil -- kolona poruka (UI/Poruke); natpis se spusti kad ih ima više
local function namestiSredinu()
	local f = Stil.faktor()
	local dno = vrh.AbsolutePosition.Y + vrh.AbsoluteSize.Y - gui.AbsolutePosition.Y
	local zeljeno = gui.AbsoluteSize.Y * 0.36 - Stil.VELIKI_NATPIS.Y / 2 * f
	local y = math.max(zeljeno, dno + MESTO_PORUKE * f)
	if poruke and poruke.AbsoluteSize.Y > 0 then
		y = math.max(y, poruke.AbsolutePosition.Y + poruke.AbsoluteSize.Y - gui.AbsolutePosition.Y)
	end
	y = math.min(y, gui.AbsoluteSize.Y - Stil.VELIKI_NATPIS.Y * f - 4)
	sredina.Position = UDim2.new(0.5, 0, 0, math.ceil(y))
end
task.spawn(function()
	local ui = LP:WaitForChild("PlayerGui"):WaitForChild("TillDawn_UI")
	local p = ui:FindFirstChild("Poruke", true)
	while not p do
		task.wait(0.5)
		p = ui:FindFirstChild("Poruke", true)
	end
	poruke = p :: GuiObject
	p:GetPropertyChangedSignal("AbsoluteSize"):Connect(namestiSredinu)
	p:GetPropertyChangedSignal("AbsolutePosition"):Connect(namestiSredinu)
	namestiSredinu()
end)
vrh:GetPropertyChangedSignal("AbsoluteSize"):Connect(namestiSredinu)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(namestiSredinu)
Stil.Promenjeno:Connect(namestiSredinu)
namestiSredinu()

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
local CRVENA = Color3.fromRGB(255, 122, 100) 
local natpisBroj = 0
local function natpis(naslov: string, opis: string, boja: Color3, trajanje: number?)
	natpisBroj += 1
	local moj = natpisBroj
	veliki.postavi(naslov, opis, boja)
	sredina.Visible = true
	sredina.GroupTransparency = 1
	local info = TweenInfo.new(0.6)
	TweenService:Create(sredina, info, { GroupTransparency = 0 }):Play()
	if trajanje then
		task.delay(trajanje, function()
			if moj ~= natpisBroj then
				return
			end
			TweenService:Create(sredina, info, { GroupTransparency = 1 }):Play()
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
				local _, treba = RK.uhvacenoTragaca()
				local _, ukupno = RK.preostaloTragaca()
				local cilj = if treba > 0 and treba < ukupno then `Catch {treba} of {ukupno} before dawn.` else "Catch them all before dawn."
				natpis("You are The Listener", "You are blind. Hunt them by sound. " .. cilj, CRVENA, 5)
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
		local uhvaceno, treba = RK.uhvacenoTragaca()
		local ostalo, ukupno = RK.preostaloTragaca()
		local neko = uhvaceno < ukupno and ostalo > 0 -- čuvar je pobedio sa pola, neko je ipak dočekao zoru
		local opis: string
		if ulogaURundi == "Cuvar" then
			opis = if p == "Cuvar"
				then (if neko then `You caught {uhvaceno} of {ukupno}.` else "You caught them all.")
				elseif treba < ukupno then `You caught {uhvaceno}. You needed {treba}.`
				else "They escaped you."
		elseif ulogaURundi == "Tragac" and RK.uloga() == "Tragac" then
			opis = if p == "Tragaci"
				then "You made it to dawn."
				elseif neko then (if LP:GetAttribute("TD_Stanje") == "Pao" then "Too many hiders were caught." else "You survived, but too many were caught.")
				else "No one made it to dawn."
		else
			opis = if p == "Tragaci" then "The hiders survived the night." elseif neko then "Too many hiders were caught." else "No one made it to dawn."
		end
		if p == "Tragaci" then
			natpis("Dawn breaks", opis, B.pare, K.KRAJ_SEKUNDI + 1)
		else
			natpis("The Listener wins", opis, CRVENA, K.KRAJ_SEKUNDI + 1)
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
		postaviTraku("t_sumrak", "Vote", RK.preostalo(), f)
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
		local uhvaceno, treba = RK.uhvacenoTragaca()
		local tragaci = if treba > 0 and treba < ukupno
			then string.format("Caught: %d/%d", uhvaceno, treba) -- čuvaru je dovoljno `treba`
			else string.format("Hiders left: %d/%d", ostalo, ukupno)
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
	glasanje.osvezi(f == "Glasanje" and #RK.opcije() == 2 and LP:GetAttribute("TD_Preskace") ~= true)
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
