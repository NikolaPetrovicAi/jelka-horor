--!strict
--[[
	PROBA ČUVARA (samo Studio). Klijent: StarterPlayerScripts.TillDawn.Cuvar.ProbaStudio (taster L i N).
	Igrač postane The Listener usred bioma, bez runde i bez drugih igrača; ponovo L = nazad na plac.
	Player atribut TD_Proba = true: Runda ga ne vraća u bazu i ne uvlači u rundu.
	Na ~2 s se pošalju lažni talasi zvuka oko njega, da se vidi kako izgleda kad čuje tragača.
]]

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local SSS_TD = SSS:WaitForChild("TillDawn")
local RemotesServer = require(SSS_TD:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Cuvar = require(script.Parent:WaitForChild("Cuvar"))
local Runda = require(SSS_TD:WaitForChild("Runda"):WaitForChild("Runda"))
local Plac = (require :: any)(SSS_TD:WaitForChild("Plac"):WaitForChild("Plac"))
local KR = require(RS:WaitForChild("TillDawn"):WaitForChild("Runda"):WaitForChild("KonfigRunde"))

local biomi: { [Player]: number } = {}
local radi: { [Player]: boolean } = {}

local function uBiom(p: Player)
	Runda.probaUBiom(p, KR.BIOMI[biomi[p] or 1])
end

local function promeni(p: Player)
	if p:GetAttribute("TD_Proba") == true then
		Cuvar.skini(p)
		p:SetAttribute("TD_Proba", nil)
		Plac.naPlac(p)
		return
	end
	p:SetAttribute("TD_Proba", true)
	if Runda.uloga(p) ~= "Plac" then
		-- solo runda je već počela: izađi iz nje i sačekaj da se povratak na plac završi
		if Runda.uloga(p) == "Tragac" then
			Runda.ispadni(p, "Proba")
			task.wait(KR.PRELAZ_SEKUNDI + 1)
		else
			p:SetAttribute("TD_Proba", nil)
			RemotesServer.poruka(p, "You already are The Listener in this round.", "Info", 4)
			return
		end
	end
	uBiom(p)
	Cuvar.postavi(p)
end

RemotesServer.slusaj("Cuvar_ProbaStudio", function(p: Player, sta: any)
	if radi[p] then
		return
	end
	radi[p] = true
	local ok, greska = pcall(function()
		if sta == "Listener" then
			promeni(p)
		elseif sta == "Biom" and p:GetAttribute("TD_Proba") == true then
			biomi[p] = (biomi[p] or 1) % #KR.BIOMI + 1
			uBiom(p)
		end
	end)
	radi[p] = nil
	if not ok then
		warn("[ProbaStudio] " .. tostring(greska))
	end
end, { poSekundi = 2, rafal = 3, trebaProfil = false })

Players.PlayerRemoving:Connect(function(p)
	biomi[p] = nil
	radi[p] = nil
end)

local rnd = Random.new()
local krug = 0
while true do
	task.wait(2)
	krug += 1
	for _, p in Cuvar.cuvari() do
		local kor = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if kor and p:GetAttribute("TD_Proba") == true then
			local u, r = rnd:NextNumber(0, math.pi * 2), rnd:NextNumber(20, 45)
			Cuvar.probaTalas(kor.Position + Vector3.new(math.cos(u) * r, -2, math.sin(u) * r), rnd:NextNumber(0.2, 1))
			if krug % 4 == 0 then -- svakih 8 s: naizmenično pucanje jele i trag, izdaleka
				local u2, r2 = rnd:NextNumber(0, math.pi * 2), rnd:NextNumber(150, 300)
				RemotesServer.posalji("Cuvar_Znak", p, if krug % 8 == 0 then "Trag" else "Pucanje", kor.Position + Vector3.new(math.cos(u2) * r2, 0, math.sin(u2) * r2))
			end
		end
	end
end
