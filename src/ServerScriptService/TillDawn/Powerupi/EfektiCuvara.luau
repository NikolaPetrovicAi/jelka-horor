--!strict
--[[
	EFEKTI ČUVARA  (ModuleScript "EfektiCuvara" u ServerScriptService.TillDawn.Powerupi) — samo server

	E.efekti[id](igrac, smer) -> string?       nil = uspelo; string = razlog za igrača (engleski), upotreba se ne troši
	E.pasivni[id] = { pocni(igrac), zavrsi(igrac) }
	E.opet[id](igrac)                          pritisak dok efekat traje (Burrow: izroni)
	E.otkucaj(t)                               zamke, vrane i tragovi mirisa (zove Powerupi)
	E.poboljsajSluh(pozicija, jacina, vrsta) -> jacina    Listen Close
]]

local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Deljeno = TD:WaitForChild("Powerupi")
local K = require(Deljeno:WaitForChild("KonfigEfekata"))
local L = require(Deljeno:WaitForChild("PowerupLogika"))
local KB = require(TD:WaitForChild("Buka"):WaitForChild("KonfigBuke"))
local BL = require(TD:WaitForChild("Buka"):WaitForChild("BukaLogika"))
local BotIgrac = require(TD:WaitForChild("Botovi"):WaitForChild("BotIgrac"))

local TDS = SSS:WaitForChild("TillDawn")
local RemotesServer = require(TDS:WaitForChild("Osnova"):WaitForChild("RemotesServer"))
local Buka = require(TDS:WaitForChild("Buka"):WaitForChild("Buka"))
local Cuvar = require(TDS:WaitForChild("Cuvar"):WaitForChild("Cuvar"))
local Botovi = TDS:WaitForChild("Botovi")
local BotLik = require(Botovi:WaitForChild("BotLik"))
local BotKretanje = require(Botovi:WaitForChild("BotKretanje"))
local Radnje = require(script.Parent:WaitForChild("Radnje"))
local Tragaci = require(script.Parent:WaitForChild("EfektiTragaca"))

local E = {}

------------------------------------------------------------------ zamke i vrane (čuvarevi znaci na mapi)
type Zamka = { znak: Part, poz: Vector3, cfg: { [string]: number } }
type Vrana = { znak: Part, poz: Vector3, cfg: { [string]: number }, samoPokret: boolean, unutra: { [Player]: boolean }, tisinaDo: number }
local zamke: { Zamka } = {}
local vrane: { Vrana } = {}

local function postaviZamku(poz: Vector3, cfg: { [string]: number })
	table.insert(zamke, { znak = Radnje.znak("Zamka", poz), poz = poz, cfg = cfg })
end

local function dodajVranu(poz: Vector3, cfg: { [string]: number }, samoPokret: boolean): Vrana
	local v: Vrana = {
		znak = Radnje.znak("Vrana", poz),
		poz = poz,
		cfg = cfg,
		samoPokret = samoPokret,
		unutra = {},
		tisinaDo = 0,
	}
	table.insert(vrane, v)
	return v
end

local function ukloniVranu(v: Vrana)
	local i = table.find(vrane, v)
	if i then
		table.remove(vrane, i)
	end
	v.znak:Destroy()
end

