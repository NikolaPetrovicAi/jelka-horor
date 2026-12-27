-- Mali lažni Roblox za probu predstave van Studija (testovi/pokreni_otvaranje_fx.py). Samo ono što OtvaranjeFX koristi.
local L = {}
local function klasa(ime, m) m.__index = m.__index or m; m.__type = ime; return m end

local V3 = {}; local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
klasa("Vector3", V3)
V3.__index = function(s, k)
	if k == "Magnitude" then return math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) end
	if k == "Unit" then local m = s.Magnitude; assert(m > 0, "Unit nule"); return v3(s.X / m, s.Y / m, s.Z / m) end
	error("Vector3 nema " .. tostring(k))
end
V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b) if type(a) == "number" then a, b = b, a end; if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end; return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
V3.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
L.Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), yAxis = v3(0, 1, 0) }

-- CFrame sa pravom rotacijom (3x3)
local CF = {}
local function cf(p, r) for _, q in { p.X, p.Y, p.Z } do assert(q == q and math.abs(q) < 1e6, "CFrame nije broj") end; return setmetatable({ Position = p, r = r }, CF) end
local I = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function rv(r, v) return v3(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
local function rr(a, b) local o = {}; for i = 0, 2 do for j = 1, 3 do o[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j] end end; return o end
klasa("CFrame", CF)
CF.__index = function(s, k) if k == "Inverse" then return rawget(CF, "Inverse") end; if k == "Rotation" then return cf(v3(), s.r) end; if k == "X" or k == "Y" or k == "Z" then return s.Position[k] end; error("CFrame nema " .. tostring(k)) end
CF.__mul = function(a, b) if getmetatable(b) == V3 then return a.Position + rv(a.r, b) end; return cf(a.Position + rv(a.r, b.Position), rr(a.r, b.r)) end
local function osa(o, u) local c, s, t = math.cos(u), math.sin(u), 1 - math.cos(u); local x, y, z = o.X, o.Y, o.Z
	return cf(v3(), { t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c }) end
L.CFrame = {
	new = function(x, y, z) if x == nil then return cf(v3(), I) end; if type(x) == "table" then return cf(x, I) end; return cf(v3(x, y, z), I) end,
	fromAxisAngle = osa, Angles = function(x, y, z) return osa(v3(1, 0, 0), x) * osa(v3(0, 1, 0), y) * osa(v3(0, 0, 1), z) end,
	lookAt = function(p, _) return cf(p, I) end,
}
local C3 = klasa("Color3", {})
local function c3(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
function C3:Lerp(o, t) return c3(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end
L.Color3 = { new = c3, fromRGB = function(r, g, b) return c3(r / 255, g / 255, b / 255) end }
local V2 = klasa("Vector2", {})
L.Vector2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end }
local function prosto(ime, provera) return { new = function(...) if provera then provera(...) end; return setmetatable({ ime = ime, ... }, klasa(ime, {})) end } end
L.UDim = prosto("UDim"); L.NumberRange = prosto("NumberRange"); L.ColorSequence = prosto("ColorSequence"); L.TweenInfo = prosto("TweenInfo"); L.Font = prosto("Font")
local function broj(...) for _, x in { ... } do assert(type(x) == "number" and x == x, "UDim2 nije broj") end end
L.UDim2 = { new = prosto("UDim2", broj).new, fromScale = prosto("UDim2", broj).new, fromOffset = prosto("UDim2", broj).new }
L.NumberSequenceKeypoint = { new = function(t, v) assert(t >= 0 and t <= 1 and v == v, "kljuc"); return { t = t, v = v } end }
L.NumberSequence = { new = function(l) if type(l) == "table" then assert(l[1].t == 0 and l[#l].t == 1, "NumberSequence mora 0..1") end; return { l = l } end }
L.Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, j) return if k == "RenderPriority" then { Value = 2000 } else k .. "." .. j end }) end })

