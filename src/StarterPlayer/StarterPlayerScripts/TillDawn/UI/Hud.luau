--!strict
--[[
	HUD  (ModuleScript u StarterPlayerScripts.TillDawn.UI)

	Gore levo: novčići (atribut igrača "Novcici" + "TD_RundaNovcici" nađeni u ovoj rundi, lagano odbrojavanje) + zarada gaja "+$12/s" (iz pregleda profila).
	Gore u sredini: "Night falls in 1:23" / "Dawn in 4:10" + "Night 3" (atributi Faza, FazaKraj, BrojNoci
	na ReplicatedStorage.TillDawn, piše T4). U sumraku tekst postaje narandžast i pulsira.
	Dok T4 ne postoji (nema FazaKraj), tajmer je sakriven (Demo ga u Studiju puni lažnim vremenom).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local Ekonomija = require(Osnova:WaitForChild("Ekonomija"))
local KonfigCiklusa = require(Osnova:WaitForChild("KonfigCiklusa"))
local UIFormat = require(TD:WaitForChild("UI"):WaitForChild("UIFormat"))

local Stil = require(script.Parent:WaitForChild("Stil"))
local Stanje = require(script.Parent:WaitForChild("Stanje"))

local B = Stil.BOJE
local LP = Players.LocalPlayer

local M = {}

-- Kolone gore levo (pare, Collection) i gore u sredini (tajmer, poruke): jedna UIScale po koloni,
-- pa se delovi slažu jedan ispod drugog i kad se poveća UI.
M.levo = nil :: Frame?
M.sredina = nil :: Frame?
M.dugmad = nil :: Frame? -- gde idu Backpack, Grove i Cabin: na telefonu red malih pločica, inače kolona "levo"

local function kolona(gui: ScreenGui, ime: string, sredina: boolean): Frame
	local k = Stil.napravi("Frame", {
		Name = ime,
		AnchorPoint = Vector2.new(if sredina then 0.5 else 0, 0),
		Position = if sredina then UDim2.new(0.5, 0, 0, 8) else UDim2.fromOffset(10, 8),
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, gui) :: Frame
	Stil.napravi("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = if sredina then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left,
	}, k)
	Stil.dodajSkalu(k)
	return k
end

-- Mala pločica za telefon (52 px): slika gore, kratka reč dole. Slika ide u vraćeni okvir.
function M.plocica(tekst: string, red: number, roditelj: Instance, fn: (() -> ())?): (ImageButton, Frame)
	local d = Stil.dugmeSlika("nisa", { 0, 0, 60, 62 }, "", 1, roditelj, fn)
	d.Name = tekst
	d.LayoutOrder = red
	local slika = Stil.napravi("Frame", {
		Name = "Slika",
		Position = UDim2.fromOffset(7, 5),
		Size = UDim2.fromOffset(46, 40),
		BackgroundTransparency = 1,
	}, d) :: Frame
	Stil.cist(tekst, { 0, 42, 60, 16 }, 15, d, { Name = "Rec", ZIndex = 4 })
	return d, slika
end

function M.pokreni(gui: ScreenGui)
	local levo = kolona(gui, "TD_Levo", false)
	local sredina = kolona(gui, "TD_Sredina", true)
	if Stil.telefon() then
		local red = Stil.napravi("Frame", {
			Name = "Dugmad",
			LayoutOrder = 3,
			Size = UDim2.new(),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, levo) :: Frame
		Stil.napravi("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 7),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, red)
		M.dugmad = red
	else
		M.dugmad = levo
	end
	M.levo, M.sredina = levo, sredina

	------------------------------------------------------------------ pare (gore levo)
	-- novčić sa jelom i drvena ploča (slika "novac", skica 250x100)
	local pare = Stil.napravi("Frame", {
		Name = "Pare",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(225, 90),
		BackgroundTransparency = 1,
	}, levo) :: Frame
	Stil.napravi("UIScale", { Scale = if Stil.telefon() then 0.6 else 0.82 }, pare)
	Stil.slika("novac", { 0, 0, 225, 90 }, pare)
	local iznos = Stil.slovo("0", { 94, 19, 118, 32 }, 30, pare, { Name = "Iznos", TextXAlignment = Enum.TextXAlignment.Left })
	local poSek = Stil.slovo("", { 94, 48, 118, 18 }, 15, pare, {
		Name = "PoSekundi",
		TextColor3 = B.zlato,
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	local prikazano = 0
	local cilj = 0
	local function citajPare()
		local p, r = LP:GetAttribute("Novcici"), LP:GetAttribute("TD_RundaNovcici")
		cilj = (if type(p) == "number" then p else 0) + (if type(r) == "number" then r else 0)
	end
	citajPare()
	prikazano = cilj
	LP:GetAttributeChangedSignal("Novcici"):Connect(citajPare)
	LP:GetAttributeChangedSignal("TD_RundaNovcici"):Connect(citajPare)

	-- skrivalica nema zaradu po sekundi (KonfigPlaca.ZARADA_UKLJUCENA), pa nema ni tog reda
	local imaZaradu = require(RS:WaitForChild("TillDawn"):WaitForChild("Plac"):WaitForChild("KonfigPlaca")).ZARADA_UKLJUCENA
	if not imaZaradu then
		iznos.Position = UDim2.fromOffset(94, 27)
	end
	local function osveziZaradu()
		local p = if imaZaradu then Stanje.pregled() else nil
		if not p then
			poSek.Text = ""
			return
		end
		local z = Ekonomija.zaradaGaja(p.gaj)
		poSek.Text = if z > 0 then UIFormat.poSekundi(z, Ekonomija.formatPara) else "Your grove is empty"
	end
	Stanje.Promenjen:Connect(osveziZaradu)
	osveziZaradu()

	------------------------------------------------------------------ faza (gore u sredini)
	local faza = Stil.ploca({
		Name = "Faza",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(210, 52),
		Visible = false,
	}, sredina)
	local fazaTekst = Stil.tekst({
		Name = "Tekst",
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.new(1, 0, 0, 28),
		FontFace = Stil.FONT_NASLOV,
		TextSize = 24,
		Text = "",
	}, faza)
	local nocTekst = Stil.tekst({
		Name = "Noc",
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 14,
		TextColor3 = B.tekstSlab,
		Text = "",
	}, faza)
	local fazaIvica = faza:FindFirstChildOfClass("UIStroke") :: UIStroke

	local proslo = 0
	local zadnjiTekstPara = ""
	RunService.RenderStepped:Connect(function(dt)
		-- pare: brzo ali glatko do cilja
		if prikazano ~= cilj then
			local razlika = cilj - prikazano
			if math.abs(razlika) < 1 then
				prikazano = cilj
			else
				prikazano += razlika * math.min(1, dt * 8)
			end
			local t = UIFormat.novcici(prikazano)
			if t ~= zadnjiTekstPara then
				zadnjiTekstPara = t
				iznos.Text = t
			end
		end

		proslo += dt
		if proslo < 0.1 then
			return
		end
		proslo = 0
		local f = TD:GetAttribute("Faza")
		local kraj = TD:GetAttribute("FazaKraj")
		-- FazaKraj = 0: nema ciklusa dan/noć (od 21.12. tajmer runde crta Runda HUD)
		if type(f) ~= "string" or type(kraj) ~= "number" or kraj <= 0 then
			faza.Visible = false
			return
		end
		faza.Visible = true
		local preostalo = math.max(0, kraj - workspace:GetServerTimeNow())
		local tekst, st = UIFormat.faza(f, preostalo, KonfigCiklusa.SUMRAK_SEKUNDI, KonfigCiklusa.ZORA_SEKUNDI)
		fazaTekst.Text = tekst
		local boja = if st == "Dan" then B.dan elseif st == "Sumrak" then B.sumrak elseif st == "Noc" then B.noc else B.fenjer
		fazaTekst.TextColor3 = boja
		fazaIvica.Color = if st == "Sumrak" then B.sumrak else B.ivica
		if st == "Sumrak" then
			fazaIvica.Transparency = 0.5 - 0.45 * math.abs(math.sin(os.clock() * 4))
		else
			fazaIvica.Transparency = 0.2
		end
		local n = TD:GetAttribute("BrojNoci")
		if f == "Noc" and type(n) == "number" and n > 0 then
			nocTekst.Text = "Night " .. tostring(n)
		elseif f == "Noc" then
			nocTekst.Text = "Hold on till dawn"
		else
			nocTekst.Text = "Build while it's light"
		end
	end)
end

return M
