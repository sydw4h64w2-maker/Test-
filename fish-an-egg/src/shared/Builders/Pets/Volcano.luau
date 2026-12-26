--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local HOT, GLOW = rgb(255, 110, 20), rgb(255, 225, 110)

local Pets: { [string]: K.Build } = {}

-- Feuersalamander: flacher, geschlängelter Körper mit Leuchtflecken
function Pets.Salamander(v, c)
	local spine = { vec(0.2, 0.85, -1.6), vec(-0.9, 0.95, -0.2), vec(0.9, 0.95, 1.2), vec(0.1, 0.7, 2.3) }
	K.Tube(v, spine, 9, function(t)
		return 1.15 + math.sin(t * math.pi) * 0.3 - t * 0.3
	end, function()
		return c.P
	end)
	v:Path(spine, 8, function(frame, t, index)
		v:Box(vec(0.55, 0.5, 0.16), K.Along(frame.Position + vec(0, 0.62 - t * 0.1, 0), frame.UpVector) * rot(0, 0, 45), c.A, true)
		v:Two(0.12, 0.26, 0.3, 0.55 + frame.Position.X * 0, frame.Position.Y, frame.Position.Z, c.A, index % 2 == 0)
	end)
	for _, info in { { "LegFL", -1, -1.0 }, { "LegFR", 1, -1.0 }, { "LegBL", -1, 1.5 }, { "LegBR", 1, 1.5 } } :: { { any } } do
		local side, z = info[2], info[3]
		v:Group(info[1], at(side * 0.5, 0.9, z))
		K.Tube(v, { vec(side * 0.45, 0.9, z), vec(side * 1.35, 0.95, z), vec(side * 1.5, 0.2, z - 0.2) }, 4, function(t)
			return 0.5 - t * 0.1
		end, function()
			return c.P
		end)
		for toe = -1, 1 do
			v:Box(vec(0.17, 0.16, 0.6), at(side * 1.5, 0.09, z - 0.25) * rot(0, toe * -30, 0) * at(0, 0, -0.25), c.P)
			v:Box(vec(0.24, 0.2, 0.2), at(side * 1.5, 0.11, z - 0.25) * rot(0, toe * -30, 0) * at(0, 0, -0.55), c.A, true)
		end
	end
	v:Group("Head", at(0.1, 1.1, -1.7))
	K.Ball(v, 0.1, 1.35, -2.5, 1.9, 1.15, 1.8, c.P)
	v:Put(1.5, 0.12, 0.14, 0.1, 1.15, -3.36, K.Ink)
	v:Put(1.4, 0.25, 1.4, 0.1, 0.9, -2.5, c.S)
	v:Mirror(function()
		K.Ball(v, 0.68, 1.95, -2.5, 0.7, 0.7, 0.7, c.P)
		for index = 0, 2 do -- Flammenkiemen
			v:Feather(at(0.9, 1.4 + index * 0.22, -1.9) * rot(20, 0, -100 + index * 28), 1.2 - index * 0.1, 0.32, c.A, GLOW, true)
		end
	end)
	K.Eyes(v, at(0, 1.98, -2.88), 0.68, 0.42, GLOW, "slit")
	v:Group("Tail", at(0.1, 0.8, 2.2))
	K.Tube(v, { vec(0.1, 0.75, 2.2), vec(-0.2, 0.6, 3.6), vec(1.6, 0.9, 4.2), vec(1.9, 2.2, 3.7) }, 8, function(t)
		return 0.85 - t * 0.5
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, 0.12)
	end)
	K.Flame(v, 1.8, 2.1, 3.8, 1.0, HOT, GLOW)
	v:Group()
end

