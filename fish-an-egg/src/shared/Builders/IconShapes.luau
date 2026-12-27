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

-- Ei aus kleinen Würfeln, nur die sichtbare Vorderseite. paint bekommt Winkel (0-1) und Höhe (0-1)
local function voxelEgg(v: S, at: CFrame, width: number, height: number, cells: number, paint: (number, number) -> Color3)
	local cell = width / cells
	local rows = math.floor(height / cell + 0.5)
	local half = (cells - 1) / 2
	local function inside(x: number, row: number, z: number): boolean
		local t = (row + 0.5) / rows
		local bulge = if t < 0.42 then (0.42 - t) / 0.44 else (t - 0.42) / 0.57
		return row >= 0 and row < rows and x * x + z * z <= (half + 0.4) ^ 2 * (1 - bulge * bulge)
	end
	for row = 0, rows - 1 do
		for ix = 0, cells - 1 do
			for iz = 0, cells - 1 do
				local x, z = ix - half, iz - half
				if z < 1.5 and inside(x, row, z) and not (inside(x, row, z - 1) and inside(x - 1, row, z) and inside(x + 1, row, z) and inside(x, row + 1, z)) then
					v:Box(vec(cell, cell, cell) * 1.01, at * CFrame.new(x * cell, (row + 0.5) * cell, z * cell), paint((math.atan2(x, -z) / math.pi + 1) / 2, row / rows))
				end
			end
		end
	end
end

-- Regenbogen-Ei mit zwei kleinen Geschwistern und Funkelsternen
function Icons.LuckyEggs(v)
	local function rainbow(turn: number, height: number): Color3
		if (turn - 0.6) ^ 2 * 9 + (height - 0.74) ^ 2 < 0.012 then
			return WHITE -- Glanzpunkt
		end
		local wave = (turn * 1.4 + height * 1.1 + math.sin(height * 6 + turn * 5) * 0.12) % 1
		return Color3.fromHSV(math.floor(wave * 8) / 8, 0.7, 1)
	end
	local function golden(turn: number, height: number): Color3
		local stripe = math.floor((turn * 5 + height * 3) % 2)
		return if stripe == 0 then rgb(255, 206, 40) else rgb(255, 158, 24)
	end
	voxelEgg(v, CFrame.identity, 5, 6.3, 15, rainbow)
	voxelEgg(v, CFrame.new(3.5, 0.1, 0.4) * rot(0, 0, -14), 2.9, 3.8, 11, golden)
	voxelEgg(v, CFrame.new(-3.5, 0.1, 0.4) * rot(0, 0, 14), 2.7, 3.5, 11, function(turn, height)
		return rainbow(turn + 0.4, 1 - height)
	end)
	-- Wasserring um das grosse Ei
	for step = 0, 21 do
		local angle = math.rad(200 + step * 6.6)
		local x, z = math.cos(angle) * 3.3, math.sin(angle) * 3.3
		v:Put(0.55, 0.22 + math.sin(step / 21 * math.pi) * 0.3, 0.3, x, 2 + x * 0.28, z, if step % 3 == 0 then WHITE else rgb(120, 236, 255), true, 0, 90 - math.deg(angle), 0)
	end
	for _, star in { { 3.4, 5, 0.9 }, { -3.2, 4.8, 0.7 }, { -1.2, 6.6, 0.6 }, { 4.8, 2.6, 0.5 }, { 1.6, 0.7, 0.55 } } do
		for turn = 0, 1 do
			v:Put(star[3], star[3] * 0.3, 0.2, star[1], star[2], -2.8, rgb(255, 244, 170), true, 0, 0, turn * 90)
		end
		v:Put(star[3] * 0.45, star[3] * 0.45, 0.24, star[1], star[2], -2.8, WHITE, true, 0, 0, 45)
	end
end

