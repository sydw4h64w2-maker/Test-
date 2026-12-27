--!strict
-- Wie sich die Pets im Gehege bewegen.
-- Speed = Studs pro Sekunde, Lift = Schwebehöhe, Hop = Sprunghöhe, Sway = Wackeln in Grad, Steps = Schritttempo
export type Gait = { Speed: number, Lift: number, Hop: number, Sway: number, Steps: number, Sideways: boolean? }

local Gaits: { [string]: Gait } = {
	Walk = { Speed = 6, Lift = 0, Hop = 0.18, Sway = 2, Steps = 9 },
	Run = { Speed = 9, Lift = 0, Hop = 0.45, Sway = 2, Steps = 13 },
	Stomp = { Speed = 4, Lift = 0, Hop = 0.3, Sway = 6, Steps = 6 },
	Waddle = { Speed = 4.5, Lift = 0, Hop = 0.2, Sway = 11, Steps = 9 },
	Hop = { Speed = 6.5, Lift = 0, Hop = 1.7, Sway = 0, Steps = 7 },
	Crawl = { Speed = 6.5, Lift = 0, Hop = 0.06, Sway = 1, Steps = 18 },
	Sideways = { Speed = 6, Lift = 0, Hop = 0.12, Sway = 3, Steps = 18, Sideways = true },
	Slide = { Speed = 3.6, Lift = 0, Hop = 0, Sway = 3, Steps = 4 },
	Fly = { Speed = 8, Lift = 1.6, Hop = 0, Sway = 5, Steps = 4 },
	Float = { Speed = 5, Lift = 0.9, Hop = 0, Sway = 4, Steps = 2.4 },
}

local Pets: { [string]: string } = {
	Bunny = "Hop", Fox = "Run", StagBeetle = "Crawl", MossDeer = "Run", Treant = "Stomp", GaiaButterfly = "Fly",
	LuckyCat = "Hop", Kitsune = "Hop", Koi = "Float", TempleKeeper = "Stomp", BlossomDragon = "Walk", CelestialCrane = "Walk",
	Meerkat = "Hop", Camel = "Walk", Scorpion = "Crawl", Sphinx = "Float", JackalGuardian = "Walk", SunPhoenix = "Fly",
	GummyBear = "Waddle", CottonSheep = "Hop", LollySnail = "Slide", GingerMan = "Run", CandyUnicorn = "Run", CakeKing = "Waddle",
	Penguin = "Waddle", SnowOwl = "Fly", IceWolf = "Run", Yeti = "Stomp", Mammoth = "Stomp", FrostGriffin = "Walk",
	Crab = "Sideways", SeaTurtle = "Float", HammerShark = "Float", Jellyfish = "Float", Kraken = "Slide", Leviathan = "Slide",
	Salamander = "Crawl", EmberBoar = "Run", MagmaGolem = "Stomp", Cerberus = "Run", MagmaDragon = "Walk", InfernoLord = "Fly",
	Shroomling = "Waddle", GlowFrog = "Hop", CapSpider = "Crawl", SporeWitch = "Fly", MyceliumChameleon = "Walk", ForestSpirit = "Float",
	GemHedgehog = "Waddle", PrismHummingbird = "Fly", AmethystRam = "Walk", AuroraManta = "Fly", CrystalKnight = "Walk", DiamondRex = "Stomp",
	Alien = "Float", AstroMonkey = "Waddle", StarRobot = "Slide", GalaxyWhale = "Float", NovaLion = "Hop", VoidColossus = "Float",
	AbyssLantern = "Float", CarpPrince = "Waddle", SpikeBomb = "Hop",
	PirateParrot = "Waddle", ChestMimic = "Hop", CannonBeast = "Slide", GhostCaptain = "Float", CursedShip = "Float",
	LuckyBug = "Crawl", CoinPig = "Waddle", PotImp = "Hop", RainbowPeacock = "Walk", WishGenie = "Float",
}

return { Gaits = Gaits, Pets = Pets }
