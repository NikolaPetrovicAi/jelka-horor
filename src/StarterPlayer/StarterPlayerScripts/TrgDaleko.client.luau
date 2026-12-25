--!strict
--[[
	TRG DALEKO  (LocalScript u StarterPlayer.StarterPlayerScripts, 25.12.2026)

	Igra uvek krene sa trga, pa runda prebaci igrača daleko u šumu. Roblox delove trga još dugo drži
	učitane i crta ih (oko 480 dodatnih crtanja kad se gleda ka trgu), iako se kroz maglu ne vide.
	Ovde se trg (Mapa.Baza4x4) ne crta dok je kamera dalje od DALEKO studova od centra.
	Samo kod ovog igrača, samo LocalTransparencyModifier: sudari i server ostaju isti.
]]

local DALEKO = 520 -- od ovoliko studova od centra mape trg se ne crta (rundi je ulaz na 500+)
local BLIZU = 470 -- tek ispod ovoga se opet crta (da ne treperi na granici)
local PO_KADRU = 400 -- delova u jednom kadru, da slika ne zastane

local trg = workspace:WaitForChild("Mapa"):WaitForChild("Baza4x4", 60)
if not trg then
	return
end

local sakriven = false

local function postavi(d: Instance)
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = if sakriven then 1 else 0
	end
end

-- delovi koji stignu (streaming) dok je trg sakriven
trg.DescendantAdded:Connect(function(d)
	if sakriven then
		postavi(d)
	end
end)

while true do
	task.wait(0.5)
	local kamera = workspace.CurrentCamera
	if kamera then
		local p = kamera.CFrame.Position
		local r = math.sqrt(p.X * p.X + p.Z * p.Z)
		local treba = if sakriven then r > BLIZU else r > DALEKO
		if treba ~= sakriven then
			sakriven = treba
			for i, d in trg:GetDescendants() do
				postavi(d)
				-- pri povratku na trg sve odmah: tu igrač gleda pravo u njega
				if sakriven and i % PO_KADRU == 0 then
					task.wait()
				end
			end
		end
	end
end
