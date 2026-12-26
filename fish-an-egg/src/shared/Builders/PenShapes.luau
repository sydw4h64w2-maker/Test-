--!strict
-- Das Aussehen jeder Gehege-Stufe, eine Funktion je Id aus Config/Pen.luau.
-- Ursprung ist die Mitte des Eingangs, +Z führt hinein. Der Boden liegt bei Y = 0.6.
-- Frei bleiben müssen: das Tor (X -6 bis 6, unter Y = 7), die Nester (Z 5 bis 11) und die Pet-Plätze.
local Config = require(script.Parent.Parent.Config)
local K = require(script.Parent.PetParts)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
type Level = typeof(Config.Pen[1])
export type Pen = {
	Size: number, -- Kantenlänge
	Half: number,
	Back: number, -- Z der Mitte des freien Streifens hinter den Pets
	Side: number, -- X der Mitte des freien Streifens neben den Pets
	Nests: { Vector3 },
	Slots: { Vector3 },
	SignY: number, -- Höhe des Namensschilds, setzt die Form
	Solid: (size: Vector3, at: CFrame) -> (), -- unsichtbares Hindernis
}
export type Shape = (v: S, pen: Pen) -> ()

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local rot, shade, noise = Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local WHITE, INK = K.White, K.Ink
local GAP = 7 -- halbe Breite des Tors

local Shapes: { [string]: Shape } = {}

------------------------------------------------------------------- Bausteine

-- Achteckige Säule oder Scheibe, Mitte bei `frame`
local function drum(v: S, frame: CFrame, radius: number, height: number, color: Color3, neon: boolean?)
	for turn = 0, 3 do
		v:Box(vec(radius * 2, height + turn * 0.006, radius * 0.83), frame * rot(0, turn * 45, 0), color, neon)
	end
end

-- Kegel aus gestapelten Achtecken, Fuss bei `frame`
local function cone(v: S, frame: CFrame, radius: number, height: number, steps: number, color: (index: number) -> Color3, neon: boolean?)
	for index = 0, steps - 1 do
		local h = height / steps
		drum(v, frame * at(0, h * (index + 0.5), 0), radius * (1 - index / steps) + 0.12, h * 1.02, color(index), neon)
	end
end

-- Schnur, Seil oder Balken zwischen zwei Punkten
local function beam(v: S, from: Vector3, to: Vector3, thick: number, color: Color3, neon: boolean?)
	v:Box(vec(thick, (to - from).Magnitude + thick * 0.5, thick), Sculpt.Along((from + to) / 2, to - from), color, neon)
end

-- durchhängendes Seil
local function rope(v: S, from: Vector3, to: Vector3, sag: number, count: number, each: (from: Vector3, to: Vector3, index: number) -> ())
	local last = from
	for index = 1, count do
		local t = index / count
		local spot = from:Lerp(to, t) - vec(0, math.sin(t * math.pi) * sag, 0)
		each(last, spot, index)
		last = spot
	end
end

-- Boden aus count x count Platten mit Rand
local function floor(v: S, pen: Pen, count: number, rim: Color3, color: (x: number, z: number) -> Color3)
	v:Group("Floor", at(0, 0, 0))
	v:Put(pen.Size + 0.8, 0.44, pen.Size + 0.8, 0, 0.22, pen.Size / 2, rim)
	local tile = pen.Size / count
	for x = 0, count - 1 do
		for z = 0, count - 1 do
			v:Put(tile - 0.06, 0.6, tile - 0.06, -pen.Half + tile * (x + 0.5), 0.3, tile * (z + 0.5), color(x, z))
		end
	end
end

-- Kleine flache Flecken auf dem Boden
local function specks(v: S, pen: Pen, count: number, size: number, color: (index: number) -> Color3)
	for index = 1, count do
		local s = size * (0.5 + noise(index, 3))
		v:Put(s, 0.08, s * (0.6 + noise(index, 9) * 0.6), (noise(index, 1) - 0.5) * (pen.Size - 5), 0.62 + index % 5 * 0.008, 2.5 + noise(index, 2) * (pen.Size - 5), color(index))
	end
end

-- Zaun rundum. post und panel bekommen einen Rahmen am Boden: X entlang des Zauns, +Z nach aussen
local function fence(v: S, pen: Pen, step: number, post: ((frame: CFrame, index: number) -> ())?, panel: (frame: CFrame, length: number, index: number) -> ())
	local e, z0, z1 = pen.Half - 0.7, 0.7, pen.Size - 0.7
	local corners = { vec(GAP + 1, 0.6, z0), vec(e, 0.6, z0), vec(e, 0.6, z1), vec(-e, 0.6, z1), vec(-e, 0.6, z0), vec(-GAP - 1, 0.6, z0) }
	local number = 0
	for run = 1, 5 do
		v:Group(({ "FenceFront", "FenceRight", "FenceBack", "FenceLeft", "FenceFront" })[run], if run < 5 then at(0, 0, 0) else nil)
		local from, to = corners[run], corners[run + 1]
		local along = (to - from).Unit
		local length = (to - from).Magnitude
		local count = math.max(1, math.round(length / step))
		for index = 0, count - 1 do
			number += 1
			if post and (run > 1 or index > 0) then
				post(CFrame.fromMatrix(from + along * length * index / count, -along, Vector3.yAxis), number)
			end
			panel(CFrame.fromMatrix(from + along * length * (index + 0.5) / count, -along, Vector3.yAxis), length / count, number)
		end
	end
end

-- Baut etwas an jedem Nest oder Pet-Platz, alles in der Gruppe "Places"
local function each(v: S, list: { Vector3 }, build: (frame: CFrame, index: number) -> ())
	v:Group("Places")
	if v.Current.Name ~= "Places" then
		v:Group("Places", at(0, 0, 0))
	end
	for index, spot in list do
		build(CFrame.new(spot), index)
	end
end

-- Rundes Nest: Ring aus Zweigen, Kristallen, Steinen ... um eine weiche Mitte
local function nest(v: S, frame: CFrame, count: number, size: Vector3, tilt: number, inner: Color3, color: (index: number) -> Color3, neon: boolean?)
	drum(v, frame * at(0, 0.1, 0), 1.6, 0.4, inner)
	for index = 0, count - 1 do
		v:Box(size, frame * rot(0, index * 360 / count, 0) * at(0, 0.25 + index % 2 * 0.1, -1.7) * rot(tilt, 0, (index % 3 - 1) * 9), color(index), neon)
	end
end

local function flower(v: S, x: number, z: number, height: number, color: Color3)
	v:Put(0.16, height, 0.16, x, 0.6 + height / 2, z, rgb(70, 160, 60))
	v:Put(0.72, 0.18, 0.28, x, 0.65 + height, z, color)
	v:Put(0.28, 0.2, 0.72, x, 0.65 + height, z, shade(color, 0.15))
	v:Put(0.26, 0.3, 0.26, x, 0.7 + height, z, rgb(255, 220, 70))
end

------------------------------------------------------------------- 1: Bauernhof

function Shapes.Farm(v, pen)
	local wood, dark, straw = rgb(176, 112, 52), rgb(128, 78, 38), rgb(240, 200, 90)
	floor(v, pen, 6, rgb(120, 78, 44), function(x, z)
		return if (x + z) % 2 == 0 then rgb(96, 190, 66) else rgb(112, 206, 78)
	end)
	specks(v, pen, 40, 1.1, function(index)
		return if index % 4 == 0 then rgb(150, 104, 60) else rgb(80, 168, 54)
	end)
	for index = 0, 8 do -- Trampelpfad
		v:Put(4.6 - index % 3 * 0.7, 0.1, 1.5, (index % 2 - 0.5) * 0.7, 0.66, 1.2 + index * 1.25, if index % 2 == 0 then rgb(176, 128, 78) else rgb(160, 112, 66), false, 0, index % 3 * 6 - 6)
	end
	-- Lattenzaun, von Hand genagelt und leicht schief
	fence(v, pen, 5, function(frame, index)
		v:Box(vec(0.9, 3.4 + index % 3 * 0.3, 0.9), frame * at(0, 1.7, 0) * rot(index % 3 * 3 - 3, 0, index % 2 * 5 - 2.5), dark)
		v:Box(vec(1.05, 0.3, 1.05), frame * at(0, 3.5 + index % 3 * 0.2, 0) * rot(8, 12, 0), wood)
	end, function(frame, length, index)
		for rail = 0, 1 do
			v:Box(vec(length + 0.5, 0.55, 0.4), frame * at(0, 1.1 + rail * 1.4, 0.35 + rail * 0.05) * rot(0, 0, ((index + rail) % 3 - 1) * 2.6), if (index + rail) % 2 == 0 then wood else shade(wood, 0.12))
		end
		if index % 4 == 0 then
			v:Box(vec(length * 0.95, 0.42, 0.3), frame * at(0, 1.8, 0.6) * rot(0, 0, 24), dark)
		end
		if index % 3 == 1 then
			for blade = -1, 1 do
				v:Spike(frame * at(blade * 0.5, 0, 0.9) * rot(0, 0, blade * -16), 1.2, 0.28, rgb(84, 176, 58), rgb(150, 220, 90))
			end
		end
	end)
	-- Tor aus Baumstämmen mit Laterne und Hufeisen
	pen.SignY = 9.6
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		drum(v, at(side * GAP, 6.4, 0.7), 0.85, 12.6, wood)
		for ring = 0, 2 do
			drum(v, at(side * GAP, 2.2 + ring * 3.8, 0.7), 1.0, 0.5, dark)
		end
		drum(v, at(side * GAP, 12.8, 0.7), 0.6, 0.4, rgb(232, 190, 130))
		beam(v, vec(side * GAP, 8.6, 0.7), vec(side * 4.2, 12.1, 0.7), 0.6, dark)
		for index = 0, 6 do
			v:Put(0.34, 0.34, 0.24, side * GAP + math.cos(math.rad(index * 36 - 18)) * 0.6, 5.2 + math.sin(math.rad(index * 36 - 18)) * 0.6, -0.3, rgb(150, 160, 178))
		end
	end
	v:Put(17.4, 1.1, 1.1, 0, 12.2, 0.7, wood, false, 0, 0, 1.5)
	v:Put(15, 0.6, 0.9, 0, 7.3, 0.7, dark)
	v:Put(0.12, 0.9, 0.12, 7.9, 11.4, 0.7, INK)
	v:Put(0.9, 1.1, 0.9, 7.9, 10.4, 0.7, rgb(255, 214, 90), true)
	v:Put(1.1, 0.2, 1.1, 7.9, 11.0, 0.7, INK)
	v:Put(1.1, 0.2, 1.1, 7.9, 9.8, 0.7, INK)
	each(v, pen.Nests, function(frame)
		nest(v, frame, 11, vec(1.25, 0.3, 0.42), 0, rgb(250, 222, 130), function(index)
			return if index % 2 == 0 then straw else rgb(196, 150, 62)
		end)
	end)
	each(v, pen.Slots, function(frame)
		v:Box(vec(5, 0.14, 5), frame * at(0, 0.03, 0), rgb(176, 128, 78))
		v:Box(vec(4.3, 0.2, 4.3), frame * at(0, 0.04, 0), rgb(206, 158, 100))
	end)
	v:Group("Decor", at(0, 0, 0))
	-- Scheune
	local z = pen.Back + 0.6
	v:Put(11, 6, 5.4, 0, 3.6, z, rgb(200, 52, 46))
	for index = 0, 4 do
		v:Put(0.24, 6, 5.5, -4.4 + index * 2.2, 3.6, z, rgb(170, 40, 38))
	end
	for index = 0, 4 do
		v:Put(9.6 - index * 2.2, 1.0, 5.4, 0, 7.0 + index * 0.9, z, rgb(200, 52, 46))
	end
	v:Mirror(function()
		v:Put(7.6, 0.5, 6.6, 3.0, 9.0, z, rgb(112, 72, 48), false, 0, 0, -40)
		v:Put(7.7, 0.3, 0.3, 3.0, 8.9, z - 3.3, WHITE, false, 0, 0, -40)
		v:Put(0.35, 6, 0.35, 5.4, 3.6, z - 2.8, WHITE)
	end)
	v:Put(5, 4.8, 0.3, 0, 3, z - 2.75, rgb(150, 34, 34))
	for _, angle in { -44, 44 } do
		v:Put(6.6, 0.34, 0.3, 0, 3, z - 2.92 - angle * 0.0005, WHITE, false, 0, 0, angle)
	end
	v:Put(5.4, 0.34, 0.34, 0, 5.5, z - 2.9, WHITE)
	v:Put(5.4, 0.34, 0.34, 0, 0.8, z - 2.9, WHITE)
	v:Put(1.9, 1.7, 0.3, 0, 8, z - 2.75, rgb(70, 40, 30))
	v:Put(1.5, 0.7, 0.8, 0, 7.4, z - 2.9, straw)
	pen.Solid(vec(11, 9, 5.4), at(0, 4.5, z))
	-- Strohballen
	for index, spot in { vec(13, 1.6, 21), vec(13.3, 1.6, 24.6), vec(13.1, 3.6, 22.8) } do
		v:Box(vec(3, 2, 3.2), CFrame.new(spot) * rot(0, index * 7 - 12, 0), straw)
		v:Box(vec(3.08, 2.06, 0.26), CFrame.new(spot) * rot(0, index * 7 - 12, 0) * at(0, 0, 0.8), rgb(196, 110, 60))
		v:Box(vec(3.08, 2.06, 0.26), CFrame.new(spot) * rot(0, index * 7 - 12, 0) * at(0, 0, -0.8), rgb(196, 110, 60))
	end
	pen.Solid(vec(3.4, 4, 7), at(13.1, 2.6, 22.8))
	-- Vogelscheuche
	local s = vec(-13, 0.6, 22)
	v:Put(0.4, 6, 0.4, s.X, s.Y + 3, s.Z, dark)
	v:Put(5.4, 0.4, 0.4, s.X, s.Y + 4.2, s.Z, dark)
	v:Put(2, 2.4, 1.1, s.X, s.Y + 3.6, s.Z, rgb(60, 110, 200))
	for side = -1, 1, 2 do
		v:Put(1.5, 0.95, 0.95, s.X + side * 1.6, s.Y + 4.2, s.Z, rgb(210, 60, 60))
		v:Put(0.7, 0.7, 0.7, s.X + side * 2.6, s.Y + 4.2, s.Z, straw, false, 20, 0, 30)
	end
	v:Put(1.7, 1.6, 1.6, s.X, s.Y + 6, s.Z, rgb(255, 150, 50))
	v:Put(0.35, 0.4, 0.1, s.X - 0.4, s.Y + 6.2, s.Z - 0.82, INK)
	v:Put(0.35, 0.4, 0.1, s.X + 0.4, s.Y + 6.2, s.Z - 0.82, INK)
	v:Put(0.9, 0.2, 0.1, s.X, s.Y + 5.6, s.Z - 0.82, INK)
	v:Put(2.8, 0.25, 2.8, s.X, s.Y + 6.85, s.Z, rgb(196, 150, 62))
	v:Put(1.5, 1, 1.5, s.X, s.Y + 7.4, s.Z, rgb(220, 176, 84), false, 0, 0, 8)
	pen.Solid(vec(1.6, 7, 1.6), CFrame.new(s + vec(0, 3.5, 0)))
	for index = 0, 5 do -- Kürbisbeet
		local x, pz = -14.4 + index % 3 * 1.7, 27 + index // 3 * 1.9
		K.Ball(v, x, 1.1, pz, 1.3, 1.0, 1.3, if index % 2 == 0 then rgb(255, 146, 40) else rgb(240, 120, 30))
		v:Put(0.22, 0.4, 0.22, x, 1.75, pz, rgb(70, 140, 50))
	end