-- Glut-Keiler: Rammbock mit Hauern, brennender Rückenkamm
function Pets.EmberBoar(v, c)
	K.Ball(v, 0, 2.3, 0.4, 2.3, 2.4, 3.6, c.P)
	K.Ball(v, 0, 2.9, -0.7, 2.2, 2.3, 2.0, c.P)
	K.Coat(v, 0, 2.5, 0.2, 2.4, 2.4, 3.8, 7, 11, 0.6, c.P, c.S, 10, function(_, y)
		return y > -0.4 and y < 0.86
	end)
	for index = 0, 9 do -- Kamm
		local t = index / 9
		local y = 4.0 - t * 0.7 - math.max(0, 0.2 - t) * 1.5
		v:Feather(at((index % 2 - 0.5) * 0.24, y, -1.4 + t * 3.1) * rot(26, 90, 0) * rot(0, 0, 0), 1.35 - t * 0.5, 0.5, HOT, GLOW, true)
	end
	K.FourLegs(v, 0.7, 1.9, -0.9, 1.6, 0.9, 0.42, c.P, shade(c.P, -0.3), "hoof", c.A)
	v:Group("Head", at(0, 2.7, -1.4))
	K.Ball(v, 0, 2.5, -2.0, 1.9, 1.9, 1.7, c.P)
	for index = 0, 2 do
		v:Put(1.35 - index * 0.13, 1.1 - index * 0.12, 0.5, 0, 2.1 - index * 0.08, -2.7 - index * 0.45, shade(c.P, index * 0.06))
	end
	v:Put(1.25, 0.9, 0.22, 0, 1.95, -3.95, c.S)
	v:Two(0.24, 0.36, 0.1, 0.27, 1.98, -4.06, HOT, true)
	v:Put(0.9, 0.24, 1.2, 0, 1.45, -3.1, shade(c.P, -0.25))
	K.Eyes(v, at(0, 2.75, -2.76), 0.58, 0.34, c.A, "angry", c.Dark)
	v:Mirror(function()
		K.Horn(v, { vec(0.6, 1.5, -3.3), vec(1.6, 1.3, -3.7), vec(1.4, 2.9, -4.2) }, 7, 0.42, 0.16, K.Bone, shade(K.Bone, -0.08), K.White)
		K.Horn(v, { vec(0.65, 1.9, -2.9), vec(1.4, 1.9, -3.0), vec(1.35, 2.7, -3.1) }, 4, 0.3, 0.14, K.Bone, K.Bone, K.White)
		v:Feather(at(0.75, 3.2, -1.8) * rot(-10, 0, -50), 1.05, 0.62, c.P, c.S)
	end)
	v:Group("Tail", at(0, 2.8, 2.1))
	K.Horn(v, { vec(0, 2.8, 2.1), vec(0.5, 3.4, 2.7), vec(0.6, 2.5, 3.0), vec(0, 2.4, 2.8) }, 6, 0.24, 0.2, c.P, c.S, c.A, true)
	v:Group()
	for index = 0, 5 do -- Glutrisse an den Flanken
		v:Two(0.12, 0.14, 0.6, 1.16, 2.0 + noise(index, 1) * 0.8, -0.3 + index * 0.36, c.A, true, index % 2 * 60 - 30)
	end
end

