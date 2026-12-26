--!strict
-- Voxel-Symbole für das UI, gebaut wie die Pets und Eier. Vorderseite zeigt nach -Z.
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
local rgb, vec = Color3.fromRGB, Vector3.new
local shade, rot = Sculpt.Shade, Sculpt.Rot

local WOOD, BARK, STRAW = rgb(164, 104, 56), rgb(104, 62, 34), rgb(236, 190, 84)
local WHITE, RED, GOLD = rgb(255, 250, 238), rgb(228, 64, 54), rgb(255, 200, 52)
local LEAF, STONE = rgb(98, 190, 62), rgb(150, 156, 170)

local Icons: { [string]: (v: S) -> () } = {}

-- Runde Scheibe aus gestapelten Leisten
local function disc(v: S, x: number, y: number, z: number, radius: number, depth: number, color: Color3, neon: boolean?)
	local steps = 7
	for index = 0, steps - 1 do
		local h = (index + 0.5) / steps * 2 - 1
		v:Put(math.sqrt(1 - h * h) * radius * 2, radius * 2 / steps + 0.01, depth, x, y + h * radius, z, color, neon)
	end
end

local function bow(v: S, y: number, z: number, color: Color3)
	for side = -1, 1, 2 do
		v:Put(1.3, 0.8, 0.6, side * 0.75, y + 0.35, z, color, false, 0, 0, side * 24)
		v:Put(0.6, 0.36, 0.64, side * 0.8, y + 0.36, z, shade(color, -0.35), false, 0, 0, side * 24)
	end
	v:Put(0.6, 0.6, 0.8, 0, y + 0.2, z, shade(color, 0.2))
end

-- Marktstand mit gestreiftem Dach
function Icons.Shop(v)
	v:Put(5, 1.7, 1.8, 0, 0.85, 0, WOOD)
	for index = -2, 2 do
		v:Put(0.1, 1.5, 0.1, index, 0.85, -0.91, BARK)
	end
	v:Put(5.5, 0.35, 2.3, 0, 1.85, 0, shade(WOOD, 0.25))
	for side = -1, 1, 2 do
		v:Put(0.4, 3, 0.4, side * 2.3, 3, 0.5, BARK)
	end
	for index = -3, 3 do
		local color = if index % 2 == 0 then WHITE else RED
		v:Put(0.86, 0.35, 2.8, index * 0.85, 4.75, -0.2, color, false, 18, 0, 0)
		v:Put(0.86, 0.75, 0.3, index * 0.85, 4.0, -1.55, shade(color, -0.06))
	end
	for index, color in { rgb(70, 160, 240), GOLD, rgb(170, 100, 230) } do -- Ware: kleine Eier
		v:Put(0.8, 1, 0.8, -2.8 + index * 1.4, 2.5, -0.2, color)
		v:Put(0.55, 0.3, 0.55, -2.8 + index * 1.4, 3.1, -0.2, shade(color, 0.3))
	end
end

-- Zwei Pfeile im Kreis um einen Stern
function Icons.Rebirth(v)
	for arrow = 0, 1 do
		local color = if arrow == 0 then LEAF else rgb(60, 170, 235)
		for step = 0, 6 do
			local angle = math.rad(arrow * 180 + 20 + step * 19)
			v:Box(vec(1, 1, 1.1), CFrame.new(math.cos(angle) * 2.3, 2.8 + math.sin(angle) * 2.3, 0) * CFrame.Angles(0, 0, angle), shade(color, (step % 2) * 0.12))
		end
		local angle = math.rad(arrow * 180 + 158)
		local tip = CFrame.new(math.cos(angle) * 2.3, 2.8 + math.sin(angle) * 2.3, 0) * CFrame.Angles(0, 0, angle)
		for step = 0, 2 do
			v:Box(vec(2.3 - step * 0.8, 0.55, 1.15), tip * CFrame.new(0, step * 0.52, 0), shade(color, -0.1))
		end
	end
	for turn = 0, 1 do
		v:Box(vec(1.5, 1.5, 0.9), CFrame.new(0, 2.8, 0) * rot(0, 0, turn * 45), if turn == 0 then GOLD else shade(GOLD, 0.25))
	end