-- Instance: svaka osobina sme, ali čitanje nepoznate (nil) ruši probu
L.sada = 0
L.upozorenja = 0
L.warn = function(t) L.upozorenja += 1; if not L.ocekujem then error(t, 0) end end
local odlozeno = {}
L.task = { wait = function() end, delay = function(s, f) table.insert(odlozeno, { t = L.sada + s, f = f }) end, spawn = function(f, ...) f(...) end, defer = function(f, ...) f(...) end }
local function signal() local f = {}; local s = { f = f }
	function s:Connect(fn) local v = { fn = fn }; f[v] = true; function v:Disconnect() f[v] = nil end; return v end
	s.Once = s.Connect; function s:Fire(...) for v in table.clone(f) do if f[v] then v.fn(...) end end end; return s end
local c0 = { R = 1, G = 1, B = 1 }
local OSNOVNO = { Part = { Material = "Plastic", Color = c0, Size = v3(1, 1, 1), CFrame = cf(v3(), I) }, Sound = { Volume = 1, PlaybackSpeed = 1 }, Frame = {}, ParticleEmitter = {}, TextLabel = { TextTransparency = 0, TextStrokeTransparency = 1 } }
local jeDeo = { Part = true, MeshPart = true }
local M = {}
local I_ = {}
I_.__type = "Instance"
L.broj = 0 -- živih instanci sa roditeljem
local function novi(k)
	local o = setmetatable({}, I_); rawset(o, "p", { ClassName = k, Name = k, atr = {} }); rawset(o, "deca", {})
	for a, b in OSNOVNO[if jeDeo[k] then "Part" else k] or {} do o.p[a] = b end
	return o
end
I_.__index = function(o, k)
	local p = rawget(o, "p"); if p[k] ~= nil then return p[k] end
	if M[k] then return M[k] end
	if k == "Parent" or k == "PrimaryPart" then return nil end
	if k == "Ended" or k == "InputBegan" or k == "Heartbeat" then p[k] = signal(); return p[k] end
	error(`{p.ClassName} {p.Name}: čita se nepostavljeno {k}`)
end
I_.__newindex = function(o, k, v)
	local p = rawget(o, "p"); assert(not p.unisteno, "menja se uništen objekat " .. p.Name .. "." .. k)
	if type(v) == "number" then assert(v == v, k .. " nije broj") end
	if k == "Parent" then
		if p.Parent then rawget(p.Parent, "deca")[o] = nil end
		if v then rawget(v, "deca")[o] = true end
	end
	p[k] = v
