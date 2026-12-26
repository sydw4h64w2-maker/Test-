--!strict
-- Bausteine der Map: Farben je Welt, Bäume, Laternen, Türen und Wahrzeichen.
-- Alles blickt nach -Z (zur Schlucht hin) und steht auf y = 0 des übergebenen CFrame.
local CollectionService = game:GetService("CollectionService")

local Bake = require(script.Parent.Bake)
local Map = require(game:GetService("ReplicatedStorage").Shared.Config).Map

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
	Bricks: boolean, Door: Color3, Tip: Color3, Stone: Color3, Vine: Color3?, Blossom: Color3?, Post: Color3?,
	Air: { Colors: { Color3 }, Fall: number }, Trees: { Prop }, Small: { Prop },
	Float: Prop?, -- schwimmt auf dem Wasser
}
Scenery.Biomes = {} :: { [string]: Biome }

------------------------------------------------------------------- Pflanzen

local function mix(color: Color3, random: Random, amount: number): Color3
	return color:Lerp(if random:NextInteger(1, 2) == 1 then WHITE else BLACK, random:NextNumber(0, amount))
end

-- Laubkuppel: Kern aus gekreuzten Platten, darüber viele kleine, schräg nach unten zeigende Blattstücke
local function canopy(add: Bake.Add, random: Random, center: CFrame, radius: number, height: number, leaves: { Color3 })
	local layers = 7
	local phase = random:NextNumber(0, 6)
	for layer = 0, layers - 1 do
		local t = layer / (layers - 1)
		local r = radius * (if t < 0.25 then 0.8 + t * 0.8 else math.sqrt(math.max(0, 1 - ((t - 0.25) / 0.86) ^ 2)))
		local y = (t - 0.3) * height
		local base = if t < 0.5 then leaves[1]:Lerp(leaves[2], t * 2) else leaves[2]:Lerp(leaves[3], t * 1.6 - 0.8)
		add(vec(r * 1.7, height / layers * 1.25, r * 1.15), center * cf(0, y, 0) * rot(0, layer * 31, 0), base:Lerp(BLACK, 0.12), true)
		add(vec(r * 1.15, height / layers * 1.15, r * 1.7), center * cf(0, y + 0.05, 0) * rot(0, layer * 31, 0), base:Lerp(BLACK, 0.06), true)
		local count = math.max(5, math.floor(r * 2.35))
		for index = 1, count do
			local angle = (index + layer * 0.5) / count * 360 + random:NextNumber(-7, 7)
			local lobe = 1 + 0.13 * math.sin(math.rad(angle) * 3 + phase + t * 2)
			local leaf = base:Lerp(leaves[3], random:NextNumber(0, 0.75)):Lerp(leaves[1], random:NextNumber(0, 0.3))
			add(
				vec(random:NextNumber(1.5, 2.9), random:NextNumber(0.42, 0.62), random:NextNumber(1.7, 2.5)),
				center * cf(0, y + random:NextNumber(-0.22, 0.3), 0) * rot(0, angle, 0) * cf(0, 0, -(r * lobe - 0.75)) * rot(-random:NextNumber(8, 26), random:NextNumber(-14, 14), random:NextNumber(-8, 8)),
				leaf
			)
		end
	end
	for index = 1, 6 do
		add(vec(random:NextNumber(1.4, 2.6), 0.5, random:NextNumber(1.2, 2)), center * rot(0, index * 60, 0) * cf(random:NextNumber(0.3, 1.8), height * 0.76 + random:NextNumber(-0.1, 0.3), 0) * rot(0, 0, -10), leaves[3]:Lerp(WHITE, random:NextNumber(0, 0.12)))
	end
end

local trees = 0
local function tree(trunk: Color3, leaves: { Color3 }): Prop
	trees += 1
	local key = `Tree{trees}`
	for variant = 1, 2 do
		Bake.Define(`{key}-{variant}`, function(add, random)
			-- kräftiger Stamm, der sich unten zu Wurzeln und oben zu Ästen verbreitert
			add(vec(2.3, 2, 2.3), cf(0, 0.9, 0) * rot(0, 12, 0), trunk:Lerp(BLACK, 0.18), true)
			add(vec(1.8, 5.4, 1.8), cf(0, 3.4, 0) * rot(3, 30, 2), trunk, true)
			add(vec(2.5, 1.5, 2.3), cf(0.1, 5.9, 0) * rot(0, 20, 0), trunk:Lerp(BLACK, 0.1))
			for index = 1, 7 do
				local angle = index * 51
				add(vec(random:NextNumber(0.5, 0.9), random:NextNumber(2, 4.4), 0.4), cf(0, random:NextNumber(2, 4), 0) * rot(0, angle, 0) * cf(0, 0, -1), mix(trunk, random, 0.22))
			end
			for index = 1, 5 do
				local turn = rot(0, index * 72 + random:NextNumber(-12, 12), 0)
				add(vec(1, 1.3, 1.7), turn * cf(0, 0.6, -1.5) * rot(-24, 0, 0), mix(trunk, random, 0.15))
				add(vec(0.75, 0.6, 1.6), turn * cf(0, 0.25, -2.7) * rot(-6, 14, 0), trunk:Lerp(BLACK, 0.2))
			end
			for index = 1, 4 do
				local turn = rot(0, index * 90 + variant * 40, 0)
				add(vec(0.95, 3.6, 0.95), turn * cf(0, 7, -1.7) * rot(-48, 0, 0), mix(trunk, random, 0.12), index < 3)
			end
			if variant == 1 then
				canopy(add, random, cf(0, 9.4, 0), 6.3, 5, leaves)
			else
				canopy(add, random, cf(-0.6, 10, 0.3), 4.8, 5.2, leaves)
				canopy(add, random, cf(3.4, 8.4, -1.4), 3, 3, leaves)
			end
		end)
	end
	return function(parent, at, s, random)
		Bake.Place(parent, `{key}-{random:NextInteger(1, 2)}`, at * rot(0, random:NextInteger(0, 11) * 30, 0), s, true)
		if at.Position.Y < 1 then
			box(parent, vec(2.2, 8, 2.2) * s, at * cf(0, 4 * s, 0), trunk, { Transparency = 1, Shadow = false })
		end
	end
end

-- Tanne aus Reihen kleiner Schindeln
local pines = 0
local function pine(color: Color3, snow: boolean): Prop
	pines += 1
	local key = `Pine{pines}`
	Bake.Define(key, function(add, random)
		add(vec(1.7, 3.4, 1.7), cf(0, 1.5, 0), WOOD_DARK, true)
		for index = 1, 4 do
			add(vec(0.8, 0.8, 2), rot(0, index * 90 + 20, 0) * cf(0, 0.35, -1.2) * rot(-16, 0, 0), WOOD_DARK:Lerp(WOOD, 0.4))
		end
		local rows = 10
		for row = 0, rows - 1 do
			local r = 4.5 * (1 - row / (rows + 0.6))
			local y = 3 + row * 1.25
			local tone = color:Lerp(if row % 2 == 0 then BLACK else WHITE, if row % 2 == 0 then 0.14 else 0.05)
			add(vec(r * 1.6, 1.3, r * 1.6), cf(0, y + 0.2, 0) * rot(0, row % 2 * 45, 0), tone:Lerp(BLACK, 0.15), row % 2 == 0 or row == rows - 1)
			local count = math.max(5, math.floor(r * 2.8))
			for index = 1, count do
				local turn = rot(0, (index + row % 2 * 0.5) / count * 360, 0)
				add(vec(2 * math.pi * r / count * 0.94, random:NextNumber(1.15, 1.6), 0.6), cf(0, y, 0) * turn * cf(0, 0, -r) * rot(24, 0, 0), mix(tone, random, 0.12))
				if snow and random:NextNumber() < 0.75 then
					add(vec(2 * math.pi * r / count * 0.9, 0.4, 0.95), cf(0, y + 0.72, 0) * turn * cf(0, 0, -(r - 0.4)) * rot(16, 0, 0), WHITE)
				end
			end
		end
		add(vec(0.6, 1.8, 0.6), cf(0, 15.6, 0), if snow then WHITE else color:Lerp(WHITE, 0.15), true)
	end)
	return function(parent, at, s, random)
		Bake.Place(parent, key, at * rot(0, random:NextInteger(0, 11) * 30, 0), s * 0.92, true)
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

