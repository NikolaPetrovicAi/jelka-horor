--!strict
--[[
	CUVAR BOJA  (ModuleScript, klijent, StarterPlayerScripts.TillDawn.Cuvar)

	Pogled čuvara je crno-beo (ColorCorrection preko cele slike), pa se u trećem licu nisu videle boje skina.
	Filter ne može da preskoči jedan model, ali ne deluje na GUI: zato se kopija čuvarevog modela crta u
	ViewportFrame-u preko celog ekrana, istom kamerom, tačno preko pravog modela. Sve ostalo ostaje sivo.

	Kopija stoji u mestu, a pomera se njena kamera; svaki kadar se prepisuju samo položaji kostiju
	pa animacija ide isto kao na pravom modelu. VAŽNO (provereno u Studiju 23.12.): sve
	kosti su u RootPart-u, a mreže su za njega vezane Motor6D-om. Ako se Motor6D obriše ili se mreže usidre svaka za
	sebe, kopija ostane ukočena i vide se dva modela. Zato je usidren samo deo sa kostima, a Motor6D ostaju.
	Dok pravi model još nema pozu, kopija se ne crta.
	Kad je između kamere i čuvara stablo ili zid, kopija izbledi (inače bi se videla kroz njega).

	Boja.napravi(gui) / Boja.kadar(model?, lik, prikazi, dt) / Boja.ugasi()
]]

local RS = game:GetService("ReplicatedStorage")
local Deljeno = RS:WaitForChild("TillDawn"):WaitForChild("Cuvar")
local K = require(Deljeno:WaitForChild("KonfigCuvara"))

local S = {}

local OSVEZI = 0.12 -- s između provera zaklonjenosti i delova modela

local okvir: ViewportFrame? = nil
local kamera: Camera? = nil
local svet: WorldModel? = nil

local izvor: Model? = nil
local brojDelova = 0
local ref: BasePart? = nil
local kosti: { { a: Bone, b: Bone } } = {}
local trn: Part? = nil -- pomera se svaki kadar: same kosti ne teraju uvek ViewportFrame da se ponovo nacrta
local trnStrana = 1
local akum = 0
local vidljivo, cilj = 0, 0

local zrak = RaycastParams.new()
zrak.FilterType = Enum.RaycastFilterType.Exclude
zrak.RespectCanCollide = true

local function boja(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function ocisti()
	if svet then
		svet:ClearAllChildren()
	end
	table.clear(kosti)
	izvor, ref, brojDelova, trn = nil, nil, 0, nil
end

local function kopiraj(m: Model)
	ocisti()
	local w = svet
	if not w then
		return
	end
	local kopija = m:Clone()
	local stari, novi = m:GetDescendants(), kopija:GetDescendants()
	izvor, brojDelova = m, #stari
	if #stari ~= #novi then
		return -- nešto se ne kopira ili još stiže: ostaje sivi model, probaj kad se broj delova promeni
	end
	local prvi: BasePart? = nil
	for _, d in stari do
		if d:IsA("Bone") then
			local deo = d:FindFirstAncestorWhichIsA("BasePart")
			if deo and deo:IsDescendantOf(m) then
				prvi = deo
				break
			end
		elseif d:IsA("BasePart") and not prvi then
			prvi = d
		end
	end
	if not prvi then
		return
	end
	local brisi: { Instance } = {}
	for i, d in stari do
		local n = novi[i]
		if d:IsA("BasePart") and n:IsA("BasePart") then
			n.Anchored = d == prvi
			n.CanCollide = false
			n.LocalTransparencyModifier = 0
			n.CFrame = prvi.CFrame:ToObjectSpace(d.CFrame)
		elseif d:IsA("Bone") and n:IsA("Bone") then
			table.insert(kosti, { a = d, b = n })
		elseif n:IsA("LuaSourceContainer") or n:IsA("AnimationController") or n.Name == "TD_CuvarZavar" then
			table.insert(brisi, n)
		end
	end
	for _, n in brisi do
		n:Destroy()
	end
	local t = Instance.new("Part")
	t.Anchored = true
	t.Transparency = 1
	t.Size = Vector3.new(0.05, 0.05, 0.05)
	t.Parent = w
	trn = t
	kopija.Parent = w
	ref = prvi
end

local function zaklonjen(lik: Model, model: Model, oko: Vector3): boolean
	local sredina = model:GetBoundingBox().Position
	zrak.FilterDescendantsInstances = { lik }
	local pogodjeno = 0
	for _, y in K.SKIN_BOJA.TACKE do
		if workspace:Raycast(oko, sredina + Vector3.new(0, y, 0) - oko, zrak) then
			pogodjeno += 1
		end
	end
	return pogodjeno * 2 > #K.SKIN_BOJA.TACKE
end

function S.napravi(gui: ScreenGui)
	local B = K.SKIN_BOJA
	local vp = Instance.new("ViewportFrame")
	vp.Name = "SkinUBoji"
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.Size = UDim2.fromScale(1, 1)
	vp.ZIndex = 0 -- ispod talasa zvuka i poruke
	vp.Active = false
	vp.Ambient = boja(B.AMBIJENT)
	vp.LightColor = boja(B.SVETLO)
	vp.ImageTransparency = 1
	vp.Visible = false
	local k = Instance.new("Camera")
	k.Parent = vp
	vp.CurrentCamera = k
	local w = Instance.new("WorldModel")
	w.Parent = vp
	vp.Parent = gui
	okvir, kamera, svet = vp, k, w
end

function S.kadar(model: Instance?, lik: Model, prikazi: boolean, dt: number)
	local vp, k = okvir, kamera
	if not vp or not k then
		return
	end
	if not prikazi or not model or not model:IsA("Model") then
		vp.Visible = false
		vidljivo = 0
		akum = OSVEZI
		return
	end
	local kam = workspace.CurrentCamera
	akum += dt
	if akum >= OSVEZI then
		akum = 0
		if model ~= izvor or #model:GetDescendants() ~= brojDelova then
			kopiraj(model)
		end
		cilj = if ref and not zaklonjen(lik, model, kam.CFrame.Position) then 1 else 0
	end
	local r = ref
	if not r or not r.Parent then
		vp.Visible = false
		return
	end
	local imaPozu = false
	for _, p in kosti do
		local t = p.a.Transform
		if t ~= CFrame.identity then
			imaPozu = true
		end
		p.b.CFrame = p.a.CFrame * t
	end
	if not imaPozu then
		vp.Visible = false
		vidljivo = 0
		return
	end
	vidljivo += math.clamp(cilj - vidljivo, -dt / K.SKIN_BOJA.PRELAZ, dt / K.SKIN_BOJA.PRELAZ)
	vp.ImageTransparency = 1 - vidljivo
	vp.Visible = vidljivo > 0
	if vidljivo <= 0 then
		return
	end
	k.FieldOfView = kam.FieldOfView
	k.CFrame = r.CFrame:ToObjectSpace(kam.CFrame)
	local s = K.SKIN_BOJA.SMER
	vp.LightDirection = r.CFrame:VectorToObjectSpace(Vector3.new(s[1], s[2], s[3]))
	if trn then
		trnStrana = -trnStrana
		trn.CFrame = CFrame.new(0, 0.01 * trnStrana, 0)
	end
end

function S.ugasi()
	if okvir then
		okvir.Visible = false
	end
	vidljivo, cilj = 0, 0
	akum = OSVEZI
	ocisti()
end

return S
