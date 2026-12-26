--!strict
-- Das Aussehen jedes Trainings-Teichs, eine Funktion je Id aus Config/Ponds.luau.
-- Ursprung ist die Mitte des Teichs am Boden, die Vorderseite (-Z) zeigt zum Spieler. Alles bleibt in ±11 Studs.
-- Frei bleiben müssen: die Wurfbahn (X -3 bis 3, Z < 3, über dem Wasser) und vorne rechts das Schild (X > 5.5, Z < -9).
local K = require(script.Parent.PetParts)
local Kit = require(script.Parent.ShapeKit)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
export type Pond = {
	Water: Color3,
	Y: number, -- Höhe der Wasserfläche, setzt die Form
	Radius: number, -- so weit reicht das Becken, setzt die Form
}
export type Shape = (v: S, pond: Pond) -> ()

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local rot, shade, noise = Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local drum, cone, beam, rope, flower = Kit.Drum, Kit.Cone, Kit.Beam, Kit.Rope, Kit.Flower
local WHITE, INK, GOLD = K.White, K.Ink, K.Gold

local Shapes: { [string]: Shape } = {}

------------------------------------------------------------------- Bausteine

-- Wechselt in eine feste Gruppe; jede wird später zu einem eigenen Bauteil
local function group(v: S, name: string)
	v:Group(name)
	if v.Current.Name ~= name then
		v:Group(name, at(0, 0, 0))
	end
end

-- Stellen auf einem Kreis; -Z des Rahmens zeigt nach aussen, 0 Grad ist vorne
local function ring(count: number, radius: number, y: number, build: (frame: CFrame, index: number) -> (), from: number?, to: number?)
	local first, last = from or 0, to or 360
	for index = 0, count - 1 do
		local share = if to then index / math.max(1, count - 1) else index / count
		build(rot(0, first + (last - first) * share, 0) * at(0, y, -radius), index)
	end
end

-- Wasserfläche mit hellen Wellen und Fischen, die darunter im Kreis schwimmen
local function water(v: S, pond: Pond, radius: number, fish: number, neon: boolean?)
	group(v, "Ripples")
	for index = 1, 12 do
		local angle, far = index * 2.4, radius * math.sqrt(noise(index, 4)) * 0.84
		v:Put(0.9 + noise(index, 7) * 1.7, 0.07, 0.2, math.cos(angle) * far, pond.Y + 0.05, math.sin(angle) * far, shade(pond.Water, 0.45), neon)
	end
	v:Group("Fish", at(0, 0, 0), 0.045)
	for index = 1, fish do
		local spot = rot(0, index * 360 / fish + index * 17, 0) * at(0, pond.Y + 0.03, -radius * (0.42 + index % 3 * 0.17))
		local color = shade(pond.Water, -0.42)
		v:Box(vec(1.5, 0.1, 0.62), spot, color)
		v:Box(vec(0.9, 0.12, 0.9), spot, color)
		v:Box(vec(0.55, 0.1, 0.8), spot * at(1, 0, 0) * rot(0, 45, 0), color)
	end
end

-- Runde Wasserfläche
local function disc(v: S, pond: Pond, radius: number, neon: boolean?)
	group(v, "Water")
	drum(v, at(0, pond.Y / 2, 0), radius, pond.Y, pond.Water, neon)
	drum(v, at(0, pond.Y / 2 + 0.03, 0), radius * 0.62, pond.Y, shade(pond.Water, -0.1), neon)
end

-- Becken in beliebiger Form aus Würfeln. inside entscheidet je Zelle, rim liefert Höhe und Farbe des Rands
local function mask(v: S, pond: Pond, inside: (x: number, z: number) -> boolean, rim: (x: number, z: number, index: number) -> (number, Color3, boolean?), neon: boolean?)
	local function row(z: number, test: (x: number) -> boolean, build: (from: number, to: number) -> ())
		local start: number? = nil
		for x = -11, 12 do
			local hit = x < 12 and test(x)
			if hit and not start then
				start = x
			elseif not hit and start then
				build(start, x - 1)
				start = nil
			end
		end
	end
	group(v, "Water")
	for z = -10, 11 do
		row(z, function(x)
			return inside(x, z)
		end, function(from, to)
			v:Put(to - from + 1, pond.Y, 1, (from + to) / 2, pond.Y / 2, z, if z % 3 == 0 then shade(pond.Water, 0.07) else pond.Water, neon)
		end)
	end
	group(v, "Rim")
	local index = 0
	for z = -11, 11 do
		for x = -11, 11 do
			if not inside(x, z) then
				local near = false
				for dx = -1, 1 do
					for dz = -1, 1 do
						near = near or inside(x + dx, z + dz)
					end
				end
				if near then
					index += 1
					local height, color, glow = rim(x, z, index)
					v:Put(1.06, height, 1.06, x, height / 2, z, color, glow)
				end
			end
		end
	end
end

-- Steg oder Trittfläche vor dem Becken
local function dock(v: S, to: number, first: Color3, second: Color3, posts: Color3?)
	group(v, "Dock")
	local count = 5
	local step = (12.4 + to) / count
	for index = 0, count - 1 do
		v:Put(6.4 + index % 2 * 0.3, 0.3, step - 0.08, 0, 0.17, -12.4 + step * (index + 0.5), if index % 2 == 0 then first else second)
	end
	if posts then
		for _, x in { -3.5, 3.5 } do
			for _, z in { -12, to - 0.4 } do
				v:Put(0.6, 1.5, 0.6, x, 0.75, z, posts)
				v:Put(0.76, 0.24, 0.76, x, 1.55, z, shade(posts, 0.3))
			end
		end
	end
end

local function duck(v: S, frame: CFrame, size: number)
	local s, yellow = size, rgb(255, 212, 40)
	local p = frame.Position
	local turn = frame.Rotation
	K.Ball(v, p.X, p.Y + 0.5 * s, p.Z, 1.5 * s, 1.1 * s, 2 * s, yellow, false, turn)
	local head = p + turn:VectorToWorldSpace(vec(0, 1.45 * s, -0.55 * s))
	K.Ball(v, head.X, head.Y, head.Z, 1.05 * s, 1.05 * s, 1.05 * s, shade(yellow, 0.1), false, turn)
	local face = at(head) * turn
	v:Box(vec(0.62, 0.22, 0.5) * s, face * at(0, -0.08 * s, -0.66 * s), rgb(255, 128, 30))
	for _, x in { -0.3, 0.3 } do
		v:Box(vec(0.16, 0.24, 0.1) * s, face * at(x * s, 0.16 * s, -0.5 * s), INK)
	end
	v:Box(vec(0.5, 0.5, 0.4) * s, frame * at(0, 0.85 * s, 1.05 * s) * rot(-35, 0, 0), yellow)
end

local function palm(v: S, x: number, z: number, height: number, lean: number)
	local points = { vec(x, 0, z), vec(x + lean * 0.2, height * 0.55, z), vec(x + lean, height, z) }
	K.Tube(v, points, 9, function(t)
		return 1.15 - t * 0.45
	end, function(index)
		return if index % 2 == 0 then rgb(158, 106, 60) else rgb(134, 86, 48)
	end)
	for index = 0, 6 do
		local frame = at(x + lean, height, z) * rot(0, index * 51.4, 0)
		local green = if index % 2 == 0 then rgb(64, 178, 72) else rgb(46, 150, 62)
		for step = 0, 3 do
			v:Box(vec(1.5 - step * 0.28, 0.2, 1.5), frame * at(0, 0.45 - step * step * 0.26, -0.7 - step * 1.2) * rot(-14 - step * 15, 0, 0), shade(green, step * 0.06))
		end
	end
	for index = 0, 2 do
		K.Ball(v, x + lean + math.cos(index * 2.1) * 0.7, height - 0.4, z + math.sin(index * 2.1) * 0.7, 0.8, 0.8, 0.8, rgb(110, 68, 40))
	end
end

local function stone(v: S, frame: CFrame, size: Vector3, color: Color3)
	v:Box(size, frame, color)
	v:Box(size * vec(0.8, 1.16, 0.8), frame * rot(0, 14, 0), shade(color, 0.09))
end

local function cloud(v: S, x: number, y: number, z: number, size: number, color: Color3)
	for index, part in { { 0, 0, 1.2 }, { -1.1, -0.2, 0.85 }, { 1.15, -0.15, 0.9 }, { -0.45, 0.45, 0.8 }, { 0.6, 0.4, 0.75 } } do
		K.Ball(v, x + part[1] * size, y + part[2] * size, z + (index % 2 - 0.5) * 0.3 * size, part[3] * 1.5 * size, part[3] * size, part[3] * 1.2 * size, shade(color, part[2] * 0.25))
	end
end

local function lantern(v: S, x: number, z: number, height: number, post: Color3, light: Color3)
	v:Put(0.5, height, 0.5, x, height / 2, z, post)
	v:Put(1.3, 0.3, 1.3, x, height, z, post)
	v:Put(0.95, 1.1, 0.95, x, height + 0.65, z, light, true)
	cone(v, at(x, height + 1.2, z), 1, 0.7, 2, function()
		return post
	end)
end

------------------------------------------------------------------- 1: Regenpfütze

function Shapes.Puddle(v, pond)
	pond.Y, pond.Radius = 0.3, 7
	local mud = rgb(126, 88, 56)
	mask(v, pond, function(x, z)
		local angle = math.atan2(z, x)
		return math.sqrt(x * x + z * z) < 6.1 + math.sin(angle * 3 + 1) * 1.3 + math.cos(angle * 2) * 0.9
	end, function(x, z, index)
		return 0.35 + index % 3 * 0.14, shade(mud, noise(x, z) * 0.18 - 0.08)
	end)
	for index = 1, 16 do -- Schlammspritzer und Grasbüschel
		local angle = index * 2.4
		local far = 8.6 + noise(index, 1) * 1.7
		local x, z = math.cos(angle) * far, math.sin(angle) * far
		if index % 2 == 0 then
			v:Put(1.6, 0.14, 1.1, x, 0.1, z, shade(mud, 0.1), false, 0, index * 40, 0)
		elseif z > -8 then
			for blade = -1, 1 do
				v:Put(0.24, 1.3 + noise(index, blade) * 0.8, 0.24, x + blade * 0.35, 0.6, z, if blade == 0 then rgb(82, 178, 60) else rgb(60, 150, 50), false, 0, 0, -blade * 14)
			end
		end
	end
	water(v, pond, 5.6, 2)
	group(v, "Dock")
	for index, x in { -1.6, 1.5 } do -- zwei alte Bretter
		v:Put(2.6, 0.3, 6, x, 0.2, -9.4, if index == 1 then rgb(166, 114, 66) else rgb(144, 96, 54), false, 0, index * 6 - 9, 0)
	end
	-- roter Regenschirm
	group(v, "Umbrella")
	local shaft = at(-6.6, 0, 6.6) * rot(0, 0, 14)
	v:Box(vec(0.32, 7.6, 0.32), shaft * at(0, 3.8, 0), rgb(110, 70, 44))
	for index = 0, 15 do
		for step = 0, 2 do
			v:Box(vec(0.6 + step * 0.68, 0.34, 1.6), shaft * at(0, 8.2, 0) * rot(0, index * 22.5, 0) * at(0, -0.1 - step * 0.5, -0.65 - step * 1.36) * rot(-20, 0, 0), if index % 4 < 2 then rgb(232, 56, 60) else rgb(240, 236, 232))
		end
	end
	v:Box(vec(0.4, 0.9, 0.4), shaft * at(0, 8.4, 0), rgb(110, 70, 44))
	-- Gummistiefel und Eimer
	group(v, "Things")
	for _, x in { 6.4, 7.9 } do
		v:Put(1.1, 1.9, 1.1, x, 1, 7, rgb(255, 206, 50))
		v:Put(1.2, 0.7, 1.9, x, 0.4, 6.6, rgb(255, 206, 50))
		v:Put(1.26, 0.24, 2, x, 0.12, 6.6, rgb(200, 150, 30))
		v:Put(1.24, 0.3, 1.24, x, 1.9, 7, WHITE)
	end
	drum(v, at(-8.6, 0.9, -3), 1.1, 1.8, rgb(150, 164, 184))
	drum(v, at(-8.6, 1.82, -3), 0.85, 0.1, pond.Water)
	-- Regenwolke mit Tropfen
	group(v, "Cloud")
	cloud(v, 2.4, 10.4, 4.6, 2.5, rgb(140, 156, 184))
	for index = 1, 14 do
		v:Put(0.18, 0.9, 0.18, 2.4 + (noise(index, 1) - 0.5) * 7, 2 + noise(index, 2) * 6, 4.6 + (noise(index, 3) - 0.5) * 3, rgb(120, 206, 255), true)
	end