local caps = 0
local function mushroom(cap: Color3, dot: Color3, _glow: boolean): Prop
	caps += 1
	local key = `Mushroom{caps}`
	Bake.Define(key, function(add)
		local stem = rgb(244, 234, 222)
		add(vec(1, 2, 1), cf(0, 1, 0), stem, true)
		add(vec(1.5, 0.5, 1.5), cf(0, 0.25, 0) * rot(0, 45, 0), stem:Lerp(BLACK, 0.1))
		for index = 0, 3 do
			local turn = rot(0, index * 45, 0)
			add(vec(3.7, 0.55, 1.55), cf(0, 2.15, 0) * turn, cap:Lerp(BLACK, 0.12), index % 2 == 0)
			add(vec(3.2, 0.6, 1.35), cf(0, 2.6, 0) * turn, cap, index % 2 == 0)
			add(vec(2.1, 0.5, 0.9), cf(0, 3, 0) * turn, cap:Lerp(WHITE, 0.08))
		end
		for index = 0, 7 do
			local turn = rot(0, index * 45, 0)
			add(vec(0.55, 0.3, 0.2), cf(0, 2.18, 0) * turn * cf(0, 0, -1.86), dot)
			if index % 2 == 0 then
				add(vec(0.6, 0.2, 0.5), cf(0, 2.92, 0) * turn * cf(0, 0, -1.25), dot)
			end
		end
		add(vec(0.8, 0.2, 0.7), cf(0, 3.27, 0), dot, true)
	end)
	return function(parent, at, s, random)
		Bake.Place(parent, key, at * rot(0, random:NextInteger(0, 7) * 45, 0), s, true)
	end
end

local bushes = 0
local function bush(colors: { Color3 }, blossom: Color3): Prop
	bushes += 1
	local key = `Bush{bushes}`
	Bake.Define(key, function(add, random)
		canopy(add, random, cf(0, 0.9, 0), 2.7, 2.6, colors)
		for index = 1, 9 do
			add(vec(0.55, 0.55, 0.55), rot(0, index * 40, 0) * cf(0, random:NextNumber(0.6, 2.2), -random:NextNumber(1.8, 2.4)), blossom)
		end
	end)
	return function(parent, at, s, random)
		Bake.Place(parent, key, at * rot(0, random:NextInteger(0, 7) * 45, 0), s, true)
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

Bake.Define("Log", function(add, random)
	for index = 0, 3 do
		add(vec(5.4, 0.75, 1.75), cf(0, 0.95, 0) * rot(index * 45, 0, 0), mix(WOOD_DARK, random, 0.12), index % 2 == 0)
	end
	for index = 1, 9 do
		add(vec(random:NextNumber(1, 2.4), 0.2, 0.4), cf(random:NextNumber(-1.6, 1.6), 0.95, 0) * rot(index * 40, 0, 0) * cf(0, 0.9, 0), WOOD:Lerp(BLACK, random:NextNumber(0, 0.4)))
	end
	for _, x in { -2.72, 2.72 } do
		for index = 0, 1 do
			add(vec(0.12, 1.25, 1.25), cf(x, 0.95, 0) * rot(index * 45, 0, 0), rgb(232, 178, 110))
			add(vec(0.2, 0.6, 0.6), cf(x, 0.95, 0) * rot(index * 45, 0, 0), rgb(186, 122, 66))
		end
	end
	add(vec(0.6, 1.2, 0.6), cf(0.8, 2, 0.2) * rot(0, 0, -24), WOOD_DARK)
end)
Bake.Define("Stump", function(add, random)
	for index = 0, 3 do
		add(vec(2.6, 1.7, 1.1), cf(0, 0.85, 0) * rot(0, index * 45, 0), mix(WOOD_DARK, random, 0.12), index % 2 == 0)
		add(vec(2.2, 0.2, 0.9), cf(0, 1.75, 0) * rot(0, index * 45, 0), rgb(236, 184, 116), index % 2 == 0)
		add(vec(1.1, 0.24, 0.45), cf(0, 1.76, 0) * rot(0, index * 45, 0), rgb(196, 132, 72))
	end
	for index = 1, 5 do
		add(vec(0.8, 0.7, 1.4), rot(0, index * 72, 0) * cf(0, 0.3, -1.6) * rot(-16, 0, 0), WOOD_DARK)
	end
end)
local function log(parent: Instance, at: CFrame, s: number, random: Random)
	box(parent, vec(3.4, 0.1, 2.4) * s, at * cf(-1.4 * s, 0.06, 0.8 * s), rgb(178, 92, 44), GHOST)
	box(parent, vec(1.6, 0.1, 1.6) * s, at * cf(-3 * s, 0.07, -0.4 * s), rgb(196, 108, 52), GHOST)
	Bake.Place(parent, if random:NextNumber() < 0.6 then "Log" else "Stump", at * rot(0, random:NextNumber(0, 180), 0), s, true)
end

local BALL, CYLINDER = Enum.PartType.Ball, Enum.PartType.Cylinder

-- Vorlage ohne Varianten als Prop
local function kit(key: string, build: (add: Bake.Add, random: Random) -> (), collide: number?): Prop
	Bake.Define(key, build)
	return function(parent, at, s, random)
		Bake.Place(parent, key, at * rot(0, random:NextInteger(0, 11) * 30, 0), s, true)
		if collide and at.Position.Y < 1 then
			box(parent, vec(collide, 8, collide) * s, at * cf(0, 4 * s, 0), WHITE, { Transparency = 1, Shadow = false })
		end
	end
end

local palm = kit("Palm", function(add, random)
	local bark = rgb(168, 112, 62)
	local x, y = 0, 0
	for index = 0, 8 do
		local width = 1.9 - index * 0.1
		add(vec(width, 1.35, width), cf(x, y + 0.6, 0) * rot(0, index * 24, -index * 2.4), mix(bark, random, 0.12), true)
		add(vec(width + 0.35, 0.35, width + 0.35), cf(x, y + 1.15, 0) * rot(0, index * 24, -index * 2.4), bark:Lerp(BLACK, 0.22))
		x += index * 0.055
		y += 1.22
	end
	local top = cf(x, y + 0.3, 0)
	for leaf = 0, 7 do
		local turn = top * rot(0, leaf * 45, 0)
		local green1 = if leaf % 2 == 0 then rgb(48, 160, 52) else rgb(96, 200, 56)
		for part = 0, 4 do
			local drop = -part * part * 0.28 + part * 0.25
			local spot = turn * cf(0, drop, -0.9 - part * 1.35) * rot(-8 - part * 13, 0, 0)
			add(vec(1.9 - part * 0.24, 0.26, 1.7), spot, green1:Lerp(BLACK, part * 0.04), part < 3)
			for _, side in { -1, 1 } do
				add(vec(0.9, 0.18, 0.55), spot * cf(side * (1 - part * 0.1), -0.14, 0.2) * rot(0, side * 28, side * -20), mix(green1, random, 0.14))
			end
		end
	end
	for index = 0, 3 do
		add(vec(0.95, 0.95, 0.95), top * rot(0, index * 90 + 20, 0) * cf(0, -0.7, -0.9), rgb(112, 64, 34), false, BALL)
	end
end, 1.8)

