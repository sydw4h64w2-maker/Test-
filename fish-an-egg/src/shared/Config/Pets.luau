--!strict
-- Alle Pets. Das Aussehen baut Builders/Pets/<Welt>.luau, dort gibt es je Id eine eigene Funktion.
local Extra = require(script.Parent.Extra)
local Rarities = require(script.Parent.Rarities)
local Zones = require(script.Parent.Zones)

export type Pet = {
	Name: string,
	Zone: string,
	Rarity: string,
	Primary: Color3,
	Secondary: Color3,
	Accent: Color3,
	Income: number, -- $ pro Sekunde, wird unten berechnet
	Order: number,
}

local rgb = Color3.fromRGB
local Pets: { [string]: Pet } = {}
local order = 0

local function add(id: string, name: string, zone: string, rarity: string, primary: Color3, secondary: Color3, accent: Color3)
	order += 1
	local base = if Extra[zone] then Extra[zone].IncomeBase else 1
	for _, entry in Zones do
		if entry.Id == zone then
			base = entry.IncomeBase
		end
	end
	Pets[id] = {
		Name = name, Zone = zone, Rarity = rarity,
		Primary = primary, Secondary = secondary, Accent = accent,
		Income = base * Rarities[rarity].Income,
		Order = order,
	}
end

