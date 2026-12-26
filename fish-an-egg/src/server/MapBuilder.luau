--!strict
-- Erzeugt die Voxel-Insel im Meer. Läuft beim Serverstart, wenn es kein workspace.Map gibt.
-- Selbst gestalten: in Studio in der Command Bar einmal
--   require(game.ServerScriptService.Server.MapBuilder).Build()
-- ausführen, Map verändern und speichern. Danach wird deine Version benutzt.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local TextFont = require(ReplicatedStorage.Shared.TextFont)
local RodBuilder = require(ReplicatedStorage.Shared.Builders.RodBuilder)

local Map = Config.Map
local MapBuilder = {}

local rgb = Color3.fromRGB
local vec = Vector3.new
local DARK, WHITE = rgb(20, 18, 30), rgb(255, 255, 255)

type Options = { Neon: boolean?, Transparency: number?, Ghost: boolean?, Material: Enum.Material?, Shadow: boolean? }

local function box(parent: Instance, size: Vector3, at: CFrame | Vector3, color: Color3, options: Options?): Part
	local opts: Options = options or {}
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = if typeof(at) == "Vector3" then CFrame.new(at) else at
	part.Color = color
	part.Material = if opts.Neon then Enum.Material.Neon else (opts.Material or Enum.Material.SmoothPlastic)
	part.Transparency = opts.Transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if opts.Ghost then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	if opts.Shadow == false then
		part.CastShadow = false
	end
	part.Parent = parent
	return part
end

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

------------------------------------------------------------------- Dekoration

type Decor = (Instance, Vector3, number, Random) -> ()

local function leafTree(trunk: Color3, leaves: { Color3 }): Decor
	return function(parent, at, s, random)
		local tree = Instance.new("Model")
		tree.Name = "Tree"
		local turn = CFrame.new(at) * CFrame.Angles(0, random:NextInteger(0, 3) * math.pi / 2, 0)
		box(tree, vec(1.6, 7, 1.6) * s, turn * CFrame.new(0, 3.5 * s, 0), trunk)
		box(tree, vec(3, 1, 1) * s, turn * CFrame.new(1.4 * s, 5 * s, 0), trunk)
		box(tree, vec(7.5, 3.4, 7.5) * s, turn * CFrame.new(0, 7.8 * s, 0), leaves[1])
		box(tree, vec(5.4, 2.8, 5.4) * s, turn * CFrame.new(0.4 * s, 10.6 * s, -0.3 * s), leaves[2])
		box(tree, vec(3, 1.8, 3) * s, turn * CFrame.new(0, 12.7 * s, 0), leaves[3])
		box(tree, vec(3.2, 2.6, 3.2) * s, turn * CFrame.new(3.6 * s, 6.8 * s, 1.5 * s), leaves[2])
		box(tree, vec(2.8, 2.4, 2.8) * s, turn * CFrame.new(-3.4 * s, 8.6 * s, -1.8 * s), leaves[3])
		tree.Parent = parent
	end
end

local function pine(parent: Instance, at: Vector3, s: number)
	local tree = Instance.new("Model")
	tree.Name = "Pine"
	box(tree, vec(1.4, 3, 1.4) * s, at + vec(0, 1.5, 0) * s, rgb(100, 72, 55))
	for index = 0, 3 do
		local width = 7.6 - index * 1.8
		box(tree, vec(width, 1.8, width) * s, at + vec(0, 3.6 + index * 2.4, 0) * s, rgb(58, 128, 112))
		box(tree, vec(width - 0.7, 0.7, width - 0.7) * s, at + vec(0, 4.8 + index * 2.4, 0) * s, WHITE)
	end
	tree.Parent = parent
end

local function lavaRock(parent: Instance, at: Vector3, s: number, random: Random)
	local rock = Instance.new("Model")
	rock.Name = "LavaRock"
	local height = random:NextNumber(3, 9) * s
	box(rock, vec(5 * s, height, 5 * s), at + vec(0, height / 2, 0), rgb(56, 46, 52))
	box(rock, vec(3.4 * s, height * 0.55, 3.4 * s), at + vec(2.6 * s, height * 0.27, 1.4 * s), rgb(72, 60, 66))
	box(rock, vec(5.1 * s, 0.6, 1), at + vec(0, height * 0.6, 0.6), rgb(255, 110, 25), { Neon = true })
	box(rock, vec(1, height * 0.6, 5.1 * s), at + vec(-0.8 * s, height * 0.3, 0), rgb(255, 150, 40), { Neon = true })
	box(rock, vec(3 * s, 0.4, 3 * s), at + vec(0, height + 0.1, 0), rgb(255, 130, 30), { Neon = true })
	rock.Parent = parent
