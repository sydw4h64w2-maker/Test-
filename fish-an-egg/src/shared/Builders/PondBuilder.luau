--!strict
-- Baut die Trainings-Teiche (Becken aus PondShapes, Figur dahinter aus PondGuardians) und den Fang, der dort am Haken hängt.
local Config = require(script.Parent.Parent.Config)
local Creature = require(script.Parent.Creature)
local K = require(script.Parent.PetParts)
local PondGuardians = require(script.Parent.PondGuardians)
local PondShapes = require(script.Parent.PondShapes)
local Sculpt = require(script.Parent.Sculpt)

local PondBuilder = {}
PondBuilder.Shapes = PondShapes

local COARSE_PIECES = 520

export type Info = { Y: number, Radius: number }
local infos: { [number]: Info } = {}

-- Name der Vorlage; Pets, Eier und Angeln teilen sich den Ordner
function PondBuilder.TemplateId(level: number): string
	return "Pond" .. Config.Ponds[level].Id
end

function PondBuilder.Sculpt(level: number): Sculpt.Sculpt
	local entry = Config.Ponds[level]
	local figure = Sculpt.new()
	local pond: PondShapes.Pond = { Water = entry.Water, Y = 1, Radius = 8 }
	PondShapes[entry.Id](figure, pond)
	PondGuardians(entry.Id, figure)
	infos[level] = { Y = pond.Y, Radius = pond.Radius }
	return figure
end

-- Wasserhöhe und Beckengrösse
function PondBuilder.Info(level: number): Info
	if not infos[level] then
		PondBuilder.Sculpt(level) -- die Vorlage kam fertig vom Server
	end
	return infos[level]
end

function PondBuilder.Build(level: number, scale: number?): Model
	return Creature.Build(PondBuilder.TemplateId(level), function()
		return PondBuilder.Sculpt(level)
	end, scale or 1, COARSE_PIECES)
end

-- Fang des Trainings: alter Stiefel, Fisch in der Farbe des Teichs oder goldener Fisch
function PondBuilder.Catch(level: number, rating: string): Model
	local color = if rating == "Perfect" then Color3.fromRGB(255, 200, 50) else Sculpt.Shade(Config.Ponds[level].Water, 0.15)
	local id = "Catch" .. (if rating == "Weak" or rating == "Perfect" then rating else tostring(level))
	return Creature.Build(id, function()
		local v = Sculpt.new()
		v.Keep = true
		if rating == "Weak" then
			local leather = Color3.fromRGB(116, 76, 50)
			v:Put(1.3, 2.1, 1.3, 0, 1.6, 0.4, leather)
			v:Put(1.4, 0.9, 2.3, 0, 0.7, -0.1, Sculpt.Shade(leather, 0.08))
			v:Put(1.5, 0.3, 2.4, 0, 0.2, -0.1, Color3.fromRGB(54, 40, 40))
			v:Put(1.44, 0.3, 1.44, 0, 2.6, 0.4, Sculpt.Shade(leather, 0.25))
			for index = 0, 2 do
				v:Put(0.8, 0.14, 0.1, 0, 1.3 + index * 0.45, -0.28, K.White)
			end
			return v
		end
		K.Ball(v, 0, 1.5, 0, 1.3, 1.9, 2.8, color)
		v:Put(1.34, 0.6, 1.6, 0, 1, -0.1, Sculpt.Shade(color, 0.45))
		v:Put(0.24, 1.7, 1, 0, 1.9, 1.7, Sculpt.Shade(color, -0.15), false, -40, 0, 0)
		v:Put(0.24, 1.7, 1, 0, 1.1, 1.7, Sculpt.Shade(color, -0.15), false, 40, 0, 0)
		v:Put(0.26, 0.9, 1.3, 0, 2.5, 0, Sculpt.Shade(color, -0.15), false, -20, 0, 0)
		v:Two(0.7, 0.2, 0.8, 0.8, 1.3, 0.2, Sculpt.Shade(color, -0.15), false, 0, 20, -30)
		v:Two(0.12, 0.6, 0.6, 0.56, 1.75, -0.85, K.White)
		v:Two(0.14, 0.34, 0.34, 0.6, 1.75, -0.92, K.Ink)
		if rating == "Perfect" then
			for index = 0, 4 do
				v:Box(Vector3.one * 0.26, CFrame.new(0, 1.5, 0) * Sculpt.Rot(0, index * 72, index * 40) * CFrame.new(0, 0, -2.1), K.White, true)
			end
		end
		return v
	end, 1)
end

return PondBuilder
