--!strict
--[[
	BOTOVI  (ModuleScript "Botovi" u ServerScriptService.TillDawn.Botovi) – samo server

	Botovi popune rundu do KonfigRunde.MIN_UCESNIKA (Nikola 19.12.). Uloge im deli Runda, isto kao igračima; prave se
	na početku svake noći i nestanu kad ispadnu ili kad se runda završi, pa ih sledeći pravi igrač sam zameni.

	  Botovi.pokreni()
	  Botovi.stvori(koliko) -> { Player }   -- zove Runda; usidreni visoko dok ih Runda ne postavi u biom
	  Botovi.ukloni(bot)                    -- zove Runda umesto vraćanja na plac
	  Botovi.ukloniSve()
	Mozak radi samo od Runda.Pocela dok bot ima ulogu: BotTragac ili BotCuvar. Kako glumi Player: BotIgrac.
	Studio atributi na workspace: TD_Runda_Botova = n (tačan broj botova), TD_Runda_Cuvar = "Bot" | "Igrac".
]]

local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SSS = game:GetService("ServerScriptService")

local Deljeno = RS:WaitForChild("TillDawn"):WaitForChild("Botovi")
local K = require(Deljeno:WaitForChild("KonfigBota"))
local L = require(Deljeno:WaitForChild("BotLogika"))
local BotIgrac = require(Deljeno:WaitForChild("BotIgrac"))
local Ucesnici = require(Deljeno:WaitForChild("Ucesnici"))
local BotKretanje = require(script.Parent:WaitForChild("BotKretanje"))
local BotLik = require(script.Parent:WaitForChild("BotLik"))
local BotTragac = require(script.Parent:WaitForChild("BotTragac"))
local BotCuvar = require(script.Parent:WaitForChild("BotCuvar"))
local SSS_TD = SSS:WaitForChild("TillDawn")
local Runda = require(SSS_TD:WaitForChild("Runda"):WaitForChild("Runda"))
local Nosenje = require(SSS_TD:WaitForChild("Nosenje"):WaitForChild("Nosenje"))

local OTKUCAJ = 0.125 -- s

local Botovi = {}

type Radi = { otkucaj: (dt: number) -> (), kretac: BotKretanje.Kretac, animiraj: ((brzina: number) -> ())?, kraj: (() -> ())?, uloga: string, greska: boolean }
local aktivni: { [Player]: Radi } = {}

local function folder(): Folder
	local f = workspace:FindFirstChild(K.FOLDER)
	if not f then
		local novi = Instance.new("Folder")
		novi.Name = K.FOLDER
		novi.Parent = workspace
		f = novi
	end
	return f :: Folder
end

function Botovi.stvori(koliko: number): { Player }
	local lista = {}
	for i = 1, koliko do
		local lik = BotLik.novi(i, L.ime(i, K))
		if not lik then
			break
		end
		lik:PivotTo(CFrame.new(i * 20, 2500, 0))
		CollectionService:AddTag(lik, K.OZNAKA)
		lik.Parent = folder()
		Ucesnici.prijavi(lik)
		table.insert(lista, BotIgrac.omotaj(lik))
	end
	return lista
end

local function ugasi(bot: Player)
	local r = aktivni[bot]
	if r then
		aktivni[bot] = nil
		if r.kraj then
			r.kraj()
		end
	end
end

function Botovi.ukloni(bot: Player)
	ugasi(bot)
	local lik = BotIgrac.model(bot)
	if lik then
		Ucesnici.odjavi(lik)
		lik:Destroy()
	end
end

function Botovi.ukloniSve()
	for _, b in Ucesnici.botovi() do
		Botovi.ukloni(b)
	end
end

local function pokreniMozak(bot: Player, biom: string)
	local lik = bot.Character
	local uloga = bot:GetAttribute("TD_Uloga")
	local koren = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not lik or not koren or aktivni[bot] then
		return
	end
	local kretac = BotKretanje.novi(lik)
	local r: any
	if uloga == "Cuvar" then
		local otkucaj, kraj = BotCuvar.novi(bot, kretac, biom)
		-- animacije pušta Cuvar (model The Listener)
		r = { otkucaj = otkucaj, kretac = kretac, animiraj = nil, kraj = kraj, uloga = uloga, greska = false }
	elseif uloga == "Tragac" then
		bot:SetAttribute("TD_Fenjer", true)
		task.spawn(Nosenje.dodajFenjer, bot, lik)
		r = { otkucaj = BotTragac.novi(bot, kretac, biom), kretac = kretac, animiraj = BotLik.animacije(lik), kraj = nil, uloga = uloga, greska = false }
	else
		return
	end
	aktivni[bot] = r :: Radi
	koren.Anchored = false
end

local akum = 0
local function korak(dt: number)
	akum += dt
	if akum < OTKUCAJ then
		return
	end
	local proteklo = akum
	akum = 0
	for bot, r in table.clone(aktivni) do
		if bot.Parent == nil then
			ugasi(bot)
			continue
		end
		local f = Runda.faza()
		local ok, greska = pcall(function()
			if (f == "Noc" or f == "Svitanje") and bot:GetAttribute("TD_Uloga") == r.uloga then
				r.otkucaj(proteklo)
			else
				r.kretac.stani()
			end
			r.kretac.korak(proteklo)
			if r.animiraj then
				local koren = (bot.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
				local v = koren.AssemblyLinearVelocity
				r.animiraj(Vector3.new(v.X, 0, v.Z).Magnitude)
			end
		end)
		if not ok and not r.greska then
			r.greska = true -- jednom po botu, da ne zatrpa Output
			warn("[TillDawn Botovi] " .. bot.Name .. ": " .. tostring(greska))
		end
	end
end

local pokrenut = false
function Botovi.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	task.spawn(BotLik.pripremi)
	Runda.Pocela:Connect(function(biom: string)
		for _, b in Ucesnici.botovi() do
			pokreniMozak(b, biom)
		end
	end)
	RunService.Heartbeat:Connect(korak)
end

return Botovi