-- Wiese
add("Bunny", "Häschen", "Meadow", "Common", rgb(222, 196, 160), rgb(255, 245, 230), rgb(255, 150, 170))
add("Fox", "Fuchs", "Meadow", "Uncommon", rgb(240, 130, 50), rgb(255, 245, 230), rgb(80, 48, 45))
add("StagBeetle", "Hirschkäfer", "Meadow", "Rare", rgb(40, 140, 75), rgb(190, 235, 120), rgb(255, 215, 80))
add("MossDeer", "Mooshirsch", "Meadow", "Epic", rgb(150, 105, 65), rgb(90, 170, 70), rgb(170, 255, 90))
add("Treant", "Urwald-Treant", "Meadow", "Legendary", rgb(75, 165, 65), rgb(150, 215, 95), rgb(255, 220, 90))
add("GaiaButterfly", "Gaia-Falter", "Meadow", "Mythic", rgb(60, 195, 110), rgb(255, 225, 110), rgb(150, 255, 220))
-- Kirschblüten
add("LuckyCat", "Glückskatze", "Sakura", "Common", rgb(255, 252, 248), rgb(255, 255, 255), rgb(230, 65, 85))
add("Kitsune", "Kitsune", "Sakura", "Uncommon", rgb(255, 250, 248), rgb(255, 175, 205), rgb(225, 50, 90))
add("Koi", "Koi-Geist", "Sakura", "Rare", rgb(255, 250, 245), rgb(250, 95, 60), rgb(255, 170, 200))
add("TempleKeeper", "Tempelwächter", "Sakura", "Epic", rgb(150, 45, 70), rgb(235, 225, 220), rgb(255, 120, 190))
add("BlossomDragon", "Blütendrache", "Sakura", "Legendary", rgb(245, 120, 170), rgb(255, 235, 245), rgb(255, 70, 150))
add("CelestialCrane", "Himmelskranich", "Sakura", "Mythic", rgb(255, 165, 200), rgb(255, 250, 252), rgb(255, 60, 110))
-- Wüste
add("Meerkat", "Erdmännchen", "Desert", "Common", rgb(215, 165, 105), rgb(255, 240, 210), rgb(215, 70, 60))
add("Camel", "Kamel", "Desert", "Uncommon", rgb(205, 150, 85), rgb(240, 212, 160), rgb(40, 150, 175))
add("Scorpion", "Skorpion", "Desert", "Rare", rgb(190, 95, 45), rgb(255, 200, 120), rgb(120, 255, 90))
add("Sphinx", "Sphinx", "Desert", "Epic", rgb(235, 185, 90), rgb(40, 90, 170), rgb(70, 230, 240))
add("JackalGuardian", "Schakalwächter", "Desert", "Legendary", rgb(48, 42, 62), rgb(250, 195, 70), rgb(60, 235, 225))
add("SunPhoenix", "Sonnen-Phönix", "Desert", "Mythic", rgb(235, 60, 40), rgb(255, 215, 80), rgb(255, 140, 25))
-- Süssigkeiten
add("GummyBear", "Gummibärchen", "Candy", "Common", rgb(60, 205, 95), rgb(165, 245, 140), rgb(255, 100, 160))
add("CottonSheep", "Zuckerwatte-Schaf", "Candy", "Uncommon", rgb(255, 175, 220), rgb(180, 225, 255), rgb(255, 110, 180))
add("LollySnail", "Lolli-Schnecke", "Candy", "Rare", rgb(165, 235, 120), rgb(90, 215, 235), rgb(255, 95, 155))
add("GingerMan", "Lebkuchenmann", "Candy", "Epic", rgb(185, 115, 60), rgb(255, 250, 245), rgb(225, 45, 75))
add("CandyUnicorn", "Bonbon-Einhorn", "Candy", "Legendary", rgb(255, 245, 252), rgb(255, 150, 210), rgb(90, 220, 255))
add("CakeKing", "Tortenkönig", "Candy", "Mythic", rgb(255, 130, 185), rgb(140, 225, 215), rgb(255, 60, 110))
-- Schnee
add("Penguin", "Pinguin", "Snow", "Common", rgb(48, 58, 92), rgb(250, 252, 255), rgb(255, 165, 50))
add("SnowOwl", "Schnee-Eule", "Snow", "Uncommon", rgb(245, 248, 255), rgb(185, 205, 225), rgb(255, 200, 70))
add("IceWolf", "Eiswolf", "Snow", "Rare", rgb(110, 165, 220), rgb(225, 242, 255), rgb(60, 220, 255))
add("Yeti", "Yeti", "Snow", "Epic", rgb(238, 245, 252), rgb(190, 215, 240), rgb(95, 140, 205))
add("Mammoth", "Mammut", "Snow", "Legendary", rgb(125, 82, 62), rgb(215, 170, 130), rgb(90, 210, 255))
add("FrostGriffin", "Frostgreif", "Snow", "Mythic", rgb(80, 135, 215), rgb(225, 238, 250), rgb(110, 235, 255))
-- Korallenriff
add("Crab", "Riffkrabbe", "Reef", "Common", rgb(240, 75, 60), rgb(255, 205, 160), rgb(255, 190, 70))
add("SeaTurtle", "Meeresschildkröte", "Reef", "Uncommon", rgb(110, 200, 130), rgb(235, 240, 180), rgb(45, 125, 110))
add("HammerShark", "Hammerhai", "Reef", "Rare", rgb(70, 110, 165), rgb(235, 245, 255), rgb(60, 225, 255))
add("Jellyfish", "Mondqualle", "Reef", "Epic", rgb(150, 95, 225), rgb(255, 170, 225), rgb(110, 240, 255))
add("Kraken", "Krake", "Reef", "Legendary", rgb(165, 45, 85), rgb(255, 175, 150), rgb(255, 215, 80))
add("Leviathan", "Leviathan", "Reef", "Mythic", rgb(20, 85, 135), rgb(150, 235, 215), rgb(50, 255, 200))
-- Vulkan
add("Salamander", "Feuersalamander", "Volcano", "Common", rgb(45, 40, 52), rgb(120, 60, 45), rgb(255, 170, 30))
add("EmberBoar", "Glut-Keiler", "Volcano", "Uncommon", rgb(100, 58, 50), rgb(185, 95, 65), rgb(255, 140, 40))
add("MagmaGolem", "Magmagolem", "Volcano", "Rare", rgb(65, 55, 62), rgb(100, 84, 88), rgb(255, 100, 20))
add("Cerberus", "Zerberus", "Volcano", "Epic", rgb(52, 42, 52), rgb(150, 40, 40), rgb(255, 95, 30))
add("MagmaDragon", "Magmadrache", "Volcano", "Legendary", rgb(105, 38, 40), rgb(235, 95, 40), rgb(255, 165, 40))
add("InfernoLord", "Infernofürst", "Volcano", "Secret", rgb(170, 30, 35), rgb(45, 34, 48), rgb(255, 110, 0))
-- Pilzwald
add("Shroomling", "Pilzling", "Mushroom", "Common", rgb(250, 235, 215), rgb(255, 250, 240), rgb(225, 50, 65))
add("GlowFrog", "Leuchtfrosch", "Mushroom", "Uncommon", rgb(45, 120, 95), rgb(150, 215, 140), rgb(110, 255, 190))
add("CapSpider", "Pilzspinne", "Mushroom", "Rare", rgb(70, 45, 100), rgb(175, 70, 200), rgb(90, 255, 210))
add("SporeWitch", "Sporenhexe", "Mushroom", "Epic", rgb(95, 45, 140), rgb(230, 110, 190), rgb(110, 255, 170))
add("MyceliumChameleon", "Riesenchamäleon", "Mushroom", "Legendary", rgb(50, 170, 130), rgb(150, 80, 205), rgb(110, 255, 200))
add("ForestSpirit", "Waldgeist", "Mushroom", "Secret", rgb(45, 105, 85), rgb(185, 95, 225), rgb(120, 255, 205))
-- Kristall
add("GemHedgehog", "Kristalligel", "Crystal", "Common", rgb(235, 215, 240), rgb(120, 95, 175), rgb(160, 110, 255))
add("PrismHummingbird", "Prisma-Kolibri", "Crystal", "Uncommon", rgb(50, 200, 210), rgb(255, 110, 215), rgb(255, 235, 110))
add("AmethystRam", "Amethyst-Widder", "Crystal", "Rare", rgb(125, 75, 200), rgb(225, 205, 255), rgb(215, 110, 255))
add("AuroraManta", "Aurora-Manta", "Crystal", "Epic", rgb(45, 70, 145), rgb(80, 220, 210), rgb(110, 255, 175))
add("CrystalKnight", "Kristallritter", "Crystal", "Legendary", rgb(130, 150, 215), rgb(225, 235, 255), rgb(195, 95, 255))
add("DiamondRex", "Diamant-Rex", "Crystal", "Secret", rgb(75, 165, 225), rgb(205, 245, 255), rgb(255, 110, 230))
-- Kosmos
add("Alien", "Ausserirdischer", "Cosmos", "Common", rgb(125, 225, 120), rgb(150, 90, 230), rgb(130, 255, 230))
add("AstroMonkey", "Raumfahrer-Affe", "Cosmos", "Uncommon", rgb(130, 82, 58), rgb(245, 130, 50), rgb(255, 225, 100))
add("StarRobot", "Sternenroboter", "Cosmos", "Rare", rgb(235, 240, 252), rgb(95, 95, 215), rgb(90, 235, 255))
add("GalaxyWhale", "Galaxiewal", "Cosmos", "Epic", rgb(45, 40, 115), rgb(170, 120, 250), rgb(255, 235, 150))
add("NovaLion", "Novalöwe", "Cosmos", "Legendary", rgb(70, 40, 130), rgb(255, 120, 195), rgb(255, 205, 80))
add("VoidColossus", "Leerenkoloss", "Cosmos", "Secret", rgb(34, 26, 64), rgb(105, 70, 215), rgb(70, 255, 230))
-- Nur vom Boss im See, nie aus einem Ei
add("AbyssLantern", "Tiefenlicht", "Boss", "Mythic", rgb(104, 66, 206), rgb(172, 130, 245), rgb(90, 255, 235))
add("CarpPrince", "Karpfenprinz", "Boss", "Mythic", rgb(255, 172, 34), rgb(226, 44, 62), rgb(80, 225, 255))
add("SpikeBomb", "Stachelbombe", "Boss", "Mythic", rgb(226, 70, 52), rgb(255, 150, 70), rgb(255, 206, 60))
-- Nur aus dem Piraten-Ei im Shop
add("PirateParrot", "Käpt'n Plapper", "Pirate", "Rare", rgb(40, 184, 92), rgb(255, 208, 60), rgb(232, 48, 62))
add("ChestMimic", "Schnappkiste", "Pirate", "Epic", rgb(158, 90, 46), rgb(255, 196, 60), rgb(70, 230, 255))
add("CannonBeast", "Donnerbüchse", "Pirate", "Legendary", rgb(82, 92, 122), rgb(255, 130, 110), rgb(255, 120, 30))
add("GhostCaptain", "Geisterkapitän", "Pirate", "Mythic", rgb(58, 62, 110), rgb(96, 44, 122), rgb(80, 255, 190))
add("CursedShip", "Fluchschiff", "Pirate", "Secret", rgb(74, 58, 104), rgb(206, 214, 236), rgb(70, 255, 160))
-- Nur aus dem Glücks-Ei im Shop
add("LuckyBug", "Glückskrabbler", "Lucky", "Rare", rgb(240, 48, 56), rgb(255, 226, 90), rgb(255, 214, 60))
add("CoinPig", "Goldschwein", "Lucky", "Epic", rgb(255, 150, 184), rgb(255, 205, 80), rgb(120, 240, 255))
add("PotImp", "Topfwichtel", "Lucky", "Legendary", rgb(255, 205, 164), rgb(56, 48, 70), rgb(255, 112, 36))
add("RainbowPeacock", "Regenbogenpfau", "Lucky", "Mythic", rgb(44, 90, 226), rgb(56, 214, 232), rgb(255, 120, 220))
add("WishGenie", "Wunschgeist", "Lucky", "Secret", rgb(150, 82, 240), rgb(255, 96, 170), rgb(255, 226, 90))

return Pets