-- Magmagolem: Felsbrocken, Vulkan auf dem Rücken, Fäuste wie Hämmer
function Pets.MagmaGolem(v, c)
	local function rock(x: number, y: number, z: number, size: number, seed: number)
		for index = 0, 6 do
			local s = size * (0.5 + noise(index, seed) * 0.35)
			v:Box(vec(s * 1.1, s, s * 1.05), at(x + (noise(index, seed, 1) - 0.5) * size * 0.55, y + (noise(index, seed, 2) - 0.5) * size * 0.5, z + (noise(index, seed, 3) - 0.5) * size * 0.55) * rot(noise(index, seed, 4) * 60, noise(index, seed, 5) * 90, noise(index, seed, 6) * 60), if index % 3 == 0 then c.S else shade(c.P, (index % 2) * 0.1))
		end
		v:Box(vec(size * 0.72, size * 0.72, size * 0.72), at(x, y, z) * rot(20, 45, 10), HOT, true)
	end
	rock(0, 3.9, 0.1, 2.5, 1)
	rock(0, 4.7, 0.6, 2.7, 2)
	rock(0, 2.4, 0, 1.9, 3)
	v:Put(1.1, 1.1, 0.5, 0, 3.7, -1.75, c.S, false, 0, 0, 45) -- glühender Kern
	v:Put(0.8, 0.8, 0.56, 0, 3.7, -1.8, HOT, true, 0, 0, 45)
	v:Put(0.45, 0.45, 0.6, 0, 3.7, -1.84, GLOW, true, 0, 0, 45)
	for layer = 0, 5 do -- Vulkan
		local r = 1.9 - layer * 0.21
		v:Put(r, 0.42, r, 0, 5.4 + layer * 0.36, 0.9, if layer % 2 == 0 then c.P else c.S, false, 0, layer * 17)
	end
	v:Put(0.75, 0.3, 0.75, 0, 7.5, 0.9, GLOW, true)
	for index = 0, 5 do
		v:Box(vec(0.24, 1.5 + noise(index, 9) * 0.6, 0.14), at(0, 6.7, 0.9) * rot(0, index * 60 + 20, 0) * at(0, -0.1, -0.72) * rot(26, 0, 0), HOT, true)
	end
	K.Flame(v, 0, 7.5, 0.9, 0.9, rgb(120, 100, 110), rgb(70, 60, 72))
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		local side = info[2]
		v:Group(info[1], at(side * 0.9, 2.2, 0))
		rock(side * 1.0, 1.35, 0, 1.3, 4)
		v:Put(1.5, 0.7, 1.8, side * 1.1, 0.35, -0.15, c.P, false, 0, side * -6)
		for toe = -1, 1 do
			v:Put(0.42, 0.42, 0.4, side * 1.1 + toe * 0.48, 0.26, -1.1, c.S)
		end
	end
	for _, side in { -1, 1 } do
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.9, 5.0, 0))
		rock(side * 2.35, 5.1, 0, 1.7, 5)
		rock(side * 2.9, 3.6, -0.2, 1.2, 6)
		local big = if side > 0 then 2.3 else 1.8
		rock(side * 3.0, 2.0, -0.6, big, 7)
		for finger = -1, 1 do
			v:Put(big * 0.3, big * 0.42, big * 0.34, side * 3.0 + finger * big * 0.32, 1.7, -0.6 - big * 0.55, c.S)
		end
	end
	v:Group("Head", at(0, 5.0, -1.2))
	v:Put(2.1, 1.3, 1.6, 0, 5.4, -1.9, c.S)
	v:Put(1.8, 1.5, 1.4, 0, 5.4, -1.9, shade(c.S, 0.08))
	v:Put(2.3, 0.45, 0.9, 0, 5.95, -2.4, shade(c.P, 0.05), false, 10)
	v:Put(1.8, 0.6, 1.5, 0, 4.7, -2.1, shade(c.P, -0.1))
	for _, side in { -1, 1 } do
		K.Horn(v, { vec(side * 0.9, 5.9, -1.8), vec(side * 1.5, 6.5, -1.9), vec(side * 1.4, 7.2, -2.2) }, 4, 0.5, 0.2, c.P, c.S, HOT, true)
	end
	K.Eyes(v, at(0, 5.45, -2.74), 0.52, 0.5, GLOW, "angry", c.P)
	v:Put(1.4, 0.24, 0.3, 0, 5.0, -2.76, HOT, true)
	for index = -1, 1 do
		v:Put(0.24, 0.36, 0.3, index * 0.42, 4.98, -2.82, c.P)
	end
	v:Group()
end