-- Piraten-Ei: Augenklappe, Dreispitz und goldener Gurt
function Icons.PirateEgg(v)
	voxelEgg(v, CFrame.identity, 5, 6.2, 13, function(turn, height)
		if height > 0.16 and height < 0.27 then
			return rgb(120, 66, 34)
		elseif height < 0.16 then
			return if math.floor(turn * 16) % 2 == 0 then RED else WHITE
		end
		return if math.floor(turn * 9 + height * 5) % 3 == 0 then rgb(255, 214, 92) else rgb(255, 232, 150)
	end)
	v:Put(1.3, 1.1, 0.5, 0, 1.35, -2.4, GOLD) -- Schnalle
	v:Put(0.6, 0.5, 0.2, 0, 1.35, -2.7, BARK)
	v:Put(1.35, 1.25, 0.3, 0.95, 3.5, -2.35, rgb(36, 32, 50)) -- Augenklappe
	v:Put(4.7, 0.3, 0.3, 0, 4.1, -2.1, rgb(36, 32, 50), false, 0, 0, -8)
	v:Put(0.75, 0.95, 0.3, -0.95, 3.4, -2.42, rgb(36, 32, 50))
	v:Put(0.3, 0.35, 0.2, -0.8, 3.7, -2.6, WHITE)
	v:Put(1.1, 0.25, 0.3, 0, 2.6, -2.5, rgb(190, 90, 60))
	local hat = rgb(48, 40, 74)
	v:Put(6.6, 0.8, 3.4, 0, 5.1, 0, hat)
	v:Put(5.4, 1.1, 3, 0, 5.8, 0.1, shade(hat, 0.08))
	v:Put(3.6, 1.1, 2.6, 0, 6.7, 0.2, hat)
	for side = -1, 1, 2 do
		v:Put(1.5, 1.5, 2.4, side * 3.2, 5.6, 0, hat, false, 0, 0, side * 24)
		v:Put(3.4, 0.3, 0.3, side * 1.6, 5.35, -1.75, GOLD, false, 0, 0, side * 8)
		v:Put(1.1, 0.28, 0.2, 0, 5.95, -1.75, WHITE, false, 0, 0, side * 40) -- Knochen
		v:Put(0.24, 0.3, 0.1, side * 0.22, 6.5, -1.78, hat)
	end
	v:Put(1.05, 0.85, 0.3, 0, 6.45, -1.6, WHITE) -- Totenkopf
	v:Put(0.65, 0.35, 0.3, 0, 5.95, -1.6, WHITE)
	v:Put(0.4, 2, 0.8, 2, 7.2, 0.4, RED, false, 0, 0, -28) -- Feder
	v:Put(0.4, 1, 0.6, 2.7, 8.2, 0.4, rgb(255, 150, 60), false, 0, 0, -48)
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

-- Goldene Krone mit Edelsteinen
function Icons.Crown(v)
	for side = -1, 1, 2 do
		v:Put(4.6, 1.5, 0.8, 0, 0.9, side * 1.7, GOLD)
		v:Put(4.9, 0.45, 0.9, 0, 0.3, side * 1.75, shade(GOLD, -0.25))
		v:Put(0.8, 1.5, 3.4, side * 2.1, 0.9, 0, GOLD)
		v:Put(0.9, 0.45, 3.7, side * 2.15, 0.3, 0, shade(GOLD, -0.25))
		for index = -1, 1 do
			local height = if index == 0 then 2.1 else 1.5
			v:Put(0.95, height, 0.7, index * 1.75, 1.6 + height / 2, side * 1.7, shade(GOLD, 0.12))
			v:Put(0.75, 0.75, 0.75, index * 1.75, 1.85 + height, side * 1.7, if index == 0 then RED else rgb(70, 190, 255), true, 0, 0, 45)
		end
	end
	v:Put(3.6, 1.6, 2.8, 0, 1.2, 0, rgb(150, 40, 90))
	v:Put(0.9, 0.9, 0.4, 0, 0.95, -2.15, RED, true, 0, 0, 45)
	for side = -1, 1, 2 do
		v:Put(0.6, 0.6, 0.4, side * 1.4, 0.95, -2.15, rgb(120, 235, 90), true, 0, 0, 45)
	end
end

