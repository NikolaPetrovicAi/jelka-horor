--!strict
--[[
	JURNJAVA  (ModuleScript "Jurnjava" u ServerScriptService.TillDawn.Cuvar) — samo server

	Juriš preko mape (Nikola 27.12., kao Jason): čuvar izabere mesto na mapi i brzo projuri dotle, iz prvog lica.
	Važi i za pravog igrača (remote Cuvar_Juri) i za bota (BotCuvar). Klijent samo traži mesto; ostalo je ovde:
	  - sme: noć ili svitanje (ili proba), spreman, ne stoji posle hvatanja/promašaja/zvona, nije pod zemljom;
	  - mesto mora biti u biomu; traži se slobodno tlo do MESTO_KRUG studova od njega;
	  - koren je Anchored i pomera ga server po tlu, kroz drveće. Model se ne vidi i ne hvata (Cuvar.juri);
	  - tragači čuju i vide samo dolazak i sneg za njim (klijent JurnjavaVid, atribut lika TD_Juri);
	  - Deafening Bell ga prekine: stane tu gde je i odstoji svoje.
	Brojke: KonfigCuvara.JURI. Hlađenje: igrač atribut TD_JuriSpremno = GetServerTimeNow() od kad opet može.

	  Jurnjava.pokreni()
	  Jurnjava.spremna(igrac) -> boolean
	  Jurnjava.kreni(igrac, x, z) -> (boolean, razlog?)   razlog = tekst za igrača (engleski)
	  Signali: Jurnjava.Pocela(igrac, trajanje), Jurnjava.Stigao(igrac)
]]

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local TDS = SSS:WaitForChild("TillDawn")
local Signal = require(TD:WaitForChild("Osnova"):WaitForChild("Signal"))
local K = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local L = require(TD:WaitForChild("Cuvar"):WaitForChild("CuvarLogika"))
local KR = require(TD:WaitForChild("Runda"):WaitForChild("KonfigRunde"))
local RL = require(TD:WaitForChild("Runda"):WaitForChild("RundaLogika"))
local Ucesnici = require(TD:WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Cuvar = require(script.Parent:WaitForChild("Cuvar"))

local J = K.JURI

local M = {}
M.Pocela = Signal.novi()
M.Stigao = Signal.novi()

type Juris = {
	lik: Model,
	koren: BasePart,
	put: { Vector3 }, -- tačke na tlu, jednako razmaknute
	smer: Vector3,
	od: number, -- GetServerTimeNow() polaska
	trajanje: number,
	visina: number, -- koren iznad tla
}
local jurisi: { [Player]: Juris } = {}

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function faza(): string
	local f = workspace:GetAttribute("TD_Runda_Faza")
	return if type(f) == "string" then f else ""
end

local function naPocetku(): number
	local n = workspace:GetAttribute("TD_Runda_Ukupno")
	return if type(n) == "number" then n else 0
end

local function broj(igrac: Player, ime: string): number
	local v = igrac:GetAttribute(ime)
	return if type(v) == "number" then v else 0
end

local function biomZa(igrac: Player, x: number, z: number): string
	local b = workspace:GetAttribute("TD_Runda_Biom")
	if igrac:GetAttribute("TD_Proba") ~= true and type(b) == "string" and KR.OSE[b] then
		return b
	end
	return L.osaBioma(x, z, KR.OSE)
end

------------------------------------------------------------------ tlo
local function zrakTla(): RaycastParams?
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	if not teren then
		return nil
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = { teren }
	p.IgnoreWater = true
	return p
end

local function tlo(x: number, z: number, zrak: RaycastParams): RaycastResult?
	return workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), zrak)
end