end

------------------------------------------------------------------- 2: Waschzuber

function Shapes.Tub(v, pond)
	pond.Y, pond.Radius = 1.9, 8.3
	local wood, dark, iron = rgb(190, 128, 72), rgb(134, 82, 44), rgb(96, 104, 122)
	disc(v, pond, 7.5)
	water(v, pond, 6.6, 3)
	group(v, "Rim")
	ring(26, 7.9, 1.4, function(frame, index)
		v:Box(vec(1.98, 2.8 + index % 3 * 0.14, 0.7), frame * rot(5, 0, 0), if index % 3 == 0 then shade(wood, 0.12) elseif index % 3 == 1 then wood else shade(wood, -0.1))
	end)
	for _, y in { 0.6, 2.1 } do
		ring(26, 8.24 + y * 0.09, y, function(frame, index)
			v:Box(vec(2.06, 0.42, 0.3), frame, if index % 6 == 0 then shade(iron, 0.35) else iron)
		end)
	end
	for _, side in { -1, 1 } do -- Griffe
		v:Put(0.6, 2.6, 0.8, side * 8.5, 3, -1.4, dark)
		v:Put(0.6, 2.6, 0.8, side * 8.5, 3, 1.4, dark)
		v:Put(0.8, 0.7, 4, side * 8.5, 4.2, 0, dark)
	end
	dock(v, -8.5, wood, dark)
	-- Wäscheleine
	group(v, "Line")
	for _, x in { -9.4, 9.4 } do
		v:Put(0.7, 9.4, 0.7, x, 4.7, 8.6, dark)
		v:Put(0.6, 0.6, 3, x, 8.8, 8.6, dark)
	end
	rope(v, vec(-9.4, 8.8, 8.6), vec(9.4, 8.8, 8.6), 0.9, 10, function(from, to)
		beam(v, from, to, 0.16, WHITE)
	end)
	local function shirt(x: number, y: number, color: Color3)
		v:Put(2.5, 2.9, 0.3, x, y - 1.6, 8.6, color)
		v:Put(4.2, 1.1, 0.32, x, y - 0.8, 8.6, color)
		v:Put(1, 0.4, 0.4, x, y - 0.3, 8.6, shade(color, -0.3))
		v:Put(2.55, 0.5, 0.36, x, y - 2.1, 8.6, WHITE)
	end
	shirt(-5.4, 8.2, rgb(240, 74, 84))
	shirt(4.6, 8.2, rgb(70, 140, 240))
	for index = 0, 1 do -- Socken
		local x = -1.4 + index * 2
		v:Put(0.9, 2.1, 0.4, x, 6.7, 8.6, rgb(255, 212, 60))
		v:Put(1.5, 0.8, 0.42, x + 0.3, 5.5, 8.6, rgb(255, 212, 60))
		v:Put(0.94, 0.4, 0.44, x, 7.3, 8.6, WHITE)
	end
	-- Waschbrett und Seifenschaum
	group(v, "Things")
	local board = at(-4.4, 3, 5.6) * rot(-20, 24, 0)
	v:Box(vec(3, 4.6, 0.4), board, wood)
	for index = 0, 6 do
		v:Box(vec(2.4, 0.26, 0.3), board * at(0, -1.4 + index * 0.5, -0.24), rgb(190, 206, 226))
	end
	for index = 1, 15 do
		local size = 0.7 + noise(index, 2) * 1.1
		local x, z = 3.2 + noise(index, 5) * 3, 2.4 + noise(index, 8) * 3.2
		K.Ball(v, x, pond.Y + size * 0.3, z, size, size, size, if index % 4 == 0 then rgb(200, 236, 255) else WHITE)
	end
	v:Group("Bubbles", at(0, 6, 0), 0.05)
	for index = 1, 7 do
		local size = 0.5 + noise(index, 3) * 0.7
		local p = vec(math.cos(index * 2.4) * (3 + index * 0.5), 4.4 + noise(index, 6) * 4, math.sin(index * 2.4) * (3 + index * 0.5))
		K.Ball(v, p.X, p.Y, p.Z, size, size, size, rgb(196, 236, 255))
	end
end

------------------------------------------------------------------- 3: Seerosenteich

function Shapes.Lily(v, pond)
	pond.Y, pond.Radius = 0.7, 8.2
	disc(v, pond, 7.7)
	water(v, pond, 6.6, 3)
	group(v, "Rim")
	ring(24, 8.1, 0.55, function(frame, index)
		local tone = shade(rgb(142, 150, 164), noise(index, 1) * 0.3 - 0.15)
		stone(v, frame * rot(0, noise(index, 2) * 24 - 12, 0), vec(2.2, 0.9 + noise(index, 3) * 0.7, 1.7), tone)
		if index % 3 == 1 then
			v:Box(vec(1.3, 0.3, 1.1), frame * at(0, 0.65 + noise(index, 3) * 0.35, 0), rgb(96, 180, 74))
		end
	end)
	dock(v, -7.4, rgb(176, 122, 74), rgb(152, 102, 60), rgb(110, 72, 44))
	group(v, "Lilies")
	for index, spot in { { -4.6, -2.4, 1.5 }, { -5.2, 1.6, 1.1 }, { 4.8, -1.8, 1.3 }, { 5.2, 2.6, 1.6 }, { -2.2, 4.8, 1.4 }, { 1.8, 5.6, 1 } } do
		local frame = at(spot[1], pond.Y + 0.12, spot[2]) * rot(0, index * 70, 0)
		drum(v, frame, spot[3], 0.16, if index % 2 == 0 then rgb(66, 168, 70) else rgb(88, 190, 80))
		v:Box(vec(0.4, 0.2, spot[3]), frame * at(0, 0.02, -spot[3] * 0.6), pond.Water)
		if index % 2 == 0 then
			for petal = 0, 5 do
				v:Box(vec(0.42, 0.75, 0.16), frame * at(0, 0.3, 0) * rot(0, petal * 60, 0) * at(0, 0.1, -0.36) * rot(-34, 0, 0), if petal % 2 == 0 then rgb(255, 150, 205) else rgb(255, 196, 226))
			end
			v:Box(vec(0.36, 0.4, 0.36), frame * at(0, 0.45, 0), rgb(255, 220, 80))
		end
	end
	-- Frosch auf dem grossen Blatt
	local green = rgb(110, 214, 70)
	K.Ball(v, 5.2, pond.Y + 0.85, 2.6, 1.7, 1.2, 1.6, green)
	for _, x in { -0.45, 0.45 } do
		K.Ball(v, 5.2 + x, pond.Y + 1.6, 2.2, 0.62, 0.62, 0.62, shade(green, 0.1))
		v:Put(0.3, 0.32, 0.1, 5.2 + x, pond.Y + 1.64, 1.88, INK)
		v:Put(0.6, 0.35, 1.1, 5.2 + x * 2.1, pond.Y + 0.38, 2.3, shade(green, -0.15))
	end
	v:Put(0.9, 0.1, 0.1, 5.2, pond.Y + 0.95, 1.8, rgb(40, 100, 40))
	-- Rohrkolben
	group(v, "Reeds")
	for index = 1, 13 do
		local angle = if index % 2 == 0 then 2.5 + noise(index, 1) * 0.6 else 0.05 + noise(index, 1) * 0.5
		local x, z, tall = math.cos(angle) * 9.2, math.sin(angle) * 9.2, 3 + noise(index, 2) * 2.4
		v:Put(0.2, tall, 0.2, x, tall / 2, z, rgb(88, 158, 66))
		v:Put(0.5, 1.2, 0.5, x, tall, z, rgb(124, 74, 40))
		v:Put(0.26, tall * 0.7, 0.12, x + 0.4, tall * 0.35, z, rgb(110, 186, 74), false, 0, 0, -12)
	end
	-- Trauerweide
	group(v, "Willow")
	K.Tube(v, { vec(-0.5, 0, 9.4), vec(-1.2, 4, 9.6), vec(0.4, 7.4, 8.6) }, 6, function(t)
		return 2 - t * 0.7
	end, function(index)
		return shade(rgb(122, 86, 56), index % 2 * 0.08)
	end)
	K.Ball(v, 0.4, 9.2, 8, 8.4, 3.6, 5.6, rgb(116, 196, 78))
	K.Ball(v, 0, 10.4, 8.2, 5.4, 2.6, 4, rgb(140, 214, 92))
	for index = 0, 23 do
		local angle = index / 24 * math.pi * 2
		local long = 2.6 + noise(index, 6) * 3
		local x, z = 0.4 + math.cos(angle) * 4.6, 8 + math.sin(angle) * 2.9
		if z > 5.2 then
			v:Put(0.55, long, 0.4, x, 9 - long / 2, z, if index % 2 == 0 then rgb(98, 178, 66) else rgb(130, 206, 84))
		end
	end
end

------------------------------------------------------------------- 4: Wunschbrunnen

function Shapes.Well(v, pond)
	pond.Y, pond.Radius = 2, 8.2
	disc(v, pond, 7)
	water(v, pond, 6, 3)
	group(v, "Rim")
	for layer = 0, 3 do
		ring(22, 7.6, 0.4 + layer * 0.78, function(frame, index)
			local tone = shade(rgb(176, 96, 74), noise(index, layer) * 0.34 - 0.2)
			v:Box(vec(2.05, 0.7, 1.4), frame * rot(0, 0, 0), if noise(index, layer + 9) > 0.8 then rgb(150, 146, 156) else tone)
		end, layer % 2 * 8.2)
	end
	ring(18, 7.7, 3.3, function(frame, index)
		v:Box(vec(2.75, 0.5, 2), frame, if index % 2 == 0 then rgb(170, 176, 190) else rgb(190, 196, 208))
	end)
	dock(v, -8.8, rgb(170, 176, 190), rgb(150, 156, 172))
	-- Dach auf zwei Pfosten
	group(v, "Roof")
	local wood = rgb(124, 78, 46)
	for _, x in { -7.6, 7.6 } do
		v:Put(1.1, 11, 1.1, x, 5.5, 3, wood)
		beam(v, vec(x, 7.6, 3), vec(x * 0.72, 10, 3), 0.6, wood)
	end
	v:Put(16.4, 0.8, 0.8, 0, 10.6, 3, shade(wood, 0.1))
	for side = -1, 1, 2 do
		for row = 0, 4 do
			for column = 0, 8 do
				local tone = shade(rgb(206, 66, 56), noise(column, row, side) * 0.3 - 0.15)
				v:Box(vec(2, 0.4, 1.7), at(-8 + column * 2 + row % 2 * 0.3, 13.4 - row * 0.82, 3 + side * (0.6 + row * 1.05)) * rot(side * 38, 0, 0), tone)
			end
		end
	end
	v:Put(18.4, 0.6, 1, 0, 13.9, 3, rgb(150, 40, 40))
	-- Winde mit Eimer
	group(v, "Bucket")
	v:Put(13.8, 0.7, 0.7, 0, 8.6, 3, shade(wood, 0.2))
	for index = 0, 5 do
		drum(v, at(-1 + index * 0.4, 8.6, 3) * rot(0, 0, 90), 0.62, 0.3, rgb(226, 200, 150))
	end
	v:Put(0.18, 3, 0.18, 0, 6.8, 3, rgb(226, 200, 150))
	drum(v, at(0, 4.5, 3), 1.1, 1.7, rgb(176, 122, 74))
	drum(v, at(0, 4.9, 3), 1.17, 0.26, rgb(96, 104, 122))
	drum(v, at(0, 4.1, 3), 1.17, 0.26, rgb(96, 104, 122))
	v:Put(0.5, 0.5, 2, 8.6, 8.6, 3, wood)
	v:Put(0.5, 2, 0.5, 8.6, 7.8, 2.2, wood)
	-- Münzen
	group(v, "Coins")
	for index = 1, 18 do
		local angle, far = index * 2.4, 5.8 * math.sqrt(noise(index, 3))
		drum(v, at(math.cos(angle) * far, pond.Y + 0.05, math.sin(angle) * far), 0.34, 0.1, GOLD, index % 3 == 0)
	end
	for index, x in { -9.6, -8.4, 9.4 } do
		flower(v, x, -4 + index, 1.4 + index * 0.2, ({ rgb(255, 120, 170), rgb(255, 210, 70), rgb(150, 130, 255) })[index], 0)
	end
