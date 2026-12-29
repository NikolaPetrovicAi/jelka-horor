--!strict
--[[
	KARTICA  (ModuleScript "Kartica" u StarterPlayerScripts.TillDawn.Tutorijal)

	Zadatak velikim slovima malo ispod sredine ekrana, bez podloge (Nikola 27.12. i 28.12.: upečatljivo, oko sredine).
	Nov zadatak iskoči velik, posle VELIK_SEKUNDI se smanji da ne smeta u rundi. Kad je zadatak urađen pojavi se
	kvačica, pa tek onda sledeći tekst. Crveni pečat preskače tutorijal i traži drugi klik.

	  local k = Kartica.napravi(preskoci)
	  k.prikazi(naslov: string?, opis, uradjen)     nil = sakrij; isti tekst ne radi ništa
	  k.pokriven() -> boolean                        na istom mestu je natpis uloge ili glasanje
	  k.podigni(da)                                  gore, dok je na sredini pločica "E Open" (prompt)
	  k.preskakanje(da)                              da li se vidi pečat
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Tutorijal"):WaitForChild("KonfigTutorijala"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local B = Stil.BOJE
local PITANJE_SEKUNDI = 3 -- drugi klik na pečat u ovom roku

local VELICINA = Vector2.new(480, 104)
local VELIK_SEKUNDI = 6
local MIRNO = 0.78 -- veličina posle toga

local M = {}
M.VISINA = 0.53 -- gornja ivica teksta, deo visine ekrana (Strelica ostaje iznad)
local VISINA_GORE = 0.29

export type Kartica = {
	prikazi: (naslov: string?, opis: string, uradjen: boolean) -> (),
	pokriven: () -> boolean,
	podigni: (da: boolean) -> (),
	preskakanje: (da: boolean) -> (),
}

local function preklapa(a: GuiObject, b: GuiObject): boolean
	local p, q, v, w = a.AbsolutePosition, b.AbsolutePosition, a.AbsoluteSize, b.AbsoluteSize
	return p.X < q.X + w.X and q.X < p.X + v.X and p.Y < q.Y + w.Y and q.Y < p.Y + v.Y
end

function M.napravi(preskoci: () -> ()): Kartica
	local ekran = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Stil.napravi("ScreenGui", {
		Name = "TillDawn_TutorijalTekst",
		DisplayOrder = 9, -- ispod HUD-a i prozora
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	}, ekran) :: ScreenGui
	local mesto = Stil.napravi("Frame", { -- stalna veličina, za proveru preklapanja
		Name = "Mesto",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, M.VISINA),
		Size = UDim2.fromOffset(VELICINA.X, VELICINA.Y),
		BackgroundTransparency = 1,
	}, gui) :: Frame
	Stil.dodajSkalu(mesto, VELICINA)
	local okvir = Stil.napravi("Frame", {
		Name = "Zadatak",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, mesto) :: Frame
	local skala = Stil.napravi("UIScale", {}, okvir) :: UIScale
	local red = Stil.napravi("Frame", { Name = "Red", Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1 }, okvir) :: Frame
	Stil.napravi("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, red)
	local kvacica = Stil.slika("fx_kvacica", { 0, 0, 36, 36 }, red, { LayoutOrder = 1, Visible = false, ImageColor3 = B.zlato })
	local naslov = Stil.cist("", { 0, 0, 0, 42 }, 36, red, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, TextColor3 = B.zlato })
	local opis = Stil.cist("", { 0, 44, VELICINA.X, 60 }, 22, okvir, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })

	local sada, sadaOpis = "", "" -- šta kartica treba da pokazuje
	local broj = 0
	local gore = false
	local pitaDo = 0

	local function upisi()
		okvir.Visible = sada ~= ""
		kvacica.Visible = false
		naslov.Text, opis.Text = sada, sadaOpis
		skala.Scale = 0.5
		TweenService:Create(skala, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		local moj = broj
		task.delay(VELIK_SEKUNDI, function()
			if moj == broj then
				TweenService:Create(skala, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Scale = MIRNO }):Play()
			end
		end)
	end

	local pecat = Stil.dugmeSlika("pecat", { 0, 0, 34, 34 }, "×", 22, red, function()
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
	pecat.LayoutOrder = 3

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
		pokriven = function(): boolean
			if Players.LocalPlayer:GetAttribute("TD_EkranRunde") == true then
				return true -- slika uloge ili kraja preko celog ekrana
			end
			local runda = ekran:FindFirstChild("TillDawn_Runda")
			local uloga = runda and runda:FindFirstChild("Sredina")
			local glasanje = runda and runda:FindFirstChild("Glasanje", true)
			for _, x in { uloga, glasanje } do
				if x and x:IsA("GuiObject") and x.Visible and preklapa(x, mesto) then
					return true
				end
			end
			return false
		end,
		podigni = function(da: boolean)
			if da ~= gore then
				gore = da
				local cilj = UDim2.fromScale(0.5, if da then VISINA_GORE else M.VISINA)
				TweenService:Create(mesto, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Position = cilj }):Play()
			end
		end,
		preskakanje = function(da: boolean)
			pecat.Visible = da
		end,
	}
end

return M
