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
	{ id = "R6", ime = "R6", r6 = true, delovi = {} },
} :: { Telo }

return M
