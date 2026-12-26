--!strict
-- Bausteine der Map: Farben je Welt, Bäume, Laternen, Türen und Wahrzeichen.
-- Alles blickt nach -Z (zur Schlucht hin) und steht auf y = 0 des übergebenen CFrame.
local CollectionService = game:GetService("CollectionService")

local Scenery = {}

local rgb = Color3.fromRGB
local vec = Vector3.new
local cf = CFrame.new
local WHITE, BLACK = rgb(255, 255, 255), rgb(14, 12, 22)
local GOLD, WOOD, WOOD_DARK = rgb(255, 196, 48), rgb(134, 82, 44), rgb(92, 56, 34)
local GLOW = rgb(255, 214, 110)

export type Options = { Neon: boolean?, Transparency: number?, Ghost: boolean?, Shadow: boolean?, Shape: Enum.PartType? }
export type Prop = (Instance, CFrame, number, Random) -> ()

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function Scenery.Box(parent: Instance, size: Vector3, at: CFrame | Vector3, color: Color3, options: Options?): Part
	local opts: Options = options or {}
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = if typeof(at) == "Vector3" then cf(at) else at
	part.Color = color
	part.Material = if opts.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = opts.Transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if opts.Shape then
		part.Shape = opts.Shape
	end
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
local box = Scenery.Box

local GHOST: Options = { Ghost = true, Shadow = false }
local GLOWING: Options = { Neon = true, Ghost = true, Shadow = false }

export type Biome = {
	Cap: { Color3 }, Rock: { Color3 }, Floor: { Color3 }, Water: { Color3 },
	Bricks: boolean, Door: Color3, Vine: Color3?, Trees: { Prop }, Small: { Prop },
}
Scenery.Biomes = {} :: { [string]: Biome }

------------------------------------------------------------------- Pflanzen

-- Voxel-Laubkugel aus überkreuzten Platten
local function crown(parent: Instance, at: CFrame, size: number, colors: { Color3 })
	box(parent, vec(0.72, 0.2, 0.72) * size, at * cf(0, -0.36 * size, 0), colors[1])
	box(parent, vec(1.04, 0.3, 0.74) * size, at * cf(0, -0.16 * size, 0), colors[1])
	box(parent, vec(0.74, 0.34, 1.04) * size, at * cf(0, -0.1 * size, 0), colors[1])
	box(parent, vec(0.94, 0.36, 0.94) * size, at * cf(0, 0.08 * size, 0), colors[2])
	box(parent, vec(0.8, 0.3, 0.56) * size, at * cf(0.05 * size, 0.36 * size, 0), colors[2])
	box(parent, vec(0.56, 0.34, 0.8) * size, at * cf(-0.03 * size, 0.34 * size, 0.02 * size), colors[3])
	box(parent, vec(0.44, 0.24, 0.44) * size, at * cf(0.02 * size, 0.58 * size, 0), colors[3])
end

local function tree(trunk: Color3, leaves: { Color3 }): Prop
	return function(parent, at, s, random)
		local model = Instance.new("Model")
		model.Name = "Tree"
		local turn = at * rot(0, random:NextInteger(0, 7) * 45, 0)
		box(model, vec(2.6, 1, 2.6) * s, turn * cf(0, 0.5 * s, 0), trunk)
		box(model, vec(1.6, 6, 1.6) * s, turn * cf(0, 3 * s, 0), trunk)
		box(model, vec(3.4, 1, 1) * s, turn * cf(1.6 * s, 5 * s, 0) * rot(0, 0, 28), trunk)
		crown(model, turn * cf(0, 8 * s, 0), 8 * s, leaves)
		crown(model, turn * cf(3.6 * s, 6.6 * s, 0.6 * s), 4.4 * s, leaves)
		model.Parent = parent
	end
end

local function pine(color: Color3, snow: boolean): Prop
	return function(parent, at, s)
		local model = Instance.new("Model")
		model.Name = "Pine"
		box(model, vec(1.4, 2.4, 1.4) * s, at * cf(0, 1.2 * s, 0), WOOD_DARK)
		for index = 0, 4 do
			local width = (7.4 - index * 1.45) * s
			local layer = at * cf(0, (3 + index * 1.9) * s, 0) * rot(0, index % 2 * 45, 0)
			box(model, vec(width, 1.5 * s, width), layer, color:Lerp(WHITE, index * 0.04))
			if snow then
				box(model, vec(width * 0.86, 0.5 * s, width * 0.86), layer * cf(0, 0.95 * s, 0), WHITE)
			end
		end
		model.Parent = parent
	end