local function vodoravno(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function proveriZamke(tragaci: { Player })
	for i = #zamke, 1, -1 do
		local z = zamke[i]
		for _, p in tragaci do
			local poz = (Radnje.koren(p) :: BasePart).Position
			if vodoravno(poz, z.poz) <= z.cfg.krug and math.abs(poz.Y - z.poz.Y) < 7 then
				table.remove(zamke, i)
				z.znak:Destroy()
				Buka.prijavi(z.poz + Vector3.new(0, 1, 0), z.cfg.jacina, p, "Powerup", z.cfg.domet)
				RemotesServer.posaljiSvima("Powerup_Efekat", "Zamka", { poz = z.poz })
				Radnje.brzina(p, "Zamka", z.cfg.brzina, nil)
				Radnje.pokreni({
					traje = z.cfg.usporen,
					kraj = function()
						Radnje.brzina(p, "Zamka", nil, nil)
					end,
				})
				break
			end
		end
	end
end

local function proveriVrane(tragaci: { Player }, t: number)
	for _, v in vrane do
		local grakce = false
		local sad: { [Player]: boolean } = {}
		for _, p in tragaci do
			if vodoravno((Radnje.koren(p) :: BasePart).Position, v.poz) <= v.cfg.krug then
				sad[p] = true
				if v.samoPokret then
					grakce = grakce or Buka.brzina(p) >= v.cfg.minBrzina
				else
					grakce = grakce or not v.unutra[p] -- jednom kad uđe u krug
				end
			end
		end
		v.unutra = sad
		if grakce and t >= v.tisinaDo then
			v.tisinaDo = t + v.cfg.pauza
			Buka.prijavi(v.poz + Vector3.new(0, 1, 0), v.cfg.jacina, nil, "Powerup", v.cfg.domet)
			RemotesServer.posaljiSvima("Powerup_Efekat", "Graktanje", { poz = v.poz })
		end
	end
end

------------------------------------------------------------------ miris: kuda su tragači hodali
type Tacka = { poz: Vector3, t: number }
local tragovi: { [Player]: { Tacka } } = {}
local sledeciTrag = 0

local function pamtiTragove(tragaci: { Player }, t: number)
	if t < sledeciTrag then
		return
	end
	local C = K.EFEKTI.Scent
	sledeciTrag = t + C.svakih
	for _, p in tragaci do
		local l = tragovi[p]
		if not l then
			l = {}
			tragovi[p] = l
		end
		local poz = (Radnje.koren(p) :: BasePart).Position - Vector3.new(0, 2.2, 0)
		local zadnja = l[#l]
		if not zadnja or (zadnja.poz - poz).Magnitude > 1 then
			table.insert(l, { poz = poz, t = t })
		end
	end
	for p, l in tragovi do
		while l[1] and t - l[1].t > C.pamti do
			table.remove(l, 1)
		end
		if #l == 0 then
			tragovi[p] = nil
		end
	end
end

-- Delovi tragova novijih od `od`: { a, b, vreme, a, b, vreme, ... }
local function deloviTraga(oko: Vector3, od: number): { any }
	local C = K.EFEKTI.Scent
	local t: { any } = {}
	for _, l in tragovi do
		for i = 2, #l do
			local a, b = l[i - 1], l[i]
			if b.t > od and (b.poz - a.poz).Magnitude < C.prekid and (b.poz - oko).Magnitude <= C.krug then
				table.insert(t, a.poz)
				table.insert(t, b.poz)
				table.insert(t, b.t)
			end
		end
	end
	return t
end

------------------------------------------------------------------ Listen Close
local slusaBlizu: { [Player]: boolean } = {}

function E.poboljsajSluh(poz: Vector3, jacina: number, vrsta: string?): number
	local C = K.EFEKTI.ListenClose
	if vrsta ~= "Korak" or jacina >= C.jacina or next(slusaBlizu) == nil then
		return jacina
	end
	for c in slusaBlizu do
		local k = Radnje.koren(c)
		if k and (k.Position - poz).Magnitude <= C.krug then
			return C.jacina
		end
	end
	return jacina
end

E.pasivni = {
	ListenClose = {
		pocni = function(igrac: Player)
			slusaBlizu[igrac] = true
		end,
		zavrsi = function(igrac: Player)
			slusaBlizu[igrac] = nil
		end,
	},
} :: { [string]: { pocni: (Player) -> (), zavrsi: (Player) -> () } }

------------------------------------------------------------------ zajedničko
function E.otkucaj(t: number)
	local tragaci = Radnje.tragaci()
	pamtiTragove(tragaci, t)
	proveriZamke(tragaci)
	proveriVrane(tragaci, t)
end

function E.ocisti()
	table.clear(zamke)
	table.clear(vrane)
	table.clear(tragovi)
	table.clear(slusaBlizu)
	sledeciTrag = 0
end

local function ubrzaj(igrac: Player, kljuc: string, mnozilac: number, traje: number, kraj: (() -> ())?): Radnje.Radnja
	Radnje.brzina(igrac, kljuc, mnozilac, nil)
	return Radnje.pokreni({
		vlasnik = igrac,
		traje = traje,
		kraj = function()
			Radnje.brzina(igrac, kljuc, nil, nil)
			if kraj then
				kraj()
			end
		end,
	})
end

------------------------------------------------------------------ na pritisak
E.efekti = {} :: { [string]: (Player, Vector3) -> string? }
E.opet = {} :: { [string]: (Player) -> () }
local F = E.efekti

function F.LongReach(igrac: Player): string?
	Cuvar.sledeciDomet(igrac, K.EFEKTI.LongReach.domet)
	return nil
end

function F.CrowWatch(igrac: Player): string?
	local poz = Radnje.podNogama(igrac)
	if not poz then
		return "The crow needs solid ground."
	end
	dodajVranu(poz, K.EFEKTI.CrowWatch, false)
	return nil
end

function F.OpenEyes(igrac: Player): string?
	local C = K.EFEKTI.OpenEyes
	RemotesServer.posalji("Powerup_Efekat", igrac, "VidiSve", { traje = C.traje })
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.traje,
		svakih = 0.1,
		korak = function()
			local mesta: { Vector3 } = {}
			for _, p in Radnje.tragaci() do
				table.insert(mesta, (Radnje.koren(p) :: BasePart).Position)
			end
			RemotesServer.posalji("Powerup_Pozicije", igrac, "Tragaci", mesta)
		end,
		kraj = function()
			RemotesServer.posalji("Powerup_Efekat", igrac, "VidiSve", { traje = 0 })
			if not Cuvar.jeCuvar(igrac) then
				return
			end
			Radnje.brzina(igrac, "OpenEyes", nil, true)
			Radnje.pokreni({
				vlasnik = igrac,
				traje = C.bezTrka,
				kraj = function()
					Radnje.brzina(igrac, "OpenEyes", nil, nil)
				end,
			})
		end,
	})
	return nil
