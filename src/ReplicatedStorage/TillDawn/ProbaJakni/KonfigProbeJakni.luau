--!strict
-- KonfigProbeJakni (ModuleScript) — spisak jakni i tela za probu (samo Studio, nije deo igre).
-- Jakne su Accessory u ServerStorage.TillDawn.Skinovi.Jakne sa istim imenom kao "id".

export type Jakna = { id: string, ime: string }
export type Telo = {
	id: string,
	ime: string,
	r6: boolean?,
	delovi: { [string]: number }?, -- svojstva HumanoidDescription-a (Head, Torso, LeftArm...)
	razmera: { [string]: number }?, -- HeightScale, WidthScale, ...
}

local M = {}

M.JAKNE = {
	{ id = "RangerCoat", ime = "Ranger Coat" },
	{ id = "ForemansCoat", ime = "Foreman's Coat" },
	{ id = "FlannelJacket", ime = "Flannel Jacket" },
	{ id = "GravekeeperCoat", ime = "Gravekeeper Coat" },
} :: { Jakna }

-- "Avatar" = pravi avatar igrača. Ostala tela menjaju samo oblik tela.
M.TELA = {
	{ id = "Avatar", ime = "My avatar" },
	{ id = "Blocky", ime = "Blocky", delovi = {}, razmera = { HeightScale = 1, WidthScale = 1, DepthScale = 1, HeadScale = 1, BodyTypeScale = 0, ProportionScale = 0 } },
	-- Roblox paketi: City Life Woman (337), Oliver (573), Denny (722)
	{ id = "Slim", ime = "Slim", delovi = { Head = 15093243863, Torso = 2492674027, LeftArm = 2492667589, RightArm = 2492669375, LeftLeg = 2492671662, RightLeg = 2492670347 }, razmera = { HeightScale = 1, WidthScale = 1, DepthScale = 1, HeadScale = 1, BodyTypeScale = 1, ProportionScale = 1 } },
	{ id = "Wide", ime = "Wide", delovi = { Head = 12778883791, Torso = 3963871432, LeftArm = 3963861732, RightArm = 3963867514, LeftLeg = 3963864909, RightLeg = 3963869770 }, razmera = { HeightScale = 1, WidthScale = 1, DepthScale = 1, HeadScale = 1, BodyTypeScale = 1, ProportionScale = 0 } },
	{ id = "Tall", ime = "Tall", delovi = { Head = 128985581083096, Torso = 6445268819, LeftArm = 6445260402, RightArm = 6445263379, LeftLeg = 6445262286, RightLeg = 6445265102 }, razmera = { HeightScale = 1, WidthScale = 1, DepthScale = 1, HeadScale = 1, BodyTypeScale = 1, ProportionScale = 0 } },
	{ id = "R6", ime = "R6", r6 = true, delovi = {} },
} :: { Telo }

return M