end
function M:IsA(k) return self.ClassName == k or (k == "BasePart" and jeDeo[self.ClassName] == true) end
function M:GetChildren() local l = {}; for d in rawget(self, "deca") do table.insert(l, d) end; return l end
function M:GetDescendants() local l = {}; for d in rawget(self, "deca") do table.insert(l, d); for _, x in d:GetDescendants() do table.insert(l, x) end end; return l end
function M:FindFirstChild(ime, dubo) for _, d in (if dubo then self:GetDescendants() else self:GetChildren()) do if d.Name == ime then return d end end; return nil end
function M:WaitForChild(ime) return self:FindFirstChild(ime) or error("nema " .. ime) end
function M:FindFirstChildOfClass(k) for _, d in self:GetChildren() do if d.ClassName == k then return d end end; return nil end
function M:FindFirstChildWhichIsA(k, _) for _, d in self:GetDescendants() do if d:IsA(k) then return d end end; return nil end
function M:Destroy() for _, d in self:GetChildren() do d:Destroy() end; if not self.p.unisteno then self.Parent = nil; self.p.unisteno = true end end
M.Destroy = function(o) for _, d in M.GetChildren(o) do M.Destroy(d) end; local p = rawget(o, "p"); if p.Parent then rawget(p.Parent, "deca")[o] = nil; p.Parent = nil end; p.unisteno = true end
function M:ClearAllChildren() for _, d in self:GetChildren() do d:Destroy() end end
function M:Clone() local o = novi(self.ClassName); for k, v in rawget(self, "p") do if k ~= "Parent" then rawget(o, "p")[k] = v end end; for _, d in self:GetChildren() do d:Clone().Parent = o end; return o end
function M:GetAttribute(k) return rawget(self, "p").atr[k] end
function M:SetAttribute(k, v) rawget(self, "p").atr[k] = v end
function M:GetPropertyChangedSignal() return signal() end
function M:Emit(n) assert(n > 0 and n < 200, "Emit " .. n) end
function M:Play() L.zvukova = (L.zvukova or 0) + 1 end
function M:ScaleTo(s) for _, d in self:GetDescendants() do if d:IsA("BasePart") then d.Size = d.Size * s; d.CFrame = cf(d.CFrame.Position * s, d.CFrame.r) end end end
function M:PivotTo() end
CF.Inverse = function(s) local r = s.r; local o = { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }; return cf(rv(o, s.Position) * -1, o) end
function M:GetScale() return 1 end
function M:GetBoundingBox() return cf(v3(), I), v3(1, 1, 1) end
function M:WorldToViewportPoint() return v3(400, 200, 9) end
function M:BulkMoveTo(d, c) assert(#d == #c, "BulkMoveTo dužine"); for i, x in d do x.CFrame = c[i] end end
L.Instance = { new = function(k) return novi(k) end }

local S = {}
L.game = { GetService = function(_, ime) return S[ime] end }
for _, k in { "Players", "RunService", "UserInputService", "ReplicatedStorage", "SoundService", "Lighting", "TweenService" } do S[k] = novi(k); S[k].Name = k end
rawset(M, "Create", function() return { Play = function() end } end)
local LP = novi("Player"); local PG = novi("PlayerGui"); PG.Parent = LP; S.Players.LocalPlayer = LP; L.igrac, L.PlayerGui = LP, PG
S.UserInputService.TouchEnabled = false; S.UserInputService.KeyboardEnabled = true
L.vezano = {}
rawset(M, "BindToRenderStep", function(_, ime, _, f) assert(not L.vezano[ime], "dupli BindToRenderStep"); L.vezano[ime] = f end)
rawset(M, "UnbindFromRenderStep", function(_, ime) L.vezano[ime] = nil end)
local w = novi("Workspace"); L.workspace = w; local cam = novi("Camera"); cam.CameraType = "Custom"; cam.CFrame = cf(v3(1, 2, 3), I); cam.FieldOfView = 70; cam.ViewportSize = L.Vector2.new(844, 390); w.CurrentCamera = cam
for _, k in { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ExposureCompensation" } do S.Lighting[k] = "staro_" .. k end
local atm = novi("Atmosphere"); for _, k in { "Density", "Offset", "Color", "Decay", "Haze", "Glare" } do atm[k] = "staro_" .. k end; atm.Parent = S.Lighting
local td = novi("Folder"); td.Name = "TillDawn"; td.Parent = S.ReplicatedStorage
local fx = novi("Folder"); fx.Name = "OtvaranjeFX"; fx.Parent = td; L.fx = fx
for _, k in { "Osnova", "Skinovi" } do local f = novi("Folder"); f.Name = k; f.Parent = td end
L.Lighting, L.atm, L.S = S.Lighting, atm, S
function L.script(ime)
	if ime == "ModelJele" then local s = novi("ModuleScript"); s.Parent = fx; return s end
	return novi("ModuleScript")
end
function L.frejm(dt)
	L.sada += dt
	for _, f in table.clone(L.vezano) do f(dt) end
	S.RunService.Heartbeat:Fire(dt)
	for i = #odlozeno, 1, -1 do if odlozeno[i].t <= L.sada then table.remove(odlozeno, i).f() end end
end
return L