-- Goldenes Ticket mit Stern
function Icons.Ticket(v)
	for back = 1, 0, -1 do
		local color = if back == 1 then rgb(255, 110, 170) else GOLD
		local frame = CFrame.new(back * 0.5, 2.6 + back * 0.9, back * 0.8) * rot(0, 0, 14 - back * 22)
		v:Box(vec(4.6, 3, 0.5), frame, color)
		for side = -1, 1, 2 do
			for row = -1, 1, 2 do -- in der Mitte bleibt links und rechts die Kerbe frei
				v:Box(vec(0.7, 1.05, 0.5), frame * CFrame.new(side * 2.6, row * 0.97, 0), color)
			end
			v:Box(vec(4.2, 0.22, 0.6), frame * CFrame.new(0, side * 1.15, 0), shade(color, -0.25))
			v:Box(vec(0.18, 1.9, 0.6), frame * CFrame.new(side * 1.75, 0, 0), WHITE)
		end
		for turn = 0, 4 do
			local ray = frame * CFrame.new(0, 0, -0.3) * rot(0, 0, turn * 72)
			v:Box(vec(0.6, 0.6, 0.3 + turn * 0.01), ray * CFrame.new(0, 0.3, 0), WHITE)
			v:Box(vec(0.32, 0.4, 0.3 + turn * 0.01), ray * CFrame.new(0, 0.7, 0), WHITE)
		end
	end
end

-- Springender Fisch
function Icons.Fish(v)
	local blue, belly = rgb(52, 160, 246), rgb(214, 240, 255)
	for index, slice in { { 1.2, 0.9 }, { 2.1, 1.3 }, { 2.7, 1.6 }, { 2.8, 1.7 }, { 2.4, 1.5 }, { 1.7, 1.1 }, { 1, 0.7 } } do
		local x = -2.6 + index * 0.75
		v:Put(0.77, slice[1], slice[2], x, 2.6, 0, shade(blue, (index % 2) * 0.1))
		v:Put(0.78, slice[1] * 0.35, slice[2] + 0.04, x, 2.6 - slice[1] * 0.34, 0, belly)
	end
	for side = -1, 1, 2 do
		v:Put(1.9, 0.9, 0.5, 3.4, 2.6 + side * 0.7, 0, GOLD, false, 0, 0, side * 38)
		v:Put(0.5, 0.5, 0.2, -1.2, 3, side * 0.78, WHITE)
		v:Put(0.26, 0.3, 0.24, -1.25, 3, side * 0.82, rgb(24, 26, 40))
		v:Put(1, 0.6, 0.25, 0.6, 2.2, side * 0.95, GOLD, false, 0, 0, -24)
	end
	v:Put(1.6, 1, 0.4, 0.4, 4.2, 0, GOLD, false, 0, 0, -14)
end

-- Klemmbrett mit abgehakten Aufgaben
function Icons.Quests(v)
	v:Put(4.4, 5.4, 0.6, 0, 2.7, 0.2, WOOD)
	v:Put(3.7, 4.5, 0.3, 0, 2.5, -0.2, WHITE)
	v:Put(1.9, 0.7, 0.7, 0, 5.2, -0.15, STONE)
	v:Put(0.9, 0.5, 0.6, 0, 5.7, -0.1, shade(STONE, 0.25))
	for row = 0, 2 do
		local y = 4 - row * 1.35
		local color = if row < 2 then LEAF else shade(STONE, 0.35)
		v:Put(0.95, 0.95, 0.25, -1.15, y, -0.42, color)
		if row < 2 then
			v:Put(0.2, 0.42, 0.2, -1.35, y - 0.08, -0.6, WHITE, false, 0, 0, 40)
			v:Put(0.2, 0.75, 0.2, -1.03, y + 0.04, -0.6, WHITE, false, 0, 0, -40)
		end
		v:Put(1.75, 0.34, 0.2, 0.6, y, -0.4, rgb(96, 108, 150))
	end
end