end

local function crystals(colors: { Color3 }, count: number): Prop
	return function(parent, at, s, random)
		local model = Instance.new("Model")
		model.Name = "Crystals"
		for index = 1, count do
			local height = random:NextNumber(3, 8) * s * (if index == 1 then 1.3 else 0.8)
			local lean = if index == 1 then cf() else rot(0, index * 137, 0) * cf(0, 0, 1.1 * s) * rot(24, 0, 0)
			local color = colors[random:NextInteger(1, #colors)]
			box(model, vec(1.5 * s, height, 1.5 * s), at * lean * cf(0, height / 2, 0) * rot(0, 45, 0), color, { Neon = index % 2 == 0 })
			box(model, vec(0.9 * s, 1.3 * s, 0.9 * s), at * lean * cf(0, height + 0.4 * s, 0) * rot(0, 45, 0), color:Lerp(WHITE, 0.45), { Neon = true })
		end
		model.Parent = parent
	end
end

local function mushroom(cap: Color3, dot: Color3, glow: boolean): Prop
	return function(parent, at, s)
		box(parent, vec(0.9, 2, 0.9) * s, at * cf(0, s, 0), rgb(245, 232, 214))
		box(parent, vec(3.2, 0.8, 2.4) * s, at * cf(0, 2.1 * s, 0), cap, { Neon = glow })
		box(parent, vec(2.4, 0.8, 3.2) * s, at * cf(0, 2.1 * s, 0), cap, { Neon = glow })
		box(parent, vec(2, 0.7, 2) * s, at * cf(0, 2.75 * s, 0), cap)
		for _, spot in { vec(0.6, 3.1, 0.3), vec(-0.5, 3.1, -0.4), vec(1.1, 2.4, -1) } do
			box(parent, vec(0.5, 0.2, 0.5) * s, at * cf(spot * s), dot, GHOST)
		end
	end
end

local function bush(colors: { Color3 }, blossom: Color3): Prop
	return function(parent, at, s)
		box(parent, vec(3.4, 1.8, 2.6) * s, at * cf(0, 0.9 * s, 0), colors[1], GHOST)
		box(parent, vec(2.4, 2.6, 3) * s, at * cf(0.2 * s, 1.2 * s, 0), colors[2], GHOST)
		for index = 0, 2 do
			box(parent, vec(0.6, 0.6, 0.6) * s, at * cf((index - 1) * 1.1 * s, (1.6 + index % 2 * 0.8) * s, -1.5 * s), blossom, GHOST)
		end
	end
end

local function flowers(colors: { Color3 }): Prop
	return function(parent, at, s, random)
		for _ = 1, 3 do
			local spot = at * cf(random:NextNumber(-2, 2), 0, random:NextNumber(-2, 2))
			box(parent, vec(0.3, 1.2, 0.3) * s, spot * cf(0, 0.6 * s, 0), rgb(60, 160, 50), GHOST)
			box(parent, vec(0.95, 0.5, 0.95) * s, spot * cf(0, 1.3 * s, 0), colors[random:NextInteger(1, #colors)], GHOST)
		end
	end
end

local function log(parent: Instance, at: CFrame, s: number)
	box(parent, vec(5, 1.5, 1.5) * s, at * cf(0, 0.75 * s, 0) * rot(0, 24, 0), WOOD)
	box(parent, vec(0.2, 1.1, 1.1) * s, at * rot(0, 24, 0) * cf(2.55 * s, 0.75 * s, 0), rgb(226, 178, 118))
	box(parent, vec(2, 0.4, 1.6) * s, at * rot(0, 24, 0) * cf(-0.8 * s, 1.6 * s, 0), rgb(92, 200, 60))
end

local function rocks(color: Color3): Prop
	return function(parent, at, s)
		box(parent, vec(3.2, 1.8, 2.4) * s, at * cf(0, 0.9 * s, 0) * rot(0, 20, 0), color)
		box(parent, vec(1.8, 1.2, 1.8) * s, at * cf(1.8 * s, 0.6 * s, -0.8 * s) * rot(0, -25, 0), color:Lerp(WHITE, 0.15))
		box(parent, vec(1.5, 0.8, 1.4) * s, at * cf(-0.2 * s, 2 * s, 0), color:Lerp(WHITE, 0.25))
	end
end

local function bamboo(parent: Instance, at: CFrame, s: number)
	for index = 0, 3 do
		local height = (7 + index % 3 * 2) * s
		local spot = at * cf((index - 1.5) * 1.1 * s, 0, index % 2 * s)
		box(parent, vec(0.5 * s, height, 0.5 * s), spot * cf(0, height / 2, 0), rgb(110, 200, 60), GHOST)
		box(parent, vec(2 * s, 0.35 * s, 0.8 * s), spot * cf(0.5 * s, height * 0.8, 0) * rot(0, index * 60, 18), rgb(70, 170, 50), GHOST)
	end
end

------------------------------------------------------------------- Laternen, Türen, Tore

function Scenery.Lantern(parent: Instance, at: CFrame, lit: boolean)
	box(parent, vec(1.2, 0.6, 1.2), at * cf(0, 0.3, 0), BLACK)
	box(parent, vec(0.7, 6.4, 0.7), at * cf(0, 3.4, 0), WOOD)
	box(parent, vec(0.6, 0.6, 3), at * cf(0, 6.3, -1), WOOD)
	local lamp = box(parent, vec(1.1, 1.5, 1.1), at * cf(0, 4.9, -2.1), GLOW, GLOWING)
	box(parent, vec(1.5, 0.35, 1.5), at * cf(0, 5.8, -2.1), BLACK, GHOST)
	box(parent, vec(1.4, 0.3, 1.4), at * cf(0, 4.05, -2.1), BLACK, GHOST)
	if lit then
		local light = Instance.new("PointLight")
		light.Color = GLOW
		light.Range = 15
		light.Brightness = 1.1
		light.Parent = lamp
	end
end

function Scenery.Door(parent: Instance, at: CFrame, color: Color3)
	box(parent, vec(4.2, 6.6, 0.5), at * cf(0, 3.3, -0.1), BLACK, GHOST)
	for _, x in { -2.7, 2.7 } do
		box(parent, vec(1.5, 3.2, 1.3), at * cf(x, 1.6, -0.3), color)
		box(parent, vec(1.2, 3, 1.1), at * cf(x, 4.6, -0.3), color:Lerp(WHITE, 0.2))
	end
	box(parent, vec(2.2, 1.4, 1.2), at * cf(-1.6, 6.9, -0.3) * rot(0, 0, 24), color:Lerp(WHITE, 0.1))
	box(parent, vec(2.2, 1.4, 1.2), at * cf(1.6, 6.9, -0.3) * rot(0, 0, -24), color:Lerp(WHITE, 0.1))
	box(parent, vec(1.6, 1.7, 1.5), at * cf(0, 7.5, -0.3), color:Lerp(WHITE, 0.35))
end

-- goldener Pfeiler an der Grenze zweier Welten
function Scenery.GatePillar(parent: Instance, at: CFrame, accent: Color3)
	box(parent, vec(4, 1.2, 4), at * cf(0, 0.6, 0), GOLD)
	box(parent, vec(2.8, 11, 2.8), at * cf(0, 6.5, 0), BLACK)
	for _, y in { 2.4, 6.5, 10.6 } do
		box(parent, vec(3.2, 0.7, 3.2), at * cf(0, y, 0), GOLD)
	end
	local lamp = box(parent, vec(2.4, 2.4, 2.4), at * cf(0, 13.4, 0), accent:Lerp(WHITE, 0.25), { Neon = true })
	local light = Instance.new("PointLight")
	light.Color = accent
	light.Range = 18
	light.Parent = lamp
	box(parent, vec(3.6, 0.7, 3.6), at * cf(0, 14.9, 0), GOLD)
	box(parent, vec(2, 0.8, 2), at * cf(0, 15.6, 0), GOLD)
end

function Scenery.StreetLamp(parent: Instance, at: CFrame)
	box(parent, vec(1.8, 0.8, 1.8), at * cf(0, 0.4, 0), BLACK)
	box(parent, vec(0.6, 9, 0.6), at * cf(0, 4.9, 0), rgb(34, 38, 52))
	box(parent, vec(5, 0.5, 0.5), at * cf(0, 9, 0), rgb(34, 38, 52))
	for index, x in { -2.2, 2.2 } do
		local lamp = box(parent, vec(1.2, 1.6, 1.2), at * cf(x, 7.7, 0), GLOW, GLOWING)
		box(parent, vec(1.7, 0.4, 1.7), at * cf(x, 8.7, 0), GOLD, GHOST)
		if index == 1 then
			local light = Instance.new("PointLight")
			light.Color = GLOW
			light.Range = 20
			light.Parent = lamp
		end
	end
	-- grüne Girlande
	for index = 0, 3 do
		box(parent, vec(1, 0.4, 1), at * cf(0, 2 + index * 1.7, 0) * rot(0, index * 45, 16), rgb(44, 150, 60), GHOST)
	end
end

function Scenery.Bench(parent: Instance, at: CFrame)
	for index = 0, 2 do
		box(parent, vec(5.4, 0.35, 0.6), at * cf(0, 1.7, (index - 1) * 0.75), rgb(184, 118, 62))
	end
	box(parent, vec(5.4, 0.7, 0.35), at * cf(0, 2.7, 1.2) * rot(-10, 0, 0), rgb(184, 118, 62))
	for _, x in { -2.2, 2.2 } do
		box(parent, vec(0.4, 1.6, 2.2), at * cf(x, 0.8, 0), rgb(40, 44, 58))
	end
end

function Scenery.CandyCane(parent: Instance, at: CFrame)
	for index = 0, 6 do
		box(parent, vec(1.1, 1.1, 1.1), at * cf(0, 0.55 + index * 1.1, 0), if index % 2 == 0 then rgb(235, 45, 55) else WHITE)
	end
	for index, spot in { vec(0.5, 8.1, 0), vec(1.6, 8.6, 0), vec(2.7, 8.1, 0), vec(3, 7, 0) } do
		box(parent, vec(1.1, 1.1, 1.1), at * cf(spot), if index % 2 == 0 then rgb(235, 45, 55) else WHITE)
	end
end

function Scenery.Snowman(parent: Instance, at: CFrame)
	box(parent, vec(4.4, 3.4, 4.4), at * cf(0, 1.7, 0), WHITE)
	box(parent, vec(3.4, 2.8, 3.4), at * cf(0, 4.6, 0), WHITE)
	box(parent, vec(2.8, 2.4, 2.8), at * cf(0, 7.1, 0), WHITE)
	box(parent, vec(3, 0.7, 3), at * cf(0, 5.9, 0), rgb(225, 50, 60))
	box(parent, vec(3.6, 0.4, 3.6), at * cf(0, 8.4, 0), BLACK)
	box(parent, vec(2.3, 1.8, 2.3), at * cf(0, 9.4, 0), BLACK)
	box(parent, vec(0.4, 0.4, 1.4), at * cf(0, 7, -1.9), rgb(255, 140, 40))
	for _, x in { -0.6, 0.6 } do
		box(parent, vec(0.4, 0.5, 0.1), at * cf(x, 7.6, -1.42), BLACK)
	end
end

------------------------------------------------------------------- Bewegliche Teile

-- Der Client dreht/schwebt alles mit dem Tag "MapSpin" (Speed in Umdrehungen/s, Bob in Studs)
local function spinner(parent: Instance, name: string, at: CFrame, axis: string, speed: number, bob: number): Model
	local model = Instance.new("Model")
	model.Name = name
	local pivot = box(model, vec(1, 1, 1), at, WHITE, { Transparency = 1, Ghost = true, Shadow = false })
	model.PrimaryPart = pivot
	model:SetAttribute("Axis", axis)
	model:SetAttribute("Speed", speed)
	model:SetAttribute("Bob", bob)
	model.Parent = parent
	CollectionService:AddTag(model, "MapSpin")
	return model
end

-- Ring aus Leuchtsegmenten in der XY- (flat = false) oder XZ-Ebene
local function ring(parent: Instance, at: CFrame, radius: number, count: number, thickness: number, colors: { Color3 }, flat: boolean, gap: number)
	local length = 2 * math.pi * radius / count * gap
	for index = 1, count do
		local angle = index / count * 360
		local turn = if flat then rot(0, angle, 0) * cf(0, 0, -radius) else rot(0, 0, angle) * cf(0, radius, 0)
		box(parent, vec(length, thickness, thickness), at * turn, colors[index % #colors + 1], GLOWING)
	end
end

local function voxelBall(parent: Instance, at: CFrame, radius: number, color: Color3)
	for index = -2, 2 do
		local width = math.sqrt(1 - (index / 2.75) ^ 2) * radius * 2
		local shade = color:Lerp(if index > 0 then WHITE else BLACK, math.abs(index) * 0.1)
		box(parent, vec(width, radius * 0.4, width * 0.62), at * cf(0, index * radius * 0.4, 0), shade, GHOST)
		box(parent, vec(width * 0.62, radius * 0.4, width), at * cf(0, index * radius * 0.4, 0), shade, GHOST)
		box(parent, vec(width * 0.84, radius * 0.4, width * 0.84), at * cf(0, index * radius * 0.4, 0), shade, GHOST)
	end
end

function Scenery.Planet(parent: Instance, at: CFrame, radius: number, color: Color3, ringColor: Color3)
	local model = spinner(parent, "Planet", at * rot(18, 0, 14), "Y", 0.03, 1.5)
	voxelBall(model, at * rot(18, 0, 14), radius, color)
	ring(model, at * rot(18, 0, 14), radius * 1.7, 18, radius * 0.13, { ringColor, ringColor:Lerp(WHITE, 0.4) }, true, 0.92)
end

function Scenery.BlackHole(parent: Instance, at: CFrame)
	box(parent, vec(26, 26, 26), at, rgb(0, 0, 0), { Ghost = true, Shadow = false, Shape = Enum.PartType.Ball })
	local violet, pink, white = rgb(150, 70, 255), rgb(255, 90, 235), rgb(235, 225, 255)
	for index, info in { { 15, 20, 1.6, 0.05 }, { 20, 16, 1.3, -0.035 }, { 26, 22, 1, 0.025 }, { 33, 18, 0.8, -0.018 } } do
		local model = spinner(parent, "HoleRing", at, "Z", info[4], 0)
		ring(model, at, info[1], info[2], info[3], if index % 2 == 1 then { white, violet } else { pink, violet }, false, if index == 1 then 0.98 else 0.62)
	end
	-- spiralförmig einfallende Trümmer
	local swirl = spinner(parent, "HoleSwirl", at, "Z", 0.04, 0)
	for index = 0, 35 do
		local radius = 16 + index * 0.75
		local spot = at * rot(0, 0, index * 25) * cf(0, radius, math.sin(index) * 3) * rot(index * 40, 0, 35)
		local size = 0.6 + index % 4 * 0.35
		box(swirl, vec(size, size, size), spot, if index % 3 == 0 then pink elseif index % 3 == 1 then violet else rgb(110, 230, 255), GLOWING)
	end
end

local function jellyfish(parent: Instance, at: CFrame, s: number, random: Random)
	local color = if random:NextInteger(1, 2) == 1 then rgb(255, 130, 245) else rgb(120, 240, 255)
	local home = at * cf(0, 9 * s, -4)
	local model = spinner(parent, "Jellyfish", home, "Y", 0.05, 1.8)
	box(model, vec(4, 1.8, 4) * s, home, color, GLOWING)
	box(model, vec(3, 1.2, 3) * s, home * cf(0, 1.3 * s, 0), color:Lerp(WHITE, 0.45), GLOWING)
	for index = 0, 3 do
		box(model, vec(0.35, 3 + index % 2, 0.35) * s, home * cf((index % 2 - 0.5) * 2.2 * s, -2.4 * s, (index // 2 - 0.5) * 2.2 * s), color, { Neon = true, Ghost = true, Shadow = false, Transparency = 0.25 })
	end
end

local function skyLantern(parent: Instance, at: CFrame, s: number)
	local home = at * cf(0, 14 * s, -6)
	local model = spinner(parent, "SkyLantern", home, "Y", 0.02, 2.4)
	box(model, vec(2.4, 2.8, 2.4) * s, home, rgb(255, 120, 40), GLOWING)
	box(model, vec(1.8, 0.4, 1.8) * s, home * cf(0, 1.6 * s, 0), rgb(120, 40, 30), GHOST)
	box(model, vec(1.6, 0.4, 1.6) * s, home * cf(0, -1.6 * s, 0), GOLD, GHOST)
end

------------------------------------------------------------------- Wahrzeichen (auf der ersten Terrasse)

local function windmill(parent: Instance, at: CFrame)
	box(parent, vec(8, 1, 8), at * cf(0, 0.5, 0), rgb(150, 150, 160))
	for index = 0, 3 do
		local width = 6.8 - index * 0.6
		box(parent, vec(width, 3, width), at * cf(0, 2.5 + index * 3, 0), if index % 2 == 0 then rgb(246, 238, 222) else rgb(232, 220, 198))
		box(parent, vec(width + 0.2, 0.4, width + 0.2), at * cf(0, 4 + index * 3, 0), WOOD_DARK)
	end
	for index = 0, 2 do
		box(parent, vec(7 - index * 2.2, 1.5, 7 - index * 2.2), at * cf(0, 14 + index * 1.5, 0), rgb(214, 58, 48))
	end
	box(parent, vec(2, 3.6, 0.3), at * cf(0, 2.8, -3.5), WOOD_DARK)
	local hub = at * cf(0, 11.5, -3.8)
	local model = spinner(parent, "Windmill", hub, "Z", 0.08, 0)
	box(model, vec(1.4, 1.4, 1), hub, WOOD_DARK, GHOST)
	for index = 0, 3 do
		local blade = hub * rot(0, 0, index * 90 + 45)
		box(model, vec(0.5, 8, 0.4), blade * cf(0, 4, 0), WOOD_DARK, GHOST)
		box(model, vec(2, 5.8, 0.2), blade * cf(1.1, 4.9, 0), rgb(250, 246, 236), GHOST)
	end
end

local function teaHouse(parent: Instance, at: CFrame)
	local red, roof = rgb(196, 44, 44), rgb(34, 34, 74)
	box(parent, vec(12, 1, 9), at * cf(0, 0.5, 0), WOOD_DARK)
	for level = 0, 1 do
		local y, k = level * 6.6, 1 - level * 0.34
		box(parent, vec(9.4 * k, 4.4, 6.8 * k), at * cf(0, 3.2 + y, 0), rgb(250, 214, 140), { Neon = true })
		for column = -2, 2 do
			box(parent, vec(0.5, 4.6, 7.1 * k), at * cf(column * 2.3 * k, 3.2 + y, 0), red)
		end
		box(parent, vec(9.7 * k, 0.5, 7.2 * k), at * cf(0, 3.2 + y, 0), red)
		box(parent, vec(13.4 * k, 0.8, 10.4 * k), at * cf(0, 5.8 + y, 0), roof)
		box(parent, vec(10.6 * k, 0.9, 8 * k), at * cf(0, 6.6 + y, 0), roof:Lerp(WHITE, 0.08))
		for _, x in { -1, 1 } do
			box(parent, vec(1.6, 0.6, 10.8 * k), at * cf(x * 6.7 * k, 6.2 + y, 0) * rot(0, 0, x * 24), roof)
		end
	end
	box(parent, vec(1, 2, 1), at * cf(0, 14.4, 0), GOLD)
end

local function iceCastle(parent: Instance, at: CFrame)
	local ice, light, blue = rgb(120, 205, 255), rgb(190, 235, 255), rgb(60, 140, 240)
	box(parent, vec(11, 7, 6), at * cf(0, 3.5, 0), ice)
	for index = -2, 2 do
		box(parent, vec(1.2, 1.2, 6.2), at * cf(index * 2.2, 7.6, 0), light)
	end
	box(parent, vec(2.8, 4.2, 0.4), at * cf(0, 2.1, -3.1), blue:Lerp(BLACK, 0.4))
	for _, info in { { -5.4, 10, 0 }, { 5.4, 10, 0 }, { 0, 14, 1.5 } } do
		local x, h, z = info[1], info[2], info[3]
		box(parent, vec(3.6, h, 3.6), at * cf(x, h / 2, z), light)
		box(parent, vec(4.2, 0.8, 4.2), at * cf(x, h, z), WHITE)
		for index = 0, 2 do
			box(parent, vec(3.2 - index * 1.1, 1.6, 3.2 - index * 1.1), at * cf(x, h + 1.2 + index * 1.6, z), blue, { Neon = index == 2 })
		end
		box(parent, vec(1, 1.6, 0.2), at * cf(x, h * 0.72, z - 1.9), rgb(255, 235, 150), GLOWING)
	end
end

local function volcano(parent: Instance, at: CFrame)
	for index = 0, 5 do
		local width = 12 - index * 1.7
		box(parent, vec(width, 2.2, width * 0.92), at * cf(0, 1.1 + index * 2.2, 0), if index % 2 == 0 then rgb(74, 30, 34) else rgb(92, 38, 38))
	end
	box(parent, vec(3.2, 0.8, 3.2), at * cf(0, 13.4, 0), rgb(255, 190, 50), { Neon = true })
	-- Lavabahnen stufenweise nach unten
	for _, turn in { -24, 24, 160 } do
		for index = 0, 5 do
			local width = 12 - index * 1.7
			box(parent, vec(1.5, 2.3, 0.5), at * rot(0, turn, 0) * cf(index % 2 * 0.7, 1.1 + index * 2.2, -width / 2 - 0.1), rgb(255, 96 + index * 14, 24), GLOWING)
		end
	end
	for index = 0, 3 do
		box(parent, vec(3, 2.4, 3) * (0.7 + index * 0.2), at * cf(index * 0.8, 16 + index * 2.6, index % 2) * rot(0, index * 30, 0), rgb(90, 74, 84), { Ghost = true, Shadow = false, Transparency = 0.25 + index * 0.12 })
	end
end

local function crystalGrove(parent: Instance, at: CFrame, random: Random)
	crystals({ rgb(80, 215, 255), rgb(120, 235, 255), rgb(70, 160, 255) }, 6)(parent, at, 1.7, random)
	mushroom(rgb(190, 90, 255), rgb(120, 250, 255), true)(parent, at * cf(-6, 0, -2), 2.4, random)
	jellyfish(parent, at * cf(4, 0, 0), 1.2, random)
end

local function observatory(parent: Instance, at: CFrame)
	box(parent, vec(7, 1.2, 7), at * cf(0, 0.6, 0), GOLD)
	box(parent, vec(5, 1.6, 5), at * cf(0, 2, 0), rgb(214, 130, 30))
	box(parent, vec(1.2, 4, 1.2), at * cf(0, 4.6, 0), GOLD)
	local home = at * cf(0, 11, 0)
	for index, angle in { 0, 60, 120 } do
		local model = spinner(parent, "Armillary", home * rot(0, angle, 20), "Y", 0.04 * index, 0)
		ring(model, home * rot(0, angle, 20), 6 - index * 0.6, 16, 0.5, { GOLD, rgb(255, 226, 130) }, false, 1.02)
	end
	voxelBall(parent, home, 2.4, rgb(150, 80, 255))
end

Scenery.Landmarks = {
	Meadow = windmill, Sakura = teaHouse, Snow = iceCastle, Volcano = volcano, Crystal = crystalGrove, Cosmos = observatory,
} :: { [string]: any }

function Scenery.Torii(parent: Instance, at: CFrame)
	local red = rgb(222, 42, 40)
	for _, x in { -4, 4 } do
		box(parent, vec(1.1, 8.6, 1.1), at * cf(x, 4.3, 0), red)
		box(parent, vec(1.5, 1, 1.5), at * cf(x, 0.5, 0), BLACK)
	end
	box(parent, vec(9.6, 0.8, 0.8), at * cf(0, 6.6, 0), red)
	box(parent, vec(12, 1, 1.4), at * cf(0, 8.8, 0), red)
	box(parent, vec(13, 0.6, 1.8), at * cf(0, 9.6, 0), BLACK)
	box(parent, vec(1.2, 1.6, 0.5), at * cf(0, 7.7, -0.2), GOLD)
end

-- Banner an der Wand
function Scenery.Banner(parent: Instance, at: CFrame)
	box(parent, vec(4.4, 0.5, 0.6), at * cf(0, 9.6, -0.6), GOLD, GHOST)
	box(parent, vec(3.6, 6, 0.3), at * cf(0, 6.4, -0.6), rgb(226, 40, 44), GHOST)
	box(parent, vec(2.2, 1.2, 0.3), at * cf(0, 2.9, -0.6), rgb(226, 40, 44), GHOST)
	for index = 0, 1 do
		box(parent, vec(1.9, 0.75, 0.2), at * cf(0, 6.8, -0.8) * rot(0, 0, index * 90), WHITE, GHOST)
	end
	box(parent, vec(0.6, 0.6, 0.2), at * cf(0, 6.8, -0.95), GOLD, GHOST)
end

------------------------------------------------------------------- Welten

local green = { rgb(48, 168, 40), rgb(76, 200, 52), rgb(120, 226, 74) }
local lime = { rgb(110, 190, 40), rgb(146, 218, 58), rgb(186, 238, 90) }
local pinkLeaves = { rgb(236, 100, 176), rgb(252, 142, 204), rgb(255, 190, 226) }
local lilac = { rgb(206, 170, 226), rgb(228, 200, 240), rgb(250, 232, 255) }
local violetLeaves = { rgb(112, 52, 214), rgb(146, 80, 240), rgb(188, 128, 255) }
local goldLeaves = { rgb(206, 150, 40), rgb(234, 184, 64), rgb(255, 222, 120) }
local fireLeaves = { rgb(206, 52, 18), rgb(240, 90, 24), rgb(255, 150, 44) }
local oak, birch = rgb(112, 70, 42), rgb(228, 230, 238)

Scenery.Biomes = {
	Meadow = {
		Cap = { rgb(78, 206, 44), rgb(94, 222, 54) }, Rock = { rgb(142, 82, 46), rgb(116, 66, 40) },
		Floor = { rgb(70, 194, 40), rgb(88, 214, 50) }, Water = { rgb(40, 168, 246), rgb(66, 190, 255) },
		Bricks = false, Door = rgb(176, 180, 190), Vine = rgb(40, 150, 40),
		Trees = { tree(oak, green), tree(birch, lime), pine(rgb(34, 110, 170), false), pine(rgb(30, 130, 84), false), tree(oak, green) },
		Small = { mushroom(rgb(226, 42, 42), WHITE, false), log :: any, bush(green, rgb(255, 90, 110)), flowers({ WHITE, rgb(255, 220, 80), rgb(120, 150, 255) }), rocks(rgb(140, 146, 160)) },
	},
	Sakura = {
		Cap = { rgb(70, 186, 48), rgb(86, 204, 58) }, Rock = { rgb(146, 72, 44), rgb(118, 58, 40) },
		Floor = { rgb(244, 130, 186), rgb(255, 168, 210) }, Water = { rgb(250, 128, 190), rgb(255, 160, 210) },
		Bricks = false, Door = rgb(190, 192, 204), Vine = rgb(240, 130, 210),
		Trees = { tree(oak, pinkLeaves), tree(oak, lilac), tree(oak, pinkLeaves), bamboo :: any, skyLantern :: any },
		Small = { bamboo :: any, bush(pinkLeaves, WHITE), flowers({ rgb(255, 120, 190), WHITE }), tree(oak, lilac) },
	},
	Snow = {
		Cap = { rgb(236, 246, 255), rgb(214, 232, 252) }, Rock = { rgb(58, 82, 150), rgb(44, 64, 126) },
		Floor = { rgb(196, 222, 250), rgb(224, 240, 255) }, Water = { rgb(110, 214, 255), rgb(150, 230, 255) },
		Bricks = true, Door = rgb(110, 214, 255),
		Trees = { pine(rgb(40, 122, 112), true), pine(rgb(44, 104, 178), false), pine(rgb(40, 122, 112), true), crystals({ rgb(90, 200, 255), rgb(150, 230, 255) }, 4) },
		Small = { rocks(rgb(205, 225, 245)), crystals({ rgb(90, 200, 255), rgb(150, 230, 255) }, 3), pine(rgb(40, 122, 112), true) },
	},
	Volcano = {
		Cap = { rgb(120, 34, 28), rgb(98, 28, 28) }, Rock = { rgb(76, 28, 30), rgb(56, 22, 28) },
		Floor = { rgb(74, 26, 26), rgb(96, 34, 30) }, Water = { rgb(70, 18, 18), rgb(92, 26, 20) },
		Bricks = true, Door = rgb(232, 112, 44),
		Trees = { tree(rgb(60, 30, 30), fireLeaves), crystals({ rgb(255, 96, 24), rgb(90, 30, 44), rgb(255, 150, 40) }, 5), tree(rgb(60, 30, 30), fireLeaves) },
		Small = { crystals({ rgb(255, 96, 24), rgb(255, 150, 40) }, 3), rocks(rgb(60, 34, 40)), crystals({ rgb(110, 40, 60), rgb(255, 80, 30) }, 3) },
	},
	Crystal = {
		Cap = { rgb(62, 120, 246), rgb(88, 90, 240) }, Rock = { rgb(64, 48, 156), rgb(50, 38, 126) },
		Floor = { rgb(150, 104, 236), rgb(178, 134, 250) }, Water = { rgb(128, 92, 255), rgb(156, 122, 255) },
		Bricks = true, Door = rgb(120, 200, 255), Vine = rgb(90, 220, 255),
		Trees = { tree(rgb(80, 56, 110), violetLeaves), tree(oak, goldLeaves), crystals({ rgb(80, 215, 255), rgb(190, 110, 255), rgb(255, 130, 235) }, 5), jellyfish },
		Small = { crystals({ rgb(80, 215, 255), rgb(255, 130, 235) }, 4), mushroom(rgb(170, 90, 255), rgb(130, 250, 255), true), bush(violetLeaves, rgb(255, 190, 90)) },
	},
	Cosmos = {
		Cap = { rgb(98, 36, 214), rgb(122, 48, 236) }, Rock = { rgb(38, 22, 84), rgb(28, 16, 66) },
		Floor = { rgb(44, 26, 150), rgb(58, 36, 184) }, Water = { rgb(40, 20, 160), rgb(56, 32, 200) },
		Bricks = true, Door = GOLD, Vine = rgb(255, 80, 210),
		Trees = { crystals({ rgb(190, 70, 255), rgb(255, 90, 220), rgb(80, 220, 255) }, 5), tree(rgb(50, 30, 90), violetLeaves), jellyfish, tree(rgb(50, 30, 90), { rgb(200, 50, 190), rgb(232, 80, 214), rgb(255, 140, 236) }) },
		Small = { crystals({ rgb(255, 90, 220), rgb(80, 220, 255) }, 4), mushroom(rgb(80, 230, 255), WHITE, true), crystals({ rgb(190, 70, 255) }, 3) },
	},
}

return Scenery
