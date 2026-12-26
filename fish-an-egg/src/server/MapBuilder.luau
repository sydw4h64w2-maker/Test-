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

------------------------------------------------------------------- Terrassenwände

-- origin: Fusslinie der Wand; +X läuft an der Wand entlang, +Z zeigt von der Schlucht weg
local function terraces(ground: Instance, decor: Instance, origin: CFrame, length: number, random: Random, plain: boolean)
	local count = math.floor(length / 10 + 0.5)
	local width = length / count
	local depth, height = Map.TerraceDepth, Map.TerraceHeight
	for segment = 0, count - 1 do
		local x = -length / 2 + width * (segment + 0.5)
		local z = (origin * cf(x, 0, 0)).Position.Z
		local id, biome = biomeAt(z)
		local landmarkZ = Map.Landmarks[id]
		local nearLandmark = not plain and z > 0 and math.abs(z - landmarkZ) < 9
		for tier = 0, 2 do
			local top = height * (tier + 1)
			local front = origin * cf(x, 0, depth * tier)
			local cap, rock = biome.Cap[(segment + tier) % 2 + 1], biome.Rock[(segment + tier) % 2 + 1]
			-- hinter der ersten Stufe liegt die nächste Wand, darunter muss nichts gebaut werden
			local low = if tier == 0 then BOTTOM else top - height - 2
			box(ground, vec(width, top - 1.6 - low, depth), front * cf(0, (top - 1.6 + low) / 2, depth / 2), rock)
			studs(box(ground, vec(width, 1.6, depth + 0.5), front * cf(0, top - 0.8, depth / 2 - 0.25), cap))
			-- Relief: senkrechte Erdplatten oder waagrechte Steinlagen
			for _ = 1, 2 do
				local tint = rock:Lerp(if random:NextInteger(1, 2) == 1 then WHITE else DARK, 0.13)
				if biome.Bricks then
					box(ground, vec(random:NextNumber(4, width), 1.5, 0.5), front * cf(0, top - height + 1 + random:NextInteger(0, 4) * 1.9, -0.2), tint, { Ghost = true, Shadow = false })
				else
					local tall = random:NextNumber(3, 8)
					box(ground, vec(random:NextNumber(1.4, 3), tall, 0.5), front * cf(random:NextNumber(-3.4, 3.4), top - height + tall / 2, -0.2), tint, { Ghost = true, Shadow = false })
				end
			end
			-- Kante tropft in Stufen über die Wand
			for column = 0, 3 do
				local drop = random:NextInteger(0, 3) * 1.1
				if drop > 0 then
					box(ground, vec(width / 4, drop, 0.7), front * cf((column - 1.5) * width / 4, top - 1.6 - drop / 2, -0.3), biome.Cap[column % 2 + 1], { Ghost = true, Shadow = false })
				end
			end
			-- Ranken und Blütentrauben
			if biome.Vine and random:NextNumber() < 0.3 then
				local spot = front * cf(random:NextNumber(-3, 3), top - 2, -0.9)
				for index = 0, 3 do
					box(decor, vec(2.6 - index * 0.5, 1.3, 0.7), spot * cf(index % 2 * 0.5, -index * 1.35, 0), (biome.Vine :: Color3):Lerp(WHITE, index * 0.1), { Ghost = true, Shadow = false })
				end
			end
			if tier == 0 and not plain then
				if segment % 3 == 1 then
					Scenery.Door(decor, front, biome.Door)
				elseif segment % 3 == 2 then
					Scenery.Lantern(decor, front * cf(-width / 2 + 1, 0, -1), segment % 2 == 0)
					if id == "Sakura" then
						Scenery.Banner(decor, front)
					end
				end
			end
			-- Bewuchs
			if not (tier == 0 and nearLandmark) and random:NextNumber() < 0.62 then
				local spot = front * cf(random:NextNumber(-3, 3), top, depth * random:NextNumber(0.42, 0.62))
				biome.Trees[random:NextInteger(1, #biome.Trees)](decor, spot, random:NextNumber(0.8, 1.15), random)
			elseif not (tier == 0 and nearLandmark) then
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
		for index = 0, 4 do
			local x = side * (wall + 4.2 + index * 8.4)
			local rock = Scenery.Biomes.Meadow.Rock[index % 2 + 1]
			box(ground, vec(8.4, top - BOTTOM, 6), vec(x, (top + BOTTOM) / 2, 3), rock)
			box(ground, vec(8.4, 1.8, 7), vec(x, top + 0.9, 2.7), Scenery.Biomes.Meadow.Cap[index % 2 + 1])
			for column = 0, 3 do
				local drop = random:NextInteger(1, 4) * 1.1
				box(ground, vec(2.1, drop, 0.7), vec(x + (column - 1.5) * 2.1, top - drop / 2, -0.4), Scenery.Biomes.Meadow.Cap[column % 2 + 1], { Ghost = true, Shadow = false })
				local tall = random:NextNumber(5, 14)
				box(ground, vec(1.9, tall, 0.5), vec(x + (column - 1.5) * 2.1, random:NextNumber(4, 12) + tall / 2 - 4, -0.2), rock:Lerp(DARK, random:NextNumber(0.05, 0.2)), { Ghost = true, Shadow = false })
			end
			if index % 2 == 1 then
				Scenery.Biomes.Meadow.Trees[index % 4 + 1](decor, cf(x, top + 1.8, 4), 1, random)
			end
		end
		-- Wahrzeichen jeder Welt auf der ersten Terrasse, Pfeiler an den Grenzen
		for index, zone in Config.Zones do
			local spot = cf(side * (wall + Map.TerraceDepth * 0.5), Map.TerraceHeight, Map.Landmarks[zone.Id]) * turn
			Scenery.Landmarks[zone.Id](decor, spot, random)
			Scenery.GatePillar(decor, cf(side * (wall - 2.4), 0, if index == 1 then -2 else zone.From), Scenery.Biomes[zone.Id].Floor[2])
		end
	end
	terraces(ground, decor, cf(0, 0, -Map.HubDepth) * CFrame.Angles(0, math.pi, 0), (hub + Map.TerraceDepth * 3) * 2, random, true)
end

------------------------------------------------------------------- Boden

local function lawn(parent: Instance)
	local floor = Scenery.Biomes.Meadow.Floor
	local columns, rows = 12, 18
	local start = -32
	local width, depth = Map.HubHalfWidth * 2 / columns, (Map.HubDepth + start) / rows
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			local spot = vec(-Map.HubHalfWidth + width * (column + 0.5), -6, start - depth * (row + 0.5))
			studs(box(parent, vec(width, 12, depth), spot, floor[(column + row) % 2 + 1]))
		end
	end
	-- Weg durch die Gehege-Reihen
	for index = 0, 48 do
		box(parent, vec(16, 0.3, 4), vec(0, 0.12, -34 - index * 4), if index % 2 == 0 then rgb(196, 134, 74) else rgb(172, 112, 60))
	end
end

-- Heller Steinplatz zwischen Gehegen und See
local function plaza(parent: Instance, decor: Instance)
	local random = Random.new(5)
	local stones = { rgb(214, 226, 244), rgb(196, 210, 234), rgb(228, 236, 250), rgb(178, 194, 224) }
	box(parent, vec(Map.HubHalfWidth * 2, 12, 32), vec(0, -6.15, -16), rgb(150, 166, 200))
	for row = 0, 5 do
		for column = 0, 12 do
			local offset = if row % 2 == 0 then 0 else 5
			local x = -60 + column * 10 + offset
			local width = if x > 61 then 5.6 else 9.6
			box(parent, vec(width, 0.4, 4.95), vec(math.min(x, 63), -0.1, -2.7 - row * 5.33), stones[random:NextInteger(1, #stones)])
		end
	end
	-- Mosaik mit goldenem Ei
	local center = cf(0, 0, -23)
	for index, info in { { 8, rgb(120, 146, 200) }, { 7.2, rgb(236, 242, 252) }, { 6.4, rgb(38, 120, 232) } } :: { { any } } do
		local disc = box(decor, vec(0.2, info[1] * 2, info[1] * 2), center * cf(0, 0.12 + index * 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), info[2], { Ghost = true, Shadow = false, Shape = Enum.PartType.Cylinder })
		disc.Name = "Mosaic"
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
		local x = center + math.floor(math.sin(z / 9 + phase) * 7 + 0.5) * 0.9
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
			for column = 0, 5 do
				local spot = vec(-half + half / 3 * (column + 0.5), Map.LakeBedY - 4, zone.From + length / rows * (row + 0.5))
				box(ground, vec(half / 3, 8, length / rows), spot, biome.Water[(row + column) % 2 + 1])
			end
			-- begehbare Ufer
			for _, side in { -1, 1 } do
				for column = 0, 1 do
					local width = (wall - half) / 2
					local spot = vec(side * (half + width * (column + 0.5)), (BOTTOM + 0.05) / 2, zone.From + length / rows * (row + 0.5))
					studs(box(ground, vec(width, 0.05 - BOTTOM, length / rows), spot, biome.Floor[(row + column) % 2 + 1]))
				end
				if row % 2 == 1 and random:NextNumber() < 0.85 then
					local spot = cf(side * (half + 3 + random:NextNumber(0, 3)), 0, zone.From + length / rows * (row + 0.5)) * CFrame.Angles(0, side * math.pi / 2, 0)
					biome.Small[random:NextInteger(1, #biome.Small)](decor, spot, random:NextNumber(0.55, 0.85), random)
				end
			end
		end
		local depth = Map.WaterY - Map.LakeBedY
		local water = box(ground, vec(half * 2, depth, length), vec(0, Map.LakeBedY + depth / 2, z), biome.Water[2], { Ghost = true, Transparency = 0.55, Shadow = false })
		water.Name = "Water"
		water.Reflectance = 0.1
		if index > 1 then
			zoneSign(decor, zone, zone.From)
			for buoy = -4, 4 do
				local at = vec(buoy * 7.4, Map.WaterY, zone.From)
				box(decor, vec(1.6, 1.1, 1.6), at, if buoy % 2 == 0 then rgb(255, 70, 70) else WHITE, { Ghost = true })
				box(decor, vec(0.6, 1.2, 0.6), at + vec(0, 1, 0), GOLD, { Ghost = true, Neon = true })
			end
		end
		if zone.Id == "Meadow" or zone.Id == "Sakura" then
			for _ = 1, 9 do
				local at = vec(random:NextNumber(-half + 5, half - 5), Map.WaterY + 0.1, random:NextNumber(zone.From + 8, zone.To - 5))
				box(decor, vec(3, 0.2, 2.2), at, rgb(70, 190, 70), { Ghost = true, Shadow = false })
				box(decor, vec(1, 0.7, 1), at + vec(0.3, 0.4, 0), if zone.Id == "Meadow" then rgb(255, 160, 205) else WHITE, { Ghost = true, Shadow = false })
			end
		elseif zone.Id == "Snow" then
			for _ = 1, 9 do
				local at = vec(random:NextNumber(-half + 6, half - 6), Map.WaterY + 0.15, random:NextNumber(zone.From + 6, zone.To - 6))
				box(decor, vec(random:NextNumber(4, 9), 0.5, random:NextNumber(4, 8)), at, rgb(236, 248, 255), { Ghost = true, Shadow = false })
			end
		elseif zone.Id == "Volcano" then
			local lava = { rgb(255, 92, 16), rgb(255, 150, 30), rgb(255, 196, 60), rgb(255, 120, 20) }
			stream(decor, -15, zone.From, zone.To, 6, lava, 0)
			stream(decor, 15, zone.From, zone.To, 6, lava, 2)
		elseif last then
			stream(decor, -3, zone.From, to, 1.6, { rgb(255, 90, 235), rgb(255, 170, 250), rgb(120, 230, 255) }, 1)
			stream(decor, 1, zone.From, to, 1, { rgb(150, 90, 255), rgb(120, 230, 255) }, 1)
		end
	end
	-- Torii im Kirschblüten-See, Planeten und Sterne über dem Kosmos
	Scenery.Torii(decor, cf(-40, 0, 68))
	Scenery.Torii(decor, cf(40, 0, 92))
	for _, info in { { -30, 40, 285, 6, rgb(130, 60, 230), rgb(255, 110, 230) }, { 34, 48, 300, 8, rgb(110, 60, 240), rgb(90, 230, 255) }, { 14, 62, 262, 4, rgb(255, 180, 50), rgb(255, 226, 90) } } :: { { any } } do
		Scenery.Planet(decor, cf(info[1], info[2], info[3]), info[4], info[5], info[6])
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
	box(model, vec(13, 0.6, 8), at + vec(0, 0.3, 0), rgb(205, 170, 120))
	box(model, vec(12, 3.2, 2), at + vec(0, 2, 2.4), rgb(176, 122, 76))
	box(model, vec(12.6, 0.5, 2.8), at + vec(0, 3.8, 2.5), rgb(232, 200, 150))
	box(model, vec(12, 8, 0.8), at + vec(0, 4.4, -3.4), color:Lerp(DARK, 0.2))
	for _, x in { -5.8, 5.8 } do
		box(model, vec(0.8, 9.4, 0.8), at + vec(x, 4.9, 3), rgb(130, 88, 55))
	end
	-- gestreifte Markise
	for index = 0, 6 do
		local stripe = CFrame.new(at + vec(-6 + index * 2, 9.8, 1)) * CFrame.Angles(math.rad(14), 0, 0)
		box(model, vec(2, 0.7, 9.6), stripe, if index % 2 == 0 then color else WHITE)
		box(model, vec(2, 1.1, 0.5), stripe * CFrame.new(0, -0.6, 4.7), if index % 2 == 0 then color else WHITE)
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

	lawn(ground)
	plaza(ground, decor)
	canyon(ground, decor, random)
	lake(ground, decor, random)
	sea(ground)
	dock(decor)
	stand(map, "Shop", Map.Stands.Shop, rgb(240, 120, 40), "🎣 ANGEL-SHOP", "Shop")
	stand(map, "Sell", Map.Stands.Sell, rgb(40, 180, 80), "💰 VERKAUF", "Sell")
	stand(map, "Training", Map.Stands.Training, rgb(60, 130, 245), "💪 TRAINING", "Training")
	-- Ausstellungsstücke gegenüber vom Training
	for index, id in { "Glacier", "Aurora", "Supernova" } do
		local at = vec(-60, 0, -12.5 - index * 5)
		box(map, vec(3, 1.4, 3), at + vec(0, 0.7, 0), rgb(245, 240, 230))
		box(map, vec(3.4, 0.3, 3.4), at + vec(0, 1.5, 0), GOLD)
		local rod = RodBuilder.Build(id, 0.9)
		rod:PivotTo(cf(at + vec(0, 3.1, 0)))
		rod.Parent = map
		CollectionService:AddTag(rod, "FishingRod")
	end
	-- Wolken
	for index = 1, 14 do
		local side = if index % 2 == 0 then -1 else 1
		local at = vec(side * random:NextNumber(170, 380), random:NextNumber(90, 150), random:NextNumber(-260, 330))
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
