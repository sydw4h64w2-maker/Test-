-- Schreibt alle Vorlagen und die fertige Map als JSON für Blender:  lune run tests/export <ordner>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Harness = require("./harness")

local folder = roblox.Instance.new("Folder")
local h = Harness.new({ Workspace = folder, RunService = {}, CollectionService = { AddTag = function() end } })
local server = h.Tree("src/server", "Server")
local Bake = h.Require(server.Bake)
local placed = {}
Bake.Prepare = function() end
Bake.Place = function(_, key, at, scale)
	table.insert(placed, { k = key, c = { at:GetComponents() }, s = scale })
end
h.Require(server.MapBuilder).Build()

local function describe(size, at, color, shape)
	return { s = { size.X, size.Y, size.Z }, c = { at:GetComponents() }, col = { color.R, color.G, color.B }, h = if shape then shape.Name else "Block" }
end
local kits, parts = {}, {}
for key, kit in Bake.Kits() do
	local list = {}
	for _, piece in kit.Pieces do
		table.insert(list, describe(piece.Size, piece.At, piece.Color, piece.Shape))
	end
	kits[key] = list
end
for _, part in folder:GetDescendants() do
	if part:IsA("BasePart") and part.Transparency < 1 then
		local info = describe(part.Size, part.CFrame, part.Color, if part:IsA("Part") then part.Shape else nil)
		info.n = part.Material == roblox.Enum.Material.Neon
		info.t = part.Transparency
		info.w = part.Name == "Water" or part.Name == "Sea"
		table.insert(parts, info)
	end
end
local target = process.args[1] or "."
fs.writeFile(target .. "/kits.json", serde.encode("json", kits))
fs.writeFile(target .. "/scene.json", serde.encode("json", { parts = parts, placed = placed }))
-- Eier, Pets, Angeln und Gehege: ein Modell je Gelenk
local builders = h.Shared.Builders
local Config, Creature = h.Require(h.Shared.Config), h.Require(builders.Creature)
local PetBuilder, EggBuilder = h.Require(builders.PetBuilder), h.Require(builders.EggBuilder)
local function creatures(file, list, sculpt)
	local result = {}
	for id in list do
		for _, section in Creature.Sections(sculpt(id)) do
			if section.Neon then
				continue -- Leuchtteile verschmilzt das Spiel selbst
			end
			local pieces = {}
			for _, piece in section.Pieces do
				table.insert(pieces, describe(piece.Size, piece.At, piece.Color))
			end
			result[`{id}_{section.Name}`] = pieces
		end
	end
	fs.writeFile(`{target}/{file}.json`, serde.encode("json", result))
end
creatures("eggs", Config.Eggs, EggBuilder.Sculpt)
creatures("pets", Config.Pets, PetBuilder.Sculpt)
local RodBuilder = h.Require(builders.RodBuilder)
local rods = {}
for _, rod in Config.Rods do
	rods[RodBuilder.TemplateId(rod.Id)] = rod.Id
end
creatures("rods", rods, function(id)
	return RodBuilder.Sculpt(rods[id])
end)
local PenBuilder = h.Require(builders.PenBuilder)
local pens = {}
for index in Config.Pen do
	pens[PenBuilder.TemplateId(index)] = index
end
creatures("pens", pens, function(id)
	return PenBuilder.Sculpt(pens[id])
end)
local PondBuilder = h.Require(builders.PondBuilder)
local ponds = {}
for index in Config.Ponds do
	ponds[PondBuilder.TemplateId(index)] = index
end
creatures("ponds", ponds, function(id)
	return PondBuilder.Sculpt(ponds[id])
end)
print(#parts, "Teile,", #placed, "Vorlagen gesetzt")
