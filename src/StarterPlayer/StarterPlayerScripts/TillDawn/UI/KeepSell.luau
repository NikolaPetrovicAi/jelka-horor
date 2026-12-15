--!strict
--[[
	KEEP / SELL  (ModuleScript u StarterPlayerScripts.TillDawn.UI)

	Server (T7) pošalje "Plac_PitajOdluku" (uid, vrstaId, cuvar, rokSekundi) kad igrač donese
	jelu koja budi čuvara. Prozor nudi:
	  Keep: zarada x KEEP_MNOZILAC noćas; ako preživi do zore -> Bound (+50% zauvek)
	  Sell: odmah Ekonomija.cenaProdaje(vrstaId), čuvar se smiruje
	Izbor ide serveru: "Plac_Odluka" (uid, "Keep" | "Sell"). Server odlučuje i šta je podrazumevano
	kad rok istekne (prozor se tada samo zatvori). Više pitanja zaredom ide u red.
]]

local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local TD = RS:WaitForChild("TillDawn")
local Osnova = TD:WaitForChild("Osnova")
local KonfigJela = require(Osnova:WaitForChild("KonfigJela"))
local KonfigCiklusa = require(Osnova:WaitForChild("KonfigCiklusa"))
local Ekonomija = require(Osnova:WaitForChild("Ekonomija"))
local UIDogadjaji = require(TD:WaitForChild("UI"):WaitForChild("UIDogadjaji"))

local Stil = require(script.Parent:WaitForChild("Stil"))

local B = Stil.BOJE

local M = {}

type Pitanje = { uid: string, vrstaId: string, cuvar: string, rok: number }

-- slanje izbora (main ga postavlja na remote; Demo ga ne šalje serveru)
M.posalji = function(_uid: string, _izbor: string) end :: (string, string) -> ()

local red: { Pitanje } = {}
local otvori: ((Pitanje) -> ())? = nil
local aktivno: Pitanje? = nil

function M.pitaj(uid: any, vrstaId: any, cuvar: any, rokSekundi: any)
	if type(uid) ~= "string" or type(vrstaId) ~= "string" or not KonfigJela.vrsta(vrstaId) then
		return
	end
	local rok = if type(rokSekundi) == "number" and rokSekundi == rokSekundi then math.clamp(rokSekundi, 3, 120) else 20
	local c = if type(cuvar) == "string" then string.sub(cuvar, 1, 40) else "Something"
	local p: Pitanje = { uid = uid, vrstaId = vrstaId, cuvar = c, rok = rok }
	if aktivno == nil and otvori then
		otvori(p)
	else
		table.insert(red, p)
	end
end

