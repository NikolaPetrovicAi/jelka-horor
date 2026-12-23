--!strict
--[[
	BOT KRETANJE  (ModuleScript "BotKretanje" u ServerScriptService.TillDawn.Botovi) – samo server

	Vodi jednog bota po mapi: putanja (PathfindingService) u delovima, izdržljivost, skok i sklanjanje kad se
	zaglavi. Brzina = zadata brzina * Humanoid atribut BrzinaMnozilac (puzanje, brži čuvar), isto kao kod igrača.

	  local k = BotKretanje.novi(lik)
	  k.idi(cilj: Vector3, nacin: "Hod" | "Trk" | "Cucanj")   -- sme svaki otkucaj
	  k.stani()
	  k.korak(dt)                  -- zove mozak ~8 puta u sekundi
	  k.stigao(poluprecnik?) -> boolean (vodoravno)
	  k.zaglavljen() -> boolean    -- odustao: mozak treba da izabere drugi cilj
	  k.nacin() -> string          -- stvarni način (iscrpljen ne trči)
]]

local PathfindingService = game:GetService("PathfindingService")
local RS = game:GetService("ReplicatedStorage")

local Deljeno = RS:WaitForChild("TillDawn"):WaitForChild("Botovi")
local K = require(Deljeno:WaitForChild("KonfigBota"))
local L = require(Deljeno:WaitForChild("BotLogika"))

export type Kretac = {
	idi: (cilj: Vector3, nacin: string) -> (),
	stani: () -> (),
	korak: (dt: number) -> (),
	stigao: (poluprecnik: number?) -> boolean,
	zaglavljen: () -> boolean,
	nacin: () -> string,
}

local M = {}

local function vodoravno(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Tačka na tlu ispod/iznad (x, z).
function M.naTlu(x: number, z: number, rezervaY: number): Vector3
	local params = RaycastParams.new()
	params.IgnoreWater = true
	local mapa = workspace:FindFirstChild("Mapa")
	local teren = mapa and mapa:FindFirstChild("Teren")
	if teren then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { teren }
		local r = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), params)
		if r then
			return r.Position
		end
	end
	return Vector3.new(x, rezervaY, z)
end