end

local function crystalCluster(parent: Instance, at: Vector3, s: number, random: Random)
	local cluster = Instance.new("Model")
	cluster.Name = "Crystals"
	local colors = { rgb(185, 110, 255), rgb(110, 235, 255), rgb(255, 130, 235) }
	for index = 1, 4 do
		local height = random:NextNumber(3, 11) * s
		local tilt = CFrame.Angles(math.rad(random:NextInteger(-22, 22)), index, math.rad(random:NextInteger(-22, 22)))
		local spot = CFrame.new(at + vec(random:NextNumber(-2, 2), 0, random:NextNumber(-2, 2)) * s) * tilt
		local color = colors[random:NextInteger(1, 3)]
		box(cluster, vec(1.5 * s, height, 1.5 * s), spot * CFrame.new(0, height / 2, 0), color, { Neon = index == 1, Transparency = if index == 1 then 0 else 0.15 })
		box(cluster, vec(1, 1, 1) * s, spot * CFrame.new(0, height + 0.2, 0) * CFrame.Angles(0.8, 0.6, 0), color:Lerp(WHITE, 0.4), { Neon = true })
	end
	cluster.Parent = parent
end

local function starPillar(parent: Instance, at: Vector3, s: number, random: Random)
	local pillar = Instance.new("Model")
	pillar.Name = "StarPillar"
	local height = random:NextNumber(4, 12) * s
	box(pillar, vec(3.4 * s, height, 3.4 * s), at + vec(0, height / 2, 0), rgb(36, 28, 76))
	box(pillar, vec(3.8 * s, 0.6, 3.8 * s), at + vec(0, height, 0), rgb(110, 75, 230), { Neon = true })
	local float = CFrame.new(at + vec(0, height + 4 * s, 0))
	local color = if random:NextInteger(1, 2) == 1 then rgb(90, 255, 235) else rgb(255, 225, 110)
	for _, turn in { CFrame.Angles(0, 0, 0), CFrame.Angles(0.79, 0, 0.79), CFrame.Angles(0, 0.79, 0.79) } do
		box(pillar, vec(1.7, 1.7, 1.7) * s, float * turn, color, { Neon = true })
	end
	pillar.Parent = parent
end

