--!strict
--[[
	KARTICA  (ModuleScript "Kartica" u StarterPlayerScripts.TillDawn.Tutorijal)

	Papirić sa zadatkom u levoj koloni HUD-a (ispod novca, Grove i Cabin). Kad je zadatak urađen pojavi se
	kvačica, pa tek onda sledeći tekst. Crveni pečat preskače tutorijal i traži drugi klik.
	Na telefonu van runde kolona je puna (Backpack, Grove, Cabin), pa papirić stoji gore desno, ispod "Settings".

	  local k = Kartica.napravi(kolona, preskoci)
	  k.prikazi(naslov: string?, opis, uradjen)     nil = sakrij; isti tekst ne radi ništa
	  k.namesti(uRundi)                              mesto na ekranu; true ako ga prozor glasanja pokriva
	  k.preskakanje(da)                              da li se vidi pečat
]]

local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Tutorijal"):WaitForChild("KonfigTutorijala"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local PITANJE_SEKUNDI = 3 -- drugi klik na pečat u ovom roku

local PUNA_KOLONA = 410 -- visina kolone sa papirićem van runde (bez skale)
local ISPOD_SETTINGS = 58

local M = {}

export type Kartica = {
	prikazi: (naslov: string?, opis: string, uradjen: boolean) -> (),
	namesti: (uRundi: boolean) -> boolean,
	preskakanje: (da: boolean) -> (),
}

function M.napravi(kolona: Frame, preskoci: () -> ()): Kartica
	local okvir = Stil.napravi("Frame", {
		Name = "Tutorijal",
		LayoutOrder = 10,
		Position = UDim2.fromOffset(0, ISPOD_SETTINGS), -- važi samo u uglu; u koloni ga slaže lista
		Size = UDim2.fromOffset(300, 78),
		BackgroundTransparency = 1,
		Visible = false,
	}, kolona) :: Frame
	local skala = Stil.napravi("UIScale", {}, okvir) :: UIScale
	local gui = kolona.Parent :: ScreenGui
	local ugao = Stil.napravi("Frame", {
		Name = "TutorijalUgao",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 0),
		Size = UDim2.fromOffset(300, ISPOD_SETTINGS + 78),
		BackgroundTransparency = 1,
	}, gui) :: Frame
	Stil.dodajSkalu(ugao)
	Stil.slika("gl_red", { 0, 0, 300, 78 }, okvir)
	local levo = { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }
	local function red(m: { number }, velicina: number, boja: Color3): TextLabel
		local t = Stil.slovo("", m, velicina, okvir, levo, false)
		t.TextColor3 = boja
		return t
	end
	local naslov = red({ 18, 9, 246, 26 }, 22, B.crvenilo)
	local opis = red({ 18, 34, 262, 36 }, 16, B.mastilo)
	local kvacica = Stil.slika("fx_kvacica", { 256, 8, 32, 32 }, okvir, { ZIndex = 3, Visible = false, ImageColor3 = B.crvenilo })

	local sada, sadaOpis = "", "" -- šta kartica treba da pokazuje
	local broj = 0
	local pitaDo = 0

	local function upisi()
		okvir.Visible = sada ~= ""
		kvacica.Visible = false
		naslov.Text, opis.Text = sada, sadaOpis
		skala.Scale = 0.85
		TweenService:Create(skala, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	local pecat = Stil.dugmeSlika("pecat", { 276, -8, 34, 34 }, "×", 22, okvir, function()
		if os.clock() < pitaDo then
			pitaDo = 0
			preskoci()
			return
		end
		pitaDo = os.clock() + PITANJE_SEKUNDI
		naslov.Text, opis.Text = "Skip the tutorial?", "Press the seal again to skip it."
		task.delay(PITANJE_SEKUNDI, function()
			if pitaDo ~= 0 and os.clock() >= pitaDo then
				pitaDo = 0
				naslov.Text, opis.Text = sada, sadaOpis
			end
		end)
	end)
	pecat.ZIndex = 4

	return {
		prikazi = function(n: string?, o: string, uradjen: boolean)
			local novi = n or ""
			if novi == sada and o == sadaOpis then
				return
			end
			sada, sadaOpis = novi, o
			pitaDo = 0
			broj += 1
			local moj = broj
			if uradjen and okvir.Visible then
				kvacica.Visible = true
				task.delay(K.KVACICA, function()
					if moj == broj then
						upisi()
					end
				end)
			else
				upisi()
			end
		end,
		namesti = function(uRundi: boolean): boolean
			local desno = not uRundi and gui.AbsoluteSize.Y / Stil.faktor() < PUNA_KOLONA
			local roditelj = if desno then ugao else kolona
			if okvir.Parent ~= roditelj then
				okvir.Parent = roditelj
			end
			if not desno then
				return false
			end
			local runda = (gui.Parent :: Instance):FindFirstChild("TillDawn_Runda")
			local glasanje = runda and runda:FindFirstChild("Glasanje", true)
			return glasanje ~= nil
				and glasanje:IsA("GuiObject")
				and glasanje.Visible
				and glasanje.AbsolutePosition.X + glasanje.AbsoluteSize.X > ugao.AbsolutePosition.X
		end,
		preskakanje = function(da: boolean)
			pecat.Visible = da
		end,
	}
end

return M
