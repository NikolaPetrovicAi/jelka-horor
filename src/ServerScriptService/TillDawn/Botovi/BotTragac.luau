--!strict
--[[
	BOT TRAGAC  (ModuleScript "BotTragac" u ServerScriptService.TillDawn.Botovi) – samo server

	Mozak bota koji se krije. Po važnosti:
	  1. oboren: puzi ka najbližem tragaču
	  2. čuvar blizu: malo kasni, pa beži trkom (glasno) ili čučne i ćuti
	  3. drugi tragač oboren: ide da ga digne
	  4. jela: ide do najbliže slobodne i vadi je (JeleSuma, najviše 3)
	  5. luta po biomu
	Buku mu računa Buka iz pređenog puta, kao svakom igraču. Lakši je plen: kasno primeti čuvara, često trči.

	  BotTragac.novi(bot, kretac, biom) -> (dt) -> ()    -- jedan otkucaj mozga
]]

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local TD = RS:WaitForChild("TillDawn")
local Deljeno = TD:WaitForChild("Botovi")
local K = require(Deljeno:WaitForChild("KonfigBota"))
local L = require(Deljeno:WaitForChild("BotLogika"))
local Ucesnici = require(Deljeno:WaitForChild("Ucesnici"))
local KR = require(TD:WaitForChild("Runda"):WaitForChild("KonfigRunde"))
local BotKretanje = require(script.Parent:WaitForChild("BotKretanje"))
local Skrivanje = require(SSS:WaitForChild("TillDawn"):WaitForChild("Skrivanje"):WaitForChild("Skrivanje"))

local T = K.TRAGAC
local rng = Random.new()
local function rnd(): number
	return rng:NextNumber()
end

local M = {}

-- Jele u rundi (tema JeleSuma): slobodne(), uzmiBot(bot, jela), vadi(bot), pusti(bot). Dok toga nema, bot samo luta.
local JS: any = nil
local jeleProbane = false
local function jele(): any
	if not jeleProbane then
		jeleProbane = true
		local f = SSS.TillDawn:FindFirstChild("JeleSuma")
		local m = f and f:FindFirstChild("JeleSuma")
		if m and m:IsA("ModuleScript") then
			local ok, mod = pcall(require, m)
			local j = mod :: any
			if ok and type(j.slobodne) == "function" and type(j.uzmiBot) == "function" and type(j.vadi) == "function" then
				JS = j
			end
		end
	end
	return JS
end

local function pozicija(p: Player): Vector3?
	local lik = p.Character
	local k = lik and lik:FindFirstChild("HumanoidRootPart") :: BasePart?
	return k and k.Position
end

