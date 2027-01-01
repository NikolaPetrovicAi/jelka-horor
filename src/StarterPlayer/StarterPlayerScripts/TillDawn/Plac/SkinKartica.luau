--!strict
--[[
	SKIN KARTICA  (ModuleScript "SkinKartica" u StarterPlayerScripts.TillDawn.Plac) — klijent, samo izgled

	Jedan skin u kolibi kao pravi 3D model koji se njiše ispred slike svog bioma (Nikola 1.1.2027: ne u teglama, da
	igrač poželi da ga kupi; slično Shop-u za Robux, ali mirnije: bez zraka, konfeta i šarenih okvira).
	Šta piše na dugmetu i šta dugme radi odlučuje PlacProzori.

	  SkinKartica.napravi(roditelj, mere, skin, { nosi, moj }, dugmeSlika, faza, naDodir) -> dugme (bez natpisa)
]]

local RS = game:GetService("ReplicatedStorage")
local TD = RS:WaitForChild("TillDawn")
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Prodavnica = script.Parent.Parent:WaitForChild("Prodavnica")
local Model3D = require(Prodavnica:WaitForChild("Model3D"))
local Efekti = require(Prodavnica:WaitForChild("Efekti"))

local BELA = Color3.new(1, 1, 1)
local CRNA = Color3.new()
local UGAO = UDim.new(0, 16)
local BOJA_SECRET = Color3.fromRGB(255, 200, 90) -- Secret nema svoj biom

local M = {}

export type Stanje = { nosi: boolean, moj: boolean }

function M.napravi(roditelj: Instance, m: { number }, skin: KS.Skin, stanje: Stanje, dugmeSlika: string, faza: number, naDodir: () -> ()): ImageButton
	local w, h = m[3], m[4]
	local biom: string = if KO.BOJA_JELE[skin.komplet] then skin.komplet else "Sever"
	local boja: Color3 = KO.BOJA_JELE[skin.komplet] or BOJA_SECRET
	local f = Stil.napravi("Frame", {
		Name = skin.id,
		BackgroundColor3 = boja:Lerp(CRNA, 0.7),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(m[1] + w / 2, m[2] + h / 2),
		Size = UDim2.fromOffset(w, h),
	}, roditelj) :: Frame
	Stil.uglovi(f, UGAO)
	Stil.uglovi(Stil.slika("Glas_" .. biom, { 0, 0, w, h }, f, { ScaleType = Enum.ScaleType.Crop, ImageColor3 = Color3.fromRGB(175, 175, 185) }), UGAO)
	-- boja bioma preko slike: levo tamno zbog teksta, desno se slika vidi
	local preko = Stil.napravi("Frame", { BackgroundColor3 = BELA, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, f)
	Stil.uglovi(preko, UGAO)
	Stil.napravi("UIGradient", {
		Rotation = 10,
		Color = ColorSequence.new(boja:Lerp(CRNA, 0.78), boja:Lerp(CRNA, 0.35)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 0.7) }),
	}, preko)
	Stil.ivica(f, if stanje.nosi then Color3.fromRGB(255, 205, 90) else boja:Lerp(CRNA, 0.3), if stanje.nosi then 6 else 3, 0)

	local mesto = { w - 194, 6, 190, h - 12 } -- levo od ovoga su ime i dugme, da ih širok model ne dodiruje
	local opis = {
		skin = skin.id,
		dole = if skin.slot == "ListenerTelo" then 0.42 else nil, -- čudovište od pojasa naviše, da se vidi lice
		biom = biom,
		nivo = 1,
		boja = boja,
	}
	if not Model3D.napravi(f, mesto, opis, faza) then
		local slika = SlikeUI.skin(skin.id)
		Stil.slika("Slika", mesto, f, {
			Image = if slika ~= "" then slika else SlikeUI.powerup(skin.id), -- čula su među powerup slikama
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 2,
		})
	end

	local ime = Stil.cist(skin.ime, { 16, 12, 164, 80 }, 34, f, {
		ZIndex = 6,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	})
	ime.TextColor3 = BELA
	local retkost = Stil.cist(skin.retkost, { 16, 94, 164, 32 }, 29, f, { ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Left })
	retkost.TextColor3 = if skin.retkost == "Secret" then BOJA_SECRET else KS.BOJA_RETKOSTI[skin.retkost]:Lerp(BELA, 0.3)

	if stanje.moj then -- svoj skin: cela kartica oblači i skida; kupovina ide samo preko dugmeta
		local cela = Stil.napravi("TextButton", { Name = "Cela", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 7 }, f) :: TextButton
		cela.Activated:Connect(naDodir)
	end
	f.MouseEnter:Connect(function()
		Efekti.narasti(f, 1.02)
	end)
	f.MouseLeave:Connect(function()
		Efekti.narasti(f, 1)
	end)
	if stanje.nosi then
		Stil.slika("fx_kvacica", { w - 48, 6, 42, 42 }, f, { ZIndex = 8 })
	end
	local d = Stil.dugmeSlika(dugmeSlika, { 12, h - 90, 166, 80 }, "", 34, f, naDodir)
	d.ZIndex = 8
	return d
end

return table.freeze(M)
