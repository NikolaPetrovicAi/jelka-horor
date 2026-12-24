--!strict
--[[
	OTVARANJE  (LocalScript u StarterPlayerScripts.TillDawn.Otvaranje)

	Van runde: dugme "Open trees (3)" u levoj koloni -> prozor sa jelama iz ranca (grupisane), šansama i
	pity trakom -> "Open" ili "Open 3". Predstavu crta OtvaranjeFX (nit za animacije); ovde su izbor jele,
	zahtev serveru, dugmad Open next / Done, pity ispod karte i objave drugih igrača.
	Server izvlači nagradu; ovde se ništa ne odlučuje. Tekst je engleski.
	Početak runde NE prekida otvaranje (Nikola 24.12.): server igrača normalno prebaci u šumu, a on ovde otvori započete jele
	do kraja, pa nastavi rundu. U rundi nema "Open next", a poslednja karta se sama skloni. Predstavu prekidaju samo
	smrt i kad Listener obori igrača (nagrada je već u profilu, stigne poruka).
	Dok predstava traje, lokalni atribut igrača TD_Otvara = true: uloga na HUD-u i pogled Listener-a čekaju da se završi.
]]

local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local ProfilKlijent = require(Osnova:WaitForChild("ProfilKlijent"))
local Remotes = require(Osnova:WaitForChild("Remotes"))
local KonfigProfila = require(Osnova:WaitForChild("KonfigProfila"))
local KO = require(TD:WaitForChild("Otvaranje"):WaitForChild("KonfigOtvaranja"))
local L = require(TD:WaitForChild("Otvaranje"):WaitForChild("OtvaranjeLogika"))
local KS = require(TD:WaitForChild("Skinovi"):WaitForChild("KonfigSkinova"))
local KR = require(TD:WaitForChild("Runda"):WaitForChild("KonfigRunde"))
local RK = require(TD:WaitForChild("Runda"):WaitForChild("RundaKlijent"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))
local Biomi = require(RS:WaitForChild("Biomi"))
local TDK = script.Parent.Parent
local Stil = require(TDK:WaitForChild("UI"):WaitForChild("Stil"))
local Hud = require(TDK:WaitForChild("UI"):WaitForChild("Hud"))
local Rezerva = require(script.Parent:WaitForChild("RezervnaPredstava"))

local B = Stil.BOJE
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")
local otvoriRemote = Remotes.funkcija("Otvaranje_Otvori")
local vidjenoRemote = Remotes.dogadjaj("Otvaranje_Vidjeno")

local CEKA_KARTU = 45 -- s od trećeg tapa (dok igrač ne tapne, čeka se koliko god treba); posle ovoga se predstava prekida (nešto je puklo)
local TRAZI_PRE_RUNDE = 3 -- s pre runde: nagrada se traži i bez tapa, jer server u rundi ne otvara jele
local KARTA_U_RUNDI = 4 -- s; koliko poslednja nagrada stoji kad je runda već počela, pa se sama skloni
local ODBROJAVANJE = 25 -- s pre runde: natpis na vrhu dok se jele otvaraju
local KARTA_U_NIZU = 3 -- s; koliko nagrada stoji kad se otvaraju 3 zaredom (tap ide odmah dalje)

local function imeBioma(b: string): string
	return (Biomi.IMENA_EN :: any)[b] or b
end

local function bojaRetkosti(r: string): Color3
	-- Secret je skoro crna: na tamnoj ploči treba svetla
	return if r == "Secret" then Color3.fromRGB(205, 195, 230) else KS.BOJA_RETKOSTI[r] or B.tekst
end

------------------------------------------------------------------ predstava: OtvaranjeFX ili rezerva

local fxModul: any = nil
local function fx(): any
	if fxModul then
		return fxModul
	end
	local folder = TDK:FindFirstChild("OtvaranjeFX")
	local modul = folder and folder:FindFirstChild("OtvaranjeFX")
	if modul and modul:IsA("ModuleScript") then
		local ok, m = pcall(require, modul)
		if ok then
			fxModul = m
			return m
		end
		warn("[TillDawn] OtvaranjeFX se ne učitava: " .. tostring(m))
	end
	return Rezerva
