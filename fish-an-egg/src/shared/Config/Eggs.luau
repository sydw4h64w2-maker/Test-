--!strict
-- Eier und ihre Schlupf-Tabellen.
-- OneIn = feste Chance "1 zu X"; Weight = teilt sich den verbleibenden Rest auf.
export type PetEntry = { Id: string, OneIn: number?, Weight: number? }
export type Egg = {
	Name: string,
	Zone: string,
	Rarity: string,
	HatchTime: number, -- Sekunden
	Base: Color3,
	Pattern: Color3,
	Accent: Color3,
	Neon: boolean,
	Order: number,
	Shop: boolean?, -- nur für Robux im Shop, nie im See oder am Markt
	Pets: { PetEntry },
}

local rgb = Color3.fromRGB
local Eggs: { [string]: Egg } = {}

-- pets = die 6 Pets der Zone von häufig nach selten
-- top  = 1-zu-X-Chance des seltensten Pets im normalen Ei (im goldenen Ei 20x besser)
local function zoneEggs(order: number, zone: string, name: string, pets: { string }, top: number, hatch: number, colors: { Color3 })
	Eggs[zone .. "Egg"] = {
		Name = name, Zone = zone, Rarity = "Common", HatchTime = hatch,
		Base = colors[1], Pattern = colors[2], Accent = colors[3], Neon = false, Order = order * 2 - 1,
		Pets = {
			{ Id = pets[1], Weight = 1 },
			{ Id = pets[2], OneIn = 12 },
			{ Id = pets[3], OneIn = 150 },
			{ Id = pets[4], OneIn = 3_000 },
			{ Id = pets[5], OneIn = 100_000 },
			{ Id = pets[6], OneIn = top },
		},
	}
	Eggs[zone .. "RareEgg"] = {
		Name = "Gold-" .. name, Zone = zone, Rarity = "Epic", HatchTime = hatch * 3,
		Base = rgb(255, 205, 60), Pattern = colors[1], Accent = colors[3], Neon = true, Order = order * 2,
		Pets = {
			{ Id = pets[2], Weight = 1 },
			{ Id = pets[3], OneIn = 12 },
			{ Id = pets[4], OneIn = 250 },
			{ Id = pets[5], OneIn = 8_000 },
			{ Id = pets[6], OneIn = top / 20 },
		},
	}
end

zoneEggs(1, "Meadow", "Wiesen-Ei", { "Bunny", "Fox", "StagBeetle", "MossDeer", "Treant", "GaiaButterfly" },
	2_000_000, 8, { rgb(130, 215, 95), rgb(255, 240, 170), rgb(255, 215, 70) })
zoneEggs(2, "Sakura", "Blüten-Ei", { "LuckyCat", "Kitsune", "Koi", "TempleKeeper", "BlossomDragon", "CelestialCrane" },
	4_000_000, 15, { rgb(255, 175, 210), rgb(255, 245, 250), rgb(235, 80, 140) })
zoneEggs(3, "Desert", "Wüsten-Ei", { "Meerkat", "Camel", "Scorpion", "Sphinx", "JackalGuardian", "SunPhoenix" },
	8_000_000, 25, { rgb(240, 200, 120), rgb(60, 170, 190), rgb(255, 170, 40) })
zoneEggs(4, "Candy", "Zucker-Ei", { "GummyBear", "CottonSheep", "LollySnail", "GingerMan", "CandyUnicorn", "CakeKing" },
	15_000_000, 40, { rgb(255, 160, 215), rgb(255, 255, 255), rgb(90, 230, 200) })
zoneEggs(5, "Snow", "Frost-Ei", { "Penguin", "SnowOwl", "IceWolf", "Yeti", "Mammoth", "FrostGriffin" },
	30_000_000, 60, { rgb(190, 230, 255), rgb(255, 255, 255), rgb(70, 190, 255) })
zoneEggs(6, "Reef", "Korallen-Ei", { "Crab", "SeaTurtle", "HammerShark", "Jellyfish", "Kraken", "Leviathan" },
	60_000_000, 85, { rgb(40, 150, 220), rgb(255, 120, 120), rgb(255, 220, 110) })
zoneEggs(7, "Volcano", "Magma-Ei", { "Salamander", "EmberBoar", "MagmaGolem", "Cerberus", "MagmaDragon", "InfernoLord" },
	120_000_000, 120, { rgb(70, 50, 55), rgb(255, 90, 30), rgb(255, 170, 40) })
zoneEggs(8, "Mushroom", "Pilz-Ei", { "Shroomling", "GlowFrog", "CapSpider", "SporeWitch", "MyceliumChameleon", "ForestSpirit" },
	250_000_000, 160, { rgb(120, 60, 180), rgb(255, 245, 255), rgb(70, 255, 200) })
zoneEggs(9, "Crystal", "Kristall-Ei", { "GemHedgehog", "PrismHummingbird", "AmethystRam", "AuroraManta", "CrystalKnight", "DiamondRex" },
	500_000_000, 220, { rgb(165, 110, 255), rgb(120, 240, 255), rgb(255, 130, 240) })
zoneEggs(10, "Cosmos", "Kosmos-Ei", { "Alien", "AstroMonkey", "StarRobot", "GalaxyWhale", "NovaLion", "VoidColossus" },
	1_000_000_000, 300, { rgb(45, 30, 100), rgb(140, 90, 255), rgb(90, 255, 235) })
-- Sonder-Ei aus dem Shop. Gekaufte Zufallsware: Der Shop muss die Chancen anzeigen (macht er automatisch).
Eggs.PirateEgg = {
	Name = "Piraten-Ei", Zone = "Pirate", Rarity = "Legendary", HatchTime = 60, Shop = true,
	Base = rgb(255, 230, 160), Pattern = rgb(224, 46, 58), Accent = rgb(255, 196, 40), Neon = false, Order = 21,
	Pets = {
		{ Id = "PirateParrot", Weight = 1 },
		{ Id = "ChestMimic", OneIn = 10 },
		{ Id = "CannonBeast", OneIn = 40 },
		{ Id = "GhostCaptain", OneIn = 250 },
		{ Id = "CursedShip", OneIn = 2_500 },
	},
}
Eggs.LuckyEgg = {
	Name = "Glücks-Ei", Zone = "Lucky", Rarity = "Mythic", HatchTime = 90, Shop = true,
	Base = rgb(126, 92, 236), Pattern = rgb(60, 206, 92), Accent = rgb(255, 206, 60), Neon = false, Order = 22,
	Pets = {
		{ Id = "LuckyBug", Weight = 1 },
		{ Id = "CoinPig", OneIn = 10 },
		{ Id = "PotImp", OneIn = 50 },
		{ Id = "RainbowPeacock", OneIn = 400 },
		{ Id = "WishGenie", OneIn = 5_000 },
	},
}

return Eggs
