--!strict
--[[
	BOT CUVAR  (ModuleScript "BotCuvar" u ServerScriptService.TillDawn.Botovi) – samo server

	The Listener kad ga ne igra pravi igrač. Slep je: prati samo Buka.Zvuk u istom dometu kao pravi čuvar, i to sa
	malom greškom. Hvata preko Cuvar.zgrabi (isti domet, ugao i 2 s stajanja posle promašaja kao igrač).
	  - čuje zvuk: ide ka njemu (glasan ili blizak = trči), kad stigne stane i sluša, pa pretraži okolinu
	  - zvuk je dalek: juriš preko mape (Jurnjava), isto hlađenje kao igrač
	  - ništa ne čuje: obilazi biom; ponekad krene otprilike ka nekom tragaču, jer je mapa ogromna
	  - posle hvatanja se udalji, da drugar stigne da digne oborenog

	  BotCuvar.novi(bot, kretac, biom) -> (otkucaj: (dt) -> (), kraj: () -> ())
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
local SSS_TD = SSS:WaitForChild("TillDawn")
local Buka = require(SSS_TD:WaitForChild("Buka"):WaitForChild("Buka"))
local PomocCuvara = require(SSS_TD:WaitForChild("Cuvar"):WaitForChild("PomocCuvara"))
local Cuvar = require(SSS_TD:WaitForChild("Cuvar"):WaitForChild("Cuvar"))

local Jurnjava = require(SSS_TD:WaitForChild("Cuvar"):WaitForChild("Jurnjava"))
local KC = require(TD:WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))

local C = K.CUVAR
local rng = Random.new()
local function rnd(): number
	return rng:NextNumber()
end

type Trag = { poz: Vector3, jacina: number, kad: number, pamti: number }

local M = {}

local function daljina(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- dalek zvuk (slušanje, pucanje jele, trag) pamti dok ne stigne do njega
local function pamtiZa(d: number): number
	return math.max(C.PAMTI, d / C.PAMTI_BRZINA)
end

function M.novi(bot: Player, kretac: BotKretanje.Kretac, biom: string): ((dt: number) -> (), () -> ())
	local osa = KR.OSE[biom]
	local lik = bot.Character :: Model
	local koren = lik:FindFirstChild("HumanoidRootPart") :: BasePart
	local trag: Trag? = nil
	local tisinaDo = 0 -- posle hvatanja: tihi zvuci ga ne zanimaju
	local slusaDo = 0
	local cilj: Vector3? = nil
	local ciljDo = 0
	local trazi = 0 -- koliko još mesta pretraži oko poslednjeg zvuka
	local poslednjiZvuk: Vector3? = nil

	local veze: { any } = {}
	table.insert(
		veze,
		Buka.Zvuk:Connect(function(poz: Vector3, jacina: number, izvor: Player?, domet: number?)
			if izvor == bot or not koren.Parent then
				return
			end
			if izvor and izvor:GetAttribute("TD_Stanje") == "Pao" then
				return -- onog što puzi ne dira
			end
			local sada = os.clock()
			if sada < tisinaDo and jacina < C.POSLE_TIHO then
				return
			end
			local ja = koren.Position
			if not Buka.cuje(bot, ja, poz, jacina, domet) then
				return
			end
			local d = daljina(ja, poz)
			local stari = trag
			if stari and L.vaznost(stari.jacina, daljina(ja, stari.poz), sada - stari.kad, C) > L.vaznost(jacina, d, 0, C) then
				return
			end
			local gx, gz = L.greska(d, rnd, C)
			trag = { poz = poz + Vector3.new(gx, 0, gz), jacina = jacina, kad = sada, pamti = pamtiZa(d) }
			slusaDo = 0
		end)
	)
	table.insert(
		veze,
		PomocCuvara.Trag:Connect(function(cuvar: Player, poz: Vector3)
			if cuvar ~= bot or trag or not koren.Parent then
				return
			end
			local ja = koren.Position
			trag = { poz = BotKretanje.naTlu(poz.X, poz.Z, ja.Y), jacina = C.TRCI_OD_JACINE, kad = os.clock(), pamti = pamtiZa(daljina(ja, poz)) }
			slusaDo = 0
		end)
	)
	table.insert(
		veze,
		Cuvar.Zgrabio:Connect(function(cuvar: Player)
			if cuvar ~= bot then
				return
			end
			trag = nil
			slusaDo = 0
			trazi = 0
			tisinaDo = os.clock() + C.POSLE_HVATANJA
			local ja = koren.Position
			local x, z = L.okoTacke(osa, ja.X, ja.Z, C.POSLE_DALJINA, C.POSLE_DALJINA * 1.6, rnd, K)
			cilj = BotKretanje.naTlu(x, z, ja.Y)
			ciljDo = os.clock() + C.OBILAZAK_NAJDUZE
		end)
	)

	local function tragaci(): { Vector3 }
		local t = {}
		for _, p in Ucesnici.svi() do
			if p:GetAttribute("TD_Uloga") == "Tragac" and p:GetAttribute("TD_Stanje") == "Aktivan" then
				local k = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if k then
					table.insert(t, k.Position)
				end
			end
		end
		return t
	end

	local function nagovestaj(): number
		local n = workspace:GetAttribute("TD_Runda_Ukupno")
		return if type(n) == "number" and KC.TRAG_MALO[n] then C.NAGOVESTAJ_SANSA_MALO else C.NAGOVESTAJ_SANSA
	end

	local function noviObilazak(poz: Vector3)
		local lista = tragaci()
		local x, z
		local pz = poslednjiZvuk
		if trazi > 0 and pz then
			trazi -= 1
			x, z = L.okoTacke(osa, pz.X, pz.Z, C.PRETRAGA_MIN, C.PRETRAGA_MAX, rnd, K)
		elseif #lista > 0 and rnd() < nagovestaj() then
			local m = lista[rng:NextInteger(1, #lista)]
			x, z = L.okoTacke(osa, m.X, m.Z, C.NAGOVESTAJ_MIN, C.NAGOVESTAJ_MAX, rnd, K)
		else
			x, z = L.slucajna(osa, rnd, K)
		end
		cilj = BotKretanje.naTlu(x, z, poz.Y)
		ciljDo = os.clock() + C.OBILAZAK_NAJDUZE
	end

	local function juri(poz: Vector3, ka: Vector3): boolean
		if daljina(poz, ka) < KC.JURI.BOT_OD or not Jurnjava.spremna(bot) or not Jurnjava.kreni(bot, ka.X, ka.Z) then
			return false
		end
		kretac.stani()
		return true
	end

	local function otkucaj(_dt: number)
		if not koren.Parent or koren.Anchored then
			return -- stoji posle hvatanja ili promašaja
		end
		local poz = koren.Position
		local sada = os.clock()

		-- nalete na nekoga
		for _, t in tragaci() do
			if daljina(poz, t) <= C.DODIR and math.abs(t.Y - poz.Y) < 6 then
				Cuvar.zgrabi(bot)
				return
			end
		end

		local tr = trag
		if tr and sada - tr.kad >= tr.pamti then
			trag, tr = nil, nil
		end
		if tr then
			local d = daljina(poz, tr.poz)
			if juri(poz, tr.poz) then
				return
			end
			if d <= C.ZGRABI_BLIZU and sada - tr.kad <= C.ZGRABI_SVEZ then
				trag = nil -- promašaj: čeka nov zvuk
				Cuvar.zgrabi(bot)
				return
			end
			if d <= C.STIGAO or kretac.zaglavljen() then
				trag = nil
				cilj = nil
				poslednjiZvuk = tr.poz
				trazi = C.PRETRAGA
				slusaDo = sada + rng:NextNumber(C.SLUSA_MIN, C.SLUSA_MAX)
			else
				local trk = tr.jacina >= C.TRCI_OD_JACINE or d <= C.TRCI_BLIZU
				kretac.idi(tr.poz, if trk then "Trk" else "Hod")
				return
			end
		end
		if sada < slusaDo then
			kretac.stani()
			return
		end

		if not cilj or sada >= ciljDo or kretac.stigao(8) or kretac.zaglavljen() then
			noviObilazak(poz)
		end
		kretac.idi(cilj :: Vector3, "Hod")
	end

	return otkucaj, function()
		for _, v in veze do
			v:Disconnect()
		end
		table.clear(veze)
	end
end

return M
