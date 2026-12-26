--!strict
-- Baut die Map: Platz mit Ständen, Gehege, dann die Schlucht mit einer Welt nach der anderen bis zum schwarzen Loch.
-- Läuft beim Serverstart, wenn es kein workspace.Map gibt. Selbst gestalten: in Studio in der Command Bar einmal
--   require(game.ServerScriptService.Server.MapBuilder).Build()
-- ausführen, Map verändern und speichern. Danach wird deine Version benutzt.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local TextFont = require(ReplicatedStorage.Shared.TextFont)
local RodBuilder = require(ReplicatedStorage.Shared.Builders.RodBuilder)
local Scenery = require(script.Parent.Scenery)

local Map = Config.Map
local MapBuilder = {}

local rgb = Color3.fromRGB
local vec = Vector3.new
local cf = CFrame.new
local box = Scenery.Box
local DARK, WHITE, GOLD = rgb(14, 12, 22), rgb(255, 255, 255), rgb(255, 196, 48)
local BOTTOM = Map.SeaY - 8
local FAR = Map.LakeLength + 32 -- hinter der letzten Zone steht das schwarze Loch

local function studs(part: BasePart)
	if Map.StudTexture ~= "" then
		local texture = Instance.new("Texture")
		texture.Texture = Map.StudTexture
		texture.Face = Enum.NormalId.Top
		texture.StudsPerTileU = 4
		texture.StudsPerTileV = 4
		texture.Transparency = 0.6
		texture.Parent = part
	end
end

local function biomeAt(z: number): (string, Scenery.Biome)
	local id = Config.Zones[1].Id
	for _, zone in Config.Zones do
		if z >= zone.From then
			id = zone.Id
		end
	end
	return id, Scenery.Biomes[id]
end

-- Z-Position des Wahrzeichens: Mitte der Welt
local middle: { [string]: number } = {}
for _, zone in Config.Zones do
	middle[zone.Id] = (zone.From + zone.To) / 2 + 2
end

------------------------------------------------------------------- Terrassenwände

