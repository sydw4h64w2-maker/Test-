--!strict
-- Alle Pets. Plan = Körperbau im PetBuilder, Features = optionale Körperteile.
local Rarities = require(script.Parent.Rarities)
local Zones = require(script.Parent.Zones)

export type Pet = {
	Name: string,
	Zone: string,
	Rarity: string,
	Plan: string, -- Quad | Dragon | Bird | Owl | Fish | Golem
	Primary: Color3,
	Secondary: Color3,
	Accent: Color3,
	Features: { [string]: any },
	Income: number, -- $ pro Sekunde, wird unten berechnet
	Order: number,
}

local rgb = Color3.fromRGB
local Pets: { [string]: Pet } = {}
local order = 0

local function add(id: string, name: string, zone: string, rarity: string, plan: string, primary: Color3, secondary: Color3, accent: Color3, features: { [string]: any }?)
	order += 1
	local base = 1
	for _, entry in Zones do
		if entry.Id == zone then
			base = entry.IncomeBase
		end
	end
	Pets[id] = {
		Name = name, Zone = zone, Rarity = rarity, Plan = plan,
		Primary = primary, Secondary = secondary, Accent = accent,
		Features = features or {},
		Income = base * Rarities[rarity].Income,
		Order = order,
	}
end

-- Wiese
add("Bunny", "Häschen", "Meadow", "Common", "Quad", rgb(222, 196, 160), rgb(255, 245, 230), rgb(255, 150, 170), { Ears = "Long", Tail = "Puff" })
add("Fox", "Fuchs", "Meadow", "Uncommon", "Quad", rgb(240, 130, 50), rgb(255, 245, 230), rgb(70, 45, 40), { Ears = "Pointy", Tail = "Bushy" })
add("ForestWolf", "Waldwolf", "Meadow", "Rare", "Quad", rgb(105, 125, 90), rgb(205, 215, 175), rgb(120, 230, 90), { Ears = "Pointy", Tail = "Bushy", Mane = true })
add("MossDeer", "Mooshirsch", "Meadow", "Epic", "Quad", rgb(150, 105, 65), rgb(110, 185, 80), rgb(170, 255, 90), { Ears = "Pointy", Tail = "Puff", Antlers = true, Tall = true, Marks = true })
add("EmeraldDragon", "Smaragddrache", "Meadow", "Legendary", "Dragon", rgb(35, 160, 85), rgb(190, 245, 150), rgb(90, 255, 140))
add("GaiaPhoenix", "Gaia-Phönix", "Meadow", "Mythic", "Bird", rgb(70, 200, 80), rgb(255, 235, 120), rgb(200, 255, 80))
-- Kirschblüten
add("SakuraCat", "Sakura-Katze", "Sakura", "Common", "Quad", rgb(255, 190, 215), rgb(255, 250, 252), rgb(235, 90, 145), { Ears = "Pointy", Tail = "Thin" })
add("Kitsune", "Kitsune", "Sakura", "Uncommon", "Quad", rgb(255, 250, 245), rgb(255, 160, 195), rgb(225, 50, 80), { Ears = "Pointy", Tail = "Multi", Marks = true })
add("Koi", "Koi-Geist", "Sakura", "Rare", "Fish", rgb(255, 250, 245), rgb(250, 95, 60), rgb(255, 170, 200))
add("TempleGolem", "Tempelwächter", "Sakura", "Epic", "Golem", rgb(170, 165, 175), rgb(200, 55, 65), rgb(255, 120, 190))
add("BlossomDragon", "Blütendrache", "Sakura", "Legendary", "Dragon", rgb(250, 130, 180), rgb(255, 235, 245), rgb(255, 80, 160))
add("SakuraPhoenix", "Sakura-Phönix", "Sakura", "Mythic", "Bird", rgb(255, 120, 175), rgb(255, 240, 248), rgb(255, 60, 150))
-- Schnee
add("SnowBunny", "Schneehase", "Snow", "Common", "Quad", rgb(245, 250, 255), rgb(200, 225, 245), rgb(120, 190, 240), { Ears = "Long", Tail = "Puff" })
add("SnowOwl", "Schnee-Eule", "Snow", "Uncommon", "Owl", rgb(245, 248, 255), rgb(185, 205, 225), rgb(255, 200, 70))
add("IceWolf", "Eiswolf", "Snow", "Rare", "Quad", rgb(150, 205, 245), rgb(245, 252, 255), rgb(60, 200, 255), { Ears = "Pointy", Tail = "Bushy", Mane = true, Crystals = true, Marks = true })
add("FrostGolem", "Frostgolem", "Snow", "Epic", "Golem", rgb(150, 210, 245), rgb(245, 252, 255), rgb(40, 190, 255))
add("FrostDragon", "Frostdrache", "Snow", "Legendary", "Dragon", rgb(90, 170, 240), rgb(235, 250, 255), rgb(100, 235, 255))
add("BlizzardPhoenix", "Blizzard-Phönix", "Snow", "Mythic", "Bird", rgb(170, 225, 255), rgb(255, 255, 255), rgb(40, 180, 255))
-- Vulkan
add("AshCat", "Aschekatze", "Volcano", "Common", "Quad", rgb(85, 78, 85), rgb(140, 130, 135), rgb(255, 120, 40), { Ears = "Pointy", Tail = "Thin" })
add("EmberFox", "Glutfuchs", "Volcano", "Uncommon", "Quad", rgb(210, 65, 35), rgb(60, 45, 50), rgb(255, 180, 50), { Ears = "Pointy", Tail = "Bushy", Marks = true })
add("MagmaGolem", "Magmagolem", "Volcano", "Rare", "Golem", rgb(65, 55, 62), rgb(95, 80, 85), rgb(255, 100, 20), { Glow = true })
add("HellHound", "Höllenhund", "Volcano", "Epic", "Quad", rgb(48, 38, 44), rgb(120, 30, 30), rgb(255, 80, 20), { Ears = "Pointy", Tail = "Flame", Mane = true, Horns = true, Marks = true })
add("MagmaDragon", "Magmadrache", "Volcano", "Legendary", "Dragon", rgb(75, 40, 42), rgb(230, 80, 30), rgb(255, 150, 20))
add("InfernoPhoenix", "Inferno-Phönix", "Volcano", "Secret", "Bird", rgb(235, 60, 25), rgb(255, 180, 40), rgb(255, 110, 0))
-- Kristall
add("CrystalBunny", "Kristallhase", "Crystal", "Common", "Quad", rgb(200, 175, 255), rgb(240, 230, 255), rgb(150, 100, 255), { Ears = "Long", Tail = "Puff", Crystals = true })
add("PrismKoi", "Prisma-Koi", "Crystal", "Uncommon", "Fish", rgb(130, 235, 245), rgb(255, 140, 235), rgb(255, 245, 130))
add("AmethystWolf", "Amethystwolf", "Crystal", "Rare", "Quad", rgb(125, 75, 200), rgb(220, 200, 255), rgb(210, 120, 255), { Ears = "Pointy", Tail = "Bushy", Mane = true, Crystals = true, Marks = true })
add("AuroraDeer", "Aurorahirsch", "Crystal", "Epic", "Quad", rgb(60, 90, 160), rgb(170, 240, 230), rgb(90, 255, 190), { Ears = "Pointy", Tail = "Puff", Antlers = true, Tall = true, Marks = true })
add("CrystalDragon", "Kristalldrache", "Crystal", "Legendary", "Dragon", rgb(150, 95, 235), rgb(190, 250, 255), rgb(255, 120, 250))
add("AuroraPhoenix", "Aurora-Phönix", "Crystal", "Secret", "Bird", rgb(50, 215, 180), rgb(170, 110, 255), rgb(100, 255, 170))
-- Kosmos
add("StarCat", "Sternenkatze", "Cosmos", "Common", "Quad", rgb(55, 45, 115), rgb(130, 110, 215), rgb(255, 230, 110), { Ears = "Pointy", Tail = "Thin", Marks = true })
add("NebulaFox", "Nebelfuchs", "Cosmos", "Uncommon", "Quad", rgb(120, 60, 190), rgb(255, 130, 215), rgb(110, 220, 255), { Ears = "Pointy", Tail = "Multi", Marks = true })
add("MoonOwl", "Mondeule", "Cosmos", "Rare", "Owl", rgb(65, 70, 130), rgb(225, 230, 255), rgb(255, 240, 160))
add("GalaxyWolf", "Galaxiewolf", "Cosmos", "Epic", "Quad", rgb(35, 25, 80), rgb(110, 70, 210), rgb(90, 230, 255), { Ears = "Pointy", Tail = "Flame", Mane = true, Crystals = true, Marks = true })
add("SupernovaDragon", "Supernova-Drache", "Cosmos", "Legendary", "Dragon", rgb(60, 30, 120), rgb(255, 120, 200), rgb(255, 215, 80))
add("PrimordialDragon", "Kosmischer Urdrache", "Cosmos", "Secret", "Dragon", rgb(22, 16, 50), rgb(95, 60, 215), rgb(60, 255, 230), { Crown = true })

return Pets
