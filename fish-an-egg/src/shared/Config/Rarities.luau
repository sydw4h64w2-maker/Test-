--!strict
export type Rarity = {
	Name: string,
	Order: number,
	Color: Color3,
	Income: number, -- Einkommens-Multiplikator auf den Zonen-Grundwert
	Scale: number, -- Größe des Pet-Modells
	Neon: boolean, -- Akzente leuchten
	Particles: number, -- Partikel pro Sekunde
}

local Rarities: { [string]: Rarity } = {
	Common = { Name = "Gewöhnlich", Order = 1, Color = Color3.fromRGB(190, 200, 210), Income = 1, Scale = 0.9, Neon = false, Particles = 0 },
	Uncommon = { Name = "Ungewöhnlich", Order = 2, Color = Color3.fromRGB(95, 220, 100), Income = 3, Scale = 0.95, Neon = false, Particles = 0 },
	Rare = { Name = "Selten", Order = 3, Color = Color3.fromRGB(70, 160, 255), Income = 12, Scale = 1, Neon = false, Particles = 0 },
	Epic = { Name = "Episch", Order = 4, Color = Color3.fromRGB(180, 90, 255), Income = 60, Scale = 1.1, Neon = true, Particles = 4 },
	Legendary = { Name = "Legendär", Order = 5, Color = Color3.fromRGB(255, 185, 40), Income = 600, Scale = 1.2, Neon = true, Particles = 8 },
	Mythic = { Name = "Mythisch", Order = 6, Color = Color3.fromRGB(255, 75, 110), Income = 12_000, Scale = 1.3, Neon = true, Particles = 14 },
	Secret = { Name = "GEHEIM", Order = 7, Color = Color3.fromRGB(60, 255, 230), Income = 150_000, Scale = 1.45, Neon = true, Particles = 22 },
}

return Rarities
