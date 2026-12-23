--!strict
--[[
	NAGRADA FX  (ModuleScript u StarterPlayerScripts.TillDawn.OtvaranjeFX) — 3D model koji izađe iz jele

	Prvo je potpuno crn sa debljim belim obrisom (igrač ne zna šta je), pa se posle udaraca zvonca otkrije.
	  local n = NagradaFX.nova(folder, nagrada, vrstaJele)
	  n:pomeri(cf)          sredina modela na cf (zove se svaki frejm)
	  n:otkrij(boja)        crna silueta -> pravi model
	  n:posle(t, boja)      t = s od otkrivanja: beli blesak na modelu opada, obris pređe u boju retkosti
	  n:unisti()

	Modeli: OtvaranjeFX.Modeli.Nag_<id> (+ _Sjaj, _Obris; izvoz/otvaranje_fx/fbx/Otv_Nagrade.fbx). Skinovi: OtvaranjeFX.Skinovi.<id>
	(server ih na početku kopira iz ServerStorage.TillDawn.Skinovi). Bez modela izlazi vrh jele.
	Deblji obris: _Obris je uvećana ljuska okrenuta naopako, vidi se samo oko modela. Skin je nema, pa mu bela uvećana
	kopija stoji iza leđa. Preko toga ide i Highlight.
]]

local RS = game:GetService("ReplicatedStorage")
local FX = RS:WaitForChild("TillDawn"):WaitForChild("OtvaranjeFX")
local K = require(FX:WaitForChild("KonfigFX"))
local MJ = require(FX:WaitForChild("ModelJele"))

export type Nagrada = {
	tip: "Powerup" | "Skin",
	id: string,
	retkost: string,
	ime: string,
	opis: string,
	ikona: string?,
	nov: boolean?,
	slot: string?,
	smePreskok: boolean?,
	mesto: number?, -- grupa: koja jela po redu na ekranu puca
}

type Skup = { model: Model, delovi: { BasePart }, pomaci: { CFrame } }
type Polja = {
	pravi: Skup,
	crni: Skup,
	obris: Skup?,
	iza: boolean, -- obris je obična uvećana kopija, stoji iza modela
	dubina: number,
	highlight: Highlight,
	otkriven: boolean,
	skin: boolean,
}

local N = {}
N.__index = N
export type Model3D = typeof(setmetatable({} :: Polja, N))

local BELA = Color3.new(1, 1, 1)

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function neon(d: BasePart, b: Color3)
	d.Material = Enum.Material.Neon
	d.Color = b
	d.CastShadow = false
end

-- pravi model nagrade; drugi izlaz = ima li posebnu ljusku za obris
local function napravi(n: Nagrada, vrsta: string): (Model, string?)
	local m = Instance.new("Model")
	m.Name = "Nagrada"
	local ime = "Nag_" .. n.id
	local telo = MJ.deo(ime)
	if telo then
		MJ.postavi(telo, ime, CFrame.new())
		telo.Parent = m
		local sjaj = MJ.deo(ime .. "_Sjaj")
		if sjaj then
			MJ.postavi(sjaj, ime .. "_Sjaj", CFrame.new())
			neon(sjaj, rgb(K.NAGRADA_SJAJ[n.id] or { 255, 255, 255 }))
			sjaj.Parent = m
		end
		return m, ime .. "_Obris"
	end
	local skinovi = FX:FindFirstChild("Skinovi")
	local s = if n.tip == "Skin" and skinovi then skinovi:FindFirstChild(n.id, true) else nil
	if s and s:IsA("Model") then
		m:Destroy()
		local k = s:Clone()
		k.Name = "Nagrada"
		for _, d in k:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			elseif d:IsA("LuaSourceContainer") or d:IsA("Highlight") then
				d:Destroy()
			end
		end
		return k, nil
	end
	-- nema modela: vrh jele iz koje je izašla
	local ukus = K.UKUS[vrsta] or K.UKUS.Tragac
	for _, sufiks in { "", "_Sjaj" } do
		local v = "Vrh_" .. ukus.vrh .. sufiks
		local d = MJ.deo(v)
		if d then
			MJ.postavi(d, v, CFrame.Angles(0, math.rad(K.JELA_OKRET), 0))
			if sufiks ~= "" then
				neon(d, rgb(K.BOJA_VRSTE[vrsta] or K.BOJA_VRSTE.Tragac))
			end
			d.Parent = m
		end
	end
	if #m:GetChildren() == 0 then
		local p = Instance.new("Part")
		p.Size = Vector3.new(1.3, 1.3, 1.3)
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(196, 150, 90)
		p.Anchored = true
		p.CanCollide = false
		p.Parent = m
	end
	return m, nil
end