local function flowers(colors: { Color3 }): Decor
	return function(parent, at, s, random)
		for _ = 1, 3 do
			local spot = at + vec(random:NextNumber(-2, 2), 0, random:NextNumber(-2, 2))
			box(parent, vec(0.3, 1.2, 0.3) * s, spot + vec(0, 0.6, 0) * s, rgb(70, 160, 60), { Ghost = true, Shadow = false })
			box(parent, vec(0.9, 0.5, 0.9) * s, spot + vec(0, 1.3, 0) * s, colors[random:NextInteger(1, #colors)], { Ghost = true, Shadow = false })
			box(parent, vec(0.35, 0.6, 0.35) * s, spot + vec(0, 1.35, 0) * s, rgb(255, 225, 90), { Ghost = true, Shadow = false })
		end
	end
end

local meadowTree = leafTree(rgb(122, 82, 52), { rgb(72, 170, 62), rgb(96, 196, 76), rgb(128, 218, 92) })
local sakuraTree = leafTree(rgb(92, 62, 66), { rgb(255, 150, 195), rgb(255, 178, 212), rgb(255, 210, 230) })
local meadowFlowers = flowers({ rgb(255, 90, 110), rgb(255, 255, 255), rgb(120, 150, 255) })

local DECOR: { [string]: { Decor } } = {
	Meadow = { meadowTree, meadowTree, meadowFlowers },
	Sakura = { sakuraTree, sakuraTree, flowers({ rgb(255, 120, 180), rgb(255, 255, 255) }) },
	Snow = { pine :: any },
	Volcano = { lavaRock },
	Crystal = { crystalCluster },
	Cosmos = { starPillar },
}

------------------------------------------------------------------- Gelände

-- Schachbrett-Boden im flachen Innenbereich
local function lawn(parent: Instance)
	local a, b = rgb(66, 200, 36), rgb(88, 224, 48)
	local columns, rows = 12, 20
	local width, depth = Map.HubHalfWidth * 2 / columns, Map.HubDepth / rows
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			local spot = vec(-Map.HubHalfWidth + width * (column + 0.5), -6, -depth * (row + 0.5))
			local color = if (column + row) % 2 == 0 then a else b
			studs(box(parent, vec(width, 12, depth), spot, color))
			-- erhabene Noppen wie auf einer Bauplatte
			-- (nicht unter Weg und Gehegen, dort wären sie unsichtbar)
			local covered = spot.Z < -30 and (math.abs(spot.X) < 11 or (math.abs(spot.X) > 20 and math.abs(spot.X) < 64))
			if Map.StudTexture == "" and not covered then
				for index = 0, 3 do
					local offset = vec((index % 2 - 0.5) * width / 2, 6.05, (index // 2 - 0.5) * depth / 2)
					box(parent, vec(width * 0.27, 0.14, depth * 0.27), spot + offset, color:Lerp(WHITE, 0.07), { Ghost = true, Shadow = false })
				end
			end
		end
	end
end

type Cell = { Level: number, Top: number, Biome: string, Color: Color3 }

local SNOW = Config.Zones[3]

-- Form der Klippen: Abstand zum flachen Innenbereich bestimmt die Stufe, Rauschen die Kontur
local function cliffCell(x: number, z: number, random: Random): Cell?
	local dx = math.max(math.abs(x) - (if z > 0 then Map.LakeHalfWidth else Map.HubHalfWidth), 0)
	local dz = math.max(-Map.HubDepth - z, 0)
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance <= 0 or z > Map.LakeLength + 6 then
		return nil
	end
	-- Breite des Klippenrings: vorn bauchig, zum offenen Meer hin schmaler
	local along = math.clamp(z / Map.LakeLength, 0, 1)
	local reach = 64 - along * 26 + math.noise(x / 70, z / 60, 3) * 34
	if z > Map.LakeLength - 30 then
		reach -= (z - Map.LakeLength + 30) * 0.8
	end
	if distance > reach then
		return nil
	end
	local rough = distance + math.noise(x / 26, z / 26, 9) * 11
	local highest = math.floor(5 + math.noise(x / 60, z / 60, 21) * 4 - along * 1.5)
	local level = math.clamp(math.floor(rough / 8), 0, math.max(highest, 2))

	-- Biom: am See nach Zone; rund um die Gehege unten Wiese, oben Schnee
	local zone = Config.Zones[1]
	for _, entry in Config.Zones do
		if z >= entry.From + math.noise(x / 18, 5) * 9 then
			zone = entry
		end
	end
	if z < -22 + math.noise(x / 20, 8) * 16 and level >= 3 then
		zone = SNOW
	end
	local color = zone.Ground:Lerp(zone.GroundAlt, random:NextInteger(0, 2) / 2)
	local bump = if random:NextInteger(1, 5) == 1 then 0.6 else 0
	return { Level = level, Top = level * Map.StepHeight + bump, Biome = zone.Id, Color = color }
end

local ROCK: { [string]: { Color3 } } = {
	Meadow = { rgb(150, 98, 60), rgb(124, 80, 52) },
	Sakura = { rgb(122, 92, 92), rgb(100, 74, 78) },
	Snow = { rgb(112, 88, 84), rgb(92, 72, 72) },
	Volcano = { rgb(58, 48, 54), rgb(44, 36, 42) },
	Crystal = { rgb(104, 76, 160), rgb(84, 60, 136) },
	Cosmos = { rgb(34, 26, 70), rgb(26, 20, 56) },
}

local function cliffs(parent: Instance, decor: Instance, random: Random)
	local size = Map.Cell
	local limit = 26 -- Zellen links/rechts der Mitte
	local bottom = Map.SeaY - 7
	local drips = Random.new(11)
	for column = -limit, limit - 1 do
		local x = (column + 0.5) * size
		local z = -Map.HubDepth - 108
		-- gleich hohe Nachbarn in Z-Richtung werden zu einem Part verschmolzen
		local run: Cell? = nil
		local runStart = 0
		local function finish(stop: number)
			if run then
				local length = stop - runStart
				local middle = (stop + runStart) / 2
				studs(box(parent, vec(size, 1.4, length), vec(x, run.Top - 0.7, middle), run.Color))
				local rock = ROCK[run.Biome]
				-- Gestein in zwei Schichten
				local split = math.min(run.Top - 1.4, run.Level * Map.StepHeight * 0.45 + 1)
				if run.Top - 1.4 - split > 0.5 then
					box(parent, vec(size, run.Top - 1.4 - split, length), vec(x, (run.Top - 1.4 + split) / 2, middle), rock[1])
				end
				box(parent, vec(size, split - bottom, length), vec(x, (split + bottom) / 2, middle), rock[2])
				-- Graskante tropft in Stufen über die Wand (nur auf der Innenseite sichtbar)
				if run.Level >= 1 and run.Level <= 3 and middle > -Map.HubDepth then
					local face = x - math.sign(x) * (size / 2 + 0.12)
					local steps = math.floor(length / 3 + 0.5)
					for index = 0, steps - 1 do
						local drop = drips:NextInteger(0, 3) * 0.75
						if drop > 0 then
							box(parent, vec(0.5, drop, length / steps), vec(face, run.Top - 1.4 - drop / 2, runStart + length * (index + 0.5) / steps), run.Color, { Ghost = true, Shadow = false })
						end
					end
				end
				run = nil
			end
		end
		while z < Map.LakeLength + 12 do
			local cell = cliffCell(x, z + size / 2, random)
			if not cell or not run or run.Top ~= cell.Top or run.Biome ~= cell.Biome or z - runStart >= size * 3 then
				finish(z)
				if cell then
					run = cell
					runStart = z
				end
			end
			if cell then
				local options = DECOR[cell.Biome]
				local density = if cell.Level == 0 then 0.03 else 0.14
				if random:NextNumber() < density then
					local at = vec(x, cell.Top, z + size / 2)
					local pick = options[random:NextInteger(1, #options)]
					-- wie im Wald: im Schnee stehen vereinzelt auch grüne Bäume
					if cell.Biome == "Snow" and z < 0 and random:NextInteger(1, 5) == 1 then
						pick = DECOR.Meadow[1]
					end
					pick(decor, at, random:NextNumber(0.75, 1.35), random)
				end
			end
			z += size
		end
		finish(z)
	end
end

local function sea(parent: Instance)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local water = box(parent, vec(2000, 2, 2000), vec(x * 1000, Map.SeaY - 1, z * 1000 + 60), rgb(52, 190, 240), { Ghost = true, Shadow = false })
			water.Name = "Sea"
			water.Reflectance = 0.05
		end
	end
	-- helle Gischtlinie, wo der Kanal ins Meer fällt
	local edge = Map.LakeLength
	box(parent, vec(Map.LakeHalfWidth * 2, Map.WaterY - Map.SeaY, 1.2), vec(0, (Map.WaterY + Map.SeaY) / 2, edge + 0.6), rgb(150, 120, 255), { Ghost = true, Neon = true, Transparency = 0.25 })
	for index = -9, 9 do
		box(parent, vec(5, 1, 4 + index % 3 * 2), vec(index * 6.4, Map.SeaY + 0.2, edge + 3), WHITE, { Ghost = true, Transparency = 0.2 })
	end
end

local function snowman(parent: Instance, at: Vector3, turn: number)
	local model = Instance.new("Model")
	model.Name = "Snowman"
	local origin = CFrame.new(at) * CFrame.Angles(0, turn, 0)
	box(model, vec(4.4, 3.4, 4.4), origin * CFrame.new(0, 1.7, 0), WHITE)
	box(model, vec(3.4, 2.8, 3.4), origin * CFrame.new(0, 4.6, 0), WHITE)
	box(model, vec(2.8, 2.4, 2.8), origin * CFrame.new(0, 7.1, 0), WHITE)
	box(model, vec(3, 0.7, 3), origin * CFrame.new(0, 5.9, 0), rgb(225, 60, 60))
	box(model, vec(0.7, 2, 0.4), origin * CFrame.new(0.9, 4.9, -1.8), rgb(225, 60, 60))
	box(model, vec(3.6, 0.4, 3.6), origin * CFrame.new(0, 8.4, 0), DARK)
	box(model, vec(2.3, 1.8, 2.3), origin * CFrame.new(0, 9.4, 0), DARK)
	box(model, vec(0.4, 0.4, 1.4), origin * CFrame.new(0, 7, -1.9), rgb(255, 140, 40))
	for _, x in { -0.6, 0.6 } do
		box(model, vec(0.4, 0.5, 0.1), origin * CFrame.new(x, 7.6, -1.42), DARK)
	end
	for _, y in { 4, 5 } do
		box(model, vec(0.4, 0.4, 0.1), origin * CFrame.new(0, y, -1.72), DARK)
	end
	model.Parent = parent
end

local function zoneSign(parent: Instance, zone: any, z: number)
	for _, side in { -1, 1 } do
		local at = vec(side * (Map.LakeHalfWidth + 5), 0, z)
		box(parent, vec(1, 9, 1), at + vec(0, 4.5, 0), rgb(120, 80, 50))
		local board = box(parent, vec(13, 4.5, 0.8), at + vec(0, 9.5, 0), rgb(248, 226, 176))
		box(parent, vec(14.4, 5.8, 0.6), at + vec(0, 9.5, 0.2), rgb(150, 98, 52))
		box(parent, vec(14.4, 0.7, 1), at + vec(0, 12.3, 0), zone.Water)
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

local function lake(parent: Instance)
	local half = Map.LakeHalfWidth
	for index, zone in Config.Zones do
		local length = zone.To - zone.From
		local z = (zone.From + zone.To) / 2
		box(parent, vec(half * 2, 8, length), vec(0, Map.LakeBedY - 4, z), zone.Water:Lerp(DARK, 0.2))
		local lava = zone.Id == "Volcano"
		local depth = Map.WaterY - Map.LakeBedY
		local water = box(parent, vec(half * 2, depth, length), vec(0, Map.LakeBedY + depth / 2, z), zone.Water, {
			Ghost = true,
			Transparency = if lava then 0 else 0.32,
			Neon = lava or zone.Id == "Cosmos",
			Shadow = false,
		})
		water.Name = "Water"
		water.Reflectance = if lava then 0 else 0.08
		if index > 1 then
			zoneSign(parent, zone, zone.From)
			-- Bojenkette zwischen den Zonen
			for buoy = -4, 4 do
				local at = vec(buoy * 12, Map.WaterY, zone.From)
				box(parent, vec(1.8, 1.2, 1.8), at, if buoy % 2 == 0 then rgb(255, 75, 75) else WHITE, { Ghost = true })
				box(parent, vec(0.7, 1.4, 0.7), at + vec(0, 1, 0), zone.Water:Lerp(WHITE, 0.3), { Ghost = true, Neon = true })
			end
		end
	end
	-- Seerosen und Schilf am Ufer
	local random = Random.new(7)
	for _ = 1, 14 do
		local at = vec(random:NextNumber(-half + 6, half - 6), Map.WaterY + 0.1, random:NextNumber(12, 48))
		box(parent, vec(3, 0.2, 3), at, rgb(80, 175, 70), { Ghost = true, Shadow = false })
		if random:NextInteger(1, 2) == 1 then
			box(parent, vec(1, 0.7, 1), at + vec(0, 0.4, 0), rgb(255, 160, 205), { Ghost = true })
		end
	end
	for _, side in { -1, 1 } do
		for index = 0, 9 do
			local at = vec(side * (half - 1.5 - index % 3), Map.LakeBedY, 4 + index * 5)
			box(parent, vec(0.5, 6 + index % 3, 0.5), at + vec(0, 3 + index % 3 / 2, 0), rgb(90, 160, 65), { Ghost = true })
			box(parent, vec(0.8, 1.5, 0.8), at + vec(0, 6.5 + index % 3, 0), rgb(120, 75, 45), { Ghost = true })
		end
	end
end

------------------------------------------------------------------- Stände und Steg

local function stand(parent: Instance, name: string, at: Vector3, color: Color3, title: string, panel: string)
	local model = Instance.new("Model")
	model.Name = name
	-- Tresen zeigt zum See (+Z)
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

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(12, 3)
	gui.StudsOffsetWorldSpace = vec(0, 9.5, 0)
	gui.MaxDistance = 180
	gui.LightInfluence = 0
	gui.Parent = counter
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = TextFont
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.TextStrokeColor3 = color:Lerp(DARK, 0.6)
	label.TextStrokeTransparency = 0
	label.Text = title
	label.Parent = gui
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
	-- Uferlinie als Hinweis, wo die Power-Bar startet
	for _, side in { -1, 1 } do
		box(parent, vec(50, 0.12, 1), vec(side * 32, 0.12, -14), rgb(255, 235, 120), { Neon = true, Ghost = true, Shadow = false })
		box(parent, vec(54, 0.7, 1.6), vec(side * 33, 0.35, -0.6), rgb(235, 220, 170), { Ghost = true })
	end
end

function MapBuilder.Build(): Folder
	local random = Random.new(42)
	local map = Instance.new("Folder")
	map.Name = "Map"
	local terrain = Instance.new("Folder")
	terrain.Name = "Ground"
	terrain.Parent = map
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map

	lawn(terrain)
	cliffs(terrain, decor, random)
	sea(terrain)
	lake(terrain)

	-- Weg vom Spawn durch die Gehege-Reihen
	for index = 0, 48 do
		local color = if index % 2 == 0 then rgb(176, 118, 66) else rgb(156, 102, 56)
		box(terrain, vec(16, 0.3, 4), vec(0, 0.12, -34 - index * 4), color)
	end
	dock(map)
	stand(map, "Shop", Map.Stands.Shop, rgb(70, 150, 255), "🎣 ANGEL-SHOP", "Shop")
	stand(map, "Sell", Map.Stands.Sell, rgb(255, 95, 95), "💰 VERKAUF", "Sell")
	stand(map, "Training", Map.Stands.Training, rgb(255, 165, 45), "💪 TRAINING", "Training")
	-- Ausstellungsstücke neben dem Shop
	for index, id in { "Glacier", "Aurora", "Supernova" } do
		local at = Map.Stands.Shop + vec(-10 - index * 4.5, 0, 0)
		box(map, vec(3, 1.4, 3), at + vec(0, 0.7, 0), rgb(245, 240, 230))
		box(map, vec(3.4, 0.3, 3.4), at + vec(0, 1.5, 0), rgb(255, 205, 70))
		local rod = RodBuilder.Build(id, 0.9)
		rod:PivotTo(CFrame.new(at + vec(0, 3.1, 0)) * CFrame.Angles(0, math.pi / 2, 0))
		rod.Parent = map
		CollectionService:AddTag(rod, "FishingRod")
	end

	-- Blumen auf den freien Rasenstreifen, Schneemänner auf den Klippen
	for _, side in { -1, 1 } do
		for index = 0, 12 do
			meadowFlowers(decor, vec(side * 64.8, 0, -36 - index * 15), 1, random)
		end
	end
	for _, spot in { { 40, -272, 2.7 }, { -30, -268, 3.4 }, { 96, -150, 1.4 }, { -98, -110, -1.6 } } do
		local ray = 0
		for _, part in terrain:GetChildren() do
			-- höchste Oberfläche unter dem Punkt suchen
			local p = part :: BasePart
			if math.abs(p.CFrame.Position.X - spot[1]) <= p.Size.X / 2 and math.abs(p.CFrame.Position.Z - spot[2]) <= p.Size.Z / 2 then
				ray = math.max(ray, p.CFrame.Position.Y + p.Size.Y / 2)
			end
		end
		snowman(decor, vec(spot[1], ray, spot[2]), spot[3])
	end
	-- Wolken
	for index = 1, 16 do
		local side = if index % 2 == 0 then -1 else 1
		local at = vec(side * random:NextNumber(180, 380), random:NextNumber(90, 150), random:NextNumber(-260, 400))
		local s = random:NextNumber(0.8, 2)
		for _, piece in { { 34, 8, 18, 0 }, { 20, 8, 14, 6 }, { 14, 6, 24, -3 } } do
			box(decor, vec(piece[1], piece[2], piece[3]) * s, at + vec(piece[4], piece[4] / 2, piece[4]) * s, WHITE, { Ghost = true, Shadow = false, Transparency = 0.15 })
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = vec(12, 0.6, 12)
	spawn.CFrame = CFrame.lookAt(Map.Spawn - vec(0, 0.65, 0), Map.Spawn + vec(0, -0.65, 10))
	spawn.Color = rgb(255, 235, 150)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map

	map.Parent = Workspace
	return map
end

return MapBuilder
