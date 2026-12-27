--!strict
-- Baut den Brutplatz neben dem Gehege: Boden, Zaun, Eier-Tor, Nester und je Stufe eigene Deko.
-- Werte stehen in Config/Hatchery.luau, Masse in Config/Map.luau. Ursprung ist die Mitte des Eingangs, +Z führt hinein.
-- Das Riesen-Ei am hinteren Rand ist ein normales Ei der passenden Welt und kommt in server/HatcheryService.luau dazu.
local Config = require(script.Parent.Parent.Config)
local Creature = require(script.Parent.Creature)
local Kit = require(script.Parent.ShapeKit)
local Sculpt = require(script.Parent.Sculpt)

local HatcheryBuilder = {}

type S = Sculpt.Sculpt
type Deco = (v: S, frame: CFrame, tall: number, index: number) -> ()

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local rot, shade, noise = Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local drum, cone, beam = Kit.Drum, Kit.Cone, Kit.Beam

local COARSE_PIECES = 320
local GAP = 5 -- halbe Breite des Eingangs
local WHITE = rgb(255, 255, 255)

HatcheryBuilder.EggScale = 2.5
HatcheryBuilder.EggAt = at(0, 1.3, 18.9) -- Standplatz des Riesen-Eis

-- Kugel aus drei Quadern
local function ball(v: S, frame: CFrame, size: number, color: Color3, neon: boolean?)
	v:Box(vec(size, size * 0.72, size * 0.72), frame, color, neon)
	v:Box(vec(size * 0.72, size, size * 0.72), frame, shade(color, 0.08), neon)
	v:Box(vec(size * 0.72, size * 0.72, size), frame, shade(color, -0.08), neon)
end

