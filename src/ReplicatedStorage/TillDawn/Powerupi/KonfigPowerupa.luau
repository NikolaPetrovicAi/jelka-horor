--!strict
--[[
	KONFIG POWERUPA  (ModuleScript "KonfigPowerupa" u ReplicatedStorage.TillDawn.Powerupi)

	Spisak 24 powerupa skrivalice (lista v1, Nikola odobrio 20.12.):
	https://claude.ai/artifact/WxWBdNs5eK5VqRuuYwcw5V
	4 bioma × 2 strane × 3 (slab, srednji, jak). id = ključ u profil.powerupi. ime i opis su engleski, igrač ih vidi.
	Ovde je samo SPISAK (za otvaranje jela, ranac i izbor za rundu). Efekte pravi nit za powerupe (talas 3).
]]

export type Powerup = {
	id: string,
	ime: string,
	opis: string,
	strana: string, -- "Tragac" | "Cuvar" (= vrsta jele iz koje ispada)
	biom: string, -- "Sever" | "Istok" | "Jug" | "Zapad"
	retkost: string,
	pasivni: boolean, -- radi celu rundu, troši se na kraju runde
	upotrebe: number, -- pritisaka po komadu (pasivni: runde)
}

local K = {}

-- koliko puta se jedan komad upotrebi, po retkosti
K.UPOTREBE = table.freeze({
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 5,
	Secret = 5,
} :: { [string]: number })

local function p(strana: string, biom: string, retkost: string, id: string, ime: string, pasivni: boolean, opis: string): Powerup
	return {
		id = id,
		ime = ime,
		opis = opis,
		strana = strana,
		biom = biom,
		retkost = retkost,
		pasivni = pasivni,
		upotrebe = K.UPOTREBE[retkost],
	}
end

K.POWERUPI = table.freeze({
	------------------------------------------------------------------ tragač
	p("Tragac", "Sever", "Common", "QuietHands", "Quiet Hands", true, "Pulling out a tree makes no sound."),
	p("Tragac", "Sever", "Rare", "PineconeDecoy", "Pinecone Decoy", false, "Throw a pinecone that fakes your footsteps for 6 seconds."),
	p("Tragac", "Sever", "Legendary", "LostPath", "Lost Path", false, "Vanish to a random spot. Once per round, and you leave a loud crack behind."),
	p("Tragac", "Istok", "Uncommon", "MinersEar", "Miner's Ear", false, "See The Listener through everything for 8 seconds."),
	p("Tragac", "Istok", "Epic", "NotMe", "Not Me", false, "For 8 seconds, your noise seems to come from another player."),
	p("Tragac", "Istok", "Mythic", "DeadAir", "Dead Air", false, "Total silence around you for 10 seconds. Protects your team too."),
	p("Tragac", "Jug", "Common", "QuickFeet", "Quick Feet", false, "Run faster for 5 seconds, as quiet as walking."),
	p("Tragac", "Jug", "Rare", "JingleCurse", "Jingle Curse", false, "The nearest player jingles with every step for 6 seconds."),
	p("Tragac", "Jug", "Legendary", "DeafeningBell", "Deafening Bell", false, "Stuns The Listener nearby for 3 seconds. Everyone hears where you are."),
	p("Tragac", "Zapad", "Uncommon", "LightFeet", "Light Feet", true, "Branches make no sound when you touch them."),
	p("Tragac", "Zapad", "Epic", "GraveWhisper", "Grave Whisper", false, "See every tree around you through the woods for 8 seconds."),
	p("Tragac", "Zapad", "Secret", "LastBreath", "Last Breath", true, "The first time you are grabbed, you slip away. Then you can't run for 10 seconds."),
	------------------------------------------------------------------ čuvar
	p("Cuvar", "Sever", "Common", "LongReach", "Long Reach", false, "Your next grab reaches 50% farther."),
	p("Cuvar", "Sever", "Rare", "CrowWatch", "Crow Watch", false, "Leave a crow behind. It caws when someone walks past."),
	p("Cuvar", "Sever", "Legendary", "OpenEyes", "Open Eyes", false, "See everyone for 5 seconds. Then you can't run for 5 seconds."),
	p("Cuvar", "Istok", "Uncommon", "Snare", "Snare", false, "Set a trap that rattles loudly and slows whoever steps on it."),
	p("Cuvar", "Istok", "Epic", "EchoPulse", "Echo Pulse", false, "Hit the ground and hear everyone nearby who moves, even crouched."),
	p("Cuvar", "Istok", "Mythic", "Burrow", "Burrow", false, "Travel under the ground for 8 seconds, fast and silent. You can't grab down there."),
	p("Cuvar", "Jug", "Common", "Rush", "Rush", false, "Move faster for 5 seconds."),
	p("Cuvar", "Jug", "Rare", "Scent", "Scent", false, "For 8 seconds, see glowing trails where players just walked."),
	p("Cuvar", "Jug", "Legendary", "MurderOfCrows", "Murder of Crows", false, "Six crows circle the woods and caw at anyone who moves."),
	p("Cuvar", "Zapad", "Uncommon", "ListenClose", "Listen Close", true, "Hear crouching players nearby for the whole round."),
	p("Cuvar", "Zapad", "Epic", "GraspingRoots", "Grasping Roots", false, "Three loud, slowing traps spring up around you."),
	p("Cuvar", "Zapad", "Secret", "PhantomTwin", "Phantom Twin", false, "A copy of you hunts the nearest sound for 10 seconds."),
} :: { Powerup })

-- kratko na kartici u kolibi, da se odmah vidi čemu služi (Nikola 1.1.2027); nov powerup mora da dobije red i ovde
K.KRATKO = table.freeze({
	QuietHands = "Pull trees silently",
	PineconeDecoy = "Throw fake footsteps",
	LostPath = "Teleport away",
	MinersEar = "See The Listener",
	NotMe = "Blame another player",
	DeadAir = "Total silence",
	QuickFeet = "Run fast and quiet",
	JingleCurse = "Make a player jingle",
	DeafeningBell = "Stun The Listener",
	LightFeet = "Silent branches",
	GraveWhisper = "See every tree",
	LastBreath = "Escape one grab",
	LongReach = "Longer arms",
	CrowWatch = "Crow alarm",
	OpenEyes = "See everyone",
	Snare = "Set a noisy trap",
	EchoPulse = "Hear who moves",
	Burrow = "Move underground",
	Rush = "Run faster",
	Scent = "See their trails",
	MurderOfCrows = "Six crows watch",
	ListenClose = "Hear sneaking players",
	GraspingRoots = "Set three traps",
	PhantomTwin = "A copy hunts with you",
} :: { [string]: string })

local poId: { [string]: Powerup } = {}
for _, x in K.POWERUPI do
	poId[x.id] = x
end

function K.powerup(id: any): Powerup?
	return if type(id) == "string" then poId[id] else nil
end

return table.freeze(K)
