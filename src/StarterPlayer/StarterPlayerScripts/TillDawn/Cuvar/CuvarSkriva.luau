--!strict
--[[
	CUVAR SKRIVA  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Čuvar vidi šumu, ali NE vidi ljude: ovde se lokalno (samo na njegovom ekranu) sakrije sve što bi
	odalo tragače ili jele: likovi, senke, fenjeri, čestice, imena, oblačići četa, otisci u snegu, TillDawn_Jele.
	Zvuci ostaju. Tragač koji puzi (TD_Stanje == "Pao") se vidi stalno: njegov lik + obris kroz sve.

	Skriva.ukljuci() / Skriva.iskljuci() / Skriva.osvezi()  (osvezi zovi ~4 puta u sekundi)
]]

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local RS = game:GetService("ReplicatedStorage")

local K = require(RS:WaitForChild("TillDawn"):WaitForChild("Cuvar"):WaitForChild("KonfigCuvara"))
local Ucesnici = require(RS:WaitForChild("TillDawn"):WaitForChild("Botovi"):WaitForChild("Ucesnici"))
local igrac = Players.LocalPlayer

local S = {}

type Stavka = { svojstvo: string?, vrednost: any, senka: boolean?, veza: RBXScriptConnection? }
type Koren = { inst: Instance, vlasnik: Player?, stavke: { [Instance]: Stavka }, veze: { RBXScriptConnection }, pao: boolean, obris: Highlight? }

local koreni: { [Instance]: Koren } = {}
local ukljuceno = false
local balonBio: boolean? = nil

local FOLDERI = { "TillDawn_Jele", "OtisciKoraka_Lokalno", "Otisci_Lokalno" }

local function imaEnabled(d: Instance): boolean
	return d:IsA("Light")
		or d:IsA("ParticleEmitter")
		or d:IsA("Beam")
		or d:IsA("Trail")
		or d:IsA("Fire")
		or d:IsA("Smoke")
		or d:IsA("Sparkles")
		or d:IsA("Highlight")
		or d:IsA("LayerCollector") -- BillboardGui, SurfaceGui
		or d:IsA("ProximityPrompt")
end

local function sakrij(k: Koren, d: Instance)
	if k.stavke[d] or d == k.obris then
		return
	end
	local x = d :: any
	if d:IsA("BasePart") then
		-- deo sakriven preko LocalTransparencyModifier i dalje baca senku, pa se gasi i ona
		k.stavke[d] = { senka = d.CastShadow }
		d.CastShadow = false
		d.LocalTransparencyModifier = if k.pao then 0 else 1
	elseif d:IsA("Decal") then
		k.stavke[d] = {}
		d.LocalTransparencyModifier = if k.pao then 0 else 1
	elseif d:IsA("Humanoid") then
		k.stavke[d] = { svojstvo = "DisplayDistanceType", vrednost = d.DisplayDistanceType }
		d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	elseif imaEnabled(d) then
		local st: Stavka = { svojstvo = "Enabled", vrednost = x.Enabled }
		k.stavke[d] = st
		x.Enabled = false
		-- server ili druga skripta ga ponovo upali (npr. fenjer): zapamti i odmah ugasi
		st.veza = d:GetPropertyChangedSignal("Enabled"):Connect(function()
			if x.Enabled then
				st.vrednost = true
				x.Enabled = false
			end
		end)
		if d:IsA("ParticleEmitter") then
			d.LocalTransparencyModifier = 1 -- i za Emit() dok je Enabled = false
			d:Clear()
		end
	end
end

local function vrati(k: Koren, d: Instance)
	local st = k.stavke[d]
	if not st then
		return
	end
	k.stavke[d] = nil
	if st.veza then
		st.veza:Disconnect()
	end
	pcall(function()
		local x = d :: any
		if st.svojstvo then
			local v = st.vrednost
			-- fenjer je možda ugašen dok je bio sakriven (taj signal ne stiže): merodavan je atribut igrača
			if d:IsA("Light") and k.vlasnik and d:FindFirstAncestor("TD_Fenjer") then
				v = k.vlasnik:GetAttribute("TD_Fenjer") == true
			end
			x[st.svojstvo] = v
		end
		if st.senka ~= nil then
			x.CastShadow = st.senka
		end
		if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("ParticleEmitter") then
			x.LocalTransparencyModifier = 0
		end
	end)
end