end

local function pusti(podaci: any): any
	local ok, p = pcall(fx().pusti, podaci)
	if ok and p then
		return p
	end
	warn("[TillDawn] OtvaranjeFX.pusti: " .. tostring(p))
	return Rezerva.pusti(podaci)
end

------------------------------------------------------------------ ekran

local gui = Stil.napravi("ScreenGui", {
	Name = "TillDawn_Otvaranje",
	DisplayOrder = 91,
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PlayerGui) :: ScreenGui

local SIRINA, VISINA = 560, 400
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
	Size = UDim2.new(1, -80, 0, 34),
	FontFace = Stil.FONT_NASLOV,
	TextSize = 28,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Your trees",
}, prozor)
local zatvoriDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(40, 36),
	Text = "X",
	Modal = true, -- u prvom licu oslobodi miš dok je prozor otvoren
}, prozor)

local lista = Stil.napravi("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 52),
	Size = UDim2.new(0, 262, 1, -64),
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

local desno = Stil.napravi("Frame", {
	Position = UDim2.fromOffset(286, 52),
	Size = UDim2.new(1, -300, 1, -64),
	BackgroundTransparency = 1,
}, prozor) :: Frame
Stil.tekst({
	Size = UDim2.new(1, 0, 0, 20),
	FontFace = Stil.FONT_JAK,
	TextSize = 16,
	TextColor3 = B.tekstSlab,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "What can be inside",
}, desno)
local sanse = Stil.tekst({
	Position = UDim2.fromOffset(0, 24),
	Size = UDim2.new(1, 0, 0, 176),
	RichText = true,
	TextSize = 15,
	LineHeight = 1.15,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
}, desno)
local pityTekst = Stil.tekst({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, -56),
	Size = UDim2.new(1, 0, 0, 58),
	RichText = true,
	TextSize = 14,
	TextColor3 = B.tekstSlab,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Bottom,
	Text = "",
}, desno)
local otvoriJednuDugme = Stil.dugme({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(0.5, -4, 0, 48),
	BackgroundColor3 = Color3.fromRGB(46, 92, 62),
	Text = "Open",
}, desno)
local otvoriViseDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.fromScale(1, 1),
	Size = UDim2.new(0.5, -4, 0, 48),
	Text = "Open 3",
}, desno)

local rundaNatpis = Stil.tekst({
	Name = "DoRunde",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(460, 26),
	FontFace = Stil.FONT_JAK,
	TextSize = 20,
	TextStrokeTransparency = 0.4,
	Text = "",
	Visible = false,
}, gui)

-- ispod nagrade: pity + Open next / Done (donjih 18% ekrana je slobodno za ovo)
local dno = Stil.napravi("Frame", {
	Name = "Dno",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(380, 82),
	BackgroundTransparency = 1,
	Visible = false,
}, gui) :: Frame
Stil.dodajSkalu(dno, Vector2.new(380, 82))
local dnoPity = Stil.tekst({
	Size = UDim2.new(1, 0, 0, 20),
	TextSize = 15,
	TextStrokeTransparency = 0.5,
	Text = "",
}, dno)
local traka = Stil.napravi("Frame", {
	Position = UDim2.fromOffset(40, 22),
	Size = UDim2.new(1, -80, 0, 6),
	BackgroundColor3 = B.pozadina2,
	BorderSizePixel = 0,
}, dno) :: Frame
Stil.uglovi(traka, UDim.new(1, 0))
local trakaPuna = Stil.napravi("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = B.fenjer,
	BorderSizePixel = 0,
}, traka) :: Frame
Stil.uglovi(trakaPuna, UDim.new(1, 0))
local sledecaDugme = Stil.dugme({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(0.5, -5, 0, 46),
	BackgroundColor3 = Color3.fromRGB(46, 92, 62),
	Text = "Open next",
}, dno)
local gotovoDugme = Stil.dugme({
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.fromScale(1, 1),
	Size = UDim2.new(0.5, -5, 0, 46),
	Text = "Done",
}, dno)