function M.pokreni(gui: ScreenGui)
	local zatamni = Stil.napravi("Frame", {
		Name = "KeepSell",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 20,
	}, gui) :: Frame

	local p = Stil.ploca({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 300),
		BackgroundTransparency = 0.05,
		ZIndex = 21,
	}, zatamni)
	-- duplo veće (Stil.UVECANJE), ali nikad veće od ekrana (telefon: ograničava visina)
	Stil.dodajSkalu(p, Vector2.new(560, 300))
	local ivicaProzora = p:FindFirstChildOfClass("UIStroke") :: UIStroke

	local function t(y: number, h: number, vel: number, font: Font?, z: number?): TextLabel
		return Stil.tekst({
			Position = UDim2.fromOffset(16, y),
			Size = UDim2.new(1, -32, 0, h),
			TextSize = vel,
			FontFace = font or Stil.FONT,
			ZIndex = z or 22,
		}, p)
	end
	local naslov = t(12, 34, 30, Stil.FONT_NASLOV)
	local podnaslov = t(46, 20, 17)
	local upozorenje = t(70, 40, 17)
	upozorenje.TextColor3 = B.tekst

	local function veliko(ime: string, x: number, boja: Color3, naziv: string): (TextButton, TextLabel)
		local d = Stil.dugme({
			Name = ime,
			Position = UDim2.new(x, if x == 0 then 16 else 6, 0, 120),
			Size = UDim2.new(0.5, -22, 0, 130),
			Text = "",
			ZIndex = 22,
		}, p)
		local iv = d:FindFirstChildOfClass("UIStroke")
		if iv then
			iv.Color = boja
			iv.Thickness = 2
		end
		Stil.tekst({
			Position = UDim2.fromOffset(10, 10),
			Size = UDim2.new(1, -20, 0, 30),
			FontFace = Stil.FONT_JAK,
			TextSize = 28,
			TextColor3 = boja,
			Text = naziv,
			ZIndex = 23,
		}, d)
		local opis = Stil.tekst({
			Position = UDim2.fromOffset(10, 44),
			Size = UDim2.new(1, -20, 1, -50),
			TextSize = 15,
			TextColor3 = B.tekst,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 23,
		}, d)
		return d, opis
	end
	local keep, keepOpis = veliko("Keep", 0, B.keep, "KEEP")
	local sell, sellOpis = veliko("Sell", 0.5, B.sell, "SELL")

	local rokTekst = t(258, 16, 14)
	rokTekst.TextColor3 = B.tekstSlab
	local rokOkvir = Stil.napravi("Frame", {
		Position = UDim2.new(0, 16, 0, 280),
		Size = UDim2.new(1, -32, 0, 6),
		BackgroundColor3 = B.pozadina2,
		BorderSizePixel = 0,
		ZIndex = 22,
	}, p) :: Frame
	Stil.uglovi(rokOkvir, UDim.new(1, 0))
	local rokTraka = Stil.napravi("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = B.fenjer,
		BorderSizePixel = 0,
		ZIndex = 23,
	}, rokOkvir) :: Frame
	Stil.uglovi(rokTraka, UDim.new(1, 0))

	local kraj = 0
	local veza: RBXScriptConnection? = nil

	local function sledece()
		if veza then
			veza:Disconnect()
			veza = nil
		end
		aktivno = nil
		if #red > 0 then
			local n = table.remove(red, 1) :: Pitanje
			if otvori then
				otvori(n)
			end
		else
			zatamni.Visible = false
			UIDogadjaji.OtvorenProzor:Fire(nil)
		end
	end

	local function izaberi(izbor: string)
		local a = aktivno
		if not a then
			return
		end
		M.posalji(a.uid, izbor)
		sledece()
	end
	keep.Activated:Connect(function()
		izaberi("Keep")
	end)
	sell.Activated:Connect(function()
		izaberi("Sell")
	end)

	otvori = function(q: Pitanje)
		aktivno = q
		local v = KonfigJela.vrsta(q.vrstaId) :: KonfigJela.Vrsta
		local r = KonfigJela.RETKOSTI[v.retkost]
		local boja = Stil.bojaRetkostiTekst(r.boja)
		naslov.Text = v.ime
		naslov.TextColor3 = boja
		ivicaProzora.Color = boja
		podnaslov.Text = r.ime .. " · " .. Ekonomija.formatPara(v.zarada) .. "/s"
		podnaslov.TextColor3 = B.tekstSlab
		upozorenje.Text = q.cuvar .. " is awake. It will come for this fir until dawn."
		keepOpis.Text = "Earns x" .. tostring(KonfigCiklusa.KEEP_MNOZILAC) .. " tonight.\nKeep it till dawn and it becomes Bound: +"
			.. tostring(math.floor((KonfigCiklusa.BOUND_MNOZILAC - 1) * 100 + 0.5)) .. "% forever."
		sellOpis.Text = Ekonomija.formatPara(Ekonomija.cenaProdaje(q.vrstaId)) .. " right now.\n" .. q.cuvar .. " goes back to sleep."
		kraj = os.clock() + q.rok
		zatamni.Visible = true
		p.Position = UDim2.new(0.5, 0, 0.5, 20)
		TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		UIDogadjaji.OtvorenProzor:Fire("KeepSell")
		if veza then
			veza:Disconnect()
		end
		veza = RunService.RenderStepped:Connect(function()
			local ostalo = kraj - os.clock()
			if ostalo <= 0 then
				sledece() -- server odlučuje šta je podrazumevano
				return
			end
			rokTraka.Size = UDim2.fromScale(ostalo / q.rok, 1)
			rokTekst.Text = "Decide in " .. tostring(math.ceil(ostalo)) .. "s"
		end)
	end

	if #red > 0 then
		sledece()
	end
end

return M