local cactus = kit("Cactus", function(add, random)
	local body = rgb(52, 158, 74)
	local function column(base: CFrame, width: number, height: number)
		for turn = 0, 1 do
			add(vec(width, height, width * 0.72), base * cf(0, height / 2, 0) * rot(0, turn * 90, 0), body, true)
		end
		add(vec(width * 0.7, 0.4, width * 0.7), base * cf(0, height + 0.15, 0), body:Lerp(WHITE, 0.2))
		for index = 0, math.floor(height * 1.6) do
			add(vec(0.16, 0.34, 0.16), base * cf(0, 0.5 + index * 0.6, 0) * rot(0, index * 97, 0) * cf(0, 0, -width * 0.52), rgb(250, 246, 210))
		end
	end
	column(cf(), 2.2, 7.4)
	for _, side in { -1, 1 } do
		local y = 2.6 + side * 0.5
		add(vec(2, 1.3, 1.3), cf(side * 1.8, y, 0), body:Lerp(BLACK, 0.08), true)
		column(cf(side * 2.6, y - 0.4, 0), 1.35, 3 + side * 0.4)
	end
	for index = 0, 2 do
		add(vec(0.7, 0.5, 0.7), cf((index - 1) * 2.6, 7.8 - math.abs(index - 1) * 2.6, 0) * rot(0, 45, 0), mix(rgb(255, 90, 150), random, 0.1))
	end
end, 2)

local lollipop = kit("Lollipop", function(add)
	add(vec(0.6, 8, 0.6), cf(0, 4, 0), WHITE, true)
	for index = 0, 6 do
		add(vec(0.66, 0.5, 0.66), cf(0, 0.6 + index * 1.05, 0) * rot(0, 0, 18), rgb(255, 90, 130))
	end
	local center = cf(0, 10, 0) * rot(0, 90, 0)
	add(vec(1.1, 6.4, 6.4), center, rgb(255, 104, 176), true, CYLINDER)
	add(vec(1.3, 5.6, 5.6), center, rgb(255, 238, 248), true, CYLINDER)
	-- Spirale
	for index = 0, 15 do
		local radius = 0.35 + index * 0.155
		add(vec(1.5, 0.62, 0.95), center * rot(index * 38, 0, 0) * cf(0, 0, radius), if index % 2 == 0 then rgb(255, 104, 176) else rgb(90, 214, 240))
	end
end, 1.2)

local cottonTree = tree(rgb(150, 92, 58), { rgb(120, 200, 255), rgb(172, 224, 255), rgb(232, 248, 255) })
local gumdrop = kit("Gumdrop", function(add, random)
	for index, info in { { 0, 0, 1.7, rgb(255, 90, 120) }, { 1.7, 0.6, 1.2, rgb(110, 220, 110) }, { -1.2, 1.1, 1, rgb(255, 196, 60) } } :: { { any } } do
		local x, z, r, color = info[1], info[2], info[3], info[4]
		add(vec(r * 2, r * 1.2, r * 2), cf(x, r * 0.55, z), color, index == 1, CYLINDER)
		add(vec(r * 2, r * 2, r * 2), cf(x, r * 1.05, z), color:Lerp(WHITE, 0.08), true, BALL)
		for sugar = 1, 9 do
			add(vec(0.2, 0.2, 0.2), cf(x, r * 1.05, z) * rot(random:NextNumber(10, 70), sugar * 40, 0) * cf(0, 0, -r) * rot(20, 45, 0), WHITE)
		end
	end
end)
local donut = kit("Donut", function(add, random)
	for index = 0, 11 do
		local turn = rot(0, index * 30, 0)
		add(vec(1.3, 0.9, 1.5), turn * cf(0, 0.45, -1.6), rgb(224, 160, 92), true)
		add(vec(1.24, 0.5, 1.4), turn * cf(0, 1, -1.6), rgb(255, 120, 186), true)
		add(vec(0.4, 0.14, 0.16), turn * cf(random:NextNumber(-0.3, 0.3), 1.3, -random:NextNumber(1.2, 2)) * rot(0, index * 50, 0), if index % 3 == 0 then WHITE elseif index % 3 == 1 then rgb(255, 224, 80) else rgb(100, 220, 255))
	end
end)

local function coral(key: string, color: Color3): Prop
	return kit(key, function(add, random)
		local function branch(at: CFrame, length: number, width: number, depth: number)
			add(vec(width, length, width), at * cf(0, length / 2, 0), mix(color, random, 0.12), depth > 1)
			add(vec(width * 1.2, width * 0.8, width * 1.2), at * cf(0, length, 0), color:Lerp(WHITE, 0.3))
			if depth > 0 then
				for _, side in { -1, 1 } do
					branch(at * cf(0, length * 0.8, 0) * rot(random:NextNumber(-22, 22), random:NextNumber(-40, 40), side * random:NextNumber(26, 46)), length * 0.74, width * 0.74, depth - 1)
				end
			end
		end
		for index = 0, 2 do
			branch(rot(0, index * 120, 0) * cf(0, 0, -0.6) * rot(-14, 0, 0), 2.8 - index * 0.3, 1.05, 3)
		end
		add(vec(3.4, 0.8, 3.4), cf(0, 0.3, 0) * rot(0, 30, 0), rgb(78, 110, 150), true)
	end)
end
local kelp = kit("Kelp", function(add, random)
	for stalk = 0, 4 do
		local base = rot(0, stalk * 72, 0) * cf(0, 0, if stalk == 0 then 0 else -1.1)
		for index = 0, 9 - stalk do
			local sway = math.sin(index * 0.8 + stalk) * 0.5
			add(vec(0.4, 1.2, 0.3), base * cf(sway, 0.6 + index * 1.05, 0) * rot(0, 0, math.cos(index * 0.8 + stalk) * -16), rgb(40, 150, 92), index % 3 == 0)
			add(vec(1.2, 0.5, 0.18), base * cf(sway + (index % 2 - 0.5) * 1.1, 0.9 + index * 1.05, 0) * rot(0, 0, (index % 2 - 0.5) * 60), mix(rgb(84, 200, 110), random, 0.16))
		end
	end
end)
local shellProp = kit("Shell", function(add)
	for index = 0, 6 do
		add(vec(0.62, 2.4 - math.abs(index - 3) * 0.2, 0.5), cf(0, 0.3, 0) * rot(-34, 0, (index - 3) * 19) * cf(0, 1.3, 0), if index % 2 == 0 then rgb(255, 176, 190) else rgb(255, 226, 226), index % 2 == 1)
	end
	add(vec(1, 0.6, 0.9), cf(0, 0.3, 0), rgb(255, 150, 170), true)
	add(vec(0.8, 0.8, 0.8), cf(0.9, 0.4, -0.9), rgb(250, 250, 255), true, BALL)
end)

