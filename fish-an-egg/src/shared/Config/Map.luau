--!strict
-- Maße der Insel. Uferlinie liegt bei Z = 0, der See erstreckt sich nach +Z.
local Map = {
	WaterY = -0.8,
	LakeBedY = -4,
	LakeHalfWidth = 28, -- Wasser; daneben liegen begehbare Ufer bis zur Wand
	WallHalfWidth = 46, -- hier beginnen die Terrassen der Schlucht
	LakeLength = 340,
	HubHalfWidth = 66, -- Platz und Gehege
	HubDepth = 234,
	SeaY = -5, -- Meer rund um die Insel
	Detail = 1, -- Deko-Dichte von 0 bis 1; 0.5 spart Bauteile, falls es auf Handys ruckelt
	TerraceHeight = 12,
	TerraceDepth = 13,
	-- Z-Position des Wahrzeichens jeder Welt (Windmühle, Teehaus, Eisburg, Vulkan, Kristallhain, Sternwarte)
	Landmarks = { Meadow = 30, Sakura = 80, Snow = 132, Volcano = 188, Crystal = 242, Cosmos = 300 } :: { [string]: number },
	Spawn = Vector3.new(0, 0.3, -23),
	-- Bereich, in dem die Power-Bar automatisch startet
	Shore = { HalfWidth = 44, ZMin = -14, ZMax = 3, YMin = -2, YMax = 20 },
	Stands = {
		-- Tresen zeigt nach +Z des CFrame
		Shop = CFrame.new(-57, 0, -6) * CFrame.Angles(0, math.pi, 0),
		Sell = CFrame.new(57, 0, -6) * CFrame.Angles(0, math.pi, 0),
		Training = CFrame.new(60, 0, -23) * CFrame.Angles(0, -math.pi / 2, 0),
	},
	PlotSize = 44,
	-- Optional: Textur für den klassischen Noppen-Look, z. B. "rbxassetid://123". Leer = glatt.
	StudTexture = "",
}

function Map.PlotCFrame(index: number): CFrame
	local side = if index % 2 == 1 then -1 else 1
	local row = (index - 1) // 2
	-- LookVector (Eingang) zeigt zum Weg in der Mitte
	return CFrame.new(side * 42, 0, -54 - row * 50) * CFrame.Angles(0, side * math.pi / 2, 0)
end

Map.PlotCount = 8

-- Positionen im Plot, relativ zur Plot-Mitte (Eingang = -Z)
function Map.NestOffset(nest: number): CFrame
	return CFrame.new(-17.5 + (nest - 1) * 5, 0.6, -13)
end

function Map.SlotOffset(slot: number): CFrame
	local column = (slot - 1) % 5
	local row = (slot - 1) // 5
	return CFrame.new((column - 2) * 8, 0.6, -4 + row * 7)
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
