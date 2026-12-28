--!strict
--[[
	STRELICA  (ModuleScript "Strelica" u StarterPlayerScripts.TillDawn.Tutorijal)

	Pokazuje igraču gde da ide: iznad cilja skakuće i gleda nadole, a kad cilj nije na ekranu stoji uz ivicu
	i pokazuje na njegovu stranu.

	  Strelica.pokreni()
	  Strelica.cilj(poz: Vector3?)      nil = sakrij
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kartica = require(script.Parent:WaitForChild("Kartica"))
local Stil = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Stil"))

local IVICA = 0.31 -- deo ekrana od sredine do strelice kad cilj nije na ekranu (u sredini je tekst zadatka)
local VRH = 0.36 -- iznad ovog dela visine su sat, uloga i dugme
local BLIZU = 5 -- studova: ovde strelica više ne treba

local M = {}

local cilj: Vector3? = nil

function M.cilj(poz: Vector3?)
	cilj = poz
end

function M.pokreni()
	local gui = Stil.napravi("ScreenGui", {
		Name = "TillDawn_Tutorijal",
		DisplayOrder = 9, -- ispod HUD-a i prozora
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui
	local s = Stil.slika("strelica", { 0, 0, 75, 45 }, gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		ImageColor3 = Stil.BOJE.pare,
		Visible = false,
	})
	RunService.RenderStepped:Connect(function()
		local kam = workspace.CurrentCamera
		local c = cilj
		if not c or not kam or (c - kam.CFrame.Position).Magnitude < BLIZU then
			s.Visible = false
			return
		end
		s.Visible = true
		local f = Stil.faktor()
		s.Size = UDim2.fromOffset(75 * f, 45 * f)
		local e = kam.ViewportSize
		local p, vidi = kam:WorldToViewportPoint(c)
		local skok = math.sin(os.clock() * 5) * 7 * f
		if vidi and p.Y > 0 then
			s.Rotation = 90 -- slika gleda udesno
			local dno = if math.abs(p.X - e.X / 2) < e.X * IVICA then e.Y * Kartica.VISINA - 50 * f else e.Y -- ne preko teksta
			s.Position = UDim2.fromOffset(p.X, math.max(math.min(p.Y - 45 * f, dno), e.Y * VRH) + skok)
			return
		end
		local o = kam.CFrame:PointToObjectSpace(c)
		local smer = Vector2.new(o.X, -o.Y)
		if o.Z > 0 then
			smer = Vector2.new(o.X, math.abs(o.Z)) -- iza leđa: strelica je dole, na strani na koju se brže okreće
		end
		smer = if smer.Magnitude > 0.01 then smer.Unit else Vector2.new(0, 1)
		local r = Vector2.new(e.X * IVICA, e.Y * 0.28)
		s.Rotation = math.deg(math.atan2(smer.Y, smer.X))
		s.Position = UDim2.fromOffset(e.X / 2 + smer.X * (r.X + skok), e.Y / 2 + smer.Y * (r.Y + skok))
	end)
end

return M