end

------------------------------------------------------------------- 5: Riesenbadewanne

function Shapes.Bath(v, pond)
	pond.Y, pond.Radius = 2.6, 8.4
	local white, gold = rgb(232, 238, 248), rgb(255, 200, 70)
	mask(v, pond, function(x, z)
		return (math.abs(x) / 9) ^ 3 + (math.abs(z) / 6.6) ^ 3 < 1
	end, function(x, z)
		return 3.3, if (x + z) % 2 == 0 then white else rgb(218, 228, 242)
	end)
	for x = -8, 8 do -- gewölbter Rand
		for _, z in { -7.4, 7.4 } do
			local bend = math.max(0, math.abs(x) - 5) * 0.55
			v:Put(1.06, 0.7, 1.7, x, 3.5, z - math.sign(z) * bend, white)
		end
	end
	for _, x in { -9.7, 9.7 } do
		v:Put(1.7, 0.7, 9, x, 3.5, 0, white)
	end
	water(v, pond, 5.4, 3)
	group(v, "Feet")
	for _, x in { -7, 7 } do
		for _, z in { -5.4, 5.4 } do
			K.Ball(v, x, 0.9, z, 2.4, 1.8, 2.4, gold)
			for toe = -1, 1 do
				K.Ball(v, x + toe * 0.8, 0.4, z + math.sign(z) * 1.1, 0.8, 0.8, 0.9, shade(gold, 0.15))
			end
		end
	end
	for index = 0, 12 do -- Badematte
		v:Put(6.6, 0.34, 0.36, 0, 0.2, -12.2 + index * 0.36, if index % 2 == 0 then rgb(255, 130, 170) else rgb(255, 196, 214))
	end
	-- grosser Wasserhahn
	group(v, "Tap")
	K.Tube(v, { vec(0, 3, 9), vec(0, 12.6, 9.6), vec(0, 12.4, 4.6), vec(0, 8.4, 5) }, 12, function()
		return 1.3
	end, function(index)
		return shade(gold, index % 2 * 0.12)
	end)
	drum(v, at(0, 8.6, 5), 1.05, 0.6, shade(gold, -0.15))
	for index = 0, 5 do
		v:Put(0.95 - index % 2 * 0.2, 1.06, 0.95 - index % 2 * 0.2, 0, pond.Y + 0.5 + index, 5, if index % 2 == 0 then pond.Water else shade(pond.Water, 0.4), index % 2 == 1)
	end
	for side = -1, 1, 2 do
		local frame = at(side * 2.8, 5, 8.6)
		v:Box(vec(0.8, 3.4, 0.8), frame * at(0, -0.8, 0), gold)
		for turn = 0, 1 do
			v:Box(vec(2.4, 0.55, 0.55), frame * at(0, 1, 0) * rot(0, 45 + turn * 90, 0), white)
		end
		K.Ball(v, side * 2.8, 6.3, 8.6, 0.9, 0.9, 0.9, if side < 0 then rgb(255, 80, 80) else rgb(70, 140, 255))
	end
	-- Schaum und Quietscheente
	group(v, "Foam")
	for index = 1, 26 do
		local side = if index % 2 == 0 then 1 else -1
		local size = 0.9 + noise(index, 2) * 1.5
		K.Ball(v, side * (4.6 + noise(index, 4) * 3.2), pond.Y + size * 0.3, (noise(index, 5) - 0.5) * 9, size, size * 0.9, size, if index % 5 == 0 then rgb(196, 230, 252) else rgb(238, 244, 252))
	end
	duck(v, at(-4.8, pond.Y + 0.7, -1) * rot(0, -24, 0), 1.7)
	duck(v, at(5.4, pond.Y + 0.7, 1.4) * rot(0, 40, 0), 1)
end

------------------------------------------------------------------- 6: Koi-Garten

function Shapes.Koi(v, pond)
	pond.Y, pond.Radius = 0.6, 8
	mask(v, pond, function(x, z)
		return (x + 3) ^ 2 + (z + 1) ^ 2 < 31 or (x - 3.4) ^ 2 + (z - 1.6) ^ 2 < 33
	end, function(x, z, index)
		return 0.7 + noise(x, z) * 0.7, shade(rgb(104, 110, 124), index % 3 * 0.1 - 0.08)
	end)
	group(v, "Ripples")
	for index = 1, 9 do
		v:Put(1.2 + noise(index, 1), 0.07, 0.2, (noise(index, 2) - 0.5) * 11, pond.Y + 0.05, (noise(index, 3) - 0.5) * 8, shade(pond.Water, 0.45))
	end
	-- bunte Koi ziehen ihre Kreise
	v:Group("Fish", at(0, 0, 0), 0.05)
	for index, color in { rgb(255, 110, 40), WHITE, rgb(255, 190, 50), rgb(240, 60, 50) } do
		local spot = rot(0, index * 90, 0) * at(0, pond.Y + 0.08, -3.1 - index % 2 * 1.4)
		v:Box(vec(1.9, 0.24, 0.7), spot, color)
		v:Box(vec(1.2, 0.28, 0.92), spot * at(-0.2, 0, 0), color)
		v:Box(vec(0.6, 0.3, 0.5), spot * at(-0.1, 0.02, 0.1), if color == WHITE then rgb(240, 70, 50) else WHITE)
		v:Box(vec(0.8, 0.16, 0.8), spot * at(1.25, 0, 0) * rot(0, 45, 0), shade(color, 0.25))
	end
	group(v, "Dock") -- Trittsteine
	for index, spot in { { -1.3, -11.4 }, { 1.1, -10.2 }, { -0.9, -8.8 }, { 1.2, -7.6 } } do
		drum(v, at(spot[1], 0.16, spot[2]) * rot(0, index * 20, 0), 1.35, 0.32, shade(rgb(150, 156, 168), index % 2 * 0.12))
	end
	-- rotes Tor
	group(v, "Gate")
	local red, dark = rgb(222, 52, 46), rgb(46, 36, 46)
	for _, x in { -5, 5 } do
		drum(v, at(x, 0.6, 8.6), 1, 1.2, dark)
		drum(v, at(x, 5, 8.6), 0.7, 9.4, red)
	end
	v:Put(12.4, 0.8, 0.9, 0, 7.6, 8.6, red)
	v:Put(1.6, 2, 0.7, 0, 8.8, 8.6, GOLD)
	v:Put(13.4, 0.9, 1.4, 0, 10, 8.6, red)
	for index = -3, 3 do
		v:Put(2.5, 0.7, 1.9, index * 2.35, 10.8 + (index / 3) ^ 2 * 0.7, 8.6, dark, false, 0, 0, index * 3.4)
	end
	-- Kirschbaum
	group(v, "Tree")
	K.Tube(v, { vec(-8.6, 0, 5), vec(-9.6, 3, 5.4), vec(-7.4, 6.4, 4.6) }, 6, function(t)
		return 1.3 - t * 0.5
	end, function(index)
		return shade(rgb(98, 66, 60), index % 2 * 0.1)
	end)
	for index, puff in { { -7.6, 7.4, 4.6, 4.6 }, { -9, 6.4, 3.4, 3.2 }, { -6, 6.6, 5.4, 3.2 }, { -8.6, 6.8, 6.4, 3.2 }, { -7, 8.8, 4.4, 2.8 } } do
		K.Ball(v, puff[1], puff[2], puff[3], puff[4], puff[4] * 0.72, puff[4], shade(rgb(255, 166, 205), index % 3 * 0.14))
	end
	for index = 1, 14 do -- Blütenblätter
		v:Put(0.36, 0.08, 0.3, -7 + noise(index, 4) * 8, if index % 2 == 0 then pond.Y + 0.1 else 0.1, noise(index, 5) * 10 - 5, rgb(255, 190, 220), false, 0, index * 50, 0)
	end
	-- Steinlaterne
	group(v, "Lantern")
	local grey = rgb(150, 154, 168)
	drum(v, at(8.4, 0.3, -3.6), 1.1, 0.6, grey)
	drum(v, at(8.4, 1.5, -3.6), 0.5, 2, shade(grey, -0.1))
	v:Put(1.9, 0.4, 1.9, 8.4, 2.6, -3.6, grey)
	v:Put(1.2, 1.2, 1.2, 8.4, 3.4, -3.6, rgb(255, 220, 120), true)
	cone(v, at(8.4, 4, -3.6), 1.8, 1.3, 4, function(index)
		return shade(grey, index * 0.05 - 0.1)
	end)
	-- Bambus mit Wasserlauf
	for index = 0, 4 do
		local x, z, tall = 9.3 - index % 2 * 0.9, 3.6 + index * 0.8, 6 + noise(index, 1) * 3
		for part = 0, 4 do
			v:Put(0.5, tall / 5 - 0.1, 0.5, x, tall / 5 * (part + 0.5), z, if part % 2 == 0 then rgb(126, 190, 76) else rgb(150, 208, 92))
		end
		v:Put(1.6, 0.14, 0.5, x - 0.6, tall * 0.8, z, rgb(96, 176, 70), false, 0, index * 40, 20)
	end
end

------------------------------------------------------------------- 7: Wüstenoase