local function dodajKoren(inst: Instance, vlasnik: Player?)
	if koreni[inst] then
		return
	end
	local k: Koren = { inst = inst, vlasnik = vlasnik, stavke = {}, veze = {}, pao = false, obris = nil }
	koreni[inst] = k
	-- prvo veze, pa postojeći delovi: ništa ne sme da promakne između
	table.insert(k.veze, inst.DescendantAdded:Connect(function(d)
		sakrij(k, d)
	end))
	table.insert(k.veze, inst.DescendantRemoving:Connect(function(d)
		vrati(k, d)
		-- jela koja pređe iz lika u TillDawn_Jele (ili obrnuto): novi koren je mora opet sakriti
		task.defer(function()
			for _, drugi in koreni do
				if d:IsDescendantOf(drugi.inst) then
					sakrij(drugi, d)
				end
			end
		end)
	end))
	for _, d in inst:GetDescendants() do
		sakrij(k, d)
	end
end

local function skiniKoren(k: Koren)
	koreni[k.inst] = nil
	for _, v in k.veze do
		v:Disconnect()
	end
	if k.obris then
		k.obris:Destroy()
		k.obris = nil
	end
	local lista: { Instance } = {}
	for d in k.stavke do
		table.insert(lista, d)
	end
	for _, d in lista do
		vrati(k, d)
	end
end

local function postaviPao(k: Koren, pao: boolean)
	if k.pao == pao then
		return
	end
	k.pao = pao
	if pao then
		local h = Instance.new("Highlight")
		h.Name = "TD_CuvarPao"
		h.Adornee = k.inst
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.FillColor = Color3.fromRGB(K.PAO_BOJA[1], K.PAO_BOJA[2], K.PAO_BOJA[3])
		h.OutlineColor = h.FillColor
		h.FillTransparency = 0.55
		h.OutlineTransparency = 0
		h.Parent = igrac:WaitForChild("PlayerGui")
		k.obris = h
	elseif k.obris then
		k.obris:Destroy()
		k.obris = nil
	end
end

local function uskladiDelove(k: Koren)
	local cilj = if k.pao then 0 else 1
	for d in k.stavke do
		if d:IsA("BasePart") or d:IsA("Decal") then
			if (d :: any).LocalTransparencyModifier ~= cilj then
				(d :: any).LocalTransparencyModifier = cilj
			end
		end
	end
end

function S.osvezi()
	if not ukljuceno then
		return
	end
	for _, ime in FOLDERI do
		local f = workspace:FindFirstChild(ime)
		if f then
			dodajKoren(f, nil)
		end
	end
	for _, p in Ucesnici.svi() do
		local lik = p.Character
		if p ~= igrac and lik and lik:GetAttribute("TD_Listener") ~= true then
			dodajKoren(lik, p)
		end
	end
	for inst, k in table.clone(koreni) do
		local p = k.vlasnik
		if inst.Parent == nil or (p and (p.Character ~= inst or inst:GetAttribute("TD_Listener") == true)) then
			skiniKoren(k)
		else
			if p then
				postaviPao(k, p:GetAttribute("TD_Stanje") == "Pao")
			end
			uskladiDelove(k)
		end
	end
end

local veze: { RBXScriptConnection } = {}

function S.ukljuci()
	if ukljuceno then
		return
	end
	ukljuceno = true
	-- lik koji se tek pojavi mora biti sakriven odmah, ne tek na sledeće osvežavanje
	local function prati(p: Player)
		if p == igrac then
			return
		end
		table.insert(veze, p.CharacterAdded:Connect(S.osvezi))
		table.insert(veze, p:GetAttributeChangedSignal("TD_Stanje"):Connect(S.osvezi))
	end
	for _, p in Players:GetPlayers() do
		prati(p)
	end
	table.insert(veze, Players.PlayerAdded:Connect(prati))
	for _, b in Ucesnici.botovi() do
		prati(b)
	end
	table.insert(veze, Ucesnici.BotDodat:Connect(function(b)
		prati(b)
		S.osvezi()
	end) :: any)
	local balon = TextChatService:FindFirstChildOfClass("BubbleChatConfiguration")
	if balon then
		balonBio = balon.Enabled
		balon.Enabled = false
	end
	S.osvezi()
end

function S.iskljuci()
	if not ukljuceno then
		return
	end
	ukljuceno = false
	for _, v in veze do
		v:Disconnect()
	end
	table.clear(veze)
	for _, k in table.clone(koreni) do
		skiniKoren(k)
	end
	local balon = TextChatService:FindFirstChildOfClass("BubbleChatConfiguration")
	if balon and balonBio ~= nil then
		balon.Enabled = balonBio
	end
	balonBio = nil
end

return S