-- kleines Ei aus Scheiben
local function egg(v: S, x: number, y: number, z: number, size: number, color: Color3, spot: Color3)
	for step, width in { 0.7, 1, 1.05, 0.85, 0.5 } do
		v:Put(width * size, 0.3 * size, width * size * 0.9, x, y + step * 0.28 * size, z, if step == 3 then spot else color)
	end
end

-- Zwei Freunde Arm in Arm, darüber ein Herz
function Icons.Friends(v)
	for side = -1, 1, 2 do
		local x = side * 1.25
		local shirt = if side == 1 then rgb(70, 160, 255) else rgb(255, 120, 60)
		local skin = if side == 1 then rgb(255, 214, 170) else rgb(196, 132, 88)
		v:Put(1.9, 1.7, 1.1, x, 0.9, 0, shirt)
		v:Put(0.55, 1.5, 0.9, side * 2.5, 0.95, 0, shade(shirt, 0.15))
		v:Put(1.6, 1.5, 1.4, x, 2.5, 0, skin)
		v:Put(1.75, 0.55, 1.55, x, 3.35, 0.05, if side == 1 then BARK else rgb(40, 32, 56))
		for eye = -1, 1, 2 do
			v:Put(0.24, 0.42, 0.12, x + eye * 0.36, 2.6, -0.74, rgb(26, 22, 48))
		end
		v:Put(0.6, 0.18, 0.12, x, 2.12, -0.74, WHITE)
	end
	v:Put(1.4, 0.45, 0.5, 0, 1.3, -0.6, rgb(255, 120, 60))
	for step, width in { 0.5, 1.2, 1.8 } do
		v:Put(width, 0.42, 0.7, 0, 3.7 + step * 0.4, -0.2, RED)
	end
	for side = -1, 1, 2 do
		v:Put(0.75, 0.4, 0.7, side * 0.5, 5.3, -0.2, RED)
	end
end

-- Zwei Pfeile im Kreis, dazwischen ein Ei und eine Pfote
function Icons.Trade(v)
	for side = -1, 1, 2 do
		local color = if side == 1 then rgb(120, 226, 70) else GOLD
		local y = 2.9 + side * 1.75
		v:Put(3.6, 0.9, 0.9, -side * 0.5, y, 0, color)
		for step = 0, 2 do
			v:Put(0.55, 2.3 - step * 0.75, 0.9, side * (1.5 + step * 0.5), y, 0, shade(color, 0.12))
		end
	end
	egg(v, -1.2, 1.85, -0.3, 1.5, rgb(90, 190, 255), WHITE)
	v:Put(1.2, 1, 0.8, 1.2, 2.6, -0.3, rgb(255, 130, 190))
	for index = -1, 1 do
		v:Put(0.46, 0.56, 0.7, 1.2 + index * 0.6, 3.45 - math.abs(index) * 0.16, -0.3, rgb(255, 170, 210))
	end
end

-- Korb voller Eier mit Preisschild
function Icons.Market(v)
	egg(v, -1.3, 1.9, 0, 1.9, rgb(255, 120, 180), WHITE)
	egg(v, 1.3, 1.9, 0, 1.9, rgb(90, 200, 255), WHITE)
	egg(v, 0, 2.2, 0.2, 2.3, GOLD, rgb(255, 236, 150))
	for step = 0, 3 do
		v:Put(4 + step * 0.4, 0.62, 2.6 + step * 0.25, 0, 0.3 + step * 0.58, 0, if step % 2 == 0 then WOOD else shade(WOOD, 0.2))
	end
	v:Put(5.6, 0.45, 3.6, 0, 2.55, 0, BARK)
	v:Put(1.9, 1.2, 0.3, 1.3, 1.3, -1.95, rgb(120, 226, 70), false, 0, 0, -10)
	v:Put(0.3, 0.8, 0.2, 1.3, 1.3, -2.15, WHITE, false, 0, 0, -10)
	v:Put(0.7, 0.22, 0.2, 1.35, 1.55, -2.15, WHITE, false, 0, 0, -10)
	v:Put(0.7, 0.22, 0.2, 1.25, 1.05, -2.15, WHITE, false, 0, 0, -10)
end

return Icons
