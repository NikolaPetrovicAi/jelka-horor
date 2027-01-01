--!strict
--[[
	PRODAVNICA  (ModuleScript "Prodavnica" u ServerScriptService.TillDawn.Prodavnica) — samo server

	Kupovina za Robux. JEDINO mesto u igri koje sme da postavi MarketplaceService.ProcessReceipt.
	Tok: klijent traži Prodavnica_Kupi(kljuc, biom) -> server proveri i otvori Roblox prozor -> Roblox javi plaćanje
	(ProcessReceipt) -> profil se promeni i SAČUVA -> tek onda PurchaseGranted. Ako čuvanje ne uspe, Roblox javlja ponovo,
	a profil.kupovine pamti PurchaseId, pa se ništa ne isporuči dvaput.

	  Prodavnica.pokreni()
	  Prodavnica.uzmiCuvara(lista) -> Player?      Runda: ko je na redu za "Be The Listener" (troši kupovinu); nil = niko

	Atributi igrača: TD_Shop = vidi prodavnicu; TD_ShopSreca = Roblox mu dozvoljava plaćene slučajne nagrade;
	TD_VIP = ima VIP; TD_CuvarRed = koji je u redu za Listener-a. workspace TD_CuvarCeka = koliko ih čeka.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Provera = require(Osnova:WaitForChild("Provera"))
local KonfigProfila = require(Osnova:WaitForChild("KonfigProfila"))
local K = require(TD:WaitForChild("Prodavnica"):WaitForChild("KonfigProdavnice"))
local L = require(TD:WaitForChild("Prodavnica"):WaitForChild("ProdavnicaLogika"))
local SpajanjeLogika = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local TutorijalLogika = require(TD:WaitForChild("Tutorijal"):WaitForChild("TutorijalLogika"))

local TDS = SSS:WaitForChild("TillDawn")
local Profili = require(TDS:WaitForChild("Osnova"):WaitForChild("Profili"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))

local M = {}

local PROVERE_PASA = { 0, 2, 5, 15, 30 } -- s; Roblox ume da kasni sa potvrdom da je pas kupljen

local pokrenut = false
local prosliKupljen = false -- prošla noć je bila kupljena: sledeća ide na sreću, da i ostali budu čuvar

local kljucPoId: { [number]: string } = {}
for kljuc, x in K.PROIZVODI do
	if x.id ~= 0 then
		kljucPoId[x.id] = kljuc
	end
end

local function uRundi(igrac: Player): boolean
	local u = igrac:GetAttribute("TD_Uloga")
	return u == "Tragac" or u == "Cuvar"
end

------------------------------------------------------------------ red za Listener-a

local function red(): { Player }
	local cekaju = {}
	for _, igrac in Players:GetPlayers() do
		local p = Profili.dohvati(igrac)
		if p and p.cuvarZeton > 0 then
			table.insert(cekaju, { ko = igrac, od = p.cuvarZeton })
		end
	end
	return L.red(cekaju)
end

local function osveziRed()
	local r = red()
	workspace:SetAttribute("TD_CuvarCeka", #r)
	for _, igrac in Players:GetPlayers() do
		igrac:SetAttribute("TD_CuvarRed", table.find(r, igrac))
	end
end

function M.uzmiCuvara(lista: { any }): Player?
	local pravih = 0
	for _, x in lista do
		if typeof(x) == "Instance" then
			pravih += 1
		end
	end
	if prosliKupljen and pravih > 1 then
		prosliKupljen = false
		return nil
	end
	prosliKupljen = false
	for _, igrac in red() do
		local p = Profili.dohvati(igrac)
		-- prva noć u životu je uvek tragač (tutorijal); kupovina čeka sledeću
		if p and table.find(lista, igrac) and not TutorijalLogika.prvaRunda(p.tutorijal) then
			Profili.izmeni(igrac, function(q)
				q.cuvarZeton = 0
			end)
			prosliKupljen = true
			osveziRed()
			return igrac
		end
	end
	return nil
end

------------------------------------------------------------------ isporuka

-- "Finish now": za koje mesto je igrač otvorio kupovinu. Ako je jela u međuvremenu sama porasla (ili je igrač ponovo
-- ušao u igru), plaćeno ostaje u profilu (zavrsenja) i sledeće dugme je besplatno.
local zaMesto: { [Player]: number } = {}

local function iskoristiZavrsenje(igrac: Player, p: any, n: number?): boolean
	if n and p.zavrsenja > 0 and SpajanjeLogika.zavrsi(p.mesta[tostring(n)], os.time()) then
		p.zavrsenja -= 1
		return true
	end
	return false
end

local function javi(igrac: Player, kljuc: string)
	local x = K.PROIZVODI[kljuc]
	if x and x.zavrsi then
		local p = Profili.dohvati(igrac)
		local ceka = p ~= nil and p.zavrsenja > 0
		RemotesServer.poruka(igrac, if ceka then "Thank you! Your next Finish now is paid." else "Thank you! Your tree is ready.", "Nagrada", 6)
	elseif x and x.cuvar then
		RemotesServer.poruka(igrac, "Thank you! You will be The Listener soon.", "Nagrada", 6)
	elseif x and x.novcici then
		RemotesServer.poruka(igrac, ("Thank you! You got %d coins."):format(x.novcici), "Nagrada", 6)
	else
		local n = L.brojJela(kljuc)
		RemotesServer.poruka(igrac, if n == 1 then "Thank you! Your tree is in your backpack." else ("Thank you! %d trees are in your backpack."):format(n), "Nagrada", 6)
	end
end

-- true = isporučeno i zapisano (sad ili ranije)
local function isporuci(igrac: Player, kljuc: string, kupovinaId: string): boolean
	if not Profili.cekaj(igrac, 30) or Profili.uProbi(igrac) then
		return false -- probni profil se ne čuva: Roblox će javiti ponovo
	end
	local ishod = "Nepoznato"
	Profili.izmeni(igrac, function(p)
		ishod = L.isporuci(p, kljuc, kupovinaId, os.time(), function()
			return HttpService:GenerateGUID(false)
		end)
		if ishod == "Novo" and K.PROIZVODI[kljuc].zavrsi then
			iskoristiZavrsenje(igrac, p, zaMesto[igrac])
			zaMesto[igrac] = nil
		end
	end)
	if ishod == "Nepoznato" then
		return false
	end
	if ishod == "Novo" then
		javi(igrac, kljuc)
		osveziRed()
	end
	return Profili.sacuvajSada(igrac)
end

local function racun(info: any): Enum.ProductPurchaseDecision
	local jos = Enum.ProductPurchaseDecision.NotProcessedYet
	if info.Status ~= nil and not string.find(tostring(info.Status), "Open") then
		return jos
	end
	local kljuc = kljucPoId[info.ProductId]
	local igrac = Players:GetPlayerByUserId(info.PlayerId)
	if not kljuc then
		warn("[TillDawn Prodavnica] nepoznat proizvod " .. tostring(info.ProductId))
		return jos
	end
	if not igrac then
		return jos
	end
	local ok, uspelo = pcall(isporuci, igrac, kljuc, tostring(info.PurchaseId))
	if not ok then
		warn("[TillDawn Prodavnica] isporuka: " .. tostring(uspelo))
	end
	return if ok and uspelo then Enum.ProductPurchaseDecision.PurchaseGranted else jos
end

------------------------------------------------------------------ Game Pass-ovi

local function primeniPas(igrac: Player, kljuc: string, ima: boolean)
	if kljuc == "VIP" then
		igrac:SetAttribute("TD_VIP", if ima then true else nil)
	elseif kljuc == "VelikiRanac" then
		local p = Profili.dohvati(igrac)
		if p and p.velikiRanac ~= ima then
			Profili.izmeni(igrac, function(q)
				q.velikiRanac = ima
			end)
		end
	end
end

-- nil = Roblox ne odgovara (ostaje kako je bilo)
local function imaPas(igrac: Player, id: number): boolean?
	local ok, ima = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, igrac.UserId, id)
	return if ok then ima else nil
end

local function proveriPas(igrac: Player, kljuc: string, id: number)
	for _, pauza in { 0, 2, 5 } do
		task.wait(pauza)
		local ima = if id == 0 then false else imaPas(igrac, id)
		if ima ~= nil then
			primeniPas(igrac, kljuc, ima)
			return
		end
	end
end

-- Klijent može da slaže da je kupio, zato se uvek pita Roblox.
local function pasKupljen(igrac: Player, id: number, kupio: boolean)
	if not kupio then
		return
	end
	for kljuc, pasId in K.PASOVI do
		if pasId ~= 0 and pasId == id then
			for _, pauza in PROVERE_PASA do
				task.wait(pauza)
				if not igrac.Parent then
					return
				end
				if imaPas(igrac, id) then
					primeniPas(igrac, kljuc, true)
					RemotesServer.poruka(igrac, "Thank you! Your pass is active.", "Nagrada", 6)
					return
				end
			end
			RemotesServer.poruka(igrac, "Your pass will be active when you rejoin.", "Info", 8)
			return
		end
	end
end

------------------------------------------------------------------ zahtev klijenta

local function kupi(igrac: Player, kljuc_: any, biom_: any): (boolean, string?)
	local kljuc = Provera.string(kljuc_, 30)
	local biom = Provera.izbor(biom_, KonfigProfila.BIOMI :: any)
	local p = Profili.dohvati(igrac)
	if not kljuc or not biom or not p or igrac:GetAttribute("TD_Shop") ~= true then
		return false, "Zahtev"
	end
	local proizvod, pasId = K.PROIZVODI[kljuc], K.PASOVI[kljuc]
	if (not proizvod and not pasId) or (proizvod and proizvod.zavrsi and not zaMesto[igrac]) then
		return false, "Zahtev"
	end
	if Profili.uProbi(igrac) then
		return false, "Proba"
	end
	if kljuc == "VIP" and igrac:GetAttribute("TD_VIP") == true then
		return false, "Ima"
	end
	local razlog = L.smeDaKupi(p, kljuc, {
		uRundi = uRundi(igrac),
		sreca = igrac:GetAttribute("TD_ShopSreca") == true,
		uRedu = #red(),
	})
	if razlog then
		return false, razlog
	end
	if proizvod and proizvod.jele > 0 then
		Profili.izmeni(igrac, function(q)
			q.prodavnicaBiom = biom
		end)
	end
	local id = if proizvod then proizvod.id else pasId
	if id == 0 then
		if not RunService:IsStudio() then
			return false, "Uskoro"
		end
		-- samo Studio: proizvod još ne postoji na sajtu, odglumi uspešnu kupovinu
		if proizvod then
			return isporuci(igrac, kljuc, "Studio_" .. HttpService:GenerateGUID(false)), nil
		end
		primeniPas(igrac, kljuc, true)
		return true, nil
	end
	if proizvod then
		MarketplaceService:PromptProductPurchase(igrac, id)
	else
		MarketplaceService:PromptGamePassPurchase(igrac, id)
	end
	return true, nil
end

-- "Finish now" na jeli koja raste. Ako je već plaćeno (zavrsenja), troši to, inače otvara kupovinu.
local function zavrsi(igrac: Player, mesto_: any): (boolean, string?)
	local n = Provera.ceoBroj(mesto_, 1, KonfigProfila.MESTA_MAX)
	local p = Profili.dohvati(igrac)
	if not n or not p then
		return false, "Zahtev"
	end
	if uRundi(igrac) then
		return false, "Runda"
	end
	local m = p.mesta[tostring(n)]
	if not m or m.kraj <= os.time() then
		return false, "Gotovo"
	end
	if p.zavrsenja > 0 then
		local ok = false
		Profili.izmeni(igrac, function(q)
			ok = iskoristiZavrsenje(igrac, q, n)
		end)
		return ok, nil
	end
	zaMesto[igrac] = n
	return kupi(igrac, "Zavrsi", p.prodavnicaBiom)
end

------------------------------------------------------------------ pokretanje

local function smeDaVidi(igrac: Player): boolean
	return K.UKLJUCENA or RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and igrac.UserId == game.CreatorId)
end

-- Ako Roblox ne odgovori, jele se ne nude (bolje nego da ih kupi neko kome je zabranjeno).
local function proveriSrecu(igrac: Player)
	for _, pauza in { 0, 3, 10 } do
		task.wait(pauza)
		if not igrac.Parent then
			return
		end
		local ok, pravila = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, igrac)
		if ok and type(pravila) == "table" then
			igrac:SetAttribute("TD_ShopSreca", pravila.ArePaidRandomItemsRestricted == false)
			return
		end
	end
end

local function igracUsao(igrac: Player)
	igrac:SetAttribute("TD_Shop", smeDaVidi(igrac))
	task.spawn(proveriSrecu, igrac)
	if not Profili.cekaj(igrac, 60) then
		return
	end
	osveziRed()
	for kljuc, id in K.PASOVI do
		task.spawn(proveriPas, igrac, kljuc, id)
	end
end

function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	MarketplaceService.ProcessReceipt = racun
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(pasKupljen)
	RemotesServer.odgovaraj("Prodavnica_Kupi", kupi, { poSekundi = 1, rafal = 3 })
	RemotesServer.odgovaraj("Prodavnica_Zavrsi", zavrsi, { poSekundi = 1, rafal = 3 })
	Players.PlayerAdded:Connect(igracUsao)
	for _, igrac in Players:GetPlayers() do
		task.spawn(igracUsao, igrac)
	end
	Players.PlayerRemoving:Connect(function(igrac)
		zaMesto[igrac] = nil
		task.delay(1, osveziRed)
	end)
end

return M