function M.novi(lik: Model): Kretac
	local hum = lik:FindFirstChildOfClass("Humanoid") :: Humanoid
	local koren = lik:FindFirstChild("HumanoidRootPart") :: BasePart
	local putanja = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5.5,
		AgentCanJump = true,
		WaypointSpacing = 7,
	})

	local cilj: Vector3? = nil
	local trazen = "Hod"
	local snaga, iscrpljen = K.SNAGA_MAX, false

	local tacke: { PathWaypoint } = {}
	local red = 1
	local putZa: Vector3? = nil -- za koji cilj je putanja računata
	local racuna = false
	local sledeceRacunanje = 0

	local prosla = koren.Position
	local stoji = 0
	local puta = 0 -- zaglavljivanja zaredom
	local uStranuDo = 0
	local uStranu = Vector3.zero
	local bioUsidren = true

	local function stvarniNacin(): string
		if trazen == "Trk" and (iscrpljen or hum:GetAttribute("PowerupBezTrka") == true) then
			return "Hod"
		end
		return trazen
	end

	local function izracunaj(c: Vector3)
		racuna = true
		sledeceRacunanje = os.clock() + K.PUT_OSVEZI
		task.spawn(function()
			local od = koren.Position
			local ka = c
			local d = vodoravno(od, c)
			if d > K.PUT_DUZINA then
				local t = od:Lerp(c, K.PUT_DUZINA / d)
				ka = M.naTlu(t.X, t.Z, od.Y)
			end
			local ok = pcall(function()
				putanja:ComputeAsync(od, ka)
			end)
			if ok and putanja.Status == Enum.PathStatus.Success then
				tacke = putanja:GetWaypoints()
				red = 2 -- prva je tu gde već stoji
			else
				tacke = {} -- bez putanje ide pravo, a zaglavljivanje ga skloni u stranu
			end
			putZa = c
			racuna = false
		end)
	end

	local k = {} :: Kretac

	function k.idi(c: Vector3, nacin: string)
		if not cilj or vodoravno(cilj, c) > 8 then
			puta = 0
			stoji = 0
		end
		cilj = c
		trazen = nacin
	end

	function k.stani()
		cilj = nil
		tacke = {}
		putZa = nil
		puta = 0
		stoji = 0
		if koren.Parent and not koren.Anchored then
			hum:Move(Vector3.zero)
			hum:MoveTo(koren.Position)
		end
	end

	function k.stigao(r: number?): boolean
		return cilj ~= nil and vodoravno(koren.Position, cilj) <= (r or K.STIGAO)
	end

	function k.zaglavljen(): boolean
		return puta >= K.ODUSTANI_POSLE
	end

	function k.nacin(): string
		return stvarniNacin()
	end

	function k.korak(dt: number)
		if not koren.Parent then
			return
		end
		-- fiziku bota uvek vodi server (posle Anchored se vlasništvo vrati na automatsko)
		if koren.Anchored then
			bioUsidren = true
			snaga, iscrpljen = L.snaga(snaga, false, iscrpljen, dt, K)
			prosla, stoji = koren.Position, 0
			return
		elseif bioUsidren then
			bioUsidren = false
			pcall(function()
				koren:SetNetworkOwner(nil)
			end)
		end

		local c = cilj
		local nacin = stvarniNacin()
		snaga, iscrpljen = L.snaga(snaga, c ~= nil and nacin == "Trk", iscrpljen, dt, K)
		local mn = hum:GetAttribute("BrzinaMnozilac")
		local osnova = if nacin == "Trk" then K.BRZINA_TRK elseif nacin == "Cucanj" then K.BRZINA_CUCANJ else K.BRZINA_HOD
		local pb = hum:GetAttribute("PowerupBrzina")
		hum.WalkSpeed = osnova * (if type(mn) == "number" then mn else 1) * (if type(pb) == "number" then pb else 1)
		if not c then
			return
		end

		local poz = koren.Position
		local sada = os.clock()

		-- zaglavljen? skoči, pa u stranu, pa nova putanja
		if vodoravno(poz, prosla) > K.ZAGLAVLJEN_POMERAJ then
			prosla, stoji = poz, 0
			if sada > uStranuDo then
				puta = math.max(0, puta - 1)
			end
		else
			stoji += dt
			if stoji >= K.ZAGLAVLJEN_POSLE and not k.stigao() then
				stoji = 0
				puta += 1
				hum.Jump = true
				if puta >= 2 then
					local ka = Vector3.new(c.X - poz.X, 0, c.Z - poz.Z)
					local napred = if ka.Magnitude > 0.1 then ka.Unit else Vector3.zAxis
					local bok = Vector3.new(-napred.Z, 0, napred.X) * (if puta % 2 == 0 then 1 else -1)
					uStranu = poz + (bok - napred * 0.5) * (5 + 2 * puta)
					uStranuDo = sada + 0.9
					putZa = nil
				end
			end
		end
		if sada < uStranuDo then
			hum:MoveTo(uStranu)
			return
		end

		-- putanja: nova kad se cilj pomeri ili se potroši deo puta
		local blizu = vodoravno(poz, c) < 10
		if not blizu and not racuna and sada >= sledeceRacunanje then
			if not putZa or vodoravno(putZa, c) > 8 or red > #tacke then
				izracunaj(c)
			end
		end
		while tacke[red] and vodoravno(tacke[red].Position, poz) < 3 do
			red += 1
		end
		local t = tacke[red]
		if t and not blizu and putZa and vodoravno(putZa, c) <= 30 then
			if t.Action == Enum.PathWaypointAction.Jump then
				hum.Jump = true
			end
			hum:MoveTo(t.Position)
		else
			hum:MoveTo(c)
		end
	end

	return k
end

return M