-- Zerberus: drei Hundeköpfe, jeder mit eigenem Ausdruck, Kettenhalsband
function Pets.Cerberus(v, c)
	K.Tube(v, { vec(0, 2.9, -1.1), vec(0, 2.5, 0.5), vec(0, 2.4, 1.8) }, 6, function(t)
		return 2.3 - t * 0.95
	end, function()
		return c.P
	end)
	K.Coat(v, 0, 2.8, -0.2, 2.5, 2.2, 3.2, 6, 11, 0.55, c.P, c.S, 9, function(_, y)
		return y > -0.2
	end)
	for index = 0, 3 do -- glühende Rippen
		v:Two(0.12, 1.0, 0.16, 0.98 - index * 0.07, 2.3, 0.3 + index * 0.38, c.A, true, 14)
	end
	K.FourLegs(v, 0.8, 2.4, -1.0, 1.7, 1.05, 0.55, c.P, shade(c.P, -0.2), "paw", c.A)
	for number, side in { 0, -1, 1 } do
		local root = vec(side * 0.7, 3.2, -1.0)
		local top = vec(side * 1.75, 4.5 - math.abs(side) * 0.7, -2.0 + math.abs(side) * 0.35)
		v:Group(if number == 1 then "Head" else `Head{number}`, CFrame.new(root))
		K.Tube(v, { root, (root + top) / 2 + vec(0, 0.3, 0.1), top }, 3, function()
			return 1.05
		end, function()
			return c.P
		end)
		K.Ruff(v, K.Along((root + top) / 2, top - root), 0.6, 0.6, 9, 0.3, rgb(95, 90, 100), rgb(140, 135, 150), 60)
		for link = 0, 5 do
			v:Box(vec(0.2, 0.3, 0.2), K.Along((root + top) / 2, top - root) * rot(0, link * 60, 0) * at(0, -0.1, -0.7), if link % 2 == 0 then K.Gold else c.A, link % 2 == 1)
		end
		local face = CFrame.new(top) * rot(if number == 1 then 6 else 0, side * -30, side * -8)
		v:Box(vec(1.25, 1.1, 1.2), face, c.P)
		v:Box(vec(1.05, 1.25, 1.0), face, shade(c.P, 0.08))
		K.Jaws(v, face * at(0, -0.12, -0.5), 0.85, 0.75, 1.15, c.P, c.S, HOT, 4, 0.24, if number == 1 then 28 elseif number == 2 then 6 else 16, true)
		v:Box(vec(0.4, 0.26, 0.2), face * at(0, 0.18, -1.66), K.Ink)
		K.Eyes(v, face * at(0, 0.26, -0.62), 0.36, 0.3, if number == 1 then GLOW else c.A, "angry", c.S)
		for ear = -1, 1, 2 do
			if number == 2 then -- Schlappohren
				v:Box(vec(0.24, 0.85, 0.5), face * at(ear * 0.7, 0.1, 0.1) * rot(0, 0, ear * 16), c.S)
			else
				v:Spike(face * at(ear * 0.42, 0.5, 0.2) * rot(8, 0, ear * -14), 0.95, 0.46, c.P, c.S)
			end
		end
		if number == 1 then
			for index = -1, 1 do
				v:Spike(face * at(index * 0.3, 0.6, -0.1) * rot(18, 0, index * -14), 0.9 - math.abs(index) * 0.2, 0.24, HOT, GLOW, true)
			end
		end
	end
	v:Group("Tail", at(0, 2.6, 2.1)) -- Schwanz ist eine Schlange
	K.Tube(v, { vec(0, 2.6, 2.0), vec(0, 3.0, 3.8), vec(-0.8, 4.6, 3.6), vec(0.6, 5.2, 2.8) }, 10, function(t)
		return 0.55 - t * 0.15
	end, function(index)
		return if index % 2 == 0 then c.S else c.P
	end)
	K.Ball(v, 0.5, 5.2, 2.6, 0.75, 0.55, 0.85, c.S)
	K.Eyes(v, at(0.5, 5.35, 2.18), 0.2, 0.18, GLOW, "slit")
	v:Group()
end