end

------------------------------------------------------------------- 2: Blumengarten

function Shapes.Garden(v, pen)
	local white, leaf = rgb(248, 248, 252), rgb(76, 178, 82)
	local blooms = { rgb(255, 96, 140), rgb(255, 170, 60), rgb(180, 110, 255), rgb(255, 235, 110), rgb(110, 180, 255) }
	floor(v, pen, 7, rgb(214, 170, 140), function(x, z)
		return if (x + z) % 2 == 0 then rgb(134, 220, 112) else rgb(150, 230, 126)
	end)
	for index = 0, 9 do -- Trittsteine in S-Form
		drum(v, at(math.sin(index * 0.8) * 1.8, 0.62, 1.4 + index * 1.35), 0.95, 0.12, if index % 2 == 0 then rgb(236, 226, 220) else rgb(222, 206, 204))
	end
	fence(v, pen, 4.2, function(frame)
		v:Box(vec(0.6, 3.5, 0.6), frame * at(0, 1.75, 0), white)
		K.Ball(v, frame.Position.X, 4.3, frame.Position.Z, 0.95, 0.95, 0.95, rgb(255, 170, 200))
	end, function(frame, length, index)
		v:Box(vec(length, 0.34, 0.24), frame * at(0, 0.9, 0), white)
		v:Box(vec(length, 0.34, 0.24), frame * at(0, 2.2, 0), white)
		for picket = 0, 3 do
			local x = (picket - 1.5) * length / 4.4
			v:Box(vec(0.56, 2.7, 0.2), frame * at(x, 1.4, 0.2), white)
			v:Box(vec(0.4, 0.4, 0.19), frame * at(x, 2.75, 0.2) * rot(0, 0, 45), white)
		end
		-- Hecke mit Blüten dahinter
		v:Box(vec(length * 0.86, 1.5, 0.9), frame * at(0, 0.75, -0.75), if index % 2 == 0 then leaf else shade(leaf, -0.1))
		v:Box(vec(length * 0.6, 0.5, 0.7), frame * at(0.2, 1.65, -0.75), shade(leaf, 0.12))
		for bloom = 0, 2 do
			v:Box(Vector3.one * 0.5, frame * at((bloom - 1) * length * 0.27, 1.2 + (bloom + index) % 2 * 0.6, -1.15) * rot(45, 0, 45), blooms[(index + bloom) % 5 + 1])
		end
	end)
	-- Rosenbogen
	pen.SignY = 9.4
	v:Group("Gate", at(0, 0, 0))
	for depth = 0, 1 do
		local z = 0.1 + depth * 1.6
		v:Two(0.5, 9.5, 0.5, GAP, 5.3, z, white)
		v:Path({ vec(GAP, 10, z), vec(GAP, 15.5, z), vec(-GAP, 15.5, z), vec(-GAP, 10, z) }, 12, function(frame, _, _, length)
			v:Box(vec(0.5, length * 1.15, 0.5), frame, white)
		end)
	end
	for index = 0, 5 do
		v:Two(0.36, 0.3, 1.6, GAP, 1.8 + index * 1.6, 0.9, white)
	end
	local function roses(points: { Vector3 }, count: number, offset: number)
		v:Path(points, count, function(frame, _, index, length)
			local spin = frame * rot(0, index * 50, 0)
			v:Box(vec(1.3, length * 1.15, 1.1), spin, if index % 2 == 0 then leaf else shade(leaf, -0.14))
			if (index + offset) % 2 == 0 then
				local tone = if index % 4 < 2 then rgb(236, 50, 90) else rgb(255, 130, 175)
				local side = if index % 3 == 0 then 0.75 else -0.75
				v:Box(vec(0.95, 0.95, 0.95), CFrame.new(frame.Position + vec(0, 0.3, side)) * rot(45, 20, 45), tone)
				v:Box(vec(0.5, 0.5, 1.2), CFrame.new(frame.Position + vec(0, 0.3, side)) * rot(20, 0, 0), shade(tone, 0.25))
			end
		end)
	end
	for side = -1, 1, 2 do
		roses({ vec(side * (GAP + 0.4), 0.8, 0.9), vec(side * (GAP + 0.6), 10.2, 0.9) }, 9, 0)
	end
	roses({ vec(GAP + 0.3, 10.2, 0.9), vec(GAP + 0.3, 16.1, 0.9), vec(-GAP - 0.3, 16.1, 0.9), vec(-GAP - 0.3, 10.2, 0.9) }, 15, 1)
	each(v, pen.Nests, function(frame)
		nest(v, frame, 10, vec(1.0, 0.5, 0.6), 24, rgb(255, 238, 200), function(index)
			return blooms[index % 5 + 1]
		end)
	end)
	each(v, pen.Slots, function(frame)
		drum(v, frame * at(0, 0.02, 0), 2.7, 0.16, rgb(236, 226, 220))
		drum(v, frame * at(0, 0.05, 0), 2.2, 0.18, rgb(255, 200, 220))
	end)
	v:Group("Decor", at(0, 0, 0))
	-- Springbrunnen
	local z = pen.Back
	drum(v, at(0, 1.1, z), 3.6, 1.2, rgb(236, 226, 220))
	drum(v, at(0, 1.4, z), 3.1, 0.7, rgb(90, 190, 250))
	drum(v, at(0, 2.6, z), 0.6, 3, white)
	drum(v, at(0, 4.1, z), 1.9, 0.5, rgb(236, 226, 220))
	drum(v, at(0, 4.2, z), 1.6, 0.5, rgb(130, 215, 255))
	drum(v, at(0, 5.2, z), 0.35, 1.8, white)
	K.Ball(v, 0, 6.4, z, 1.1, 1.1, 1.1, rgb(255, 170, 200))
	for index = 0, 7 do
		local turn = at(0, 0, z) * rot(0, index * 45, 0)
		v:Box(vec(0.3, 2.6, 0.24), turn * at(0, 2.9, -1.9) * rot(8, 0, 0), rgb(190, 238, 255), true)
	end
	pen.Solid(vec(6.6, 3, 6.6), at(0, 1.6, z))
	v:Mirror(function() -- Beete und Kugelbäume
		for index = 0, 8 do
			flower(v, pen.Side - 0.8 + index % 2 * 1.6, 15 + index * 1.45, 1 + index % 3 * 0.4, blooms[index % 5 + 1])
		end
		v:Put(3.4, 0.3, 14, pen.Side, 0.6, 20.8, rgb(126, 82, 54))
		v:Put(0.7, 3.4, 0.7, 10.5, 2.3, z + 0.6, rgb(150, 100, 64))
		K.Ball(v, 10.5, 5.4, z + 0.6, 4, 4, 4, leaf)
		for index = 0, 6 do
			local a = index * 0.9
			v:Put(0.7, 0.7, 0.7, 10.5 + math.cos(a) * 1.7, 5.4 + math.sin(index * 2.1) * 1.3, z + 0.6 + math.sin(a) * 1.7, blooms[index % 5 + 1], false, 45, 0, 45)
		end
	end)
	for side = -1, 1, 2 do
		pen.Solid(vec(3, 6, 3), at(side * 10.5, 3.6, z + 0.6))
	end
	v:Group("OrbitButterflies", at(0, 5.6, z), 0.06)
	for index = 0, 4 do
		local frame = at(0, 5.6 + index % 3 * 0.9, z) * rot(0, index * 72, 0) * at(0, 0, -5 - index % 2 * 1.5)
		v:Box(vec(0.14, 0.14, 0.8), frame, INK)
		for side = -1, 1, 2 do
			v:Box(vec(0.8, 0.09, 0.6), frame * at(side * 0.42, 0.18, -0.1) * rot(0, 0, side * 28), blooms[index + 1])
			v:Box(vec(0.55, 0.09, 0.45), frame * at(side * 0.34, 0.14, 0.38) * rot(0, side * 20, side * 28), shade(blooms[index + 1], 0.35))
		end
	end
end

------------------------------------------------------------------- 3: Piratenbucht

