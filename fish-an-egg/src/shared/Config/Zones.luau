--!strict
-- Zonen des Sees, von der Uferlinie nach hinten. From/To sind Studs Wurfweite.
export type EggEntry = { Id: string, OneIn: number?, Weight: number? }
export type Zone = {
	Id: string,
	Name: string,
	Icon: string,
	From: number,
	To: number,
	IncomeBase: number,
	Eggs: { EggEntry },
	Water: Color3,
}

local rgb = Color3.fromRGB

local Zones: { Zone } = {
	{
		Id = "Meadow", Name = "Wiese", Icon = "🌼", From = 0, To = 55, IncomeBase = 1,
		Eggs = { { Id = "MeadowEgg", Weight = 1 }, { Id = "MeadowRareEgg", OneIn = 12 }, { Id = "SakuraEgg", OneIn = 40 } },
		Water = rgb(64, 180, 255),
	},
	{
		Id = "Sakura", Name = "Kirschblüten", Icon = "🌸", From = 55, To = 105, IncomeBase = 8,
		Eggs = { { Id = "SakuraEgg", Weight = 1 }, { Id = "SakuraRareEgg", OneIn = 14 }, { Id = "DesertEgg", OneIn = 45 } },
		Water = rgb(120, 190, 255),
	},
	{
		Id = "Desert", Name = "Wüste", Icon = "🌵", From = 105, To = 155, IncomeBase = 35,
		Eggs = { { Id = "DesertEgg", Weight = 1 }, { Id = "DesertRareEgg", OneIn = 15 }, { Id = "CandyEgg", OneIn = 50 } },
		Water = rgb(70, 205, 215),
	},
	{
		Id = "Candy", Name = "Süssigkeiten", Icon = "🍭", From = 155, To = 205, IncomeBase = 140,
		Eggs = { { Id = "CandyEgg", Weight = 1 }, { Id = "CandyRareEgg", OneIn = 16 }, { Id = "SnowEgg", OneIn = 55 } },
		Water = rgb(255, 130, 190),
	},
	{
		Id = "Snow", Name = "Schnee", Icon = "❄️", From = 205, To = 257, IncomeBase = 550,
		Eggs = { { Id = "SnowEgg", Weight = 1 }, { Id = "SnowRareEgg", OneIn = 17 }, { Id = "ReefEgg", OneIn = 60 } },
		Water = rgb(130, 225, 255),
	},
	{
		Id = "Reef", Name = "Korallenriff", Icon = "🐠", From = 257, To = 309, IncomeBase = 2_000,
		Eggs = { { Id = "ReefEgg", Weight = 1 }, { Id = "ReefRareEgg", OneIn = 18 }, { Id = "VolcanoEgg", OneIn = 65 } },
		Water = rgb(30, 120, 230),
	},
	{
		Id = "Volcano", Name = "Vulkan", Icon = "🌋", From = 309, To = 361, IncomeBase = 7_500,
		Eggs = { { Id = "VolcanoEgg", Weight = 1 }, { Id = "VolcanoRareEgg", OneIn = 19 }, { Id = "MushroomEgg", OneIn = 70 } },
		Water = rgb(255, 110, 40),
	},
	{
		Id = "Mushroom", Name = "Pilzwald", Icon = "🍄", From = 361, To = 413, IncomeBase = 25_000,
		Eggs = { { Id = "MushroomEgg", Weight = 1 }, { Id = "MushroomRareEgg", OneIn = 20 }, { Id = "CrystalEgg", OneIn = 75 } },
		Water = rgb(60, 230, 190),
	},
	{
		Id = "Crystal", Name = "Kristall", Icon = "💎", From = 413, To = 465, IncomeBase = 90_000,
		Eggs = { { Id = "CrystalEgg", Weight = 1 }, { Id = "CrystalRareEgg", OneIn = 22 }, { Id = "CosmosEgg", OneIn = 80 } },
		Water = rgb(150, 120, 255),
	},
	{
		Id = "Cosmos", Name = "Kosmos", Icon = "🌌", From = 465, To = 540, IncomeBase = 350_000,
		Eggs = { { Id = "CosmosEgg", Weight = 1 }, { Id = "CosmosRareEgg", OneIn = 25 } },
		Water = rgb(70, 40, 160),
	},
}

return Zones