-- Mesto gde može da stane: ravno, u biomu, bez stene, zida ili debla. Traži u krugovima oko (x, z).
local function slobodnoMesto(biom: string, x: number, z: number, zrak: RaycastParams): Vector3?
	local iskljuci: { Instance } = zrak.FilterDescendantsInstances
	iskljuci = table.clone(iskljuci)
	for _, p in Ucesnici.svi() do
		if p.Character then
			table.insert(iskljuci, p.Character)
		end
	end
	local preklop = OverlapParams.new()
	preklop.FilterType = Enum.RaycastFilterType.Exclude
	preklop.FilterDescendantsInstances = iskljuci
	preklop.RespectCanCollide = true
	preklop.MaxParts = 1
	for r = 0, J.MESTO_KRUG, 8 do
		local tacaka = if r == 0 then 1 else 8
		for i = 1, tacaka do
			local a = i / tacaka * 2 * math.pi
			local mx, mz = x + math.cos(a) * r, z + math.sin(a) * r
			if RL.granica(biom, mx, mz, KR :: any) ~= "Unutra" then
				continue
			end
			local h = tlo(mx, mz, zrak)
			if h and h.Normal.Y > 0.7 then
				local kutija = CFrame.new(h.Position + Vector3.new(0, 5, 0))
				if #workspace:GetPartBoundsInBox(kutija, Vector3.new(6, 7, 6), preklop) == 0 then
					return h.Position
				end
			end
		end
	end
	return nil
end

local function putanja(od: Vector3, ka: Vector3, zrak: RaycastParams): { Vector3 }
	local d = Vector3.new(ka.X - od.X, 0, ka.Z - od.Z).Magnitude
	local n = math.max(2, math.ceil(d / J.KORAK))
	local visine: { number } = {}
	for i = 0, n do
		local t = od:Lerp(ka, i / n)
		local h = tlo(t.X, t.Z, zrak)
		visine[i + 1] = if h then h.Position.Y else t.Y
	end
	visine[1], visine[n + 1] = od.Y, ka.Y
	visine = L.uglacaj(visine)
	local put: { Vector3 } = {}
	for i = 0, n do
		local t = od:Lerp(ka, i / n)
		put[i + 1] = Vector3.new(t.X, visine[i + 1], t.Z)
	end
	return put
end

------------------------------------------------------------------ juriš
function M.spremna(igrac: Player): boolean
	if jurisi[igrac] or not Cuvar.jeCuvar(igrac) or sada() < broj(igrac, "TD_JuriSpremno") then
		return false
	end
	local f = faza()
	if f ~= "Noc" and f ~= "Svitanje" and igrac:GetAttribute("TD_Proba") ~= true then
		return false
	end
	local lik = igrac.Character
	local hum = lik and lik:FindFirstChildOfClass("Humanoid")
	return lik ~= nil
		and hum ~= nil
		and hum.Health > 0
		and lik:GetAttribute("TD_Listener") == true
		and lik:GetAttribute("TD_PodZemljom") ~= true
		and sada() >= broj(igrac, "TD_CuvarStojiDo")
end

-- Kraj juriša, i kad je prekinut. Hlađenje počinje sad.
local function zavrsi(igrac: Player, s: Juris)
	if jurisi[igrac] ~= s then
		return
	end
	jurisi[igrac] = nil
	local kraj = workspace:GetAttribute("TD_Runda_Kraj")
	local tragaca = 0
	for _, p in Ucesnici.svi() do
		if p:GetAttribute("TD_Uloga") == "Tragac" then
			tragaca += 1
		end
	end
	igrac:SetAttribute("TD_JuriSpremno", L.juriSpremno(sada(), L.juriHladjenje(tragaca, J, naPocetku()), if type(kraj) == "number" then kraj else 0, J))
	Cuvar.juri(igrac, false, J.HVATA_POSLE)
	s.lik:SetAttribute("TD_KorakZvuk", nil)
	M.Stigao:Fire(igrac)
end

