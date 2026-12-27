--!strict
--[[
	KARTICA  (ModuleScript "Kartica" u StarterPlayerScripts.TillDawn.Tutorijal)

	Papirić sa zadatkom u levoj koloni HUD-a (ispod novca, Grove i Cabin). Kad je zadatak urađen pojavi se
	kvačica, pa tek onda sledeći tekst. Crveni pečat preskače tutorijal i traži drugi klik.
	U rundi nema papira, samo čist tekst (Nikola 27.12.: tekst u rundi bez podloge).

	  local k = Kartica.napravi(kolona, preskoci)
	  k.prikazi(naslov: string?, opis, uradjen)     nil = sakrij; isti tekst ne radi ništa
	  k.namesti(uRundi)                              izgled (papir ili čist tekst); true ako ga prozor glasanja pokriva
	  k.preskakanje(da)                              da li se vidi pečat
]]

local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Tutorijal"):WaitForChild("KonfigTutorijala"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local PITANJE_SEKUNDI = 3 -- drugi klik na pečat u ovom roku

local SIRINA = 300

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
		Size = UDim2.fromOffset(SIRINA, 78),
		BackgroundTransparency = 1,
		Visible = false,
	}, kolona) :: Frame
	local skala = Stil.napravi("UIScale", {}, okvir) :: UIScale
	local gui = kolona.Parent :: ScreenGui
	local papir = Stil.slika("gl_red", { 0, 0, 300, 78 }, okvir)
	local levo = { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }
	local naslov = Stil.cist("", { 18, 13, 246, 26 }, 22, okvir, levo)
	local opis = Stil.cist("", { 18, 38, 262, 34 }, 16, okvir, levo)
	local kvacica = Stil.slika("fx_kvacica", { 256, 8, 32, 32 }, okvir, { ZIndex = 3, Visible = false, ImageColor3 = B.crvenilo })

	local pecat: ImageButton
	local function izgled(cist: boolean)
		-- bez papira pečat stoji levo uz tekst, inače visi sam usred ekrana
		local x = if cist then 38 else 18
		naslov.Position = UDim2.fromOffset(x, 13)
		opis.Position = UDim2.fromOffset(x, 38)
		pecat.Position = if cist then UDim2.fromOffset(0, 11) else UDim2.fromOffset(276, -8)
		papir.Visible = not cist
		naslov.TextColor3 = if cist then B.zlato else B.crvenilo
		opis.TextColor3 = if cist then B.slonovaca else B.mastilo
		kvacica.ImageColor3 = naslov.TextColor3
		for _, t in { naslov, opis } do
			(t:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = cist
		end
	end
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

	pecat = Stil.dugmeSlika("pecat", { 276, -8, 34, 34 }, "×", 22, okvir, function()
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
	izgled(false)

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
			if papir.Visible == uRundi then
				izgled(uRundi)
			end
			if uRundi or not Stil.telefon() then
				return false
			end
			local runda = (gui.Parent :: Instance):FindFirstChild("TillDawn_Runda")
			local glasanje = runda and runda:FindFirstChild("Glasanje", true)
			return glasanje ~= nil
				and glasanje:IsA("GuiObject")
				and glasanje.Visible
				and glasanje.AbsolutePosition.X < kolona.AbsolutePosition.X + SIRINA * Stil.faktor()
		end,
		preskakanje = function(da: boolean)
			pecat.Visible = da
		end,
	}
end

return M