end

-- Aufgeschlagenes Buch mit Pfote
function Icons.Index(v)
	for side = -1, 1, 2 do
		local page = CFrame.new(side * 1.55, 2.4, 0) * rot(0, side * -14, 0)
		v:Box(vec(3.2, 4.4, 0.4), page * CFrame.new(0, 0, 0.35), rgb(62, 124, 214))
		v:Box(vec(2.9, 4, 0.5), page, WHITE)
		v:Box(vec(2.7, 3.8, 0.2), page * CFrame.new(0, 0, -0.25), shade(WHITE, -0.05))
		if side == 1 then
			for line = 0, 3 do
				v:Box(vec(if line == 3 then 1.2 else 2, 0.26, 0.1), page * CFrame.new(if line == 3 then 0.4 else 0, 1.2 - line * 0.75, -0.38), rgb(190, 170, 140))
			end
		else
			local paw = rgb(236, 130, 60)
			v:Box(vec(1.3, 1, 0.14), page * CFrame.new(0, -0.5, -0.4), paw)
			for toe = -1, 1 do
				v:Box(vec(0.5, 0.65, 0.14), page * CFrame.new(toe * 0.68, 0.55 - math.abs(toe) * 0.25, -0.4), paw)
			end
		end
	end
	v:Put(0.5, 4.5, 0.6, 0, 2.4, 0.3, rgb(44, 92, 170))
	v:Put(0.5, 1.8, 0.2, 0.9, 0.2, -0.5, RED)
end

-- Wecker mit Schleife: Geschenke für gespielte Zeit
function Icons.Rewards(v)
	disc(v, 0, 2.6, 0, 2.4, 1.3, rgb(240, 146, 44))
	disc(v, 0, 2.6, -0.3, 1.95, 1.2, WHITE)
	for tick = 0, 3 do
		v:Box(vec(0.24, 0.55, 0.12), CFrame.new(0, 2.6, -0.94) * rot(0, 0, tick * 90) * CFrame.new(0, 1.5, 0), BARK)
	end
	v:Put(0.32, 1.4, 0.14, 0, 3.2, -1, BARK)
	v:Put(1.1, 0.32, 0.14, 0.4, 2.6, -1.02, RED)
	for side = -1, 1, 2 do
		v:Put(1.2, 0.8, 1, side * 1.6, 4.9, 0, GOLD, false, 0, 0, side * -32)
		v:Put(0.55, 0.9, 0.7, side * 1.4, 0.3, 0, BARK, false, 0, 0, side * 24)
	end
	bow(v, 4.9, -0.2, RED)
end

-- Geschenk
function Icons.Daily(v)
	local box = rgb(150, 92, 226)
	v:Put(4, 2.9, 3.4, 0, 1.45, 0, box)
	v:Put(4.5, 0.95, 3.9, 0, 3.3, 0, shade(box, 0.16))
	v:Put(0.95, 2.95, 3.5, 0, 1.45, 0, GOLD)
	v:Put(1, 1, 4, 0, 3.32, 0, shade(GOLD, 0.15))
	v:Put(4.1, 0.6, 3.46, 0, 1.4, 0, GOLD)
	bow(v, 4.1, 0, GOLD)
end

