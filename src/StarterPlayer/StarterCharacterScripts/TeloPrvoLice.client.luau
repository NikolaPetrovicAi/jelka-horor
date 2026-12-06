-- TeloPrvoLice (LocalScript) -> StarterPlayer.StarterCharacterScripts
-- U prvom licu Roblox sakrije celo telo. Ovo ga vraća (bez glave i kapa/kose),
-- pa kad igrač pogleda dole vidi svoje telo, noge i ruke kako hodaju.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lik = script.Parent
local humanoid = lik:WaitForChild("Humanoid") :: Humanoid
local glava = lik:WaitForChild("Head") :: BasePart
local P = require(ReplicatedStorage:WaitForChild("Telo"):WaitForChild("TeloPodesavanja"))
local kamera = workspace.CurrentCamera

local delovi: {[BasePart]: boolean} = {} -- deo -> true ako ostaje sakriven (glava, kapa, kosa)

local function naGlavi(deo: BasePart): boolean
	if deo == glava or P.PRVO_LICE_SAKRIJ[deo.Name] then return true end
	if deo:FindFirstAncestorOfClass("Accessory") then
		for _, w in deo:GetChildren() do
			if (w:IsA("Weld") or w:IsA("WeldConstraint"))
				and ((w :: any).Part0 == glava or (w :: any).Part1 == glava) then
				return true
			end
			if w:IsA("RigidConstraint") then -- novi avatari: dodatak vezan preko Attachment-a
				local a0, a1 = (w :: any).Attachment0, (w :: any).Attachment1
				if (a0 and a0.Parent == glava) or (a1 and a1.Parent == glava) then
					return true
				end
			end
		end
		local acc = deo:FindFirstAncestorOfClass("Accessory") :: Accessory
		local t = acc.AccessoryType
		return t == Enum.AccessoryType.Hat or t == Enum.AccessoryType.Hair
			or t == Enum.AccessoryType.Face or t == Enum.AccessoryType.Eyebrow
			or t == Enum.AccessoryType.Eyelash
	end
	return false
end

local function dodaj(d: Instance)
	if d:IsA("BasePart") then
		task.defer(function() -- zavari dodatak se pojavi frejm kasnije
			if d.Parent then delovi[d] = naGlavi(d) end
		end)
	end
end
for _, d in lik:GetDescendants() do dodaj(d) end
lik.DescendantAdded:Connect(dodaj)
lik.DescendantRemoving:Connect(function(d) delovi[d :: any] = nil end)

local poslednjiPomak: Vector3? = nil
RunService:BindToRenderStep("TeloPrvoLice", Enum.RenderPriority.Camera.Value + 1, function()
	local prvo = (kamera.CFrame.Position - glava.Position).Magnitude < P.PRVO_LICE_PRAG
	-- nit kretanja sabira ovaj atribut u Humanoid.CameraOffset; prati i klizač iz Tuning panela
	local pomak = prvo and P.PRVO_LICE_POMAK or Vector3.zero
	if pomak ~= poslednjiPomak then
		poslednjiPomak = pomak
		humanoid:SetAttribute("OsnovniCameraOffset", pomak)
	end
	if not prvo then return end -- u trećem licu Roblox sam radi providnost pri zumu
	for deo, sakrij in delovi do
		deo.LocalTransparencyModifier = sakrij and 1 or 0
	end
end)

script.Destroying:Connect(function() RunService:UnbindFromRenderStep("TeloPrvoLice") end)
