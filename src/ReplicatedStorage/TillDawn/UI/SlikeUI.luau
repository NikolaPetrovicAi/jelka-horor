--!strict
--[[
	SLIKE UI  (ModuleScript "SlikeUI" u ReplicatedStorage.TillDawn.UI) — klijent

	Slike interfejsa (drvo, gvožđe, mesing, vosak; stil odobren 23.12.). Izvor: izvoz/interfejs, id-jevi u asset_ids.json tamo.
	Slike su bez teksta: tekst crta igra, font Fondamento.

	  SlikeUI.id("grove") -> string                              "" ako slika nije uvezena
	  SlikeUI.jela(roditelj, biom, vrsta, nivo, boja)            jela + krugovi nivoa preko celog roditelja (biom i vrsta kao u profilu)
	  SlikeUI.powerup(id) / SlikeUI.skin(id) -> string
]]

local VRH: { [string]: string } = { Tragac = "Seeker", Cuvar = "Listener", Skin = "Wardrobe" }
local NAJVISE_KRUGOVA = 6 -- nivo 6 i više: 5 krugova

local ID: { [string]: number } = {
	Jela_IstokListener = 0,
	Jela_IstokSeeker = 0,
	Jela_IstokWardrobe = 0,
	Jela_JugListener = 0,
	Jela_JugSeeker = 0,
	Jela_JugWardrobe = 0,
	Jela_SeverListener = 0,
	Jela_SeverSeeker = 0,
	Jela_SeverWardrobe = 0,
	Jela_ZapadListener = 0,
	Jela_ZapadSeeker = 0,
	Jela_ZapadWardrobe = 0,
	Krug_pred_2 = 0,
	Krug_pred_3 = 0,
	Krug_pred_4 = 0,
	Krug_pred_5 = 0,
	Krug_pred_6 = 0,
	Krug_zad_2 = 0,
	Krug_zad_3 = 0,
	Krug_zad_4 = 0,
	Krug_zad_5 = 0,
	Krug_zad_6 = 0,
	Pow_Burrow = 0,
	Pow_CandlelightSense = 0,
	Pow_CrowWatch = 0,
	Pow_DeadAir = 0,
	Pow_DeafeningBell = 0,
	Pow_EchoCrystalSense = 0,
	Pow_EchoPulse = 0,
	Pow_GraspingRoots = 0,
	Pow_GraveWhisper = 0,
	Pow_JingleCurse = 0,
	Pow_LastBreath = 0,
	Pow_LightFeet = 0,
	Pow_ListenClose = 0,
	Pow_LongReach = 0,
	Pow_LostPath = 0,
	Pow_MinersEar = 0,
	Pow_MurderOfCrows = 0,
	Pow_NotMe = 0,
	Pow_OpenEyes = 0,
	Pow_PhantomTwin = 0,
	Pow_PineconeDecoy = 0,
	Pow_QuickFeet = 0,
	Pow_QuietHands = 0,
	Pow_Rush = 0,
	Pow_SawmillSense = 0,
	Pow_Scent = 0,
	Pow_Snare = 0,
	Pow_StarfallSense = 0,
	Skin_BirchBarkPack = 0,
	Skin_BirchListener = 0,
	Skin_ChapelLantern = 0,
	Skin_CrowTracks = 0,
	Skin_CrystalLamp = 0,
	Skin_CrystalListener = 0,
	Skin_FrostbiteListener = 0,
	Skin_GingerbreadListener = 0,
	Skin_HobnailTracks = 0,
	Skin_HollowLogPack = 0,
	Skin_LogCarrierPack = 0,
	Skin_OreCartPack = 0,
	Skin_PineListener = 0,
	Skin_SawdustTracks = 0,
	Skin_SnowGlobeLantern = 0,
	Skin_SnowshoeTracks = 0,
	Skin_StarjarLantern = 0,
	Skin_TinCanLantern = 0,
	d_drvo = 0,
	d_jantar = 0,
	d_zeleno = 0,
	dcabin = 0,
	dgrove = 0,
	fx_crta = 0,
	fx_dim = 0,
	fx_kvacica = 0,
	fx_plamen = 0,
	fx_sjaj = 0,
	grove = 0,
	j_Common = 0,
	j_Epic = 0,
	j_Legendary = 0,
	j_Mythic = 0,
	j_Rare = 0,
	j_Secret = 0,
	j_Uncommon = 0,
	natpis = 0,
	nisa = 0,
	nisa_zlato = 0,
	novac = 0,
	orman = 0,
	panj = 0,
	papir = 0,
	pecat = 0,
	red = 0,
	strelica = 0,
	sv_cas = 0,
	sv_sina = 0,
	sv_telo = 0,
	t_dan = 0,
	t_noc = 0,
	t_sumrak = 0,
	t_zora = 0,
	tab_da = 0,
	tab_ne = 0,
	zaklj = 0,
	znacka = 0,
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

return table.freeze(S)