-- Nest mit drei Eiern
function Icons.Eggs(v)
	for index = 0, 11 do
		local angle = index / 12 * math.pi * 2
		v:Box(vec(1.8, 1.1, 0.8), CFrame.new(math.sin(angle) * 2.3, 0.7, math.cos(angle) * 1.7) * CFrame.Angles(0, angle, 0) * rot(0, 0, index % 3 * 9 - 9), shade(STRAW, (index % 3 - 1) * 0.12))
	end
	v:Put(4, 0.7, 3, 0, 0.4, 0, shade(STRAW, -0.25))
	for index, entry in { { -1.3, rgb(255, 176, 120), 0.2 }, { 1.3, rgb(96, 190, 240), 0.2 }, { 0, rgb(150, 220, 90), -0.7 } } :: { { any } } do
		local x, color, z = entry[1], entry[2], entry[3]
		for part, size in { { 1.7, 0.5 }, { 2.1, 1.1 }, { 1.75, 0.6 }, { 1.1, 0.4 } } do
			v:Put(size[1], size[2], size[1], x, ({ 0.95, 1.7, 2.5, 3 })[part] + index % 3 * 0.1, z, shade(color, ({ -0.1, 0, 0.1, 0.25 })[part]))
		end
		v:Put(0.45, 0.45, 0.2, x - 0.4, 2, z - 1.02, WHITE)
		v:Put(0.4, 0.4, 0.2, x + 0.5, 1.5, z - 1.02, WHITE)
	end
end

function Icons.Strength(v)
	v:Put(5, 0.6, 0.6, 0, 2, 0, STONE)
	for side = -1, 1, 2 do
		v:Put(0.9, 3.6, 2.8, side * 1.7, 2, 0, RED)
		v:Put(0.95, 2.8, 3.6, side * 1.7, 2, 0, shade(RED, 0.1))
		v:Put(0.7, 2.6, 2, side * 2.5, 2, 0, rgb(70, 74, 92))
		v:Put(0.4, 0.9, 0.9, side * 3, 2, 0, GOLD)
	end
end

-- Geldbündel mit Münze
function Icons.Money(v)
	local bill = rgb(92, 196, 86)
	for index = 0, 2 do
		v:Put(5, 0.75, 2.8, index * 0.15, 0.4 + index * 0.85, 0, shade(bill, index * 0.12))
		v:Put(1.1, 0.8, 2.86, index * 0.15, 0.4 + index * 0.85, 0, WHITE)
	end
	disc(v, 1.5, 1.8, -1.8, 1.4, 0.5, GOLD)
	disc(v, 1.5, 1.8, -1.95, 1, 0.5, shade(GOLD, -0.18))
	v:Put(0.36, 1.2, 0.2, 1.5, 1.8, -2.22, shade(GOLD, 0.4))
end

function Icons.Sell(v)
	local bag = rgb(196, 138, 78)
	v:Put(4, 2.6, 3, 0, 1.6, 0, bag)
	v:Put(3.2, 3.6, 2.4, 0, 1.9, 0, shade(bag, 0.06))
	v:Put(4.4, 1.5, 3.3, 0, 1.3, 0, shade(bag, -0.05))
	v:Put(1.9, 0.5, 1.7, 0, 3.9, 0, RED)
	v:Put(2.6, 0.8, 2.2, 0, 4.5, 0, bag)
	disc(v, 0, 1.8, -1.55, 1.05, 0.4, GOLD)
	v:Put(0.34, 1.2, 0.2, 0, 1.8, -1.8, BARK)
	v:Put(0.8, 0.3, 0.2, 0, 2.1, -1.8, BARK)
	v:Put(0.8, 0.3, 0.2, 0, 1.5, -1.8, BARK)
end

-- Kleiner Stall hinter dem Zaun
function Icons.Gehege(v)
	v:Put(5.8, 0.6, 4.4, 0, 0.3, 0, LEAF)
	v:Put(5.8, 0.5, 4.4, 0, -0.2, 0, WOOD)
	v:Put(3, 2.2, 2.2, 0, 1.7, 0.8, RED)
	for step = 0, 3 do
		v:Put(3.8 - step, 0.5, 2.7, 0, 3 + step * 0.45, 0.8, shade(BARK, step * 0.08))
	end
	v:Put(1.1, 1.5, 0.2, 0, 1.35, -0.35, WHITE)
	v:Put(0.8, 1.2, 0.2, 0, 1.25, -0.42, BARK)
	for index = -2, 2 do
		if index ~= 0 then
			v:Put(0.45, 1.5, 0.45, index * 1.25, 1.2, -1.8, WHITE)
		end
	end
	for side = -1, 1, 2 do
		v:Put(1.9, 0.3, 0.3, side * 1.9, 1.4, -1.8, WHITE)
	end
