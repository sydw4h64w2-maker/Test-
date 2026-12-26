--!strict
-- Gehege-Stufen. Slots = Pet-Plätze (max. 20), Nests = gleichzeitig brütende Eier (max. 8).
export type Level = { Price: number, Slots: number, Nests: number, Boost: number, Floor: Color3, Fence: Color3 }

local rgb = Color3.fromRGB

local Levels: { Level } = {
	{ Price = 0, Slots = 4, Nests = 2, Boost = 1, Floor = rgb(150, 214, 62), Fence = rgb(150, 100, 60) },
	{ Price = 1_000, Slots = 6, Nests = 3, Boost = 1.15, Floor = rgb(120, 205, 80), Fence = rgb(185, 125, 70) },
	{ Price = 15_000, Slots = 8, Nests = 3, Boost = 1.35, Floor = rgb(255, 190, 215), Fence = rgb(235, 90, 145) },
	{ Price = 250_000, Slots = 10, Nests = 4, Boost = 1.6, Floor = rgb(215, 235, 250), Fence = rgb(90, 180, 240) },
	{ Price = 5_000_000, Slots = 12, Nests = 5, Boost = 2, Floor = rgb(110, 85, 90), Fence = rgb(255, 110, 40) },
	{ Price = 120_000_000, Slots = 14, Nests = 6, Boost = 2.5, Floor = rgb(185, 150, 245), Fence = rgb(130, 80, 220) },
	{ Price = 3_000_000_000, Slots = 17, Nests = 7, Boost = 3.25, Floor = rgb(255, 225, 130), Fence = rgb(235, 165, 30) },
	{ Price = 90_000_000_000, Slots = 20, Nests = 8, Boost = 4.5, Floor = rgb(60, 48, 120), Fence = rgb(60, 235, 215) },
}

return Levels
