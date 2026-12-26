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
		Id = "Sakura", Name = "Kirschblüten", Icon = "🌸", From = 55, To = 105, IncomeBase = 10,
		Eggs = { { Id = "SakuraEgg", Weight = 1 }, { Id = "SakuraRareEgg", OneIn = 14 }, { Id = "SnowEgg", OneIn = 50 } },
		Water = rgb(120, 190, 255),
	},
	{
		Id = "Snow", Name = "Schnee", Icon = "❄️", From = 105, To = 160, IncomeBase = 120,
		Eggs = { { Id = "SnowEgg", Weight = 1 }, { Id = "SnowRareEgg", OneIn = 16 }, { Id = "VolcanoEgg", OneIn = 60 } },
		Water = rgb(130, 225, 255),
	},
	{
		Id = "Volcano", Name = "Vulkan", Icon = "🌋", From = 160, To = 215, IncomeBase = 1_500,
		Eggs = { { Id = "VolcanoEgg", Weight = 1 }, { Id = "VolcanoRareEgg", OneIn = 18 }, { Id = "CrystalEgg", OneIn = 70 } },
		Water = rgb(255, 110, 40),
	},
	{
		Id = "Crystal", Name = "Kristall", Icon = "💎", From = 215, To = 270, IncomeBase = 20_000,
		Eggs = { { Id = "CrystalEgg", Weight = 1 }, { Id = "CrystalRareEgg", OneIn = 20 }, { Id = "CosmosEgg", OneIn = 80 } },
		Water = rgb(150, 120, 255),
	},
	{
		Id = "Cosmos", Name = "Kosmos", Icon = "🌌", From = 270, To = 340, IncomeBase = 300_000,
		Eggs = { { Id = "CosmosEgg", Weight = 1 }, { Id = "CosmosRareEgg", OneIn = 25 } },
		Water = rgb(70, 40, 160),
	},
}

return Zones