-- Deko an den Ecken, eine Form je Stufe. frame steht am Boden, tall ist die Höhe
local DECO: { [string]: Deco } = {
	Straw = function(v, frame, tall, index) -- Heuballen
		local hay = rgb(240, 200, 90)
		for level = 0, math.floor(tall / 2.4) do
			local turn = frame * at(0, 0.9 + level * 1.7, 0) * rot(0, index * 23 + level * 38, 0)
			v:Box(vec(2.8 - level * 0.4, 1.7, 1.9), turn, shade(hay, -level * 0.07))
			v:Box(vec(0.3, 1.8, 2), turn * at(0.7, 0, 0), rgb(190, 60, 50))
			v:Box(vec(0.3, 1.8, 2), turn * at(-0.7, 0, 0), rgb(190, 60, 50))
		end
	end,
	Blossom = function(v, frame, tall, index) -- Kirschbaum
		drum(v, frame * at(0, tall * 0.35, 0), 0.4, tall * 0.7, rgb(104, 62, 56))
		for puff = 0, 5 do
			local turn = frame * rot(0, puff * 62 + index * 30, 0)
			ball(v, turn * at(0, tall * (0.66 + puff % 3 * 0.13), if puff == 5 then 0 else -0.95), 2, if puff % 2 == 0 then rgb(255, 150, 196) else rgb(255, 196, 222))
		end
		for petal = 0, 5 do
			v:Box(vec(0.4, 0.08, 0.3), frame * rot(0, petal * 60, 0) * at(0, 0.05, -1.2 - petal % 3 * 0.3), rgb(255, 170, 206))
		end
	end,
	Sand = function(v, frame, tall) -- Kaktus
		local green = rgb(70, 160, 90)
		drum(v, frame * at(0, tall * 0.45, 0), 0.65, tall * 0.9, green)
		ball(v, frame * at(0, tall * 0.92, 0), 0.9, rgb(255, 90, 150))
		for side = -1, 1, 2 do
			local y = tall * (0.4 + side * 0.08)
			beam(v, (frame * at(0, y, 0)).Position, (frame * at(side * 1.4, y, 0)).Position, 0.6, shade(green, 0.1))
			beam(v, (frame * at(side * 1.4, y, 0)).Position, (frame * at(side * 1.4, y + tall * 0.25, 0)).Position, 0.6, shade(green, 0.1))
		end
	end,
	Candy = function(v, frame, tall, index) -- Lolli
		local colors = { rgb(255, 70, 130), rgb(60, 200, 255), rgb(255, 200, 50), rgb(120, 220, 90) }
		local color = colors[index % 4 + 1]
		drum(v, frame * at(0, tall * 0.35, 0), 0.22, tall * 0.7, WHITE)
		local head = frame * at(0, tall * 0.78, 0) * rot(90, 0, 0)
		drum(v, head, 1.7, 0.6, color)
		drum(v, head, 1.15, 0.72, WHITE)
		drum(v, head, 0.7, 0.84, color)
		ball(v, frame * at(0.9, 0.5, -0.5), 1, colors[(index + 1) % 4 + 1])
	end,
	Igloo = function(v, frame, tall, index) -- Eisblöcke mit Zapfen
		for level = 0, 2 do
			v:Box(vec(2.2 - level * 0.5, tall / 3.2, 2 - level * 0.4), frame * at(0, tall / 6.4 + level * tall / 3.3, 0) * rot(0, index * 20 + level * 25, 0), if level == 1 then rgb(170, 224, 255) else rgb(226, 244, 255))
		end
		v:Spike(frame * at(0, tall * 0.88, 0), tall * 0.4, 0.9, rgb(120, 206, 255), WHITE, true)
		ball(v, frame * at(1.1, 0.5, -0.9), 1.1, WHITE)
	end,
	Coral = function(v, frame, tall, index) -- Korallenast
		local color = if index % 2 == 0 then rgb(255, 104, 116) else rgb(255, 170, 60)
		for branch = 0, 4 do
			local lean = frame * rot(0, branch * 72 + index * 20, 0)
			local base, top = (lean * at(0, 0, 0)).Position, (lean * at(0, tall * (0.7 + branch % 3 * 0.15), -1.3)).Position
			beam(v, base, top, 0.55, shade(color, branch % 2 * 0.15))
			ball(v, at(top), 0.95, shade(color, 0.3))
		end
	end,
	Magma = function(v, frame, tall) -- kleiner Vulkan
		cone(v, frame, 1.9, tall * 0.8, 5, function(level)
			return if level == 2 then rgb(255, 110, 24) else shade(rgb(74, 58, 64), level * 0.04)
		end)
		drum(v, frame * at(0, tall * 0.8, 0), 0.55, 0.5, rgb(255, 176, 40), true)
		for stream = 0, 2 do
			v:Box(vec(0.35, tall * 0.7, 0.3), frame * rot(0, stream * 120, 0) * at(0, tall * 0.42, -1.15) * rot(-22, 0, 0), rgb(255, 120, 24), true)
		end
	end,
	Spore = function(v, frame, tall, index) -- Leuchtpilz
		local cap = if index % 2 == 0 then rgb(170, 70, 236) else rgb(60, 226, 190)
		drum(v, frame * at(0, tall * 0.36, 0), 0.5, tall * 0.72, rgb(244, 234, 216))
		cone(v, frame * at(0, tall * 0.66, 0), 2, tall * 0.34, 4, function(level)
			return shade(cap, level * 0.08)
		end)
		for spot = 0, 4 do
			v:Box(vec(0.5, 0.2, 0.5), frame * rot(0, spot * 72, 0) * at(0, tall * 0.75, -1.35) * rot(-35, 0, 0), rgb(220, 255, 246), true)
		end
	end,
	Crystal = function(v, frame, tall, index) -- Kristallgruppe
		for shard = 0, 4 do
			local color = ({ rgb(170, 100, 255), rgb(110, 230, 255), rgb(255, 130, 240) })[(shard + index) % 3 + 1]
			v:Spike(frame * rot(0, shard * 72, 0) * at(0, 0, if shard == 0 then 0 else -0.7) * rot(if shard == 0 then 0 else -22, 0, 0), tall * (if shard == 0 then 1 else 0.6), 1.2, color, WHITE, shard % 2 == 0)
		end
	end,
	Cosmos = function(v, frame, tall, index) -- Planet mit Ring auf einem Lichtstrahl
		local color = ({ rgb(255, 130, 70), rgb(110, 90, 255), rgb(60, 220, 200), rgb(255, 90, 180) })[index % 4 + 1]
		drum(v, frame * at(0, 0.25, 0), 1.1, 0.5, rgb(40, 32, 84))
		drum(v, frame * at(0, tall * 0.32, 0), 0.16, tall * 0.6, rgb(90, 255, 235), true)
		ball(v, frame * at(0, tall * 0.78, 0), 2.1, color)
		v:Dots(frame * at(0, tall * 0.78, 0) * rot(18, 0, 14), 1.8, 14, 0.3, rgb(255, 236, 170), true, 7, WHITE)
	end,
}
HatcheryBuilder.Deco = DECO

function HatcheryBuilder.TemplateId(level: number): string
	return "Hatchery" .. Config.Hatchery[level].Id
end