end

function F.Snare(igrac: Player): string?
	local poz = Radnje.podNogama(igrac)
	if not poz then
		return "The snare needs solid ground."
	end
	postaviZamku(poz, K.EFEKTI.Snare)
	return nil
end

function F.EchoPulse(igrac: Player): string?
	local C = K.EFEKTI.EchoPulse
	local centar = (Radnje.koren(igrac) :: BasePart).Position
	RemotesServer.posaljiSvima("Powerup_Efekat", "Udar", { poz = Radnje.podNogama(igrac) or centar, krug = C.krug })
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.traje,
		svakih = C.svakih,
		korak = function()
			for _, p in Radnje.tragaci() do
				local poz = (Radnje.koren(p) :: BasePart).Position
				if (poz - centar).Magnitude <= C.krug and Buka.brzina(p) >= C.minBrzina and not Tragaci.uTisini(poz) then
					RemotesServer.posalji("BukaTalas", igrac, poz, C.jacina)
				end
			end
		end,
	})
	return nil
end

local rovovi: { [Player]: Radnje.Radnja } = {}
function F.Burrow(igrac: Player): string?
	local C = K.EFEKTI.Burrow
	local lik = igrac.Character :: Model
	Cuvar.podZemlju(igrac, true)
	lik:SetAttribute("TD_KorakZvuk", 0)
	rovovi[igrac] = ubrzaj(igrac, "Burrow", C.brzina, C.traje, function()
		rovovi[igrac] = nil
		Cuvar.podZemlju(igrac, false, C.zgrabiPosle)
		lik:SetAttribute("TD_KorakZvuk", nil)
	end)
	return nil
end

function E.opet.Burrow(igrac: Player)
	local r = rovovi[igrac]
	if r then
		Radnje.prekini(r)
	end
end

function F.Rush(igrac: Player): string?
	local C = K.EFEKTI.Rush
	ubrzaj(igrac, "Rush", C.brzina, C.traje)
	return nil
end

function F.Scent(igrac: Player): string?
	local C = K.EFEKTI.Scent
	local t0 = workspace:GetServerTimeNow()
	local poslato = t0 - C.pamti
	local kraj = t0 + C.traje
	Radnje.pokreni({
		vlasnik = igrac,
		traje = C.traje,
		svakih = C.svakih,
		korak = function(t: number)
			local k = Radnje.koren(igrac)
			if not k then
				return
			end
			local delovi = deloviTraga(k.Position, poslato)
			poslato = t
			if #delovi > 0 then
				RemotesServer.posalji("Powerup_Efekat", igrac, "Miris", { delovi = delovi, kraj = kraj, pamti = C.pamti })
			end
		end,
		kraj = function()
			RemotesServer.posalji("Powerup_Efekat", igrac, "Miris", { kraj = 0 })
		end,
	})
	return nil
