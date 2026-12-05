-- Animate (LocalScript) -> StarterPlayer.StarterCharacterScripts, ime MORA biti "Animate"
-- (tada Roblox ne ubacuje svoju podrazumevanu Animate skriptu).
-- Hod/trčanje se mešaju po brzini (12 -> 20), umoran hod po atributu "Umor",
-- korak prati ReplicatedStorage.Kretanje.SatKoraka. Težine i brzine se repliciraju drugima.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lik = script.Parent
local humanoid = lik:WaitForChild("Humanoid") :: Humanoid
local koren = lik:WaitForChild("HumanoidRootPart") :: BasePart
local animator = humanoid:WaitForChild("Animator") :: Animator
local P = require(ReplicatedStorage:WaitForChild("Telo"):WaitForChild("TeloPodesavanja"))

local SatKoraka = nil
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("Kretanje", 30)
	local modul = folder and folder:WaitForChild("SatKoraka", 30)
	if modul then
		local ok, m = pcall(require, modul)
		if ok then SatKoraka = m end
	end
end)

local Players = game:GetService("Players")
local igrac = Players.LocalPlayer

-- Glavni paket: atribut igrača "PaketHoda" (birač u Studiju) ili P.GLAVNI_PAKET
local function izabraniPaket(): string
	local a = igrac and igrac:GetAttribute(P.ATRIBUT_PAKETA or "PaketHoda")
	if type(a) == "string" and P.PAKETI[a] and P.PAKETI[a].walk then return a end
	return P.GLAVNI_PAKET
end
local imePaketa = izabraniPaket()
local paket = P.PAKETI[imePaketa]
local umorni = P.PAKETI[P.UMORNI_PAKET]

local function ucitaj(id: string, prioritet: Enum.AnimationPriority, petlja: boolean): AnimationTrack
	local a = Instance.new("Animation")
	a.AnimationId = id
	local t = animator:LoadAnimation(a)
	t.Priority = prioritet
	t.Looped = petlja
	return t
end

local Core, Idle, Move, Action = Enum.AnimationPriority.Core, Enum.AnimationPriority.Idle,
	Enum.AnimationPriority.Movement, Enum.AnimationPriority.Action

-- Petlje kojima se samo menja težina (pretapanje)
local T = {
	idle = ucitaj(paket.idle[1], Core, true),
	idle2 = ucitaj(paket.idle[2] or paket.idle[1], Core, true),
	umorIdle = ucitaj(umorni.idle[1], Core, true),
	walk = ucitaj(paket.walk, Move, true),
	run = ucitaj(paket.run, Move, true),
	umorWalk = ucitaj(umorni.walk, Move, true),
	climb = ucitaj(paket.climb, Move, true),
	swim = ucitaj(paket.swim or paket.walk, Move, true),
	swimidle = ucitaj(paket.swimidle or paket.idle[1], Core, true),
	fall = ucitaj(paket.fall, Move, true),
	sit = ucitaj(P.SEDENJE, Move, true),
}
local skok = ucitaj(paket.jump, Action, false)
local alat = ucitaj(P.ALAT, Idle, true)

-- Trake koje dolaze iz glavnog paketa (menjaju se kad se izabere drugi paket)
local IZ_PAKETA = {
	idle = function(p) return p.idle[1] end,
	idle2 = function(p) return p.idle[2] or p.idle[1] end,
	walk = function(p) return p.walk end,
	run = function(p) return p.run end,
	climb = function(p) return p.climb or P.PAKETI[P.GLAVNI_PAKET].climb end,
	swim = function(p) return p.swim or p.walk end,
	swimidle = function(p) return p.swimidle or p.idle[1] end,
	fall = function(p) return p.fall or P.PAKETI[P.GLAVNI_PAKET].fall end,
}

-- AdjustSpeed/AdjustWeight se šalju drugim igračima, pa ih zovemo samo kad se vrednost primetno promeni
local poslato: {[AnimationTrack]: {number}} = {}
local function brzinaTr(tr: AnimationTrack, s: number)
	local p = poslato[tr] or {1, 1}; poslato[tr] = p
	if math.abs(s - p[1]) > 0.03 * math.max(p[1], 0.1) then tr:AdjustSpeed(s); p[1] = s end
end
local function tezinaTr(tr: AnimationTrack, w: number)
	local p = poslato[tr] or {1, 1}; poslato[tr] = p
	if math.abs(w - p[2]) > 0.02 or (w <= 0.001 and p[2] > 0.001) then tr:AdjustWeight(w, 0); p[2] = w end
end

local tezina: {[string]: number} = {}
for ime in T do tezina[ime] = 0 end

local function postavi(ime: string, w: number, dt: number)
	local tr = T[ime]
	local novo = tezina[ime] + (w - tezina[ime]) * (1 - math.exp(-dt * P.PRELAZ))
	if novo < 0.01 and w < 0.01 then novo = 0 end
	tezina[ime] = novo
	if novo > 0 then
		if not tr.IsPlaying then
			tr:Play(0.1, math.max(novo, 0.01), 1)
			poslato[tr] = {1, math.max(novo, 0.01)}
		end
		tezinaTr(tr, math.max(novo, 0.001))
	elseif tr.IsPlaying then
		tr:Stop(0.1)
	end
end

-- Pomeraj brzine animacije tako da udarac stopala prati SatKoraka
local function ispravkaFaze(ime: string): number
	if not SatKoraka or not SatKoraka.Faza then return 1 end
	local tr = T[ime]
	if not tr.IsPlaying or tr.Length <= 0 then return 1 end
	local ok, faza = pcall(SatKoraka.Faza)
	if not ok or type(faza) ~= "number" then return 1 end
	local cilj = (faza + P.FAZA_POMAK[ime]) % 1
	local sada = (tr.TimePosition / tr.Length) % 1
	local greska = (cilj - sada + 0.5) % 1 - 0.5 -- -0.5..0.5
	return 1 + math.clamp(greska * 2, -P.FAZA_SNAGA, P.FAZA_SNAGA)