function HatcheryBuilder.Sculpt(level: number): S
	local info = Config.Hatchery[level]
	local width, depth = Config.Map.Hatchery.Width, Config.Map.Hatchery.Depth
	local half = width / 2
	local v = Sculpt.new()
	local wood, tile = info.Wood, info.Floor
	local glow = level >= 5

	-- Boden als Schachbrett, darauf lose Halme in den Farben der Stufe
	v:Put(width + 0.8, 0.44, depth + 0.8, 0, 0.22, depth / 2, shade(wood, -0.2))
	for x = 0, 5 do
		for z = 0, 5 do
			v:Put(width / 6 - 0.06, 0.6, depth / 6 - 0.06, -half + width / 6 * (x + 0.5), 0.3, depth / 6 * (z + 0.5), if (x + z) % 2 == 0 then tile else shade(tile, -0.1))
		end
	end
	for index = 1, 34 do
		v:Put(0.9 + noise(index, 4), 0.07, 0.22, (noise(index, 1) - 0.5) * (width - 3), 0.63 + index % 4 * 0.01, 1.5 + noise(index, 2) * (depth - 3), shade(tile, if index % 2 == 0 then 0.25 else -0.2), false, 0, noise(index, 3) * 180, 0)
	end

	-- niedriger Zaun mit kleinen Eiern auf den Pfosten
	Kit.Group(v, "Fence")
	local eggColors = { info.Board, WHITE, shade(info.Board, 0.45) }
	local number = 0
	local function post(x: number, z: number)
		number += 1
		v:Put(0.8, 2.3, 0.8, x, 1.6, z, wood)
		local color = eggColors[number % 3 + 1]
		v:Put(0.86, 0.9, 0.86, x, 3.1, z, color, glow and number % 2 == 0)
		v:Put(0.62, 1.2, 0.62, x, 3.2, z, shade(color, 0.12), glow and number % 2 == 0)
	end
	local function rails(from: Vector3, to: Vector3)
		for rail = 0, 1 do
			local lift = vec(0, 1.25 + rail * 0.95, 0)
			beam(v, from + lift, to + lift, 0.36, shade(wood, rail * 0.14))
		end
	end
	local edge, back = half - 0.5, depth - 0.5
	for side = -1, 1, 2 do
		for index = 0, 4 do
			post(side * edge, 0.5 + (back - 0.5) * index / 4)
		end
		rails(vec(side * edge, 0, 0.5), vec(side * edge, 0, back))
		rails(vec(side * GAP, 0, 0.5), vec(side * edge, 0, 0.5))
		post(side * edge / 3, back)
	end
	rails(vec(-edge, 0, back), vec(edge, 0, back))

	-- Eier-Tor: zwei Pfosten, geschwungener Balken, drei bunte Eier obenauf
	Kit.Group(v, "Gate")
	for side = -1, 1, 2 do
		drum(v, at(side * GAP, 4, 0.5), 0.62, 6.8, wood)
		drum(v, at(side * GAP, 1, 0.5), 0.9, 0.9, info.Board)
		drum(v, at(side * GAP, 6.6, 0.5), 0.85, 0.5, info.Board)
	end
	for index = -3, 3 do
		v:Box(vec(1.72, 1, 1.1), at(index * 1.6, 8.35 - index * index * 0.11, 0.5) * rot(0, 0, -index * 7), if index % 2 == 0 then info.Board else shade(info.Board, 0.3))
	end
	for index = -1, 1 do
		local spot = at(index * 2.5, 9.5 - math.abs(index) * 0.35, 0.5)
		local color = if index == 0 then rgb(255, 208, 60) else shade(info.Board, 0.55)
		local size = if index == 0 then 1.35 else 1
		v:Box(vec(1.2, 1.1, 1.2) * size, spot, color, glow and index == 0)
		v:Box(vec(0.86, 1.7, 0.86) * size, spot * at(0, 0.12 * size, 0), shade(color, 0.14), glow and index == 0)
	end

	-- Nester
	Kit.Group(v, "Places")
	for index = 1, info.Nests do
		local frame = Config.Map.NestOffset(index)
		drum(v, frame * at(0, 0.14, 0), 1.75, 0.32, shade(info.Board, -0.1))
		drum(v, frame * at(0, 0.26, 0), 1.25, 0.3, shade(tile, 0.3), glow)
		for twig = 0, 13 do
			v:Box(vec(1.15, 0.34, 0.4), frame * rot(0, twig * 360 / 14, 0) * at(0, 0.42 + twig % 3 * 0.13, -1.62) * rot(0, 0, (twig % 3 - 1) * 14), shade(wood, twig % 4 * 0.09))
		end
	end

	-- Deko in den Ecken und Sockel für das Riesen-Ei
	Kit.Group(v, "Deco")
	local deco = DECO[info.Id]
	local tall = 4 + level * 0.22
	for side = -1, 1, 2 do
		deco(v, at(side * 7.6, 0.6, 19.6), tall * 1.15, side + 2)
	end
	drum(v, at(0, 0.8, 18.9), 3.6, 0.5, wood)
	drum(v, at(0, 1.1, 18.9), 3, 0.5, shade(info.Board, 0.1), level >= 7)
	return v
end

function HatcheryBuilder.Build(level: number, scale: number?): Model
	return Creature.Build(HatcheryBuilder.TemplateId(level), function()
		return HatcheryBuilder.Sculpt(level)
	end, scale or 1, COARSE_PIECES)
end

return HatcheryBuilder