local function daljina(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function M.novi(bot: Player, kretac: BotKretanje.Kretac, biom: string): (dt: number) -> ()
	local osa = KR.OSE[biom]
	local mod = "Luta" -- "Luta" | "Odmor" | "Jela" | "Vadi" | "Pomaze" | "Bezi" | "Krije"
	local do_ = 0 -- os.clock kad mod ističe
	local cilj: Vector3? = nil
	local trci = false
	local primetio: number? = nil -- kad će reagovati na čuvara
	local jela: Model? = nil
	local izvadjeno = 0
	local losaJela: { [Model]: boolean } = {}
	local oboren: Player? = nil
	local gledaJelu = 0
	local losOboren: { [Player]: number } = {}

	local function cucanj(da: boolean)
		if (bot:GetAttribute("TD_Cucanj") == true) ~= da then
			bot:SetAttribute("TD_Cucanj", if da then true else nil)
		end
	end

	local function pustiPomoc()
		if oboren then
			Skrivanje.pomozi(bot, oboren, false)
			oboren = nil
		end
	end

	local function pustiJelu()
		local j = jele()
		if mod == "Vadi" then
			if jela and jela.Parent then
				losaJela[jela] = true -- prekinuto
				if j and type(j.pusti) == "function" then
					pcall(j.pusti, bot)
				end
			else
				izvadjeno += 1 -- izvađena jela nestane iz sveta
			end
		end
		jela = nil
	end

	local function pocni(novi: string, trajanje: number)
		if novi ~= "Pomaze" then
			pustiPomoc()
		end
		if novi ~= "Vadi" and novi ~= "Jela" then
			pustiJelu()
		end
		mod = novi
		do_ = os.clock() + trajanje
		cilj = nil
		cucanj(novi == "Krije")
	end

	local function luta(poz: Vector3)
		pocni("Luta", 40)
		local x, z = L.okoTacke(osa, poz.X, poz.Z, T.LUTA_MIN, T.LUTA_MAX, rnd, K)
		cilj = BotKretanje.naTlu(x, z, poz.Y)
		trci = rnd() < T.TRCI_SANSA
	end

	local function cuvarPozicija(): Vector3?
		for _, p in Ucesnici.svi() do
			if p:GetAttribute("TD_Uloga") == "Cuvar" then
				return pozicija(p)
			end
		end
		return nil
	end

	local function nadjiOborenog(poz: Vector3, cuvar: Vector3?, sada: number): Player?
		local najbolji: Player?, najblize = nil, math.huge
		for _, p in Ucesnici.svi() do
			local pp = pozicija(p)
			if p ~= bot and pp and p:GetAttribute("TD_Uloga") == "Tragac" and p:GetAttribute("TD_Stanje") == "Pao" and sada > (losOboren[p] or 0) then
				local d = daljina(poz, pp)
				local cd = if cuvar then daljina(cuvar, pp) else math.huge
				if d < najblize and L.ideDaPomogne(d, cd, p:GetAttribute("TD_Dize") ~= nil, T) then
					najbolji, najblize = p, d
				end
			end
		end
		return najbolji
	end

	local function nadjiJelu(poz: Vector3): Model?
		local j = jele()
		if not j or izvadjeno >= T.JELA_NAJVISE then
			return nil
		end
		local ok, lista = pcall(j.slobodne)
		if not ok or type(lista) ~= "table" then
			return nil
		end
		local najbolja: Model?, najblize = nil, T.JELA_DOMET
		for _, m in lista do
			if not losaJela[m] and m.Parent then
				local p = m:GetPivot().Position
				local d = daljina(poz, p)
				if d < najblize and L.unutra(osa, p.X, p.Z, K) then
					najbolja, najblize = m, d
				end
			end
		end
		return najbolja
	end

	-- oboren: puzi ka najbližem tragaču koji može da pomogne
	local function puzi(poz: Vector3)
		pustiPomoc()
		pustiJelu()
		cucanj(false)
		mod, do_, primetio = "Odmor", 0, nil
		local najbolji: Vector3?, najblize = nil, 200
		for _, p in Ucesnici.svi() do
			local pp = pozicija(p)
			if p ~= bot and pp and p:GetAttribute("TD_Uloga") == "Tragac" and p:GetAttribute("TD_Stanje") == "Aktivan" then
				local d = daljina(poz, pp)
				if d < najblize then
					najbolji, najblize = pp, d
				end
			end
		end
		if najbolji and najblize > 5 and bot:GetAttribute("TD_Dize") == nil then
			kretac.idi(najbolji, "Hod")
		else
			kretac.stani()
		end
	end

	return function(_dt: number)
		local poz = pozicija(bot)
		if not poz then
			return
		end
		if bot:GetAttribute("TD_Stanje") == "Pao" then
			puzi(poz)
			return
		end
		local sada = os.clock()
		local cuvar = cuvarPozicija()
		local dc = if cuvar then daljina(poz, cuvar) else math.huge

		-- čuvar blizu
		if dc <= T.OSETI and mod ~= "Bezi" and mod ~= "Krije" then
			if not primetio then
				primetio = sada + rng:NextNumber(T.REAKCIJA_MIN, T.REAKCIJA_MAX)
			elseif sada >= primetio then
				primetio = nil
				if rnd() < T.PANIKA then
					pocni("Bezi", T.BEG_NAJDUZE)
				else
					pocni("Krije", rng:NextNumber(T.KRIJE_MIN, T.KRIJE_MAX))
				end
			end
		elseif dc > T.OSETI then
			primetio = nil
		end

		if mod == "Bezi" then
			if dc >= T.BEG_DOSTA or sada >= do_ then
				pocni("Krije", rng:NextNumber(T.KRIJE_MIN, T.KRIJE_MAX))
			else
				if cuvar and (not cilj or kretac.stigao() or kretac.zaglavljen()) then
					local x, z = L.beg(osa, poz.X, poz.Z, cuvar.X, cuvar.Z, T.BEG_DUZINA, rnd, K)
					cilj = BotKretanje.naTlu(x, z, poz.Y)
				end
				if cilj then
					kretac.idi(cilj, "Trk")
				end
				return
			end
		end
		if mod == "Krije" then
			kretac.stani()
			if sada >= do_ then
				luta(poz)
			end
			return
		end

		-- drugar je pao
		if mod ~= "Pomaze" then
			local o = nadjiOborenog(poz, cuvar, sada)
			if o then
				pocni("Pomaze", T.POMOC_STRPLJENJE)
				oboren = o
			end
		end
		if mod == "Pomaze" then
			local o = oboren
			local op = o and pozicija(o)
			if not o or not op or o:GetAttribute("TD_Stanje") ~= "Pao" then
				luta(poz)
			elseif sada >= do_ or kretac.zaglavljen() then
				losOboren[o] = sada + 30
				luta(poz)
			elseif daljina(poz, op) <= T.POMOC_BLIZU then
				kretac.stani()
				local dize = o:GetAttribute("TD_Dize")
				if dize == nil then
					Skrivanje.pomozi(bot, o, true)
				elseif dize ~= bot.UserId then
					losOboren[o] = sada + 5 -- neko je već tu
					luta(poz)
				end
				return
			else
				kretac.idi(op, if daljina(poz, op) > 25 then "Trk" else "Hod")
				return
			end
		end

		-- jela
		if mod == "Vadi" then
			local j = jele()
			local ok, v = pcall(j.vadi, bot)
			if not ok or v == nil then
				pocni("Odmor", rng:NextNumber(T.ODMOR_MIN, T.ODMOR_MAX))
			end
			kretac.stani()
			return
		end
		if mod == "Jela" then
			local m = jela
			if not m or not m.Parent then
				pocni("Odmor", 0.5)
			elseif sada >= do_ or kretac.zaglavljen() then
				losaJela[m] = true
				pocni("Odmor", 0.5)
			else
				local p = m:GetPivot().Position
				if daljina(poz, p) <= T.JELA_BLIZU then
					kretac.stani()
					local ok, krenulo = pcall(jele().uzmiBot, bot, m)
					if ok and krenulo then
						mod = "Vadi"
					else
						losaJela[m] = true
						pocni("Odmor", 1)
					end
				else
					kretac.idi(p, if trci then "Trk" else "Hod")
				end
				return
			end
		end

		if mod == "Odmor" then
			kretac.stani()
			if sada < do_ then
				return
			end
			local m = nadjiJelu(poz)
			if m then
				pocni("Jela", T.JELA_STRPLJENJE)
				jela = m
				trci = rnd() < T.TRCI_SANSA
			else
				luta(poz)
			end
			return
		end

		-- lutanje (usput gleda ima li jele, da ne prođe pored nje)
		if not cilj or sada >= gledaJelu then
			gledaJelu = sada + T.JELA_GLEDA
			local m = nadjiJelu(poz)
			if m then
				pocni("Jela", T.JELA_STRPLJENJE)
				jela = m
				trci = rnd() < T.TRCI_SANSA
				return
			end
			if not cilj then
				luta(poz)
			end
		end
		if kretac.stigao() or kretac.zaglavljen() or sada >= do_ then
			pocni("Odmor", rng:NextNumber(T.ODMOR_MIN, T.ODMOR_MAX))
			return
		end
		kretac.idi(cilj :: Vector3, if trci then "Trk" else "Hod")
	end
end

return M
