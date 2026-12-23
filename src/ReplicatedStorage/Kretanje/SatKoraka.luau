--[[
	SAT KORAKA  (ModuleScript "SatKoraka" u ReplicatedStorage.Kretanje) — SAMO KLIJENT

	Jedan zajednički ritam koraka. Faza se pomera za PREĐENI PUT / DUŽINU KORAKA, pa se ritam sam
	usporava kad lik uspori (nagib, dubok sneg) i staje kad stane. Iz njega idu: ljuljanje kamere,
	otisci u snegu, zvuk koraka (kasnije) i usklađivanje animacije tela.

	API (dogovor sa niti "telo i animacije"):
	  SatKoraka.UdaracStopala:Connect(function(stopalo: "L"|"R", pozicija: Vector3, brzina: number))
	      -- samo LOKALNI igrač, tačno kad stopalo udari u tlo
	  SatKoraka.Korak:Connect(function(lik: Model, stopalo: "L"|"R", pozicija: Vector3, brzina: number))
	      -- SVI likovi (lokalni + drugi igrači u blizini)
	  SatKoraka.Doskok:Connect(function(lik: Model, brzinaPada: number))
	  SatKoraka.Faza() -> 0..1 za ceo ciklus lokalnog lika (0 = L udara, 0.5 = R udara)
	  SatKoraka.DuzinaKoraka() -> studovi (jedan korak, ne ceo ciklus)
	  SatKoraka.Brzina() -> horizontalna brzina lokalnog lika
	  SatKoraka.prijaviKorak(lik, stopalo)
	      -- zove Animate skripta iz markera "Korak" za DRUGE igrače; od prvog poziva za taj lik
	      -- sat ga više ne računa iz brzine (nema duplih koraka)

	Atributi koje čita sa Humanoida lokalnog lika (postavlja ih KretanjeIgraca): Podloga ("Path",
	"Snow", "Drift", "Other"), Trci.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local P = require(script.Parent:WaitForChild("Podesavanja"))

------------------------------------------------------------------ mali signal (bez kopiranja tabela)
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ _f = {} }, Signal)
end
function Signal:Connect(fn)
	local f = self._f
	f[#f + 1] = fn
	return {
		Disconnect = function()
			local i = table.find(f, fn)
			if i then
				table.remove(f, i)
			end
		end,
	}
end
function Signal:Fire(...)
	for _, fn in ipairs(table.clone(self._f)) do
		task.spawn(fn, ...)
	end
end

local SatKoraka = {}
SatKoraka.UdaracStopala = Signal.new()
SatKoraka.Korak = Signal.new()
SatKoraka.Doskok = Signal.new()

if not RunService:IsClient() then
	return SatKoraka -- na serveru samo prazni signali
end

local LP = Players.LocalPlayer
local DALJINA_DRUGI = 150 -- drugi igrači dalje od ovoga se ne prate
local MIN_BRZINA = 0.8
local PRAG_PADA = 18 -- brzina naniže od koje se doskok računa

local likovi = {} -- lik -> stanje
local lokalno = nil -- stanje lokalnog lika

local function duzinaKoraka(brzina)
	local t = math.clamp((brzina - P.BrzinaHod) / math.max(P.BrzinaTrk - P.BrzinaHod, 1), 0, 1)
	local d = P.KorakHod + (P.KorakTrk - P.KorakHod) * t
	if brzina < P.BrzinaHod then
		-- sporije od hoda: kraći korak, ali ne ispod 60% (inače ritam postane prebrz)
		d *= math.max(0.6, brzina / P.BrzinaHod)
	end
	return d
end

local function dodaj(lik, igrac)
	local hum = lik:WaitForChild("Humanoid", 10)
	local root = lik:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root or not lik.Parent then
		return
	end
	local zrak = RaycastParams.new()
	zrak.FilterType = Enum.RaycastFilterType.Exclude
	zrak.FilterDescendantsInstances = { lik }
	zrak.IgnoreWater = true
	local st = {
		lik = lik,
		igrac = igrac,
		lokalni = igrac == LP,
		hum = hum,
		root = root,
		zrak = zrak,
		faza = 0.38, -- prvi udarac (R na 0.5) dođe brzo posle kretanja
		duzina = P.KorakHod,
		brzina = 0,
		oznake = false, -- Animate javlja korake sama
		uVazduhu = false,
		minVy = 0,
		stajao = 1,
	}
	likovi[lik] = st
	if st.lokalni then
		lokalno = st
	end
	lik.AncestryChanged:Connect(function(_, p)
		if not p then
			likovi[lik] = nil
			if lokalno == st then
				lokalno = nil
			end
		end
	end)
end

local function pratiIgraca(p)
	if p.Character then
		task.spawn(dodaj, p.Character, p)
	end
	p.CharacterAdded:Connect(function(c)
		task.spawn(dodaj, c, p)
	end)
end
for _, p in ipairs(Players:GetPlayers()) do
	pratiIgraca(p)
end
Players.PlayerAdded:Connect(pratiIgraca)
-- kopija čuvara (powerup Phantom Twin): da je po koracima ne razlikuju od pravog
do
	local CS = game:GetService("CollectionService")
	CS:GetInstanceAddedSignal("TD_Dvojnik"):Connect(function(lik)
		task.spawn(dodaj, lik, nil)
	end)
	for _, lik in CS:GetTagged("TD_Dvojnik") do
		task.spawn(dodaj, lik, nil)
	end
end
-- botovi (tema TillDawn.Botovi): isti koraci kao kod igrača
task.spawn(function()
	local td = game:GetService("ReplicatedStorage"):WaitForChild("TillDawn", 60)
	local f = td and td:WaitForChild("Botovi", 60)
	if f then
		require(f:WaitForChild("Ucesnici")).pratiBotove(function(bot)
			pratiIgraca(bot)
		end)
	end
end)

local function pozicijaStopala(st, stopalo)
	local lik = st.lik
	local deo = stopalo == "L" and (lik:FindFirstChild("LeftFoot") or lik:FindFirstChild("Left Leg"))
		or (lik:FindFirstChild("RightFoot") or lik:FindFirstChild("Right Leg"))
	if deo then
		local cf = deo.CFrame
		return cf.Position - cf.UpVector * (deo.Size.Y / 2)
	end
	local r = st.root.CFrame
	local strana = stopalo == "L" and -0.5 or 0.5
	return (r * CFrame.new(strana, -(st.hum.HipHeight + st.root.Size.Y / 2), 0)).Position
end

local function naTlu(st)
	if st.lokalni then
		return st.hum.FloorMaterial ~= Enum.Material.Air
	end
	local dole = st.hum.HipHeight + st.root.Size.Y / 2 + 0.7
	return workspace:Raycast(st.root.Position, Vector3.new(0, -dole, 0), st.zrak) ~= nil
end

local function udarac(st, stopalo)
	local poz = pozicijaStopala(st, stopalo)
	SatKoraka.Korak:Fire(st.lik, stopalo, poz, st.brzina)
	if st.lokalni then
		SatKoraka.UdaracStopala:Fire(stopalo, poz, st.brzina)
	end
end

local function korakSata(st, dt, kamPoz)
	local root = st.root
	if not root.Parent or st.hum.Health <= 0 then
		return
	end
	if not st.lokalni and kamPoz and (root.Position - kamPoz).Magnitude > DALJINA_DRUGI then
		return
	end
	local v = root.AssemblyLinearVelocity
	local hor = Vector3.new(v.X, 0, v.Z).Magnitude
	st.brzina = hor
	local tlo = naTlu(st)

	-- doskok
	if not tlo then
		st.uVazduhu = true
		st.minVy = math.min(st.minVy, v.Y)
	elseif st.uVazduhu then
		st.uVazduhu = false
		if st.minVy < -PRAG_PADA then
			SatKoraka.Doskok:Fire(st.lik, -st.minVy)
			st.faza = 0.4 -- posle doskoka sledeći korak (R) dolazi brzo
		end
		st.minVy = 0
	end

	st.duzina = duzinaKoraka(math.max(hor, 1))

	if not tlo or hor < MIN_BRZINA then
		st.stajao += dt
		return
	end
	if st.stajao > 0.3 then
		-- kreće iz mesta: prvi udarac posle ~1/4 koraka, ne pola ciklusa
		local f = st.faza % 0.5
		if f < 0.38 then
			st.faza = math.floor(st.faza * 2) / 2 + 0.38
		end
	end
	st.stajao = 0
	if st.oznake then
		-- korake javlja animacija; sat ipak vodi fazu (za Faza())
		st.faza = (st.faza + hor * dt / (2 * st.duzina)) % 1
		return
	end
	local stara = st.faza
	local nova = stara + hor * dt / (2 * st.duzina)
	if stara < 0.5 and nova >= 0.5 then
		udarac(st, "R")
	end
	if nova >= 1 then
		udarac(st, "L")
		if nova >= 1.5 then
			udarac(st, "R") -- (samo pri jako niskom FPS)
		end
	end
	st.faza = nova % 1
end

RunService:BindToRenderStep("SatKoraka", Enum.RenderPriority.Input.Value + 1, function(dt)
	dt = math.min(dt, 0.1)
	local kam = workspace.CurrentCamera
	local kp = kam and kam.CFrame.Position
	for _, st in pairs(likovi) do
		korakSata(st, dt, kp)
	end
end)

------------------------------------------------------------------ javno
function SatKoraka.Faza()
	return lokalno and lokalno.faza or 0
end
function SatKoraka.DuzinaKoraka()
	return lokalno and lokalno.duzina or P.KorakHod
end
function SatKoraka.Brzina()
	return lokalno and lokalno.brzina or 0
end
function SatKoraka.FazaLika(lik)
	local st = likovi[lik]
	return st and st.faza or 0
end
function SatKoraka.prijaviKorak(lik, stopalo)
	local st = likovi[lik]
	if not st then
		return
	end
	st.oznake = true
	udarac(st, stopalo == "L" and "L" or "R")
end

return SatKoraka
