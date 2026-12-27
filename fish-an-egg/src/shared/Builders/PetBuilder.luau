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

-- Farben für goldene und Regenbogen-Pets. Hell und Dunkel bleiben, damit Augen und Muster zu erkennen sind.
local RECOLOR: { [string]: (piece: Sculpt.Piece) -> Color3 } = {
	Gold = function(piece)
		if piece.Neon then
			return Color3.fromRGB(255, 238, 130)
		end
		local light = math.max(piece.Color.R, piece.Color.G, piece.Color.B) * 0.5 + (piece.Color.R + piece.Color.G + piece.Color.B) / 6
		local dark, gold, shine = Color3.fromRGB(64, 30, 6), Color3.fromRGB(226, 138, 0), Color3.fromRGB(255, 218, 74)
		return if light < 0.5 then dark:Lerp(gold, light * 2) else gold:Lerp(shine, (light - 0.5) * 2)
	end,
	Rainbow = function(piece)
		if piece.Neon then
			return Color3.new(1, 1, 1)
		end
		local spot = piece.At.Position
		local light = math.max(piece.Color.R, piece.Color.G, piece.Color.B) * 0.5 + (piece.Color.R + piece.Color.G + piece.Color.B) / 6
		return Color3.fromHSV((spot.Y * 0.16 + spot.X * 0.07 + spot.Z * 0.11) % 1, if light > 0.9 then 0.3 else 0.78, if light < 0.18 then 0.14 else 0.55 + light * 0.45)
	end,
}

-- key: "Fox", "Fox:Gold" oder "Fox:Rainbow" (Formulas.PetKey)
local function split(key: string): (string, string?)
	local id, grade = key:match("^(%w+):(%w+)$")
	return id or key, grade
end

-- Fertige Figur in Spielgrösse, mittig und mit dem tiefsten Punkt auf dem Boden
function PetBuilder.Sculpt(key: string, smooth: boolean?): Sculpt.Sculpt
	local petId, grade = split(key)
	local pet = Config.Pets[petId]
	local v = Sculpt.new(smooth)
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
	v:Scale(TARGET * Config.Rarities[pet.Rarity].Scale / measure, Vector3.new(-middle.X, -low.Y, -middle.Z))
	local recolor = grade and RECOLOR[grade]
	if recolor then
		for _, group in v.Groups do
			for _, piece in group.Pieces do
				piece.Color = recolor(piece)
			end
		end
	end
	return v
end

function PetBuilder.Build(key: string, scale: number?): Model
	local petId, grade = split(key)
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local model = Creature.Build(key, function()
		return PetBuilder.Sculpt(key)
	end, scale or 1)
	if rarity.Particles > 0 then
		local size = (scale or 1) * rarity.Scale
		Creature.Aura(model, Vector3.new(0, 2.4, 0) * size, 2.5 * size, pet.Accent, rarity.Particles, 8 + rarity.Order, 1)
	end
	if grade then
		local size = (scale or 1) * rarity.Scale
		local center = Vector3.new(0, 2.2, 0) * size
		if grade == "Rainbow" then
			local points = {}
			for index = 0, 6 do
				table.insert(points, ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 7, 0.75, 1)))
			end
			Creature.Aura(model, center, 3.2 * size, Color3.fromRGB(255, 150, 240), 16, 12, 1.4).Color = ColorSequence.new(points)
		else
			Creature.Aura(model, center, 3 * size, Color3.fromRGB(255, 214, 70), 9, 9, 1)
		end
	end
	return model
end

-- Runde, glatte Fassung für die Grossaufnahme beim Schlüpfen. pieces: Obergrenze, für Umrisse reichen wenige
function PetBuilder.Smooth(petId: string, scale: number, pieces: number): Model
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local model = Creature.Build(`Smooth{pieces}{petId}`, function()
		return PetBuilder.Sculpt(petId, true)
	end, scale, pieces)
	if rarity.Particles > 0 then
		local size = scale * rarity.Scale
		Creature.Aura(model, Vector3.new(0, 2.4, 0) * size, 2.5 * size, pet.Accent, rarity.Particles, 8 + rarity.Order, 1)
	end
	return model
end

return PetBuilder