function Shapes.Oasis(v, pond)
	pond.Y, pond.Radius = 0.5, 7.6
	local sand = rgb(244, 206, 124)
	group(v, "Sand")
	drum(v, at(0, 0.12, 0), 10.8, 0.24, sand)
	for index = 1, 12 do -- Dünen
		local angle = index * 30 + 15
		if angle % 360 < 330 and angle > 30 then
			local frame = rot(0, angle, 0) * at(0, 0.3, -9.2)
			v:Box(vec(4.2, 0.7, 2.2), frame * rot(6, 0, 0), shade(sand, index % 3 * 0.09))
			v:Box(vec(2.6, 1.1, 1.3), frame, shade(sand, 0.12))
		end
	end
	mask(v, pond, function(x, z)
		return (x / 8) ^ 2 + (z / 6.6) ^ 2 < 1 and not (x > 3 and (x - 9) ^ 2 + (z + 3) ^ 2 < 22)
	end, function(x, z)
		return 0.55 + noise(x, z) * 0.25, shade(rgb(232, 184, 100), noise(z, x) * 0.2)
	end)
	water(v, pond, 5, 3)
	group(v, "Palms")
	palm(v, -8, 5.2, 9.4, 2.4)
	palm(v, -5.4, 7.2, 7.2, -1.4)
	palm(v, 8.6, 1, 7.6, -1.6)
	-- gestreiftes Zelt
	group(v, "Tent")
	for index = -4, 4 do
		local color = if index % 2 == 0 then rgb(226, 66, 60) else rgb(255, 240, 210)
		for side = -1, 1, 2 do
			v:Box(vec(0.88, 5.2, 0.3), at(4 + index * 0.86, 2.5, 8 + side * 1.4) * rot(side * -30, 0, 0), color)
		end
	end
	for _, x in { -0.2, 8.2 } do
		v:Put(0.4, 5.6, 0.4, x, 2.8, 8, rgb(140, 92, 54))
	end
	-- Kaktus und Krüge
	group(v, "Things")
	local green = rgb(76, 168, 84)
	v:Put(1.3, 4, 1.3, 7.8, 2, -5, green)
	v:Put(1.1, 4.3, 1.1, 7.8, 2.1, -5, shade(green, 0.1), false, 0, 45, 0)
	for side = -1, 1, 2 do
		v:Put(1.4, 0.7, 0.8, 7.8 + side * 1.1, 1.8 + side * 0.4, -5, green)
		v:Put(0.8, 1.7, 0.8, 7.8 + side * 1.7, 2.6 + side * 0.4, -5, green)
	end
	K.Ball(v, 7.8, 4.5, -5, 1.1, 0.8, 1.1, rgb(255, 110, 170))
	for index, x in { -8.8, -7.2 } do
		K.Ball(v, x, 0.95, -4.2 + index, 1.7, 1.8, 1.7, rgb(206, 110, 66))
		drum(v, at(x, 2, -4.2 + index), 0.5, 0.6, rgb(226, 134, 84))
		drum(v, at(x, 1.1, -4.2 + index), 0.9, 0.24, rgb(255, 214, 90))
	end
	dock(v, -7.4, rgb(214, 150, 84), rgb(236, 176, 104))
end

------------------------------------------------------------------- 8: Planschbecken

function Shapes.Pool(v, pond)
	pond.Y, pond.Radius = 2, 8.4
	disc(v, pond, 7.4)
	water(v, pond, 6.2, 3)
	group(v, "Rim") -- drei Luftringe
	for layer, color in { rgb(255, 92, 110), WHITE, rgb(255, 206, 60) } do
		ring(20, 7.9, layer * 0.95 - 0.45, function(frame, index)
			local tone = if layer == 2 and index % 2 == 0 then rgb(90, 200, 255) else color
			v:Box(vec(2.7, 0.62, 1.35), frame, tone)
			v:Box(vec(2.6, 0.98, 0.9), frame, shade(tone, 0.08))
		end)
	end
	for index = 0, 6 do -- Handtuch
		v:Put(5.6, 0.2, 0.62, 0, 0.12, -12.1 + index * 0.6, if index % 2 == 0 then rgb(60, 190, 230) else WHITE)
	end
	-- Rutsche
	group(v, "Slide")
	local yellow = rgb(255, 206, 60)
	v:Path({ vec(-4.6, 10, 9.4), vec(-4.6, 7.6, 7), vec(-3.4, 3.4, 6.6), vec(-2.2, 2.8, 3) }, 11, function(frame, _, index, length)
		v:Box(vec(2.6, length * 1.2, 0.4), frame, if index % 2 == 0 then rgb(70, 180, 255) else rgb(110, 204, 255))
		for _, x in { -1.45, 1.45 } do
			v:Box(vec(0.4, length * 1.25, 1.2), frame * at(x, 0, 0.1), yellow)
		end
	end)
	for _, x in { -6, -3.2 } do
		v:Put(0.5, 11.6, 0.5, x, 5.8, 10.2, rgb(240, 80, 100))
	end
	for index = 1, 8 do
		v:Put(2.6, 0.3, 0.4, -4.6, index * 1.2, 10.3, WHITE)
	end
	v:Put(3.4, 0.5, 2, -4.6, 9.8, 10, yellow)
	-- Sonnenschirm
	group(v, "Parasol")
	local shaft = at(7.4, 0, 7.6) * rot(0, 0, -6)
	v:Box(vec(0.4, 9, 0.4), shaft * at(0, 4.5, 0), WHITE)
	for index = 0, 15 do
		local color = if index % 4 < 2 then rgb(255, 92, 110) else WHITE
		for step = 0, 2 do
			v:Box(vec(0.55 + step * 0.62, 0.3, 1.5), shaft * at(0, 9.2, 0) * rot(0, index * 22.5, 0) * at(0, -0.16 - step * 0.55, -0.6 - step * 1.36) * rot(-20, 0, 0), color)
		end
	end
	K.Ball(v, 8, 9.3, 7.6, 0.8, 0.8, 0.8, yellow)
	-- Schwimmring, Wasserball
	group(v, "Toys")
	for index = 0, 13 do
		local frame = at(4.6, pond.Y + 0.4, 1.4) * rot(0, index * 360 / 14, 0) * at(0, 0, -1.5)
		v:Box(vec(0.86, 0.8, 0.8), frame, if index % 4 < 2 then rgb(255, 120, 60) else WHITE)
	end
	K.Ball(v, -4.8, pond.Y + 1, -2, 2.3, 2.3, 2.3, WHITE)
	for index, color in { rgb(240, 70, 80), rgb(70, 160, 255), rgb(255, 210, 60) } do
		v:Box(vec(0.8, 2.34, 0.8), at(-4.8, pond.Y + 1, -2) * rot(index * 60, 20, index * 55), color)
	end
	duck(v, at(9.6, 0, -2.4) * rot(0, 20, 0), 1.1)
end

------------------------------------------------------------------- 9: Piratenwrack

