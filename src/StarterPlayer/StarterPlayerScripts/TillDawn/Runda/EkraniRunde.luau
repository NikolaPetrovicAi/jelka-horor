--!strict
--[[
	EKRANI RUNDE  (ModuleScript pored RundaHud) – klijent, samo izgled

	Slika preko celog ekrana (Nikola 29.12., skica ekrani_v2): uloga na početku noći i kraj runde.
	Desno je slika, levo naslov i ploča sa tekstom. Ništa se ne pritiska i kretanje radi i dok ekran stoji.

	  local E = Ekrani.napravi()
	  E.uloga("Tragac" | "Cuvar", pravilo, trajanje)      pravilo = koliko čuvar mora da uhvati
	  E.kraj("Tragaci" | "Cuvar", opis, spisak, trajanje) spisak = RK.ishod()
	  E.skloni()                                          odmah krene da bledi
	Dok ekran stoji, LocalPlayer ima atribut TD_EkranRunde = true (samo na klijentu).
	Slike nagrada crta Ranac/NagradePrikaz, a ovde dobiju mesto dole desno na ekranu kraja.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KR = require(TD:WaitForChild("Ranac"):WaitForChild("KonfigRanca"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local NagradePrikaz = require(script.Parent.Parent:WaitForChild("Ranac"):WaitForChild("NagradePrikaz"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local LP = Players.LocalPlayer

local MERA = Vector2.new(890, 500) -- mere skice; ekran se skalira tako da ovo uvek stane
local LEVO, SIRINA = 40, 460
local BLEDI = TweenInfo.new(0.6)
local CRVENA = Color3.fromRGB(255, 122, 100)
local UVECAJ = 1.06 -- slika se polako približava dok stoji
local REDOVA = 5 -- u jednoj koloni spiska; preko toga dve kolone
local VISINA_REDA = 29
local OKVIR = 80 -- debljina okvira ploče kao na ploči ove visine (viša ploča bi imala predebeo okvir)

local STANJA: { [string]: { tekst: string, papir: Color3, tamno: Color3 } } = {
	Preziveo = { tekst = "Survived", papir = Color3.fromRGB(38, 92, 42), tamno = Color3.fromRGB(150, 214, 140) },
	Uhvacen = { tekst = "Caught", papir = B.crvenilo, tamno = CRVENA },
	Otisao = { tekst = "Left", papir = Color3.fromRGB(96, 74, 54), tamno = Color3.fromRGB(190, 176, 160) },
	Cuvar = { tekst = "The Listener", papir = Color3.fromRGB(96, 74, 54), tamno = B.zlato },
}

export type Ekrani = {
	uloga: (u: string, pravilo: string, trajanje: number) -> (),
	kraj: (pobednik: string, opis: string, spisak: { RK.Ishod }, trajanje: number) -> (),
	skloni: () -> (),
}

local M = {}

function M.napravi(): Ekrani
	local gui = Stil.napravi("ScreenGui", {
		Name = "TillDawn_EkranRunde",
		DisplayOrder = 55, -- iznad HUD-a i prozora, ispod nagrada (60), otvaranja (90) i hvatanja (100)
		ScreenInsets = Enum.ScreenInsets.None,
		ResetOnSpawn = false,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, LP:WaitForChild("PlayerGui")) :: ScreenGui

	local slika = Stil.napravi("ImageLabel", {
		Name = "Slika",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Crop,
	}, gui) :: ImageLabel
	-- levo tamnije, da se tekst čita na svakoj slici
	local senka = Stil.napravi("Frame", {
		Name = "Senka",
		Size = UDim2.fromScale(0.62, 1),
		BackgroundColor3 = Color3.fromRGB(8, 7, 12),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, gui) :: Frame
	Stil.napravi("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.6, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, senka)

	-- platno u merama skice, razvučeno na ceo ekran
	local platno = Stil.napravi("Frame", {
		Name = "Platno",
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, gui) :: Frame
	local skala = Stil.napravi("UIScale", {}, platno) :: UIScale
	local function namesti()
		local e = gui.AbsoluteSize
		if e.X < 10 or e.Y < 10 then
			return -- pri učitavanju je ekran 1x1
		end
		local s = math.min(e.X / MERA.X, e.Y / MERA.Y)
		skala.Scale = s
		platno.Size = UDim2.fromOffset(e.X / s, e.Y / s)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(namesti)
	namesti()

	local blok = Stil.napravi("CanvasGroup", {
		Name = "Blok",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, LEVO, 0.5, 0),
		Size = UDim2.fromOffset(SIRINA, MERA.Y),
		BackgroundTransparency = 1,
	}, platno) :: CanvasGroup
	local mestoNagrada = Stil.napravi("Frame", {
		Name = "MestoNagrada",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(356, 130),
		BackgroundTransparency = 1,
	}, platno) :: Frame

	-- slike unapred: prva noć ne sme da počne praznim ekranom
	local function ucitaj(slike: { string })
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, slike :: any)
		end)
	end
	ucitaj({ SlikeUI.id("Ekran_Hide"), SlikeUI.id("Ekran_Listener"), SlikeUI.id("Ekran_Zora") })

	local broj = 0
	local vezaPU: RBXScriptConnection? = nil

	local function skloni()
		if not gui.Enabled then
			return
		end
		broj += 1
		local moj = broj
		LP:SetAttribute("TD_EkranRunde", nil)
		NagradePrikaz.postaviMesto(nil) -- kartice ostanu još malo na placu
		TweenService:Create(slika, BLEDI, { ImageTransparency = 1, BackgroundTransparency = 1 }):Play()
		TweenService:Create(senka, BLEDI, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(blok, BLEDI, { GroupTransparency = 1 }):Play()
		task.delay(BLEDI.Time, function()
			if moj == broj then
				gui.Enabled = false
			end
		end)
	end

	-- prazan levi blok; delovi se ređaju odozgo, ceo blok je u sredini visine
	local function otvori(ime: string, trajanje: number): Frame
		broj += 1
		local moj = broj
		if vezaPU then
			vezaPU:Disconnect()
			vezaPU = nil
		end
		blok:ClearAllChildren()
		local kolona = Stil.napravi("Frame", {
			Name = "Kolona",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, blok) :: Frame
		Stil.napravi("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8),
		}, kolona)
		slika.Image = SlikeUI.id(ime)
		slika.Size = UDim2.fromScale(1, 1)
		slika.ImageTransparency = 1
		slika.BackgroundTransparency = 1
		senka.BackgroundTransparency = 1
		blok.GroupTransparency = 1
		gui.Enabled = true
		LP:SetAttribute("TD_EkranRunde", true)
		TweenService:Create(slika, BLEDI, { ImageTransparency = 0, BackgroundTransparency = 0 }):Play()
		TweenService:Create(senka, BLEDI, { BackgroundTransparency = 0 }):Play()
		TweenService:Create(blok, BLEDI, { GroupTransparency = 0 }):Play()
		TweenService:Create(slika, TweenInfo.new(trajanje + 1, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(UVECAJ, UVECAJ) }):Play()
		task.delay(trajanje, function()
			if moj == broj then
				skloni()
			end
		end)
		return kolona
	end

	local function naslov(tekst: string, velicina: number, visina: number, boja: Color3, red: number, kolona: Frame)
		Stil.cist(tekst, { 0, 0, SIRINA, visina }, velicina, kolona, {
			LayoutOrder = red,
			TextColor3 = boja,
			TextXAlignment = Enum.TextXAlignment.Left,
			LineHeight = 0.9,
		})
	end

	local function uloga(u: string, pravilo: string, trajanje: number)
		local cuvar = u == "Cuvar"
		local kolona = otvori(if cuvar then "Ekran_Listener" else "Ekran_Hide", trajanje)
		if cuvar then
			naslov("You are\nThe Listener", 62, 118, CRVENA, 1, kolona)
		else
			naslov("Hide", 100, 96, B.pare, 1, kolona)
		end
		local pravila = if cuvar
			then { "You are blind. Hunt by sound.", pravilo }
			else { "Stay quiet. The Listener hears you.", `Take up to {KR.PO_RUNDI} trees.`, "Last until dawn." }
		local visina = #pravila * 30 + 34
		local ploca = Stil.plocaSlika(if cuvar then "pl_tamna" else "pl_papir", OKVIR, {
			Name = "Pravila",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(370, visina),
		}, kolona)
		for i, p in pravila do
			local t = Stil.slovo(p, { 26, 17 + (i - 1) * 30, 318, 30 }, 26, ploca, {
				TextColor3 = if cuvar then B.slonovaca else B.mastilo,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, cuvar)
			if not cuvar then
				Stil.debelo(t, 0.4)
			end
		end

		-- izabrani powerup; server ga upiše tek kad noć počne
		local pPloca = Stil.plocaSlika(if cuvar then "pl_crvena" else "pl_koza", 60, {
			Name = "Powerup",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(250, 60),
			Visible = false,
		}, kolona)
		local ikona = Stil.napravi("ImageLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(18, 8),
			Size = UDim2.fromOffset(44, 44),
			ScaleType = Enum.ScaleType.Fit,
		}, pPloca) :: ImageLabel
		Stil.slovo("Your powerup", { 72, 8, 166, 18 }, 17, pPloca, { TextXAlignment = Enum.TextXAlignment.Left })
		local ime = Stil.slovo("", { 72, 25, 166, 26 }, 25, pPloca, { TextXAlignment = Enum.TextXAlignment.Left })
		local function osvezi()
			local p = KP.powerup(LP:GetAttribute("TD_PU"))
			pPloca.Visible = p ~= nil
			if p then
				ikona.Image = SlikeUI.powerup(p.id)
				ime.Text = p.ime
			end
		end
		vezaPU = LP:GetAttributeChangedSignal("TD_PU"):Connect(osvezi)
		osvezi()
	end

	local function kraj(pobednik: string, opis: string, spisak: { RK.Ishod }, trajanje: number)
		local zora = pobednik == "Tragaci"
		local kolona = otvori(if zora then "Ekran_Zora" else "Ekran_Listener", trajanje)
		NagradePrikaz.postaviMesto(mestoNagrada)
		naslov(if zora then "Dawn breaks" else "The Listener wins", if zora then 72 else 54, 72, if zora then B.pare else CRVENA, 1, kolona)
		Stil.cist(opis, { 0, 0, SIRINA, 28 }, 26, kolona, { LayoutOrder = 2, TextXAlignment = Enum.TextXAlignment.Left })
		if #spisak == 0 then
			return
		end

		local kolone = if #spisak > REDOVA then 2 else 1
		local redova = math.min(#spisak, REDOVA)
		local sirina = if kolone == 2 then SIRINA else 340
		local visina = redova * VISINA_REDA + 34
		local ploca = Stil.plocaSlika(if zora then "pl_papir" else "pl_tamna", OKVIR, {
			Name = "Spisak",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(sirina, visina),
		}, kolona)
		local sirinaKolone = (sirina - 48 - (kolone - 1) * 18) / kolone
		local stanjeSirina = if kolone == 2 then 86 else 116
		for i, x in spisak do
			if i > REDOVA * 2 then
				break
			end
			local lx = 24 + (i - 1) // REDOVA * (sirinaKolone + 18)
			local y = 17 + (i - 1) % REDOVA * VISINA_REDA
			local s = STANJA[x.stanje] or STANJA.Otisao
			local ja = x.id == LP.UserId
			local t = Stil.slovo(if ja then "You" else x.ime, { lx, y, sirinaKolone - stanjeSirina - 6, VISINA_REDA }, if kolone == 2 then 19 else 24, ploca, {
				TextColor3 = if zora then B.mastilo elseif ja then B.zlato else B.slonovaca,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, not zora)
			local d = Stil.slovo(s.tekst, { lx + sirinaKolone - stanjeSirina, y, stanjeSirina, VISINA_REDA }, if kolone == 2 then 17 else 23, ploca, {
				TextColor3 = if zora then s.papir else s.tamno,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, not zora)
			if zora then
				Stil.debelo(t, if ja then 0.7 else 0.3)
				Stil.debelo(d, 0.3)
			end
		end
	end

	return { uloga = uloga, kraj = kraj, skloni = skloni }
end

return M
