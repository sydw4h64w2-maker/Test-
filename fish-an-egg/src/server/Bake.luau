--!strict
-- Verschmilzt fein gebaute Vorlagen (Bäume, Wandstücke, Efeu ...) beim Serverstart zu je einem Bauteil.
-- Danach werden sie nur noch kopiert: viel Detail, wenige Teile. Klappt das Verschmelzen nicht,
-- wird die Vorlage aus ihren groben Kernteilen gebaut.
local Bake = {}

local TIMEOUT = 25 -- Sekunden, die der Serverstart höchstens wartet

export type Piece = { Size: Vector3, At: CFrame, Color: Color3, Core: boolean, Shape: Enum.PartType? }
export type Add = (size: Vector3, at: CFrame, color: Color3, core: boolean?, shape: Enum.PartType?) -> ()
-- Offset und Size: Lage und Grösse des fertigen Modells bei Massstab 1
type Kit = { Pieces: { Piece }, Baked: BasePart?, Offset: CFrame, Size: Vector3 }

local kits: { [string]: Kit } = {}

function Bake.Define(key: string, build: (add: Add, random: Random) -> ())
	local pieces: { Piece } = {}
	build(function(size, at, color, core, shape)
		table.insert(pieces, { Size = size, At = at, Color = color, Core = core == true, Shape = shape })
	end, Random.new(#key * 31 + string.byte(key, -1)))
	kits[key] = { Pieces = pieces, Offset = CFrame.identity, Size = Vector3.one }
end

local function block(piece: Piece, at: CFrame, scale: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	if piece.Shape then
		part.Shape = piece.Shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = piece.Size * scale
	part.CFrame = at * CFrame.new(piece.At.Position * scale) * piece.At.Rotation
	part.Color = piece.Color
	return part
end

-- Umschliessender Quader aller Teile einer Vorlage
local function bounds(pieces: { Piece }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, piece in pieces do
		local half = piece.Size / 2
		local right, up, back = piece.At.RightVector, piece.At.UpVector, piece.At.LookVector
		local reach = Vector3.new(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(back.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(back.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(back.Z) * half.Z
		)
		low, high = low:Min(piece.At.Position - reach), high:Max(piece.At.Position + reach)
	end
	return low, high
end

-- Modelle aus Blender: ServerStorage.MapModels enthält MeshParts mit dem Namen der Vorlage.
-- Lage und Grösse kommen aus der Vorlage, der Massstab beim Import ist also egal.
-- Stehen Türen und Wände verkehrt herum, am Ordner das Attribut Turn = 180 setzen.
local function useBlenderModels()
	local folder = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	if not folder then
		return
	end
	local turn = CFrame.Angles(0, math.rad(folder:GetAttribute("Turn") :: number? or 0), 0)
	for _, mesh in folder:GetDescendants() do
		local kit = kits[mesh.Name]
		if kit and mesh:IsA("MeshPart") then
			local copy = mesh:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.CanCollide = false
			copy.CanQuery = false
			copy.CanTouch = false
			copy.Material = Enum.Material.SmoothPlastic
			copy.Color = Color3.new(1, 1, 1) -- die Farben stecken im Modell
			local low, high = bounds(kit.Pieces)
			kit.Baked, kit.Offset, kit.Size = copy, CFrame.new((low + high) / 2) * turn, high - low
		end
	end
end

-- Verschmilzt alle übrigen Vorlagen gleichzeitig und wartet, bis sie fertig sind
function Bake.Prepare()
	useBlenderModels()
	local open = 0
	for key, kit in kits do
		if kit.Baked then
			continue
		end
		open += 1
		task.spawn(function()
			local ok, result = pcall(function(): BasePart
				local parts: { Part } = {}
				for index, piece in kit.Pieces do
					parts[index] = block(piece, CFrame.identity, 1)
				end
				local main = table.remove(parts, 1) :: Part
				local union = (game:GetService("GeometryService") :: any):UnionAsync(main, parts, {
					CollisionFidelity = Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Automatic,
					SplitApart = false,
				})[1]
				union.UsePartColor = false -- jede Fläche behält ihre eigene Farbe
				return union
			end)
			if ok then
				kit.Baked, kit.Offset, kit.Size = result, result.CFrame, result.Size
			else
				warn(`[Map] Vorlage {key} bleibt grob: {result}`)
			end
			open -= 1
		end)
	end
	local start = os.clock()
	while open > 0 and os.clock() - start < TIMEOUT do
		task.wait()
	end
end

function Bake.Place(parent: Instance, key: string, at: CFrame, scale: number, shadow: boolean)
	local kit = kits[key]
	local baked = kit.Baked
	if baked then
		local copy = baked:Clone()
		copy.Name = key
		copy.Size = kit.Size * scale
		copy.CFrame = at * CFrame.new(kit.Offset.Position * scale) * kit.Offset.Rotation
		copy.CastShadow = shadow
		copy.Parent = parent
		return
	end
	for _, piece in kit.Pieces do
		if piece.Core then
			local part = block(piece, at, scale)
			part.CastShadow = shadow
			part.Parent = parent
		end
	end
end

-- für Vorschau und Blender-Export ausserhalb von Roblox
function Bake.Kits(): { [string]: Kit }
	return kits
end

return Bake
