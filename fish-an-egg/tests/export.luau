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
print(#parts, "Teile,", #placed, "Vorlagen gesetzt")