function Shapes.Wreck(v, pond)
	pond.Y, pond.Radius = 1.7, 7.6
	local wood, dark = rgb(136, 88, 52), rgb(92, 58, 38)
	group(v, "Sand")
	drum(v, at(0, 0.1, 0), 10.6, 0.2, rgb(236, 202, 130))
	-- Rumpf eines halben Schiffs, Bug nach links
	mask(v, pond, function(x, z)
		return x > -10 and x < 8 and math.abs(z) < math.min(6.5, 1 + (x + 10) * 0.85)
	end, function(x, z, index)
		local high = 2.5 + math.max(0, -x - 5) * 0.42 + math.max(0, x - 5) * 0.55
		if z < 0 and math.abs(x - 1) < 4 then
			high = 2.1 + index % 3 * 0.2 -- vorne ist die Bordwand gebrochen
		end
		return high, shade(wood, noise(x // 2, z) * 0.24 - 0.12)
	end)
	for index = 0, 5 do -- Spanten
		local x = -6 + index * 2.6
		local z = math.min(6.5, 1 + (x + 10) * 0.85) + 1
		for _, side in { -1, 1 } do
			if side > 0 or math.abs(x - 1) > 4.4 then
				v:Put(0.6, 3.6, 0.8, x, 1.8, side * z, dark, false, side * 5, 0, 0)
			end
		end
	end
	K.Tube(v, { vec(-9.4, 3.6, 0), vec(-10, 6, 0), vec(-11, 6.8, 0) }, 4, function(t)
		return 1 - t * 0.4
	end, function()
		return dark
	end)
	water(v, pond, 5, 3)
	dock(v, -6.6, wood, dark)
	-- Mast mit zerrissenem Segel
	group(v, "Mast")
	local mast = at(1, 0, 5.4) * rot(0, 0, -5)
	v:Box(vec(1, 14, 1), mast * at(0, 7, 0), dark)
	v:Box(vec(9.6, 0.6, 0.6), mast * at(0, 11.4, -0.2), wood)
	for column = 0, 9 do
		local long = 5.6 - noise(column, 3) * 2.6
		v:Box(vec(0.92, long, 0.24), mast * at(-4.15 + column * 0.92, 11.1 - long / 2, -0.5 - math.sin(column / 9 * math.pi) * 0.7), if column % 2 == 0 then rgb(238, 226, 200) else rgb(222, 206, 176))
	end
	K.Pixels(v, mast * at(-1.75, 7, -1.36), 7, 7, 0.5, 0.2, function(x, y) -- Totenkopf
		local row = ({ "..###..", "..###..", "#######", "##.#.##", "#.###.#", "#######", ".#####." })[y + 1]
		return if row:sub(x + 1, x + 1) == "#" then rgb(48, 42, 56) else nil, false
	end)
	v:Box(vec(2.6, 0.5, 2.6), mast * at(0, 13, 0), wood)
	v:Box(vec(2.4, 1.5, 0.16), mast * at(1.5, 14.6, 0), rgb(34, 30, 42))
	v:Box(vec(0.8, 0.8, 0.2), mast * at(1.5, 14.6, 0), WHITE)
	v:Box(vec(0.3, 2.6, 0.3), mast * at(0, 14.6, 0), dark)
	-- Schatztruhe
	group(v, "Chest")
	local chest = at(-7.4, 0, 7.6) * rot(0, 28, 0)
	v:Box(vec(4, 1.9, 2.6), chest * at(0, 1.05, 0), rgb(150, 84, 44))
	v:Box(vec(4, 1.2, 0.8), chest * at(0, 2.9, 1.5) * rot(-24, 0, 0), rgb(170, 98, 50))
	for _, x in { -1.6, 1.6 } do
		v:Box(vec(0.5, 2, 2.7), chest * at(x, 1.05, 0), GOLD)
	end
	v:Box(vec(0.8, 0.9, 0.3), chest * at(0, 1.6, -1.35), GOLD)
	for index = 1, 14 do
		v:Box(Vector3.one * 0.7, chest * at((noise(index, 1) - 0.5) * 3.2, 2.1 + noise(index, 2) * 0.5, (noise(index, 3) - 0.5) * 1.8) * rot(index * 30, index * 50, 0), if index % 5 == 0 then rgb(240, 60, 90) else GOLD, index % 3 == 0)
	end
	-- Kanone und Kugeln
	group(v, "Cannon")
	local cannon = at(8.4, 1.6, -4.4) * rot(0, 30, 0)
	drum(v, cannon * rot(80, 0, 0), 0.9, 4, rgb(56, 58, 72))
	drum(v, cannon * rot(80, 0, 0) * at(0, -1.9, 0), 1.12, 0.6, rgb(76, 80, 98))
	for _, x in { -1.1, 1.1 } do
		drum(v, cannon * at(x, -0.8, 0.6) * rot(0, 0, 90), 0.9, 0.4, wood)
	end
	for index, spot in { { 8.6, 0.6, 5 }, { 9.8, 0.6, 5.6 }, { 9, 0.6, 6.4 }, { 9.1, 1.5, 5.7 } } do
		K.Ball(v, spot[1], spot[2], spot[3], 1.2, 1.2, 1.2, shade(rgb(60, 62, 76), index * 0.04))
	end
end

------------------------------------------------------------------- 10: Schokobrunnen

function Shapes.Choco(v, pond)
	pond.Y, pond.Radius = 1.6, 8.6
	local choco, pink = pond.Water, rgb(255, 132, 190)
	disc(v, pond, 7)
	water(v, pond, 5.8, 0)
	group(v, "Rim") -- Donut mit Glasur
	ring(24, 7.9, 1, function(frame, index)
		v:Box(vec(2.5, 1.5, 3), frame * at(0, -0.2, 0), rgb(232, 170, 96))
		v:Box(vec(2.3, 1.9, 2.2), frame * at(0, -0.05, 0), rgb(240, 184, 110))
		v:Box(vec(2.45, 0.6, 2.7 + index % 3 * 0.3), frame * at(0, 0.8, 0), pink)
		v:Box(vec(2.3, 0.9, 1.8), frame * at(0, 0.85, 0), shade(pink, 0.1))
		v:Box(vec(0.9, 0.7 + index % 2 * 0.5, 0.4), frame * at(0.4, 0.3, -1.4), pink)
	end)
	for index = 1, 44 do -- Streusel
		local frame = rot(0, index * 137.5, 0) * at(0, 2.32, -7.1 - noise(index, 3) * 1.6)
		v:Box(vec(0.7, 0.16, 0.22), frame * rot(0, index * 70, 0), ({ WHITE, rgb(255, 220, 60), rgb(80, 210, 255), rgb(130, 240, 120), rgb(170, 100, 255) })[index % 5 + 1])
	end
	dock(v, -9.2, rgb(224, 164, 90), rgb(242, 188, 112))
	-- dreistöckiger Schokobrunnen
	group(v, "Fountain")
	drum(v, at(0, 5, 4.6), 0.7, 8, rgb(255, 214, 120))
	for index, info in { { 3.4, 3.4 }, { 2.4, 6 }, { 1.5, 8.4 } } do
		drum(v, at(0, info[2], 4.6), info[1], 0.5, rgb(255, 214, 120))
		drum(v, at(0, info[2] + 0.2, 4.6), info[1] - 0.2, 0.5, shade(choco, 0.12))
		for drop = 0, 15 do
			local long = (if index == 1 then 1.7 else 2.1) - drop % 3 * 0.3
			v:Box(vec(info[1] * 0.36, long, 0.34), at(0, info[2] - long / 2 + 0.3, 4.6) * rot(0, drop * 22.5, 0) * at(0, 0, -info[1]), if drop % 2 == 0 then choco else shade(choco, 0.1))
		end
	end
	K.Ball(v, 0, 9.4, 4.6, 1.6, 1.4, 1.6, shade(choco, 0.15))
	K.Ball(v, 0, 10.4, 4.6, 1, 1, 1, rgb(232, 40, 70))
	-- Lutscher, Zuckerstange, Erdbeere
	group(v, "Candy")
	for index, spot in { { -8.6, 6.6, 8, 2.1 }, { 8.4, 7.2, 9.4, 2.4 }, { -9.6, 1.4, 5.4, 1.5 } } do
		v:Put(0.45, spot[3], 0.45, spot[1], spot[3] / 2, spot[2], WHITE)
		for layer = 0, 3 do
			drum(v, at(spot[1], spot[3], spot[2]) * rot(90, 0, 0), spot[4] * (1 - layer * 0.24), 0.6 + layer * 0.1, if layer % 2 == 0 then ({ rgb(255, 80, 150), rgb(90, 200, 255), rgb(255, 190, 40) })[index] else WHITE)
		end
	end
	K.Tube(v, { vec(9.4, 0, -1), vec(9.4, 6.4, -1), vec(9.4, 7, 1.6), vec(9.4, 4.2, 1.8) }, 14, function()
		return 0.8
	end, function(index)
		return if index % 2 == 0 then rgb(240, 50, 70) else WHITE
	end)
	K.Ball(v, 4, pond.Y + 0.7, 0.8, 1.9, 1.9, 1.9, rgb(240, 50, 70))
	v:Put(1.6, 0.3, 1.6, 4, pond.Y + 1.6, 0.8, rgb(80, 190, 70), false, 0, 45, 0)
end

------------------------------------------------------------------- 11: Herzteich

function Shapes.Heart(v, pond)
	pond.Y, pond.Radius = 1, 7.4
	mask(v, pond, function(x, z)
		local a, b = x / 7.4, (z + 0.8) / 7
		return (a * a + b * b - 1) ^ 3 - a * a * b * b * b * 1.35 < 0
	end, function(x, z, index)
		return 1.6 + (x + z) % 2 * 0.14, if index % 2 == 0 then rgb(246, 240, 246) else rgb(255, 206, 228)
	end)
	water(v, pond, 4.8, 2)
	-- Rosen auf dem Rand
	group(v, "Roses")
	for index = 0, 12 do
		local t = (index + 0.5) / 13 * math.pi * 2
		local x = 16 * math.sin(t) ^ 3 / 16 * 8.6
		local z = (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17 * 8.8 + 0.2
		if z > -6 then
			local color = if index % 2 == 0 then rgb(232, 40, 80) else rgb(255, 110, 160)
			v:Put(1.8, 0.3, 0.8, x, 1.9, z, rgb(70, 170, 80), false, 0, index * 40, 0)
			for petal = 0, 2 do
				v:Put(1.5 - petal * 0.4, 0.6 + petal * 0.2, 1.5 - petal * 0.4, x, 2.2 + petal * 0.18, z, shade(color, petal * 0.13), false, 0, petal * 30, 0)
			end
		end
	end
	group(v, "Dock")
	for index = 0, 4 do -- roter Teppich
		v:Put(4.8, 0.24, 1, 0, 0.14, -12 + index, rgb(226, 44, 80))
		v:Two(0.4, 0.28, 1, 2.5, 0.15, -12 + index, GOLD)
	end
	-- zwei Schwäne, die Hälse bilden ein Herz
	group(v, "Swans")
	for _, side in { -1, 1 } do
		local x = side * 3
		K.Ball(v, x, pond.Y + 0.9, 3.4, 3.2, 1.7, 2, WHITE)
		v:Spike(at(x + side * 1.3, pond.Y + 1, 3.4) * rot(0, 0, -side * 60), 1.6, 1.1, WHITE)
		for _, z in { 2.5, 4.3 } do
			v:Put(2.1, 1.1, 0.4, x + side * 0.4, pond.Y + 1.3, z, rgb(236, 242, 255), false, 0, 0, side * 12)
		end
		K.Tube(v, { vec(side * 2, pond.Y + 1, 3.4), vec(side * 0.4, pond.Y + 2.4, 3.4), vec(side * 3.4, pond.Y + 4.6, 3.4), vec(side * 1.8, pond.Y + 6, 3.4), vec(side * 0.5, pond.Y + 4.8, 3.4) }, 9, function(t)
			return 0.8 - t * 0.2
		end, function()
			return WHITE
		end)
		K.Ball(v, side * 0.86, pond.Y + 4.9, 3.4, 0.9, 0.9, 0.9, WHITE)
		v:Put(0.5, 0.4, 0.4, side * 0.3, pond.Y + 4.6, 3.4, rgb(255, 140, 40), false, 0, 0, side * 30)
		v:Put(0.18, 0.22, 0.96, side * 0.8, pond.Y + 5, 3.4, INK)
	end
	-- Torbogen aus Herzballons
	group(v, "Arch")
	for index = 0, 12 do
		local angle = math.pi * index / 12
		local x, y = math.cos(angle) * 8.6, 1 + math.sin(angle) * 9.6
		local s = 1.05 + index % 2 * 0.3
		local color = ({ rgb(255, 80, 130), rgb(255, 170, 205), rgb(226, 40, 90) })[index % 3 + 1]
		local frame = at(x, y, 9) * rot(0, 0, (index % 3 - 1) * 14)
		v:Box(vec(1.4, 1.4, 1) * s, frame * rot(0, 0, 45), color)
		for _, side in { -1, 1 } do
			drum(v, frame * at(side * 0.5 * s, 0.5 * s, 0) * rot(90, 0, 0), 0.72 * s, 0.98 * s, color)
		end
		v:Box(vec(0.3, 0.3, 1.2) * s, frame * at(-0.5 * s, 0.6 * s, 0), WHITE)
	end
	v:Group("Hearts", at(0, 7, 3), 0.08)
	for index = 1, 5 do
		local frame = at(0, 6 + noise(index, 1) * 5, 3) * rot(0, index * 72, 0) * at(0, 0, -4.4)
		v:Box(vec(0.7, 0.7, 0.4), frame * rot(0, 0, 45), rgb(255, 90, 140), true)
		for _, side in { -1, 1 } do
			drum(v, frame * at(side * 0.25, 0.25, 0) * rot(90, 0, 0), 0.36, 0.38, rgb(255, 90, 140), true)
		end
	end
end

------------------------------------------------------------------- 12: Eisloch

function Shapes.Ice(v, pond)
	pond.Radius = 10.3 -- samt Schneefläche
	local ice = rgb(178, 230, 255)
	group(v, "Snow")
	drum(v, at(0, 0.45, 0), 10.8, 0.9, rgb(222, 235, 250))
	drum(v, at(0, 0.5, 0), 8.6, 0.94, ice)
	for index = 0, 9 do -- Risse
		v:Box(vec(0.2, 0.06, 3), rot(0, index * 36 + noise(index, 2) * 20, 0) * at(0, 1.0, -7.4) * rot(0, noise(index, 5) * 60 - 30, 0), rgb(120, 196, 245))
	end
	pond.Y = 1.02
	mask(v, pond, function(x, z)
		local angle = math.atan2(z, x)
		return math.sqrt(x * x + z * z) < 5.4 + math.sin(angle * 5) * 0.7 + math.cos(angle * 3) * 0.6
	end, function(x, z)
		return 1.25 + noise(x, z) * 0.6, if noise(z, x) > 0.5 then rgb(236, 244, 254) else shade(ice, 0.4)
	end)
	water(v, pond, 4.6, 3)
	group(v, "Dock")
	drum(v, at(0, 0.14, -10.4), 2.6, 0.28, ice)
	-- Iglu
	group(v, "Igloo")
	for layer = 0, 5 do
		local radius = 4.3 * math.sqrt(1 - (layer / 6.2) ^ 2)
		local count = math.max(6, math.floor(radius * 4))
		for index = 0, count - 1 do
			local angle = (index + layer % 2 * 0.5) / count * 360
			if not (layer < 3 and (angle < 28 or angle > 332)) then
				v:Box(vec(radius * 6.1 / count, 1.02, 1), at(-4.4, 1.3 + layer * 0.96, 6.4) * rot(0, angle, 0) * at(0, 0, -radius + 0.3) * rot(layer * 9, 0, 0), if noise(index, layer) > 0.5 then rgb(226, 242, 255) else rgb(200, 228, 252))
			end
		end
	end
	drum(v, at(-4.4, 7, 6.4), 1.5, 0.7, WHITE)
	for index = 0, 6 do -- Eingang
		local angle = math.pi * index / 6
		v:Put(1.1, 1.1, 1.6, -4.4 + math.cos(angle) * 1.9, 1.3 + math.sin(angle) * 2.4, 1.9, rgb(214, 236, 255), false, 0, 0, math.deg(angle))
	end
	v:Put(2.7, 2.8, 0.4, -4.4, 2.2, 2.6, rgb(40, 60, 110))
	-- Pinguin mit Schal
	group(v, "Penguin")
	K.Ball(v, 5.4, 2.7, 4.6, 2.7, 3.4, 2.4, rgb(46, 54, 84))
	K.Ball(v, 5.4, 2.4, 4, 2, 2.6, 1.8, WHITE)
	K.Ball(v, 5.4, 4.9, 4.4, 2.1, 1.9, 2, rgb(46, 54, 84))
	for _, x in { -0.45, 0.45 } do
		v:Put(0.75, 0.9, 0.3, 5.4 + x, 4.9, 3.5, WHITE)
		v:Put(0.3, 0.42, 0.2, 5.4 + x, 4.9, 3.32, INK)
		v:Put(1, 0.36, 1.2, 5.4 + x * 1.5, 1.1, 3.6, rgb(255, 160, 40))
		v:Put(0.4, 2, 1.2, 5.4 + x * 3.2, 2.9, 4.6, rgb(46, 54, 84), false, 0, 0, x * 34)
	end
	v:Put(0.7, 0.36, 0.7, 5.4, 4.45, 3.2, rgb(255, 160, 40))
	drum(v, at(5.4, 3.95, 4.5), 1.25, 0.5, rgb(236, 60, 70))
	v:Put(0.6, 1.6, 0.3, 6.1, 3.2, 3.3, rgb(236, 60, 70))
	-- Tanne und Eiszapfen
	group(v, "Tree")
	v:Put(1, 2, 1, 8.6, 1.6, 7.6, rgb(120, 80, 54))
	for layer = 0, 3 do
		cone(v, at(8.6, 2.2 + layer * 1.6, 7.6), 2.7 - layer * 0.55, 2, 3, function(index)
			return if index == 2 then WHITE else shade(rgb(52, 140, 120), layer * 0.07)
		end)
	end
	local spots: { CFrame } = {}
	for index = 0, 6 do
		table.insert(spots, rot(0, 70 + index * 44, 0) * at(0, 0.7, -9.6) * rot(-12, 0, index % 2 * 16 - 8))
	end
	K.Crystals(v, spots, 1.9, rgb(130, 214, 255))
end

------------------------------------------------------------------- 13: Riesenmuschel

function Shapes.Shell(v, pond)
	pond.Y, pond.Radius = 1.5, 8.4
	local pink, light, deep = rgb(255, 170, 160), rgb(255, 224, 208), rgb(246, 128, 140)
	group(v, "Sand")
	drum(v, at(0, 0.1, 0), 10.8, 0.2, rgb(246, 220, 160))
	disc(v, pond, 7)
	water(v, pond, 5.6, 3)
	-- untere Schale: gewellter Rand
	group(v, "Rim")
	ring(22, 7.7, 1.1, function(frame, index)
		local tall = if index % 2 == 0 then 2.6 else 1.9
		v:Box(vec(2.3, tall, 1.5), frame * rot(20, 0, 0), if index % 2 == 0 then light else pink)
		v:Box(vec(1.2, tall + 0.3, 1.1), frame * at(0, 0.1, -0.3) * rot(20, 0, 0), if index % 2 == 0 then WHITE else deep)
	end)
	-- obere Schale: aufgeklappter Fächer
	group(v, "Fan")
	for index = -6, 6 do
		local angle = index * 11.5
		local long = 11.6 - math.abs(index) * 0.36 - math.abs(index) ^ 2 * 0.03
		local frame = at(0, 1.4, 7.6) * rot(17, 0, 0) * rot(0, 0, -angle)
		local color = if index % 2 == 0 then pink else light
		for step = 0, 4 do
			local wide = 0.7 + step * 0.52
			v:Box(vec(wide, long / 5 + 0.05, if index % 2 == 0 then 0.9 else 0.6), frame * at(0, long / 5 * (step + 0.5), math.sin(step / 4 * math.pi) * 0.6), color:Lerp(deep, if step % 2 == 0 then 0 else 0.22))
		end
		v:Box(vec(2.7, 0.8, 1), frame * at(0, long, 0), if index % 2 == 0 then deep else WHITE)
	end
	K.Ball(v, 0, 1.6, 8.2, 5, 2.2, 2.2, deep)
	-- Perle
	group(v, "Pearl")
	K.Ball(v, 0, pond.Y + 1.5, 4.9, 3.2, 3.2, 3.2, rgb(255, 246, 252))
	v:Put(0.8, 0.8, 0.3, -0.7, pond.Y + 2.2, 3.4, WHITE, true)
	-- Korallen
	group(v, "Coral")
	for index, spot in { { -9.2, 3.6, 1.1 }, { 9.2, 4.2, 1.2 }, { -9, -4.2, 0.8 } } do
		local color = ({ rgb(255, 90, 90), rgb(180, 90, 240), rgb(255, 170, 40) })[index]
		for arm = -1, 1 do
			local x, z = spot[1], spot[2]
			K.Tube(v, { vec(x, 0, z), vec(x + arm * 1.3, 1.8 * spot[3], z), vec(x + arm * 1.2, (3.8 - math.abs(arm)) * spot[3], z + arm * 0.4) }, 5, function(t)
				return 0.85 - t * 0.3
			end, function(step)
				return shade(color, step * 0.06)
			end)
			K.Ball(v, x + arm * 1.2, (3.9 - math.abs(arm)) * spot[3], z + arm * 0.4, 0.8, 0.8, 0.8, shade(color, 0.4))
		end
	end
	-- Seesterne
	for index, spot in { { -5.4, -9.4 }, { 9.6, -1.6 } } do
		for arm = 0, 4 do
			local frame = at(spot[1], 0.36, spot[2]) * rot(0, arm * 72 + index * 20, 0)
			v:Box(vec(0.9, 0.4, 1.3), frame * at(0, 0, -0.7), rgb(255, 150, 60))
			v:Box(vec(0.55, 0.36, 0.7), frame * at(0, 0, -1.5), rgb(255, 180, 90))
		end
	end
	group(v, "Dock")
	for index = 0, 2 do
		drum(v, at(0, 0.16, -11.6 + index * 1.7), 2 - index % 2 * 0.3, 0.32, shade(light, -index * 0.05))
	end
end

------------------------------------------------------------------- 14: Hexenkessel

function Shapes.Cauldron(v, pond)
	pond.Y, pond.Radius = 3.4, 8.4
	local iron, brew = rgb(62, 58, 74), pond.Water
	group(v, "Kettle")
	for layer, info in { { 6.2, 0.9 }, { 7.6, 1.8 }, { 8.1, 2.7 }, { 7.6, 3.5 } } do
		ring(22, info[1] - 0.5, info[2], function(frame, index)
			v:Box(vec(info[1] * 6.5 / 22, 1.1, 1.5), frame, shade(iron, noise(index, layer) * 0.12))
		end)
	end
	ring(22, 7.8, 4.1, function(frame, index)
		v:Box(vec(2.35, 0.7, 1.5), frame, if index % 2 == 0 then shade(iron, 0.2) else shade(iron, 0.12))
	end)
	disc(v, pond, 7, true)
	group(v, "Ripples")
	for index = 1, 16 do -- Blasen
		local size = 0.8 + noise(index, 2) * 1.3
		local angle, far = index * 2.4, 6 * math.sqrt(noise(index, 4))
		K.Ball(v, math.cos(angle) * far, pond.Y + 0.1, math.sin(angle) * far, size, size, size, shade(brew, 0.35), index % 3 == 0)
	end
	for index = 0, 5 do -- übergelaufene Brühe
		local frame = rot(0, 40 + index * 57, 0)
		v:Box(vec(1.3, 2.2 + noise(index, 1) * 1.4, 0.4), frame * at(0, 3.1, -8.75), brew, true)
	end
	-- Holzfeuer
	group(v, "Fire")
	for index = 0, 9 do
		local frame = rot(0, index * 36 + 18, 0) * at(0, 0.5, -8)
		drum(v, frame * rot(90, 0, 0) * rot(0, 0, index % 2 * 20 - 10), 0.55, 3.6, if index % 2 == 0 then rgb(122, 78, 48) else rgb(98, 62, 40))
		if index ~= 0 and index ~= 9 then
			local p = (rot(0, index * 36, 0) * at(0, 0.5, -8.4)).Position
			K.Flame(v, p.X, p.Y, p.Z, 1.5, rgb(255, 90, 20), rgb(255, 230, 90))
		end
	end
	dock(v, -8.6, rgb(108, 74, 96), rgb(88, 60, 82))
	-- Kochlöffel und Hexenhut
	group(v, "Spoon")
	beam(v, vec(4.6, 3.4, 2), vec(9, 11, 5), 0.8, rgb(190, 134, 80))
	K.Ball(v, 9.1, 11.2, 5.1, 1.5, 1.5, 1.5, rgb(206, 150, 92))
	group(v, "Hat")
	local purple = rgb(116, 52, 178)
	v:Put(0.6, 9, 0.6, -7.6, 4.5, 8.4, rgb(110, 72, 48))
	drum(v, at(-7.6, 9, 8.4) * rot(0, 0, 8), 3.2, 0.5, purple)
	for step = 0, 6 do
		local t = step / 6
		drum(v, at(-7.6 + t * t * 1.7, 9.5 + step * 0.85, 8.4) * rot(0, 0, 8 - step * 5), 1.9 * (1 - t * 0.82), 0.95, if step == 0 then rgb(255, 200, 50) else shade(purple, step * 0.03))
	end
	-- Giftpilze und Tränke
	group(v, "Things")
	for index, spot in { { 8.8, -3.2, 1 }, { 9.8, -1.2, 0.7 }, { -9.6, -3.4, 0.9 } } do
		v:Put(0.7 * spot[3], 1.6 * spot[3], 0.7 * spot[3], spot[1], 0.8 * spot[3], spot[2], rgb(240, 230, 214))
		K.Dome(v, at(spot[1], 1.4 * spot[3], spot[2]), 1.5 * spot[3], 1.1 * spot[3], if index % 2 == 0 then rgb(170, 70, 230) else rgb(230, 60, 80))
	end
	for index, x in { 5.6, 7.4 } do
		local color = ({ rgb(255, 70, 170), rgb(60, 220, 255) })[index]
		K.Ball(v, x, 0.8, 9, 1.5, 1.5, 1.5, color, true)
		v:Put(0.5, 1, 0.5, x, 1.8, 9, rgb(214, 232, 240))
		v:Put(0.6, 0.4, 0.6, x, 2.4, 9, rgb(160, 104, 60))
	end
end

------------------------------------------------------------------- 15: Vulkankrater

function Shapes.Volcano(v, pond)
	pond.Y, pond.Radius = 2.2, 8.8
	local rock, lava, hot = rgb(70, 56, 64), pond.Water, rgb(255, 206, 60)
	disc(v, pond, 7, true)
	group(v, "Ripples") -- erkaltete Schollen
	for index = 1, 12 do
		local angle, far = index * 2.4, 6 * math.sqrt(noise(index, 4))
		v:Put(1 + noise(index, 1) * 1.4, 0.16, 0.8 + noise(index, 2), math.cos(angle) * far, pond.Y + 0.08, math.sin(angle) * far, if index % 3 == 0 then rock else hot, index % 3 ~= 0, 0, index * 40, 0)
	end
	group(v, "Rim")
	ring(20, 7.9, 0, function(frame, index)
		local tall = 2.5 + noise(index, 1) * 1.3
		if index == 0 or index == 1 or index == 19 then
			tall = 2.6
		end
		v:Box(vec(2.7, tall, 1.9), frame * at(0, tall / 2, 0) * rot(8, 0, 0), shade(rock, noise(index, 2) * 0.14))
		v:Box(vec(2.9, tall * 0.6, 1.9), frame * at(0, tall * 0.3, -1.1) * rot(18, 0, 0), shade(rock, -0.12))
		if index % 3 == 1 then
			v:Box(vec(0.5, tall * 0.9, 0.4), frame * at(0.3, tall * 0.42, -1.4) * rot(22, 0, 12), lava, true)
		end
	end)
	-- Vulkankegel dahinter mit Lavafall
	group(v, "Peak")
	for layer = 0, 8 do
		local radius = 6.2 - layer * 0.5
		drum(v, at(0, 0.7 + layer * 1.25, 8.2 + layer * 0.12) * rot(0, layer * 13, 0), radius * 0.86, 1.3, shade(rock, noise(layer, 3) * 0.16))
	end
	drum(v, at(0, 11.9, 9.1), 1.6, 0.5, lava, true)
	for index = 0, 8 do
		local y = 11.4 - index * 1.1
		v:Put(1.8 + index % 2 * 0.5, 1.2, 0.5, (index % 3 - 1) * 0.25, y, 6.6 - index * 0.42, if index % 2 == 0 then lava else hot, true, -21, 0, 0)
	end
	for _, side in { -1, 1 } do
		for index = 0, 5 do
			v:Put(0.6, 1.4, 0.5, side * (1.6 + index * 0.62), 9.6 - index * 1.35, 6.2 - index * 0.35, lava, true, -20, 0, side * 24)
		end
	end
	v:Group("Smoke", at(0, 13, 9), 0.06)
	for index = 1, 6 do
		local s = 1.6 + index * 0.3
		K.Ball(v, math.cos(index * 2) * index * 0.3, 11.8 + index * 0.7, 9 + math.sin(index * 2) * index * 0.3, s, s * 0.8, s, shade(rgb(96, 86, 100), index * 0.05))
	end
	-- Obsidianzacken
	group(v, "Spikes")
	for index, spot in { { -9.4, -3, 3.4 }, { -9, 3.6, 4.6 }, { 9.2, 3, 5 }, { 9.6, -1.6, 2.8 }, { -7.4, 7.4, 3.6 } } do
		v:Spike(at(spot[1], 0, spot[2]) * rot(index * 5 - 14, 0, -math.sign(spot[1]) * -9), spot[3], 1.7, rgb(48, 34, 58), rgb(255, 120, 40), true)
	end
	dock(v, -9.4, rgb(84, 68, 78), rgb(66, 52, 62), rgb(46, 36, 46))
end

------------------------------------------------------------------- 16: Götterbrunnen

function Shapes.Marble(v, pond)
	pond.Y, pond.Radius = 1.9, 10.3
	local marble, vein, gold = rgb(244, 244, 250), rgb(214, 218, 232), rgb(255, 200, 70)
	group(v, "Rim") -- quadratisches Becken mit Stufen
	for step = 0, 1 do
		v:Put(21 - step * 2, 0.5, 21 - step * 2, 0, 0.25 + step * 0.5, 0, if step == 0 then vein else marble)
	end
	for _, side in { -1, 1 } do
		v:Put(17.4, 1.7, 1.4, 0, 1.8, side * 8, marble)
		v:Put(1.4, 1.7, 17.4, side * 8, 1.8, 0, marble)
		v:Put(17.8, 0.36, 1.8, 0, 2.6, side * 8, gold)
		v:Put(1.8, 0.36, 17.8, side * 8, 2.6, 0, gold)
	end
	for index = -3, 3 do -- Mäandermuster
		v:Put(1.2, 0.8, 0.2, index * 2.3, 1.7, -8.74, rgb(70, 130, 220))
		v:Put(0.6, 0.3, 0.26, index * 2.3 + 0.2, 1.75, -8.76, marble)
	end
	group(v, "Water")
	v:Put(15, 0.9, 15, 0, pond.Y - 0.45, 0, pond.Water)
	v:Put(10, 0.92, 10, 0, pond.Y - 0.42, 0, shade(pond.Water, -0.1))
	water(v, pond, 6.4, 4)
	-- Säulenhalle
	group(v, "Columns")
	for _, x in { -8.4, -3, 3, 8.4 } do
		v:Put(2, 0.6, 2, x, 1.3, 9.4, marble)
		for index = 0, 5 do
			drum(v, at(x, 2.2 + index * 1.3, 9.4) * rot(0, index % 2 * 22, 0), 0.75, 1.28, if index % 2 == 0 then marble else vein)
		end
		v:Put(2, 0.7, 2, x, 9.6, 9.4, gold)
	end
	v:Put(19.6, 1.1, 2.4, 0, 10.5, 9.4, marble)
	v:Put(20, 0.4, 2.7, 0, 11.2, 9.4, gold)
	for step = 0, 4 do
		v:Put(18 - step * 3.7, 0.62, 2.1, 0, 11.7 + step * 0.6, 9.4, if step % 2 == 0 then marble else vein)
	end
	drum(v, at(0, 12.4, 8.2) * rot(90, 0, 0), 0.9, 0.4, gold)
	-- goldener Dreizack im Wasser
	group(v, "Trident")
	drum(v, at(0, pond.Y + 0.4, 5), 1.9, 1.4, marble)
	drum(v, at(0, pond.Y + 1.2, 5), 1.4, 0.5, gold)
	v:Put(0.6, 5.6, 0.6, 0, pond.Y + 3.8, 5, gold)
	v:Put(3.4, 0.6, 0.6, 0, pond.Y + 5.4, 5, gold)
	for _, x in { -1.5, 0, 1.5 } do
		v:Spike(at(x, pond.Y + 5.4, 5), if x == 0 then 3 else 2.3, 0.7, gold, WHITE, true)
	end
	-- vier Delfine speien Wasser
	group(v, "Dolphins")
	for _, x in { -6.4, 6.4 } do
		local side = math.sign(x)
		K.Tube(v, { vec(x, pond.Y - 0.4, 4.8), vec(x + side * 0.6, pond.Y + 3.2, 4.8), vec(x - side * 1.6, pond.Y + 3, 4.2) }, 7, function(t)
			return 0.8 + math.sin(t * math.pi) * 0.6
		end, function(index)
			return shade(gold, index % 2 * 0.12)
		end)
		v:Put(0.3, 1.2, 1, x + side * 0.9, pond.Y + 2.6, 4.8, gold, false, 0, 0, side * -30)
		K.Tube(v, { vec(x - side * 1.9, pond.Y + 2.8, 4.1), vec(x - side * 3.4, pond.Y + 3.8, 3), vec(x - side * 3.8, pond.Y, 1.8) }, 7, function()
			return 0.36
		end, function(index)
			return shade(pond.Water, 0.3 + index % 2 * 0.3)
		end, true)
	end
	dock(v, -10.6, marble, vein)
	do -- Feuerschale
		local x = -9.4
		v:Put(1.2, 2.4, 1.2, x, 1.8, -8.8, marble)
		drum(v, at(x, 3.2, -8.8), 1.3, 0.6, gold)
		K.Flame(v, x, 3.8, -8.8, 1.5, rgb(255, 130, 30), rgb(255, 240, 130))
	end
end

------------------------------------------------------------------- 17: Kristallgrotte

function Shapes.Geode(v, pond)
	pond.Y, pond.Radius = 1.2, 8.2
	local rock = rgb(104, 96, 122)
	disc(v, pond, 7.3, true)
	water(v, pond, 6, 3, true)
	group(v, "Rim")
	ring(22, 7.9, 0, function(frame, index)
		local tall = 1.5 + noise(index, 1) * 0.9
		v:Box(vec(2.5, tall, 1.8), frame * at(0, tall / 2, 0) * rot(0, noise(index, 2) * 30 - 15, 0), shade(rock, noise(index, 3) * 0.2 - 0.1))
		v:Box(vec(1.5, 0.5, 0.7), frame * at(0, tall, 0.8), rgb(196, 140, 255), index % 2 == 0)
	end)
	-- aufgebrochene Druse als Rückwand
	group(v, "Grotto")
	for layer = 0, 7 do
		local lift = layer / 8
		local radius = 9 * math.sqrt(1 - lift * lift * 0.86)
		local count = 13
		for index = 0, count - 1 do
			local angle = 105 + index / (count - 1) * 150
			local reach = radius - layer * 0.25
			local frame = rot(0, angle, 0) * at(0, 0.8 + layer * 1.4, -reach)
			-- oben nach vorne überhängend und zackig
			if not (layer >= 6 and noise(index, layer) > 0.62) then
				v:Box(vec(reach * 2.5 / count * 1.12, 1.5, 1.8), frame * rot(-layer * 6, noise(index, layer) * 14 - 7, 0), shade(rock, noise(index, layer, 2) * 0.22 - 0.14))
			end
		end
	end
	group(v, "Lining")
	for index = 0, 25 do
		local angle = 112 + noise(index, 1) * 136
		local y = 1.6 + noise(index, 2) * 8
		local lift = y / 11.4
		local reach = 8 * math.sqrt(math.max(0.1, 1 - lift * lift * 0.86)) - 0.4
		local color = ({ rgb(150, 80, 255), rgb(210, 110, 255), rgb(90, 130, 255), rgb(255, 120, 220) })[index % 4 + 1]
		v:Spike(rot(0, angle, 0) * at(0, y, -reach) * rot(90, 0, 0) * rot(noise(index, 5) * 30 - 15, 0, noise(index, 6) * 30 - 15), 1.8 + noise(index, 7) * 1.8, 1.1, color, shade(color, 0.5), true)
	end
	-- grosser Kristall
	group(v, "Heart")
	for index, info in { { 0, 5.4, 8, 1.9, 0 }, { -2.6, 5, 5.4, 1.4, 18 }, { 2.6, 5.2, 6, 1.5, -16 }, { -4.6, 3.6, 3.6, 1.1, 30 }, { 4.8, 3.6, 3.8, 1.1, -28 } } do
		local color = ({ rgb(190, 90, 255), rgb(110, 120, 255), rgb(255, 110, 220), rgb(80, 200, 255), rgb(170, 90, 255) })[index]
		local frame = at(info[1], pond.Y - 0.3, info[2]) * rot(0, 0, info[5])
		v:Box(vec(info[4], info[3] * 0.72, info[4]), frame * at(0, info[3] * 0.36, 0) * rot(0, 45, 0), color)
		v:Box(vec(info[4] * 0.3, info[3] * 0.7, 0.1), frame * at(-info[4] * 0.3, info[3] * 0.36, -info[4] * 0.45), shade(color, 0.6), true)
		v:Spike(frame * at(0, info[3] * 0.7, 0), info[3] * 0.34, info[4], shade(color, 0.25), WHITE, true)
	end
	v:Group("Shards", at(0, 7, 2), 0.07)
	for index = 1, 6 do
		local frame = at(0, 6.4 + noise(index, 2) * 3.6, 2) * rot(0, index * 60, 0) * at(0, 0, -4.2)
		v:Spike(frame, 0.8, 0.5, rgb(214, 150, 255), WHITE, true)
		v:Spike(frame * rot(180, 0, 0), 0.8, 0.5, rgb(160, 110, 255), nil, true)
	end
	dock(v, -8.8, rgb(128, 118, 150), rgb(110, 100, 132))
	group(v, "Front")
	K.Crystals(v, { at(-6.6, 0, -8.4) * rot(0, 0, 12), at(-8.8, 0, -5.6) * rot(0, 0, 18), at(9.6, 0, -4.8) * rot(0, 0, -16) }, 2.2, rgb(170, 90, 255))
end

------------------------------------------------------------------- 18: Drachenquelle

function Shapes.Dragon(v, pond)
	pond.Y, pond.Radius = 1.4, 8.8
	local jade, deep, belly = rgb(44, 170, 124), rgb(24, 116, 92), rgb(255, 224, 150)
	disc(v, pond, 7, true)
	water(v, pond, 5.8, 4, true)
	-- der Leib liegt als Beckenrand um das Wasser: vom Schwanz vorne links einmal herum bis hinten
	group(v, "Rim")
	ring(22, 7.8, 0.6, function(frame, index)
		v:Box(vec(2.45, 1.2, 1.6), frame, shade(rgb(120, 132, 134), index % 3 * 0.08))
	end)
	local function spine(t: number): Vector3
		local angle = math.rad(200 - t * 400)
		local radius = 8.4 - math.max(0, t - 0.86) * 8
		return vec(-math.sin(angle) * radius, 1.7 + math.max(0, t - 0.8) * 26, -math.cos(angle) * radius)
	end
	group(v, "Body1")
	local count = 46
	for index = 0, count - 1 do
		if index == 24 then
			group(v, "Body2")
		end
		-- beginnt hinten rechts, läuft vorne vorbei und steigt hinten auf
		local t = 0.14 + index / count * 0.86
		local from, to = spine(t), spine(t + 1 / count)
		local thick = 0.7 + math.min(1, index / 14) * 1.4
		local front = (from + to) / 2
		if front.Z < -4 and math.abs(front.X) < 4 then
			thick *= 0.82
		end
		local frame = CFrame.lookAt(front, to)
		local long = (to - from).Magnitude * 1.3
		local tone = if index % 2 == 0 then jade else shade(jade, 0.12)
		v:Box(vec(thick, thick * 0.7, long), frame, tone)
		v:Box(vec(thick * 0.7, thick, long), frame, shade(tone, -0.08))
		v:Box(vec(thick * 1.04, thick * 0.26, long * 0.7), frame * at(0, -thick * 0.2, 0), belly)
		if index % 2 == 1 then
			v:Spike(frame * at(0, thick * 0.42, 0) * rot(30, 0, 0), thick * 0.62, thick * 0.4, GOLD, WHITE, false)
		end
	end
	for index = 0, 4 do -- Schwanzquaste
		v:Spike(at(spine(0.14)) * rot(-60 + index * 12, 60 + index * 16, 0), 2, 0.7, rgb(255, 120, 50), GOLD, true)
	end
	-- Kopf schaut von hinten über das Wasser
	group(v, "Head")
	local top = spine(1) + vec(0, 0.4, 0)
	local head = at(0, top.Y + 0.2, 5.2) * rot(-8, 0, 0)
	K.Tube(v, { top, vec(top.X * 0.4, top.Y + 1.6, 7.4), vec(0, top.Y + 0.4, 5.8) }, 5, function()
		return 2.1
	end, function(index)
		return if index % 2 == 0 then jade else shade(jade, 0.12)
	end)
	v:Box(vec(3.8, 2.6, 3.4), head, jade)
	v:Box(vec(3.2, 3.1, 3), head, shade(jade, 0.1))
	v:Box(vec(2.7, 1.2, 3), head * at(0, -0.1, -2.6), jade)
	v:Box(vec(2.3, 0.7, 2.8), head * at(0, -1.4, -2.2) * rot(-14, 0, 0), belly)
	for _, side in { -1, 1 } do
		v:Box(vec(0.7, 0.6, 0.8), head * at(side * 0.7, 0.6, -3.8), deep)
		v:Box(vec(0.3, 0.9, 1.1), head * at(side * 1.9, 0.5, -0.9), rgb(255, 236, 90), true)
		v:Box(vec(0.34, 0.8, 0.3), head * at(side * 1.93, 0.5, -1), INK)
		v:Box(vec(0.8, 0.5, 2), head * at(side * 1.6, 1.25, -0.9) * rot(10, 0, side * -14), deep)
		for tooth = 0, 2 do
			v:Spike(head * at(side * 1.1, -0.6, -1.9 - tooth * 0.85) * rot(180, 0, 0), 0.7, 0.4, WHITE)
		end
		-- Geweih, Bart und Mähne
		local base = head * vec(side * 1.1, 1.4, 0.8)
		K.Horn(v, { base, base + vec(side * 0.8, 2, 1), base + vec(side * 2.2, 3.6, 0.8) }, 6, 0.62, 0.3, GOLD, shade(GOLD, 0.25), WHITE, true)
		K.Horn(v, { base + vec(side * 0.6, 1.5, 0.7), base + vec(side * 1.8, 2, 0) }, 3, 0.44, 0.24, GOLD, GOLD, WHITE, true)
		K.Tube(v, { head * vec(side * 1.2, 0.1, -3.8), head * vec(side * 3.4, 0.6, -4), head * vec(side * 4, -1.8, -3) }, 7, function(t)
			return 0.34 - t * 0.14
		end, function()
			return GOLD
		end)
		for tuft = 0, 4 do
			v:Spike(head * at(side * 1.8, 1 - tuft * 0.6, 1.2) * rot(60, side * -30, 0), 2.2, 0.8, rgb(255, 120, 50), GOLD, false)
		end
	end
	-- Wasserstrahl aus dem Maul
	group(v, "Jet")
	K.Tube(v, { head * vec(0, -0.9, -3.4), head * vec(0, -1.6, -5.6), vec(0, pond.Y, -1.2) }, 9, function(t)
		return 0.8 + t * 0.5
	end, function(index)
		return shade(pond.Water, 0.2 + index % 2 * 0.35)
	end, true)
	dock(v, -9.6, rgb(150, 160, 160), rgb(130, 142, 144))
	group(v, "Lanterns")
	lantern(v, -9.8, -8.6, 2.6, rgb(120, 40, 40), rgb(255, 190, 80))
end

------------------------------------------------------------------- 19: Regenbogenteich

function Shapes.Sky(v, pond)
	pond.Y, pond.Radius = 1.8, 8.4
	disc(v, pond, 7.2)
	water(v, pond, 6, 4)
	group(v, "Rim") -- Wolkenkranz
	ring(15, 8, 1.1, function(frame, index)
		local p = frame.Position
		local s = 3.2 + noise(index, 1) * 1.1
		local low = index == 0 or index == 1 or index == 14
		K.Ball(v, p.X, if low then 0.9 else 1.2, p.Z, s, if low then 2 else s * 0.78, s, shade(rgb(212, 228, 250), noise(index, 2) * 0.55))
	end)
	ring(11, 9.4, 0.6, function(frame, index)
		local p = frame.Position
		if p.Z > -7 then
			K.Ball(v, p.X, 0.7, p.Z, 2.4, 1.6, 2.4, shade(rgb(196, 216, 250), index % 2 * 0.4))
		end
	end, 16)
	-- Regenbogen
	group(v, "Rainbow")
	for band, color in { rgb(255, 80, 90), rgb(255, 160, 50), rgb(255, 226, 70), rgb(90, 222, 100), rgb(80, 180, 255), rgb(170, 100, 255) } do
		local radius = 9.6 - band * 0.72
		for index = 0, 17 do
			local angle = math.pi * (index + 0.5) / 18
			v:Box(vec(0.76, radius * math.pi / 18 * 1.12, 1), at(math.cos(angle) * radius, 1.6 + math.sin(angle) * radius * 1.16, 7.4) * rot(0, 0, math.deg(angle)), color, band % 2 == 1)
		end
	end
	for _, x in { -7.4, 7.4 } do
		cloud(v, x, 2.6, 7.2, 1.9, WHITE)
	end
	-- goldenes Tor auf der Wolke
	group(v, "Temple")
	cloud(v, 0, 2.6, 7.6, 1.9, WHITE)
	for _, x in { -1.5, 1.5 } do
		drum(v, at(x, 5, 7), 0.42, 3.4, WHITE)
		v:Put(1.1, 0.4, 1.1, x, 6.8, 7, GOLD)
	end
	v:Put(4.6, 0.6, 1.4, 0, 7.2, 7, GOLD)
	v:Spike(at(0, 7.4, 7), 1.4, 1, GOLD, WHITE, true)
	-- Wasserfall über die Wolke
	for index = 0, 5 do
		v:Put(2 - index % 2 * 0.4, 0.9, 0.5, 0, 4.4 - index * 0.5, 5.8 - index * 0.34, if index % 2 == 0 then pond.Water else WHITE, index % 2 == 1, -30, 0, 0)
	end
	v:Group("Stars", at(0, 7, 0), 0.05)
	for index = 1, 8 do
		local frame = at(0, 5 + noise(index, 1) * 5.4, 0) * rot(0, index * 45, 0) * at(0, 0, -6.4)
		v:Box(vec(1, 0.34, 0.3), frame, rgb(255, 226, 90), true)
		v:Box(vec(0.34, 1, 0.3), frame, rgb(255, 226, 90), true)
		v:Box(vec(0.56, 0.56, 0.34), frame * rot(0, 0, 45), rgb(255, 240, 160), true)
	end
	group(v, "Dock")
	for index = 0, 4 do
		v:Put(6, 0.3, 0.95, 0, 0.17, -12.2 + index * 0.95, ({ rgb(255, 120, 130), rgb(255, 190, 90), rgb(255, 236, 120), rgb(130, 230, 140), rgb(120, 200, 255) })[index + 1])
	end
end

------------------------------------------------------------------- 20: Sternenstrudel

function Shapes.Galaxy(v, pond)
	pond.Y, pond.Radius = 1.2, 8.8
	local dark, cyan, pink = rgb(26, 18, 62), rgb(70, 240, 255), rgb(255, 80, 210)
	-- sternförmiges Becken mit leuchtender Kante
	mask(v, pond, function(x, z)
		local angle = math.atan2(z, x)
		return math.sqrt(x * x + z * z) < 7.1 + math.cos(angle * 8) * 1.3
	end, function(x, z, index)
		return 1.8 + (x + z) % 2 * 0.3, if index % 3 == 0 then cyan elseif index % 3 == 1 then rgb(58, 42, 122) else rgb(44, 32, 98), index % 3 == 0
	end)
	drum(v, at(0, pond.Y + 0.02, 0), 7, 0.1, dark)
	-- drehender Strudel mit schwarzem Loch
	v:Group("Swirl", at(0, 0, 0), 0.12)
	for arm = 0, 2 do
		for index = 0, 15 do
			local far = 1.6 + index * 0.33
			local frame = rot(0, arm * 120 + index * 17, 0) * at(0, pond.Y + 0.1 + index % 2 * 0.02, -far)
			local color = pink:Lerp(rgb(110, 90, 255), index / 15)
			v:Box(vec(1.5, 0.14, 0.95 - index * 0.035), frame, if index < 5 then rgb(255, 226, 150):Lerp(pink, index / 5) else color, true)
		end
	end
	for index = 1, 18 do
		v:Box(Vector3.one * 0.24, rot(0, index * 137.5, 0) * at(0, pond.Y + 0.16, -2.4 - noise(index, 1) * 4), WHITE, true)
	end
	group(v, "Hole")
	drum(v, at(0, pond.Y + 0.14, 0), 1.5, 0.2, rgb(8, 4, 18))
	-- schwebende Asteroiden
	v:Group("Rocks", at(0, 0, 0), -0.03)
	ring(12, 9.6, 0, function(frame, index)
		local s = 0.8 + noise(index, 1) * 1
		local spot = frame * at(0, 1.6 + noise(index, 2) * 2.4, 0) * rot(index * 30, index * 50, 0)
		v:Box(vec(s, s * 0.8, s * 0.9), spot, rgb(108, 96, 150))
		v:Box(vec(s * 0.8, s, s * 0.7), spot, rgb(134, 120, 180))
		if index % 3 == 0 then
			v:Box(Vector3.one * s * 0.5, spot * at(0, s * 0.4, 0), cyan, true)
		end
	end)
	-- Ringplanet
	group(v, "Planet")
	for layer = -4, 4 do -- Kugel aus Scheiben, gestreift wie ein Gasplanet
		local color = ({ rgb(255, 140, 80), rgb(255, 196, 120), rgb(232, 96, 74) })[layer % 3 + 1]
		drum(v, at(-4.8, 9, 7) * rot(-24, 0, 22) * at(0, layer * 0.58, 0), 2.7 * math.sqrt(1 - (layer / 4.9) ^ 2), 0.59, color)
	end
	v:Group("PlanetRing", at(-4.8, 9, 7) * rot(-24, 0, 22), 0.08)
	for index = 0, 27 do
		local frame = at(-4.8, 9, 7) * rot(-24, 0, 22) * rot(0, index * 360 / 28, 0)
		v:Box(vec(1, 0.16, 0.8), frame * at(0, 0, -3.8), if index % 2 == 0 then rgb(120, 230, 255) else rgb(180, 160, 255), index % 2 == 0)
		v:Box(vec(1.1, 0.12, 0.4), frame * at(0, 0, -4.5), rgb(255, 180, 240))
	end
	-- Rakete
	group(v, "Rocket")
	local rocket = at(6, 0, 7)
	for index = 0, 5 do
		drum(v, rocket * at(0, 3 + index * 1.1, 0), 1.5 + math.sin((index + 1) / 7 * math.pi) * 0.5, 1.12, if index == 4 then rgb(240, 60, 90) else WHITE)
	end
	cone(v, rocket * at(0, 9, 0), 1.7, 3, 6, function()
		return rgb(240, 60, 90)
	end)
	v:Box(vec(1.7, 1.7, 0.4), rocket * at(0, 6.4, -1.9), rgb(90, 100, 140))
	v:Box(vec(1.2, 1.2, 0.5), rocket * at(0, 6.4, -1.95), cyan, true)
	for index = 0, 3 do
		v:Box(vec(0.4, 3, 1.8), rocket * rot(0, 45 + index * 90, 0) * at(0, 2.4, -2) * rot(18, 0, 0), rgb(240, 60, 90))
	end
	K.Flame(v, 6, 1, 7, 2, rgb(255, 230, 120), pink)
	dock(v, -9.8, rgb(66, 50, 138), rgb(50, 36, 112), cyan)
end

return Shapes
