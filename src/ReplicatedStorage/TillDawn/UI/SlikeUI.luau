--!strict
--[[
	SLIKE UI  (ModuleScript "SlikeUI" u ReplicatedStorage.TillDawn.UI) — klijent

	Slike interfejsa (drvo, gvožđe, mesing, vosak; stil odobren 23.12.). Izvor: izvoz/interfejs, id-jevi u asset_ids.json tamo.
	Slike su bez teksta: tekst crta igra, font Fondamento.

	  SlikeUI.id("grove") -> string                              "" ako slika nije uvezena
	  SlikeUI.jela(roditelj, biom, vrsta, nivo, boja)            jela + krugovi nivoa preko celog roditelja (biom i vrsta kao u profilu)
	  SlikeUI.pripremi()                                         učitaj ramove i dugmad unapred, da se prozor otvori ceo
	  SlikeUI.powerup(id) / SlikeUI.skin(id) -> string
]]

local ContentProvider = game:GetService("ContentProvider")

local VRH: { [string]: string } = { Tragac = "Seeker", Cuvar = "Listener", Skin = "Wardrobe" }
local NAJVISE_KRUGOVA = 6 -- nivo 6 i više: 5 krugova

local ID: { [string]: number } = {
	Ekran_Hide = 117411713554210,
	Ekran_Listener = 92972493336068,
	Ekran_Zora = 106438584288949,
	Glas_Istok = 125695659866186,
	Glas_Jug = 95471404502199,
	Glas_Sever = 135356519973829,
	Glas_Zapad = 102550352820321,
	Jela_IstokListener = 92801416503694,
	Jela_IstokSeeker = 133460679877718,
	Jela_IstokWardrobe = 92642718192752,
	Jela_JugListener = 137990254654668,
	Jela_JugSeeker = 104254323431566,
	Jela_JugWardrobe = 83386610797217,
	Jela_SeverListener = 134417880043548,
	Jela_SeverSeeker = 96260785806339,
	Jela_SeverWardrobe = 125387461233184,
	Jela_ZapadListener = 83492665478746,
	Jela_ZapadSeeker = 113593134104677,
	Jela_ZapadWardrobe = 74606800274504,
	Krug_pred_2 = 71890050589346,
	Krug_pred_3 = 70891136538027,
	Krug_pred_4 = 119199015318519,
	Krug_pred_5 = 80825956913661,
	Krug_pred_6 = 132287354100339,
	Krug_zad_2 = 109205727273651,
	Krug_zad_3 = 102239415939170,
	Krug_zad_4 = 104272116906651,
	Krug_zad_5 = 138593246966694,
	Krug_zad_6 = 105474477566747,
	Pow_Burrow = 73073132073034,
	Pow_CandlelightSense = 121245669654750,
	Pow_CrowWatch = 99843932368607,
	Pow_DeadAir = 90169373060564,
	Pow_DeafeningBell = 134457716760620,
	Pow_EchoCrystalSense = 120113495770418,
	Pow_EchoPulse = 122656261266060,
	Pow_GraspingRoots = 98370155180162,
	Pow_GraveWhisper = 81690997689905,
	Pow_JingleCurse = 125970011546937,
	Pow_LastBreath = 74140768739286,
	Pow_LightFeet = 90194240917387,
	Pow_ListenClose = 126149774001671,
	Pow_LongReach = 75505774138862,
	Pow_LostPath = 106815683108791,
	Pow_MinersEar = 104220930258581,
	Pow_MurderOfCrows = 84144891434506,
	Pow_NotMe = 125810504790329,
	Pow_OpenEyes = 140046524361768,
	Pow_PhantomTwin = 85682232277781,
	Pow_PineconeDecoy = 79758848912215,
	Pow_QuickFeet = 120865328906039,
	Pow_QuietHands = 79250806441368,
	Pow_Rush = 110185567748781,
	Pow_SawmillSense = 114446612225281,
	Pow_Scent = 138000711810055,
	Pow_Snare = 124194899807449,
	Pow_StarfallSense = 90536700565529,
	Skin_BirchBarkPack = 109500245240731,
	Skin_BirchListener = 109860716060004,
	Skin_ChapelLantern = 112278338725719,
	Skin_CrowTracks = 131093774168023,
	Skin_CrystalLamp = 138444076079781,
	Skin_CrystalListener = 138494188798648,
	Skin_FrostbiteListener = 135140818523026,
	Skin_GingerbreadListener = 90843428217363,
	Skin_HobnailTracks = 79588151678073,
	Skin_HollowLogPack = 88929230876098,
	Skin_LogCarrierPack = 117276667787887,
	Skin_OreCartPack = 95797851002125,
	Skin_PineListener = 125499112605077,
	Skin_SawdustTracks = 96147119595503,
	Skin_SnowGlobeLantern = 84488129064952,
	Skin_SnowshoeTracks = 81962651126469,
	Mapa_Sever = 125695481020768,
	Mapa_Istok = 88130720092168,
	Mapa_Jug = 131184881998103,
	Mapa_Zapad = 114211325620378,
	Skin_StarjarLantern = 109222780312482,
	Skin_TinCanLantern = 77202739093661,
	d_drvo = 99614189251785,
	d_jantar = 85615661615106,
	d_zeleno = 74112456020057,
	dcabin = 74006352869610,
	dgrove = 77310691543607,
	fx_crta = 72394030314136,
	fx_dim = 119705909686902,
	fx_kvacica = 108317937500926,
	fx_plamen = 138297226402137,
	fx_sjaj = 133582656218707,
	gl_cip = 93725402306217,
	gl_ram = 75925526953298,
	gl_ram_zlato = 133452017914936,
	gl_red = 123599020190666,
	gl_tabla = 94214639846591,
	grove = 107252412231430,
	j_Common = 102677879203542,
	j_Epic = 123775212229570,
	j_Legendary = 83692399467437,
	j_Mythic = 125803084399887,
	j_Rare = 111810532987813,
	j_Secret = 127065942311737,
	j_Uncommon = 117582422767861,
	mesec_faze = 110439878698269, -- 4x4 po 256: 0-14 faze meseca, 15 sunce (tajmer iznad jele)
	natpis = 81567747662181,
	nisa = 107079481218950,
	nisa_zlato = 136633159052001,
	novac = 96772906574359,
	orman = 81920190160023,
	panj = 107770691637313,
	papir = 135337767320961,
	pecat = 87578794661529,
	pl_crvena = 130242729703348,
	pl_dugme = 83792608338574,
	pl_koza = 107003318459276,
	pl_papir = 94190619665080,
	pl_plava = 121174482904653,
	pl_tabla = 132038560311388,
	pl_tamna = 130278967127206,
	pl_zelena = 103893002864972,
	pl_zlatna = 140187648187684,
	red = 90732603038955,
	strelica = 123345424726943,
	sv_cas = 133550857203101,
	sv_sina = 121320208640782,
	sv_telo = 82489302211618,
	t_dan = 90725456064640,
	t_noc = 123218451782085,
	t_sumrak = 135511496459478,
	t_zora = 126852275530785,
	tab_da = 110884109026609,
	tab_ne = 119561052721577,
	zaklj = 81193326574095,
	znacka = 73988552165626,
}