------------------------------------------------------------------ jele iz ranca, grupisane

type Jela = { id: string, vrsta: string, biom: string, nivo: number, sreca: number? }
type Grupa = { kljuc: string, vrsta: string, biom: string, nivo: number, sreca: number?, ids: { string } }

local potrosene: { [string]: boolean } = {} -- otvorene, a novi pregled profila još nije stigao

local function ranac(): { Jela }
	local p = ProfilKlijent.pregled()
	local izlaz: { Jela } = {}
	if p then
		for _, j in p.ranac do
			if not potrosene[j.id] then
				table.insert(izlaz, j)
			end
		end
	end
	return izlaz
end

local function kljucGrupe(j: Jela): string
	return j.vrsta .. "|" .. j.biom .. "|" .. j.nivo .. "|" .. (j.sreca or 0)
end

local function grupe(): { Grupa }
	local poKljucu: { [string]: Grupa } = {}
	local izlaz: { Grupa } = {}
	for _, j in ranac() do
		local k = kljucGrupe(j)
		local g = poKljucu[k]
		if not g then
			g = { kljuc = k, vrsta = j.vrsta, biom = j.biom, nivo = j.nivo, sreca = j.sreca, ids = {} }
			poKljucu[k] = g
			table.insert(izlaz, g)
		end
		table.insert(g.ids, j.id)
	end
	table.sort(izlaz, function(a: Grupa, b: Grupa): boolean
		if a.nivo ~= b.nivo then
			return a.nivo > b.nivo
		end
		return a.kljuc < b.kljuc
	end)
	return izlaz
end

local izabrana: string? = nil
local levoDugme: TextButton? = nil
local u_toku = false

local function pityRed(s: L.StanjePity): string
	return ("%s or better in %d %s"):format(s.retkost, s.preostalo, if s.preostalo == 1 then "open" else "opens")
end

local function boja(c: Color3, t: string): string
	return ('<font color="#%s">%s</font>'):format(c:ToHex(), t)
end

local function osvezi()
	local broj = #ranac()
	if levoDugme then
		levoDugme.Visible = broj > 0 and not RK.uRundi()
		levoDugme.Text = ("Open trees (%d)"):format(broj)
	end
	if not prozor.Visible then
		return
	end
	local sve = grupe()
	local nadjena: Grupa? = nil
	for _, g in sve do
		if g.kljuc == izabrana then
			nadjena = g
		end
	end
	local g = nadjena or sve[1]
	izabrana = if g then g.kljuc else nil

	for _, d in lista:GetChildren() do
		if d:IsA("GuiButton") then
			d:Destroy()
		end
	end
	for i, x in sve do
		local d = Stil.dugme({
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 58),
			Text = "",
			BackgroundTransparency = if x == g then 0 else 0.4,
		}, lista)
		local ivica = d:FindFirstChildOfClass("UIStroke") :: UIStroke
		if x == g then
			ivica.Color = KO.BOJA_JELE[x.vrsta] or B.ivica
			ivica.Thickness = 2.5
		end
		Stil.tekst({
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -60, 0, 24),
			FontFace = Stil.FONT_JAK,
			TextSize = 18,
			TextColor3 = KO.BOJA_JELE[x.vrsta] or B.tekst,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = ("%s  Lv %d"):format(KO.IME_JELE[x.vrsta] or x.vrsta, x.nivo),
		}, d)
		Stil.tekst({
			Position = UDim2.fromOffset(12, 30),
			Size = UDim2.new(1, -60, 0, 20),
			TextSize = 14,
			TextColor3 = B.tekstSlab,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = imeBioma(x.biom) .. (if x.sreca then "  Lucky" else ""),
		}, d)
		Stil.tekst({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(44, 28),
			FontFace = Stil.FONT_JAK,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "x" .. #x.ids,
		}, d)
		d.Activated:Connect(function()
			izabrana = x.kljuc
			osvezi()
		end)
	end

	naslov.Text = ("Your trees  %d/%d"):format(broj, KonfigProfila.RANAC_MAX)
	otvoriJednuDugme.Visible = g ~= nil
	otvoriViseDugme.Visible = broj >= 2
	otvoriViseDugme.Text = ("Open %d"):format(math.min(broj, KO.NAJVISE_ODJEDNOM))
	if not g then
		sanse.Text = "No trees yet. Bring some back from the woods."
		pityTekst.Text = ""
		return
	end
	local linije = {}
	for _, i in L.ishodi(g.vrsta, g.biom, L.nivoSrece(g)) do
		table.insert(linije, boja(bojaRetkosti(i.retkost), i.ime) .. "  " .. L.procenat(i.sansa))
	end
	sanse.Text = table.concat(linije, "\n")
	local p = ProfilKlijent.pregled()
	local pity = {}
	for _, s in L.stanjePity(if p then p.pity else {}, g.vrsta, g.biom) do
		table.insert(pity, pityRed(s))
	end
	pityTekst.Text = table.concat(pity, "\n")
