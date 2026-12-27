--!strict
--[[
	CUVAR JURIŠ  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Juriš preko mape iz prvog lica (Nikola 27.12., kao Jason): dok server vodi lik po putanji, kamera ovde ide po
	istoj putanji i satu, pa je glatka bez obzira na mrežu. Širi ugao i crte sa ivica ekrana prate brzinu.
	CameraEffects = false (Settings): bez širenja ugla i crta; TD_ManjeTresenja ih smanji.

	Juris.primi(put, od, trajanje)          remote Cuvar_JuriPut
	Juris.pre()                             pre kamere: vrati FOV
	Juris.kadar(dt, crta) -> boolean        true = juriš traje i kamera je postavljena. crta(x1, y1, x2, y2, prov, debljina)
	Juris.ugasi()
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local TD = RS:WaitForChild("TillDawn")
local K = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local L = require(TD:WaitForChild("Cuvar"):WaitForChild("CuvarLogika"))
local KonfigFX = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("KonfigFX"))
local igrac = Players.LocalPlayer
local J = K.JURI

local OKRET = 0.45 -- s da se pogled okrene ka putu
local NAJDUZE_CEKA = 1.5 -- s: ako lik ne stigne za kamerom, kamera se ipak vrati igraču
local CRTA = 26
local NAGIB = 0.3 -- najviše gore/dole (tangens): strma brda ne smeju da bace pogled u zemlju ili nebo
local PRATI = 5 -- koliko brzo pogled prati put (1/s); manje = mirnije

local S = {}

type Voznja = { put: { Vector3 }, od: number, trajanje: number, primljen: number, pocetniPogled: CFrame, smer: Vector3?, zvuk: Sound? }
local voznja: Voznja? = nil
local fovDodat = 0

local function jacina(): number
	if igrac:GetAttribute("CameraEffects") == false then
		return 0
	end
	return if igrac:GetAttribute("TD_ManjeTresenja") == true then K.KAMERA.MANJE_TRESENJA else 1
end

local function pustiZvuk(trajanje: number): Sound?
	if KonfigFX.ZVUK_ID == "" then
		return nil
	end
	local r = KonfigFX.REGIJE.Zamah
	local s = Instance.new("Sound")
	s.Name = "TD_Juris"
	s.SoundId = KonfigFX.ZVUK_ID
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r[1], r[2])
	s.LoopRegion = NumberRange.new(r[1], r[2])
	s.Looped = true
	s.PlaybackSpeed = 0.55
	s.Volume = 0.5
	s.Parent = SoundService
	s:Play()
	task.delay(trajanje + J.PRIPREMA + 1, s.Destroy, s)
	return s
end

function S.primi(put: any, od: any, trajanje: any)
	if type(put) ~= "table" or #put < 2 or type(od) ~= "number" or type(trajanje) ~= "number" then
		return
	end
	S.ugasi()
	voznja = {
		put = put,
		od = od,
		trajanje = trajanje,
		primljen = os.clock(),
		pocetniPogled = workspace.CurrentCamera.CFrame,
		zvuk = pustiZvuk(trajanje),
	}
end

function S.pre()
	if fovDodat ~= 0 then
		workspace.CurrentCamera.FieldOfView -= fovDodat
		fovDodat = 0
	end
end

function S.ugasi()
	S.pre()
	local v = voznja
	voznja = nil
	if v and v.zvuk then
		v.zvuk:Destroy()
	end
end

local function naPutu(put: { Vector3 }, deo: number): Vector3
	local i = math.clamp(deo, 0, 1) * (#put - 1)
	local a = math.clamp(math.floor(i), 0, #put - 2)
	return put[a + 1]:Lerp(put[a + 2], i - a)
end

function S.kadar(dt: number, crta: (number, number, number, number, number, number) -> ()): boolean
	local v = voznja
	local lik = igrac.Character
	if not v or not lik then
		return false
	end
	local t = (workspace:GetServerTimeNow() - v.od) / v.trajanje
	local proslo = os.clock() - v.primljen
	-- kraj: server je pustio lika (stigao ili ga je zvono prekinulo)
	local pusten = lik:GetAttribute("TD_Juri") ~= true and proslo > 0.5
	if pusten or t > 1 + NAJDUZE_CEKA / v.trajanje then
		S.ugasi()
		return false
	end
	local deo = L.juriDeo(t)
	local n = #v.put
	local oci = naPutu(v.put, deo) + Vector3.new(0, J.IZNAD, 0)
	-- gleda ~3 tačke napred po putu; na kraju ostane u pravcu puta
	local smer = naPutu(v.put, deo + 3 / (n - 1)) + Vector3.new(0, J.IZNAD, 0) - oci
	local vodoravno = Vector3.new(v.put[n].X - v.put[1].X, 0, v.put[n].Z - v.put[1].Z)
	if Vector3.new(smer.X, 0, smer.Z).Magnitude < J.KORAK then
		smer = vodoravno.Unit
	end
	local ravno = Vector3.new(smer.X, 0, smer.Z)
	smer = (ravno.Unit + Vector3.new(0, math.clamp(smer.Y / ravno.Magnitude, -NAGIB, NAGIB), 0)).Unit
	smer = if v.smer then v.smer:Lerp(smer, 1 - math.exp(-PRATI * dt)).Unit else smer
	v.smer = smer
	local kam = workspace.CurrentCamera
	local okrenut = math.clamp(proslo / OKRET, 0, 1)
	okrenut = okrenut * okrenut * (3 - 2 * okrenut)
	local rot = v.pocetniPogled.Rotation:Lerp(CFrame.lookAt(Vector3.zero, smer), okrenut)
	-- prve desetinke klizi od očiju do putanje, da ne skoči
	kam.CFrame = CFrame.new(v.pocetniPogled.Position:Lerp(oci, if t < 0.02 then okrenut else 1)) * rot
	kam.Focus = CFrame.new(kam.CFrame.Position + rot.LookVector * 0.5)

	-- brzina 0..1: raste i pada kao u juriDeo
	local b = math.clamp(math.min(t, 1 - t) / 0.2, 0, 1)
	local j = jacina()
	fovDodat = J.FOV * b * j
	kam.FieldOfView += fovDodat
	if v.zvuk then
		v.zvuk.Volume = 0.25 + 0.6 * b
	end
	if b > 0.2 and j > 0 then
		local vp = kam.ViewportSize
		local cx, cy = vp.X / 2, vp.Y / 2
		local r = math.sqrt(cx * cx + cy * cy)
		for i = 1, CRTA do
			-- svaka crta ima svoj ugao i kreće od sredine ka ivici, stalno iznova
			local krug = os.clock() * 2.6 + i * 0.618
			local u = (i * 0.618 + math.floor(krug) * 0.37) % 1 * 2 * math.pi
			local p = krug % 1
			local od = r * (0.45 + 0.6 * p)
			local do_ = od + r * (0.08 + 0.22 * p)
			local c, s = math.cos(u), math.sin(u)
			crta(cx + c * od, cy + s * od, cx + c * do_, cy + s * do_, 1 - 0.55 * b * j * p, 2)
		end
	end
	return true
end

return S