-- Pilz so gross wie ein Baum, mit Lamellen und Leuchtpunkten
local function bigMushroom(key: string, cap: Color3, dot: Color3): Prop
	return kit(key, function(add, random)
		local stem = rgb(236, 224, 240)
		for index = 0, 5 do
			local width = 2.6 - index * 0.16
			for turn = 0, 1 do
				add(vec(width, 1.6, width * 0.6), cf(index * 0.07, 0.7 + index * 1.4, 0) * rot(0, turn * 90 + index * 14, 0), mix(stem, random, 0.07), turn == 0)
			end
		end
		for index = 0, 9 do
			add(vec(2, 0.5, 1.1), cf(0.4, 7, 0) * rot(0, index * 36, 0) * cf(0, 0, -1.7) * rot(-22, 0, 0), stem:Lerp(WHITE, 0.4))
		end
		local profile = { { 11.4, 8.2 }, { 11, 9 }, { 9.8, 9.8 }, { 7.8, 10.6 }, { 5, 11.3 } }
		for layer, info in profile do
			for turn = 0, 3 do
				local shadeColor = if layer == 1 then cap:Lerp(BLACK, 0.25) else cap:Lerp(WHITE, (layer - 2) * 0.07)
				add(vec(info[1], 0.86, info[1] * 0.42), cf(0.4, info[2], 0) * rot(0, turn * 45, 0), shadeColor, turn % 2 == 0)
			end
		end
		for index = 0, 13 do
			local turn = cf(0.4, 7.95, 0) * rot(0, index * 360 / 14, 0)
			add(vec(0.24, 0.7, 4), turn * cf(0, -0.25, -2.9), rgb(255, 214, 240))
		end
		for index = 0, 8 do
			local layer = index % 3 + 2
			local info = profile[layer]
			add(vec(1.3, 0.4, 1.1), cf(0.4, info[2] + 0.34, 0) * rot(0, index * 45, 0) * cf(0, 0, -info[1] / 2 + 0.7), dot, index % 3 == 0)
		end
		add(vec(1.6, 0.4, 1.6), cf(0.4, 11.8, 0), dot)
	end, 2.4)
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

function Scenery.Lantern(parent: Instance, at: CFrame, lit: boolean, wood: Color3?)
	local post = wood or WOOD
	box(parent, vec(1.9, 0.8, 1.9), at * cf(0, 0.4, 0), BLACK)
	box(parent, vec(2.1, 0.25, 2.1), at * cf(0, 0.85, 0), GOLD, GHOST)
	box(parent, vec(1, 7.4, 1), at * cf(0, 4.2, 0), post)
	box(parent, vec(0.9, 0.9, 4), at * cf(0, 7.2, -1.2), post:Lerp(WHITE, 0.08))
	box(parent, vec(0.6, 0.6, 2.2), at * cf(0, 6, -0.9) * rot(42, 0, 0), post, GHOST)
	box(parent, vec(1.2, 0.5, 1.2), at * cf(0, 8, 0), GOLD, GHOST)
	local lamp = box(parent, vec(1.3, 1.6, 1.3), at * cf(0, 5.3, -2.7), GLOW, GLOWING)
	box(parent, vec(1.9, 0.45, 1.9), at * cf(0, 6.3, -2.7), BLACK, GHOST)
	box(parent, vec(1.8, 0.35, 1.8), at * cf(0, 4.35, -2.7), BLACK, GHOST)
	for _, x in { -0.72, 0.72 } do
		box(parent, vec(0.22, 1.7, 1.6), at * cf(x, 5.3, -2.7), BLACK, GHOST)
	end
	if lit then
		local light = Instance.new("PointLight")
		light.Color = GLOW
		light.Range = 18
		light.Brightness = 1.6
		light.Parent = lamp
	end
end

-- Torrahmen aus versetzten Steinblöcken mit dunklem Gang
function Scenery.Door(parent: Instance, at: CFrame, id: string)
	Bake.Place(parent, `Door{id}`, at, 1, false)
end

function Scenery.Ivy(parent: Instance, at: CFrame, id: string, scale: number)
	Bake.Place(parent, `Ivy{id}`, at, scale, false)
end

-- Verkleidung eines Wandstücks: Fels und Grasfransen. variant 1-2, upper: höhere Stufe mit längeren Fransen
function Scenery.Wall(parent: Instance, at: CFrame, id: string, variant: number, upper: boolean)
	Bake.Place(parent, `Wall{id}{if upper then "U" else "L"}{variant}`, at, 1, false)
end