end

function F.MurderOfCrows(igrac: Player): string?
	local C = K.EFEKTI.MurderOfCrows
	local centar = (Radnje.koren(igrac) :: BasePart).Position
	local jato: { Vrana } = {}
	for _, m in L.krug(C.vrana, C.poluprecnik, math.random() * 2 * math.pi) do
		local x, z = centar.X + m.x, centar.Z + m.z
		-- brdo ume da bude i 30 studova više ili niže na 60 studova
		table.insert(jato, dodajVranu(BotKretanje.naTlu(x, z, centar.Y), C, true))
	end
	Radnje.pokreni({
		traje = C.traje,
		kraj = function()
			for _, v in jato do
				ukloniVranu(v)
			end
		end,
	})
	return nil
end

function F.GraspingRoots(igrac: Player): string?
	local C = K.EFEKTI.GraspingRoots
	local k = Radnje.koren(igrac) :: BasePart
	local broj = 0
	for _, m in L.krug(C.zamki, C.poluprecnik, math.random() * 2 * math.pi) do
		local poz = Radnje.naTlu(k.Position.X + m.x, k.Position.Z + m.z, k.Position.Y)
		if poz then
			postaviZamku(poz, C)
			broj += 1
		end
	end
	return if broj == 0 then "The roots can't break through here." else nil
end

------------------------------------------------------------------ Phantom Twin: kopija koja juri najbliži zvuk
function F.PhantomTwin(igrac: Player, smer: Vector3): string?
	local C = K.EFEKTI.PhantomTwin
	local k = Radnje.koren(igrac) :: BasePart
	local lik = BotLik.novi(90, "The Listener")
	if not lik then
		return "Your twin won't answer right now."
	end
	-- glumi čuvara kao bot, ali nije učesnik: ne hvata, ne računa se u rundi
	lik:SetAttribute("TD_Dvojnik", true)
	lik:SetAttribute("TD_Uloga", "Cuvar")
	lik:SetAttribute("TD_Skin_ListenerTelo", igrac:GetAttribute("TD_Skin_ListenerTelo"))
	lik:PivotTo(k.CFrame * CFrame.new(3, 0.5, 0))
	lik.Name = "Dvojnik"
	CollectionService:AddTag(lik, "TD_Dvojnik") -- SatKoraka: isti koraci kao pravi
	lik.Parent = workspace
	local bot = BotIgrac.omotaj(lik)
	local koren = lik:FindFirstChild("HumanoidRootPart") :: BasePart
	Cuvar.postavi(bot)
	local kretac = BotKretanje.novi(lik)
	koren.Anchored = false

	local cilj = k.Position + smer * C.ispred
	local juri = false
	local veza = Buka.Zvuk:Connect(function(poz: Vector3, jacina: number, _izvor: Player?, domet: number?)
		if not koren.Parent then
			return
		end
		local ja = koren.Position
		local cuje = if domet then (poz - ja).Magnitude <= domet else BL.cuje(poz.X, poz.Y, poz.Z, ja.X, ja.Y, ja.Z, jacina, KB)
		if cuje and (not juri or vodoravno(poz, ja) <= vodoravno(cilj, ja) + 10) then
			cilj, juri = poz, true
		end
	end)
	local proslo = workspace:GetServerTimeNow()
	Radnje.pokreni({
		traje = C.traje,
		svakih = 0.1,
		korak = function(t: number)
			if not koren.Parent then
				return
			end
			if vodoravno(koren.Position, cilj) < 4 then
				juri = false -- stigao, sledeći zvuk je opet najbliži
				kretac.stani()
			else
				kretac.idi(cilj, "Trk")
			end
			kretac.korak(math.max(t - proslo, 0.05))
			proslo = t
		end,
		kraj = function()
			veza:Disconnect()
			if koren.Parent then
				RemotesServer.posaljiSvima("Powerup_Efekat", "Dah", { poz = koren.Position })
			end
			Cuvar.skini(bot)
			lik:Destroy()
		end,
	})
	return nil
end

return E
