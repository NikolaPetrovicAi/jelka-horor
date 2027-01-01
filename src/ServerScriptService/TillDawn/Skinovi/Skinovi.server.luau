--!strict
--[[
	SKINOVI — server  (Script u ServerScriptService.TillDawn.Skinovi)

	Obučeni skin igrača = atribut igrača TD_Skin_<Slot> = id skina (KonfigSkinova), nil = osnovni izgled.
	Slotovi: Otisci, Ranac, Fenjer, ListenerCulo, ListenerTelo. Ko crta šta:
	  Fenjer        -> Nosenje (pravi TD_Fenjer iz ServerStorage.TillDawn.Skinovi.Fenjer.<id>)
	  ListenerTelo  -> Cuvar (model čuvara iz ServerStorage.TillDawn.Skinovi.ListenerTelo.<id>)
	  Otisci        -> OtisciKoraka (klijent; delovi iz ReplicatedStorage.TillDawn.Skinovi.Otisci, kopira ova skripta)
	  Ranac         -> ova skripta (model na leđima, TD_Ranac)
	  ListenerCulo  -> još ništa (pogled čuvara ga ne crta)

	Izvor atributa:
	  - profil.skinovi.obuceni pri učitavanju profila i posle remote-a Skin_Obuci(slot, id | "") iz kolibe na placu
	    (server proverava da igrač ima skin; ne u rundi);
	  - Skin_Kupi(id): skin za novčiće (KonfigSkinova.cena), van runde; kupljen skin se odmah obuče;
	  - SAMO U STUDIJU: remote Skin_Probaj(slot, id | "") iz panela "All skins" (bez provere posedovanja,
	    ne upisuje se u profil).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local folder = RS:WaitForChild("TillDawn"):WaitForChild("Skinovi")
local K = require(folder:WaitForChild("KonfigSkinova"))

local SLOTOVI = { "Otisci", "Ranac", "Fenjer", "ListenerCulo", "ListenerTelo" }

local function atribut(slot: string): string
	return "TD_Skin_" .. slot
end

-- Model skina u ServerStorage.TillDawn.Skinovi (bilo koja dubina, ime = id).
local function modelSkina(id: string): Model?
	local td = ServerStorage:FindFirstChild("TillDawn")
	local s = td and td:FindFirstChild("Skinovi")
	if not s then
		return nil
	end
	for _, d in s:GetDescendants() do
		if d.Name == id and d:IsA("Model") then
			return d
		end
	end
	return nil
end

------------------------------------------------------------------ ranac na leđima

-- Podešavanje po rancu (Nikola 22.12.): skala = uvećanje modela; odmak = pomeranje ka leđima (studovi, minus = bliže)
-- (Log Carrier ima naramenice koje idu preko ramena, pa mu je okvir dublji od samog ranca).
local RANAC: { [string]: { skala: number?, odmak: number? } } = {
	HollowLogPack = { skala = 1.5 },
	LogCarrierPack = { odmak = -1.0 },
}

local function skiniRanac(lik: Model)
	local stari = lik:FindFirstChild("TD_Ranac")
	if stari then
		stari:Destroy()
	end
end

local function obuciRanac(igrac: Player)
	local lik = igrac.Character
	if not lik then
		return
	end
	skiniRanac(lik)
	local id = igrac:GetAttribute(atribut("Ranac"))
	if type(id) ~= "string" then
		return
	end
	local sablon = modelSkina(id)
	local ledja = lik:FindFirstChild("UpperTorso") :: BasePart?
	if not sablon or not ledja then
		return
	end
	local m = sablon:Clone()
	m.Name = "TD_Ranac"
	local pod = RANAC[id] or {}
	if pod.skala and pod.skala ~= 1 then
		m:ScaleTo(m:GetScale() * pod.skala)
	end
	local cf, vel = m:GetBoundingBox()
	-- okret modela posle uvoza (Blender +Y = strana uz leđa); podesiv atributom TD_RanacOkret (stepeni) na folderu skinova
	local okret = folder:GetAttribute("TD_RanacOkret")
	local yaw = math.rad(if type(okret) == "number" then okret else 0)
	local dubina = math.min(vel.X, vel.Z)
	local odmak = pod.odmak or 0
	local cilj = ledja.CFrame * CFrame.new(0, 0.1, ledja.Size.Z / 2 + dubina / 2 + odmak) * CFrame.Angles(0, yaw, 0)
	m:PivotTo(cilj * cf:ToObjectSpace(m:GetPivot()))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
			if string.find(d.Name, "Kacenje") then
				d.Transparency = 1
			end
			local w = Instance.new("WeldConstraint")
			w.Part0 = ledja
			w.Part1 = d
			w.Parent = d
		end
	end
	m.Parent = lik
end

------------------------------------------------------------------ otisci za klijente
-- OtisciKoraka (klijent) crta otiske, a ne vidi ServerStorage: kopija modela otisaka u
-- ReplicatedStorage.TillDawn.Skinovi.Otisci.<id> (mali delovi, ~9 po skinu).
do
	local td = ServerStorage:FindFirstChild("TillDawn")
	local s = td and td:FindFirstChild("Skinovi")
	local izvor = s and s:FindFirstChild("Otisci")
	if izvor and not folder:FindFirstChild("Otisci") then
		local cilj = Instance.new("Folder")
		cilj.Name = "Otisci"
		for _, m in izvor:GetChildren() do
			local skin = K.skin(m.Name)
			if skin and skin.slot == "Otisci" then
				m:Clone().Parent = cilj
			end
		end
		cilj.Parent = folder
	end
end

------------------------------------------------------------------ igrači

local function igracUsao(igrac: Player)
	igrac:GetAttributeChangedSignal(atribut("Ranac")):Connect(function()
		obuciRanac(igrac)
	end)
	igrac.CharacterAdded:Connect(function(lik)
		lik:WaitForChild("UpperTorso", 10)
		task.wait()
		obuciRanac(igrac)
	end)
end
for _, p in Players:GetPlayers() do
	task.spawn(igracUsao, p)
end
Players.PlayerAdded:Connect(igracUsao)

-- profil -> atributi (prava igra)
task.spawn(function()
	local osnova = game:GetService("ServerScriptService"):WaitForChild("TillDawn"):WaitForChild("Osnova", 30)
	local modul = osnova and osnova:WaitForChild("Profili", 30)
	if not modul then
		return
	end
	local Profili = require(modul) :: any
	local function primeni(igrac: Player, profil: any)
		local obuceni = profil and profil.skinovi and profil.skinovi.obuceni
		if type(obuceni) ~= "table" then
			return
		end
		for _, slot in SLOTOVI do
			local id = obuceni[slot]
			local skin = K.skin(id)
			if skin and skin.slot == slot then
				igrac:SetAttribute(atribut(slot), id)
			end
		end
	end
	local Inventar = require(RS.TillDawn:WaitForChild("Osnova"):WaitForChild("Inventar")) :: any
	local RemotesServer = require(osnova:WaitForChild("RemotesServer")) :: any
	RemotesServer.slusaj("Skin_Obuci", function(igrac: Player, slot: any, id: any)
		local uloga = igrac:GetAttribute("TD_Uloga")
		if uloga == "Tragac" or uloga == "Cuvar" then
			return
		end
		if type(slot) ~= "string" or not table.find(SLOTOVI, slot) then
			return
		end
		local skin = K.skin(id)
		if id ~= "" and (not skin or skin.slot ~= slot) then
			return
		end
		local ok = false
		Profili.izmeni(igrac, function(p)
			ok = Inventar.obuci(p, slot, if id == "" then nil else id)
		end)
		if ok then
			igrac:SetAttribute(atribut(slot), if id == "" then nil else id)
		end
	end, { poSekundi = 4, rafal = 8 })
	RemotesServer.odgovaraj("Skin_Kupi", function(igrac: Player, id: any): (boolean, string?)
		local uloga = igrac:GetAttribute("TD_Uloga")
		if uloga == "Tragac" or uloga == "Cuvar" then
			return false, "Runda"
		end
		local skin = K.skin(id)
		local cena = skin and K.cena(skin)
		if not skin or not cena then
			return false, "Zahtev"
		end
		local ok, razlog = false, nil :: string?
		Profili.izmeni(igrac, function(p)
			ok, razlog = Inventar.kupiSkin(p, skin.id, skin.slot, cena)
		end)
		if ok then
			igrac:SetAttribute(atribut(skin.slot), skin.id)
			task.spawn(Profili.sacuvajSada, igrac) -- kupovina ne čeka autosave
		end
		return ok, razlog
	end, { poSekundi = 2, rafal = 4 })
	Profili.Ucitan:Connect(primeni)
	for _, p in Players:GetPlayers() do
		local profil = Profili.dohvati(p)
		if profil then
			primeni(p, profil)
		end
	end
end)

------------------------------------------------------------------ Studio: probaj skin iz panela

if RunService:IsStudio() then
	local re = Instance.new("RemoteEvent")
	re.Name = "Skin_Probaj"
	re.Parent = folder
	local poslednje: { [Player]: number } = {}
	re.OnServerEvent:Connect(function(igrac: Player, slot: any, id: any)
		local sada = os.clock()
		if poslednje[igrac] and sada - poslednje[igrac] < 0.2 then
			return
		end
		poslednje[igrac] = sada
		if type(slot) ~= "string" or not table.find(SLOTOVI, slot) then
			return
		end
		if id == "" or id == nil then
			igrac:SetAttribute(atribut(slot), nil)
			return
		end
		local skin = K.skin(id)
		if skin and skin.slot == slot then
			igrac:SetAttribute(atribut(slot), skin.id)
		end
	end)
	Players.PlayerRemoving:Connect(function(igrac)
		poslednje[igrac] = nil
	end)
end