end

local function prikaziProzor(da: boolean)
	if da and (u_toku or RK.uRundi()) then
		return
	end
	if prozor.Visible == da then
		return
	end
	prozor.Visible = da
	UIDogadjaji.OtvorenProzor:Fire(if da then "Otvaranje" else nil)
	osvezi()
end

------------------------------------------------------------------ dok predstava traje: HUD sakriven, lik stoji

-- sakriva se SVE osim predstave i ovog ekrana (runda, stamina, Quiet, probna dugmad...)
local OSTAJE = { TillDawn_OtvaranjeFX = true, TillDawn_OtvaranjeRezerva = true, [gui.Name] = true, TouchGui = true }
local sakriveni: { ScreenGui } = {}

-- Uključi/isključi hodanje. Ne sme da čeka: PlayerModule je od nove verzije Robloxa u StarterPlayer, a ne u PlayerScripts,
-- pa je WaitForChild ovde ranije stajao 5 s posle svakog klika na "Open".
local function hodanje(da: boolean)
	local ok, greska = pcall(function()
		local nov = game:GetService("StarterPlayer"):FindFirstChild("PlayerModule")
		if nov then
			(require(nov :: any) :: any).ControlModule.Enabled = da
			return
		end
		local skripte = LP:FindFirstChildOfClass("PlayerScripts")
		local stari = skripte and skripte:FindFirstChild("PlayerModule")
		if stari then
			local k = (require(stari :: any) :: any):GetControls()
			if da then
				k:Enable()
			else
				k:Disable()
			end
		end
	end)
	if not ok then
		warn("[TillDawn] Otvaranje, hodanje: " .. tostring(greska))
	end
end

-- runda sme da počne dok otvaranje traje: ekran koji neka tema tada upali sačeka kraj predstave
local vezeEkrana: { RBXScriptConnection } = {}

local function zamrzni(da: boolean)
	LP:SetAttribute("TD_Otvara", if da then true else nil) -- lokalno: čitaju RundaHud i Cuvar
	for _, v in vezeEkrana do
		v:Disconnect()
	end
	table.clear(vezeEkrana)
	-- lik ostaje na placu: bez ovoga "pritisni E" stoji preko jele, a E (tap) bi usput pritisnulo i dugme na placu
	PPS.Enabled = not da
	if da then
		for _, g in PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and not OSTAJE[g.Name] then
				g.Enabled = false
				table.insert(sakriveni, g)
			end
			if g:IsA("ScreenGui") and not OSTAJE[g.Name] then
				table.insert(vezeEkrana, g:GetPropertyChangedSignal("Enabled"):Connect(function()
					if g.Enabled then
						g.Enabled = false
						if not table.find(sakriveni, g) then
							table.insert(sakriveni, g)
						end
					end
				end))
			end
		end
		hodanje(false)
	else
		for _, g in sakriveni do
			g.Enabled = true
		end
		table.clear(sakriveni)
		hodanje(true)
	end
end

------------------------------------------------------------------ tok otvaranja

local trenutna: any = nil -- predstava koja traje
local tok = 0 -- broj toka; prekid ga poveća, pa stari tok sam stane
local naKraju: string? = nil -- poruka koja čeka da se HUD vrati
local neprikazane: { [string]: L.Rezultat } = {}

