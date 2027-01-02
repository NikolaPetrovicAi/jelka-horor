--!strict
--[[
	KONFIG SKINOVA  (ModuleScript "KonfigSkinova" u ReplicatedStorage.TillDawn.Skinovi)

	Spisak svih skinova skrivalice (dokument skinova, odobren 21.12., jakne izbačene 22.12.):
	4 kompleta po biomu × 5 (Otisci, Ranac, Fenjer, Listener čulo, Listener telo) + 2 posebna (komplet "Secret") = 22.
	Retkost ne zavisi od kompleta: Pine Listener je Secret, Gingerbread Listener je Mythic (Nikola 2.1.2027).
	id = ključ u profilu (profil.skinovi.posedovani[id]) i ime modela u Studiju.
	slot = KonfigProfila.SKIN_SLOTOVI. ime = engleski, igrač ga vidi.
	Skinovi se kupuju novčićima (Nikola 1.1.2027): cena zavisi samo od retkosti. Iz jela ne ispadaju.
	  K.cena(skin) -> number?    nil = još nije na prodaju
]]

export type Skin = {
	id: string,
	ime: string,
	slot: string,
	retkost: string, -- "Common" | "Uncommon" | "Rare" | "Legendary" | "Mythic" | "Secret"
	komplet: string, -- "Sever" | "Istok" | "Jug" | "Zapad" | "Secret"
	model: boolean, -- true = 3D model (fenjer, ranac, telo); false = otisci/efekat (prikaz posebno)
}

export type Komplet = {
	id: string,
	ime: string, -- ime kompleta u igri
	biom: string, -- ime bioma u igri
}

local K = {}

K.RETKOSTI = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" })

-- boje retkosti (predlog otvaranja jele 20.12.): siva, zelena, plava, ljubičasta, zlatna, crvena, crna
K.BOJA_RETKOSTI = table.freeze({
	Common = Color3.fromRGB(170, 172, 178),
	Uncommon = Color3.fromRGB(90, 190, 95),
	Rare = Color3.fromRGB(70, 140, 235),
	Epic = Color3.fromRGB(165, 90, 230),
	Legendary = Color3.fromRGB(240, 185, 50),
	Mythic = Color3.fromRGB(225, 60, 60),
	Secret = Color3.fromRGB(20, 20, 24),
} :: { [string]: Color3 })

-- novčića; dobra noć daje oko 50
K.CENA = table.freeze({
	Common = 50,
	Uncommon = 150,
	Rare = 300,
	Legendary = 800,
	Mythic = 1500,
	Secret = 2500,
} :: { [string]: number })
-- Listener Sense se još nigde ne crta (Skinovi.server), pa ne sme da se naplati. Kad proradi: obriši red.
K.NIJE_NA_PRODAJU = table.freeze({ ListenerCulo = true } :: { [string]: boolean })

K.IME_SLOTA = table.freeze({
	Otisci = "Footprints",
	Ranac = "Backpack",
	Fenjer = "Lantern",
	ListenerCulo = "Listener Sense",
	ListenerTelo = "Listener Skin",
} :: { [string]: string })

K.KOMPLETI = table.freeze({
	table.freeze({ id = "Sever", ime = "Starlit Pines", biom = "Blackwood" }),
	table.freeze({ id = "Istok", ime = "Deep Coal", biom = "The Old Mine" }),
	table.freeze({ id = "Jug", ime = "Frozen Sawmill", biom = "Abandoned Logging Camp" }),
	table.freeze({ id = "Zapad", ime = "Mourning Birch", biom = "Dead Birch Woods" }),
	table.freeze({ id = "Secret", ime = "Secret", biom = "Any biome" }),
} :: { Komplet })

local function s(id: string, ime: string, slot: string, retkost: string, komplet: string): Skin
	return {
		id = id,
		ime = ime,
		slot = slot,
		retkost = retkost,
		komplet = komplet,
		model = slot == "Ranac" or slot == "Fenjer" or slot == "ListenerTelo",
	}
end

K.SKINOVI = table.freeze({
	s("SnowshoeTracks", "Snowshoe Tracks", "Otisci", "Common", "Sever"),
	s("HollowLogPack", "Hollow Log Pack", "Ranac", "Uncommon", "Sever"),
	s("StarjarLantern", "Starjar Lantern", "Fenjer", "Rare", "Sever"),
	s("StarfallSense", "Starfall Sense", "ListenerCulo", "Legendary", "Sever"),
	s("PineListener", "Pine Listener", "ListenerTelo", "Secret", "Sever"),

	s("HobnailTracks", "Hobnail Tracks", "Otisci", "Common", "Istok"),
	s("OreCartPack", "Ore Cart Pack", "Ranac", "Uncommon", "Istok"),
	s("CrystalLamp", "Crystal Lamp", "Fenjer", "Rare", "Istok"),
	s("EchoCrystalSense", "Echo Crystal Sense", "ListenerCulo", "Legendary", "Istok"),
	s("CrystalListener", "Crystal Listener", "ListenerTelo", "Mythic", "Istok"),

	s("SawdustTracks", "Sawdust Tracks", "Otisci", "Common", "Jug"),
	s("LogCarrierPack", "Log Carrier Pack", "Ranac", "Uncommon", "Jug"),
	s("TinCanLantern", "Tin Can Lantern", "Fenjer", "Rare", "Jug"),
	s("SawmillSense", "Sawmill Sense", "ListenerCulo", "Legendary", "Jug"),
	s("FrostbiteListener", "Frostbite Listener", "ListenerTelo", "Mythic", "Jug"),

	s("CrowTracks", "Crow Tracks", "Otisci", "Common", "Zapad"),
	s("BirchBarkPack", "Birch Bark Pack", "Ranac", "Uncommon", "Zapad"),
	s("ChapelLantern", "Chapel Lantern", "Fenjer", "Rare", "Zapad"),
	s("CandlelightSense", "Candlelight Sense", "ListenerCulo", "Legendary", "Zapad"),
	s("BirchListener", "Birch Listener", "ListenerTelo", "Mythic", "Zapad"),

	s("GingerbreadListener", "Gingerbread Listener", "ListenerTelo", "Mythic", "Secret"),
	s("SnowGlobeLantern", "Snow Globe Lantern", "Fenjer", "Secret", "Secret"),
} :: { Skin })

local poId: { [string]: Skin } = {}
for _, skin in K.SKINOVI do
	poId[skin.id] = skin
end

function K.skin(id: any): Skin?
	return if type(id) == "string" then poId[id] else nil
end

function K.cena(skin: Skin): number?
	return if K.NIJE_NA_PRODAJU[skin.slot] then nil else K.CENA[skin.retkost]
end

return table.freeze(K)