local S = {}

function S.id(ime: string): string
	local id = ID[ime]
	if id == nil or id == 0 then
		return ""
	end
	return "rbxassetid://" .. string.format("%d", id)
end

function S.powerup(id: string): string
	return S.id("Pow_" .. id)
end

function S.skin(id: string): string
	return S.id("Skin_" .. id)
end

function S.pripremi()
	local slike: { string } = {}
	for ime in ID do
		if string.sub(ime, 1, 4) ~= "Pow_" and string.sub(ime, 1, 5) ~= "Skin_" and string.sub(ime, 1, 6) ~= "Ekran_" then
			table.insert(slike, S.id(ime))
		end
	end
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, slike :: any)
	end)
end

function S.jela(roditelj: GuiObject, biom: string, vrsta: string, nivo: number, boja: Color3)
	local function sloj(ime: string, red: number, b: Color3?)
		local i = Instance.new("ImageLabel")
		i.Name = ime
		i.BackgroundTransparency = 1
		i.Size = UDim2.fromScale(1, 1)
		i.ScaleType = Enum.ScaleType.Fit
		i.Image = S.id(ime)
		i.ZIndex = red
		if b then
			i.ImageColor3 = b
		end
		i.Parent = roditelj
	end
	local krug = math.min(nivo, NAJVISE_KRUGOVA)
	if krug >= 2 then
		sloj("Krug_zad_" .. krug, 1, boja)
	end
	sloj("Jela_" .. biom .. (VRH[vrsta] or "Seeker"), 2)
	if krug >= 2 then
		sloj("Krug_pred_" .. krug, 3, boja)
	end
end

-- Samo novčić sa slike "novac" (tabla sa ploštom 500x200), isečen u krug. Popuni roditelja.
function S.novcic(roditelj: Instance, red: number?): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = "novcic"
	i.BackgroundTransparency = 1
	i.Size = UDim2.fromScale(1, 1)
	i.Image = S.id("novac")
	i.ImageRectOffset = Vector2.new(13, 16)
	i.ImageRectSize = Vector2.new(167, 167)
	i.ZIndex = red or 1
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(0.5, 0)
	u.Parent = i
	i.Parent = roditelj
	return i
end

return table.freeze(S)
