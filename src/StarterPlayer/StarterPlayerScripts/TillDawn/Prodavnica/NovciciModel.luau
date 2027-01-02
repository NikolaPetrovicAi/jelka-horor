--!strict
--[[
	NOVČIĆI – MODEL  (ModuleScript u StarterPlayerScripts.TillDawn.Prodavnica) — klijent, samo izgled

	3D kesa / bure / kovčeg / jela sa novčićima (oblici: NovciciOblici) koji se njišu u prozoru, a novčići iskaču iz njih.

	  NovciciModel.napravi(roditelj, mere, vrsta 1..4, faza)
]]

local RS = game:GetService("ReplicatedStorage")
local SlikeUI = require(RS:WaitForChild("TillDawn"):WaitForChild("UI"):WaitForChild("SlikeUI"))
local Oblici = require(script.Parent:WaitForChild("NovciciOblici"))
local Efekti = require(script.Parent:WaitForChild("Efekti"))

local M = {}

local VIDNO_POLJE = 24
local LICE = Color3.fromRGB(255, 226, 92) -- svetlije lice novčića

local function deo(o: string, v: Vector3, cf: CFrame, boja: Color3, sija: boolean?, roditelj: Instance)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CastShadow = false
	p.Material = if sija then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Color = boja
	p.Size = v
	p.CFrame = cf
	if o == "Valjak" then
		p.Shape = Enum.PartType.Cylinder
	elseif o == "Lopta" then -- Part lopta ne može da bude spljoštena
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = roditelj
end

function M.napravi(roditelj: GuiObject, mere: { number }, vrsta: number, faza: number)
	local o = Oblici.napravi(vrsta)
	local w, h = mere[3], mere[4]
	local v = Instance.new("ViewportFrame")
	v.Name = "Model"
	v.BackgroundTransparency = 1
	v.Position = UDim2.fromOffset(mere[1], mere[2])
	v.Size = UDim2.fromOffset(w, h)
	v.Ambient = Color3.fromRGB(165, 155, 160)
	v.LightColor = Color3.fromRGB(255, 244, 214)
	v.ZIndex = 4
	for _, d in o.delovi do
		local cf = CFrame.new(d.p[1], d.p[2], d.p[3]) * CFrame.Angles(d.u[1], d.u[2], d.u[3])
		local vel = Vector3.new(d.v[1], d.v[2], d.v[3])
		local boja = Color3.fromRGB(d.b[1], d.b[2], d.b[3])
		if d.o == "Novcic" then
			deo("Valjak", vel, cf, boja, false, v)
			deo("Valjak", Vector3.new(vel.X * 1.2, vel.Y * 0.74, vel.Z * 0.74), cf, LICE, false, v)
		else
			deo(d.o, vel, cf, boja, d.sija, v)
		end
	end
	local kamera = Instance.new("Camera")
	kamera.FieldOfView = VIDNO_POLJE
	kamera.Parent = v
	v.CurrentCamera = kamera
	v.Parent = roditelj

	local tan = math.tan(math.rad(VIDNO_POLJE / 2))
	local sredina = Vector3.new(0, o.visina * 0.44, 0)
	local daljina = math.max(o.visina * 1.12 / 2 / tan, o.sirina * 1.02 / 2 / (tan * w / h)) + o.sirina * 0.3
	Efekti.dodaj(v, function(t)
		local smer = CFrame.Angles(0, math.sin(t * 0.9 + faza * 6) * math.rad(30), 0) * CFrame.Angles(-math.rad(14), 0, 0)
		kamera.CFrame = CFrame.new(sredina) * smer * CFrame.new(0, 0, daljina)
		v.LightDirection = smer:VectorToWorldSpace(Vector3.new(-0.4, -0.8, -0.8))
	end)

	-- novčići iskaču iz modela: skuplji paket, više ih je
	local izvor = Vector2.new(mere[1] + w / 2, mere[2] + h * o.vrh)
	local nasumice = Random.new()
	for i = 1, vrsta + 1 do
		local n = SlikeUI.novcic(roditelj, 5)
		n.AnchorPoint = Vector2.new(0.5, 0.5)
		n.Visible = false
		local od, traje, vx, vy, d = os.clock() + i * 0.45, 1.3, 0, 0, 20
		Efekti.dodaj(v, function(t)
			local u = t - od
			if u > traje then
				od = t + nasumice:NextNumber(0.1, 0.9)
				vx, vy, d = nasumice:NextNumber(-70, 70), nasumice:NextNumber(-150, -95), nasumice:NextNumber(18, 28)
				u = -1
			end
			n.Visible = u >= 0 and vy < 0
			if n.Visible then
				n.Position = UDim2.fromOffset(izvor.X + vx * u, izvor.Y + vy * u + 150 * u * u)
				n.Size = UDim2.fromOffset(d * math.max(0.15, math.abs(math.cos(u * 9 + i))), d)
				n.ImageTransparency = math.clamp((u - traje + 0.35) / 0.35, 0, 1)
			end
		end)
	end
end

return table.freeze(M)