function Shapes.Pirate(v, pen)
	local plank, dark, sand, hemp = rgb(158, 104, 62), rgb(96, 60, 38), rgb(246, 218, 146), rgb(224, 190, 130)
	floor(v, pen, 6, dark, function(x, z)
		return if (x + z) % 2 == 0 then sand else shade(sand, -0.06)
	end)
	specks(v, pen, 34, 1.3, function(index)
		return if index % 3 == 0 then rgb(255, 238, 190) else rgb(226, 190, 116)
	end)
	for index = 0, 10 do -- Steg
		v:Put(7 + index % 3 * 0.5, 0.22, 1.05, (index % 2 - 0.5) * 0.3, 0.66, 0.8 + index * 1.2, if index % 2 == 0 then plank else shade(plank, -0.12))
	end
	local function barrel(x: number, y: number, z: number)
		drum(v, at(x, y + 1.2, z), 1.05, 2.4, plank)
		drum(v, at(x, y + 1.2, z), 1.22, 1.1, shade(plank, 0.1))
		drum(v, at(x, y + 0.5, z), 1.18, 0.24, rgb(90, 96, 110))
		drum(v, at(x, y + 1.95, z), 1.18, 0.24, rgb(90, 96, 110))
	end
	fence(v, pen, 5.4, function(frame, index)
		drum(v, frame * at(0, 1.9, 0), 0.6, 3.8 + index % 2 * 0.6, dark)
		drum(v, frame * at(0, 2.9, 0), 0.76, 0.5, hemp)
		if index % 3 == 0 then
			v:Box(vec(0.9, 0.5, 0.9), frame * at(0, 4.4, 0), rgb(235, 235, 240)) -- Möwe
			v:Box(vec(0.5, 0.5, 0.6), frame * at(0.4, 4.8, 0), WHITE)
			v:Box(vec(0.4, 0.16, 0.2), frame * at(0.8, 4.75, 0), rgb(255, 170, 40))
			v:Box(vec(0.8, 0.2, 1.05), frame * at(-0.25, 4.55, 0), rgb(150, 160, 178))
		end
	end, function(frame, length, index)
		for line = 0, 1 do
			local y = 3.1 - line * 1.5
			rope(v, (frame * at(-length / 2, y, 0)).Position, (frame * at(length / 2, y, 0)).Position, 0.7, 5, function(from, to)
				beam(v, from, to, 0.34, if line == 0 then hemp else shade(hemp, -0.12))
			end)
		end
		if index % 4 == 1 then -- Rettungsring
			for part = 0, 7 do
				v:Box(vec(0.85, 0.45, 0.4), frame * at(0, 1.7, 0.45) * rot(0, 0, part * 45) * at(0, 0.95, 0), if part % 2 == 0 then rgb(230, 60, 60) else WHITE)
			end
		end
	end)
	-- Zwei Masten mit Segel und Totenkopf-Flagge
	pen.SignY = 9.2
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		drum(v, at(side * (GAP + 0.4), 9, 0.7), 0.75, 18, dark)
		drum(v, at(side * (GAP + 0.4), 15.2, 0.7), 1.5, 0.9, plank)
		drum(v, at(side * (GAP + 0.4), 14.6, 0.7), 1.2, 0.5, dark)
		for ring = 0, 2 do
			drum(v, at(side * (GAP + 0.4), 1.6 + ring * 2.6, 0.7), 0.92, 0.45, hemp)
		end
		rope(v, vec(side * (GAP + 0.4), 14, 0.7), vec(side * 14, 3.6, 0.7), 1, 6, function(from, to)
			beam(v, from, to, 0.24, hemp)
		end)
		barrel(side * 9.4, 0.6, -1.6)
	end
	v:Put(18, 0.7, 0.7, 0, 12.3, 0.7, plank)
	v:Put(15, 0.6, 0.6, 0, 6.9, 0.7, plank)
	for index = 0, 6 do -- schwarze Flagge
		v:Put(1.15, 4.4, 0.22, -3.6 + index * 1.15, 15.6 + math.sin(index * 1.1) * 0.25, 0.7 + math.sin(index * 1.1) * 0.3, if index % 2 == 0 then rgb(34, 32, 42) else rgb(48, 44, 58))
	end
	v:Put(8.6, 0.4, 0.4, 0, 18, 0.7, dark)
	v:Put(14, 0.24, 0.24, 0, 17.8, 0.8, hemp)
	for face = -1, 1, 2 do
		local z = 0.7 + face * 0.42
		v:Put(1.9, 1.5, 0.3, 0, 16.1, z, WHITE)
		v:Put(1.2, 0.7, 0.3, 0, 15.2, z, WHITE)
		v:Two(0.5, 0.55, 0.36, 0.45, 16, z, INK)
		v:Two(0.16, 0.5, 0.36, 0.25, 15.1, z, INK)
		for _, angle in { -32, 32 } do
			v:Put(4.4, 0.4, 0.26, 0, 14.6, z + angle * 0.001, WHITE, false, 0, 0, angle)
		end
	end
	each(v, pen.Nests, function(frame)
		nest(v, frame, 12, vec(1.1, 0.42, 0.42), 0, sand, function(index)
			return if index % 2 == 0 then hemp else shade(hemp, -0.2)
		end)
		for index = 0, 3 do
			v:Box(vec(0.5, 0.2, 0.5), frame * rot(0, index * 90 + 30, 0) * at(0, 0.6, -1.75), K.Gold)
		end
	end)
	each(v, pen.Slots, function(frame)
		for index = 0, 4 do
			v:Box(vec(1.0, 0.2, 5 - index % 2 * 0.4), frame * at((index - 2) * 1.04, 0.05, 0), if index % 2 == 0 then plank else shade(plank, 0.12))
		end
	end)
	-- Schiff im Hintergrund
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 0.4
	for layer = 0, 4 do
		v:Put(12 + layer * 0.9, 0.95, 3 + layer * 0.6, 0, 1.1 + layer * 0.9, z, if layer == 3 then rgb(200, 50, 50) elseif layer % 2 == 0 then plank else shade(plank, -0.14))
		v:Put(2.4, 0.95, 2 + layer * 0.3, 7 + layer * 0.6, 1.3 + layer * 0.95, z, dark, false, 0, 0, 14)
	end
	v:Put(4.6, 2.4, 5.2, -5.6, 6.5, z, plank)
	v:Put(5, 0.4, 5.6, -5.6, 7.8, z, dark)
	for index = 0, 2 do
		v:Put(0.9, 0.9, 0.3, -7 + index * 1.4, 6.6, z - 2.6, rgb(255, 214, 90), true)
	end
	for index = 0, 3 do -- Kanonen
		v:Put(1.2, 1.1, 0.4, -4 + index * 3, 2.7, z - 2.35, dark)
		drum(v, at(-4 + index * 3, 2.7, z - 2.7) * rot(90, 0, 0), 0.36, 1.2, rgb(46, 46, 58))
	end
	drum(v, at(1.4, 10.5, z), 0.42, 13, dark)
	for index = 0, 4 do
		v:Put(8.4 - math.abs(index - 1) * 0.5, 1.4, 0.3, 1.4, 9 + index * 1.4, z - 0.6 - math.sin((index + 0.5) / 5 * math.pi) * 0.9, if index % 2 == 0 then WHITE else rgb(226, 60, 60))
	end
	v:Put(9.4, 0.4, 0.4, 1.4, 15.6, z - 0.4, plank)
	v:Put(1.8, 1, 0.2, 2.3, 17, z, INK)
	pen.Solid(vec(17, 7, 5.6), at(0.6, 4, z))
	v:Mirror(function() -- Palmen
		local trunk = { vec(pen.Half - 3, 0.6, 26), vec(pen.Half - 4.6, 5, 26), vec(pen.Half - 2.4, 9.5, 25.6) }
		v:Path(trunk, 8, function(frame, t, index, length)
			v:Box(vec(1.05 - t * 0.4, length * 1.1, 1.05 - t * 0.4), frame * rot(0, index * 20, 0), if index % 2 == 0 then rgb(170, 122, 74) else rgb(146, 100, 60))
		end)
		for frond = 0, 6 do
			local root = CFrame.new(trunk[3]) * rot(0, frond * 51, 0)
			local points = { root.Position, (root * at(0, 2.2, -1.8)).Position, (root * at(0, 1.6, -4.2)).Position, (root * at(0, -1.4, -5)).Position }
			v:Path(points, 6, function(frame, t, index, length)
				v:Box(vec(1.7 - math.abs(t - 0.4) * 1.7, length * 1.15, 0.34), CFrame.fromMatrix(frame.Position, root.RightVector, frame.UpVector), if (frond + index) % 2 == 0 then rgb(70, 178, 72) else rgb(96, 200, 84))
			end)
		end
		for nut = 0, 2 do
			v:Put(0.7, 0.7, 0.7, trunk[3].X + nut * 0.5 - 0.5, trunk[3].Y - 0.5, 25.2 + nut % 2 * 0.8, rgb(110, 70, 44))
		end
	end)
	-- Schatztruhe
	local chest = at(-pen.Half + 4, 0.6, 33.5) * rot(0, -140, 0)
	v:Box(vec(3.4, 1.7, 2.3), chest * at(0, 0.85, 0), rgb(150, 86, 46))
	v:Box(vec(3.1, 0.5, 2), chest * at(0, 1.7, 0), K.Gold)
	v:Box(vec(3.4, 0.8, 2.3), chest * at(0, 2.5, 1.0) * rot(-50, 0, 0), rgb(130, 72, 38))
	for x = -1, 1 do
		v:Box(vec(0.34, 1.8, 2.42), chest * at(x * 1.35, 0.88, 0), K.Gold)
	end
	for index = 0, 7 do
		v:Box(vec(0.5, 0.2, 0.5), chest * at(noise(index, 1) * 3 - 1.5, 2 + noise(index, 2) * 0.5, noise(index, 3) * 1.6 - 0.8) * rot(index * 30, index * 50, 0), if index % 3 == 0 then rgb(255, 70, 100) else rgb(255, 224, 110))
	end
	pen.Solid(vec(3.6, 2.6, 2.6), chest * at(0, 1.3, 0))
	barrel(pen.Half - 4, 0.6, 33)
	barrel(pen.Half - 6.4, 0.6, 34.4)
	pen.Solid(vec(5, 3, 4), at(pen.Half - 5, 2, 33.7))
end

------------------------------------------------------------------- 4: Zirkus

