--!strict
-- Brutplatz neben dem Gehege: hier liegen die Eier. Ausgebaut wird am Schild davor.
-- Nests = gleichzeitig brütende Eier, Speed = so viel schneller schlüpfen sie.
-- Zone bestimmt das Riesen-Ei am hinteren Rand (Builders/HatcheryBuilder.luau).
export type Hatchery = {
	Id: string, Name: string, Icon: string, Zone: string,
	Price: number, Nests: number, Speed: number,
	Wood: Color3, Board: Color3, Floor: Color3,
}

local rgb = Color3.fromRGB

local Hatchery: { Hatchery } = {
	{ Id = "Straw", Name = "Strohnest", Icon = "🌾", Zone = "Meadow", Price = 0, Nests = 2, Speed = 1, Wood = rgb(134, 82, 40), Board = rgb(96, 170, 66), Floor = rgb(226, 188, 96) },
	{ Id = "Blossom", Name = "Blütennest", Icon = "🌸", Zone = "Sakura", Price = 5_000, Nests = 3, Speed = 1.1, Wood = rgb(120, 60, 56), Board = rgb(240, 120, 170), Floor = rgb(255, 206, 224) },
	{ Id = "Sand", Name = "Sandofen", Icon = "🏜️", Zone = "Desert", Price = 150_000, Nests = 4, Speed = 1.2, Wood = rgb(180, 120, 60), Board = rgb(40, 160, 170), Floor = rgb(240, 208, 136) },
	{ Id = "Candy", Name = "Zuckerbäckerei", Icon = "🍭", Zone = "Candy", Price = 3_500_000, Nests = 5, Speed = 1.35, Wood = rgb(255, 250, 252), Board = rgb(236, 80, 160), Floor = rgb(255, 176, 214) },
	{ Id = "Igloo", Name = "Kuschel-Iglu", Icon = "❄️", Zone = "Snow", Price = 75_000_000, Nests = 6, Speed = 1.5, Wood = rgb(150, 215, 255), Board = rgb(40, 110, 200), Floor = rgb(226, 242, 255) },
	{ Id = "Coral", Name = "Korallenbecken", Icon = "🐚", Zone = "Reef", Price = 1_900_000_000, Nests = 7, Speed = 1.65, Wood = rgb(255, 120, 110), Board = rgb(24, 110, 190), Floor = rgb(120, 206, 220) },
	{ Id = "Magma", Name = "Magma-Brüter", Icon = "🌋", Zone = "Volcano", Price = 50_000_000_000, Nests = 8, Speed = 1.8, Wood = rgb(62, 48, 54), Board = rgb(190, 50, 20), Floor = rgb(88, 66, 70) },
	{ Id = "Spore", Name = "Pilz-Garten", Icon = "🍄", Zone = "Mushroom", Price = 1_400_000_000_000, Nests = 9, Speed = 2, Wood = rgb(236, 224, 206), Board = rgb(110, 50, 170), Floor = rgb(78, 60, 120) },
	{ Id = "Crystal", Name = "Kristall-Inkubator", Icon = "💎", Zone = "Crystal", Price = 35_000_000_000_000, Nests = 10, Speed = 2.25, Wood = rgb(120, 100, 170), Board = rgb(130, 70, 220), Floor = rgb(176, 150, 236) },
	{ Id = "Cosmos", Name = "Urknall-Inkubator", Icon = "🌌", Zone = "Cosmos", Price = 950_000_000_000_000, Nests = 12, Speed = 2.5, Wood = rgb(60, 235, 215), Board = rgb(36, 26, 92), Floor = rgb(48, 38, 104) },
}

return Hatchery