-- kopija bez slika i svetala, sva u jednoj boji
local function jednobojna(m: Model, boja: Color3, sjaji: boolean): Model
	local k = m:Clone()
	for _, d in k:GetDescendants() do
		if d:IsA("BasePart") then
			d.Material = if sjaji then Enum.Material.Neon else Enum.Material.SmoothPlastic
			d.Color = boja
			d.CastShadow = false
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			d:Destroy()
		end
	end
	return k
end

local function skup(m: Model, sredina: CFrame): Skup
	local s: Skup = { model = m, delovi = {}, pomaci = {} }
	local obrnuto = sredina:Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(s.delovi, d)
			table.insert(s.pomaci, obrnuto * d.CFrame)
		end
	end
	return s
end

local function stavi(s: Skup, cf: CFrame)
	local c: { CFrame } = table.create(#s.delovi, CFrame.new())
	for i, p in s.pomaci do
		c[i] = cf * p
	end
	workspace:BulkMoveTo(s.delovi, c, Enum.BulkMoveMode.FireCFrameChanged)
end

function N.nova(folder: Instance, n: Nagrada, vrsta: string): Model3D
	local m, ljuska = napravi(n, vrsta)
	local _, vel = m:GetBoundingBox()
	local najveca = math.max(vel.X, vel.Y, vel.Z, 0.01)
	local razmera = K.CRNO.velicina / najveca
	local kopija: Model
	local ima = if ljuska then MJ.deo(ljuska) else nil
	if ima and ljuska then
		kopija = Instance.new("Model")
		MJ.postavi(ima, ljuska, CFrame.new())
		neon(ima, BELA)
		ima.Parent = kopija
	else
		kopija = jednobojna(m, BELA, true)
	end
	kopija.Name = "NagradaObris"
	local crni = jednobojna(m, Color3.new(), false)
	crni.Name = "NagradaCrna"
	-- sve kopije se uvećaju oko iste tačke, pa ostaju poklopljene
	for _, k in { m, crni, kopija } do
		k.PrimaryPart = nil
		k.WorldPivot = CFrame.new()
		k:ScaleTo(k:GetScale() * razmera * (if k == kopija and not ima then K.CRNO.ljuska else 1))
	end
	local sredina = (m:GetBoundingBox())
	-- položene stvari (otisci stopala) se nagnu ka kameri, da se vidi šta je
	local nagib = if vel.Y < 0.35 * najveca then CFrame.Angles(-math.rad(58), 0, 0) else CFrame.new()
	sredina = CFrame.new(sredina.Position) * nagib
	local sredinaObrisa = if ima then sredina else CFrame.new((kopija:GetBoundingBox()).Position) * nagib

	local h = Instance.new("Highlight")
	h.Name = "NagradaObrisH"
	h.FillColor = Color3.new()
	h.FillTransparency = 0
	h.OutlineColor = BELA
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = crni
	h.Parent = folder

	local polja: Polja = {
		pravi = skup(m, sredina), crni = skup(crni, sredina), obris = skup(kopija, sredinaObrisa), iza = ima == nil,
		dubina = math.min(vel.X, vel.Z) * razmera * 0.5 + 0.35, highlight = h, otkriven = false, skin = n.tip == "Skin" and ljuska == nil,
	}
	crni.Parent = folder
	kopija.Parent = folder
	return setmetatable(polja, N)
end

function N.pomeri(self: Model3D, cf: CFrame)
	if self.otkriven then
		stavi(self.pravi, cf)
		return
	end
	stavi(self.crni, cf)
	local o = self.obris
	if not o then
		return
	end
	if self.iza then
		-- bela kopija iza modela, uvećana taman toliko da perspektiva ne pojede rub
		local kam = workspace.CurrentCamera
		local od = if kam then cf.Position - kam.CFrame.Position else Vector3.new(0, 0, -9)
		if od.Magnitude > 0.1 then
			stavi(o, CFrame.new(od.Unit * self.dubina) * cf)
		end
	else
		stavi(o, cf)
	end
end

function N.otkrij(self: Model3D, folder: Instance)
	if self.otkriven then
		return
	end
	self.otkriven = true
	self.crni.model:Destroy()
	if self.obris then
		self.obris.model:Destroy()
		self.obris = nil
	end
	self.highlight.FillColor = BELA
	self.highlight.Adornee = self.pravi.model
	self.pravi.model.Parent = folder
end

function N.posle(self: Model3D, t: number, boja: Color3)
	local h = self.highlight
	h.FillTransparency = math.clamp(t / 0.45, 0, 1)
	h.OutlineColor = BELA:Lerp(boja, math.clamp(t / 0.6, 0, 1))
	h.OutlineTransparency = 0.1
end

function N.unisti(self: Model3D)
	self.highlight:Destroy()
	self.pravi.model:Destroy()
	self.crni.model:Destroy()
	if self.obris then
		self.obris.model:Destroy()
		self.obris = nil
	end
end

return table.freeze({ nova = N.nova })