function Shapes.Circus(v, pen)
	local red, cream, gold, blue = rgb(222, 44, 58), rgb(255, 244, 220), rgb(255, 200, 50), rgb(50, 110, 230)
	floor(v, pen, 7, gold, function(x, z)
		return if (x + z) % 2 == 0 then rgb(255, 214, 130) else rgb(250, 200, 110)
	end)
	local mid = at(0, 0.62, 21)
	for index = 0, 15 do -- Manege: Strahlen und Ring
		v:Box(vec(3.2, 0.1, 13.5), mid * rot(0, index * 22.5, 0) * at(0, index % 2 * 0.02, -8), if index % 2 == 0 then red else cream)
	end
	drum(v, mid * at(0, 0.02, 0), 3.4, 0.16, blue)
	v:Box(vec(1.5, 0.1, 4.4), mid * at(0, 0.12, 0), gold)
	v:Box(vec(4.4, 0.1, 1.5), mid * at(0, 0.13, 0), gold)
	v:Box(vec(2.4, 0.1, 2.4), mid * at(0, 0.14, 0) * rot(0, 45, 0), gold)
	fence(v, pen, 5.2, function(frame, index)
		v:Box(vec(0.8, 4.2, 0.8), frame * at(0, 2.1, 0), gold)
		K.Ball(v, frame.Position.X, 5.3, frame.Position.Z, 1.3, 1.3, 1.3, if index % 2 == 0 then red else blue)
	end, function(frame, length, index)
		for stripe = 0, 4 do -- gestreifte Bande mit Bogenkante
			local width = length / 5
			local x = (stripe - 2) * width
			local tone = if stripe % 2 == 0 then red else cream
			v:Box(vec(width, 2.3, 0.6), frame * at(x, 1.15, 0), tone)
			v:Box(vec(width * 0.7, 0.5, 0.6), frame * at(x, 2.45, 0), tone)
		end
		v:Box(vec(length, 0.3, 0.9), frame * at(0, 0.15, 0), gold)
		rope(v, (frame * at(-length / 2, 4.4, 0)).Position, (frame * at(length / 2, 4.4, 0)).Position, 0.7, 4, function(from, to, flag) -- Wimpelkette
			beam(v, from, to, 0.14, cream)
			v:Box(vec(0.8, 0.8, 0.12), CFrame.new((from + to) / 2 - vec(0, 0.4, 0)) * frame.Rotation * rot(0, 0, 45), ({ blue, gold, red, rgb(70, 200, 100) })[(flag + index) % 4 + 1])
		end)
	end)
	-- Tor: zwei Spitztürme und Lichterbogen
	pen.SignY = 9.6
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		for index = 0, 7 do
			drum(v, at(side * (GAP + 0.8), 1.3 + index * 1.4, 0.7), 1.45, 1.4, if index % 2 == 0 then red else cream)
		end
		drum(v, at(side * (GAP + 0.8), 11.9, 0.7), 2, 0.5, gold)
		cone(v, at(side * (GAP + 0.8), 12.1, 0.7), 1.8, 4.2, 5, function(index)
			return if index % 2 == 0 then blue else cream
		end)
		K.Ball(v, side * (GAP + 0.8), 16.8, 0.7, 0.9, 0.9, 0.9, gold)
		v:Put(1.7, 0.9, 0.16, side * (GAP + 0.8) + 0.9, 17.9, 0.7, red)
		v:Put(0.16, 2, 0.16, side * (GAP + 0.8), 17.6, 0.7, cream)
	end
	v:Put(13, 0.6, 1, 0, 7.1, 0.7, gold)
	v:Path({ vec(-6.4, 11.8, 0.7), vec(-3, 15.4, 0.7), vec(3, 15.4, 0.7), vec(6.4, 11.8, 0.7) }, 11, function(frame, _, index, length)
		v:Box(vec(1.5, length * 1.15, 1), frame, if index % 2 == 0 then red else cream)
		for face = -1, 1, 2 do
			v:Box(vec(0.55, 0.55, 0.3), frame * at(0, 0, face * 0.6), rgb(255, 240, 150), true)
		end
	end)
	for ray = 0, 4 do -- Stern
		v:Spike(at(0, 15.6, 0.7) * rot(0, 0, ray * 72), 1.7, 1, gold, rgb(255, 240, 150))
	end
	each(v, pen.Nests, function(frame, index)
		drum(v, frame * at(0, 0.3, 0), 2, 0.8, if index % 2 == 0 then blue else red) -- Podest
		nest(v, frame * at(0, 0.45, 0), 8, vec(0.7, 0.34, 0.4), 0, cream, function(part)
			return if part % 2 == 0 then gold else cream
		end)
		for star = 0, 3 do
			v:Box(vec(0.7, 0.4, 0.2), frame * rot(0, star * 90, 0) * at(0, 0.3, -2), gold)
		end
	end)
	each(v, pen.Slots, function(frame, index)
		drum(v, frame * at(0, 0.09, 0), 2.7, 0.2, gold)
		drum(v, frame * at(0, 0.12, 0), 2.35, 0.24, if index % 2 == 0 then blue else red)
	end)
	-- Zirkuszelt
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 0.6
	for index = 0, 15 do
		local frame = at(0, 0.6, z) * rot(0, index * 22.5 + 11.25, 0)
		v:Box(vec(2.3, 6, 0.6), frame * at(0, 3, -5.2), if index % 2 == 0 then red else cream)
		v:Box(vec(2.6, 1.2, 0.5), frame * at(0, 6, -5.5), if index % 2 == 0 then cream else red)
		for step = 0, 3 do
			v:Box(vec(2.4 - step * 0.56, 0.5, 1.75), frame * at(0, 6.9 + step * 1.15, -4.7 + step * 1.25) * rot(42, 0, 0), if index % 2 == 0 then red else cream)
		end
	end
	v:Put(4.2, 5, 0.6, 0, 3, z - 5.3, rgb(70, 20, 40))
	v:Mirror(function()
		v:Put(1.4, 5.2, 0.7, 2.2, 3.1, z - 5.6, gold, false, 0, 0, 14)
	end)
	drum(v, at(0, 11.4, z), 0.5, 1.2, gold)
	v:Put(0.24, 4, 0.24, 0, 13.4, z, cream)
	v:Put(2.8, 1.5, 0.2, 1.4, 14.6, z, blue)
	pen.Solid(vec(10, 10, 9.6), at(0, 5, z))
	-- Sternenball, Kanone, Popcorn
	K.Ball(v, -pen.Half + 5, 2.7, z - 3, 4, 4, 4, blue)
	for index = 0, 5 do
		local frame = at(-pen.Half + 5, 2.7, z - 3) * rot(index * 60, index * 45, 0)
		v:Box(vec(1, 1, 0.3), frame * at(0, 0, -2), gold)
	end
	pen.Solid(vec(3.6, 4, 3.6), at(-pen.Half + 5, 2.6, z - 3))
	local cannon = at(pen.Half - 5, 0.6, z - 3) * rot(0, 30, 0)
	for side = -1, 1, 2 do
		drum(v, cannon * at(side * 1.3, 1.1, 0) * rot(0, 0, 90), 1.15, 0.4, gold)
		drum(v, cannon * at(side * 1.34, 1.1, 0) * rot(0, 0, 90), 0.7, 0.44, red)
	end
	for index = 0, 4 do
		drum(v, cannon * at(0, 1.7, 0) * rot(-48, 0, 0) * at(0, index * 0.95 - 1, 0), 0.85 + index * 0.06, 1, if index % 2 == 0 then blue else cream)
	end
	pen.Solid(vec(3, 4, 4), cannon * at(0, 2, 0))
	v:Group("OrbitBalloons", at(0, 13, z), 0.05)
	for index = 0, 5 do
		local spot = (at(0, 11 + index % 3 * 1.6, z) * rot(0, index * 60, 0) * at(0, 0, -7)).Position
		K.Ball(v, spot.X, spot.Y, spot.Z, 1.5, 1.9, 1.5, ({ red, gold, blue })[index % 3 + 1])
		v:Put(0.1, 1.8, 0.1, spot.X, spot.Y - 1.8, spot.Z, cream)
	end
end

------------------------------------------------------------------- 5: Ritterburg

