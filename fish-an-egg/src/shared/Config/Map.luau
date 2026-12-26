--!strict
-- Maße der Insel. Uferlinie liegt bei Z = 0, der See erstreckt sich nach +Z.
local ROW = 85 -- Abstand der Gehege: grösstes Gehege (60) + Trainings-Teich (22) + Luft

local Map = {
	WaterY = -0.8,
	LakeBedY = -4,
	LakeHalfWidth = 18, -- Wasser; daneben liegen begehbare Ufer bis zur Wand
	WallHalfWidth = 46, -- hier beginnen die Terrassen der Schlucht
	LakeLength = 540,
	HubHalfWidth = 80, -- Platz und Gehege
	HubDepth = 378,
	SeaY = -5, -- Meer rund um die Insel
	Detail = 1, -- Deko-Dichte von 0 bis 1; 0.5 spart Bauteile, falls es auf Handys ruckelt
	TerraceHeight = 10,
	TerraceDepth = 14,
	Spawn = Vector3.new(0, 0.3, -23),
	-- Bereich, in dem die Power-Bar automatisch startet
	Shore = { HalfWidth = 44, ZMin = -14, ZMax = 3, YMin = -2, YMax = 20 },
	Stands = {
		-- Tresen zeigt nach +Z des CFrame
		Rods = CFrame.new(-71, 0, -16.6) * CFrame.Angles(0, math.pi / 2, 0),
		Sell = CFrame.new(57, 0, -6) * CFrame.Angles(0, math.pi, 0),
	},
	-- Optional: Textur für den klassischen Noppen-Look, z. B. "rbxassetid://123". Leer = glatt.
	StudTexture = "",
}

-- Mitte des Eingangs auf Bodenhöhe. +Z führt ins Gehege hinein, der Blick (-Z) geht zum Weg.
-- Die Vorderkante bleibt bei jedem Ausbau stehen, das Gehege wächst nach hinten und zur Seite.
function Map.PlotCFrame(index: number): CFrame
	local side = if index % 2 == 1 then -1 else 1
	local row = (index - 1) // 2
	return CFrame.new(side * 16, 0, -62 - row * ROW) * CFrame.Angles(0, side * math.pi / 2, 0)
end

Map.PlotCount = 8

-- Mitte des Trainings-Teichs neben dem Gehege, auf der vom See abgewandten Seite. Der Blick (-Z) geht zum Weg.
function Map.PondCFrame(index: number): CFrame
	local side = if index % 2 == 1 then -1 else 1
	return Map.PlotCFrame(index) * CFrame.new(side * 42.5, 0, 11)
end

-- Upgrade-Schilder vorne neben Gehege ("Pen") und Teich ("Pond"), ihre Vorderseite (-Z) zeigt zum Weg
Map.Sign = { Width = 7, Height = 6.6 }
function Map.SignCFrame(kind: string, index: number): CFrame
	return if kind == "Pond" then Map.PondCFrame(index) * CFrame.new(9, 4.6, -12) else Map.PlotCFrame(index) * CFrame.new(13.8, 4.6, -2.4)
end

-- Bereich rund um den Teich, in dem trainiert wird
function Map.InPond(index: number, position: Vector3): boolean
	local at = Map.PondCFrame(index):PointToObjectSpace(position)
	return math.abs(at.X) <= 12 and at.Z >= -17.5 and at.Z <= 11 and at.Y >= -2 and at.Y <= 20
end

-- Positionen im Gehege, vom Eingang aus: Nester links und rechts vom Mittelgang, dahinter die Pets
function Map.NestOffset(nest: number): CFrame
	local side = if nest % 2 == 1 then -1 else 1
	return CFrame.new(side * (7 + (nest - 1) // 2 * 4.5), 0.6, 8)
end

function Map.SlotOffset(slot: number, columns: number): CFrame
	local column, row = (slot - 1) % columns, (slot - 1) // columns
	return CFrame.new((column - (columns - 1) / 2) * 8, 0.6, 17 + row * 8)
end

function Map.InShore(position: Vector3): boolean
	local shore = Map.Shore
	return math.abs(position.X) <= shore.HalfWidth
		and position.Z >= shore.ZMin
		and position.Z <= shore.ZMax
		and position.Y >= shore.YMin
		and position.Y <= shore.YMax
end

return Map
