--!strict
--[[
	SKRIVANJE  (ModuleScript "Skrivanje" u ServerScriptService.TillDawn.Skrivanje) — nit B skrivalice, samo server

	Uhvaćen tragač padne i puzi KonfigSkrivanja.PUZANJE_SEKUNDI (20 s). Drugi tragač ga digne
	(drži "Help up" blizu njega PODIZANJE_SEKUNDI) i on nastavlja bez posledica. Ako ga niko ne digne,
	ispada: zatamnjenje (UI.Hvatanje, remote Hvatanje) i vraćanje na svoj plac sa lootom koji je imao.
	Čuvar ne dira onog što puzi (obori vraća false). Dok ga neko diže, odbrojavanje stoji.

	API:
	  Skrivanje.pokreni()
	  Skrivanje.obori(igrac, cuvar: Player?) -> boolean    -- L zove kad zgrabi; false ako nije Tragac + Aktivan ili je izmakao
	  Skrivanje.izmakni = fn(igrac, cuvar) -> boolean        -- postavlja tema Powerupi (LastBreath)
	  Skrivanje.podigni(igrac, pomagac: Player?) -> boolean  -- (i za powerupe/Studio) odmah digne
	  Skrivanje.pomozi(pomagac, oboren, drzi: boolean)       -- počni/prekini dizanje (remote i botovi)
	  Skrivanje.ispadni(igrac)                               -- odmah ispada (i za Runda/Studio)
	  Skrivanje.stanje(igrac) -> "Aktivan" | "Pao" | "Ispao"
	Signali (Osnova.Signal):
	  Skrivanje.Oboren(igrac, cuvar: Player?)
	  Skrivanje.Podignut(igrac, pomagac: Player?)
	  Skrivanje.Ispao(igrac)                                 -- Runda sluša za kraj runde
	Atributi (Player):
	  TD_Stanje  "Aktivan" | "Pao" | "Ispao"   -- piše samo ova tema; vraća se na "Aktivan" kad se TD_Uloga promeni
	  TD_PaoDo   GetServerTimeNow() kad ispada (nil kad nije oboren; pomera se dok ga dižu)
	  TD_Dize    UserId onog ko ga upravo diže (nil = niko), TD_DizeOd = GetServerTimeNow() početka
	Humanoid atribut TD_Puzanje = množilac brzine dok puzi (BrzinaMnozilac ga prati).

	Studio: igrac:SetAttribute("TD_ProbaObori", true) sa servera -> taj igrač se obori (proba bez čuvara).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Signal = require(Osnova:WaitForChild("Signal"))
local Provera = require(Osnova:WaitForChild("Provera"))
local K = require(TD:WaitForChild("Skrivanje"):WaitForChild("KonfigSkrivanja"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))

local SSS_TD = SSS:WaitForChild("TillDawn")
local RemotesServer = require(SSS_TD:WaitForChild("Osnova"):WaitForChild("RemotesServer"))

local Skrivanje = {}
Skrivanje.Oboren = Signal.novi()
Skrivanje.Podignut = Signal.novi()
Skrivanje.Ispao = Signal.novi()
Skrivanje.izmakni = nil :: ((Player, Player?) -> boolean)? -- tema Powerupi (LastBreath): true = izmakao, nije oboren

local IME_CUVARA = "The Listener"

------------------------------------------------------------------ pomoćno
local function tema(ime: string): any
	local folder = SSS_TD:FindFirstChild(ime)
	local modul = folder and folder:FindFirstChild(ime)
	if modul and modul:IsA("ModuleScript") then
		local ok, m = pcall(require, modul)
		if ok then
			return m
		end
	end
	return nil
end

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function hrpOd(igrac: Player): BasePart?
	local lik = igrac.Character
	return lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humOd(igrac: Player): Humanoid?
	local lik = igrac.Character
	return lik and lik:FindFirstChildOfClass("Humanoid")
end

local function ziv(igrac: Player): boolean
	local h = humOd(igrac)
	return h ~= nil and h.Health > 0 and hrpOd(igrac) ~= nil
end

function Skrivanje.stanje(igrac: Player): string
	local s = igrac:GetAttribute("TD_Stanje")
	return if type(s) == "string" then s else "Aktivan"
end

-- Tragač u rundi; bez runde (proba) svako ko nije čuvar.
local function jeTragac(igrac: Player): boolean
	local uloga = igrac:GetAttribute("TD_Uloga")
	if workspace:GetAttribute("TD_Runda_Faza") == nil then
		return uloga ~= "Cuvar"
	end
	return uloga == "Tragac"
end

------------------------------------------------------------------ stanje oborenih
type Pao = { do_: number, pomagac: Player?, pomocOd: number, stariSkok: number?, stariSkokSnaga: number? }
local pali: { [Player]: Pao } = {}

local function kretanje(igrac: Player, puzi: boolean, p: Pao?)
	local h = humOd(igrac)
	if not h then
		return
	end
	if puzi then
		if p then
			p.stariSkok = h.JumpHeight
			p.stariSkokSnaga = h.JumpPower
		end
		h.JumpHeight = 0
		h.JumpPower = 0
		h:SetAttribute("TD_Puzanje", K.PUZANJE_BRZINA)
		h:SetAttribute("BrzinaMnozilac", K.PUZANJE_BRZINA)
	else
		if p and p.stariSkok then
			h.JumpHeight = p.stariSkok :: number
			h.JumpPower = p.stariSkokSnaga or h.JumpPower
		end
		h:SetAttribute("TD_Puzanje", nil)
		h:SetAttribute("BrzinaMnozilac", 1)
	end
end

local function prekiniPomoc(igrac: Player, p: Pao)
	if p.pomagac then
		p.pomagac = nil
		igrac:SetAttribute("TD_Dize", nil)
		igrac:SetAttribute("TD_DizeOd", nil)
	end
end

local function ocisti(igrac: Player)
	local p = pali[igrac]
	pali[igrac] = nil
	if p then
		prekiniPomoc(igrac, p)
		kretanje(igrac, false, p)
	end
	igrac:SetAttribute("TD_PaoDo", nil)
end

local function porukaTragacima(tekst: string, osim: Player)
	for _, t in Players:GetPlayers() do
		if t ~= osim and jeTragac(t) and Skrivanje.stanje(t) == "Aktivan" then
			RemotesServer.poruka(t, tekst, "Upozorenje", 4)
		end
	end
end

------------------------------------------------------------------ API
function Skrivanje.obori(igrac: Player, cuvar: Player?): boolean
	if not Ucesnici.odVrednosti(igrac) then
		return false
	end
	if pali[igrac] or Skrivanje.stanje(igrac) ~= "Aktivan" or not jeTragac(igrac) or not ziv(igrac) then
		return false
	end
	if Skrivanje.izmakni and Skrivanje.izmakni(igrac, cuvar) then
		return false
	end
	local p: Pao = { do_ = sada() + K.PUZANJE_SEKUNDI, pomagac = nil, pomocOd = 0 }
	pali[igrac] = p
	-- jelu/čučanj pusti (T5), pa puzi
	local Nosenje = tema("Nosenje")
	if Nosenje and type(Nosenje.nosi) == "function" and Nosenje.nosi(igrac) then
		pcall(Nosenje.ispusti, igrac, "Uhvacen")
	end
	igrac:SetAttribute("TD_Cucanj", nil)
	kretanje(igrac, true, p)
	igrac:SetAttribute("TD_PaoDo", p.do_)
	igrac:SetAttribute("TD_Stanje", "Pao")
	porukaTragacima(igrac.DisplayName .. " is down! Help them up.", igrac)
	Skrivanje.Oboren:Fire(igrac, cuvar)
	return true
end

function Skrivanje.podigni(igrac: Player, pomagac: Player?): boolean
	if not pali[igrac] then
		return false
	end
	ocisti(igrac)
	igrac:SetAttribute("TD_Stanje", "Aktivan")
	if pomagac then
		RemotesServer.poruka(igrac, pomagac.DisplayName .. " helped you up. Stay quiet!", "Info", 3)
		RemotesServer.poruka(pomagac, "You helped " .. igrac.DisplayName .. " up.", "Nagrada", 3)
	end
	Skrivanje.Podignut:Fire(igrac, pomagac)
	return true
end

function Skrivanje.ispadni(igrac: Player)
	if Skrivanje.stanje(igrac) == "Ispao" then
		return
	end
	ocisti(igrac)
	igrac:SetAttribute("TD_Stanje", "Ispao")
	Skrivanje.Ispao:Fire(igrac)
	if igrac.Parent == nil or Ucesnici.jeBot(igrac) then
		return -- bota sklanja Runda
	end
	-- Mild: mirno zatamnjenje (UI.Hvatanje), pa na plac dok je ekran taman
	igrac:SetAttribute("TD_Uhvacen", true)
	RemotesServer.posalji("Hvatanje", igrac, IME_CUVARA)
	task.delay(K.ZATAMNI_PRE_PLACA, function()
		if igrac.Parent == nil then
			return
		end
		local Plac = tema("Plac")
		local naPlac = Plac and Plac.naPlac
		local ok = false
		if type(naPlac) == "function" and ziv(igrac) then
			ok = pcall(naPlac, igrac)
		end
		if not ok then
			igrac:LoadCharacter()
		end
		task.delay(K.ZATAMNJENJE_POSLE, function()
			if igrac.Parent then
				igrac:SetAttribute("TD_Uhvacen", nil)
				if workspace:GetAttribute("TD_Runda_Faza") == nil then
					igrac:SetAttribute("TD_Stanje", "Aktivan") -- proba bez runde: odmah opet igra
				end
			end
		end)
	end)
end

------------------------------------------------------------------ pomoć (drži "Help up")
-- vOboren: Player ili bot (sa klijenta: model bota). Bot tragač zove isto ovo.
function Skrivanje.pomozi(pomagac: Player, vOboren: any, vDrzi: any)
	local oboren = Ucesnici.odVrednosti(vOboren)
	local drzi = Provera.bool(vDrzi)
	if not oboren or drzi == nil or oboren == pomagac then
		return
	end
	local p = pali[oboren]
	if not p then
		return
	end
	if not drzi then
		if p.pomagac == pomagac then
			prekiniPomoc(oboren, p)
		end
		return
	end
	if p.pomagac ~= nil and p.pomagac ~= pomagac then
		return -- već ga neko diže
	end
	if not jeTragac(pomagac) or Skrivanje.stanje(pomagac) ~= "Aktivan" or not ziv(pomagac) then
		return
	end
	local hrp = hrpOd(oboren)
	if not hrp or not Provera.blizu(pomagac, hrp.Position, K.DOMET_POMOCI) then
		return
	end
	p.pomagac = pomagac
	p.pomocOd = sada()
	oboren:SetAttribute("TD_Dize", pomagac.UserId)
	oboren:SetAttribute("TD_DizeOd", p.pomocOd)
end

------------------------------------------------------------------ nadzor (10x u sekundi)
local akum = 0
local function nadzor(dt: number)
	akum += dt
	if akum < 0.1 then
		return
	end
	akum = 0
	local t = sada()
	for igrac, p in pali do
		if igrac.Parent == nil then
			pali[igrac] = nil
			continue
		end
		local pom = p.pomagac
		if pom then
			local a, b = hrpOd(igrac), hrpOd(pom)
			local ok = a ~= nil
				and b ~= nil
				and pom.Parent ~= nil
				and ziv(pom)
				and Skrivanje.stanje(pom) == "Aktivan"
				and ((a :: BasePart).Position - (b :: BasePart).Position).Magnitude <= K.DOMET_POMOCI + K.POMOC_TOLERANCIJA
			if not ok then
				prekiniPomoc(igrac, p)
			elseif t - p.pomocOd >= K.PODIZANJE_SEKUNDI then
				Skrivanje.podigni(igrac, pom)
				continue
			else
				-- dok ga diže, odbrojavanje stoji
				local najmanje = t + 0.5
				if p.do_ < najmanje then
					p.do_ = najmanje
					igrac:SetAttribute("TD_PaoDo", p.do_)
				end
			end
		end
		if t >= p.do_ then
			Skrivanje.ispadni(igrac)
		end
	end
end

------------------------------------------------------------------ igrači
local function noviIgrac(igrac: Player)
	if igrac:GetAttribute("TD_Stanje") == nil then
		igrac:SetAttribute("TD_Stanje", "Aktivan")
	end
	-- nova uloga (početak/kraj runde) = čisto stanje
	igrac:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
		ocisti(igrac)
		igrac:SetAttribute("TD_Stanje", "Aktivan")
	end)
	igrac.CharacterAdded:Connect(function(lik)
		local h = lik:WaitForChild("Humanoid", 10) :: Humanoid?
		if not h then
			return
		end
		if pali[igrac] then
			-- novi lik dok je oboren (npr. reset): ispada
			Skrivanje.ispadni(igrac)
		end
		h.Died:Connect(function()
			if pali[igrac] then
				Skrivanje.ispadni(igrac)
			end
		end)
	end)
	if RunService:IsStudio() then
		igrac:GetAttributeChangedSignal("TD_ProbaObori"):Connect(function()
			if igrac:GetAttribute("TD_ProbaObori") == true then
				igrac:SetAttribute("TD_ProbaObori", nil)
				Skrivanje.obori(igrac, nil)
			end
		end)
	end
end

local pokrenut = false
function Skrivanje.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true
	RemotesServer.slusaj("Skrivanje_Pomoc", Skrivanje.pomozi, { poSekundi = 6, trebaProfil = false })
	for _, p in Players:GetPlayers() do
		noviIgrac(p)
	end
	Players.PlayerAdded:Connect(noviIgrac)
	Ucesnici.pratiBotove(noviIgrac)
	Players.PlayerRemoving:Connect(function(igrac)
		pali[igrac] = nil
		for o, p in pali do
			if p.pomagac == igrac then
				prekiniPomoc(o, p)
			end
		end
	end)
	RunService.Heartbeat:Connect(nadzor)
end

return Skrivanje
