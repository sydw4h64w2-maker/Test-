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
	Pets: { PetEntry },
}

local rgb = Color3.fromRGB
local Eggs: { [string]: Egg } = {}

-- pets = die 6 Pets der Zone von häufig nach selten
-- top  = 1-zu-X-Chance des seltensten Pets im normalen Ei (im seltenen Ei 10x besser)
local function zoneEggs(order: number, zone: string, name: string, pets: { string }, top: number, hatch: number, colors: { Color3 })
	Eggs[zone .. "Egg"] = {
		Name = name, Zone = zone, Rarity = "Common", HatchTime = hatch,
		Base = colors[1], Pattern = colors[2], Accent = colors[3], Neon = false, Order = order * 2 - 1,
		Pets = {
			{ Id = pets[1], Weight = 65 },
			{ Id = pets[2], Weight = 35 },
			{ Id = pets[3], OneIn = 10 },
			{ Id = pets[4], OneIn = 100 },
			{ Id = pets[5], OneIn = 4_000 },
			{ Id = pets[6], OneIn = top },
		},
	}
	Eggs[zone .. "RareEgg"] = {
		Name = "Gold-" .. name, Zone = zone, Rarity = "Epic", HatchTime = hatch * 3,
		Base = rgb(255, 205, 60), Pattern = colors[1], Accent = colors[3], Neon = true, Order = order * 2,
		Pets = {
			{ Id = pets[2], Weight = 60 },
			{ Id = pets[3], Weight = 40 },
			{ Id = pets[4], OneIn = 12 },
			{ Id = pets[5], OneIn = 400 },
			{ Id = pets[6], OneIn = top / 10 },
		},
	}
end

zoneEggs(1, "Meadow", "Wiesen-Ei", { "Bunny", "Fox", "ForestWolf", "MossDeer", "EmeraldDragon", "GaiaPhoenix" },
	100_000, 8, { rgb(130, 215, 95), rgb(255, 240, 170), rgb(255, 215, 70) })
zoneEggs(2, "Sakura", "Blüten-Ei", { "SakuraCat", "Kitsune", "Koi", "TempleGolem", "BlossomDragon", "SakuraPhoenix" },
	200_000, 15, { rgb(255, 175, 210), rgb(255, 245, 250), rgb(235, 80, 140) })
zoneEggs(3, "Desert", "Wüsten-Ei", { "DesertFox", "Camel", "SandOwl", "Sphinx", "DuneDragon", "SunPhoenix" },
	300_000, 25, { rgb(240, 200, 120), rgb(60, 170, 190), rgb(255, 170, 40) })
zoneEggs(4, "Candy", "Zucker-Ei", { "GummyBunny", "CottonSheep", "CandyUnicorn", "GingerGolem", "CakeDragon", "SugarPhoenix" },
	500_000, 40, { rgb(255, 160, 215), rgb(255, 255, 255), rgb(90, 230, 200) })
zoneEggs(5, "Snow", "Frost-Ei", { "SnowBunny", "SnowOwl", "IceWolf", "FrostGolem", "FrostDragon", "BlizzardPhoenix" },
	800_000, 60, { rgb(190, 230, 255), rgb(255, 255, 255), rgb(70, 190, 255) })
zoneEggs(6, "Reef", "Korallen-Ei", { "Clownfish", "SeaTurtle", "Shark", "CoralGolem", "TideDragon", "OceanPhoenix" },
	1_500_000, 85, { rgb(40, 150, 220), rgb(255, 120, 120), rgb(255, 220, 110) })
zoneEggs(7, "Volcano", "Magma-Ei", { "AshCat", "EmberFox", "MagmaGolem", "HellHound", "MagmaDragon", "InfernoPhoenix" },
	3_000_000, 120, { rgb(70, 50, 55), rgb(255, 90, 30), rgb(255, 170, 40) })
zoneEggs(8, "Mushroom", "Pilz-Ei", { "ShroomBunny", "GlowCat", "SporeOwl", "MycelGolem", "SporeDragon", "SpiritPhoenix" },
	8_000_000, 160, { rgb(120, 60, 180), rgb(255, 245, 255), rgb(70, 255, 200) })
zoneEggs(9, "Crystal", "Kristall-Ei", { "CrystalBunny", "PrismKoi", "AmethystWolf", "AuroraDeer", "CrystalDragon", "AuroraPhoenix" },
	20_000_000, 220, { rgb(165, 110, 255), rgb(120, 240, 255), rgb(255, 130, 240) })
zoneEggs(10, "Cosmos", "Kosmos-Ei", { "StarCat", "NebulaFox", "MoonOwl", "GalaxyWolf", "SupernovaDragon", "PrimordialDragon" },
	100_000_000, 300, { rgb(45, 30, 100), rgb(140, 90, 255), rgb(90, 255, 235) })

return Eggs
