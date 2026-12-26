--!strict
-- Verschmilzt fein gebaute Vorlagen (Bäume, Wandstücke, Efeu ...) beim Serverstart zu je einem Bauteil.
-- Danach werden sie nur noch kopiert: viel Detail, wenige Teile. Klappt das Verschmelzen nicht,
-- wird die Vorlage aus ihren groben Kernteilen gebaut.
local Bake = {}

local TIMEOUT = 25 -- Sekunden, die der Serverstart höchstens wartet

export type Piece = { Size: Vector3, At: CFrame, Color: Color3, Core: boolean }
export type Add = (size: Vector3, at: CFrame, color: Color3, core: boolean?) -> ()
type Kit = { Pieces: { Piece }, Baked: BasePart? }

local kits: { [string]: Kit } = {}

function Bake.Define(key: string, build: (add: Add, random: Random) -> ())
	local pieces: { Piece } = {}
	build(function(size, at, color, core)
		table.insert(pieces, { Size = size, At = at, Color = color, Core = core == true })
	end, Random.new(#key * 31 + string.byte(key, -1)))
	kits[key] = { Pieces = pieces }
end

local function block(piece: Piece, at: CFrame, scale: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = piece.Size * scale
	part.CFrame = at * CFrame.new(piece.At.Position * scale) * piece.At.Rotation
	part.Color = piece.Color
	return part
end

-- Verschmilzt alle Vorlagen gleichzeitig und wartet, bis sie fertig sind
function Bake.Prepare()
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
				kit.Baked = result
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
		local offset = baked.CFrame
		copy.Name = key
		copy.Size = baked.Size * scale
		copy.CFrame = at * CFrame.new(offset.Position * scale) * offset.Rotation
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

-- für die Vorschau ausserhalb von Roblox
function Bake.Pieces(key: string): { Piece }
	return kits[key].Pieces
end

return Bake