local RAZLOZI = {
	Zahtev = "That tree could not be opened.",
	Runda = "You can't open trees during a round.",
	NemaJele = "That tree is no longer in your backpack.",
	Pun = "You can't carry any more of that powerup. Use some first.",
} :: { [string]: string }

local function poruka(tekst: string, vrsta: string)
	UIDogadjaji.Poruka:Fire(tekst, vrsta, 5)
end

-- nagrade koje je server dao, a karta nije stigla da se pokaže
local function javiNeprikazane()
	for _, r in neprikazane do
		poruka(("You got %s (%s)."):format(r.ime, r.retkost), "Nagrada")
	end
	table.clear(neprikazane)
end

local zatraziSad: (() -> ())? = nil -- traži nagradu za jelu koja čeka prvi tap

local function kraj()
	tok += 1
	zatraziSad = nil
	u_toku = false
	trenutna = nil
	dno.Visible = false
	zamrzni(false)
	if naKraju then
		poruka(naKraju, "Upozorenje")
		naKraju = nil
	end
	javiNeprikazane()
	osvezi()
end

local function prekini()
	prikaziProzor(false)
	if not u_toku then
		return
	end
	local p = trenutna
	if p then
		pcall(p.otkazi, p)
	end
	kraj()
end

-- čeka signal, ali ne duže od max sekundi; false = isteklo, tok je prekinut ili se predstava
-- sama otkazala (OtvaranjeFX to radi kad server ne odgovori 10 s)
local function sacekaj(signal: any, krajSignal: any, max: number, moj: number, uradi: () -> (), predstava: any?): boolean
	local stiglo, ugasena = false, false
	local veza = signal:Connect(function()
		stiglo = true
	end)
	local vezaKraj = krajSignal:Connect(function()
		ugasena = true
	end)
	uradi()
	local rok = os.clock() + max
	while not stiglo and not ugasena and os.clock() < rok and tok == moj do
		task.wait()
		if predstava and predstava.cekaTap == true then
			rok = os.clock() + max
		end
	end
	veza:Disconnect()
	vezaKraj:Disconnect()
	return stiglo and tok == moj
end

local function nagrada(r: L.Rezultat): any
	local p = ProfilKlijent.pregled()
	return {
		tip = r.tip,
		id = r.id,
		retkost = r.retkost,
		ime = r.ime,
		opis = r.opis,
		nov = r.nov,
		slot = r.slot,
		smePreskok = p ~= nil and L.smePreskok(p.tutorijal, r.retkost),
	}
end

local function prikaziDno(r: L.Rezultat)
	local s = r.pity[1]
	dnoPity.Visible = s ~= nil
	traka.Visible = s ~= nil
	if s then
		dnoPity.Text = if r.pityPogodak then "Lucky streak paid off! " .. pityRed(s) else pityRed(s)
		trakaPuna.BackgroundColor3 = bojaRetkosti(s.retkost)
		trakaPuna.Size = UDim2.fromScale(math.clamp((s.prag - s.preostalo) / s.prag, 0, 1), 1)
	end
	sledecaDugme.Visible = #ranac() > 0 and not RK.uRundi()
	gotovoDugme.Position = UDim2.fromScale(if sledecaDugme.Visible then 1 else 0.75, 1)
	dno.Visible = true
end

-- Šalje zahtev i pamti nagrade. nil = odbijeno (poruka je već prikazana ako je tok još živ).
local function trazi(ids: { string }, moj: number): { L.Rezultat }?
	local ok, odgovor = pcall(function()
		return otvoriRemote:InvokeServer(ids)
	end)
	if ok and odgovor == nil then
		-- server je odbacio poruku (previše zaredom), ništa nije otvoreno: probaj još jednom
		task.wait(0.8)
		ok, odgovor = pcall(function()
			return otvoriRemote:InvokeServer(ids)
		end)
	end
	local o = if ok then odgovor :: L.Odgovor? else nil
	if o and o.ok then
		for _, r in o.rezultati do
			potrosene[r.jelaId] = true
			neprikazane[r.jelaId] = r
		end
		if tok ~= moj then
			javiNeprikazane() -- prekinuto dok je zahtev putovao
			osvezi()
			return nil
		end
		return o.rezultati
	end
	if tok == moj then
		poruka(RAZLOZI[(o and o.razlog) or ""] or "Something went wrong. Please try again.", "Upozorenje")
	end
	return nil
