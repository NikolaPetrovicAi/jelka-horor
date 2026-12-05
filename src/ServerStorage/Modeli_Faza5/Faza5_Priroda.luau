local P = require(script.Parent.Faza5_Postavi)
local S = {}
local O = workspace.Mapa.Objekti
local BI = {"Biom1_CrnaSuma", "Biom2_PeciniRudnik", "Biom3_DrvosecinKamp", "Biom4_BrezovaSumaGroblje"}
-- {template, minScale, maxScale, weight}
local MIX = {
  Biom1_CrnaSuma = {
    big = {{"Drvo_Jela_Divovska_01", .8, 1.15, 1}, {"Drvo_Jela_Divovska_02", 1.0, 1.5, 1}, {"Drvo_Jela_Velika_01", .9, 1.2, 3}, {"Drvo_Jela_Obicna_01", 1.3, 2, 2}},
    nBig = {6, 9},
    small = {{"Drvo_Jela_Mlada_01", 1.5, 2.5, 2}, {"Panj_Truli_01", .8, 1.3, 1}, {"Grana_Pala_02", .8, 1.3, 2}, {"Zbun_Kleka_01", .8, 1.3, 1}, {"Kamen_Srednji_01", .7, 1.3, 1}},
    nSmall = {2, 4},
  },
  Biom2_PeciniRudnik = {
    big = {{"Drvo_Jela_Obicna_01", 1.3, 2, 3}, {"Drvo_Jela_Suva_01", 1, 1.4, 2}, {"Drvo_Jela_Velika_01", .9, 1.2, 1}},
    nBig = {3, 4},
    small = {{"Stena_Litica_01", .7, 1.3, 1}, {"Stena_Siljak_01", .7, 1.4, 2}, {"Stena_Ploca_01", .7, 1.3, 2}, {"Kamen_Veliki_01", .7, 1.4, 2}, {"Kamen_Mali_01", .8, 1.5, 2}, {"Zbun_Suvi_01", .8, 1.3, 1}, {"Drvo_Jela_Mlada_01", 1.5, 2.5, 1}},
    nSmall = {5, 7},
  },
  Biom3_DrvosecinKamp = {
    big = {{"Drvo_Jela_Obicna_01", 1.3, 2, 3}, {"Drvo_Jela_Velika_01", .9, 1.2, 1}, {"Drvo_Jela_Mlada_01", 1.5, 2.5, 2}},
    nBig = {4, 5},
    small = {{"Panj_Obicni_01", .8, 1.3, 3}, {"Panj_Slomljeni_01", .8, 1.2, 2}, {"Balvan_Pali_02", .8, 1.2, 1}, {"Grana_Pala_02", .8, 1.3, 2}, {"Zbun_Snezni_01", .8, 1.3, 1}},
    nSmall = {4, 6},
  },
  Biom4_BrezovaSumaGroblje = {
    big = {{"Drvo_Breza_01", 1, 1.5, 3}, {"Drvo_Breza_02", 1, 1.5, 3}, {"Drvo_Jela_Suva_01", 1, 1.4, 1}},
    nBig = {5, 6},
    small = {{"Zbun_Suvi_01", .8, 1.3, 3}, {"Kamen_Mali_01", .8, 1.5, 1}, {"Grana_Pala_02", .8, 1.2, 1}},
    nSmall = {3, 4},
  },
}
local BELT = {
  big = {{"Drvo_Jela_Obicna_01", 1.3, 1.8, 1}, {"Drvo_Jela_Mlada_01", 1.5, 2.5, 2}},
  nBig = {1, 1},
  small = {{"Zbun_Snezni_01", .8, 1.3, 2}, {"Drvo_Jela_Mlada_01", 1.5, 2.2, 1}, {"Kamen_Mali_01", .8, 1.3, 1}},
  nSmall = {3, 3},
}
local function pick(rng, list)
  local tot = 0; for _, e in list do tot += e[4] end
  local r = rng:NextNumber() * tot
  for _, e in list do r -= e[4]; if r <= 0 then return e end end
  return list[#list]
end
-- exclusion zones
local EX = {}
function S.zone()
  EX = {}
  for _, m in workspace.Mapa.Blokaut.Markeri:GetChildren() do
    local n, p = m.Name, m.Position
    local r = 40
    if n:find("Koliba") or n:find("Pilana") or n:find("Cistina") then r = 60 end
    if n:find("Groblje") or n:find("Kapela") then r = 90 end
    if n:find("Lift") or n:find("Otvor") then r = 50 end
    if n:find("Ispod") then r = 0 end
    table.insert(EX, {p.X, p.Z, r})
  end
  for _, b in BI do
    local f = O[b]:FindFirstChild("Price")
    if f then for _, m in f:GetChildren() do
      local p = m:GetPivot().Position
      table.insert(EX, {p.X, p.Z, m.Name:find("Pilana") and 60 or 40})
    end end
  end
  return #EX
end
local function blocked(x, z)
  if math.abs(x) < 14 or math.abs(z) < 14 then return true end
  for _, e in EX do local dx, dz = x - e[1], z - e[2]; if dx * dx + dz * dz < e[3] * e[3] then return true end end
  return false
end
local function biom(x, z, rng)
  local a = math.deg(math.atan2(z, x)) + rng:NextNumber(-10, 10)
  if a > 180 then a -= 360 elseif a < -180 then a += 360 end
  if a >= -45 and a < 45 then return "Biom2_PeciniRudnik" end
  if a >= 45 and a < 135 then return "Biom3_DrvosecinKamp" end
  if a >= -135 and a < -45 then return "Biom1_CrnaSuma" end
  return "Biom4_BrezovaSumaGroblje"
end
function S.celije()
  local c = {}
  for gx = -1400, 1300, 100 do for gz = -1400, 1300, 100 do
    local cx, cz = gx + 50, gz + 50
    local r = math.sqrt(cx * cx + cz * cz)
    if r >= 345 and r <= 1380 then table.insert(c, {gx, gz}) end
  end end
  return c
end
local function folder(b)
  local f = O[b]:FindFirstChild("Priroda") or Instance.new("Folder")
  f.Name = "Priroda"; f.Parent = O[b]; return f
end
local function place(e, x, z, parent, rng, sinkBig)
  if blocked(x, z) then return 0 end
  local y, n = P.tlo(x, z)
  if n.Y < 0.82 then return 0 end
  local s = rng:NextNumber(e[2], e[3])
  P.stavi(e[1], x, z, parent, {yaw = rng:NextNumber(0, 360), scale = s, y = y, sink = sinkBig and 0.5 or 0.1})
  return 1
end
function S.uradi(cells, from, to)
  local cnt = 0
  for i = from, math.min(to, #cells) do
    local gx, gz = cells[i][1], cells[i][2]
    local rng = Random.new(gx * 7919 + gz * 104729 + 17)
    local cx, cz = gx + 50, gz + 50
    local r = math.sqrt(cx * cx + cz * cz)
    local b = biom(cx, cz, rng)
    local mix = (r < 450) and BELT or MIX[b]
    local par = folder(b)
    local cistina = rng:NextNumber() < 0.15 and r >= 450
    local nb = cistina and 0 or rng:NextInteger(mix.nBig[1], mix.nBig[2])
    local ns = cistina and 1 or rng:NextInteger(mix.nSmall[1], mix.nSmall[2])
    for _ = 1, nb do cnt += place(pick(rng, mix.big), gx + rng:NextNumber(4, 96), gz + rng:NextNumber(4, 96), par, rng, true) end
    for _ = 1, ns do cnt += place(pick(rng, mix.small), gx + rng:NextNumber(2, 98), gz + rng:NextNumber(2, 98), par, rng, false) end
    if r > 1250 then cnt += place({"Drvo_Silueta_Daleka_01", .9, 1.2, 1}, gx + rng:NextNumber(10, 90), gz + rng:NextNumber(10, 90), par, rng, true) end
    task.wait()
  end
  return cnt
end
return S