function M.kreni(igrac: Player, x: number, z: number): (boolean, string?)
	if not M.spremna(igrac) then
		return false, nil
	end
	local lik = igrac.Character :: Model
	local koren = lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	local zrak = zrakTla()
	if not koren or not zrak then
		return false, nil
	end
	local ja = koren.Position
	local biom = biomZa(igrac, ja.X, ja.Z)
	if RL.granica(biom, x, z, KR :: any) == "Van" then
		return false, "You can't leave these woods."
	end
	local ka = slobodnoMesto(biom, x, z, zrak)
	if not ka then
		return false, "There is no way in there."
	end
	local d = Vector3.new(ka.X - ja.X, 0, ka.Z - ja.Z)
	if d.Magnitude < J.NAJBLIZE then
		return false, "That's too close. Walk."
	end
	local hum = lik:FindFirstChildOfClass("Humanoid") :: Humanoid
	local visina = koren.Size.Y / 2 + hum.HipHeight
	local s: Juris = {
		lik = lik,
		koren = koren,
		put = putanja(ja - Vector3.new(0, visina, 0), ka, zrak),
		smer = d.Unit,
		od = sada() + J.PRIPREMA,
		trajanje = L.juriTrajanje(d.Magnitude, J),
		visina = visina,
	}
	jurisi[igrac] = s
	Cuvar.juri(igrac, true)
	lik:SetAttribute("TD_KorakZvuk", 0)
	if not Ucesnici.jeBot(igrac) then
		RemotesServer.posalji("Cuvar_JuriPut", igrac, s.put, s.od, s.trajanje)
		task.spawn(function()
			pcall(function()
				igrac:RequestStreamAroundAsync(ka, s.trajanje)
			end)
		end)
	end
	M.Pocela:Fire(igrac, s.trajanje)
	return true, nil
end

local function korak()
	local t = sada()
	for igrac, s in jurisi do
		if not Cuvar.jeCuvar(igrac) or igrac.Character ~= s.lik or not s.koren.Parent then
			zavrsi(igrac, s)
			continue
		end
		if t < broj(igrac, "TD_CuvarStojiDo") then
			zavrsi(igrac, s) -- zvono: ostaje usidren tu gde je, dok ne odstoji svoje (Cuvar.stani)
			continue
		end
		local deo = L.juriDeo((t - s.od) / s.trajanje)
		local i = deo * (#s.put - 1)
		local a = math.clamp(math.floor(i), 0, #s.put - 2)
		local poz = s.put[a + 1]:Lerp(s.put[a + 2], i - a) + Vector3.new(0, s.visina, 0)
		s.koren.CFrame = CFrame.lookAt(poz, poz + s.smer)
		if deo >= 1 then
			zavrsi(igrac, s)
		end
	end
end

local pokrenut = false
function M.pokreni()
	if pokrenut then
		return
	end
	pokrenut = true

	RemotesServer.slusaj("Cuvar_Juri", function(igrac: Player, x: any, z: any)
		if type(x) ~= "number" or type(z) ~= "number" or x ~= x or z ~= z or math.abs(x) > 2000 or math.abs(z) > 2000 then
			return
		end
		local ok, razlog = M.kreni(igrac, x, z)
		if not ok and razlog then
			RemotesServer.poruka(igrac, razlog, "Info", 3)
		end
	end, { poSekundi = 2, rafal = 3, trebaProfil = false })

	workspace:GetAttributeChangedSignal("TD_Runda_Faza"):Connect(function()
		local f = faza()
		for _, p in Ucesnici.svi() do
			if f == "Noc" and p:GetAttribute("TD_Uloga") == "Cuvar" then
				p:SetAttribute("TD_JuriSpremno", sada() + L.juriPrvi(J, naPocetku()))
			elseif f == "Kraj" and jurisi[p] then
				zavrsi(p, jurisi[p])
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		jurisi[p] = nil
	end)
	Ucesnici.BotUklonjen:Connect(function(p)
		jurisi[p] = nil
	end)
	RunService.Heartbeat:Connect(korak)
end

return M