end

local function kartaVidjena(r: L.Rezultat)
	neprikazane[r.jelaId] = nil
	vidjenoRemote:FireServer(r.jelaId)
end

-- s do početka runde (dan na placu + glasanje); nil = ne zna se ili runda ne kreće
local function doRunde(): number?
	if (tonumber(workspace:GetAttribute("TD_Runda_FazaKraj")) or 0) <= 0 then
		return nil
	end
	local faza = RK.faza()
	if faza == "Plac" then
		return RK.preostalo() + KR.GLASANJE_SEKUNDI
	elseif faza == "Glasanje" then
		return RK.preostalo()
	end
	return nil
end

local function otvori(jele: { Jela })
	if #jele == 0 then
		return
	end
	if RK.uRundi() then
		poruka(RAZLOZI.Runda, "Upozorenje")
		return
	end
	prikaziProzor(false)
	dno.Visible = false
	tok += 1
	local moj = tok
	if not u_toku then
		u_toku = true
		zamrzni(true)
	end

	local grupa: { any } = {}
	local ids: { string } = {}
	local mesto: { [string]: number } = {}
	for i, j in jele do
		table.insert(grupa, { vrsta = j.vrsta, biom = j.biom, nivo = j.nivo })
		table.insert(ids, j.id)
		mesto[j.id] = i
	end
	-- Jele stoje jedna pored druge, tapovi tresu sve, pa se otvaraju jedna po jedna. Nagrade se traže od servera tek na
	-- prvi tap (najređa stigne poslednja): ako igrač ne tapne, jela ostaje u rancu. Ako pre tapa krene runda, traže se
	-- TRAZI_PRE_RUNDE s ranije.
	local p = pusti({ jela = grupa[1], grupa = if #grupa > 1 then grupa else nil, red = 1 })
	trenutna = p
	local rezultati: { L.Rezultat }? = nil
	local trazeno, odbijeno = false, false
	local function zatrazi()
		if trazeno or tok ~= moj then
			return
		end
		trazeno = true
		local rez = trazi(ids, moj)
		if tok ~= moj then
			return
		end
		if rez then
			rezultati = rez
			local n = nagrada(rez[1])
			n.mesto = mesto[rez[1].jelaId]
			p:postaviNagradu(n)
		else
			odbijeno = true
			prekini()
		end
	end
	zatraziSad = zatrazi
	local vidi = sacekaj(p.Karta, p.Kraj, CEKA_KARTU, moj, function()
		if p.Krenulo then
			p.Krenulo:Connect(function()
				task.spawn(zatrazi)
			end)
		else
			task.spawn(zatrazi) -- rezervna predstava nema tapove
		end
	end, p)
	if odbijeno or tok ~= moj then
		return
	end
	if not vidi or not rezultati then
		prekini()
		return
	end
	for i, r in rezultati do
		if i > 1 then
			p = pusti({ jela = r.jela, grupa = grupa, red = i, mesto = mesto[r.jelaId] })
			trenutna = p
			vidi = sacekaj(p.Karta, p.Kraj, CEKA_KARTU, moj, function()
				p:postaviNagradu(nagrada(r))
			end)
			if tok ~= moj then
				return
			end
			if not vidi then
				prekini()
				return
			end
		end
		kartaVidjena(r)
		if i == #rezultati then
			prikaziDno(r)
			if #rezultati < #jele then
				naKraju = "Some trees could not be opened. They are still in your backpack."
			end
		else
			if p.Dodir then
				sacekaj(p.Dodir, p.Kraj, KARTA_U_NIZU, moj, function() end)
			else
				task.wait(KARTA_U_NIZU)
			end
			if tok ~= moj then
				return
			end
		end
	end
end

local function zavrsi()
	local p = trenutna
	if not u_toku or not p then
		return
	end
	dno.Visible = false
	trenutna = nil
	local moj = tok
	sacekaj(p.Kraj, p.Kraj, 5, moj, function()
		p:zatvori()
	end)
	if tok == moj then
		kraj()
	end
end

-- dok traje otvaranje HUD je sakriven, pa odbrojavanje do runde stoji ovde
task.spawn(function()
	local kartaOd: number? = nil
	while true do
		task.wait(0.25)
		local s = if u_toku then doRunde() else nil
		local uRundi = u_toku and RK.uRundi()
		rundaNatpis.Visible = uRundi or (s ~= nil and s <= ODBROJAVANJE)
		if uRundi then
			rundaNatpis.Text = "The round has started. You are in the woods."
		elseif s then
			rundaNatpis.Text = ("Round starts in %d"):format(math.ceil(s))
		end
		if s and s <= TRAZI_PRE_RUNDE and zatraziSad then
			local f = zatraziSad
			zatraziSad = nil
			task.spawn(f)
		end
		if uRundi and dno.Visible then
			sledecaDugme.Visible = false
			gotovoDugme.Position = UDim2.fromScale(0.75, 1)
			local od = kartaOd or os.clock()
			kartaOd = od
			if os.clock() - od >= KARTA_U_RUNDI then
				kartaOd = nil
				zavrsi()
			end
		else
			kartaOd = nil
		end
	end
end)

------------------------------------------------------------------ dugmad

zatvoriDugme.Activated:Connect(function()
	prikaziProzor(false)
end)
otvoriJednuDugme.Activated:Connect(function()
	for _, j in ranac() do
		if kljucGrupe(j) == izabrana then
			otvori({ j })
			return
		end
	end
end)
otvoriViseDugme.Activated:Connect(function()
	-- poslednje dobijene (iz upravo završene runde)
	local sve = ranac()
	local jele = {}
	for i = #sve, math.max(1, #sve - KO.NAJVISE_ODJEDNOM + 1), -1 do
		table.insert(jele, sve[i])
	end
	otvori(jele)
end)
sledecaDugme.Activated:Connect(function()
	if not dno.Visible then
		return
	end
	local sve = ranac()
	local sledeca = sve[#sve]
	for _, j in sve do
		if kljucGrupe(j) == izabrana then
			sledeca = j
			break
		end
	end
	if sledeca then
		-- novu predstavu FX pušta preko stare, bez skoka kamere; rezerva se mora zatvoriti
		local stara = trenutna
		if stara and fx() == Rezerva then
			stara:zatvori()
		end
		otvori({ sledeca })
	else
		zavrsi()
	end
end)
gotovoDugme.Activated:Connect(zavrsi)

task.spawn(function()
	while not Hud.levo do
		task.wait(0.2)
	end
	local d = Stil.dugme({
		Name = "OtvaranjeDugme",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(150, 40),
		BackgroundColor3 = Color3.fromRGB(46, 92, 62),
		Text = "Open trees",
		TextSize = 17,
		Visible = false,
	}, Hud.levo)
	d.Activated:Connect(function()
		prikaziProzor(not prozor.Visible)
	end)
	levoDugme = d
	osvezi()
end)

UIDogadjaji.OtvorenProzor:Connect(function(ime: any)
	if ime ~= nil and ime ~= "Otvaranje" and prozor.Visible then
		prozor.Visible = false
	end
end)

ProfilKlijent.Promenjen:Connect(function(p: any)
	-- jele koje više nisu u rancu ne moramo da pamtimo
	local ima: { [string]: boolean } = {}
	for _, j in p.ranac do
		ima[j.id] = true
	end
	for id in potrosene do
		if not ima[id] then
			potrosene[id] = nil
		end
	end
	osvezi()
end)

-- Plac: "Open now" na panju i prozor sa bine
UIDogadjaji.OtvoriJele:Connect(function(jele: any)
	if not u_toku then
		otvori(jele)
	else
		poruka("That tree is in your backpack.", "Info")
	end
end)
UIDogadjaji.TraziProzor:Connect(function(ime: any)
	if ime == "Otvaranje" then
		prikaziProzor(true)
	end
end)

LP:GetAttributeChangedSignal("TD_Uloga"):Connect(function()
	if RK.uRundi() then
		prikaziProzor(false) -- izbor jele se zatvori, a započeto otvaranje ide dalje
	end
	osvezi()
end)
LP:GetAttributeChangedSignal("TD_Stanje"):Connect(function()
	if LP:GetAttribute("TD_Stanje") == "Pao" then
		prekini() -- oboren je: mora odmah da vidi da puzi i da mu treba pomoć
	end
end)
LP.CharacterAdded:Connect(prekini)

------------------------------------------------------------------ objave (Legendary i ređe)

local function uCetu(tekst: string, r: string)
	local kanali = TextChatService:FindFirstChild("TextChannels")
	local kanal = kanali and (kanali:FindFirstChild("RBXSystem") or kanali:FindFirstChild("RBXGeneral"))
	if kanal and kanal:IsA("TextChannel") then
		local cist = string.gsub(string.gsub(string.gsub(tekst, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
		kanal:DisplaySystemMessage(boja(bojaRetkosti(r), cist))
	end
end

Remotes.dogadjaj("Otvaranje_Objava").OnClientEvent:Connect(function(o: any)
	if type(o) ~= "table" or type(o.igrac) ~= "string" or type(o.ime) ~= "string" or not KO.RANG[o.retkost] then
		return
	end
	local tekst = if o.drugiServer
		then ("%s opened a %s on another server: %s!"):format(o.igrac, string.upper(o.retkost), o.ime)
		else ("%s opened a %s: %s!"):format(o.igrac, string.upper(o.retkost), o.ime)
	uCetu(tekst, o.retkost)
	-- ko je u rundi vidi samo red u četu: poruka i stub bi mu smetali u šumi
	if RK.uRundi() then
		return
	end
	if o.userId ~= LP.UserId then
		poruka(tekst, "Server")
	end
	local placevi = workspace:FindFirstChild("TillDawn_Placevi")
	local plac = if type(o.plac) == "number" and placevi then placevi:FindFirstChild("Plac_" .. o.plac) else nil
	if plac and plac:IsA("Model") then
		local ok, greska = pcall(fx().stub, plac:GetPivot().Position, o.retkost)
		if not ok then
			warn("[TillDawn] OtvaranjeFX.stub: " .. tostring(greska))
		end
	end
end)

------------------------------------------------------------------ samo Studio: dugme "Test trees"

if RunService:IsStudio() then
	local probaRemote = Remotes.dogadjaj("Otvaranje_ProbaStudio")
	local vrste = KonfigProfila.VRSTE_JELA
	local v = 1
	local d = Stil.dugme({
		Name = "Proba",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 170, 1, -12),
		Size = UDim2.fromOffset(110, 30),
		TextSize = 14,
		Text = "Test trees",
	}, gui)
	local panel = Stil.ploca({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 170, 1, -48),
		Size = UDim2.fromOffset(150, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, gui)
	Stil.napravi("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	local function red(i: number, tekst: string, b: Color3, fn: (TextButton) -> ())
		local x = Stil.dugme({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 28), TextSize = 14, TextColor3 = b, Text = tekst }, panel)
		x.Activated:Connect(function()
			fn(x)
		end)
	end
	red(0, "Type: " .. KO.IME_JELE[vrste[v]], B.tekst, function(x)
		v = v % #vrste + 1
		x.Text = "Type: " .. KO.IME_JELE[vrste[v]]
	end)
	red(1, "+3 random trees", B.tekst, function()
		probaRemote:FireServer(vrste[v], "Bilo")
	end)
	for i, r in KO.RETKOSTI do
		red(i + 1, "+1 sure " .. r, bojaRetkosti(r), function()
			probaRemote:FireServer(vrste[v], r)
		end)
	end
	d.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			d.Visible = not u_toku
			if u_toku then
				panel.Visible = false
			end
		end
	end)
end

osvezi()