-- Magmadrache: der einzige klassische Drache im Spiel. Zweibeinig, Flügel hoch, Plattenpanzer
function Pets.MagmaDragon(v, c)
	K.Tube(v, { vec(0, 2.6, 0.9), vec(0, 3.4, 0.4), vec(0, 4.6, -0.5) }, 6, function(t)
		return 2.3 - math.abs(t - 0.4) * 0.9
	end, function()
		return c.P
	end)
	for row = 0, 7 do -- Bauchplatten mit Glutfugen
		local t = row / 7
		v:Put(1.5 - math.abs(t - 0.4) * 0.7, 0.34, 0.4, 0, 2.2 + t * 2.7, -0.35 - math.sin(t * 2.2) * 0.62, if row % 2 == 0 then c.S else shade(c.S, 0.2), false, 20 - t * 45)
		v:Put(1.1, 0.1, 0.42, 0, 2.4 + t * 2.7, -0.34 - math.sin(t * 2.2 + 0.1) * 0.62, GLOW, true, 20 - t * 45)
	end
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		local side = info[2]
		K.Leg(v, info[1], vec(side * 1.0, 2.8, 0.8), vec(side * 1.35, 0, 0.3), 0.75, 1.5, 0.75, c.P, shade(c.P, -0.15), "paw", K.Bone)
		v:Group(info[1] .. "b", at(side * 1.0, 2.8, 0.8))
		for index = 0, 2 do
			v:Put(0.24, 0.65, 0.7, side * (1.72 + index * 0.03), 2.6 - index * 0.5, 0.85 + index * 0.1, shade(c.P, 0.15), false, 0, 0, side * 14)
		end
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.0, 4.2, -0.6))
		K.Tube(v, { vec(side * 1.0, 4.2, -0.6), vec(side * 1.8, 3.6, -0.9), vec(side * 1.3, 3.4, -2.0) }, 4, function(t)
			return 0.75 - t * 0.25
		end, function()
			return c.P
		end)
		for claw = -1, 1 do
			v:Spike(at(side * 1.3 + claw * 0.2, 3.35, -2.1) * rot(-115, claw * 16, 0), 0.65, 0.22, c.S, K.Bone)
		end
	end
	v:Group()
	K.Ridge(v, { vec(0, 6.6, -0.3), vec(0, 5.4, 1.2), vec(0, 3.2, 1.8) }, 7, function(t)
		return 1.0 + math.sin(t * math.pi) * 0.5
	end, 0.52, c.Dark, HOT, true, 58)
	v:Group("Head", at(0, 4.9, -0.7))
	local neck = { vec(0, 4.7, -0.5), vec(0, 5.8, -0.6), vec(0, 6.9, -1.4) }
	K.Tube(v, neck, 5, function(t)
		return 1.5 - t * 0.3
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, 0.08)
	end)
	v:Path(neck, 5, function(frame, _, index, length)
		v:Box(vec(0.85, length * 0.7, 0.2), frame * at(0, 0, -0.68), if index % 2 == 0 then c.S else HOT, index % 2 == 1)
	end)
	K.Ball(v, 0, 7.1, -1.9, 1.8, 1.45, 1.8, c.P)
	K.Jaws(v, at(0, 7.0, -2.4), 1.45, 1.2, 1.9, c.P, c.S, HOT, 5, 0.34, 26, true)
	v:Two(0.34, 0.3, 0.4, 0.34, 7.6, -4.0, shade(c.P, 0.2))
	v:Two(0.16, 0.12, 0.1, 0.34, 7.62, -4.22, GLOW, true)
	K.Eyes(v, at(0, 7.45, -2.78), 0.58, 0.4, GLOW, "angry", c.Dark)
	v:Mirror(function()
		K.Horn(v, { vec(0.6, 7.6, -1.5), vec(1.6, 8.2, -0.8), vec(1.5, 9.3, 0.2), vec(0.9, 9.7, 0.0) }, 9, 0.52, 0.16, c.Dark, shade(c.Dark, 0.18), HOT, true)
		v:Spike(at(0.85, 7.0, -1.4) * rot(58, 0, -56), 1.1, 0.34, c.Dark, HOT, true)
		v:Spike(at(0.75, 6.5, -1.5) * rot(66, 0, -80), 0.8, 0.28, c.Dark, HOT, true)
	end)
	v:Group()
	K.BatWing(v, vec(0.9, 4.9, 0.7), vec(2.4, 7.9, 0.9), 4.1, 34, 168, shade(c.S, -0.35), c.S, c.Dark, GLOW, true)
	v:Group("Tail", at(0, 2.7, 1.5))
	local tail = { vec(0, 2.7, 1.4), vec(0, 0.8, 3.2), vec(1.6, 0.5, 5.0), vec(3.0, 1.8, 4.4) }
	K.Tube(v, tail, 11, function(t)
		return 1.6 - t * 1.15
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, 0.08)
	end)
	K.Ridge(v, { tail[1] + vec(0, 0.6, 0.2), tail[2] + vec(0, 0.7, 0), tail[3] + vec(0, 0.3, 0), tail[4] }, 9, function(t)
		return 0.95 - t * 0.4
	end, 0.36, c.Dark, HOT, true, 40)
	for ray = 0, 5 do -- Keule am Schwanzende
		v:Spike(at(2.75, 1.8, 4.45) * rot(ray * 60, 0, 0) * rot(0, 0, -30), 0.95, 0.4, c.Dark, GLOW, true)
	end
	v:Group()
	K.Orbit(v, "Lava", 2.0, 4.0, 9, 0.08, rot(-10, 0, 6), function(frame, index)
		local size = 0.42 + index % 3 * 0.12
		v:Box(Vector3.one * size, frame * rot(index * 30, 45, 20), c.P)
		v:Box(vec(size * 1.1, size * 0.4, size * 1.1), frame * rot(index * 30, 45, 20), HOT, true)
	end)
