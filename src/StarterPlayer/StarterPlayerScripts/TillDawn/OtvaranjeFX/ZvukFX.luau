--!strict
--[[
	ZVUK FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — zvuci predstave iz jednog atlasa

	Atlas: SoundService.ZvukoviOtvaranja (Sound) ili KonfigFX.ZVUK_ID. Bez njega sve radi, samo bez zvuka.
	  Z.pusti(ime, polutonovi?, glasnoca?)   ime = ključ iz KonfigFX.REGIJE
	  Z.Kutija                               muzička kutija: melodija nota po nota, ubrzava i ide naviše
]]

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local FX = RS:WaitForChild("TillDawn"):WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local T = require(FX:WaitForChild("TokFX"))

local Z = {}

local function atlasId(): string
	local s = SoundService:FindFirstChild("ZvukoviOtvaranja")
	if s and s:IsA("Sound") then
		return s.SoundId
	end
	return K.ZVUK_ID
end

local aktivni: { [Sound]: boolean } = {}

local function spremi(s: Sound)
	aktivni[s] = nil
	s:Destroy()
end

function Z.pusti(ime: string, polutonovi: number?, glasnoca: number?): Sound?
	local id = atlasId()
	local r = K.REGIJE[ime]
	if id == "" or not r then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "OtvaranjeFX_" .. ime
	s.SoundId = id
	s.Volume = K.ZVUK_GLASNOCA * (glasnoca or 1)
	s.PlaybackSpeed = 2 ^ ((polutonovi or 0) / 12)
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(r[1], r[2])
	s.Parent = SoundService
	aktivni[s] = true
	s.Ended:Once(function()
		spremi(s)
	end)
	-- ako Ended ne stigne (npr. zvuk nije učitan), ne ostavljaj ga zauvek
	task.delay((r[2] - r[1]) / s.PlaybackSpeed + 4, function()
		if aktivni[s] then
			spremi(s)
		end
	end)
	s:Play()
	return s
end

-- Sve se utiša za s sekundi (Secret: melodija stane u mraku; otkazivanje).
function Z.utisaj(s: number)
	for zvuk in aktivni do
		TweenService:Create(zvuk, TweenInfo.new(s), { Volume = 0 }):Play()
	end
end

local Kutija = {}
Kutija.__index = Kutija
export type Kutija = typeof(setmetatable({} :: { i: number, sledeca: number, ton: number, doba: number, svira: boolean }, Kutija))

function Z.kutija(ton: number): Kutija
	return setmetatable({ i = 1, sledeca = 0, ton = ton, doba = K.DOBA_TAPOVI, svira = false }, Kutija)
end

function Kutija.kreni(self: Kutija, sada: number)
	self.i = 1
	self.svira = true
	self.sledeca = sada
end

function Kutija.stani(self: Kutija)
	self.svira = false
end

-- sledeća nota melodije odmah (udarci dok je nagrada crna)
function Kutija.udari(self: Kutija, visina: number, glasnoca: number)
	local ton = T.nota(self.i)
	self.i += 1
	Z.pusti("Nota", ton + self.ton + visina, glasnoca)
end

-- zove se svaki frejm; true = baš sad je zazvonilo (jela i kamera se trgnu). visina = koliko polutonova više (raste sa bojom)
function Kutija.korak(self: Kutija, sada: number, doba: number, visina: number, glasnoca: number): boolean
	self.doba = doba
	if not self.svira or sada < self.sledeca then
		return false
	end
	local ton, dobe = T.nota(self.i)
	self.i += 1
	Z.pusti("Nota", ton + self.ton + visina, glasnoca)
	-- posle zastoja frejma ne pokušavaj da stigneš propuštene note
	self.sledeca = math.max(self.sledeca, sada - 0.1) + dobe * doba
	return true
end

-- atlas se učita unapred, da se čuje već prvi tap
task.spawn(function()
	local id = atlasId()
	if id ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = id
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync({ s })
		end)
		s:Destroy()
	end
end)

return table.freeze(Z)
