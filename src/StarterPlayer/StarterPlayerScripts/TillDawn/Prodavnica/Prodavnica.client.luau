--!strict
--[[
	PRODAVNICA – KLIJENT  (LocalScript u StarterPlayerScripts.TillDawn.Prodavnica)

	Dugme "Shop" levo (samo na placu i samo kad server postavi TD_Shop) i prozor (izgled: ProdavnicaProzor).
	Ovde se ništa ne odlučuje: server proverava kupovinu i otvara Roblox prozor. Cene stižu sa Roblox-a.
	Kome Roblox ne dozvoljava plaćene slučajne nagrade (TD_ShopSreca nije true), vidi samo Game Pass-ove.
	VIP: zlatno ime i [VIP] u četu, natpis VIP iznad glave dok je igrač na placu (u šumi bi ga odao).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))
local Remotes = require(Osnova:WaitForChild("Remotes"))
local KonfigProfila = require(Osnova:WaitForChild("KonfigProfila"))
local K = require(TD:WaitForChild("Prodavnica"):WaitForChild("KonfigProdavnice"))
local L = require(TD:WaitForChild("Prodavnica"):WaitForChild("ProdavnicaLogika"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local OL = require(TD:WaitForChild("Otvaranje"):WaitForChild("OtvaranjeLogika"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Stil = require(UI:WaitForChild("Stil"))
local Hud = require(UI:WaitForChild("Hud"))
local Prozor = require(script.Parent:WaitForChild("ProdavnicaProzor"))

local LP = Players.LocalPlayer
local IME = "Prodavnica"
local ROBUX = utf8.char(0xE002)

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Prodavnica",
	DisplayOrder = 40,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	Enabled = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LP:WaitForChild("PlayerGui")) :: ScreenGui

local izabrana: string? = nil -- nil = početna strana sa karticama
local biom = KonfigProfila.BIOMI[1] :: string
local ceka = false -- zahtev je na putu do servera
local osvezi: () -> ()

------------------------------------------------------------------ cene

local cene: { [string]: number } = {}
local traze: { [string]: boolean } = {}

local function idZa(kljuc: string): (number, boolean)
	local x = K.PROIZVODI[kljuc]
	if x then
		return x.id, false
	end
	return K.PASOVI[kljuc] or 0, true
end

local function traziCenu(kljuc: string)
	local id, pas = idZa(kljuc)
	if id == 0 or cene[kljuc] or traze[kljuc] then
		return
	end
	traze[kljuc] = true
	task.spawn(function()
		local ok, info = pcall(function()
			return (MarketplaceService :: any):GetProductInfoAsync(id, if pas then Enum.InfoType.GamePass else Enum.InfoType.Product)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			cene[kljuc] = info.PriceInRobux
			osvezi()
		else
			task.wait(5) -- sledeće otvaranje prozora pokušava ponovo
		end
		traze[kljuc] = nil
	end)
end

------------------------------------------------------------------ prozor

local RAZLOZI = {
	Runda = "You can't shop during a night.",
	Zabranjeno = "This is not available for your account.",
	Ima = "You already have this.",
	RanacPun = "Your backpack is too full. Open or merge some trees first.",
	RedPun = "Too many players are waiting. Try again after the next night.",
	Uskoro = "Coming soon.",
	Proba = "Finish the test tutorial first.",
} :: { [string]: string }

local NA_DUGMETU = { Ima = "Owned", RanacPun = "Backpack full", RedPun = "Line is full", Zabranjeno = "Not available" } :: { [string]: string }

local prozor: any

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end

-- biom u kom je slikana kartica koja nije jela (jela ima svoj); isti je izabran kad se kartica otvori
local BIOM_KARTICE = { Starter = "Sever", Listener = "Sever", VelikiRanac = "Jug", VIP = "Zapad" } :: { [string]: string }
local CRVENA = Color3.fromRGB(255, 70, 76)

local function slikaStavke(s: K.Stavka, b: string): Prozor.Slika
	if s.id == "VelikiRanac" then
		return { biom = b, nivo = 1, boja = Color3.fromRGB(255, 176, 96), skin = "LogCarrierPack", slika = SlikeUI.skin("LogCarrierPack") }
	elseif s.id == "VIP" then
		return { biom = b, nivo = 1, boja = Stil.BOJE.zlato, skin = "StarjarLantern", zlatniFenjer = true, slika = SlikeUI.skin("StarjarLantern") }
	elseif s.id == "Listener" then
		return { biom = b, nivo = 1, boja = CRVENA, dole = 0.42, skin = "PineListener", slika = SlikeUI.skin("PineListener") }
	end
	return { jela = true, biom = b, nivo = s.nivo, boja = KO.BOJA_JELE[b] or Stil.BOJE.zlato }
end

local function vidljive(): { K.Stavka }
	local t: { K.Stavka } = {}
	local p = ProfilKlijent.pregled()
	for _, s in K.STAVKE do
		if s.id == "Starter" and p and p.starterKupljen then
			continue -- jednom u životu: posle kupovine ne zauzima vrh prodavnice
		end
		if s.pas or LP:GetAttribute("TD_ShopSreca") == true then
			table.insert(t, s)
		end
	end
	return t
end

local function razlogZa(kljuc: string): string?
	local p = ProfilKlijent.pregled()
	if not p then
		return "Runda"
	end
	if kljuc == "VIP" and LP:GetAttribute("TD_VIP") == true then
		return "Ima"
	end
	local uRedu = workspace:GetAttribute("TD_CuvarCeka")
	return L.smeDaKupi(p, kljuc, {
		uRundi = RK.uRundi(),
		sreca = LP:GetAttribute("TD_ShopSreca") == true,
		uRedu = if type(uRedu) == "number" then uRedu else 0,
	})
end

local function sanse(s: K.Stavka): ({ Prozor.Red }, { string })
	if not s.sanse then
		return {}, {}
	end
	local redovi: { Prozor.Red } = {}
	for _, i in OL.ishodi(biom, s.nivo) do
		local slika = if i.tip == "Skin" then SlikeUI.skin(i.id) else SlikeUI.powerup(i.id)
		if slika == "" then
			slika = SlikeUI.powerup(i.id) -- čula Listener-a su skinovi, a slika im je među powerupima
		end
		local pow = KP.powerup(i.id)
		table.insert(redovi, { tekst = i.ime, retkost = i.retkost, sansa = L.sansa(i.sansa), slika = slika, strana = if pow then pow.strana else nil })
	end
	local napomene: { string } = {}
	local p = ProfilKlijent.pregled()
	for _, x in OL.stanjePity(if p then p.pity else {}, biom) do
		table.insert(napomene, ("%s or better within %d %s"):format(x.retkost, x.preostalo, if x.preostalo == 1 then "open" else "opens"))
	end
	return redovi, napomene
end

-- cena sa Roblox-a; u Studiju predlog dok proizvod ne postoji
local function cenaBroj(kljuc: string): number?
	traziCenu(kljuc)
	if idZa(kljuc) == 0 and RunService:IsStudio() then
		return K.PREDLOG_CENA[kljuc]
	end
	return cene[kljuc]
end

-- šta piše na dugmetu; drugi podatak = može li da se klikne
local function cenaZa(kljuc: string, ispred: string): (string, boolean)
	local cena = cenaBroj(kljuc)
	local razlog = razlogZa(kljuc)
	if razlog then
		return NA_DUGMETU[razlog] or "Not now", false
	elseif cena then
		return ("%s%s%d"):format(ispred, ROBUX, cena), true
	elseif idZa(kljuc) == 0 then
		return ispred .. "Soon", false
	end
	return ispred .. "...", false
end

-- paketi novčića; "+32%" i "BEST VALUE" se računaju iz pravih cena, pa nikad ne lažu
local function paketi(s: K.Stavka): { Prozor.Paket }
	local t: { Prozor.Paket } = {}
	local prvi = s.kupi[1]
	local cena1 = cenaBroj(prvi)
	local najbolji, najvise = 0, 0
	for i, kljuc in s.kupi do
		local tekst, radi = cenaZa(kljuc, "")
		local cena = cenaBroj(kljuc)
		local visak = if cena and cena1 then L.visak(K.PROIZVODI[kljuc].novcici or 0, cena, K.PROIZVODI[prvi].novcici or 0, cena1) else 0
		if visak > najvise then
			najbolji, najvise = i, visak
		end
		table.insert(t, { kljuc = kljuc, broj = s.natpisi[i], cena = tekst, radi = radi, visak = visak, najbolji = false })
	end
	if najbolji > 0 then
		t[najbolji].najbolji = true
	end
	return t
end

-- popust Starter Pack-a prema najjeftinijem drugom načinu da se kupi isto toliko jela
local function nalepnica(): string
	local cena, jedna, pet = cenaBroj("Starter"), cenaBroj("Jela1"), cenaBroj("Jela5")
	local posto = if cena and jedna and pet then L.usteda(cena, L.brojJela("Starter") * math.min(jedna, pet / L.brojJela("Jela5"))) else 0
	return if posto > 0 then `SAVE\n{posto}%` else `{L.brojJela("Starter")}\nTREES`
end

local function pocetnaStrana(lista: { K.Stavka })
	local kartice: { Prozor.Kartica } = {}
	for _, s in lista do
		local b = s.biom or BIOM_KARTICE[s.id] or biom
		local cena, radi = cenaZa(s.kupi[1], "")
		local k: Prozor.Kartica = { id = s.id, vrsta = "Obicna", ime = s.ime, kratko = s.kratko, pozadina = SlikeUI.id("Glas_" .. b), slike = {}, cena = cena, radi = radi }
		if s.id == "Starter" then -- po jedna od svake jele koja stiže
			k.vrsta = "Starter"
			k.puta = L.brojJela("Starter") // #KonfigProfila.BIOMI
			k.nalepnica = nalepnica()
			for _, x in KonfigProfila.BIOMI do
				table.insert(k.slike, slikaStavke(s, x))
			end
		elseif s.id == "Novcici" then
			k.vrsta = "Novcici"
			k.paketi = paketi(s)
		else
			table.insert(k.slike, slikaStavke(s, b))
			if s.id == "VIP" then
				k.vrsta = "VIP"
				k.stavke = { "[VIP] " .. LP.DisplayName, "VIP badge at camp", "Golden lantern" }
			end
		end
		table.insert(kartice, k)
	end
	prozor.napuniPocetnu(kartice)
end

function osvezi()
	if not prozor.vidljiv() then
		return
	end
	local lista = vidljive()
	local s: K.Stavka? = nil
	for _, x in lista do
		if x.id == izabrana then
			s = x
		end
	end
	if not s then
		izabrana = nil
		pocetnaStrana(lista)
		return
	end

	local opis = s.opis
	if s.id == "Listener" then
		local r = LP:GetAttribute("TD_CuvarRed")
		if type(r) == "number" then
			opis = ("You are number %d in line to be The Listener."):format(r)
		end
	end

	local biomi = {}
	if s.sanse and not s.biom then
		for _, b in KonfigProfila.BIOMI do
			table.insert(biomi, { id = b, slika = SlikeUI.id("Glas_" .. b) })
		end
	end
	local dugmad: { Prozor.Dugme } = {}
	for i, kljuc in s.kupi do
		local tekst, radi = cenaZa(kljuc, s.natpisi[i] .. "  ")
		table.insert(dugmad, { kljuc = kljuc, tekst = tekst, radi = radi })
	end
	local redovi, napomene = sanse(s)
	prozor.napuni({
		ime = s.ime,
		opis = opis,
		slika = slikaStavke(s, biom),
		pozadina = SlikeUI.id("Glas_" .. biom),
		biomi = biomi,
		biom = biom,
		biomTekst = if s.id == "Starter"
			then `{L.brojJela("Starter") // #KonfigProfila.BIOMI} x {(KO.IME_JELE :: any)[biom] or biom}`
			else "If you play in " .. imeBioma(biom),
		sanse = redovi,
		napomene = napomene,
		dugmad = dugmad,
	})
end

local function pokazi(da: boolean)
	if da and (RK.uRundi() or LP:GetAttribute("TD_Shop") ~= true) then
		return
	end
	if prozor.vidljiv() == da then
		return
	end
	izabrana = nil
	prozor.pokazi(da)
	UIDogadjaji.OtvorenProzor:Fire(if da then IME else nil)
	osvezi()
end

local function kupi(kljuc: string)
	if ceka then
		return
	end
	ceka = true
	local ok, uspelo, razlog = pcall(function()
		return Remotes.funkcija("Prodavnica_Kupi"):InvokeServer(kljuc, biom)
	end)
	ceka = false
	if not ok or not uspelo then
		UIDogadjaji.Poruka:Fire(RAZLOZI[razlog] or "That didn't work. Try again.", "Upozorenje", 5)
	end
end

prozor = Prozor.napravi(gui, {
	-- Game Pass ima sve na kartici, pa klik odmah otvara Roblox prozor. Ostalo prvo pokaže šanse (Roblox pravilo).
	izaberi = function(id: string)
		for _, s in K.STAVKE do
			if s.id == id then
				if s.pas then
					local _, radi = cenaZa(s.kupi[1], "")
					if radi then
						kupi(s.kupi[1])
					end
					return
				end
				biom = s.biom or BIOM_KARTICE[id] or biom
			end
		end
		izabrana = id
		osvezi()
	end,
	nazad = function()
		izabrana = nil
		osvezi()
	end,
	biom = function(b: string)
		biom = b
		osvezi()
	end,
	kupi = kupi,
	zatvori = function()
		pokazi(false)
	end,
})

------------------------------------------------------------------ dugme levo

task.spawn(function()
	while not Hud.levo do
		task.wait(0.2)
	end
	local function klik()
		pokazi(not prozor.vidljiv())
	end
	local d: ImageButton
	if Stil.telefon() then
		local slika: Frame
		d, slika = Hud.plocica("Shop", 6, Hud.dugmad :: Frame, klik)
		SlikeUI.jela(slika, "Istok", 3, KO.BOJA_JELE.Istok)
	else
		d = Stil.dugmeSlika("d_jantar", { 0, 0, 148, 58 }, "", 1, Hud.levo, klik)
		d.LayoutOrder = 6
		Stil.napravi("UIScale", { Scale = 0.86 }, d)
		local jela = Stil.napravi("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.fromOffset(42, 55),
		}, d) :: Frame
		SlikeUI.jela(jela, "Istok", 1, KO.BOJA_JELE.Istok)
		Stil.slovo("Shop", { 44, 9, 90, 38 }, 26, d)
	end
	d.Name = "ProdavnicaDugme"
	local function vidi()
		d.Visible = LP:GetAttribute("TD_Shop") == true and not RK.uRundi()
	end
	LP:GetAttributeChangedSignal("TD_Shop"):Connect(vidi)
	LP:GetAttributeChangedSignal("TD_Uloga"):Connect(vidi)
	vidi()
end)

------------------------------------------------------------------ veze

ProfilKlijent.Promenjen:Connect(function()
	osvezi()
end)
for _, ime in { "TD_ShopSreca", "TD_VIP", "TD_CuvarRed" } do
	LP:GetAttributeChangedSignal(ime):Connect(function()
		osvezi()
	end)
end
workspace:GetAttributeChangedSignal("TD_CuvarCeka"):Connect(function()
	osvezi()
end)
UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	if ime ~= nil and ime ~= IME and prozor.vidljiv() then
		prozor.pokazi(false)
	end
end)
LP:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
	if RK.uRundi() then
		pokazi(false)
	end
end)

------------------------------------------------------------------ VIP

TextChatService.OnIncomingMessage = function(poruka: TextChatMessage): any
	local izvor = poruka.TextSource
	local igrac = izvor and Players:GetPlayerByUserId(izvor.UserId)
	if igrac and igrac:GetAttribute("TD_VIP") == true then
		local o = Instance.new("TextChatMessageProperties")
		o.PrefixText = ('<font color="#FFC95A">[VIP] %s</font>'):format(poruka.PrefixText)
		return o
	end
	return nil
end

local function znakVIP(igrac: Player)
	local lik = igrac.Character
	local glava = lik and lik:FindFirstChild("Head")
	local stari = glava and glava:FindFirstChild("TD_VIPZnak")
	local treba = igrac:GetAttribute("TD_VIP") == true and igrac:GetAttribute("TD_Uloga") == "Plac"
	if stari and not treba then
		stari:Destroy()
	elseif glava and treba and not stari then
		local b = Stil.napravi("BillboardGui", {
			Name = "TD_VIPZnak",
			Size = UDim2.fromOffset(60, 24),
			StudsOffset = Vector3.new(0, 3, 0),
			MaxDistance = 60,
		}, glava)
		Stil.cist("VIP", { 0, 0, 60, 24 }, 20, b, { TextColor3 = Stil.BOJE.zlato })
	end
end
task.spawn(function()
	while true do
		for _, igrac in Players:GetPlayers() do
			znakVIP(igrac)
		end
		task.wait(1)
	end
end)
