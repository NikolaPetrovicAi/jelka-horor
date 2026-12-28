--!strict
--[[
	BINA MAMAC  (ModuleScript "BinaMamac" u StarterPlayerScripts.TillDawn.Plac) — klijent

	Jele iz runde čekaju na bini u sredini placa i mame igrača da ih otvori (Nikola izabrao 24.12.: "Nešto je unutra"):
	padnu na binu jedna po jedna, redom se trzaju dok svetlo curi iz njih, a oko nje kruže senke 3 nagrade iz te jele
	(najređa ima zlatan sjaj). Predlog: https://claude.ai/artifact/7wu1gvGeehek8xXE3YwnJp

	  BM.napravi(model, opis, mesto, visina, saPadom) -> Mamac     model je već na svom CFrame-u
	  BM.kadar(mamac, blizu, daljina)                              svaki kadar; blizu = false: samo stoji (daleko od kamere);
	                                                               daljina = studova od igrača: što bliže, jela se jače trese
	  BM.odlozi(mamac)                                             pad počinje ispočetka, dok igrač ne gleda
	  BM.nagrade(vrsta, biom) -> { string }                        3 slike, najređa poslednja
	Sve što napravi je u modelu, pa nestane sa njim.
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local FX = require(TD:WaitForChild("OtvaranjeFX"):WaitForChild("KonfigFX"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local L = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))

------------------------------------------------------------------ brojke
local PAD_VISINA, PAD_S = 26, 0.42 -- studova, s
local PAD_RAZMAK = 0.55 -- s između jela
local ODSKOK_S, ODSKOK = 0.3, 0.55
local KRUG_S = 7.2 -- s; za to vreme se svaka jela jednom trzne
local TRZAJ_S = 0.95
local TRZAJ_UGAO = math.rad(2)
-- Nikola 27.12.: što igrač više priđe, jele se sve jače tresu (stalno, ne samo kad im dođe red)
local PRILAZ_OD, PRILAZ_DO = 34, 7 -- studova od igrača: ovde počne, ovde je najjače
local PRILAZ_UGAO = math.rad(2.5) -- Nikola 28.12.: manje levo-desno (bilo 8), brzina ista
local PRILAZ_SKOK = 0.35 -- studova, poskakuje na panju
local KUC_RETKO, KUC_CESTO = 1.5, 0.4 -- s između kucanja iznutra
local SENKE_S = 9 -- s za jedan krug senki
local SENKA = 1.25 -- studova
local ZVUK_DOMET = 45

type Senka = { slika: ImageLabel, sjaj: ImageLabel }
export type Mamac = {
	model: Model,
	cf: CFrame,
	mesto: number,
	od: number, -- os.clock() kad pada; pre toga je visoko
	pao: boolean,
	senkeGui: BillboardGui,
	senke: { Senka },
	sjaj: ImageLabel,
	zraci: ImageLabel,
	svetlo: PointLight,
	prah: ParticleEmitter,
	zvuk: Sound,
	kucnuo: number, -- u kom krugu je zadnji put kucnulo
	sledeciKuc: number, -- os.clock(), kucanje dok je igrač blizu
	mirna: boolean, -- model je tačno na mestu
}

local M = {}

local SLOTOVI_SKINA = { "Ranac", "Fenjer", "ListenerTelo" } -- jasne siluete, od češće do najređe

function M.nagrade(vrsta: string, biom: string): { string }
	local slike: { string } = {}
	if vrsta == "Skin" then
		for _, slot in SLOTOVI_SKINA do
			for _, s in KS.SKINOVI do
				if s.komplet == biom and s.slot == slot then
					table.insert(slike, SlikeUI.skin(s.id))
				end
			end
		end
		return slike
	end
	local moji: { any } = {}
	for _, p in KP.POWERUPI do
		if p.strana == vrsta and p.biom == biom then
			table.insert(moji, p)
		end
	end
	table.sort(moji, function(a: any, b: any): boolean
		return KO.RANG[a.retkost] < KO.RANG[b.retkost]
	end)
	for _, p in moji do
		table.insert(slike, SlikeUI.powerup(p.id))
	end
	return slike
end

local function slika(id: string, boja: Color3, prozirnost: number, red: number, roditelj: Instance): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(0.5, 0.5)
	i.Size = UDim2.fromScale(1, 1)
	i.ScaleType = Enum.ScaleType.Fit
	i.Image = id
	i.ImageColor3 = boja
	i.ImageTransparency = prozirnost
	i.ZIndex = red
	i.Parent = roditelj
	return i
end

local function tabla(ime: string, deo: BasePart, sirina: number, visina: number, gore: number, dubina: number): BillboardGui
	local g = Instance.new("BillboardGui")
	g.Name = ime
	g.Size = UDim2.fromScale(sirina, visina)
	g.StudsOffsetWorldSpace = Vector3.new(0, gore, 0)
	g.StudsOffset = Vector3.new(0, 0, dubina)
	g.LightInfluence = 0
	g.MaxDistance = 75
	g.Adornee = deo
	return g
end

local function pocetak(mesto: number): number
	return os.clock() + 0.6 + (mesto - 1) * PAD_RAZMAK
end

-- Još ne padaj (igrač je u rundi ili mu je ekran zatamnjen).
function M.odlozi(m: Mamac)
	m.od = pocetak(m.mesto)
end

function M.napravi(model: Model, o: L.OpisJele, mesto: number, visina: number, saPadom: boolean): Mamac
	local koren = model.PrimaryPart :: BasePart
	local bv = FX.BOJA_VRSTE[o.vrsta]
	local boja = Color3.fromRGB(bv[1], bv[2], bv[3])

	local iza = tabla("Svetlo", koren, visina * 1.7, visina * 1.7, visina * 0.45, -1.6)
	local sjaj = slika(SlikeUI.id("fx_sjaj"), boja, 0.75, 1, iza)
	local zraci = slika(FX.TEKSTURE.Zraci, boja, 1, 2, iza)
	iza.Parent = model

	-- ispred jele, ispod znaka na vrhu: iznad jele ih pokriju gornja traka i dugme Skip
	local gui = tabla("Senke", koren, 5, 2.4, visina * 0.5, 2.5)
	local senke: { Senka } = {}
	local slike = M.nagrade(o.vrsta, o.biom)
	for i, id in slike do
		local najredja = i == #slike
		table.insert(senke, {
			sjaj = slika(SlikeUI.id("fx_sjaj"), if najredja then Color3.fromRGB(255, 200, 70) else Color3.fromRGB(190, 205, 235), if najredja then 0.05 else 0.35, 1, gui),
			slika = slika(id, if najredja then Color3.fromRGB(34, 20, 4) else Color3.fromRGB(12, 12, 20), 0, 2, gui),
		})
	end
	gui.Parent = model

	local svetlo = Instance.new("PointLight")
	svetlo.Color = boja
	svetlo.Range = 11
	svetlo.Brightness = 0.8
	svetlo.Shadows = false
	svetlo.Parent = koren

	local prah = Instance.new("ParticleEmitter")
	prah.Enabled = false
	prah.Texture = FX.TEKSTURE.Cest_Dim
	prah.Color = ColorSequence.new(Color3.fromRGB(236, 242, 255))
	prah.Lifetime = NumberRange.new(0.5, 0.9)
	prah.Speed = NumberRange.new(5, 9)
	prah.SpreadAngle = Vector2.new(180, 12)
	prah.EmissionDirection = Enum.NormalId.Front
	prah.Drag = 4
	prah.Size = NumberSequence.new(0.7, 2.2)
	prah.Transparency = NumberSequence.new(0.35, 1)
	prah.Parent = koren

	local zvuk = Instance.new("Sound")
	zvuk.SoundId = FX.ZVUK_ID
	zvuk.PlaybackRegionsEnabled = true
	zvuk.RollOffMode = Enum.RollOffMode.InverseTapered
	zvuk.RollOffMinDistance = 6
	zvuk.RollOffMaxDistance = ZVUK_DOMET
	zvuk.Parent = koren

	local m: Mamac = {
		model = model,
		cf = model:GetPivot(),
		mesto = mesto,
		od = if saPadom then pocetak(mesto) else -math.huge,
		pao = not saPadom,
		senkeGui = gui,
		senke = senke,
		sjaj = sjaj,
		zraci = zraci,
		svetlo = svetlo,
		prah = prah,
		zvuk = zvuk,
		kucnuo = -1,
		sledeciKuc = 0,
		mirna = true,
	}
	if saPadom then
		gui.Enabled = false
		model:PivotTo(m.cf + Vector3.new(0, PAD_VISINA * 4, 0))
		m.mirna = false
	end
	return m
end

local function pusti(m: Mamac, regija: string, glasnoca: number, brzina: number)
	local r = FX.REGIJE[regija]
	if FX.ZVUK_ID == "" or not r then
		return
	end
	m.zvuk.PlaybackRegion = NumberRange.new(r[1], r[2])
	m.zvuk.Volume = glasnoca
	m.zvuk.PlaybackSpeed = brzina
	m.zvuk:Play()
end

local function pad(m: Mamac): boolean
	if m.od == -math.huge then
		return false
	end
	local t = os.clock() - m.od
	if t < 0 then
		return true
	elseif t < PAD_S then
		local q = t / PAD_S
		m.model:PivotTo(m.cf + Vector3.new(0, PAD_VISINA * (1 - q * q), 0))
		return true
	end
	if not m.pao then
		m.pao = true
		m.prah:Emit(16)
		pusti(m, "DubokUdar", 0.22, 1.5)
	end
	if t < PAD_S + ODSKOK_S then
		m.model:PivotTo(m.cf + Vector3.new(0, ODSKOK * math.sin((t - PAD_S) / ODSKOK_S * math.pi), 0))
		return true
	end
	m.model:PivotTo(m.cf)
	m.mirna = true
	m.od = -math.huge
	m.senkeGui.Enabled = true
	return false
end

function M.kadar(m: Mamac, blizu: boolean, daljina: number)
	if pad(m) then
		return
	end
	if not blizu then
		if not m.mirna then
			m.model:PivotTo(m.cf)
			m.mirna = true
		end
		return
	end
	-- vreme servera: svi vide isti trzaj, i jele se trzaju redom a ne zajedno
	local t = workspace:GetServerTimeNow() + (m.mesto - 1) * KRUG_S / 3
	local krug = math.floor(t / KRUG_S)
	local f = t % KRUG_S
	local jacina = if f < TRZAJ_S then math.sin(f / TRZAJ_S * math.pi) else 0
	local prilaz = math.clamp((PRILAZ_OD - daljina) / (PRILAZ_OD - PRILAZ_DO), 0, 1) ^ 1.4
	if jacina > 0 or prilaz > 0 then
		-- blizu: drhti bez prestanka, u naletima, a svaka jela u svom ritmu
		local nalet = prilaz * (0.75 + 0.25 * math.sin(t * 5.3))
		local ugao = TRZAJ_UGAO * jacina + PRILAZ_UGAO * nalet
		local skok = PRILAZ_SKOK * nalet * math.abs(math.sin(t * 13))
		m.model:PivotTo(m.cf * CFrame.new(0, skok, 0) * CFrame.Angles(math.sin(t * 41) * ugao, 0, math.cos(t * 47) * ugao))
		m.mirna = false
		if prilaz > 0.15 then
			if os.clock() >= m.sledeciKuc then
				m.sledeciKuc = os.clock() + KUC_RETKO + (KUC_CESTO - KUC_RETKO) * prilaz
				pusti(m, "Tap" .. (math.floor(t * 3) % 3 + 1), 0.15 + 0.2 * prilaz, 0.8 + 0.25 * prilaz)
			end
		elseif m.kucnuo ~= krug then
			m.kucnuo = krug
			pusti(m, "Tap" .. (krug % 3 + 1), 0.3, 0.8)
		end
	elseif not m.mirna then
		m.model:PivotTo(m.cf)
		m.mirna = true
	end
	local dah = 0.5 + 0.5 * math.sin(t * 1.8)
	jacina = math.max(jacina, prilaz * (0.8 + 0.2 * math.sin(t * 9))) -- svetlo i zraci rastu sa tresenjem
	m.sjaj.ImageTransparency = 0.78 - 0.1 * dah - 0.4 * jacina
	m.zraci.ImageTransparency = 1 - 0.65 * jacina
	m.zraci.Rotation = t * 14 % 360
	m.svetlo.Brightness = 0.7 + 0.3 * dah + 2.2 * jacina

	for i, s in m.senke do
		local u = t / SENKE_S * 2 * math.pi + (i - 1) * 2 * math.pi / #m.senke
		local dub = math.sin(u) -- 1 = ispred
		local vel = 0.86 + 0.14 * dub
		local poz = UDim2.fromScale(0.5 + math.cos(u) * 0.33, 0.5 + dub * 0.1)
		local red = if dub > 0 then 4 else 1
		s.slika.Position, s.sjaj.Position = poz, poz
		s.slika.Size = UDim2.fromScale(SENKA / 5 * vel, SENKA / 2.4 * vel)
		s.sjaj.Size = UDim2.fromScale(SENKA * 1.9 / 5 * vel, SENKA * 1.9 / 2.4 * vel)
		s.sjaj.ZIndex, s.slika.ZIndex = red, red + 1
	end
end

return table.freeze(M)
