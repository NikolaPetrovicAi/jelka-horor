local P = {}
local root = game.ServerStorage.Modeli_Faza5
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = {workspace.Mapa.Teren}
function P.tlo(x, z)
  local r = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -3000, 0), rp)
  if r then return r.Position.Y, r.Normal end
  return 0, Vector3.yAxis
end
function P.sablon(name)
  for _, f in root:GetChildren() do
    if f:IsA("Folder") then local m = f:FindFirstChild(name); if m then return m end end
  end
  error("nema sablona " .. name)
end
function P.folder(path)
  local cur = workspace
  for part in path:gmatch("[^/]+") do
    local n = cur:FindFirstChild(part)
    if not n then n = Instance.new(cur == workspace and "Folder" or "Folder"); n.Name = part; n.Parent = cur end
    cur = n
  end
  return cur
end
-- opts: yaw (deg), sink, tilt CFrame, scale, y (absolute)
function P.stavi(name, x, z, parent, opts)
  opts = opts or {}
  local m = P.sablon(name):Clone()
  if opts.scale and opts.scale ~= 1 then m:ScaleTo(opts.scale) end
  local y = opts.y or (P.tlo(x, z))
  local cf = CFrame.new(x, y - (opts.sink or 0), z) * CFrame.Angles(0, math.rad(opts.yaw or 0), 0)
  if opts.tilt then cf = cf * opts.tilt end
  m:PivotTo(cf)
  m.Parent = parent
  return m
end
return P
