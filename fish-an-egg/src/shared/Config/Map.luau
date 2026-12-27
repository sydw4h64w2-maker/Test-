--!strict
-- Maße der Insel. Uferlinie liegt bei Z = 0, der See erstreckt sich nach +Z.
local ROW = 110 -- Abstand der Gehege: grösstes Gehege (60) + Teich (22) + Brutplatz (22) + Luft

local Map = {
	WaterY = -0.8,
	LakeBedY = -4,
	LakeHalfWidth = 18, -- Wasser; daneben liegen begehbare Ufer bis zur Wand
	WallHalfWidth = 46, -- hier beginnen die Terrassen der Schlucht
	LakeLength = 540,
	HubHalfWidth = 80, -- Platz und Gehege
	HubDepth = 478,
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
		Fusion = CFrame.new(68, 0, -20.4) * CFrame.Angles(0, math.pi / 2, 0), -- Vorderseite ist hier -Z
		Market = CFrame.new(-58, 0, -44),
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
	return CFrame.new(side * 16, 0, -87 - row * ROW) * CFrame.Angles(0, side * math.pi / 2, 0)
end

Map.PlotCount = 8

-- Mitte des Trainings-Teichs neben dem Gehege, auf der vom See abgewandten Seite. Der Blick (-Z) geht zum Weg.
function Map.PondCFrame(index: number): CFrame
	local side = if index % 2 == 1 then -1 else 1
	return Map.PlotCFrame(index) * CFrame.new(side * 42.5, 0, 11)
end

-- Mitte des Eingangs zum Brutplatz auf der anderen Seite des Geheges, +Z führt hinein
Map.Hatchery = { Width = 21, Depth = 23 }
function Map.HatcheryCFrame(index: number): CFrame
	local side = if index % 2 == 1 then -1 else 1
	return Map.PlotCFrame(index) * CFrame.new(side * -42.5, 0, 0)
end

-- Unsichtbare Wand am Ufer: niemand läuft in die Schlucht
Map.Barrier = { Z = 3.8, Height = 90 }

-- Upgrade-Schilder vorne neben Gehege ("Pen"), Teich ("Pond") und Brutplatz ("Hatchery"), ihre Vorderseite (-Z) zeigt zum Weg
Map.Sign = { Width = 4.2, Height = 3.96 }
function Map.SignCFrame(kind: string, index: number): CFrame
	if kind == "Pond" then
		return Map.PondCFrame(index) * CFrame.new(8.5, 2.9, -12)
	elseif kind == "Hatchery" then
		return Map.HatcheryCFrame(index) * CFrame.new(7.6, 2.9, -2)
	end
	return Map.PlotCFrame(index) * CFrame.new(11, 2.9, -2)
end

-- Bereich rund um den Teich, in dem trainiert wird
function Map.InPond(index: number, position: Vector3): boolean
	local at = Map.PondCFrame(index):PointToObjectSpace(position)
	return math.abs(at.X) <= 12 and at.Z >= -17.5 and at.Z <= 11 and at.Y >= -2 and at.Y <= 20
end

-- Nester im Brutplatz: Reihen zu vier, die mittleren zuerst; der Blick (-Z) der Eier geht zum Eingang
function Map.NestOffset(nest: number): CFrame
	local column = ({ -2.3, 2.3, -6.9, 6.9 })[(nest - 1) % 4 + 1]
	return CFrame.new(column, 0.6, 4.6 + (nest - 1) // 4 * 4.7)
end

-- Plätze der Pets im Gehege, vom Eingang aus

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