function Shapes.Castle(v, pen)
	local stone, dark, light = rgb(156, 162, 180), rgb(108, 114, 134), rgb(190, 196, 210)
	local royal, gold, red = rgb(46, 88, 190), rgb(255, 200, 60), rgb(200, 40, 54)
	floor(v, pen, 9, dark, function(x, z)
		return shade(if (x + z) % 2 == 0 then rgb(172, 176, 188) else rgb(154, 158, 172), (noise(x, z) - 0.5) * 0.14)
	end)
	v:Put(5.6, 0.14, 12, 0, 0.64, 6.5, red) -- roter Teppich
	v:Two(0.5, 0.18, 12, 2.7, 0.64, 6.5, gold)
	-- Mauer mit Zinnen, Schiessscharten und Bannern
	fence(v, pen, 5.6, nil, function(frame, length, index)
		v:Box(vec(length + 0.02, 3.8, 1.3), frame * at(0, 1.9, 0), stone)
		v:Box(vec(length + 0.03, 0.5, 1.7), frame * at(0, 0.25, 0), dark)
		v:Box(vec(length + 0.03, 0.4, 1.7), frame * at(0, 3.8, 0), light)
		for block = 0, 5 do
			v:Box(vec(1.3, 0.6, 1.4 + block * 0.03), frame * at((noise(index, block) - 0.5) * (length - 1.6), 0.9 + block % 4 * 0.75, 0), shade(stone, if block % 2 == 0 then -0.14 else 0.12))
		end
		for merlon = -1, 1 do
			v:Box(vec(1.0, 1.1, 1.5), frame * at(merlon * length / 3, 4.5, 0), stone)
		end
		if index % 3 == 1 then
			for face = -1, 1, 2 do
				v:Box(vec(1.7, 2.5, 0.16), frame * at(0, 2.2, face * 0.75), royal)
				v:Box(vec(0.8, 0.8, 0.2), frame * at(0, 0.95, face * 0.75) * rot(0, 0, 45), royal)
				v:Box(vec(0.8, 0.8, 0.24), frame * at(0, 2.4, face * 0.75) * rot(0, 0, 45), gold)
			end
		end
	end)
	local function tower(x: number, z: number, radius: number, height: number, roof: Color3)
		drum(v, at(x, height / 2, z), radius, height, stone)
		drum(v, at(x, 0.9, z), radius + 0.3, 1, dark)
		drum(v, at(x, height, z), radius + 0.45, 0.9, light)
		for index = 0, 9 do
			v:Box(vec(0.9, 0.55, 0.5), at(x, 1.8 + noise(index, x) * (height - 3), z) * rot(0, index * 45, 0) * at(0, 0, -radius * 0.9), shade(stone, if index % 2 == 0 then -0.16 else 0.12))
		end
		for index = 0, 3 do
			v:Box(vec(0.5, 1.3, 0.3), at(x, height * 0.66, z) * rot(0, index * 90, 0) * at(0, 0, -radius * 0.98), rgb(255, 214, 110), true)
		end
		cone(v, at(x, height + 0.4, z), radius + 0.6, radius * 2.1, 6, function(index)
			return if index % 2 == 0 then roof else shade(roof, 0.14)
		end)
		local top = height + 0.4 + radius * 2.1
		v:Put(0.2, 2, 0.2, x, top + 0.8, z, gold)
		v:Put(1.6, 0.9, 0.14, x + 0.8, top + 1.3, z, red)
	end
	v:Group("Towers", at(0, 0, 0))
	for x = -1, 1, 2 do
		for _, z in { 1.2, pen.Size - 1.2 } do
			tower(x * (pen.Half - 1.2), z, 2, 7.5, royal)
			pen.Solid(vec(3.8, 8, 3.8), at(x * (pen.Half - 1.2), 4, z))
		end
	end
	-- Torhaus mit hochgezogenem Fallgitter
	pen.SignY = 10.4
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		tower(side * (GAP + 1.4), 0.7, 1.8, 13, red)
		beam(v, vec(side * 5.4, 7.2, -0.6), vec(side * 5.4, 0.7, -5), 0.3, rgb(80, 84, 98))
	end
	v:Put(12.6, 6.2, 0.7, 0, 10.4, 0.5, stone)
	v:Put(12.8, 0.5, 2.2, 0, 13.4, 0.9, light)
	for index = 0, 4 do
		v:Put(1.4, 1.2, 2, -5 + index * 2.5, 14.2, 0.9, stone)
	end
	for index = 0, 6 do
		v:Put(0.35, 2.3, 0.35, -5.1 + index * 1.7, 7, 1, rgb(70, 74, 88))
		v:Spike(at(-5.1 + index * 1.7, 5.95, 1) * rot(180, 0, 0), 0.6, 0.4, rgb(70, 74, 88))
	end
	v:Put(12, 0.35, 0.4, 0, 7.3, 1, rgb(70, 74, 88))
	for index = 0, 5 do -- Zugbrücke
		v:Put(1.8, 0.4, 5.2, -4.6 + index * 1.84, 0.4, -2.4, if index % 2 == 0 then rgb(140, 92, 54) else rgb(120, 76, 44))
	end
	v:Put(11.4, 0.2, 0.5, 0, 0.66, -4.4, rgb(70, 74, 88))
	each(v, pen.Nests, function(frame)
		v:Box(vec(4, 0.5, 4), frame * at(0, 0.1, 0), royal) -- Samtkissen
		v:Box(vec(3.3, 0.7, 3.3), frame * at(0, 0.18, 0), shade(royal, 0.16))
		for index = 0, 3 do
			v:Box(Vector3.one * 0.7, frame * rot(0, index * 90, 0) * at(2, 0.3, 2), gold)
		end
	end)
	each(v, pen.Slots, function(frame)
		v:Box(vec(5.4, 0.2, 5.4), frame * at(0, 0.05, 0), light)
		v:Box(vec(4.6, 0.26, 4.6), frame * at(0, 0.05, 0), royal)
		v:Box(vec(2.6, 0.3, 2.6), frame * at(0, 0.05, 0) * rot(0, 45, 0), gold)
	end)
	-- Bergfried mit Thron
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Size - 3.4
	v:Put(13, 10, 3.4, 0, 5.6, z, stone)
	v:Put(13.6, 0.7, 4, 0, 10.8, z, light)
	for index = 0, 4 do
		v:Put(1.5, 1.4, 4, -5.8 + index * 2.9, 11.8, z, stone)
	end
	for index = 0, 13 do
		v:Put(1.5, 0.65, 3.5 + index * 0.02, (noise(index, 7) - 0.5) * 11.4, 1.2 + noise(index, 8) * 8.6, z - 0.02, shade(stone, if index % 2 == 0 then -0.13 else 0.1))
	end
	for index = -1, 1 do -- Buntglas
		for pane = 0, 5 do
			v:Put(0.62, 0.95, 0.3, index * 4.4 + (pane % 2 - 0.5) * 0.64, 6.4 + pane // 2 * 0.98, z - 1.72, ({ rgb(255, 90, 90), rgb(90, 200, 255), rgb(255, 220, 90) })[(pane + index + 1) % 3 + 1], true)
		end
		v:Put(1.7, 0.4, 0.5, index * 4.4, 5.6, z - 1.8, light)
	end
	for step = 0, 1 do
		v:Put(6.4 - step * 1.5, 0.6, 3.6 - step, 0, 0.9 + step * 0.6, z - 3.1 + step * 0.4, light)
	end
	v:Put(2.8, 1.2, 1.8, 0, 2.3, z - 2.8, gold) -- Thron
	v:Put(2.2, 0.5, 1.7, 0, 3, z - 2.9, red)
	v:Put(2.8, 4, 0.6, 0, 4.6, z - 1.9, gold)
	v:Put(2.1, 3, 0.5, 0, 4.7, z - 2.05, red)
	v:Two(0.5, 1.5, 1.8, 1.4, 3, z - 2.8, gold)
	for index = -1, 1 do
		v:Spike(at(index * 1.05, 6.5, z - 1.9), 1.2 - math.abs(index) * 0.4, 0.6, gold, red)
	end
	pen.Solid(vec(13, 11, 3.4), at(0, 6, z))
	pen.Solid(vec(6, 2, 3.4), at(0, 1.2, z - 3))
	v:Mirror(function() -- Rüstungen mit Schwert
		local x, kz = 11, z - 1.5
		v:Put(2, 0.6, 2, x, 0.9, kz, dark)
		v:Put(0.6, 1.7, 0.7, x - 0.4, 2, kz, rgb(176, 186, 205))
		v:Put(0.6, 1.7, 0.7, x + 0.4, 2, kz, rgb(176, 186, 205))
		v:Put(1.7, 1.9, 1, x, 3.7, kz, rgb(196, 205, 222))
		v:Put(0.5, 1.9, 0.6, x - 1.1, 3.6, kz, rgb(176, 186, 205))
		v:Put(0.5, 1.9, 0.6, x + 1.1, 3.6, kz, rgb(176, 186, 205))
		v:Put(1.1, 1.2, 1.1, x, 5.3, kz, rgb(196, 205, 222))
		v:Put(0.8, 0.2, 0.2, x, 5.3, kz - 0.55, INK)
		v:Spike(at(x, 5.9, kz), 1, 0.5, red, red)
		v:Put(0.34, 3.6, 0.16, x, 2.7, kz - 0.8, WHITE)
		v:Put(1.3, 0.3, 0.3, x, 4.4, kz - 0.8, gold)
		v:Put(0.25, 0.9, 0.25, x, 4.9, kz - 0.8, red)
	end)
end

------------------------------------------------------------------- 6: Dschungeltempel

function Shapes.Temple(v, pen)
	local stone, moss, dark, gold, jade = rgb(142, 142, 118), rgb(96, 160, 72), rgb(94, 98, 82), rgb(255, 196, 50), rgb(70, 255, 170)
	floor(v, pen, 8, rgb(76, 60, 44), function(x, z)
		return if noise(x, z) < 0.35 then rgb(104, 150, 78) else shade(stone, (noise(z, x) - 0.6) * 0.22)
	end)
	specks(v, pen, 46, 1.3, function(index)
		return if index % 3 == 0 then rgb(74, 134, 58) else moss
	end)
	local function vine(frame: CFrame, length: number, seed: number)
		for index = 0, math.floor(length / 0.6) do
			v:Box(vec(0.5 + noise(seed, index) * 0.5, 0.62, 0.3), frame * at((noise(index, seed) - 0.5) * 0.4, -index * 0.6, 0), if index % 2 == 0 then moss else rgb(70, 132, 56))
		end
	end
	fence(v, pen, 6, function(frame, index)
		v:Box(vec(1.7, 4.4, 1.7), frame * at(0, 2.2, 0), dark)
		v:Box(vec(2.1, 0.6, 2.1), frame * at(0, 4.4, 0), stone)
		if index % 2 == 0 then -- Feuerschale
			v:Box(vec(1.5, 0.6, 1.5), frame * at(0, 5, 0), gold)
			v:Spike(frame * at(0, 5.2, 0), 1.6, 1.1, rgb(255, 130, 30), rgb(255, 230, 100), true)
			v:Box(vec(0.9, 0.8, 0.9), frame * at(0, 5.5, 0) * rot(0, 45, 0), rgb(255, 130, 30), true)
		else
			v:Box(vec(1.5, 0.5, 1.5), frame * at(0, 4.9, 0), moss)
		end
	end, function(frame, length, index)
		v:Box(vec(length, 1.4, 1.1), frame * at(0, 0.7, 0), stone)
		v:Box(vec(length * 0.94, 1.3, 0.95), frame * at(0, 2.05, 0), shade(stone, 0.08))
		v:Box(vec(length, 0.4, 1.3), frame * at(0, 2.9, 0), if index % 2 == 0 then moss else dark)
		for face = -1, 1, 2 do -- eingemeisseltes Gesicht
			v:Box(vec(0.6, 0.45, 0.2), frame * at(-0.75, 2.15, face * 0.5), dark)
			v:Box(vec(0.6, 0.45, 0.2), frame * at(0.75, 2.15, face * 0.5), dark)
			v:Box(vec(1.8, 0.35, 0.2), frame * at(0, 1.3, face * 0.56), dark)
			v:Box(vec(0.4, 0.7, 0.3), frame * at(0, 1.8, face * 0.5), gold)
		end
		if index % 2 == 1 then
			vine(frame * at(length * 0.3, 2.9, 0.7), 2.4, index)
		else
			vine(frame * at(-length * 0.32, 2.9, -0.7), 1.8, index)
		end
	end)
	-- Zwei Götterköpfe tragen den Balken
	pen.SignY = 9.9
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		local x = side * (GAP + 1.3)
		v:Put(3.6, 1.2, 3.6, x, 1.1, 0.7, dark)
		for head = 0, 1 do
			local y = 1.7 + head * 4.6
			v:Put(3, 4.6, 3, x, y + 2.3, 0.7, if head == 0 then stone else shade(stone, 0.1))
			for face = -1, 1, 2 do
				local z = 0.7 + face * 1.55
				v:Put(3.2, 0.6, 0.5, x, y + 3.6, z, dark)
				v:Put(0.8, 0.6, 0.4, x - 0.75, y + 3, z, jade, true)
				v:Put(0.8, 0.6, 0.4, x + 0.75, y + 3, z, jade, true)
				v:Put(0.8, 1.6, 0.8, x, y + 2.4, z, shade(stone, 0.12))
				v:Put(2.2, 0.8, 0.5, x, y + 1, z, dark)
				for tooth = -1, 1 do
					v:Put(0.45, 0.5, 0.56, x + tooth * 0.65, y + 1.1, z, K.Bone)
				end
			end
			v:Put(0.5, 1.8, 1.2, x - 1.7, y + 2.4, 0.7, gold)
			v:Put(0.5, 1.8, 1.2, x + 1.7, y + 2.4, 0.7, gold)
		end
		for index = -2, 2 do -- Federkrone
			v:Feather(at(x, 10.8, 0.7) * rot(0, 0, index * -24), 3.4, 0.9, ({ rgb(230, 60, 50), rgb(40, 170, 220), rgb(255, 190, 40) })[math.abs(index) + 1], jade)
		end
	end
	v:Put(13.4, 1.2, 1.6, 0, 12.7, 0.7, stone)
	v:Put(13.4, 0.8, 1.4, 0, 7.3, 0.7, stone)
	v:Put(10, 0.5, 1.8, 0, 13.4, 0.7, moss)
	for index = 0, 4 do
		vine(at(-5 + index * 2.5, 13.2, -0.2), 0.7, index + 40)
	end
	each(v, pen.Nests, function(frame)
		nest(v, frame, 9, vec(1.35, 0.6, 0.6), 0, moss, function(index)
			return if index % 3 == 0 then gold else dark
		end)
	end)
	each(v, pen.Slots, function(frame)
		v:Box(vec(5.4, 0.22, 5.4), frame * at(0, 0.04, 0), dark)
		v:Box(vec(4.7, 0.3, 4.7), frame * at(0, 0.04, 0), stone)
		for index = 0, 3 do -- Sonnensymbol
			v:Box(vec(0.6, 0.34, 4), frame * at(0, 0.04, 0) * rot(0, index * 45, 0), gold)
		end
		v:Box(vec(2, 0.38, 2), frame * at(0, 0.04, 0), moss)
	end)
	-- Stufenpyramide mit Wasserfall und Götze
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 0.7
	for step = 0, 5 do
		local w = 18 - step * 2.6
		v:Put(w, 1.7, 9 - step * 1.1, 0, 1.4 + step * 1.7, z + step * 0.35, if step % 2 == 0 then stone else shade(stone, -0.1))
		v:Put(w + 0.4, 0.35, 9.3 - step * 1.1, 0, 2.15 + step * 1.7, z + step * 0.35, if step % 2 == 0 then moss else dark)
		for index = 0, 3 do
			vine(at((index - 1.5) * w * 0.27, 2.1 + step * 1.7, z + step * 0.35 - (9 - step * 1.1) / 2 - 0.2), 0.8 + noise(step, index), step * 9 + index)
		end
	end
	for index = 0, 9 do -- Wasser über die Stufen
		local step = index / 9 * 5
		v:Put(3, 0.34, 1.3, 0, 2.5 + step * 1.7 - 0.1, z + step * 0.35 - (9 - step * 1.1) / 2 + 0.4, if index % 2 == 0 then rgb(110, 225, 255) else rgb(190, 245, 255), true)
		if index < 6 then
			v:Put(3, 1.9, 0.34, 0, 1.6 + index * 1.7, z + index * 0.35 - (9 - index * 1.1) / 2 - 0.18, if index % 2 == 0 then rgb(110, 225, 255) else rgb(190, 245, 255), true)
		end
	end
	drum(v, at(0, 0.7, z - 6), 2.2, 0.3, rgb(110, 225, 255), true)
	local y = 11
	v:Put(3.6, 0.8, 2.6, 0, y, z + 1.8, dark) -- goldener Götze
	v:Put(2.6, 2.2, 1.8, 0, y + 1.5, z + 1.8, gold)
	v:Put(3.2, 2.4, 2.2, 0, y + 3.7, z + 1.8, gold)
	v:Two(0.8, 0.6, 0.3, 0.75, y + 4, z + 0.65, jade, true)
	v:Put(1.6, 0.5, 0.3, 0, y + 3, z + 0.65, rgb(150, 90, 20))
	v:Two(0.7, 1.4, 0.9, 1.9, y + 3.6, z + 1.8, jade, true)
	for index = -2, 2 do
		v:Spike(at(index * 0.62, y + 4.8, z + 1.8) * rot(0, 0, index * -14), 1.8 - math.abs(index) * 0.3, 0.6, gold, rgb(230, 60, 50))
	end
	pen.Solid(vec(17, 8, 8), at(0, 4, z + 0.6))
	v:Mirror(function() -- Urwaldpflanzen
		for bush = 0, 2 do
			local root = at(pen.Half - 4 - bush * 3.4, 0.6, pen.Size - 4 - bush % 2 * 2)
			for blade = 0, 6 do
				v:Feather(root * rot(0, blade * 51, 0) * rot(-34 - blade % 2 * 16, 0, 0), 4.4 - bush * 0.7, 1.5, if blade % 2 == 0 then rgb(50, 150, 70) else rgb(86, 186, 80), rgb(170, 230, 90))
			end
			K.Ball(v, root.X, 1.6, root.Z, 1.1, 1.1, 1.1, if bush % 2 == 0 then rgb(255, 80, 120) else rgb(255, 170, 50))
		end
	end)
end

------------------------------------------------------------------- 7: Eispalast

function Shapes.Ice(v, pen)
	local ice, deep, snow, glow = rgb(140, 210, 250), rgb(60, 130, 215), rgb(240, 248, 255), rgb(120, 240, 255)
	floor(v, pen, 8, deep, function(x, z)
		return if (x + z) % 2 == 0 then rgb(186, 228, 252) else rgb(160, 214, 248)
	end)
	specks(v, pen, 40, 1.7, function(index)
		return if index % 3 == 0 then rgb(212, 240, 255) else snow
	end)
	for index = 0, 5 do -- Risse im Eis
		v:Put(0.16, 0.1, 5, (noise(index, 4) - 0.5) * 40, 0.63, 4 + noise(index, 5) * 42, deep, false, 0, index * 53)
	end
	local function shard(frame: CFrame, length: number, width: number, color: Color3)
		v:Box(vec(width, length * 0.72, width), frame * at(0, length * 0.36, 0) * rot(0, 45, 0), color)
		v:Box(vec(width * 0.68, length * 0.3, width * 0.68), frame * at(0, length * 0.8, 0) * rot(0, 45, 0), shade(color, 0.3))
		v:Box(vec(width * 0.34, length * 0.16, width * 0.34), frame * at(0, length * 0.96, 0) * rot(0, 45, 0), snow)
		v:Box(vec(width * 0.2, length * 0.6, width * 1.06), frame * at(0, length * 0.36, 0) * rot(0, 45, 0), shade(color, 0.45))
	end
	-- Zaun aus verschieden hohen Kristallen auf Schneewehen
	fence(v, pen, 4.4, function(frame, index)
		shard(frame * rot(0, index * 40, index % 2 * 8 - 4), 5.6 + index % 3 * 1.1, 1.5, if index % 2 == 0 then ice else deep:Lerp(ice, 0.4))
	end, function(frame, length, index)
		v:Box(vec(length, 0.8, 1.7), frame * at(0, 0.3, 0), snow)
		v:Box(vec(length * 0.6, 0.6, 2.1), frame * at((index % 3 - 1) * 0.4, 0.3, 0), rgb(222, 238, 252))
		for crystal = 0, 2 do
			shard(frame * at((crystal - 1) * length * 0.26, 0.4, 0) * rot((index + crystal) % 3 * 12 - 12, 0, (crystal - 1) * -9), 2.4 + (index + crystal) % 3 * 0.8, 0.9, if crystal == 1 then deep:Lerp(ice, 0.6) else ice)
		end
		v:Box(vec(length * 0.8, 0.18, 0.18), frame * at(0, 1.6, 0), glow, true)
	end)
	-- Eisbogen mit Zapfen
	pen.SignY = 10
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		for index = 0, 2 do
			shard(at(side * (GAP + 0.6 + index * 1.4), 0.4, 0.7) * rot(index * 5, 0, side * -index * 7), 13.5 - index * 3.4, 2.1 - index * 0.3, if index == 1 then deep:Lerp(ice, 0.5) else ice)
		end
		v:Put(4.6, 1, 3.4, side * (GAP + 1.4), 0.7, 0.7, snow)
	end
	v:Path({ vec(-GAP, 11.6, 0.7), vec(-3.5, 14.6, 0.7), vec(3.5, 14.6, 0.7), vec(GAP, 11.6, 0.7) }, 9, function(frame, _, index, length)
		v:Box(vec(1.7, length * 1.2, 1.7), frame * rot(0, index * 25, 0), if index % 2 == 0 then ice else rgb(186, 228, 252))
		v:Box(vec(1.1, length * 1.1, 1.9), CFrame.new(frame.Position + vec(0, 0.7, 0)) * frame.Rotation, snow)
	end)
	v:Put(13.4, 0.9, 1.3, 0, 7.4, 0.7, ice)
	for index = 0, 10 do
		v:Spike(at(-6 + index * 1.2, 7.1, 0.7) * rot(180, 0, 0), 0.9 + index % 3 * 0.4, 0.55, ice, snow)
	end
	for ray = 0, 5 do -- Schneeflocke über dem Tor
		local arm = at(0, 16.4, 0.7) * rot(0, 0, ray * 60)
		v:Box(vec(0.4, 2.4, 0.4), arm * at(0, 1.2, 0), snow, true)
		for side = -1, 1, 2 do
			v:Box(vec(0.28, 1, 0.34), arm * at(side * 0.4, 1.7, 0) * rot(0, 0, side * -48), glow, true)
		end
	end
	each(v, pen.Nests, function(frame)
		drum(v, frame * at(0, 0.1, 0), 1.7, 0.5, snow)
		for index = 0, 8 do
			v:Spike(frame * rot(0, index * 40, 0) * at(0, 0.1, -1.7) * rot(24, 0, 0), 1 + index % 2 * 0.5, 0.65, if index % 2 == 0 then ice else deep:Lerp(ice, 0.4), snow)
		end
	end)
	each(v, pen.Slots, function(frame)
		drum(v, frame * at(0, 0.04, 0), 2.8, 0.18, snow)
		drum(v, frame * at(0, 0.06, 0), 2.3, 0.2, deep:Lerp(ice, 0.5))
		for index = 0, 2 do
			v:Box(vec(0.3, 0.32, 4), frame * at(0, 0.06, 0) * rot(0, index * 60, 0), snow)
		end
	end)
	-- Palast mit Türmen
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 1.2
	local function spire(x: number, dz: number, radius: number, height: number)
		drum(v, at(x, height / 2 + 0.4, z + dz), radius, height, ice)
		drum(v, at(x, height * 0.45, z + dz), radius * 1.15, 0.6, snow)
		drum(v, at(x, height + 0.4, z + dz), radius * 1.3, 0.7, snow)
		cone(v, at(x, height + 0.7, z + dz), radius * 1.15, height * 0.62, 6, function(index)
			return if index % 2 == 0 then deep else deep:Lerp(ice, 0.5)
		end)
		v:Spike(at(x, height * 1.62 + 0.5, z + dz), 1.6, 0.4, glow, snow, true)
		for index = 0, 1 do
			v:Box(vec(radius * 0.5, 1.5, 0.3), at(x, height * (0.3 + index * 0.4), z + dz - radius * 1.02), glow, true)
		end
	end
	v:Put(12, 6.6, 6, 0, 3.8, z, rgb(170, 220, 250))
	v:Put(12.8, 0.7, 6.8, 0, 7.2, z, snow)
	spire(0, 0.6, 2.5, 13)
	spire(-6, -1, 1.9, 9)
	spire(6, -1, 1.9, 9)
	spire(-10.4, 1.4, 1.4, 6)
	spire(10.4, 1.4, 1.4, 6)
	v:Put(3.6, 4.4, 0.6, 0, 2.8, z - 3.1, deep)
	v:Put(2.6, 3.6, 0.7, 0, 2.5, z - 3.15, glow, true)
	for index = -1, 1, 2 do
		for pane = 0, 1 do
			v:Put(1.1, 2, 0.4, index * 2.9, 4.2 - pane * 2.4, z - 3.1, glow, true)
		end
	end
	for index = 0, 9 do
		v:Spike(at(-5.8 + index * 1.29, 7, z - 3.3) * rot(180, 0, 0), 0.8 + index % 3 * 0.5, 0.45, ice, snow)
	end
	pen.Solid(vec(16, 8, 7), at(0, 4, z))
	for side = -1, 1, 2 do
		pen.Solid(vec(3, 8, 3), at(side * 10.4, 4, z + 1.4))
	end
	v:Mirror(function() -- Pinguine
		local x, pz = pen.Half - 8, pen.Size - 9
		K.Ball(v, x, 2, pz, 2.1, 2.7, 1.9, rgb(40, 52, 84))
		v:Put(1.3, 1.9, 0.4, x, 1.9, pz - 0.85, WHITE)
		K.Ball(v, x, 3.6, pz, 1.6, 1.5, 1.5, rgb(40, 52, 84))
		v:Put(0.3, 0.4, 0.2, x - 0.35, 3.8, pz - 0.75, WHITE)
		v:Put(0.3, 0.4, 0.2, x + 0.35, 3.8, pz - 0.75, WHITE)
		v:Put(0.6, 0.3, 0.7, x, 3.4, pz - 0.9, rgb(255, 160, 40))
		v:Put(0.3, 1.5, 0.9, x - 1.1, 2.2, pz, rgb(40, 52, 84), false, 0, 0, -18)
		v:Put(0.3, 1.5, 0.9, x + 1.1, 2.2, pz, rgb(40, 52, 84), false, 0, 0, 18)
		v:Put(1.8, 0.45, 1.8, x, 2.9, pz, rgb(230, 60, 70))
	end)
	v:Group("OrbitSnow", at(0, 11, z), 0.04)
	for index = 0, 13 do
		v:Box(Vector3.one * (0.35 + index % 3 * 0.12), at(0, 7 + noise(index, 6) * 12, z) * rot(0, index * 25.7, 0) * at(0, 0, -6 - noise(index, 2) * 4) * rot(45, 0, 45), snow, true)
	end
end

------------------------------------------------------------------- 8: Drachenschmiede

function Shapes.Dragon(v, pen)
	local rock, dark, iron, lava, hot = rgb(84, 68, 80), rgb(56, 46, 58), rgb(116, 112, 126), rgb(255, 104, 20), rgb(255, 214, 80)
	floor(v, pen, 9, dark, function(x, z)
		return shade(if (x + z) % 2 == 0 then rock else rgb(72, 58, 70), (noise(x, z) - 0.5) * 0.12)
	end)
	-- Lavagraben rundum und Risse
	for side = -1, 1, 2 do
		for index = 0, 9 do
			v:Put(1.5, 0.14, pen.Size / 10 - 0.5, side * (pen.Half - 2.9), 0.62, pen.Size / 10 * (index + 0.5), if index % 3 == 0 then hot else lava, true)
		end
	end
	for index = 0, 9 do
		v:Put(pen.Size / 10 - 0.8, 0.14, 1.5, (index - 4.5) * (pen.Size - 6) / 10, 0.62, pen.Size - 2.9, if index % 3 == 1 then hot else lava, true)
	end
	for index = 0, 7 do
		v:Put(0.24, 0.1, 4 + index % 3, (index % 2 - 0.5) * 8 + (noise(index, 1) - 0.5) * 24, 0.62, 12.6 + index * 3.8, lava, true, 0, 60 + index * 25)
	end
	-- Eisenspiesse mit Ketten
	fence(v, pen, 5.6, function(frame, index)
		v:Box(vec(1.8, 1.4, 1.8), frame * at(0, 0.7, 0), dark)
		v:Box(vec(0.9, 4, 0.9), frame * at(0, 3, 0) * rot(0, 45, 0), iron)
		v:Spike(frame * at(0, 4.8, 0), 2.4, 1.3, iron, if index % 2 == 0 then lava else hot, true)
		v:Box(vec(1.4, 0.4, 1.4), frame * at(0, 4.4, 0) * rot(0, 45, 0), rgb(150, 34, 24))
	end, function(frame, length, index)
		rope(v, (frame * at(-length / 2, 4, 0)).Position, (frame * at(length / 2, 4, 0)).Position, 1.2, 8, function(from, to, link)
			local spot = Sculpt.Along((from + to) / 2, to - from) * rot(0, link % 2 * 90, 0)
			for side = -1, 1, 2 do
				v:Box(vec(0.2, 1.0, 0.24), spot * at(side * 0.24, 0, 0), iron)
			end
			v:Box(vec(0.6, 0.2, 0.24), spot * at(0, 0.42, 0), iron)
		end)
		for tooth = 0, 2 do -- Basaltzacken am Boden
			v:Spike(frame * at((tooth - 1) * length * 0.29, 0, 0) * rot((index + tooth) % 3 * 10 - 10, 0, (tooth - 1) * -10), 1.8 + (index + tooth) % 3 * 0.6, 1.4, if tooth == 1 then rock else dark, rock)
		end
		v:Box(vec(length * 0.9, 0.24, 0.7), frame * at(0, 0.1, 0), lava, true)
	end)
	-- Drachenschädel über dem Tor
	pen.SignY = 9.6
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		local x = side * (GAP + 0.9)
		for index = 0, 5 do
			v:Put(2.6 - index % 2 * 0.4, 2.1, 2.6 - index % 2 * 0.4, x, 1.6 + index * 2, 0.7, if index % 2 == 0 then rock else dark, false, 0, index * 13)
			v:Put(2.7 - index % 2 * 0.4, 0.24, 2.7 - index % 2 * 0.4, x, 2.6 + index * 2, 0.7, lava, true, 0, index * 13)
		end
		for claw = 0, 2 do
			K.Horn(v, { vec(x + side * 1, 2 + claw * 3.4, 0.7), vec(x + side * 3, 2.6 + claw * 3.4, 0.7), vec(x + side * 3.2, 4.8 + claw * 3.4, 0.7) }, 4, 1, 0.4, iron, dark, hot, true)
		end
	end
	v:Put(13.6, 1, 1.6, 0, 12.2, 0.7, iron)
	v:Put(13.6, 0.8, 1.4, 0, 7.1, 0.7, iron)
	local bone = rgb(236, 222, 196)
	local skull = #v.Current.Pieces + 1
	v:Put(5, 2.6, 4, 0, 14.4, 0.7, bone)
	v:Put(3.8, 1.9, 3.4, 0, 14, -2.4, shade(bone, 0.1))
	v:Put(3, 1.3, 1.8, 0, 13.7, -4.6, bone)
	v:Put(3.6, 0.7, 5, 0, 12.6, -2.2, shade(bone, -0.12), false, 8)
	v:Mirror(function()
		v:Put(1.3, 1.1, 0.6, 1.3, 14.8, -1.35, INK)
		v:Put(0.8, 0.7, 0.7, 1.3, 14.8, -1.4, lava, true)
		v:Put(0.6, 0.4, 0.3, 0.7, 14.2, -5.45, INK)
		v:Put(1.9, 0.6, 1.4, 1.5, 15.7, -1, shade(bone, -0.1), false, 0, 0, -16)
		for tooth = 0, 3 do
			v:Spike(at(1.5, 13.2, -5 + tooth * 1.1) * rot(180, 0, 0), 0.9, 0.5, WHITE, WHITE)
		end
		K.Horn(v, { vec(2, 15.4, 1), vec(4.6, 16, 2.4), vec(5.4, 18, 2.8), vec(4.4, 19.6, 1) }, 7, 1.3, 0.45, dark, rock, lava, true)
		K.Horn(v, { vec(2.4, 14.4, 1.4), vec(4.2, 14.4, 2.6), vec(5, 15.4, 3) }, 4, 0.8, 0.35, dark, rock, lava, true)
	end)
	for index = skull, #v.Current.Pieces do -- hoch und zurück, damit das Schild frei bleibt
		v.Current.Pieces[index].At += vec(0, 0.9, 2)
	end
	each(v, pen.Nests, function(frame)
		drum(v, frame * at(0, 0.12, 0), 1.7, 0.5, lava, true)
		for index = 0, 7 do
			v:Spike(frame * rot(0, index * 45, 0) * at(0, 0, -1.75) * rot(16, 0, 0), 1.4 + index % 2 * 0.5, 0.95, dark, rock)
		end
	end)
	each(v, pen.Slots, function(frame)
		v:Box(vec(5.4, 0.2, 5.4), frame * at(0, 0.04, 0), iron)
		v:Box(vec(4.8, 0.26, 4.8), frame * at(0, 0.03, 0), lava, true)
		for bar = 0, 4 do -- Gitterrost
			v:Box(vec(0.6, 0.34, 5), frame * at((bar - 2) * 1.08, 0.04, 0), dark)
		end
		v:Box(vec(5, 0.36, 0.6), frame * at(0, 0.04, 0), dark)
	end)
	-- Vulkan mit Schmiede davor
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 0.8
	cone(v, at(0, 0.6, z), 6.5, 14, 9, function(index)
		return if index % 2 == 0 then rock else dark
	end)
	drum(v, at(0, 13.6, z), 1.9, 2.4, dark)
	drum(v, at(0, 14.4, z), 1.5, 1, hot, true)
	for stream = 0, 4 do
		local turn = at(0, 0, z) * rot(0, stream * 40 - 80, 0)
		for index = 0, 7 do
			local t = index / 7
			v:Box(vec(1.4 - t * 0.5, 1.8, 0.7), turn * at(math.sin(index * 1.4 + stream) * 0.4, 2 + t * 11.6, -6.1 + t * 4.7) * rot(24, 0, 0), if (index + stream) % 3 == 0 then hot else lava, true)
		end
	end
	pen.Solid(vec(12, 10, 9), at(0, 5, z))
	v:Mirror(function() -- Drachenrippen
		for rib = 0, 2 do
			local x = pen.Half - 7 - rib * 3.2
			K.Horn(v, { vec(x, 0.6, z + 3), vec(x + 1.4, 6 - rib, z + 3), vec(x + 0.4, 10 - rib * 1.6, z - 1), vec(x - 0.6, 8 - rib * 1.6, z - 3.4) }, 7, 1.2, 0.5, bone, shade(bone, -0.12), WHITE)
		end
	end)
	-- Amboss mit Schwert
	local anvil = at(-11, 0.6, z - 3.8)
	v:Box(vec(2, 1.4, 1.6), anvil * at(0, 0.7, 0), dark)
	v:Box(vec(3.8, 1, 1.9), anvil * at(0, 1.9, 0), iron)
	v:Box(vec(1.4, 0.6, 1.1), anvil * at(2.3, 1.95, 0), iron)
	v:Box(vec(0.5, 0.2, 4.2), anvil * at(0, 2.5, -0.4) * rot(0, 62, 0), hot, true)
	v:Box(vec(1.5, 0.3, 0.4), anvil * at(0, 2.52, -0.4) * rot(0, 62, 0) * at(0, 0, 2), K.Gold)
	pen.Solid(vec(4, 3, 2.4), anvil * at(0, 1.5, 0))
	-- Goldhaufen
	for layer = 0, 3 do
		drum(v, at(11, 0.9 + layer * 0.6, z - 3.2), 3 - layer * 0.75, 0.62, if layer % 2 == 0 then K.Gold else rgb(255, 220, 110))
	end
	for index = 0, 9 do
		v:Box(vec(0.6, 0.2, 0.6), at(11, 1.3 + noise(index, 3) * 1.4, z - 3.2) * rot(0, index * 36, 0) * at(0, 0, -2.6 + noise(index, 3) * 1.6) * rot(index * 40, 0, 20), if index % 3 == 0 then rgb(255, 60, 90) else rgb(255, 220, 110))
	end
	pen.Solid(vec(5, 3, 5), at(11, 1.6, z - 3.2))
	v:Group("OrbitEmbers", at(0, 15, z), 0.07)
	for index = 0, 11 do
		v:Box(Vector3.one * (0.4 + index % 3 * 0.2), at(0, 13 + noise(index, 4) * 6, z) * rot(0, index * 30, 0) * at(0, 0, -2.4 - noise(index, 5) * 3) * rot(index * 30, 20, 45), if index % 2 == 0 then lava else hot, true)
	end
end

------------------------------------------------------------------- 9: Himmelstempel

function Shapes.Sky(v, pen)
	local marble, gold, cloud, sky = rgb(248, 244, 238), rgb(255, 200, 70), rgb(255, 255, 255), rgb(120, 190, 255)
	floor(v, pen, 8, gold, function(x, z)
		return if (x + z) % 2 == 0 then marble else rgb(206, 228, 250)
	end)
	v:Put(6, 0.12, 13, 0, 0.64, 7, sky)
	v:Two(0.4, 0.18, 13, 3, 0.64, 7, gold)
	local function puff(x: number, y: number, z: number, size: number, seed: number)
		for index = 0, 5 do
			local s = size * (0.55 + noise(seed, index) * 0.5)
			v:Put(s, s * 0.62, s, x + (noise(index, seed) - 0.5) * size * 1.5, y + (index % 3 - 1) * size * 0.14, z + (noise(index, seed + 9) - 0.5) * size * 0.9, if index % 3 == 0 then rgb(226, 238, 255) else cloud, false, 0, index * 20)
		end
	end
	-- Balustrade, die auf Wolken steht
	fence(v, pen, 6.4, function(frame, index)
		v:Box(vec(1.7, 4, 1.7), frame * at(0, 2, 0), marble)
		v:Box(vec(2.1, 0.45, 2.1), frame * at(0, 4, 0), gold)
		v:Box(vec(2.1, 0.45, 2.1), frame * at(0, 0.3, 0), gold)
		if index % 2 == 0 then
			K.Ball(v, frame.Position.X, 5.7, frame.Position.Z, 1.5, 1.5, 1.5, sky, true)
		else
			for blade = -1, 1 do
				v:Spike(frame * at(blade * 0.45, 4.3, 0) * rot(0, 0, blade * -18), 1.7 - math.abs(blade) * 0.5, 0.65, gold, WHITE)
			end
		end
	end, function(frame, length, index)
		v:Box(vec(length, 0.5, 1), frame * at(0, 0.7, 0), marble)
		v:Box(vec(length, 0.5, 1.2), frame * at(0, 3.1, 0), marble)
		v:Box(vec(length, 0.18, 1.3), frame * at(0, 3.42, 0), gold)
		for post = 0, 3 do
			local x = (post - 1.5) * length / 5
			v:Box(vec(0.42, 2, 0.42), frame * at(x, 1.9, 0), marble)
			v:Box(vec(0.72, 0.7, 0.72), frame * at(x, 1.6, 0) * rot(0, 45, 0), rgb(226, 232, 244))
		end
		local spot = (frame * at((index % 3 - 1) * 1.2, 0, 1.1)).Position
		puff(spot.X, 0.7, spot.Z, 2, index)
	end)
	-- Säulen mit goldenen Schwingen
	pen.SignY = 10.4
	v:Group("Gate", at(0, 0, 0))
	for side = -1, 1, 2 do
		local x = side * (GAP + 0.9)
		drum(v, at(x, 7, 0.7), 1.2, 12.4, marble)
		for flute = 0, 7 do
			v:Box(vec(0.3, 11, 0.3), at(x, 7, 0.7) * rot(0, flute * 45 + 22, 0) * at(0, 0, -1.15), rgb(222, 228, 242))
		end
		drum(v, at(x, 1.1, 0.7), 1.8, 1, gold)
		drum(v, at(x, 13.2, 0.7), 1.8, 0.7, gold)
		K.Ball(v, x, 15, 0.7, 2.2, 2.2, 2.2, sky, true)
		puff(x, 0.9, -0.8, 2.6, side + 60)
	end
	v:Mirror(function() -- Schwingen nach aussen
		for layer = 0, 1 do
			for index = 0, 6 do
				local t = index / 6
				v:Feather(at(GAP + 1.6 + t * 3.6, 9.6 + t * 3.2, 0.8 - layer * 0.35) * rot(0, 0, -(168 - t * 62)), (3.4 + t * 2.6) * (1 - layer * 0.36), 1.0, if layer == 0 then marble else gold, if layer == 0 then gold else sky)
			end
		end
		K.Horn(v, { vec(GAP + 1.4, 8.8, 0.7), vec(GAP + 3, 11, 0.7), vec(GAP + 5.6, 13.6, 0.7) }, 5, 1.1, 0.6, gold, shade(gold, 0.2), WHITE)
	end)
	v:Put(15, 1, 1.8, 0, 13.3, 0.7, marble)
	v:Put(15.4, 0.4, 2.1, 0, 13.9, 0.7, gold)
	v:Put(14, 0.6, 1.4, 0, 7.8, 0.7, gold)
	for step = 0, 4 do -- Giebel
		v:Put(12 - step * 2.4, 0.75, 1.5, 0, 14.4 + step * 0.72, 0.7, if step % 2 == 0 then marble else rgb(226, 232, 244))
	end
	for ray = 0, 11 do
		v:Spike(at(0, 18.4, 0.7) * rot(0, 0, ray * 30) * at(0, 0.7, 0), 1.2 + ray % 2 * 0.6, 0.5, gold, WHITE, true)
	end
	v:Put(1.7, 1.7, 0.7, 0, 18.4, 0.7, rgb(255, 240, 160), true, 0, 0, 45)
	v:Put(1.7, 1.7, 0.72, 0, 18.4, 0.7, rgb(255, 240, 160), true)
	each(v, pen.Nests, function(frame, index)
		local spot = frame.Position
		for part = 0, 7 do -- Wolkennest
			local at2 = (frame * rot(0, part * 45, 0) * at(0, 0.2, -1.6)).Position
			v:Put(1.4, 0.9 + part % 2 * 0.3, 1.3, at2.X, at2.Y, at2.Z, if part % 2 == 0 then cloud else rgb(214, 230, 252), false, 0, part * 45)
		end
		drum(v, CFrame.new(spot + vec(0, 0.1, 0)), 1.4, 0.4, if index % 2 == 0 then rgb(255, 232, 170) else rgb(190, 220, 255))
	end)
	each(v, pen.Slots, function(frame)
		drum(v, frame * at(0, 0.04, 0), 2.9, 0.2, gold)
		drum(v, frame * at(0, 0.06, 0), 2.6, 0.24, marble)
		for ray = 0, 3 do
			v:Box(vec(0.5, 0.36, 4), frame * at(0, 0.05, 0) * rot(0, ray * 45, 0), sky)
		end
		drum(v, frame * at(0, 0.07, 0), 1, 0.4, gold)
	end)
	-- Rundtempel
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 0.4
	for step = 0, 2 do
		drum(v, at(0, 0.8 + step * 0.5, z), 6.6 - step * 0.6, 0.5, if step == 1 then gold else marble)
	end
	for index = 0, 7 do
		local spot = (at(0, 0, z) * rot(0, index * 45 + 22.5, 0) * at(0, 0, -4.5)).Position
		drum(v, at(spot.X, 5.3, spot.Z), 0.55, 6.8, marble)
		v:Put(1.4, 0.5, 1.4, spot.X, 8.8, spot.Z, gold)
		v:Put(1.4, 0.5, 1.4, spot.X, 2.1, spot.Z, gold)
	end
	drum(v, at(0, 9.5, z), 5.6, 1, marble)
	drum(v, at(0, 10.1, z), 5.8, 0.36, gold)
	for index = 0, 5 do -- Kuppel
		local a = index / 6 * math.pi / 2
		drum(v, at(0, 10.7 + math.sin(a) * 4.2, z), math.cos(a) * 5, 0.95, if index % 2 == 0 then sky else shade(sky, 0.2))
	end
	v:Spike(at(0, 15, z), 2.6, 0.9, gold, WHITE)
	v:Put(1.6, 1.6, 1.6, 0, 4.6, z, rgb(255, 240, 160), true, 45, 0, 45)
	v:Put(1.6, 1.6, 1.6, 0, 4.6, z, rgb(255, 240, 160), true, 0, 45, 0)
	pen.Solid(vec(11, 10, 9), at(0, 5, z))
	for side = -1, 1, 2 do -- schwebende Inseln mit Wasserfall
		local x, y = side * (pen.Half - 8), 7 + side
		for layer = 0, 3 do
			drum(v, at(x, y - layer * 0.95, z), 3 - layer * 0.75, 1, if layer == 0 then rgb(112, 206, 92) elseif layer % 2 == 0 then rgb(150, 116, 96) else rgb(172, 136, 112))
		end
		v:Put(0.5, 2, 0.5, x + 0.6, y + 1.4, z, rgb(150, 100, 64))
		K.Ball(v, x + 0.6, y + 3.2, z, 2.8, 2.6, 2.8, rgb(255, 180, 215))
		for drop = 0, 4 do
			v:Put(1.1 - drop * 0.1, 1.2, 0.3, x - 1, y - 0.4 - drop * 1.15, z - 2.8, if drop % 2 == 0 then sky else rgb(214, 240, 255), true)
		end
		puff(x, 1.4, z, 4, side + 20)
		pen.Solid(vec(5, 3, 5), at(x, 1.6, z))
	end
	v:Group("OrbitHalo", at(0, 18, z), 0.06)
	for index = 0, 15 do
		v:Box(vec(1.75, 0.3, 0.5), at(0, 18, z) * rot(0, index * 22.5, 0) * at(0, 0, -4), if index % 4 == 0 then WHITE else rgb(255, 224, 110), true)
		if index % 4 == 0 then
			v:Box(Vector3.one * 0.9, at(0, 18, z) * rot(0, index * 22.5, 0) * at(0, 0, -4) * rot(45, 0, 45), WHITE, true)
		end
	end
end

------------------------------------------------------------------- 10: Galaxie-Station

function Shapes.Galaxy(v, pen)
	local hull, dark, white, cyan, pink, violet = rgb(70, 62, 120), rgb(38, 32, 74), rgb(226, 230, 245), rgb(60, 255, 230), rgb(255, 80, 200), rgb(140, 80, 255)
	floor(v, pen, 10, violet, function(x, z)
		return if (x + z) % 2 == 0 then rgb(52, 44, 98) else dark
	end)
	for index = 0, 46 do -- Sterne im Boden
		v:Put(0.3, 0.1, 0.3, (noise(index, 1) - 0.5) * (pen.Size - 5), 0.62, 2 + noise(index, 2) * (pen.Size - 4), if index % 3 == 0 then cyan else WHITE, true, 0, 45)
	end
	for side = -1, 1, 2 do -- Leuchtbahnen
		v:Put(0.4, 0.12, 12, side * 3.6, 0.63, 6.6, cyan, true)
		v:Put(0.4, 0.12, pen.Size - 6, side * (pen.Half - 2.4), 0.63, pen.Size / 2, pink, true)
	end
	for index = 0, 4 do -- Pfeile zum Eingang
		for side = -1, 1, 2 do
			v:Put(2.2, 0.12, 0.5, side * 0.8, 0.64, 2.2 + index * 2.2, violet, true, 0, side * 35)
		end
	end
	-- Energiezaun
	fence(v, pen, 6.4, function(frame, index)
		v:Box(vec(1.9, 1.2, 1.9), frame * at(0, 0.6, 0), white)
		v:Box(vec(1.3, 4.2, 1.3), frame * at(0, 2.8, 0), hull)
		v:Box(vec(0.4, 3.2, 1.42), frame * at(0, 2.9, 0), if index % 2 == 0 then cyan else pink, true)
		v:Box(vec(1.8, 0.5, 1.8), frame * at(0, 4.9, 0), white)
		v:Box(Vector3.one * 0.95, frame * at(0, 6.1, 0) * rot(45, 0, 45), if index % 2 == 0 then cyan else pink, true)
		v:Box(vec(0.8, 1.2, 1.9), frame * at(0, 1.6, 0) * rot(0, 45, 0), dark)
	end, function(frame, length, index)
		for line = 0, 3 do
			v:Box(vec(length - 1, 0.17, 0.17), frame * at(0, 1.2 + line * 0.95, 0), if (line + index) % 2 == 0 then cyan else violet, true)
		end
		for cell = 0, 2 do -- Wabenmuster
			local center = frame * at((cell - 1) * (length - 1.4) / 3, 2.6, 0)
			for part = 0, 5 do
				v:Box(vec(0.84, 0.13, 0.13), center * rot(0, 0, part * 60) * at(0, 0.7, 0), if cell == 1 then pink else cyan, true)
			end
		end
		v:Box(vec(length, 0.5, 0.8), frame * at(0, 0.25, 0), hull)
	end)
	-- Portalring
	pen.SignY = 10.6
	v:Group("Gate", at(0, 0, 0))
	for index = 0, 19 do
		local a = -128 + index / 19 * 256
		local frame = at(0, 9.4, 0.7) * rot(0, 0, a) * at(0, 9.2, 0)
		v:Box(vec(2.6, 1.5, 2), frame, if index % 2 == 0 then white else hull)
		v:Box(vec(2.3, 0.4, 2.2), frame * at(0, -0.6, 0), if index % 4 < 2 then cyan else pink, true)
		if index % 5 == 2 then
			v:Spike(frame * at(0, 0.6, 0), 1.8, 0.9, violet, cyan, true)
			v:Box(vec(1.4, 0.8, 2.5), frame * at(0, 0.3, 0), dark)
		end
	end
	for side = -1, 1, 2 do
		v:Put(4.4, 1.6, 4, side * (GAP + 1.5), 1.2, 0.7, hull)
		v:Put(4.6, 0.3, 4.2, side * (GAP + 1.5), 1.7, 0.7, cyan, true)
		v:Put(1.6, 7.6, 1.6, side * (GAP + 2.6), 5, 0.7, white, false, 0, 0, side * 8)
		v:Put(0.9, 0.5, 5, side * 7.6, 10.6, 0.7, dark)
	end
	v:Put(17, 0.6, 1, 0, 8.2, 0.7, hull)
	v:Put(17, 0.6, 1, 0, 13, 0.7, hull)
	v:Group("OrbitPortal", at(0, 9.4, 1.9) * rot(90, 0, 0), 0.08)
	for index = 0, 11 do
		v:Box(vec(1.8, 0.35, 0.35), at(0, 9.4, 1.9) * rot(0, 0, index * 30) * at(0, 10.9, 0), if index % 3 == 0 then WHITE elseif index % 3 == 1 then pink else violet, true)
	end
	each(v, pen.Nests, function(frame, index)
		drum(v, frame * at(0, 0.15, 0), 1.9, 0.6, white) -- Brutkapsel
		drum(v, frame * at(0, 0.3, 0), 1.5, 0.5, if index % 2 == 0 then cyan else pink, true)
		for prong = 0, 3 do
			K.Horn(v, {
				(frame * rot(0, prong * 90 + 45, 0) * at(0, 0.3, -1.9)).Position,
				(frame * rot(0, prong * 90 + 45, 0) * at(0, 1.4, -2.3)).Position,
				(frame * rot(0, prong * 90 + 45, 0) * at(0, 2.1, -1.8)).Position,
			}, 3, 0.45, 0.25, hull, white, cyan, true)
		end
	end)
	each(v, pen.Slots, function(frame, index)
		drum(v, frame * at(0, 0.04, 0), 2.9, 0.2, hull)
		drum(v, frame * at(0, 0.05, 0), 2.6, 0.24, if index % 2 == 0 then cyan else violet, true)
		drum(v, frame * at(0, 0.06, 0), 2.3, 0.3, dark)
		v:Box(vec(1.2, 0.34, 1.2), frame * at(0, 0.06, 0) * rot(0, 45, 0), if index % 2 == 0 then cyan else violet, true)
	end)
	-- Rakete auf der Startrampe
	v:Group("Decor", at(0, 0, 0))
	local z = pen.Back + 0.8
	drum(v, at(0, 0.9, z), 5.4, 0.8, hull)
	drum(v, at(0, 1.3, z), 4.8, 0.3, cyan, true)
	drum(v, at(0, 1.5, z), 4.4, 0.4, dark)
	for index = 0, 8 do
		local r = ({ 1.5, 2, 2.3, 2.4, 2.4, 2.3, 2.1, 1.8, 1.4 })[index + 1]
		drum(v, at(0, 4 + index * 1.5, z), r, 1.55, if index == 2 or index == 6 then pink else white)
	end
	cone(v, at(0, 16.7, z), 1.3, 3, 4, function()
		return pink
	end)
	v:Spike(at(0, 19.5, z), 1.8, 0.4, cyan, WHITE, true)
	for index = 0, 3 do
		local turn = at(0, 0, z) * rot(0, index * 90 + 45, 0)
		v:Box(vec(0.5, 3.6, 2.4), turn * at(0, 4, -2.9) * rot(20, 0, 0), pink)
		v:Box(vec(0.6, 2, 1.4), turn * at(0, 2.8, -4) * rot(20, 0, 0), violet)
		v:Box(vec(0.7, 0.4, 1.5), turn * at(0, 1.9, -4.3), cyan, true)
	end
	for index = 0, 1 do
		drum(v, at(0, 9 + index * 2.9, z - 2.2) * rot(90, 0, 0), 1 - index * 0.2, 0.7, hull)
		drum(v, at(0, 9 + index * 2.9, z - 2.35) * rot(90, 0, 0), 0.7 - index * 0.14, 0.7, cyan, true)
	end
	cone(v, at(0, 3.2, z) * rot(180, 0, 0), 1.2, 1.9, 3, function(index)
		return if index == 0 then rgb(255, 170, 60) else rgb(255, 230, 120)
	end, true)
	pen.Solid(vec(9, 16, 9), at(0, 8, z))
	-- Startturm
	for level = 0, 5 do
		local y = 2.4 + level * 2.1
		for corner = 0, 3 do
			v:Put(0.34, 2.1, 0.34, -7.4 + (corner % 2) * 1.8, y, z - 0.9 + corner // 2 * 1.8, white)
		end
		beam(v, vec(-7.4, y - 1, z - 0.9), vec(-5.6, y + 1, z - 0.9), 0.2, pink)
		v:Put(2.2, 0.3, 2.2, -6.5, y + 1, z, hull)
	end
	v:Put(3.6, 0.5, 1, -4, 11.6, z, pink)
	pen.Solid(vec(2.4, 12, 2.4), at(-6.5, 6, z))
	-- Satellitenschüssel und Roboter
	local dish = at(pen.Half - 7, 0.6, z)
	v:Box(vec(2.6, 1.2, 2.6), dish * at(0, 0.6, 0), hull)
	v:Box(vec(0.8, 4, 0.8), dish * at(0, 3, 0), white)
	local bowl = dish * at(0, 5.6, 0) * rot(-58, 20, 0)
	for ring = 0, 3 do
		drum(v, bowl * at(0, ring * 0.45, 0), 1.2 + ring * 0.75, 0.46, if ring % 2 == 0 then white else hull)
	end
	drum(v, bowl * at(0, 1.6, 0), 2.7, 0.4, violet, true)
	v:Spike(bowl * at(0, 1.4, 0), 2.6, 0.5, white, pink, true)
	pen.Solid(vec(3, 6, 3), dish * at(0, 3, 0))
	local bot = vec(-pen.Half + 7, 0.6, z)
	v:Box(vec(2.6, 2.2, 2), CFrame.new(bot + vec(0, 2.6, 0)), white)
	v:Box(vec(2.2, 1.7, 1.8), CFrame.new(bot + vec(0, 4.8, 0)), hull)
	v:Box(vec(1.7, 0.7, 0.3), CFrame.new(bot + vec(0, 4.9, -0.9)), cyan, true)
	v:Box(vec(1.2, 0.8, 0.3), CFrame.new(bot + vec(0, 2.7, -1)), pink, true)
	v:Box(vec(0.2, 1, 0.2), CFrame.new(bot + vec(0, 6.1, 0)), white)
	v:Box(Vector3.one * 0.5, CFrame.new(bot + vec(0, 6.8, 0)), pink, true)
	for side = -1, 1, 2 do
		v:Box(vec(0.6, 2, 0.8), CFrame.new(bot + vec(side * 1.7, 2.7, 0)) * rot(0, 0, side * 14), hull)
		v:Box(vec(0.8, 1.6, 1.4), CFrame.new(bot + vec(side * 0.7, 0.8, 0)), dark)
	end
	pen.Solid(vec(3.4, 6, 2.4), CFrame.new(bot + vec(0, 3, 0)))
	-- Planeten kreisen um die Rakete
	v:Group("OrbitPlanets", at(0, 14, z), 0.05)
	for index, tone in { rgb(255, 170, 70), rgb(80, 170, 255), rgb(255, 100, 140), rgb(130, 235, 150) } do
		local spot = (at(0, 12 + index * 1.4, z) * rot(0, index * 90, 0) * at(0, 0, -7 - index * 0.5)).Position
		local size = 1.6 + index % 3 * 0.5
		K.Ball(v, spot.X, spot.Y, spot.Z, size, size, size, tone)
		v:Dots(CFrame.new(spot) * rot(20, 0, 16), size * 0.95, 12, 0.34, if index % 2 == 0 then cyan else pink, true)
	end
end

return Shapes