end

local function skala(brzina: number, prirodno: number): number
	return math.clamp(brzina / prirodno, P.MIN_SKALA, P.MAX_SKALA)
end

-- Brzina hoda/trka/umornog hoda: iz SatKoraka (ciklus animacije = KORAKA_U_CIKLUSU koraka sata),
-- a dok to nije spremno, iz PRIRODNO tabele.
local function skalaKoraka(ime: string, brzina: number): number
	local tr = T[ime]
	if P.PRIRODNO_AUTO and SatKoraka and SatKoraka.DuzinaKoraka and tr.Length > 0 then
		local ok, d = pcall(SatKoraka.DuzinaKoraka)
		if ok and type(d) == "number" and d > 0 then
			local koraka = (P.KORAKA_U_CIKLUSU and P.KORAKA_U_CIKLUSU[ime]) or 2
			return math.clamp(tr.Length * brzina / (koraka * d), P.MIN_SKALA, P.MAX_SKALA)
		end
	end
	return skala(brzina, P.PRIRODNO[ime])
end

-- Skok: jednokratno, pa pad
local stanje = humanoid:GetState()
humanoid.StateChanged:Connect(function(_, novo)
	stanje = novo
	if novo == Enum.HumanoidStateType.Jumping then
		skok:Play(0.1, 1, 1)
	end
end)

-- Alat u ruci
lik.ChildAdded:Connect(function(c) if c:IsA("Tool") and c.RequiresHandle then alat:Play(0.1) end end)
lik.ChildRemoved:Connect(function(c) if c:IsA("Tool") and not lik:FindFirstChildOfClass("Tool") then alat:Stop(0.1) end end)

-- Povremeno druga idle varijanta (gleda oko sebe)
local idleBroj = 1
local idleVeze: {RBXScriptConnection} = {}
local function vezaIdle()
	for _, c in idleVeze do c:Disconnect() end
	idleVeze = {
		T.idle.DidLoop:Connect(function()
			idleBroj = (math.random() < 0.15) and 2 or 1
		end),
		T.idle2.DidLoop:Connect(function() idleBroj = 1 end),
	}
end
vezaIdle()

-- Promena glavnog paketa uživo (birač hoda u Studiju)
local function promeniPaket(ime: string)
	local novi = P.PAKETI[ime]
	if not novi or not novi.walk or ime == imePaketa then return end
	imePaketa = ime
	for kljuc, izvor in IZ_PAKETA do
		local stara = T[kljuc]
		local tr = ucitaj(izvor(novi), stara.Priority, true)
		local w = tezina[kljuc]
		if w > 0 then
			tr:Play(0.15, math.max(w, 0.01), stara.Speed)
			poslato[tr] = {stara.Speed, math.max(w, 0.01)}
		end
		stara:Stop(0.15)
		poslato[stara] = nil
		T[kljuc] = tr
		task.delay(0.3, function() stara:Destroy() end)
	end
	local stariSkok = skok
	skok = ucitaj(novi.jump or P.PAKETI[P.GLAVNI_PAKET].jump, Action, false)
	stariSkok:Stop(0)
	stariSkok:Destroy()
	vezaIdle()
	print("[Animate] Walk pack: " .. ime)
end
if igrac then
	igrac:GetAttributeChangedSignal(P.ATRIBUT_PAKETA or "PaketHoda"):Connect(function()
		promeniPaket(izabraniPaket())
	end)
end

local S = Enum.HumanoidStateType
RunService.Heartbeat:Connect(function(dt)
	if humanoid.Health <= 0 then return end
	local v = koren.AssemblyLinearVelocity
	local hor = Vector3.new(v.X, 0, v.Z).Magnitude
	local umor = humanoid:GetAttribute("Umor")
	umor = type(umor) == "number" and umor or 0
	local u = math.clamp((umor - P.UMOR_PRAG) / (1 - P.UMOR_PRAG), 0, 1) * P.UMOR_MAX_TEZINA

	local w = {}
	for ime in T do w[ime] = 0 end

	if stanje == S.Seated then
		w.sit = 1
	elseif stanje == S.Climbing then
		w.climb = 1
		brzinaTr(T.climb, math.clamp(v.Y / 6, -1.5, 1.5))
	elseif stanje == S.Swimming then
		if hor > 1 then w.swim = 1; brzinaTr(T.swim, skala(hor, 8)) else w.swimidle = 1 end
	elseif stanje == S.Freefall or stanje == S.Jumping or stanje == S.FallingDown then
		w.fall = skok.IsPlaying and 0 or 1
	elseif hor > 0.5 then
		local t = math.clamp((hor - P.HOD - 0.5) / (P.TRCANJE - P.HOD - 0.5), 0, 1) -- 0.5 mrtva zona: na 12 svira samo hod
		local hodTezina = 1 - t
		w.walk = hodTezina * (1 - u)
		w.umorWalk = hodTezina * u
		w.run = t
		brzinaTr(T.walk, skalaKoraka("walk", hor) * ispravkaFaze("walk"))
		brzinaTr(T.run, skalaKoraka("run", hor) * ispravkaFaze("run"))
		brzinaTr(T.umorWalk, skalaKoraka("umorWalk", hor) * ispravkaFaze("umorWalk"))
	else
		local stav = 1 - u
		if idleBroj == 2 then w.idle2 = stav else w.idle = stav end
		w.umorIdle = u
	end

	for ime, cilj in w do postavi(ime, cilj, dt) end
end)