local function defineWalls(id: string, biome: Biome)
	local height = Map.TerraceHeight
	for _, upper in { true, false } do
		for variant = 1, 2 do
			Bake.Define(`Wall{id}{if upper then "U" else "L"}{variant}`, function(add, random)
				local rock = biome.Rock[1]
				if biome.Bricks then
					for row = 0, 4 do
						local x = -5 - random:NextNumber(0, 2)
						while x < 5 do
							local wide = random:NextNumber(2.4, 4.4)
							local left, right = math.max(x, -5), math.min(x + wide, 5)
							if right - left > 0.5 then
								local deep = random:NextNumber(0.2, 0.75)
								add(vec(right - left - 0.08, height / 5 - 0.08, deep), cf((left + right) / 2, height * (row + 0.5) / 5, -deep / 2), mix(biome.Rock[random:NextInteger(1, 2)], random, 0.09))
							end
							x += wide
						end
					end
				else
					-- grosse, unregelmässige Erdschollen
					local x = -5
					while x < 4.8 do
						local wide = math.min(random:NextNumber(1.6, 3.2), 5 - x)
						local split = height * random:NextNumber(0.3, 0.6)
						for part = 0, 1 do
							local deep = random:NextNumber(0.15, 0.9)
							local low, high = if part == 0 then 0 else split, if part == 0 then split else height - 1
							add(vec(wide, high - low, deep), cf(x + wide / 2, (low + high) / 2, -deep / 2), mix(if part == 0 then rock else biome.Rock[2], random, 0.1))
						end
						x += wide
					end
				end
				-- Fransen: hinten lang und dunkel, vorn kürzer und heller, in Büscheln
				local cap = biome.Cap[1]
				local phase = random:NextNumber(0, 6)
				local reach = height * (if upper then 0.62 else 0.42)
				local columns = 13
				for column = 0, columns - 1 do
					local x = -5 + 10 * (column + 0.5) / columns
					local clump = 0.5 + 0.5 * math.sin(column * 0.95 + phase)
					local long = reach * (0.35 + 0.65 * clump) * random:NextNumber(0.7, 1.1) + 0.8
					add(vec(10 / columns + 0.1, long, 0.7), cf(x, height - 0.6 - long / 2, -0.75 - random:NextNumber(0, 0.4)) * rot(random:NextNumber(-3, 3), 0, 0), cap:Lerp(BLACK, random:NextNumber(0.06, 0.22)), column % 2 == 0)
					local short = long * random:NextNumber(0.35, 0.72)
					add(vec(random:NextNumber(0.6, 1.1), short, 0.6), cf(x + random:NextNumber(-0.3, 0.3), height - 0.4 - short / 2, -1.35 - random:NextNumber(0, 0.35)) * rot(random:NextNumber(-7, 2), 0, random:NextNumber(-4, 4)), cap:Lerp(biome.Tip, random:NextNumber(0, 0.3)))
					if column % 2 == variant % 2 then
						add(vec(random:NextNumber(0.9, 1.7), random:NextNumber(0.5, 0.8), random:NextNumber(1, 1.8)), cf(x, height - 0.1, -0.9) * rot(-random:NextNumber(4, 20), random:NextNumber(-20, 20), 0), cap:Lerp(biome.Tip, random:NextNumber(0.3, 0.9)))
					end
				end
				add(vec(10.02, 0.9, 1.5), cf(0, height - 0.42, -0.7), cap, true)
			end)
		end
	end

	Bake.Define(`Door{id}`, function(add, random)
		local color = biome.Door
		add(vec(4.4, 7.4, 0.5), cf(0, 3.7, -0.75), rgb(18, 22, 46), true)
		for _, side in { -1, 1 } do
			for index = 0, 6 do
				local wide = if (index + side) % 2 == 0 then 1.45 else 1.1
				add(vec(wide, 1.08, 1.5 + random:NextNumber(0, 0.25)), cf(side * (1.75 + wide / 2), 0.54 + index * 1.1, -0.9), mix(color, random, 0.16), index % 2 == 0)
			end
		end
		add(vec(1.4, 1.1, 1.7), cf(-1.3, 7.75, -0.9), mix(color, random, 0.12), true)
		add(vec(1.4, 1.1, 1.7), cf(1.3, 7.75, -0.9), mix(color, random, 0.12), true)
		add(vec(1.5, 1.4, 1.9), cf(0, 7.9, -0.9), color:Lerp(WHITE, 0.3), true)
		add(vec(4.6, 0.6, 1.5), cf(0, 8.6, -0.85), color:Lerp(BLACK, 0.08))
		add(vec(0.6, 0.6, 0.3), cf(0, 7.9, -1.9) * rot(0, 0, 45), biome.Vine or GOLD)
		add(vec(4.8, 0.35, 2.4), cf(0, 0.17, -1.2), color:Lerp(BLACK, 0.12))
	end)

	Bake.Define(`Ivy{id}`, function(add, random)
		local color = biome.Vine or biome.Cap[1]
		for row = 0, 8 do
			local wide = 1.9 * math.sin(math.pi * (0.3 + row / 13)) * (1 - row * 0.05)
			for index = 0, 3 do
				local x = (index - 1.5) / 1.5 * wide + random:NextNumber(-0.25, 0.25)
				local size = random:NextNumber(0.75, 1.15)
				local leaf = if biome.Blossom and random:NextNumber() < 0.3 then biome.Blossom else mix(color, random, 0.25)
				add(vec(size, size * 0.8, 0.5), cf(x, -row * 0.72 + random:NextNumber(-0.2, 0.2), -1.2 - random:NextNumber(0, 0.7)) * rot(-28, random:NextNumber(-25, 25), 45), leaf, row % 2 == 0 and index % 2 == 0)
			end
		end
	end)
end