-- origin: Fusslinie der Wand; +X läuft an der Wand entlang, +Z zeigt von der Schlucht weg
local function terraces(ground: Instance, decor: Instance, origin: CFrame, length: number, random: Random, plain: boolean)
	local count = math.ceil(length / 10)
	local width = length / count
	local depth, height = Map.TerraceDepth, Map.TerraceHeight
	for segment = 0, count - 1 do
		local x = -length / 2 + width * (segment + 0.5)
		local z = (origin * cf(x, 0, 0)).Position.Z
		local id, biome = biomeAt(z)
		local landmarkZ = middle[id]
		local nearLandmark = not plain and z > 0 and math.abs(z - landmarkZ) < 9
		for tier = 0, if plain then 1 else 2 do
			local top = height * (tier + 1)
			local front = origin * cf(x, 0, depth * tier)
			local cap, rock = biome.Cap[(segment + tier) % 2 + 1], biome.Rock[(segment + tier) % 2 + 1]
			-- hinter der ersten Stufe liegt die nächste Wand, darunter muss nichts gebaut werden
			local low = if tier == 0 then BOTTOM else top - height - 2
			box(ground, vec(width, top - 1.6 - low, depth), front * cf(0, (top - 1.6 + low) / 2, depth / 2), rock)
			studs(box(ground, vec(width, 1.6, depth + 0.5), front * cf(0, top - 0.8, depth / 2 - 0.25), cap))
			Scenery.Wall(ground, front * cf(0, top - height, 0), id, (segment + tier) % 2 + 1, tier > 0)
			if tier > 0 and not plain and random:NextNumber() < 0.4 * Map.Detail then
				Scenery.Ivy(decor, front * cf(random:NextNumber(-3, 3), top - 1, -0.5), id, random:NextNumber(0.9, 1.3))
			end
			if tier == 0 and not plain then
				if segment % 2 == 1 then
					Scenery.Door(decor, front * cf(0, 0, -1.1), id)
					Scenery.Ivy(decor, front * cf(-4.4, height - 0.8, -0.9), id, 1)
					Scenery.Lantern(decor, front * cf(width / 2 + 0.5, 0, -2.4), segment % 4 == 1, biome.Post)
				elseif id == "Volcano" and segment % 4 == 0 then
					Scenery.Fall(decor, front * cf(0, 0, -1.5), top, { rgb(255, 96, 16), rgb(255, 176, 40), rgb(255, 128, 24) })
				elseif id == "Meadow" and segment == 2 then
					Scenery.Fall(decor, front * cf(0, 0, -1.5), top, { rgb(120, 214, 255), rgb(214, 246, 255), rgb(84, 190, 255) })
				else
					if id == "Sakura" then
						Scenery.Banner(decor, front)
					end
					Scenery.Ivy(decor, front * cf(if id == "Sakura" then 3.6 else random:NextNumber(-2, 2), top - 0.8, -0.4), id, 1.15)
				end
			end
			-- Bewuchs
			if not (tier == 0 and nearLandmark) and random:NextNumber() < (if plain then 0.45 else 0.7) * Map.Detail then
				local spot = front * cf(random:NextNumber(-3, 3), top, depth * random:NextNumber(0.42, 0.62))
				biome.Trees[random:NextInteger(1, #biome.Trees)](decor, spot, random:NextNumber(0.8, 1.15), random)
			elseif not (tier == 0 and nearLandmark) and random:NextNumber() < Map.Detail then
				local spot = front * cf(random:NextNumber(-3, 3), top, depth * 0.4)
				biome.Small[random:NextInteger(1, #biome.Small)](decor, spot, random:NextNumber(0.8, 1.2), random)
			end
		end
	end
end

local function canyon(ground: Instance, decor: Instance, random: Random)
	local wall, hub = Map.WallHalfWidth, Map.HubHalfWidth
	for _, side in { -1, 1 } do
		local turn = CFrame.Angles(0, side * math.pi / 2, 0)
		terraces(ground, decor, cf(side * wall, 0, FAR / 2) * turn, FAR, random, false)
		terraces(ground, decor, cf(side * hub, 0, -Map.HubDepth / 2) * turn, Map.HubDepth, random, true)
		-- hohe Erdwand links und rechts vom Eingang, davor stehen die Stände
		local top = Map.TerraceHeight * 2 + 3
		for index = 0, math.ceil((hub + Map.TerraceDepth - wall) / 8.4) - 1 do
			local x = side * (wall + 4.2 + index * 8.4)
			local rock = Scenery.Biomes.Meadow.Rock[index % 2 + 1]
			box(ground, vec(8.4, top - BOTTOM, 6), vec(x, (top + BOTTOM) / 2, 3), rock)
			box(ground, vec(8.4, 1.8, 7), vec(x, top + 0.9, 2.7), Scenery.Biomes.Meadow.Cap[index % 2 + 1])
			Scenery.Wall(ground, cf(x, top - Map.TerraceHeight + 1.6, 0), "Meadow", index % 2 + 1, true)
			for tier = 0, 1 do
				for column = 0, 2 do
					local tall = random:NextNumber(5, 11)
					box(ground, vec(random:NextNumber(1.6, 2.9), tall, 0.5), vec(x + (column - 1) * 2.8, tall / 2 + tier * 5, -0.15), rock:Lerp(DARK, random:NextNumber(0.02, 0.16)), { Ghost = true, Shadow = false })
				end
			end
			if index % 2 == 1 then
				Scenery.Biomes.Meadow.Trees[index % 4 + 1](decor, cf(x, top + 1.8, 4), 1, random)
			end
		end
		-- Wahrzeichen jeder Welt auf der ersten Terrasse, Pfeiler an den Grenzen
		for index, zone in Config.Zones do
			local spot = cf(side * (wall + Map.TerraceDepth * 0.5), Map.TerraceHeight, middle[zone.Id]) * turn
			Scenery.Landmarks[zone.Id](decor, spot, random)
			Scenery.GatePillar(decor, cf(side * (wall - 2.4), 0, if index == 1 then -2 else zone.From), Scenery.Biomes[zone.Id].Floor[2])
		end
	end
	terraces(ground, decor, cf(0, 0, -Map.HubDepth) * CFrame.Angles(0, math.pi, 0), (hub + Map.TerraceDepth * 2) * 2, random, true)
end

------------------------------------------------------------------- Boden

local function lawn(parent: Instance)
	local floor = Scenery.Biomes.Meadow.Floor
	local columns, rows = 14, 22
	local start = -32
	local width, depth = Map.HubHalfWidth * 2 / columns, (Map.HubDepth + start) / rows
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			local spot = vec(-Map.HubHalfWidth + width * (column + 0.5), -6, start - depth * (row + 0.5))
			studs(box(parent, vec(width, 12, depth), spot, floor[(column + row) % 2 + 1]))
		end
	end
	-- kleine Graspixel lockern die Kacheln auf
	local random = Random.new(9)
	for _ = 1, 230 do
		local size = random:NextInteger(1, 3) * 0.7
		box(parent, vec(size, 0.1, size), vec(random:NextNumber(9, Map.HubHalfWidth - 2) * (if random:NextInteger(1, 2) == 1 then 1 else -1), 0.05, random:NextNumber(6 - Map.HubDepth, -34)), floor[1]:Lerp(if random:NextInteger(1, 2) == 1 then WHITE else DARK, 0.16), { Ghost = true, Shadow = false })
	end
	-- Weg durch die Gehege-Reihen
	for index = 0, (Map.HubDepth - 36) // 4 do
		box(parent, vec(16, 0.3, 4), vec(0, 0.12, -34 - index * 4), if index % 2 == 0 then rgb(196, 134, 74) else rgb(172, 112, 60))
	end
end

-- Heller Steinplatz zwischen Gehegen und See
local function plaza(parent: Instance, decor: Instance)
	local random = Random.new(5)
	local GHOST = { Ghost = true, Shadow = false }
	local stones = { rgb(150, 178, 224), rgb(172, 196, 236), rgb(196, 214, 244), rgb(136, 164, 214) }
	-- Schneedecke, darin Wege aus kleinem Kopfsteinpflaster
	box(parent, vec(Map.HubHalfWidth * 2, 12, 32), vec(0, -6, -16), rgb(204, 220, 246))
	local function cobbles(x0: number, x1: number, z0: number, z1: number)
		local rows = math.floor((z1 - z0) / 2.6 + 0.5)
		local depth = (z1 - z0) / rows
		for row = 0, rows - 1 do
			local x = x0 - random:NextNumber(0, 2)
			while x < x1 do
				local width = random:NextNumber(2.2, 3.8)
				if random:NextNumber() < 0.93 then
					box(parent, vec(width - 0.25, 0.2, depth - 0.25), vec(x + width / 2, 0.08, z0 + depth * (row + 0.5)), stones[random:NextInteger(1, #stones)], GHOST)
				end
				x += width
			end
		end
	end
	cobbles(4 - Map.HubHalfWidth, Map.HubHalfWidth - 4, -20.5, -12.5)
	cobbles(-11, 11, -12.5, -1.4)
	cobbles(-11, 11, -32, -20.5)
	-- Schneehaufen, Eisbrocken und Tannen am Rand
	for index = 1, 14 do
		local side = if index % 2 == 0 then 1 else -1
		local spot = vec(side * random:NextNumber(16, 62), 0.1, if index < 8 then random:NextNumber(-31, -23) else random:NextNumber(-11, -9))
		local size = random:NextNumber(3, 6)
		box(decor, vec(size, 0.5, size * 0.7), spot, rgb(222, 234, 252), GHOST)
		box(decor, vec(size * 0.6, 0.9, size * 0.45), spot, rgb(234, 242, 255), GHOST)
	end
	for _, side in { -1, 1 } do
		Scenery.Biomes.Snow.Trees[1](decor, cf(side * (Map.HubHalfWidth - 5), 0, -29), 0.62, random)
		Scenery.Crystals({ rgb(120, 200, 255), rgb(170, 228, 255), rgb(90, 170, 250) }, 4)(decor, cf(side * 66, 0, -29.5), 0.6, random)
		-- Blumenkisten
		box(decor, vec(6, 1.5, 2), vec(side * 38, 0.75, -4), rgb(134, 82, 44))
		box(decor, vec(5.6, 0.5, 1.6), vec(side * 38, 1.5, -4), WHITE, GHOST)
		for index = 0, 5 do
			box(decor, vec(0.8, 0.8, 0.8), vec(side * 38 - 2.4 + index * 0.95, 2 + index % 2 * 0.3, -4 + (index % 3 - 1) * 0.4), if index % 3 == 0 then rgb(236, 52, 60) elseif index % 3 == 1 then rgb(255, 206, 70) else rgb(70, 180, 70), GHOST)
		end
	end
	-- Trainingsmatten mit Hantel
	for index, color in { rgb(60, 130, 245), rgb(170, 70, 240), rgb(255, 150, 30) } do
		local mat = cf(33 + index * 6.2, 0, if index % 2 == 0 then -16.5 else -23.5)
		for ring, info in { { 3.4, color }, { 2.9, WHITE }, { 2.6, rgb(30, 44, 96) } } :: { { any } } do
			box(decor, vec(0.2, info[1] * 2, info[1] * 2), mat * cf(0, 0.15 + ring * 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), info[2], { Ghost = true, Shadow = false, Shape = Enum.PartType.Cylinder })
		end
		box(decor, vec(2.6, 0.12, 0.5), mat * cf(0, 0.42, 0), GOLD, GHOST)
		for _, x in { -1.3, 1.3 } do
			box(decor, vec(0.6, 0.12, 1.9), mat * cf(x, 0.42, 0), GOLD, GHOST)
		end
	end
	-- Mosaik mit goldenem Ei, eingefasst von zwei Steinkränzen
	local center = cf(0, 0, -23)
	for index, info in { { 9.4, rgb(110, 138, 194) }, { 6.4, rgb(30, 104, 226) }, { 4.6, rgb(52, 146, 246) } } :: { { any } } do
		local disc = box(decor, vec(0.2, info[1] * 2, info[1] * 2), center * cf(0, 0.12 + index * 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), info[2], { Ghost = true, Shadow = false, Shape = Enum.PartType.Cylinder })
		disc.Name = "Mosaic"
	end
	for index = 0, 27 do
		box(decor, vec(1.75, 0.1, 1.25), center * CFrame.Angles(0, index * math.pi / 14, 0) * cf(0, 0.24, 8.6), stones[index % 3 + 1]:Lerp(WHITE, 0.2), GHOST)
		if index % 14 < 12 then
			box(decor, vec(1.6, 0.1, 1.1), center * CFrame.Angles(0, (index % 14 + (index // 14) * 12) * math.pi / 12, 0) * cf(0, 0.26, 7.1), if index % 2 == 0 then WHITE else rgb(150, 196, 250), GHOST)
		end
	end
	for index = 0, 11 do
		box(decor, vec(1, 0.1, 1), center * CFrame.Angles(0, index * math.pi / 6, 0) * cf(0, 0.4, 5.4) * CFrame.Angles(0, math.pi / 4, 0), if index % 3 == 0 then GOLD else rgb(130, 220, 255), { Ghost = true, Shadow = false, Neon = index % 3 == 0 })
	end
	for index, width in { 2, 3.4, 4.2, 4.2, 3.6, 2.6, 1.4 } do
		box(decor, vec(width, 0.1, 0.9), center * cf(0, 0.42, -3 + index * 0.85), if index == 3 or index == 5 then WHITE else GOLD, { Ghost = true, Shadow = false })
	end

	for _, side in { -1, 1 } do
		for _, spot in { vec(14, 0, -28), vec(14, 0, -16.5), vec(44, 0, -28) } do
			Scenery.StreetLamp(decor, cf(spot.X * side, 0, spot.Z))
		end
		Scenery.Bench(decor, cf(side * 26, 0, -28) * CFrame.Angles(0, math.pi, 0))
		Scenery.CandyCane(decor, cf(side * 47.5, 0, -5) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0))
	end
	Scenery.Snowman(decor, cf(-36, 0, -28.5) * CFrame.Angles(0, math.pi, 0))
	Scenery.Snowman(decor, cf(36, 0, -28.5) * CFrame.Angles(0, math.pi, 0))
	-- leuchtende Uferlinie: ab hier wird geangelt
	box(decor, vec(Map.WallHalfWidth * 2, 0.5, 1.6), vec(0, 0.1, -0.6), rgb(255, 214, 40), { Neon = true, Ghost = true, Shadow = false })
	box(decor, vec(Map.WallHalfWidth * 2 - 12, 0.12, 0.8), vec(0, 0.14, -14), rgb(255, 226, 110), { Neon = true, Ghost = true, Shadow = false })
end

local function sea(parent: Instance)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local water = box(parent, vec(2000, 2, 2000), vec(x * 1000, Map.SeaY - 1, z * 1000 + 60), rgb(52, 190, 240), { Ghost = true, Shadow = false })
			water.Name = "Sea"
			water.Reflectance = 0.05
		end
	end
end

local function zoneSign(parent: Instance, zone: any, z: number)
	for _, side in { -1, 1 } do
		local at = vec(side * (Map.WallHalfWidth - 7.5), 0, z + 5)
		box(parent, vec(1, 9, 1), at + vec(0, 4.5, 0), rgb(120, 80, 50))
		local board = box(parent, vec(9.4, 4, 0.8), at + vec(0, 9.5, 0), rgb(248, 226, 176))
		box(parent, vec(10.6, 5.2, 0.6), at + vec(0, 9.5, 0.2), rgb(150, 98, 52))
		box(parent, vec(10.6, 0.7, 1), at + vec(0, 12, 0), zone.Water)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.94, 0.9)
		label.Position = UDim2.fromScale(0.03, 0.05)
		label.BackgroundTransparency = 1
		label.FontFace = TextFont
		label.TextScaled = true
		label.TextColor3 = WHITE
		label.TextStrokeTransparency = 0
		label.Text = `{zone.Icon} {zone.Name}\nab {zone.From} m`
		label.Parent = gui
	end
end

------------------------------------------------------------------- See

-- Gewundenes Leuchtband auf dem Wasser (Lava, Sternenpfad, Eisrinne)
local function stream(parent: Instance, center: number, from: number, to: number, width: number, colors: { Color3 }, phase: number)
	local step = 2
	local index = 0
	for z = from + step / 2, to - step / 2, step do
		index += 1
		local x = center + math.floor(math.sin(z / 9 + phase) * 7 + 0.5) * 0.6
		box(parent, vec(width, 0.3, step + 0.1), vec(x, Map.WaterY + 0.12, z), colors[index % #colors + 1], { Neon = true, Ghost = true, Shadow = false })
	end
end

local function lake(ground: Instance, decor: Instance, random: Random)
	local half, wall = Map.LakeHalfWidth, Map.WallHalfWidth
	for index, zone in Config.Zones do
		local biome = Scenery.Biomes[zone.Id]
		local last = index == #Config.Zones
		local to = if last then FAR else zone.To
		local length, z = to - zone.From, (zone.From + to) / 2
		-- Schachbrett am Grund schimmert durchs Wasser
		local rows = math.floor(length / 11 + 0.5)
		for row = 0, rows - 1 do
			for column = 0, 3 do
				local spot = vec(-half + half / 2 * (column + 0.5), Map.LakeBedY - 4, zone.From + length / rows * (row + 0.5))
				box(ground, vec(half / 2, 8, length / rows), spot, biome.Water[(row + column) % 2 + 1])
			end
			-- begehbare Ufer
			for _, side in { -1, 1 } do
				for column = 0, 2 do
					local width = (wall - half) / 3
					local spot = vec(side * (half + width * (column + 0.5)), (BOTTOM + 0.05) / 2, zone.From + length / rows * (row + 0.5))
					studs(box(ground, vec(width, 0.05 - BOTTOM, length / rows), spot, biome.Floor[(row + column) % 2 + 1]))
				end
				-- Bodenpixel und Trittsteine
				for _ = 1, 9 do
					local size = random:NextInteger(1, 4) * 0.5
					local spot = vec(side * random:NextNumber(half + 1, wall - 1), 0.06 + random:NextNumber(0, 0.05), zone.From + length / rows * (row + random:NextNumber()))
					box(ground, vec(size, 0.1, size), spot, biome.Floor[1]:Lerp(if random:NextInteger(1, 2) == 1 then WHITE else DARK, 0.2), { Ghost = true, Shadow = false })
				end
				local function spotAt(x: number, along: number): CFrame
					return cf(side * (half + x), 0, zone.From + length / rows * (row + along)) * CFrame.Angles(0, side * math.pi / 2, 0)
				end
				if row % 2 == 0 then
					for _ = 1, 3 do
						local size = random:NextNumber(1.3, 2.2)
						box(ground, vec(0.2, size, size), spotAt(13 + random:NextNumber(-2, 2), random:NextNumber()) * cf(0, random:NextNumber(0.03, 0.1), 0) * CFrame.Angles(0, 0, math.pi / 2), biome.Stone, { Ghost = true, Shadow = false, Shape = Enum.PartType.Cylinder })
					end
				end
				-- nahe am Wasser ein junger Baum, davor und dahinter Kleines
				if row > 0 and row < rows - 1 and zone.Id ~= "Sakura" or zone.Id == "Sakura" and row == 2 then
					biome.Trees[random:NextInteger(1, 3)](decor, spotAt(random:NextNumber(3, 6), random:NextNumber(0.3, 0.7)), random:NextNumber(0.4, 0.6), random)
				end
				biome.Small[random:NextInteger(1, #biome.Small)](decor, spotAt(random:NextNumber(3, 9), 0.05), random:NextNumber(0.6, 0.9), random)
				biome.Small[random:NextInteger(1, #biome.Small)](decor, spotAt(random:NextNumber(17, 22), random:NextNumber(0.2, 0.8)), random:NextNumber(0.6, 0.95), random)
			end
		end
		local depth = Map.WaterY - Map.LakeBedY
		local water = box(ground, vec(half * 2, depth, length), vec(0, Map.LakeBedY + depth / 2, z), biome.Water[2], { Ghost = true, Transparency = 0.55, Shadow = false })
		water.Name = "Water"
		water.Reflectance = 0.1
		if index > 1 then
			zoneSign(decor, zone, zone.From)
			for buoy = -4, 4 do
				local at = vec(buoy * (half - 2) / 4, Map.WaterY, zone.From)
				box(decor, vec(1.6, 1.1, 1.6), at, if buoy % 2 == 0 then rgb(255, 70, 70) else WHITE, { Ghost = true })
				box(decor, vec(0.6, 1.2, 0.6), at + vec(0, 1, 0), GOLD, { Ghost = true, Neon = true })
			end
		end
		local air = biome.Air
		Scenery.Air(decor, vec(0, 14, z), vec(wall * 2, 26, length), air.Colors, 14, air.Fall)
		if biome.Float then
			for _ = 1, 8 do
				biome.Float(decor, cf(random:NextNumber(-half + 4, half - 4), Map.WaterY - 0.3, random:NextNumber(zone.From + 6, zone.To - 5)), random:NextNumber(0.7, 1.1), random)
			end
		elseif zone.Id == "Meadow" or zone.Id == "Sakura" or zone.Id == "Desert" then
			for _ = 1, 9 do
				local at = vec(random:NextNumber(-half + 5, half - 5), Map.WaterY + random:NextNumber(0.02, 0.18), random:NextNumber(zone.From + 8, zone.To - 5))
				box(decor, vec(3, 0.2, 2.2), at, rgb(70, 190, 70), { Ghost = true, Shadow = false })
				box(decor, vec(1, 0.7, 1), at + vec(0.3, 0.4, 0), if zone.Id == "Meadow" then rgb(255, 160, 205) else WHITE, { Ghost = true, Shadow = false })
			end
		elseif zone.Id == "Snow" then
			for _ = 1, 9 do
				local at = vec(random:NextNumber(-half + 6, half - 6), Map.WaterY + random:NextNumber(0.05, 0.3), random:NextNumber(zone.From + 6, zone.To - 6))
				box(decor, vec(random:NextNumber(4, 9), 0.5, random:NextNumber(4, 8)), at, rgb(236, 248, 255), { Ghost = true, Shadow = false })
			end
		elseif zone.Id == "Volcano" then
			local lava = { rgb(255, 92, 16), rgb(255, 150, 30), rgb(255, 196, 60), rgb(255, 120, 20) }
			stream(decor, -9, zone.From, zone.To, 5, lava, 0)
			stream(decor, 9, zone.From, zone.To, 5, lava, 2)
		elseif zone.Id == "Crystal" then
			-- Lichtsäulen
			for beam = 0, 5 do
				local color = if beam % 2 == 0 then rgb(110, 236, 255) else rgb(255, 130, 240)
				box(decor, vec(0.7, 70, 0.7), vec((if beam % 2 == 0 then -1 else 1) * (half + 6), 35, zone.From + 6 + beam * 8.6), color, { Neon = true, Ghost = true, Shadow = false, Transparency = 0.45 })
			end
		elseif last then
			Scenery.Comet(decor, cf(-22, 58, zone.From + 26) * CFrame.Angles(0.4, 0.9, 0), rgb(110, 230, 255))
			Scenery.Comet(decor, cf(26, 66, zone.From + 48) * CFrame.Angles(0.4, -0.8, 0), rgb(255, 120, 236))
			for _, side in { -1, 1 } do
				Scenery.Crystals({ rgb(126, 60, 240), rgb(170, 90, 255), rgb(255, 100, 230) }, 7)(decor, cf(side * 37, 0, FAR - 9), 3, random)
			end
			stream(decor, -3, zone.From, to, 1.6, { rgb(255, 90, 235), rgb(255, 170, 250), rgb(120, 230, 255) }, 1)
			stream(decor, 1, zone.From, to, 1, { rgb(150, 90, 255), rgb(120, 230, 255) }, 1)
		end
	end
	-- Torii im Kirschblüten-See, Planeten und Sterne über dem Kosmos
	Scenery.SkyKoi(decor, cf(0, 25, 80), 15)
	Scenery.Torii(decor, cf(-37, 0, 68))
	Scenery.Torii(decor, cf(37, 0, 92))
	for _, info in { { -30, 40, 15, 6, rgb(130, 60, 230), rgb(255, 110, 230) }, { 34, 48, 30, 8, rgb(110, 60, 240), rgb(90, 230, 255) }, { 14, 62, -8, 4, rgb(255, 180, 50), rgb(255, 226, 90) } } :: { { any } } do
		Scenery.Planet(decor, cf(info[1], info[2], Config.Zones[#Config.Zones].From + info[3]), info[4], info[5], info[6])
	end
	-- schwarze Rückwand mit Sternen und dem schwarzen Loch
	box(ground, vec(wall * 2 + 90, 110, 4), vec(0, 40, FAR + 2), rgb(8, 5, 20))
	for _ = 1, 60 do
		local size = random:NextNumber(0.4, 1.1)
		box(decor, vec(size, size, 0.3), vec(random:NextNumber(-85, 85), random:NextNumber(8, 92), FAR - 0.2), if random:NextInteger(1, 3) == 1 then rgb(190, 140, 255) else WHITE, { Neon = true, Ghost = true, Shadow = false })
	end
	Scenery.BlackHole(decor, cf(0, 36, FAR - 15))
end

------------------------------------------------------------------- Stände und Steg

local function stand(parent: Instance, name: string, origin: CFrame, color: Color3, title: string, panel: string)
	local model = Instance.new("Model")
	model.Name = name
	local at = vec(0, 0, 0) -- lokal gebaut, am Ende an den Platz gedreht
	-- Tresen zeigt nach +Z
	local wood, plank, beam = rgb(140, 84, 44), rgb(176, 112, 60), rgb(92, 54, 32)
	local GHOST = { Ghost = true, Shadow = false }
	box(model, vec(13.6, 0.6, 8), vec(0, 0.3, 0), beam)
	for index = 0, 5 do
		box(model, vec(2, 3.2, 2), vec(-5 + index * 2, 2, 2.4), if index % 2 == 0 then wood else plank)
		box(model, vec(2, 8, 0.8), vec(-5 + index * 2, 4.4, -3.4), if index % 2 == 0 then beam else wood)
	end
	box(model, vec(13.2, 0.5, 3), vec(0, 3.8, 2.5), rgb(214, 152, 88))
	for _, x in { -6.1, 6.1 } do
		box(model, vec(1, 9.4, 1), vec(x, 4.9, 3.2), beam)
		box(model, vec(1, 9.4, 1), vec(x, 4.9, -3.2), beam)
		box(model, vec(0.8, 3, 6), vec(x, 2, 0), wood)
		-- Laternen an den Pfosten
		box(model, vec(1, 1.3, 1), vec(x, 6.4, 4.3), rgb(255, 214, 110), { Neon = true, Ghost = true, Shadow = false })
		box(model, vec(1.4, 0.4, 1.4), vec(x, 7.2, 4.3), DARK, GHOST)
	end
	-- Auslage
	for index = 0, 3 do
		local x = -4.8 + index * 1.25 + (if index > 1 then 5 else 0)
		box(model, vec(1, 1.1, 1), vec(x, 4.6, 3), if index % 2 == 0 then color else GOLD, GHOST)
		box(model, vec(0.7, 0.5, 0.7), vec(x, 5.4, 3), WHITE, GHOST)
	end
	-- gestreifte Markise in zwei Knicken mit Bogenkante und Schnee
	for index = 0, 7 do
		local shade = if index % 2 == 0 then color else rgb(236, 238, 246)
		local x = -6.3 + index * 1.8
		local upper = CFrame.new(x, 11, -1) * CFrame.Angles(math.rad(12), 0, 0)
		local lower = CFrame.new(x, 9.5, 4) * CFrame.Angles(math.rad(34), 0, 0)
		box(model, vec(1.8, 0.6, 6.4), upper, shade)
		box(model, vec(1.8, 0.6, 4.6), lower, shade)
		box(model, vec(1.8, 1, 0.4), vec(x, 7.8, 5.9), shade, GHOST)
		box(model, vec(1.1, 0.5, 0.4), vec(x, 7.1, 5.9), shade, GHOST)
		box(model, vec(1.8, 0.5, 2 + index % 3 * 0.8), upper * CFrame.new(0, 0.45, -1.6), rgb(226, 236, 252), GHOST)
	end
	-- Verkäufer
	box(model, vec(2.4, 2.6, 1.4), at + vec(0, 4.2, -0.6), color)
	box(model, vec(1.9, 1.9, 1.9), at + vec(0, 6.4, -0.6), rgb(255, 214, 170))
	box(model, vec(2.3, 0.7, 2.3), at + vec(0, 7.5, -0.6), color:Lerp(DARK, 0.3))
	box(model, vec(2.3, 0.3, 1), at + vec(0, 7.25, 0.8), color:Lerp(DARK, 0.3))
	box(model, vec(0.3, 0.45, 0.1), at + vec(0.45, 6.5, 0.38), DARK)
	box(model, vec(0.3, 0.45, 0.1), at + vec(-0.45, 6.5, 0.38), DARK)
	box(model, vec(0.8, 0.2, 0.1), at + vec(0, 5.9, 0.38), rgb(190, 80, 80))

	local counter = box(model, vec(1, 1, 1), at + vec(0, 4.4, 3.5), WHITE, { Transparency = 1, Ghost = true })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Öffnen"
	prompt.ObjectText = title
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Panel", panel)
	prompt.Parent = counter

	-- Holzschild über der Markise
	box(model, vec(12.6, 3.6, 0.7), vec(0, 13.2, 2.6), rgb(134, 82, 44))
	local board = box(model, vec(11.8, 2.8, 0.9), vec(0, 13.2, 2.6), color:Lerp(DARK, 0.25))
	box(model, vec(13, 0.8, 1.6), vec(0, 15.2, 2.6), WHITE)
	for index = 0, 5 do
		box(model, vec(1.6, 0.6 + index % 3 * 0.4, 0.4), vec(-5.2 + index * 2.1, 14.6, 3.2), WHITE, { Ghost = true, Shadow = false })
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.8)
	label.Position = UDim2.fromScale(0.03, 0.1)
	label.BackgroundTransparency = 1
	label.FontFace = TextFont
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.Text = title
	label.Parent = gui
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = origin * part.CFrame
		end
	end
	model.Parent = parent
end

local function dock(parent: Instance)
	for index = 0, 9 do
		box(parent, vec(10, 0.6, 1.3), vec(0, 0.3, -11.5 + index * 1.5), if index % 2 == 0 then rgb(186, 134, 84) else rgb(168, 118, 72))
	end
	for _, x in { -5.2, 5.2 } do
		for _, z in { -11, -3, 2.4 } do
			box(parent, vec(1, 5, 1), vec(x, 1, z), rgb(118, 80, 50))
			box(parent, vec(1.2, 0.5, 1.2), vec(x, 3.7, z), rgb(255, 235, 150), { Neon = true })
		end
	end
end

-- Ausgestellte Angeln im Shop: Id -> Standpunkt
local displays: { [string]: Vector3 } = {}

local function showRod(map: Instance, id: string)
	local rod = RodBuilder.Build(id, 0.9)
	rod.Name = "Display" .. id
	rod:PivotTo(cf(displays[id]))
	rod.Parent = map
	CollectionService:AddTag(rod, "FishingRod")
end

-- Tauscht die grobe Angel gegen die feine, sobald ihre Vorlage fertig ist
function MapBuilder.RefreshRod(templateId: string)
	local map = Workspace:FindFirstChild("Map")
	for id in displays do
		local old = map and map:FindFirstChild("Display" .. id)
		if old and RodBuilder.TemplateId(id) == templateId then
			old:Destroy()
			showRod(map :: Instance, id)
		end
	end
end

function MapBuilder.Build(): Folder
	local random = Random.new(42)
	local map = Instance.new("Folder")
	map.Name = "Map"
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map

	Scenery.Prepare()
	lawn(ground)
	plaza(ground, decor)
	canyon(ground, decor, random)
	lake(ground, decor, random)
	sea(ground)
	dock(decor)
	Scenery.Air(decor, vec(0, 22, -18), vec(130, 36, 44), { WHITE, rgb(210, 232, 255) }, 26, -0.35)
	stand(map, "Shop", Map.Stands.Shop, rgb(240, 120, 40), "🎣 ANGEL-SHOP", "Shop")
	stand(map, "Sell", Map.Stands.Sell, rgb(40, 180, 80), "💰 VERKAUF", "Sell")
	stand(map, "Training", Map.Stands.Training, rgb(60, 130, 245), "💪 TRAINING", "Training")
	-- Ausstellungsstücke gegenüber vom Training
	for index, id in { "Glacier", "Aurora", "Supernova" } do
		local at = vec(-60, 0, -12.5 - index * 5)
		box(map, vec(3, 1.4, 3), at + vec(0, 0.7, 0), rgb(245, 240, 230))
		box(map, vec(3.4, 0.3, 3.4), at + vec(0, 1.5, 0), GOLD)
		displays[id] = at + vec(0, 3.4, 0)
		showRod(map, id)
	end
	-- Wolken
	for index = 1, 14 do
		local side = if index % 2 == 0 then -1 else 1
		local at = vec(side * random:NextNumber(170, 380), random:NextNumber(90, 150), random:NextNumber(-260, 520))
		local s = random:NextNumber(0.8, 2)
		for _, piece in { { 34, 8, 18, 0 }, { 20, 8, 14, 6 }, { 14, 6, 24, -3 } } do
			box(decor, vec(piece[1], piece[2], piece[3]) * s, at + vec(piece[4], piece[4] / 2, piece[4]) * s, WHITE, { Ghost = true, Shadow = false, Transparency = 0.15 })
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = vec(12, 0.4, 12)
	spawn.CFrame = CFrame.lookAt(Map.Spawn, Map.Spawn + vec(0, 0, 10))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = map

	map.Parent = Workspace
	return map
end

return MapBuilder