end

function Icons.Store(v)
	local gem = rgb(70, 200, 245)
	for step, width in { 3.4, 4.6, 5.2, 4, 2.8, 1.5 } do
		v:Put(width, 0.72, width * 0.5, 0, 4.5 - step * 0.7, 0, shade(gem, 0.35 - step * 0.09))
	end
	v:Put(1.6, 1.4, 0.2, -0.7, 3.1, -1.35, shade(gem, 0.7))
	v:Put(0.5, 0.5, 0.2, 1.4, 2.5, -1.25, WHITE)
end

-- Schatztruhe, randvoll mit Gold
function Icons.Chest(v)
	v:Put(4.8, 2.2, 3, 0, 1.1, 0, WOOD)
	v:Put(4.3, 0.7, 2.5, 0, 2.4, 0, GOLD)
	for index = 0, 6 do
		v:Put(0.8, 0.5, 0.8, -1.7 + index * 0.57, 2.8 + index % 3 * 0.12, index % 2 * 0.8 - 0.6, shade(GOLD, index % 2 * 0.3), false, 0, index * 30, 12)
	end
	for step = 0, 2 do
		v:Put(4.8, 0.7, 2.6 - step * 0.6, 0, 3.4 + step * 0.55, 1.7 + step * 0.35, shade(WOOD, step * 0.1), false, -25, 0, 0)
	end
	for side = -1, 1, 2 do
		v:Put(0.6, 2.3, 3.1, side * 1.9, 1.1, 0, GOLD)
	end
	v:Put(1, 1.1, 0.3, 0, 1.7, -1.55, GOLD)
	v:Put(0.3, 0.5, 0.2, 0, 1.6, -1.75, BARK)
end

-- Geheimnisvolle Kiste mit Fragezeichen
function Icons.Mystery(v)
	local violet = rgb(134, 66, 236)
	v:Put(4.4, 4.4, 4.4, 0, 2.6, 0, violet)
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			v:Put(0.8, 0.8, 4.9, x * 2.1, 2.6 + y * 2.1, 0, GOLD)
			v:Put(0.8, 4.9, 0.8, x * 2.1, 2.6, y * 2.1, GOLD)
			v:Put(4.9, 0.8, 0.8, 0, 2.6 + x * 2.1, y * 2.1, GOLD)
		end
	end
	for turn = 0, 1 do -- Fragezeichen vorn und an der Seite
		local face = CFrame.new(0, 2.6, 0) * rot(0, turn * 90, 0)
		for _, piece in { { 1.7, 0.5, 0, 1.2 }, { 0.5, 0.6, -0.75, 0.8 }, { 0.5, 1, 0.75, 0.6 }, { 1, 0.5, 0.25, 0.05 }, { 0.5, 0.5, 0, -0.4 }, { 0.55, 0.5, 0, -1.25 } } do
			v:Box(vec(piece[1], piece[2], 0.2), face * CFrame.new(piece[3], piece[4], -2.25), WHITE)
		end
	end
end

function Icons.Check(v)
	v:Put(1, 2.4, 1, 1.2, 1.3, 0, WHITE, false, 0, 0, -45)
	v:Put(1, 4.6, 1, -0.8, 2.1, 0, WHITE, false, 0, 0, 40)
end

function Icons.Star(v)
	for turn = 0, 4 do
		local frame = CFrame.new(0, 2.6, 0) * rot(0, 0, turn * 72)
		v:Box(vec(1.7, 1.6, 0.9 + turn * 0.02), frame * CFrame.new(0, 0.8, 0), GOLD)
		v:Box(vec(0.95, 1, 0.8 + turn * 0.02), frame * CFrame.new(0, 1.9, 0), shade(GOLD, 0.2))
	end
end

return Icons
