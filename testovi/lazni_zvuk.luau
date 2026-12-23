-- Mali lažni Roblox samo za Zvuk.client (testovi/pokreni_zvuk.py). Vreme teče preko P.idi(sekundi).
local P = { remote = {} :: any, regije = "", kod = nil :: any }
local sada = 0
local function signal() local f = {}; return { Connect = function(_, fn) table.insert(f, fn) end, Fire = function(_, ...) for _, fn in table.clone(f) do fn(...) end end } end
local V = {}; V.__index = function(s, k) return if k == "Magnitude" then math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) else nil end
V.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V) end
local function v3(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end

local zvuci = {}
local Inst = {}
Inst.__index = function(s, k)
	if k == "Parent" then return rawget(s, "_p") end
	return Inst[k]
end
Inst.__newindex = function(s, k, v)
	if k == "Parent" then
		rawset(s, "_p", v); if v then v._d[s] = true; local a = v; while a do a.DescendantAdded:Fire(s); a = a.Parent end end
	else rawset(s, k, v) end
end
local function novi(klasa: string): any
	local o = setmetatable({ klasa = klasa, Name = klasa, _a = {}, _as = {}, _d = {}, DescendantAdded = signal(), AttributeChanged = signal() }, Inst)
	if klasa == "Sound" then o.Volume = 0.5; o.IsPlaying = false; o.IsLoaded = true; o.TimePosition = 0; o.TimeLength = 48; o.Looped = false; o.PlaybackSpeed = 1; table.insert(zvuci, o) end
	if klasa == "TextButton" then o.Activated = signal() end
	return o
end
function Inst:IsA(k) return self.klasa == k or (k == "GuiButton" and self.klasa == "TextButton") or (k == "BasePart" and self.klasa == "Part") end
function Inst:FindFirstChild(ime) for d in self._d do if d.Name == ime then return d end end; return nil end
Inst.WaitForChild = Inst.FindFirstChild
function Inst:GetDescendants() local t = {}; for d in self._d do table.insert(t, d); for _, x in d:GetDescendants() do table.insert(t, x) end end; return t end
function Inst:GetAttribute(k) return self._a[k] end
function Inst:GetAttributeChangedSignal(k) self._as[k] = self._as[k] or signal(); return self._as[k] end
function Inst:SetAttribute(k, v) if self._a[k] == v then return end; self._a[k] = v; self:GetAttributeChangedSignal(k):Fire(); self.AttributeChanged:Fire(k) end
function Inst:Destroy() if self._p then self._p._d[self] = nil; rawset(self, "_p", nil) end; self.IsPlaying = false end
function Inst:Play() self.IsPlaying = true; self.TimePosition = 0; self.pusten = true end
function Inst:Stop() self.IsPlaying = false end

local workspace_ = novi("Workspace"); workspace_.GetServerTimeNow = function() return 1000 + sada end
local ss, lp, pg, cuvar = novi("SoundService"), novi("Player"), novi("PlayerGui"), novi("Player")
pg.Name = "PlayerGui"; pg.Parent = lp
local function lik(p, x, z) local l, h = novi("Model"), novi("Part"); h.Name = "HumanoidRootPart"; h.Position = v3(x, 0, z); h.Parent = l; l.Parent = workspace_; p.Character = l; return h end
local moj, njegov = lik(lp, 110, 0), lik(cuvar, 900, 0)
cuvar:SetAttribute("TD_Uloga", "Cuvar"); lp:SetAttribute("TD_Uloga", "Plac")
local otkucaj = signal()
P.lp = lp
P.ui = { OtvorenProzor = signal(), Poruka = signal() }
local moduli: any = {
	UIDogadjaji = P.ui, Ucesnici = { svi = function() return { lp, cuvar } end },
	Remotes = { dogadjaj = function(ime) P.remote[ime] = P.remote[ime] or signal(); return { OnClientEvent = P.remote[ime] } end },
	ProfilKlijent = { pregled = function() return nil end, Promenjen = signal() },
	RundaKlijent = nil,
}
local usluge: any = { Players = { LocalPlayer = lp }, SoundService = ss, RunService = { Heartbeat = otkucaj }, ContentProvider = { PreloadAsync = function() end },
	ReplicatedStorage = {} }
local function put(ime) return { ime = ime, WaitForChild = function(_, x) return put(x) end } end
usluge.ReplicatedStorage.WaitForChild = function(_, x) return put(x) end
local zakazano = {}
local nit: thread? = nil
P.okruzenje = {
	game = { GetService = function(_, i) return usluge[i] end }, workspace = workspace_, Instance = { new = novi }, Vector3 = { new = v3, zero = v3(0, 0, 0) },
	NumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }, Enum = { RollOffMode = { InverseTapered = 1 } },
	Random = { new = function() return { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end },
	os = { clock = function() return sada end },
	task = { spawn = function(f, ...) f(...) end, delay = function(s, f, ...) table.insert(zakazano, { t = sada + s, f = f, a = { ... } }) end, wait = function() coroutine.yield(); return 0.05 end },
	require = function(m) return moduli[m.ime] end,
}
P.moduli = moduli
function P.pokreni() nit = coroutine.create(P.kod); local ok, g = coroutine.resume(nit :: thread); if not ok then error(g) end end
function P.idi(s: number)
	for _ = 1, math.floor(s / 0.05 + 0.5) do
		sada += 0.05
		for _, z in zvuci do if z.IsPlaying then z.TimePosition += 0.05; if z.Looped then z.TimePosition %= z.TimeLength end end end
		for i = #zakazano, 1, -1 do local z = zakazano[i]; if sada >= z.t then table.remove(zakazano, i); z.f(table.unpack(z.a)) end end
		local ok, g = coroutine.resume(nit :: thread); if not ok then error(g) end
		otkucaj:Fire(0.05)
	end
end
function P.petlja(ime) return ss:FindFirstChild("TillDawn_ZvukIgre"):FindFirstChild(ime) end
function P.grupa(ime) return ss:FindFirstChild(ime) end
function P.ocisti() table.clear(zvuci); for _, z in ss:FindFirstChild("TillDawn_ZvukIgre"):GetDescendants() do table.insert(zvuci, z) end; for _, z in zvuci do if string.sub(z.Name, 1, 7) == "Udarac_" then z.Name = "staro" end end end
function P.broj(ime) local n = 0; for _, z in zvuci do if z.Name == "Udarac_" .. ime then n += 1 end end; return n end
function P.klikova() local n = 0; for _, z in zvuci do if z.Name == "ListenerKlik" and z.pusten then n += 1 end end; return n end
function P.dugme() local d = novi("TextButton"); d.Parent = pg; return d end
function P.tudji() local s = novi("Sound"); s.Parent = workspace_; return s end
function P.scena(da) if da then local f = novi("Folder"); f.Name = "TD_OtvaranjeScena"; f.Parent = workspace_ else workspace_:FindFirstChild("TD_OtvaranjeScena"):Destroy() end end
function P.uloga(u) lp:SetAttribute("TD_Uloga", u); lp:SetAttribute("TD_Stanje", "Aktivan"); if u == "Plac" then moj.Position = v3(110, 0, 0) else moj.Position = v3(0, 0, -900) end end
function P.listener(d) njegov.Position = v3(d, 0, -900) end
function P.podZemlju(da) cuvar.Character:SetAttribute("TD_PodZemljom", if da then true else nil) end
function P.pobednik(p) workspace_:SetAttribute("TD_Runda_Pobednik", p) end
function P.faza(f, s)
	workspace_:SetAttribute("TD_Runda_Biom", "Sever"); workspace_:SetAttribute("TD_Runda_FazaKraj", 1000 + sada + s)
	if f == "Svitanje" then workspace_:SetAttribute("TD_Runda_SvitanjeOd", 1000 + sada) end
	if f == "Noc" then workspace_:SetAttribute("TD_Runda_Pobednik", "") end
	workspace_:SetAttribute("TD_Runda_Faza", f)
end
return P