-- leuchtender Fall über eine Terrassenkante (Wasser oder Lava)
function Scenery.Fall(parent: Instance, at: CFrame, height: number, colors: { Color3 })
	for index = 0, 3 do
		for row = 0, 2 do
			box(parent, vec(1.25, height / 3, 0.5), at * cf((index - 1.5) * 1.25, height * (row + 0.5) / 3, -0.7 - (index + row) % 2 * 0.2), colors[(index + row) % #colors + 1], GLOWING)
		end
	end
	box(parent, vec(5.4, 0.5, 4), at * cf(0, height + 0.1, 1), colors[1], GLOWING)
	box(parent, vec(6.4, 0.3, 3), at * cf(0, 0.2, -1.6), colors[#colors]:Lerp(WHITE, 0.3), GLOWING)
end

-- schwebende Funken, Blüten oder Flocken über einer Fläche
function Scenery.Air(parent: Instance, center: Vector3, size: Vector3, colors: { Color3 }, rate: number, fall: number)
	local area = box(parent, size, center, WHITE, { Transparency = 1, Ghost = true, Shadow = false })
	area.Name = "Air"
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colors[1]), ColorSequenceKeypoint.new(1, colors[#colors]) })
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.7), NumberSequenceKeypoint.new(1, 0) })
	emitter.LightEmission = 0.7
	emitter.Lifetime = NumberRange.new(5, 9)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = vec(0, fall, 0)
	emitter.Parent = area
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
	for index = 0, 8 do
		local width = 13 - index * 1.15
		box(parent, vec(width, 1.6, width * 0.94), at * cf(0, 0.8 + index * 1.6, 0), if index % 2 == 0 then rgb(58, 26, 36) else rgb(84, 38, 46))
	end
	box(parent, vec(3.8, 0.8, 3.6), at * cf(0, 14.6, 0), rgb(255, 200, 60), { Neon = true })
	for _, spot in { vec(1.7, 15.2, 0), vec(-1.7, 15.2, 0.6), vec(0.2, 15.2, -1.7) } do
		box(parent, vec(1.2, 1.4, 1.2), at * cf(spot), rgb(70, 32, 40))
	end
	for turn = 0, 2 do
		for index = 0, 8 do
			local width = 13 - index * 1.15
			local x = math.sin(index * 1.1 + turn * 2) * 0.7 + (turn - 1) * width * 0.27
			box(parent, vec(1.3, 1.65, 0.4), at * cf(x, 0.8 + index * 1.6, -width * 0.47 - 0.1), rgb(255, 84 + index * 14, 20), GLOWING)
		end
	end
	for index = 0, 3 do
		box(parent, vec(3, 2.2, 3) * (0.7 + index * 0.25), at * cf(index * 0.8, 17 + index * 2.6, index % 2) * rot(0, index * 30, 0), rgb(120, 96, 110), { Ghost = true, Shadow = false, Transparency = 0.3 + index * 0.12 })
	end
end

local function crystalGrove(parent: Instance, at: CFrame, random: Random)
	crystals({ rgb(80, 215, 255), rgb(120, 235, 255), rgb(70, 160, 255) }, 6)(parent, at, 1.7, random)
	mushroom(rgb(176, 84, 250), WHITE, false)(parent, at * cf(-7.5, 0, 0), 3.6, random)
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

Bake.Define("Pyramid", function(add, random)
	local sand = rgb(238, 190, 104)
	for index = 0, 9 do
		local width = 13 - index * 1.25
		add(vec(width, 1.1, width), cf(0, 0.55 + index * 1.1, 0), sand:Lerp(if index % 2 == 0 then BLACK else WHITE, 0.07), true)
		for block = 1, 5 do
			local side = rot(0, random:NextInteger(0, 3) * 90, 0)
			add(vec(random:NextNumber(1.2, 2.2), 0.9, 0.3), side * cf(random:NextNumber(-0.4, 0.4) * width, 0.55 + index * 1.1, -width / 2), mix(sand, random, 0.14))
		end
	end
	add(vec(1.4, 1.5, 1.4), cf(0, 11.6, 0), GOLD, true)
	-- Eingang mit Treppe, Fackelschalen und Obelisken
	add(vec(3.4, 4.4, 2), cf(0, 2.2, -6), sand:Lerp(BLACK, 0.18), true)
	add(vec(2, 3.4, 0.4), cf(0, 1.7, -7), BLACK, true)
	add(vec(4.2, 0.8, 2.6), cf(0, 4.7, -6), rgb(60, 160, 190))
	for _, x in { -4.8, 4.8 } do
		add(vec(1.3, 5.4, 1.3), cf(x, 2.7, -6.2), sand:Lerp(WHITE, 0.15), true)
		add(vec(0.9, 0.9, 0.9), cf(x, 5.7, -6.2) * rot(0, 45, 0), GOLD)
		for mark = 0, 2 do
			add(vec(0.6, 0.5, 0.1), cf(x, 1.6 + mark * 1.2, -6.9), rgb(60, 160, 190))
		end
	end
end)
Bake.Define("CandyCastle", function(add, random)
	local ginger, icing, pink = rgb(196, 122, 66), rgb(255, 250, 252), rgb(255, 120, 186)
	add(vec(10, 6, 6.5), cf(0, 3, 0), ginger, true)
	add(vec(3, 4.2, 0.5), cf(0, 2.1, -3.4), rgb(110, 60, 40), true)
	add(vec(3.8, 0.7, 0.7), cf(0, 4.5, -3.4), icing)
	for index = 0, 9 do
		add(vec(1.02, random:NextNumber(0.7, 1.9), 0.6), cf(-4.5 + index, 5.6, -3.3), icing)
	end
	add(vec(10.6, 0.8, 7.1), cf(0, 6.3, 0), icing, true)
	for side = -1, 1 do
		local x, height, z = side * 5, if side == 0 then 12 else 8.5, if side == 0 then 1 else -0.8
		add(vec(height, 4, 4), cf(x, height / 2, z) * rot(0, 0, 90), if side == 0 then rgb(255, 196, 224) else ginger:Lerp(WHITE, 0.12), true, CYLINDER)
		for stripe = 0, 3 do
			add(vec(0.6, 4.2, 4.2), cf(x, 1.6 + stripe * height * 0.24, z) * rot(0, 0, 90), if stripe % 2 == 0 then pink else icing, false, CYLINDER)
		end
		-- Eistüten-Dach
		for cone = 0, 4 do
			local width = 5 - cone
			add(vec(1, width, width), cf(x, height + 0.4 + cone * 0.95, z) * rot(0, 0, 90), if cone % 2 == 0 then pink else rgb(120, 226, 236), true, CYLINDER)
		end
		add(vec(1.2, 1.2, 1.2), cf(x, height + 5.4, z), rgb(236, 40, 64), true, BALL)
		add(vec(1.1, 1.6, 0.3), cf(x, height * 0.72, z - 2.05), rgb(255, 226, 120))
	end
	local drops = { rgb(255, 90, 120), rgb(110, 220, 110), rgb(255, 206, 70), rgb(110, 190, 255) }
	for index = 0, 5 do
		add(vec(0.8, 0.8, 0.8), cf(-4 + index * 1.6, 0.4 + index % 2 * 3.1, -3.4), drops[index % 4 + 1], false, BALL)
	end
end)
Bake.Define("Shipwreck", function(add, random)
	local tilt = cf(0, 1.6, 0) * rot(8, 0, 13)
	local wood = rgb(126, 78, 48)
	for plank = 0, 3 do
		for _, side in { -1, 1 } do
			for part = -3, 3 do
				local taper = 1 - (math.abs(part) / 3.6) ^ 2 * 0.6
				if not (plank == 2 and part == 1 and side == -1) then
					add(vec(2.3, 1.15, 0.5), tilt * cf(part * 2.1, plank * 1.1, side * (1.3 + plank * 0.55) * taper) * rot(side * 18, -side * part * 5, 0), mix(wood, random, 0.2), plank % 2 == 0)
				end
			end
		end
	end
	add(vec(12.6, 0.4, 4.2), tilt * cf(0, 2.7, 0), rgb(168, 112, 66), true)
	add(vec(3.6, 2.8, 4.8), tilt * cf(-5.4, 4.2, 0), wood:Lerp(BLACK, 0.12), true)
	add(vec(4.2, 0.5, 5.4), tilt * cf(-5.4, 5.7, 0), rgb(196, 140, 84))
	for _, z in { -1.2, 1.2 } do
		add(vec(1, 1, 0.3), tilt * cf(-3.55, 4.4, z) * rot(0, 90, 0), rgb(255, 224, 120))
	end
	for index, x in { -1, 3.6 } do
		add(vec(0.7, 10 - index * 1.4, 0.7), tilt * cf(x, 7.5 - index * 0.7, 0), wood:Lerp(BLACK, 0.2), true)
		add(vec(0.4, 0.4, 6), tilt * cf(x, 10 - index, 0), wood)
		for strip = 0, 3 do
			local long = random:NextNumber(2, 4.6)
			add(vec(0.18, long, 1.3), tilt * cf(x - 0.3, 9.9 - index - long / 2, -2.2 + strip * 1.45) * rot(0, 0, 6), if strip % 2 == 0 then rgb(240, 236, 220) else rgb(226, 74, 74))
		end
	end
	for index = 0, 6 do
		add(vec(0.9, random:NextNumber(1, 2.4), 0.9), rot(0, index * 51, 0) * cf(0, 0.7, -random:NextNumber(3, 6)) * rot(14, 0, 10), if index % 2 == 0 then rgb(255, 110, 120) else rgb(255, 196, 80))
	end
	add(vec(1.8, 1.2, 1.2), cf(3.6, 0.6, -4.6) * rot(0, 24, 0), rgb(150, 92, 44), true)
	add(vec(1.6, 0.4, 1), cf(3.6, 1.3, -4.6) * rot(0, 24, 0), GOLD)
end)
Bake.Define("ShroomHouse", function(add, random)
	local wall, cap = rgb(244, 230, 214), rgb(214, 48, 96)
	for turn = 0, 3 do
		add(vec(7, 7, 2.9), cf(0, 3.5, 0) * rot(0, turn * 45, 0), mix(wall, random, 0.04), true)
		add(vec(7.6, 1, 3.1), cf(0, 0.5, 0) * rot(0, turn * 45, 0), rgb(130, 116, 140), true)
	end
	for layer, width in { 13, 13.4, 12, 9.6, 6.4, 3 } do
		for turn = 0, 3 do
			add(vec(width, 1, width * 0.42), cf(0, 6.6 + layer * 0.9, 0) * rot(0, turn * 45, 0), if layer == 1 then cap:Lerp(BLACK, 0.3) else cap:Lerp(WHITE, (layer - 2) * 0.05), turn % 2 == 0)
		end
		if layer > 1 and layer < 6 then
			for dot = 0, 4 do
				add(vec(1.5, 0.5, 1.3), cf(0, 7.05 + layer * 0.9, 0) * rot(0, dot * 72 + layer * 31, 0) * cf(0, 0, -width / 2 + 0.9), WHITE)
			end
		end
	end
	add(vec(2.4, 3.8, 0.6), cf(0, 1.9, -3.5), rgb(112, 64, 44), true)
	add(vec(1.8, 1, 0.6), cf(0, 4.1, -3.5), rgb(112, 64, 44))
	add(vec(0.4, 0.4, 0.3), cf(0.7, 2, -3.9), GOLD)
	for _, x in { -2.3, 2.3 } do
		add(vec(1.4, 1.5, 0.4), cf(x, 4, -3) * rot(0, -x * 13, 0), rgb(255, 226, 120), true)
		add(vec(0.2, 1.6, 0.5), cf(x, 4, -3.06) * rot(0, -x * 13, 0), rgb(112, 64, 44))
	end
	add(vec(1.4, 3.6, 1.4), cf(3.6, 11.4, 1.4) * rot(0, 0, -8), rgb(150, 130, 150), true)
	for step = 0, 2 do
		add(vec(2.8 - step * 0.3, 0.3, 1), cf(0, 0.15 + step * 0.2, -5.4 + step * 0.7), rgb(170, 160, 186))
	end
end)

local function placed(key: string): Prop
	return function(parent, at)
		Bake.Place(parent, key, at, 1, true)
	end
end

-- leuchtender Koi, der über dem Kirschblüten-See seine Kreise zieht
function Scenery.SkyKoi(parent: Instance, center: CFrame, radius: number)
	local model = spinner(parent, "SkyKoi", center, "Y", 0.03, 2)
	local orange, light = rgb(255, 104, 24), rgb(255, 206, 80)
	for index = 0, 17 do
		local size = if index == 0 then 3 else 3.4 * (1 - index / 20)
		local spot = center * rot(0, -index * 6.4, 0) * cf(0, math.sin(index * 0.55) * 1.8, -radius)
		box(model, vec(2.3, size, size * 0.9), spot, if index % 5 == 2 then rgb(255, 226, 190) else orange, GLOWING)
		box(model, vec(1.4, 0.8, 0.5), spot * cf(0, size / 2 + 0.3, 0), light, GLOWING)
		if index == 3 or index == 9 then
			for _, side in { -1, 1 } do
				box(model, vec(2.2, 0.3, 3), spot * cf(-0.4, -0.6, side * 2.6) * rot(side * 24, side * 20, 0), light, GLOWING)
			end
		end
	end
	for _, side in { -1, 1 } do
		box(model, vec(0.7, 0.8, 0.3), center * cf(0.6, 0.5, -radius + side * 1.4), BLACK, GHOST)
		box(model, vec(4.4, 0.4, 2), center * rot(0, -18 * 6.4, 0) * cf(-1.4, side * 1.4, -radius) * rot(0, 0, side * 32), light, GLOWING)
	end
end

function Scenery.Comet(parent: Instance, at: CFrame, color: Color3)
	for index = 0, 7 do
		local size = 2.4 - index * 0.27
		box(parent, vec(size, size, size * 1.6), at * cf(0, 0, index * 2.6) * rot(0, 0, index * 20), color:Lerp(WHITE, 0.7 - index * 0.09), { Neon = true, Ghost = true, Shadow = false, Transparency = index * 0.09 })
	end
end

Scenery.Crystals = crystals

Scenery.Landmarks = {
	Meadow = windmill, Sakura = teaHouse, Snow = iceCastle, Volcano = volcano,
	Desert = placed("Pyramid"), Candy = placed("CandyCastle"), Reef = placed("Shipwreck"), Mushroom = placed("ShroomHouse"), Crystal = crystalGrove, Cosmos = observatory,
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

local green = { rgb(34, 128, 36), rgb(74, 182, 42), rgb(170, 232, 66) }
local lime = { rgb(66, 146, 32), rgb(128, 196, 46), rgb(212, 238, 92) }
local pinkLeaves = { rgb(236, 100, 176), rgb(252, 142, 204), rgb(255, 190, 226) }
local lilac = { rgb(214, 160, 220), rgb(244, 200, 238), rgb(255, 232, 250) }
local violetLeaves = { rgb(112, 52, 214), rgb(146, 80, 240), rgb(188, 128, 255) }
local goldLeaves = { rgb(206, 150, 40), rgb(234, 184, 64), rgb(255, 222, 120) }
local fireLeaves = { rgb(206, 52, 18), rgb(240, 90, 24), rgb(255, 150, 44) }
local oak, birch = rgb(104, 58, 38), rgb(178, 194, 232)

Scenery.Biomes = {
	Meadow = {
		Tip = rgb(170, 226, 60),
		Stone = rgb(176, 186, 214), Air = { Colors = { rgb(255, 250, 170), rgb(190, 255, 130) }, Fall = 0.1 },
		Cap = { rgb(60, 164, 24), rgb(68, 174, 28) }, Rock = { rgb(168, 78, 44), rgb(136, 62, 40) },
		Floor = { rgb(94, 190, 24), rgb(110, 206, 34) }, Water = { rgb(40, 168, 246), rgb(66, 190, 255) },
		Bricks = false, Door = rgb(190, 204, 236), Vine = rgb(30, 126, 52),
		Trees = { tree(oak, green), tree(birch, lime), pine(rgb(34, 110, 170), false), pine(rgb(30, 130, 84), false), tree(oak, green) },
		Small = { mushroom(rgb(226, 42, 42), WHITE, false), log :: any, bush(green, rgb(255, 90, 110)), flowers({ WHITE, rgb(255, 220, 80), rgb(120, 150, 255) }), rocks(rgb(140, 146, 160)) },
	},
	Sakura = {
		Tip = rgb(160, 222, 70),
		Stone = rgb(255, 226, 238), Blossom = rgb(255, 224, 242), Air = { Colors = { rgb(255, 180, 220), rgb(255, 224, 240) }, Fall = -0.3 },
		Cap = { rgb(66, 166, 34), rgb(74, 176, 38) }, Rock = { rgb(168, 78, 44), rgb(136, 62, 40) },
		Floor = { rgb(244, 130, 186), rgb(255, 168, 210) }, Water = { rgb(250, 128, 190), rgb(255, 160, 210) },
		Bricks = false, Door = rgb(190, 192, 204), Vine = rgb(240, 130, 210),
		Trees = { tree(oak, pinkLeaves), tree(oak, lilac), tree(oak, pinkLeaves), bamboo :: any, skyLantern :: any },
		Small = { bamboo :: any, bush(pinkLeaves, WHITE), flowers({ rgb(255, 120, 190), WHITE }), tree(oak, lilac) },
	},
	Snow = {
		Tip = rgb(255, 255, 255),
		Stone = rgb(170, 188, 226), Vine = rgb(206, 230, 255), Air = { Colors = { WHITE, rgb(200, 230, 255) }, Fall = -0.4 },
		Cap = { rgb(212, 226, 250), rgb(192, 212, 244) }, Rock = { rgb(58, 82, 150), rgb(44, 64, 126) },
		Floor = { rgb(170, 200, 242), rgb(198, 218, 250) }, Water = { rgb(110, 214, 255), rgb(150, 230, 255) },
		Bricks = true, Door = rgb(110, 214, 255),
		Trees = { pine(rgb(40, 122, 112), true), pine(rgb(44, 104, 178), false), pine(rgb(40, 122, 112), true), crystals({ rgb(90, 200, 255), rgb(150, 230, 255) }, 4) },
		Small = { rocks(rgb(205, 225, 245)), crystals({ rgb(90, 200, 255), rgb(150, 230, 255) }, 3), pine(rgb(40, 122, 112), true) },
	},
	Desert = {
		Tip = rgb(255, 236, 170), Stone = rgb(222, 176, 106), Vine = rgb(116, 168, 62), Blossom = rgb(255, 120, 150),
		Air = { Colors = { rgb(255, 236, 170), rgb(250, 206, 120) }, Fall = 0 },
		Cap = { rgb(240, 200, 112), rgb(248, 210, 124) }, Rock = { rgb(214, 142, 74), rgb(188, 118, 62) },
		Floor = { rgb(242, 202, 118), rgb(250, 214, 136) }, Water = { rgb(40, 190, 206), rgb(74, 212, 222) },
		Bricks = true, Door = rgb(250, 228, 176),
		Trees = { palm, cactus, palm, cactus }, Small = { cactus, rocks(rgb(206, 140, 80)), bush({ rgb(120, 150, 50), rgb(156, 184, 66), rgb(200, 214, 100) }, rgb(255, 110, 150)) },
	},
	Candy = {
		Tip = WHITE, Stone = rgb(255, 246, 250), Vine = rgb(255, 120, 186), Blossom = WHITE,
		Air = { Colors = { rgb(255, 170, 220), rgb(170, 240, 255) }, Fall = -0.1 },
		Cap = { rgb(255, 156, 208), rgb(255, 170, 216) }, Rock = { rgb(140, 80, 48), rgb(114, 62, 40) },
		Floor = { rgb(146, 232, 204), rgb(176, 244, 220) }, Water = { rgb(255, 116, 178), rgb(255, 146, 198) },
		Bricks = false, Door = rgb(255, 232, 242), Post = rgb(214, 54, 84),
		Trees = { lollipop, cottonTree, lollipop }, Small = { gumdrop, donut, lollipop, gumdrop }, Float = donut,
	},
	Reef = {
		Tip = rgb(150, 250, 220), Stone = rgb(240, 226, 180), Vine = rgb(40, 160, 110), Blossom = rgb(255, 130, 140),
		Air = { Colors = { rgb(200, 250, 255), WHITE }, Fall = 0.4 },
		Cap = { rgb(36, 182, 170), rgb(46, 196, 182) }, Rock = { rgb(36, 104, 160), rgb(28, 84, 138) },
		Floor = { rgb(60, 190, 208), rgb(84, 208, 222) }, Water = { rgb(20, 104, 214), rgb(36, 128, 234) },
		Bricks = true, Door = rgb(255, 170, 160),
		Trees = { coral("CoralRed", rgb(255, 92, 104)), kelp, coral("CoralGold", rgb(255, 176, 60)), coral("CoralPink", rgb(255, 120, 200)) },
		Small = { shellProp, coral("CoralViolet", rgb(166, 100, 240)), kelp, rocks(rgb(90, 130, 170)) },
	},
	Mushroom = {
		Tip = rgb(226, 140, 255), Stone = rgb(150, 220, 210), Vine = rgb(60, 220, 180), Blossom = rgb(210, 255, 240), Post = rgb(56, 40, 84),
		Air = { Colors = { rgb(120, 255, 210), rgb(220, 140, 255) }, Fall = 0.2 },
		Cap = { rgb(140, 56, 190), rgb(152, 66, 204) }, Rock = { rgb(74, 48, 116), rgb(58, 38, 98) },
		Floor = { rgb(32, 92, 104), rgb(42, 108, 118) }, Water = { rgb(36, 206, 170), rgb(66, 230, 194) },
		Bricks = false, Door = rgb(196, 170, 226),
		Trees = { bigMushroom("ShroomRed", rgb(214, 44, 84), WHITE), bigMushroom("ShroomTeal", rgb(30, 170, 176), rgb(200, 255, 236)), bigMushroom("ShroomViolet", rgb(142, 66, 220), rgb(255, 210, 250)), jellyfish },
		Small = { mushroom(rgb(60, 220, 190), WHITE, true), mushroom(rgb(214, 44, 84), WHITE, false), bush({ rgb(24, 96, 92), rgb(36, 140, 122), rgb(90, 210, 170) }, rgb(255, 130, 230)), log :: any },
	},
	Volcano = {
		Tip = rgb(196, 60, 36),
		Stone = rgb(52, 26, 34), Vine = rgb(150, 40, 26), Blossom = rgb(255, 150, 40), Post = rgb(44, 26, 40), Air = { Colors = { rgb(255, 190, 60), rgb(255, 80, 20) }, Fall = 0.5 },
		Cap = { rgb(120, 34, 28), rgb(98, 28, 28) }, Rock = { rgb(76, 28, 30), rgb(56, 22, 28) },
		Floor = { rgb(74, 26, 26), rgb(96, 34, 30) }, Water = { rgb(70, 18, 18), rgb(92, 26, 20) },
		Bricks = true, Door = rgb(232, 112, 44),
		Trees = { tree(rgb(60, 30, 30), fireLeaves), crystals({ rgb(255, 96, 24), rgb(90, 30, 44), rgb(255, 150, 40) }, 5), tree(rgb(60, 30, 30), fireLeaves) },
		Small = { crystals({ rgb(255, 96, 24), rgb(255, 150, 40) }, 3), rocks(rgb(60, 34, 40)), crystals({ rgb(110, 40, 60), rgb(255, 80, 30) }, 3) },
	},
	Crystal = {
		Tip = rgb(120, 190, 255),
		Stone = rgb(214, 200, 255), Blossom = rgb(214, 255, 255), Post = rgb(58, 40, 110), Air = { Colors = { rgb(140, 240, 255), rgb(255, 150, 245) }, Fall = 0.15 },
		Cap = { rgb(62, 120, 246), rgb(88, 90, 240) }, Rock = { rgb(64, 48, 156), rgb(50, 38, 126) },
		Floor = { rgb(150, 104, 236), rgb(178, 134, 250) }, Water = { rgb(128, 92, 255), rgb(156, 122, 255) },
		Bricks = true, Door = rgb(120, 200, 255), Vine = rgb(90, 220, 255),
		Trees = { tree(rgb(80, 56, 110), violetLeaves), tree(oak, goldLeaves), crystals({ rgb(80, 215, 255), rgb(190, 110, 255), rgb(255, 130, 235) }, 5), jellyfish },
		Small = { crystals({ rgb(80, 215, 255), rgb(255, 130, 235) }, 4), mushroom(rgb(170, 90, 255), rgb(130, 250, 255), true), bush(violetLeaves, rgb(255, 190, 90)) },
	},
	Cosmos = {
		Tip = rgb(200, 90, 255),
		Stone = rgb(120, 100, 230), Blossom = rgb(255, 190, 245), Post = rgb(40, 24, 84), Air = { Colors = { WHITE, rgb(190, 120, 255) }, Fall = 0.1 },
		Cap = { rgb(98, 36, 214), rgb(122, 48, 236) }, Rock = { rgb(38, 22, 84), rgb(28, 16, 66) },
		Floor = { rgb(44, 26, 150), rgb(58, 36, 184) }, Water = { rgb(40, 20, 160), rgb(56, 32, 200) },
		Bricks = true, Door = GOLD, Vine = rgb(255, 80, 210),
		Trees = { crystals({ rgb(190, 70, 255), rgb(255, 90, 220), rgb(80, 220, 255) }, 5), tree(rgb(50, 30, 90), violetLeaves), jellyfish, tree(rgb(50, 30, 90), { rgb(200, 50, 190), rgb(232, 80, 214), rgb(255, 140, 236) }) },
		Small = { crystals({ rgb(255, 90, 220), rgb(80, 220, 255) }, 4), mushroom(rgb(80, 230, 255), WHITE, true), crystals({ rgb(190, 70, 255) }, 3) },
	},
}

for id, biome in Scenery.Biomes do
	defineWalls(id, biome)
end
Scenery.Prepare = Bake.Prepare

return Scenery
