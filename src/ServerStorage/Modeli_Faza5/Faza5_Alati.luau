local A = {}
local T = require(script.Parent.Faza5_Teksture)
function A.sa(part, key, alpha)
  for _, o in part:GetChildren() do if o:IsA("SurfaceAppearance") then o:Destroy() end end
  local c = T[key .. "_ColorMap"]; if not c then return false end
  local s = Instance.new("SurfaceAppearance"); s.Name = key
  s.ColorMap = "rbxassetid://" .. c
  if T[key .. "_NormalMap"] then s.NormalMap = "rbxassetid://" .. T[key .. "_NormalMap"] end
  if T[key .. "_RoughnessMap"] then s.RoughnessMap = "rbxassetid://" .. T[key .. "_RoughnessMap"] end
  if alpha then s.AlphaMode = Enum.AlphaMode.Transparency end
  s.Parent = part
  return true
end
-- okreni 180 oko Y i spusti: dno modela na y = -ispod, centar xz u 0
function A.postavi(m, ispod)
  for _, d in m:GetDescendants() do if d:IsA("PackageLink") then d:Destroy() end end
  local parts = {}
  for _, d in m:GetDescendants() do if d:IsA("BasePart") then table.insert(parts, d) end end
  local cf, size = m:GetBoundingBox()
  local c = cf.Position
  local rot = CFrame.new(c) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-c)
  for _, p in parts do p.CFrame = rot * p.CFrame end
  local minY = math.huge
  for _, p in parts do
    local h = p.Size/2
    for _, k in {Vector3.new(h.X,h.Y,h.Z),Vector3.new(-h.X,-h.Y,-h.Z),Vector3.new(h.X,-h.Y,h.Z),Vector3.new(-h.X,h.Y,-h.Z),Vector3.new(h.X,-h.Y,-h.Z),Vector3.new(-h.X,-h.Y,h.Z)} do
      minY = math.min(minY, p.CFrame:PointToWorldSpace(k).Y)
    end
  end
  local shift = Vector3.new(-c.X, -(minY + (ispod or 0)), -c.Z)
  for _, p in parts do p.CFrame = p.CFrame + shift; p.Anchored = true end
  m.WorldPivot = CFrame.new()
  return parts
end
-- Generic import of a multi-part building/story model.
-- opts: kol = "sve" | "nista" | "hull"; svetlo = Color3 for *_Svetlo / *_Sjaj parts
local SH = {"Sneg_Tanak","Sneg","Led","Daska_A","Daska_B","Daska_C","Brvno_A","Brvno_B","Brvno_C","Presek","Piljevina","Metal","Ugalj","Pod_A","Pod_B","Pod_C","Lim_A","Lim_B","Lim_C","Farba_Bela","Farba_Crvena","Rdja"}
function A.zajednicka(n)
  for _, s in SH do if n:sub(-#s - 2) == "__" .. s then return s end end
end
function A.uvezi(name, id, fn, ispod, opts)
  opts = opts or {}
  local IS = game:GetService("InsertService")
  local mm = IS:LoadAsset(id); local m = mm:GetChildren()[1]; m.Name = name; m.Parent = nil; mm:Destroy()
  if not m:IsA("Model") then local w = Instance.new("Model"); w.Name = name; m.Parent = w; m = w end
  local parts = A.postavi(m, ispod)
  local miss = {}
  for _, p in parts do
    p.Anchored = true; p.RenderFidelity = Enum.RenderFidelity.Automatic; p.Material = Enum.Material.Plastic
    p.CanTouch = false; p.CollisionFidelity = Enum.CollisionFidelity.Box
    local n = p.Name
    local z = A.zajednicka(n)
    if n:find("_Sjaj") or n:find("__Svetlo") or n:find("_Staklo") then
      local c = opts.svetlo or Color3.fromRGB(255, 170, 90)
      p.Material = Enum.Material.Neon; p.Color = c; p.CastShadow = false; p.CanCollide = false; p.CanQuery = false
      local l = Instance.new("PointLight"); l.Color = c; l.Range = 16; l.Brightness = 1.4; l.Shadows = false; l.Parent = p
    elseif z == "Sneg_Tanak" or z == "Led" then
      A.sa(p, "Z_" .. z, true); p.DoubleSided = true; p.CastShadow = false; p.CanCollide = false; p.CanQuery = false
    elseif z == "Sneg" then
      A.sa(p, "Z_Sneg", false); p.CanCollide = false; p.CanQuery = false
    else
      local ok = (z and A.sa(p, "Z_" .. z, false)) or A.sa(p, n, false) or A.sa(p, name, false)
      if not ok then table.insert(miss, n) end
      local k = opts.kol or "sve"
      p.CanCollide = (k ~= "nista")
      if k == "hull" then p.CollisionFidelity = Enum.CollisionFidelity.Hull end
      if not p.CanCollide then p.CanQuery = false end
    end
  end
  local f = root_folder(fn)
  local old = f:FindFirstChild(name); if old then old:Destroy() end
  m.Parent = f
  local _, sz = m:GetBoundingBox()
  return m, string.format("%s parts=%d size=%.1f,%.1f,%.1f miss=%s", name, #parts, sz.X, sz.Y, sz.Z, table.concat(miss, ";"))
end
function root_folder(n)
  local r = script.Parent
  local f = r:FindFirstChild(n) or Instance.new("Folder"); f.Name = n; f.Parent = r; return f
end
return A