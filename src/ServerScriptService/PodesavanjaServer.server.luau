--[[
	PODEŠAVANJA SERVER  (Script "PodesavanjaServer" u ServerScriptService)

	Pravi ReplicatedStorage.Kretanje.SacuvajPodesavanja (RemoteEvent), učitava igračev izbor
	(View Bobbing, Camera Effects, Reduce Screen Shake, Skip Animation, Music, Sounds) iz DataStore-a i postavlja ga kao atribute igrača, i čuva promene.
	Kad igra dobije pravi sistem podataka igrača, ovo se preseli tamo.

	U Studiju DataStore radi samo ako je uključeno Game Settings > Security > Enable Studio Access
	to API Services; bez toga se samo koristi podrazumevano (70%, On).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DSS = game:GetService("DataStoreService")

local Kretanje = RS:WaitForChild("Kretanje")
local dogadjaj = Kretanje:FindFirstChild("SacuvajPodesavanja")
if not dogadjaj then
	dogadjaj = Instance.new("RemoteEvent")
	dogadjaj.Name = "SacuvajPodesavanja"
	dogadjaj.Parent = Kretanje
end

local ok, store = pcall(DSS.GetDataStore, DSS, "PodesavanjaIgraca_v1")
if not ok then
	store = nil
end

local zadnje = {} -- igrač -> os.clock() poslednjeg prihvatanja
local prljavo = {} -- igrač -> true ako ima nesačuvanu promenu

local function kljuc(p)
	return "u_" .. p.UserId
end

-- glasnoća 0..100; sve drugo (nil, tekst, NaN) = ne diraj
local function postaviGlasnocu(p, atribut, v)
	if type(v) == "number" and v == v then
		p:SetAttribute(atribut, math.clamp(math.floor(v + 0.5), 0, 100))
	end
end

local function sacuvajSada(p)
	if not store or not prljavo[p] then
		return
	end
	prljavo[p] = nil
	local podaci = { vb = p:GetAttribute("ViewBobbing"), ce = p:GetAttribute("CameraEffects"),
		mt = p:GetAttribute("TD_ManjeTresenja"), pa = p:GetAttribute("TD_PreskociAnimaciju"),
		gm = p:GetAttribute("TD_GlasMuzike"), gz = p:GetAttribute("TD_GlasZvuka") }
	for pokusaj = 1, 3 do
		local uspeh = pcall(function()
			store:SetAsync(kljuc(p), podaci, { p.UserId })
		end)
		if uspeh then
			return
		end
		task.wait(pokusaj * 2)
	end
end

Players.PlayerAdded:Connect(function(p)
	if not store then
		return
	end
	local uspeh, podaci = pcall(function()
		return store:GetAsync(kljuc(p))
	end)
	if uspeh and type(podaci) == "table" and p.Parent then
		if type(podaci.vb) == "number" then
			p:SetAttribute("ViewBobbing", math.clamp(math.floor(podaci.vb + 0.5), 0, 100))
		end
		if type(podaci.ce) == "boolean" then
			p:SetAttribute("CameraEffects", podaci.ce)
		end
		if type(podaci.mt) == "boolean" then
			p:SetAttribute("TD_ManjeTresenja", podaci.mt)
		end
		if type(podaci.pa) == "boolean" then
			p:SetAttribute("TD_PreskociAnimaciju", podaci.pa)
		end
		postaviGlasnocu(p, "TD_GlasMuzike", podaci.gm)
		postaviGlasnocu(p, "TD_GlasZvuka", podaci.gz)
	end
end)

dogadjaj.OnServerEvent:Connect(function(p, vb, ce, mt, pa, gm, gz)
	-- provera: tipovi i opseg, najviše jedna promena u sekundi
	if type(vb) ~= "number" or vb ~= vb or type(ce) ~= "boolean" then
		return
	end
	local sad = os.clock()
	if zadnje[p] and sad - zadnje[p] < 1 then
		return
	end
	zadnje[p] = sad
	p:SetAttribute("ViewBobbing", math.clamp(math.floor(vb + 0.5), 0, 100))
	p:SetAttribute("CameraEffects", ce)
	p:SetAttribute("TD_ManjeTresenja", mt == true)
	p:SetAttribute("TD_PreskociAnimaciju", pa == true)
	postaviGlasnocu(p, "TD_GlasMuzike", gm)
	postaviGlasnocu(p, "TD_GlasZvuka", gz)
	prljavo[p] = true
end)

-- upis najviše na 60 s po igraču + pri izlasku
task.spawn(function()
	while true do
		task.wait(60)
		for p in pairs(prljavo) do
			task.spawn(sacuvajSada, p)
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	sacuvajSada(p)
	zadnje[p] = nil
	prljavo[p] = nil
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(sacuvajSada, p)
	end
	task.wait(3)
end)
