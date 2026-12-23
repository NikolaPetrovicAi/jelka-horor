--!strict
--[[
	PLAC PROZORI  (ModuleScript "PlacProzori" u StarterPlayerScripts.TillDawn.Plac) — klijent

	Prozori placa, svi rade i preko dugmadi levo na ekranu (na telefonu ne mora da se hoda):
	  gaj(n?)      "Your grove": svih 10 mesta, tajmeri, "Merge all pairs"; sa n = odmah izbor para za prazno mesto n
	  uzmi(n)      gotova jela: "Open now" / "To backpack"
	  koliba(tab)  "Powerups" (po jedan za skrivanje i za Listener-a) i "Skins"
	  drug(id)     spajanje sa drugom na placu vlasnika id
	Samo šalje zahteve; server (Spajanje, Skinovi) proverava i menja profil. Tekst je engleski.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))
local KonfigProfila = require(Osnova:WaitForChild("KonfigProfila"))
local Remotes = require(Osnova:WaitForChild("Remotes"))
local Tipovi = require(Osnova:WaitForChild("Tipovi"))
local KSp = require(TD:WaitForChild("Plac"):WaitForChild("KonfigSpajanja"))
local L = require(TD:WaitForChild("Plac"):WaitForChild("SpajanjeLogika"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local PlacSvet = require(script.Parent:WaitForChild("PlacSvet"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local ZELENA = Color3.fromRGB(46, 92, 62)
local IME = "Plac" -- UIDogadjaji.OtvorenProzor

local M = {}

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end
local function imeJele(o: L.OpisJele): string
	return ("%s  Lv %d"):format(KO.IME_JELE[o.vrsta] or o.vrsta, o.nivo)
end
local function bojaRetkosti(r: string): Color3
	return if r == "Secret" then Color3.fromRGB(205, 195, 230) else KS.BOJA_RETKOSTI[r] or B.tekst
end
local function poruka(tekst: string, vrsta: string)
	UIDogadjaji.Poruka:Fire(tekst, vrsta, 4)
end

------------------------------------------------------------------ okvir: jedan prozor za sve

local SIRINA, VISINA = 520, 400
local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Plac",
	DisplayOrder = 40,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, LP:WaitForChild("PlayerGui")) :: ScreenGui
local prozor = Stil.ploca({
	Name = "Prozor",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(SIRINA, VISINA),
	BackgroundTransparency = 0.06,
	Active = true,
	Visible = false,
}, gui)
Stil.dodajSkalu(prozor, Vector2.new(SIRINA, VISINA))
local naslov = Stil.tekst({
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -240, 0, 34),
	FontFace = Stil.FONT_NASLOV,
	TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextWrapped = false,
}, prozor)
local glavnoDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -58, 0, 8),
	Size = UDim2.fromOffset(160, 36),
	BackgroundColor3 = ZELENA,
	TextSize = 17,
}, prozor)
local zatvoriDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(40, 36),
	Text = "X",
	Modal = true, -- u prvom licu oslobodi miš dok je prozor otvoren
}, prozor)
local lista = Stil.napravi("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 54),
	Size = UDim2.new(1, -24, 1, -66),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.Y,
}, prozor) :: ScrollingFrame
Stil.napravi("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, lista)
Stil.napravi("UIPadding", {
	PaddingLeft = UDim.new(0, 3),
	PaddingRight = UDim.new(0, 10),
	PaddingTop = UDim.new(0, 3),
	PaddingBottom = UDim.new(0, 3),
}, lista)

type Prikaz = () -> () -- puni prozor iz poslednjeg profila
local prikaz: Prikaz? = nil
local tajmeri: { [TextLabel]: number } = {} -- natpis -> kraj (unix s)
local glavnaAkcija: (() -> ())? = nil
local ceka = false -- zahtev je na putu do servera

local redni = 0
local function ocisti()
	table.clear(tajmeri)
	for _, d in lista:GetChildren() do
		if d:IsA("GuiObject") then
			d:Destroy()
		end
	end
	redni = 0
	glavnoDugme.Visible = false
	glavnaAkcija = nil
end

local function osvezi()
	if prikaz and prozor.Visible then
		local y = lista.CanvasPosition
		ocisti()
		prikaz()
		lista.CanvasPosition = y
	end
end

local function zatvori()
	if prozor.Visible then
		prozor.Visible = false
		prikaz = nil
		PlacSvet.dugmad(true)
		UIDogadjaji.OtvorenProzor:Fire(nil)
	end
end

local function otvori(p: Prikaz)
	if RK.uRundi() then
		return
	end
	local bio = prozor.Visible
	prikaz = p
	prozor.Visible = true
	lista.CanvasPosition = Vector2.zero
	PlacSvet.dugmad(false)
	if not bio then
		UIDogadjaji.OtvorenProzor:Fire(IME)
	end
	osvezi()
end

local function glavno(tekst: string, fn: () -> ())
	glavnoDugme.Text = tekst
	glavnoDugme.Visible = true
	glavnaAkcija = fn
end

-- Red u listi: naslov + sitan tekst levo, dugmad desno.
type DugmeReda = { tekst: string, boja: Color3?, fn: () -> () }
local function red(gore: string, dole: string, boja: Color3?, dugmad: { DugmeReda }): (Frame, TextLabel)
	redni += 1
	local f = Stil.ploca({ LayoutOrder = redni, Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 0.5 }, lista)
	local desno = #dugmad * 118 + 12
	Stil.tekst({
		Position = UDim2.fromOffset(12, 5),
		Size = UDim2.new(1, -desno - 12, 0, 24),
		FontFace = Stil.FONT_JAK,
		TextSize = 18,
		TextColor3 = boja or B.tekst,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = gore,
	}, f)
	local sitno = Stil.tekst({
		Position = UDim2.fromOffset(12, 28),
		Size = UDim2.new(1, -desno - 12, 0, 22),
		TextSize = 15,
		TextColor3 = B.tekstSlab,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = dole,
	}, f)
	for i, d in dugmad do
		local x = Stil.dugme({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8 - (#dugmad - i) * 118, 0.5, 0),
			Size = UDim2.fromOffset(112, 40),
			TextSize = 16,
			BackgroundColor3 = d.boja or B.pozadina2,
			Text = d.tekst,
		}, f)
		x.Activated:Connect(function()
			d.fn()
		end)
	end
	return f, sitno
end

local function podnaslov(tekst: string)
	redni += 1
	Stil.tekst({
		LayoutOrder = redni,
		Size = UDim2.new(1, 0, 0, 22),
		FontFace = Stil.FONT_JAK,
		TextSize = 16,
		TextColor3 = B.fenjer,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tekst,
	}, lista)
end

------------------------------------------------------------------ zahtevi serveru

local RAZLOZI = {
	Runda = "You can't do that during a round.",
	RanacPun = "Your backpack is full. Open or merge some firs first.",
	MestoZauzeto = "That stump is taken.",
	NemaJele = "That fir is no longer in your backpack.",
	NajviseNivo = "This fir is already at the highest level.",
	NijeGotovo = "It's still growing.",
} :: { [string]: string }

local function zovi(ime: string, ...: any): (any, string?)
	if ceka then
		return nil, nil
	end
	ceka = true
	local argumenti = table.pack(...)
	local ok, a, b = pcall(function()
		return Remotes.funkcija(ime):InvokeServer(table.unpack(argumenti, 1, argumenti.n))
	end)
	ceka = false
	if not ok then
		a, b = nil, "Greska"
	end
	if type(b) == "string" then
		poruka(RAZLOZI[b] or "Something went wrong. Please try again.", "Upozorenje")
	end
	return a, b
end

local function spojiSve()
	local n, razlog = zovi("Plac_SpojiSve")
	if type(n) == "number" and not razlog then
		poruka(if n > 0 then ("%d %s growing."):format(n, if n == 1 then "fir is" else "firs are") else "No pairs to merge, or no free stump.", "Info")
	end
end

local function uzmi(n: number, odmahOtvori: boolean)
	local jela = zovi("Plac_Uzmi", n, odmahOtvori)
	if type(jela) ~= "table" then
		return
	end
	zatvori()
	if odmahOtvori then
		UIDogadjaji.OtvoriJele:Fire({ jela })
	else
		poruka(imeJele(jela) .. " is in your backpack.", "Nagrada")
	end
end

------------------------------------------------------------------ gaj

local function sada(): number
	return workspace:GetServerTimeNow()
end

local function prikaziParove(mesto: number): Prikaz
	return function()
		naslov.Text = "Pick a pair"
		local p = ProfilKlijent.pregled()
		local ponude = if p then L.ponude(p.ranac) else {}
		if #ponude == 0 then
			red("No pairs yet", "You need 2 firs of the same kind and level.", nil, {})
			return
		end
		local prvo = p ~= nil and p.tutorijal[KSp.KLJUC_PRVO] ~= true
		for _, x in ponude do
			local biomi = if x.a.biom == x.b.biom then "2x " .. imeBioma(x.a.biom) else imeBioma(x.a.biom) .. " + " .. imeBioma(x.b.biom)
			red(
				imeJele(x.nova) .. "  in " .. L.vreme(L.trajanje(x.nova.nivo, prvo)),
				biomi,
				KO.BOJA_JELE[x.nova.vrsta],
				{
					{
						tekst = "Merge",
						boja = ZELENA,
						fn = function()
							if zovi("Plac_Spoji", mesto, x.a.id, x.b.id) == true then
								zatvori()
							end
						end,
					},
				}
			)
		end
	end
end

local function prikaziGaj()
	naslov.Text = "Your grove"
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	if #L.sviParovi(p.ranac, 1) > 0 then
		glavno("Merge all pairs", spojiSve)
	end
	for n = 1, KonfigProfila.MESTA_MAX do
		local m = p.mesta[tostring(n)]
		if n > p.brojMesta then
			local ima, treba = L.napredak(p.statistika, n)
			red(("%d  Locked"):format(n), ("%s  (%d/%d)"):format(KSp.CILJEVI[n].tekst, ima, treba), B.tekstSlab, {})
		elseif not m then
			red(("%d  Empty"):format(n), "Merge 2 firs of the same kind and level", nil, {
				{
					tekst = "Merge",
					fn = function()
						otvori(prikaziParove(n))
					end,
				},
			})
		else
			local nova = L.nova(m.jele, m.drug)
			local opis = imeBioma(nova.biom) .. (if nova.sreca then "  Lucky" else "")
			local ime = ("%d  %s"):format(n, imeJele(nova))
			if sada() >= m.kraj then
				red(ime, opis, KO.BOJA_JELE[nova.vrsta], {
					{
						tekst = "To backpack",
						fn = function()
							uzmi(n, false)
						end,
					},
					{
						tekst = "Open now",
						boja = ZELENA,
						fn = function()
							uzmi(n, true)
						end,
					},
				})
			else
				local _, sitno = red(ime, "", KO.BOJA_JELE[nova.vrsta], {})
				tajmeri[sitno] = m.kraj
			end
		end
	end
end

function M.gaj(mesto: number?)
	local p = ProfilKlijent.pregled()
	if mesto and p and p.mesta[tostring(mesto)] == nil then
		otvori(prikaziParove(mesto))
	else
		otvori(prikaziGaj)
	end
end

function M.uzmi(n: number)
	otvori(function()
		naslov.Text = "Your fir is ready"
		local p = ProfilKlijent.pregled()
		local m = p and p.mesta[tostring(n)]
		if not m then
			zatvori()
			return
		end
		local nova = L.nova(m.jele, m.drug)
		red(imeJele(nova), imeBioma(nova.biom) .. (if nova.sreca then "  Lucky" else ""), KO.BOJA_JELE[nova.vrsta], {
			{
				tekst = "To backpack",
				fn = function()
					uzmi(n, false)
				end,
			},
			{
				tekst = "Open now",
				boja = ZELENA,
				fn = function()
					uzmi(n, true)
				end,
			},
		})
	end)
end

------------------------------------------------------------------ koliba

local prikaziSkinove: Prikaz

local function prikaziPowerupe()
	naslov.Text = "Powerups"
	glavno("Skins", function()
		otvori(prikaziSkinove)
	end)
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	for _, s in { { "Tragac", "When you hide", p.izabraniPowerup }, { "Cuvar", "When you are The Listener", p.izabraniCuvar } } :: { { any } } do
		local strana: string, izabran: string? = s[1], s[3]
		podnaslov(s[2] .. ": pick 1")
		local ima = false
		for _, x in KP.POWERUPI do
			local stak = p.powerupi[x.id]
			if x.strana == strana and stak then
				ima = true
				local jeste = izabran == x.id
				red(("%s  x%d"):format(x.ime, stak.broj), x.opis, bojaRetkosti(x.retkost), {
					{
						tekst = if jeste then "Selected" else "Take",
						boja = if jeste then ZELENA else nil,
						fn = function()
							Remotes.dogadjaj("Plac_Powerup"):FireServer(strana, if jeste then "" else x.id)
						end,
					},
				})
			end
		end
		if not ima then
			red("Nothing yet", ("Open a %s to get some."):format(KO.IME_JELE[strana]), B.tekstSlab, {})
		end
	end
end

prikaziSkinove = function()
	naslov.Text = "Skins"
	glavno("Powerups", function()
		otvori(prikaziPowerupe)
	end)
	local p = ProfilKlijent.pregled()
	if not p then
		return
	end
	local ima = false
	for _, slot in KonfigProfila.SKIN_SLOTOVI do
		local prvi = true
		for _, x in KS.SKINOVI do
			if x.slot == slot and (p.skinovi.posedovani[x.id] or 0) > 0 then
				if prvi then
					podnaslov(KS.IME_SLOTA[slot] or slot)
					prvi, ima = false, true
				end
				local jeste = p.skinovi.obuceni[slot] == x.id
				red(x.ime, x.retkost, bojaRetkosti(x.retkost), {
					{
						tekst = if jeste then "Wearing" else "Wear",
						boja = if jeste then ZELENA else nil,
						fn = function()
							Remotes.dogadjaj("Skin_Obuci"):FireServer(slot, if jeste then "" else x.id)
						end,
					},
				})
			end
		end
	end
	if not ima then
		red("No skins yet", ("Open a %s to get some."):format(KO.IME_JELE.Skin), B.tekstSlab, {})
	end
end

function M.koliba(tab: string)
	otvori(if tab == "Skinovi" then prikaziSkinove else prikaziPowerupe)
end

------------------------------------------------------------------ spajanje sa drugom

local drugVlasnik: number? = nil

local function panjDruga(i: number): Instance?
	local placevi = workspace:FindFirstChild("TillDawn_Placevi")
	for _, plac in if placevi then placevi:GetChildren() else {} do
		if plac:GetAttribute("TD_Vlasnik") == drugVlasnik then
			local f = plac:FindFirstChild("Skriv")
			return if f then f:FindFirstChild("Drug_" .. i) else nil
		end
	end
	return nil
end

local function opisPanja(m: Instance?): string
	local o = if m then L.izTeksta(m:GetAttribute("TD_Jela")) else nil
	if not m or not o then
		return "no fir yet"
	end
	return imeJele(o) .. (if m:GetAttribute("TD_Potvrdio") == true then "  (ready)" else "")
end

local function prikaziDruga()
	naslov.Text = "Merge with a friend"
	local id = drugVlasnik
	local p = ProfilKlijent.pregled()
	if not p or not id then
		return
	end
	local moj = id == LP.UserId
	local ja, on = panjDruga(if moj then 1 else 2), panjDruga(if moj then 2 else 1)
	local stavio = ja ~= nil and ja:GetAttribute("TD_Jela") ~= nil and ja:GetAttribute("TD_Ime") == LP.DisplayName
	local potvrdio = stavio and (ja :: Instance):GetAttribute("TD_Potvrdio") == true
	local imeDruga = on and on:GetAttribute("TD_Ime")
	red("You: " .. opisPanja(ja), (if type(imeDruga) == "string" then imeDruga else "Friend") .. ": " .. opisPanja(on), nil, if stavio
		then {
			{
				tekst = "Take back",
				fn = function()
					Remotes.dogadjaj("Plac_DrugStavi"):FireServer(id, "")
				end,
			},
			{
				tekst = if potvrdio then "Waiting..." else "Merge",
				boja = ZELENA,
				fn = function()
					Remotes.dogadjaj("Plac_DrugPotvrdi"):FireServer(id, not potvrdio)
				end,
			},
		}
		else {})
	podnaslov("Same kind and level. You both get 1 stronger, luckier fir.")
	-- jele iz ranca, grupisane; prvo one koje odgovaraju drugovoj
	local njegova = if on then L.izTeksta(on:GetAttribute("TD_Jela")) else nil
	local videno: { [string]: number } = {}
	type Grupa = { jela: Tipovi.Jela, odgovara: boolean }
	local grupe: { Grupa } = {}
	for _, j in p.ranac do
		local k = L.uTekst(j)
		if not videno[k] then
			table.insert(grupe, { jela = j, odgovara = njegova == nil or (njegova.vrsta == j.vrsta and njegova.nivo == j.nivo) })
		end
		videno[k] = (videno[k] or 0) + 1
	end
	table.sort(grupe, function(a: Grupa, b: Grupa): boolean
		if a.odgovara ~= b.odgovara then
			return a.odgovara
		end
		if a.jela.nivo ~= b.jela.nivo then
			return a.jela.nivo > b.jela.nivo
		end
		return L.uTekst(a.jela) < L.uTekst(b.jela)
	end)
	for _, g in grupe do
		local j = g.jela
		red(
			("%s  x%d"):format(imeJele(j), videno[L.uTekst(j)]),
			imeBioma(j.biom) .. (if g.odgovara then "" else "  (doesn't match)"),
			if g.odgovara then KO.BOJA_JELE[j.vrsta] else B.tekstSlab,
			if g.odgovara
				then {
					{
						tekst = "Place",
						fn = function()
							Remotes.dogadjaj("Plac_DrugStavi"):FireServer(id, j.id)
						end,
					},
				}
				else {}
		)
	end
	if #grupe == 0 then
		red("Your backpack is empty", "Bring some firs back from the woods.", B.tekstSlab, {})
	end
end

function M.drug(vlasnikUserId: number)
	drugVlasnik = vlasnikUserId
	otvori(prikaziDruga)
end

------------------------------------------------------------------ veze

zatvoriDugme.Activated:Connect(zatvori)
glavnoDugme.Activated:Connect(function()
	if glavnaAkcija then
		glavnaAkcija()
	end
end)
ProfilKlijent.Promenjen:Connect(osvezi)
UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	if ime ~= nil and ime ~= IME and prozor.Visible then
		prozor.Visible = false
		prikaz = nil
		PlacSvet.dugmad(true)
	end
end)
LP:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
	if RK.uRundi() then
		zatvori()
	end
end)

-- koliko gotovih jela čeka (za dugme levo)
function M.gotovih(): number
	local p = ProfilKlijent.pregled()
	local n = 0
	if p then
		for _, m in p.mesta do
			if sada() >= m.kraj then
				n += 1
			end
		end
	end
	return n
end

task.spawn(function()
	local staro = ""
	while true do
		task.wait(0.5)
		if not prozor.Visible then
			continue
		end
		local gotovo = false
		for t, kraj in tajmeri do
			local ostalo = kraj - sada()
			t.Text = L.vreme(ostalo)
			gotovo = gotovo or ostalo <= 0
		end
		if gotovo then
			osvezi()
		elseif prikaz == prikaziDruga then
			-- stanje panjeva stiže preko atributa, ne preko profila
			local a, b = panjDruga(1), panjDruga(2)
			local novo = opisPanja(a) .. opisPanja(b) .. tostring(a and a:GetAttribute("TD_Ime")) .. tostring(b and b:GetAttribute("TD_Ime"))
			if novo ~= staro then
				staro = novo
				osvezi()
			end
		end
	end
end)

return M
