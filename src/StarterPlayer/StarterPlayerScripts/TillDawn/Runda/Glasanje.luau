--!strict
--[[
	GLASANJE  (ModuleScript "Glasanje" u StarterPlayerScripts.TillDawn.Runda) — klijent

	Mali prozor glasanja za biom, ispod trake vremena (izgled sa skice ekrana, 23.12.):
	  - dve slike bioma sa imenom i brojem glasova; klik = glas, prozor se skupi u papirić "Your vote";
	  - klik na papirić ponovo otvara prozor (promena glasa); pečat ga skloni bez glasanja;
	  - dole izabrani powerupi za obe uloge; klik otvara kolibu.
	RundaHud ga stavlja u svoju kolonu i zove osvezi() 10x u sekundi. Mere su u pikselima skice (telefon, visina 390).
	Slike: SlikeUI (gl_*, Glas_<biom>), izvor izvoz/interfejs.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local TD = RS:WaitForChild("TillDawn")
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local ProfilKlijent = require(TD:WaitForChild("Osnova"):WaitForChild("ProfilKlijent"))
local Remotes = require(TD:WaitForChild("Osnova"):WaitForChild("Remotes"))
local KP = require(TD:WaitForChild("Powerupi"):WaitForChild("KonfigPowerupa"))
local SlikeUI = require(TD:WaitForChild("UI"):WaitForChild("SlikeUI"))
local Biomi = require(RS:WaitForChild("Biomi"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))
local Znak = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ZnakStrane"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local glasRemote = Remotes.dogadjaj("Runda_Glas")

local PROZOR = Vector2.new(438, 222)
local PAPIRIC = Vector2.new(262, 56)
local DUPLI_KLIK = 0.6 -- s posle skupljanja dok dugme ispod prozora ne prima dodir
local SKLONI_POSLE = 0.45 -- s od klika do skupljanja, da se vidi zlatni ram
local OTVORI = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local BROJ = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LEVO = { TextXAlignment = Enum.TextXAlignment.Left }

local M = {}

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end

-- Telefon (visina 390) = 1, ekran visine 720 = 1.5. Prati i klizač "Text size".
local function zeljenaSkala(): number
	local k = workspace.CurrentCamera
	local e = if k then k.ViewportSize else Vector2.new(844, 390)
	local v = math.clamp(1 + (math.min(e.X, e.Y) - 390) / 660, 0.8, 2) * Stil.uvecanje() / Stil.UVECANJE
	return math.min(v, e.X * 0.94 / PROZOR.X, e.Y * 0.6 / PROZOR.Y)
end

local function osobine(a: { [string]: any }, b: { [string]: any }): { [string]: any }
	local t = table.clone(a)
	for k, v in b do
		t[k] = v
	end
	return t
end

export type Glasanje = {
	osvezi: (aktivno: boolean) -> (),
	tekSkupljeno: () -> boolean, -- kolona se upravo pomerila; dugme ispod tada ne prima dodir (dupli klik na biom)
}
type Kartica = { dugme: ImageButton, ram: ImageLabel, ime: TextLabel, glasovi: TextLabel, skala: UIScale, biom: string }
type Red = { slika: ImageLabel, ime: TextLabel, radnja: TextLabel, id: string? }

-- kolona = Frame sa UIListLayout i Stil.dodajSkalu (RundaHud "Vrh")
function M.napravi(kolona: Frame, red: number): Glasanje
	local okvir = Stil.napravi("Frame", {
		Name = "Glasanje",
		LayoutOrder = red,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(PROZOR.X, PROZOR.Y),
		Visible = false,
	}, kolona) :: Frame
	local skala = Stil.napravi("UIScale", {}, okvir) :: UIScale
	local function namesti()
		skala.Scale = zeljenaSkala() / Stil.faktor() -- kolona već ima Stil.faktor()
	end
	namesti()
	Stil.Promenjeno:Connect(namesti)

	-- deo koji iskoči pri otvaranju, da se kolona ne trese
	local function deo(ime: string, v: Vector2): (Frame, UIScale)
		local f = Stil.napravi("Frame", {
			Name = ime,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(v.X, v.Y),
			BackgroundTransparency = 1,
			Visible = false,
		}, okvir) :: Frame
		return f, Stil.napravi("UIScale", {}, f) :: UIScale
	end
	local prozor, prozorSkala = deo("Prozor", PROZOR)
	local papiric, papiricSkala = deo("Papiric", PAPIRIC)

	local radi = false -- glasanje je u toku
	local skupljeno = false
	local kliknut = "" -- biom na koji je upravo kliknuto (dok server ne potvrdi)
	local klik = 0
	local skupljenoU = -math.huge

	local function prikazi(skupi: boolean)
		skupljeno = skupi
		if skupi then
			skupljenoU = os.clock()
		end
		klik += 1
		local v = if skupi then PAPIRIC else PROZOR
		okvir.Size = UDim2.fromOffset(v.X, v.Y)
		prozor.Visible = not skupi
		papiric.Visible = skupi
		local s = if skupi then papiricSkala else prozorSkala
		s.Scale = 0.85
		TweenService:Create(s, OTVORI, { Scale = 1 }):Play()
	end

	------------------------------------------------------------------ prozor
	Stil.slika("gl_tabla", { 0, 0, PROZOR.X, PROZOR.Y }, prozor, { Active = true })
	Stil.slovo("Where does the night fall?", { 50, 15, 338, 30 }, 23, prozor, { ZIndex = 2 })

	local kartice: { Kartica } = {}
	for i = 1, 2 do
		local k: Kartica
		-- slika je samo dugme, ram stoji preko nje
		local d = Stil.dugmeSlika("Glas_Sever", { if i == 1 then 19 else 229, 53, 190, 94 }, "", 1, prozor, function()
			if not radi or k.biom == "" then
				return
			end
			kliknut = k.biom
			glasRemote:FireServer(k.biom)
			klik += 1
			local moj = klik
			task.delay(SKLONI_POSLE, function()
				if moj == klik and radi and not skupljeno then
					prikazi(true)
				end
			end)
		end)
		d.Name = "Biom" .. i
		d.ZIndex = 2
		d.Modal = true -- u prvom licu oslobodi miš dok je prozor otvoren
		Stil.uglovi(d, UDim.new(0, 6))
		local tama = Stil.napravi("Frame", { -- da se ime čita i preko snega
			Name = "Tama",
			Position = UDim2.fromScale(0, 0.45),
			Size = UDim2.fromScale(1, 0.55),
			BackgroundColor3 = Color3.fromRGB(8, 7, 10),
			BorderSizePixel = 0,
		}, d) :: Frame
		Stil.uglovi(tama, UDim.new(0, 6))
		Stil.napravi("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.25) }, tama)
		local ram = Stil.slika("gl_ram", { -6, -6, 202, 106 }, d, { ZIndex = 2 })
		local ime = Stil.slovo("", { 8, 44, 142, 43 }, 20, d, osobine(LEVO, {
			Name = "Ime",
			ZIndex = 3,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Bottom,
		}))
		local glasovi = Stil.slovo("0", { 152, 56, 30, 32 }, 28, d, { Name = "Glasovi", ZIndex = 3, TextColor3 = B.zlato })
		k = {
			dugme = d,
			ram = ram,
			ime = ime,
			glasovi = glasovi,
			skala = Stil.napravi("UIScale", {}, glasovi) :: UIScale,
			biom = "",
		}
		kartice[i] = k
	end

	local function redPowerupa(x: number, strana: string): Red
		local d = Stil.dugmeSlika("gl_red", { x, 160, 202, 44 }, "", 1, prozor, function()
			-- tek na klik: prozori placa se prave u svojoj skripti
			local plac = script.Parent.Parent:WaitForChild("Plac")
			require(plac:WaitForChild("PlacProzori") :: any).koliba("Powerupi")
		end)
		d.ZIndex = 2
		local papir = osobine(LEVO, { TextColor3 = B.mastilo })
		Stil.slika("plocica_" .. strana, { 1, 0, 42, 42 }, d)
		Znak.rec(strana, { 42, 5, 98, 16 }, 16, d, true)
		return {
			slika = Stil.slika("", { 9, 11, 26, 26 }, d, { Name = "Slika", ScaleType = Enum.ScaleType.Fit }),
			ime = Stil.slovo("", { 42, 21, 100, 18 }, 17, d, osobine(papir, { Name = "Ime" }), false),
			radnja = Stil.slovo("", { 142, 5, 48, 34 }, 15, d, { Name = "Radnja", TextColor3 = B.crvenilo }, false),
			id = nil,
		}
	end
	local tragac = redPowerupa(13, "Tragac")
	local cuvar = redPowerupa(223, "Cuvar")

	Stil.dugmeSlika("pecat", { PROZOR.X - 34, -8, 42, 42 }, "×", 26, prozor, function()
		prikazi(true)
	end).ZIndex = 4

	------------------------------------------------------------------ papirić posle glasa
	local cip = Stil.dugmeSlika("gl_cip", { 0, 0, PAPIRIC.X, PAPIRIC.Y }, "", 1, papiric, function()
		prikazi(false)
	end)
	local cipSlika = Stil.slika("", { 14, 8, 66, 38 }, cip, { Name = "Slika" })
	Stil.uglovi(cipSlika, UDim.new(0, 5))
	local cipGore = Stil.slovo("", { 88, 7, 106, 16 }, 15, cip, osobine(LEVO, { TextColor3 = B.mastilo }), false)
	local cipIme = Stil.slovo("", { 88, 22, 106, 28 }, 20, cip, osobine(LEVO, { TextColor3 = B.mastilo, TextWrapped = true }), false)
	local cipRadnja = Stil.slovo("", { 196, 7, 52, 40 }, 16, cip, { TextColor3 = B.crvenilo }, false)

	------------------------------------------------------------------ osvežavanje
	local function upisiPowerup(r: Red, id: string?)
		if r.id == id and r.ime.Text ~= "" then
			return
		end
		r.id = id
		local x = if id then KP.powerup(id) else nil
		r.ime.Text = if x then x.ime else "No powerup"
		r.radnja.Text = if x then "Change" else "Pick"
		r.slika.Image = if x then SlikeUI.powerup(x.id) else ""
	end

	local function osvezi(aktivno: boolean)
		if aktivno ~= radi then
			radi = aktivno
			okvir.Visible = aktivno
			if aktivno then
				kliknut = ""
				prikazi(false)
			end
		end
		if not aktivno then
			return
		end
		local atribut = LP:GetAttribute("TD_Glas")
		local moj = if type(atribut) == "string" then atribut else ""
		local opcije, glasovi = RK.opcije(), RK.glasovi()
		for i, k in kartice do
			local b = opcije[i] or ""
			if k.biom ~= b then
				k.biom = b
				k.dugme.Image = SlikeUI.id("Glas_" .. b)
				k.ime.Text = imeBioma(b)
				k.glasovi.Text = "0"
			end
			local n = tostring(glasovi[i] or 0)
			if k.glasovi.Text ~= n then
				k.glasovi.Text = n
				k.skala.Scale = 1.5
				TweenService:Create(k.skala, BROJ, { Scale = 1 }):Play()
			end
			local izabran = b ~= "" and (if kliknut ~= "" then kliknut else moj) == b
			k.ram.Image = SlikeUI.id(if izabran then "gl_ram_zlato" else "gl_ram")
		end
		if kliknut == moj then
			kliknut = ""
		end

		if skupljeno then
			kliknut = "" -- papirić pokazuje samo glas koji je server primio
			cipSlika.Image = SlikeUI.id("Glas_" .. (if moj ~= "" then moj else opcije[1] or ""))
			cipGore.Text = if moj ~= "" then "Your vote" else "Tonight's woods"
			local ime = if moj ~= "" then imeBioma(moj) else "No vote yet"
			cipIme.Text = ime
			cipIme.TextSize = if #ime > 16 then 14 elseif #ime > 12 then 17 else 20 -- najduže ime ide u dva reda
			cipRadnja.Text = if moj ~= "" then "Change" else "Vote"
		else
			local p = ProfilKlijent.pregled()
			if p then
				local a, c = p.izabraniPowerup, p.izabraniCuvar
				upisiPowerup(tragac, if a and p.powerupi[a] then a else nil)
				upisiPowerup(cuvar, if c and p.powerupi[c] then c else nil)
			end
		end
	end

	return {
		osvezi = osvezi,
		tekSkupljeno = function()
			return radi and os.clock() - skupljenoU < DUPLI_KLIK
		end,
	}
end

return M
