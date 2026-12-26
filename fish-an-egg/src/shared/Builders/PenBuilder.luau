--!strict
-- Baut die Gehege: Form aus PenShapes, Masse aus Config/Pen.luau und Config/Map.luau.
local Config = require(script.Parent.Parent.Config)
local Creature = require(script.Parent.Creature)
local PenShapes = require(script.Parent.PenShapes)
local Sculpt = require(script.Parent.Sculpt)

local PenBuilder = {}
PenBuilder.Shapes = PenShapes

local COARSE_PIECES = 420

export type Info = { SignY: number, Solids: { { Size: Vector3, At: CFrame } } }
local infos: { [number]: Info } = {}

-- Name der Vorlage; Pets, Eier und Angeln teilen sich den Ordner
function PenBuilder.TemplateId(level: number): string
	return "Pen" .. Config.Pen[level].Id
end

function PenBuilder.Sculpt(level: number): Sculpt.Sculpt
	local entry = Config.Pen[level]
	local figure = Sculpt.new()
	local solids: { { Size: Vector3, At: CFrame } } = {}
	local nests, slots = {}, {}
	for index = 1, entry.Nests do
		nests[index] = Config.Map.NestOffset(index).Position
	end
	for index = 1, entry.Slots do
		slots[index] = Config.Map.SlotOffset(index, entry.Columns).Position
	end
	local half = entry.Size / 2
	local lastRow = slots[entry.Slots].Z + 3
	local pen: PenShapes.Pen = {
		Size = entry.Size, Half = half, Nests = nests, Slots = slots, SignY = 10,
		Back = (lastRow + entry.Size) / 2,
		Side = (half + (entry.Columns - 1) * 4 + 3) / 2,
		Solid = function(size, at)
			table.insert(solids, { Size = size, At = at })
		end,
	}
	PenShapes[entry.Id](figure, pen)
	infos[level] = { SignY = pen.SignY, Solids = solids }
	return figure
end

function PenBuilder.Info(level: number): Info
	if not infos[level] then
		PenBuilder.Sculpt(level) -- die Vorlage kam fertig vom Server
	end
	return infos[level]
end

function PenBuilder.Build(level: number, scale: number?): Model
	return Creature.Build(PenBuilder.TemplateId(level), function()
		return PenBuilder.Sculpt(level)
	end, scale or 1, COARSE_PIECES)
end

return PenBuilder
