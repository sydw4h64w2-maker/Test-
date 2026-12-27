--!strict
-- Die eine Angel aus dem Robux-Shop. Sie steht nicht am Stand und gehört nicht zur Kauf-Reihenfolge.
-- Multiplier: so viel stärker als die beste andere Angel, die man gerade besitzt. So bleibt sie immer nützlich.
local Rods = require(script.Parent.Rods)

local rgb = Color3.fromRGB

local ShopRod: Rods.Rod = {
	Id = "Chronos", Name = "Zeitwandler", Price = 0, Multiplier = 1.5, Rarity = "Secret", Handle = rgb(34, 46, 112), Shaft = rgb(250, 244, 228), Accent = rgb(64, 150, 255),
	Aura = { rgb(255, 250, 220), rgb(255, 200, 80), rgb(64, 150, 255) },
}

return ShopRod
