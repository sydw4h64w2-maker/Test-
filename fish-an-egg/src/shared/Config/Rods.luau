--!strict
-- Angeln in Kauf-Reihenfolge. Multiplier wirkt auf jeden Trainingsgewinn.
export type Rod = {
	Id: string,
	Name: string,
	Price: number,
	Multiplier: number,
	Rarity: string,
	Handle: Color3,
	Shaft: Color3,
	Accent: Color3,
	Style: string, -- Plain | Ringed | Element (leuchtend, mit Aura)
	Theme: string?, -- eigene Form im RodBuilder, nur bei Element-Angeln
	Aura: { Color3 }?, -- Farbverlauf der Aura
}

local rgb = Color3.fromRGB

local Rods: { Rod } = {
	{ Id = "Wood", Name = "Holz-Angel", Price = 0, Multiplier = 1, Rarity = "Common", Style = "Plain", Handle = rgb(105, 70, 45), Shaft = rgb(165, 115, 70), Accent = rgb(220, 220, 220) },
	{ Id = "Bamboo", Name = "Bambus-Angel", Price = 750, Multiplier = 2, Rarity = "Common", Style = "Ringed", Handle = rgb(80, 120, 50), Shaft = rgb(175, 205, 95), Accent = rgb(110, 150, 60) },
	{ Id = "Iron", Name = "Eisen-Angel", Price = 12_000, Multiplier = 5, Rarity = "Uncommon", Style = "Ringed", Handle = rgb(60, 65, 80), Shaft = rgb(185, 195, 210), Accent = rgb(90, 200, 255) },
	{ Id = "Gold", Name = "Gold-Angel", Price = 200_000, Multiplier = 12, Rarity = "Rare", Style = "Ringed", Handle = rgb(130, 40, 50), Shaft = rgb(255, 205, 60), Accent = rgb(255, 245, 180) },
	{ Id = "Glacier", Name = "Glacier", Price = 3_500_000, Multiplier = 30, Rarity = "Epic", Style = "Element", Theme = "Glacier", Handle = rgb(45, 90, 150), Shaft = rgb(170, 225, 255), Accent = rgb(70, 220, 255),
		Aura = { rgb(255, 255, 255), rgb(110, 225, 255), rgb(40, 120, 255) } },
	{ Id = "Magma", Name = "Magma", Price = 60_000_000, Multiplier = 80, Rarity = "Epic", Style = "Element", Theme = "Magma", Handle = rgb(45, 35, 40), Shaft = rgb(95, 50, 45), Accent = rgb(255, 110, 20),
		Aura = { rgb(255, 230, 90), rgb(255, 110, 20), rgb(190, 20, 10) } },
	{ Id = "Aurora", Name = "Aurora", Price = 1_000_000_000, Multiplier = 220, Rarity = "Legendary", Style = "Element", Theme = "Aurora", Handle = rgb(40, 45, 110), Shaft = rgb(90, 225, 190), Accent = rgb(120, 255, 170),
		Aura = { rgb(90, 255, 170), rgb(70, 200, 255), rgb(190, 90, 255) } },
	{ Id = "Solaris", Name = "Solaris", Price = 18_000_000_000, Multiplier = 600, Rarity = "Legendary", Style = "Element", Theme = "Solaris", Handle = rgb(150, 70, 20), Shaft = rgb(255, 225, 120), Accent = rgb(255, 200, 30),
		Aura = { rgb(255, 255, 220), rgb(255, 215, 60), rgb(255, 130, 20) } },
	{ Id = "Supernova", Name = "Supernova", Price = 350_000_000_000, Multiplier = 1_800, Rarity = "Mythic", Style = "Element", Theme = "Supernova", Handle = rgb(35, 20, 70), Shaft = rgb(150, 60, 230), Accent = rgb(255, 90, 200),
		Aura = { rgb(255, 240, 255), rgb(255, 90, 200), rgb(120, 40, 255) } },
	{ Id = "Cosmos", Name = "Urknall", Price = 8_000_000_000_000, Multiplier = 6_000, Rarity = "Secret", Style = "Element", Theme = "Cosmos", Handle = rgb(15, 12, 35), Shaft = rgb(60, 50, 140), Accent = rgb(60, 255, 230),
		Aura = { rgb(190, 255, 250), rgb(60, 255, 230), rgb(90, 40, 220) } },
}

return Rods
