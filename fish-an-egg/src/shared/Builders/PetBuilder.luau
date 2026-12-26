--!strict
-- Baut Pets in Spielgrösse. Jedes Pet hat eine eigene Funktion in Builders/Pets/<Welt>.luau.
local Config = require(script.Parent.Parent.Config)
local Creature = require(script.Parent.Creature)
local PetParts = require(script.Parent.PetParts)
local Sculpt = require(script.Parent.Sculpt)

local PetBuilder = {}

local BUILDERS: { [string]: PetParts.Build } = {}
for _, zone in Config.Zones do
	for id, build in (require :: any)((script.Parent :: any).Pets[zone.Id]) do
		BUILDERS[id] = build
	end
end
PetBuilder.Builders = BUILDERS

local TARGET = 4.7 -- Grösse eines seltenen Pets in Studs, gewöhnliche sind kleiner, geheime grösser

-- Fertige Figur in Spielgrösse, mittig und mit dem tiefsten Punkt auf dem Boden
function PetBuilder.Sculpt(petId: string): Sculpt.Sculpt
	local pet = Config.Pets[petId]
	local v = Sculpt.new()
	BUILDERS[petId](v, {
		P = pet.Primary, S = pet.Secondary, A = pet.Accent,
		Dark = Sculpt.Shade(pet.Primary, -0.55), Light = Sculpt.Shade(pet.Secondary, 0.3),
	})
	local body = {}
	for _, group in v.Groups do
		if not group.Name:match("^Orbit") and not group.Name:match("^Floaters") then
			table.move(group.Pieces, 1, #group.Pieces, #body + 1, body)
		end
	end
	local low, high = Creature.Bounds(body)
	local size, middle = high - low, (low + high) / 2
	local measure = math.max(size.Y, size.X * 0.76, size.Z * 0.72)
	return v:Scale(TARGET * Config.Rarities[pet.Rarity].Scale / measure, Vector3.new(-middle.X, -low.Y, -middle.Z))
end

function PetBuilder.Build(petId: string, scale: number?): Model
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local model = Creature.Build(petId, function()
		return PetBuilder.Sculpt(petId)
	end, scale or 1)
	if rarity.Particles > 0 then
		local size = (scale or 1) * rarity.Scale
		Creature.Aura(model, Vector3.new(0, 2.4, 0) * size, 2.5 * size, pet.Accent, rarity.Particles, 8 + rarity.Order, 1)
	end
	return model
end

return PetBuilder