end

-- Infernofürst: Dämon mit brennenden Schwingen, Flammenschwert und Schweberauch statt Beinen
function Pets.InfernoLord(v, c)
	for ring = 0, 7 do -- Feuerwirbel statt Beinen
		local t = ring / 7
		local r = 0.35 + t * 0.85
		for index = 0, 5 do
			local frame = at(math.sin(t * 5) * 0.4 * (1 - t), 0.3 + t * 2.6, 0.3 * (1 - t)) * rot(0, index * 60 + ring * 22, 0) * at(0, 0, -r * 0.7)
			v:Box(vec(r * 0.85, 0.5, 0.4), frame * rot(0, 24, 0), if ring % 3 == 0 then GLOW elseif ring % 3 == 1 then HOT else c.P, ring % 3 < 2)
		end
	end
	K.Tube(v, { vec(0, 2.8, 0), vec(0, 3.8, 0), vec(0, 5.3, 0) }, 5, function(t)
		return 1.35 + t * 1.1
	end, function()
		return c.P
	end)
	v:Put(1.8, 0.4, 1.5, 0, 3.1, 0, c.S) -- Gürtel mit Schädel
	K.Ball(v, 0, 3.05, -0.85, 0.75, 0.7, 0.5, K.Bone)
	v:Two(0.18, 0.2, 0.12, 0.16, 3.1, -1.1, HOT, true)
	v:Two(0.85, 0.7, 0.36, 0.5, 5.0, -1.0, shade(c.P, 0.1), false, 0, 0, 6)
	for index = 0, 2 do
		v:Two(0.4, 0.26, 0.26, 0.26, 3.65 + index * 0.33, -0.82 - index * 0.07, shade(c.P, 0.1))
	end
	for index = 0, 6 do -- glühende Risse auf der Brust
		local spot = Sculpt.Bezier({ vec(-0.75, 5.5, 0), vec(0.4, 4.9, 0), vec(-0.3, 4.4, 0), vec(0.5, 3.9, 0) }, index / 6)
		v:Put(0.16, 0.4, 0.2, spot.X, spot.Y, -1.12 + (5.5 - spot.Y) * 0.12, GLOW, true, 0, 0, if index % 2 == 0 then 42 else -30)
	end
	v:Group("Head", at(0, 5.9, -0.2))
	K.Ball(v, 0, 6.7, -0.4, 1.45, 1.5, 1.4, c.P)
	v:Put(1.1, 0.5, 0.5, 0, 6.2, -1.0, shade(c.P, -0.2))
	v.Keep = true
	v:Put(0.95, 0.3, 0.2, 0, 6.35, -1.22, HOT, true)
	for index = -2, 2 do
		v:Spike(at(index * 0.2, 6.5, -1.3) * rot(180, 0, 0), 0.24, 0.16, K.Bone)
	end
	v.Keep = false
	K.Eyes(v, at(0, 6.85, -1.1), 0.36, 0.34, GLOW, "angry", c.S)
	v:Mirror(function() -- Widderartige, nach vorn gebogene Hörner
		K.Horn(v, { vec(0.6, 7.1, -0.4), vec(2.2, 7.2, 0), vec(2.4, 8.8, -0.4), vec(1.2, 9.5, -1.4) }, 11, 0.62, 0.18, c.S, shade(c.S, 0.18), GLOW, true)
		v:Spike(at(0.7, 6.6, -0.3) * rot(20, 0, -80), 0.9, 0.36, c.P, c.S)
	end)
	for index = 0, 6 do -- Flammenhaar
		v:Feather(at((index - 3) * 0.2, 7.2, -0.1) * rot(34, 0, (index - 3) * -10), 2.0 - math.abs(index - 3) * 0.24, 0.42, HOT, GLOW, true)
	end
	for _, side in { -1, 1 } do
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.4, 5.4, 0))
		K.Ball(v, side * 1.65, 5.5, 0, 1.4, 1.2, 1.4, c.S)
		for index = -1, 1 do
			v:Spike(at(side * 1.75, 5.9, index * 0.42) * rot(index * 24, 0, side * -30), 1.1, 0.4, c.S, HOT, true)
		end
		local hand = if side > 0 then vec(2.5, 3.9, -1.7) else vec(-2.7, 4.3, -1.3)
		K.Tube(v, { vec(side * 1.7, 5.2, 0), vec(side * 2.7, 4.2, 0.2), hand }, 5, function(t)
			return 0.95 - t * 0.2
		end, function(index)
			return if index > 3 then c.S else c.P
		end)
		K.Ball(v, hand.X, hand.Y, hand.Z, 0.85, 0.85, 0.85, shade(c.P, -0.1))
		if side > 0 then -- Flammenschwert
			local grip = CFrame.new(hand) * rot(-24, 0, -16)
			v:Box(vec(0.26, 1.5, 0.26), grip, c.S)
			v:Box(vec(1.9, 0.34, 0.45), grip * at(0, 0.8, 0), K.Gold)
			v:Box(vec(0.5, 0.5, 0.55), grip * at(0, 0.8, 0) * rot(0, 0, 45), HOT, true)
			for index = 0, 9 do
				local w = 0.95 - index * 0.06
				v:Box(vec(w, 0.55, 0.26), grip * at(math.sin(index * 1.3) * 0.14, 1.2 + index * 0.48, 0), if index % 2 == 0 then HOT else shade(HOT, 0.2), true)
				v:Box(vec(w * 0.4, 0.55, 0.32), grip * at(math.sin(index * 1.3) * 0.14, 1.2 + index * 0.48, 0), GLOW, true)
			end
			v:Spike(grip * at(0, 5.8, 0), 0.8, 0.5, HOT, GLOW, true)
		else -- Feuerball
			K.Flame(v, hand.X, hand.Y + 0.8, hand.Z, 1.5, HOT, GLOW)
		end
	end
	v:Group("WingR", at(0.8, 5.4, 0.8)) -- Schwingen nur aus Knochen und Feuer
	for finger = 0, 4 do
		local turn = math.rad(20 + finger * 32)
		local out = vec(math.sin(turn), math.cos(turn), 0)
		local tip = vec(1.6, 6.7, 1.2) + out * (4.3 - finger * 0.45) + vec(0, 0, 0.5)
		K.Horn(v, { vec(0.8, 5.4, 0.8), vec(1.6, 6.7, 1.2) + out * 1.4, tip }, 8, 0.4, 0.16, c.S, shade(c.S, 0.15), GLOW, true)
		for index = 1, 5 do
			local spot = Sculpt.Bezier({ vec(0.8, 5.4, 0.8), vec(1.6, 6.7, 1.2) + out * 1.4, tip }, index / 5.4)
			for flick = -1, 1, 2 do
				v:Feather(CFrame.new(spot + vec(0, 0, 0.12)) * rot(0, 0, -(math.deg(turn) + flick * 26)), 1.9 - index * 0.16, 0.5, if flick > 0 then HOT else c.P, GLOW, true)
			end
		end
	end
	v:MirrorGroup("WingL")
	v:Group()
	K.Orbit(v, "Skulls", 1.6, 4.0, 4, 0.08, rot(8, 0, -8), function(frame)
		v:Box(vec(0.75, 0.7, 0.7), frame, K.Bone)
		v:Box(vec(0.5, 0.3, 0.55), frame * at(0, -0.4, -0.05), shade(K.Bone, -0.12))
		v:Box(vec(0.2, 0.24, 0.14), frame * at(-0.18, 0, -0.34), HOT, true)
		v:Box(vec(0.2, 0.24, 0.14), frame * at(0.18, 0, -0.34), HOT, true)
		for index = 0, 2 do
			v:Box(Vector3.one * (0.5 - index * 0.13), frame * at(0, 0.45 + index * 0.3, 0.1) * rot(0, index * 40, 0), if index == 0 then HOT else GLOW, true)
		end
	end)
end

return Pets
