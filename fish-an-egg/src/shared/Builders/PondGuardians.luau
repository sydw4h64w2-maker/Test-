--!strict
-- Die grosse Figur hinter jedem Trainings-Teich, eine Funktion je Id aus Config/Ponds.luau, dazu Podest und Leuchtwürfel.
-- Ursprung der Figur ist die Oberseite des Podests, sie schaut nach -Z zum Spieler. Platz: X ±11, Z -7 bis 8, Höhe bis 21.
local K = require(script.Parent.PetParts)
local Kit = require(script.Parent.ShapeKit)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
-- Stone/Glow: Podest und Leuchtkante. Rings: so viele leuchtende Kreise schweben um die Figur
type Guardian = { Stone: Color3, Glow: Color3, Rings: number, Build: (v: S) -> () }

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local rot, shade, noise = Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local drum, cone, beam, group, ring = Kit.Drum, Kit.Cone, Kit.Beam, Kit.Group, Kit.Ring
local INK, GOLD = K.Ink, K.Gold
local SNOW = rgb(232, 238, 248)

local STAND = at(0, 2.8, 17.5) -- Oberseite des Podests

local Guardians: { [string]: Guardian } = {}

------------------------------------------------------------------- Bausteine

-- Krone, Fuss bei `frame`
local function crown(v: S, frame: CFrame, radius: number, gem: Color3)
	ring(10, radius, 0, function(spot, index)
		local place = frame * spot
		v:Box(vec(radius * 0.72, radius * 0.5, radius * 0.24), place * at(0, radius * 0.25, 0), GOLD)
		if index % 2 == 0 then
			v:Spike(place * at(0, radius * 0.45, 0) * rot(10, 0, 0), radius * 0.95, radius * 0.36, GOLD, gem, true)
		else
			v:Box(Vector3.one * radius * 0.2, place * at(0, radius * 0.26, -radius * 0.14) * rot(0, 0, 45), gem, true)
		end
	end)
end

-- Hand mit vier Fingern; die Finger zeigen entlang -Z des Rahmens nach unten gekrümmt
local function hand(v: S, frame: CFrame, size: number, color: Color3, nail: Color3, glow: boolean?)
	v:Box(vec(2, 1.5, 1.8) * size, frame, color)
	for finger = 0, 3 do
		local base = frame * at((finger - 1.5) * 0.56 * size, 0.2 * size, -0.9 * size)
		v:Box(vec(0.46, 0.55, 1.2) * size, base * rot(-14, 0, 0) * at(0, 0, -0.4 * size), shade(color, 0.08))
		v:Box(vec(0.42, 0.5, 1) * size, base * at(0, -0.55 * size, -1.05 * size) * rot(-68, 0, 0), color)
		v:Spike(base * at(0, -0.9 * size, -1.15 * size) * rot(195, 0, 0), 0.6 * size, 0.36 * size, nail, nail, glow)
	end
end

-- Schuppen oder Ziegel auf einer Walze um die Y-Achse
local function scales(v: S, frame: CFrame, rx: number, rz: number, rows: number, count: number, step: number, color: Color3)
	for row = 0, rows - 1 do
		for index = 0, count - 1 do
			local angle = (index + row % 2 * 0.5) / count * math.pi * 2
			v:Box(vec(rx * 5.4 / count, step * 1.25, 0.35), frame * at(math.sin(angle) * rx, row * step, -math.cos(angle) * rz) * CFrame.Angles(0, -angle, 0) * rot(-14, 0, 0), shade(color, noise(index, row) * 0.26 - 0.13))
		end
	end
end

------------------------------------------------------------------- 1: Sturmwolke

Guardians.Puddle = { Stone = rgb(104, 112, 134), Glow = rgb(120, 206, 255), Rings = 0, Build = function(v)
	local dark, mid, light = rgb(74, 86, 122), rgb(108, 124, 164), rgb(156, 174, 208)
	group(v, "GuardBody")
	K.Ball(v, 0, 9, 0, 14, 8, 8, mid)
	for index, puff in { { -6.4, 8.4, 0, 6.6 }, { 6.4, 8.4, 0, 6.6 }, { -4, 12, 1, 6.6 }, { 3.6, 12.4, 1, 7.4 }, { -0.4, 13.8, 1, 6 }, { -3.4, 6.2, 0.4, 5.4 }, { 3.4, 6.2, 0.4, 5.4 }, { -7.4, 11, 1.6, 4 }, { 7.6, 11.2, 1.6, 4 } } do
		K.Ball(v, puff[1], puff[2], puff[3], puff[4], puff[4] * 0.84, puff[4], ({ mid, light, dark })[index % 3 + 1])
	end
	-- grimmiges Gesicht
	group(v, "GuardFace")
	K.Eyes(v, at(0, 9.8, -4.1), 2.5, 2.3, rgb(255, 232, 80), "angry", dark)
	v:Put(4.6, 1.5, 0.5, 0, 6.9, -3.9, INK)
	for index = -2, 2 do
		v:Spike(at(index * 0.92, 7.6, -4.1) * rot(180, 0, 0), 0.9, 0.7, SNOW)
	end
	for _, side in { -1, 1 } do -- Wolkenfäuste
		K.Ball(v, side * 8.6, 4.6, -3.4, 3.8, 3.4, 3.8, light)
		for index = 0, 2 do
			K.Ball(v, side * 8.6 + (index - 1) * 1.1, 4.4, -5.2, 1.3, 1.5, 1.3, SNOW)
		end
	end
	group(v, "GuardBolts") -- Blitze
	for index, spot in { { -5.4, 4.6, -1 }, { 5.6, 4.6, -1 }, { -8.6, 8, 1 }, { 8.8, 8, 1 }, { 0.6, 4.4, 1.5 } } do
		local x, y, z = spot[1], spot[2], spot[3]
		local size = if index > 2 and index < 5 then 1.5 else 1
		local points = { vec(x, y, z), vec(x - 1.1 * size, y - 1.8 * size, z), vec(x + 0.5 * size, y - 1.9 * size, z), vec(x - 0.8 * size, y - 4 * size, z) }
		for part = 1, 3 do
			beam(v, points[part], points[part + 1], 0.8 * size - part * 0.14, if part == 3 then rgb(255, 250, 190) else rgb(255, 222, 60), true)
		end
	end
	for index = 1, 26 do
		v:Put(0.22, 1.3, 0.22, (noise(index, 11) - 0.5) * 13, 0.6 + noise(index, 12) * 4.4, (noise(index, 13) - 0.5) * 6, rgb(120, 206, 255), true)
	end
end }

------------------------------------------------------------------- 2: Badender Elefant

Guardians.Tub = { Stone = rgb(150, 106, 68), Glow = rgb(140, 226, 255), Rings = 0, Build = function(v)
	local skin, ear = rgb(134, 154, 196), rgb(255, 168, 192)
	group(v, "GuardBody")
	for _, x in { -3.4, 3.4 } do
		for _, z in { -2, 4 } do
			drum(v, at(x, 2.2, z), 1.9, 4.4, shade(skin, -0.08))
			for toe = -1, 1 do
				v:Put(0.9, 0.8, 0.5, x + toe, 0.5, z - 1.8, SNOW)
			end
		end
	end
	K.Ball(v, 0, 7, 1.4, 11, 9, 10.4, skin)
	K.Ball(v, 0, 11.2, -3, 8, 7.4, 6.8, shade(skin, 0.06))
	v:Put(8, 0.5, 6.4, 0, 11.2, 2, rgb(255, 92, 110))
	for index = -3, 3 do -- Badetuch
		v:Two(0.4, 3.6, 0.8, 5.35, 9, 2 + index * 0.86, if index % 2 == 0 then rgb(255, 92, 110) else SNOW)
	end
	group(v, "GuardEars")
	for _, side in { -1, 1 } do
		local base = at(side * 6.6, 11.4, -1.6) * rot(0, side * -20, side * 8)
		K.Ball(v, base.Position.X, base.Position.Y, base.Position.Z, 6.6, 7.6, 1.2, skin, false, base.Rotation)
		v:Box(vec(3.6, 4.8, 0.3), base * at(0, 0, -0.62), ear)
		v:Box(vec(4.8, 3, 0.3), base * at(0, 0, -0.6), ear)
	end
	group(v, "GuardFace")
	K.Eyes(v, at(0, 12, -6.3), 2.3, 1.7, rgb(110, 210, 255), "round")
	K.Tube(v, { vec(0, 10.4, -6), vec(0, 2, -9), vec(-9, 3, -11), vec(-7, 14.6, -8.4) }, 14, function(t)
		return 2.7 - t * 1.3
	end, function(index)
		return shade(skin, index % 2 * 0.12 - 0.04)
	end)
	for _, side in { -1, 1 } do
		K.Horn(v, { vec(side * 2, 9.2, -6), vec(side * 2.8, 6, -8.4), vec(side * 3.4, 8.4, -10.4) }, 7, 1.1, 0.4, K.Bone, shade(K.Bone, -0.08), SNOW)
	end
	group(v, "GuardSpray") -- Fontäne aus dem Rüssel
	for index = 0, 6 do
		local side = (index - 3) / 3
		K.Tube(v, { vec(-7, 14.4, -8.4), vec(-7 + side * 2, 21.4, -8.6), vec(-7 + side * 4.4, 15 - math.abs(side) * 3, -8.4) }, 6, function(t)
			return 0.55 - t * 0.2
		end, function(step)
			return if step % 2 == 0 then rgb(110, 214, 255) else rgb(204, 242, 255)
		end, true)
	end
	group(v, "GuardFoam") -- Schaumkrone
	for index = 1, 20 do
		local angle, far = index * 2.4, 3.4 * math.sqrt(noise(index, 21))
		local size = 1.4 + noise(index, 22) * 1.6
		K.Ball(v, math.cos(angle) * far, 15 - far * 0.3, -2.6 + math.sin(angle) * far * 0.8, size, size, size, if index % 4 == 0 then rgb(190, 230, 255) else SNOW)
	end
end }

------------------------------------------------------------------- 3: Froschkönig

Guardians.Lily = { Stone = rgb(124, 134, 146), Glow = rgb(150, 255, 110), Rings = 0, Build = function(v)
	local green, belly = rgb(88, 194, 62), rgb(226, 240, 150)
	group(v, "GuardBody")
	K.Ball(v, 0, 5.4, 1, 13, 9.6, 10, green)
	K.Ball(v, 0, 4.6, -1.6, 9, 7, 6.6, belly)
	for _, side in { -1, 1 } do
		K.Ball(v, side * 7.2, 3, 1.4, 5.2, 5.6, 7.4, shade(green, -0.12))
		for toe = -1, 1 do
			v:Put(1, 0.7, 3.4, side * 7 + toe * 1.4, 0.4, -4, shade(green, 0.1), false, 0, toe * -18, 0)
			K.Ball(v, side * 7 + toe * 1.95, 0.6, -5.7, 1.5, 1, 1.5, rgb(255, 190, 70))
		end
		K.Tube(v, { vec(side * 4.6, 7, -2.4), vec(side * 6, 4, -4), vec(side * 3.6, 0.8, -4.6) }, 6, function(t)
			return 2 - t * 0.5
		end, function(index)
			return shade(green, index % 2 * 0.07)
		end)
	end
	group(v, "GuardCape")
	for index = -5, 5 do -- roter Königsmantel
		v:Put(1.5, 9.6 - math.abs(index) * 0.4, 0.5, index * 1.36, 5.2, 6.3 - math.abs(index) * 0.3, if index % 2 == 0 then rgb(206, 36, 60) else rgb(232, 56, 78), false, 8, 0, 0)
	end
	ring(18, 5.8, 9.4, function(frame, index)
		K.Ball(v, frame.Position.X, frame.Position.Y - 0.3, frame.Position.Z * 0.8 + 1, 2.2, 1.6, 2.2, if index % 3 == 0 then INK else SNOW)
	end)
	group(v, "GuardHead")
	K.Ball(v, 0, 12.2, -0.6, 13.4, 6.6, 9.4, shade(green, 0.06))
	K.Ball(v, 0, 10.6, -1.6, 11, 3.6, 8.4, belly)
	v:Put(10.4, 0.36, 0.7, 0, 11.4, -5.4, rgb(40, 96, 36))
	v:Two(0.4, 1, 0.6, 5.2, 11.8, -4.9, rgb(40, 96, 36), false, 0, 0, -30)
	v:Two(1.3, 0.7, 0.4, 5, 12.6, -4.4, rgb(255, 140, 150))
	for _, side in { -1, 1 } do
		K.Ball(v, side * 4, 15.2, -1.6, 4, 4, 4, green)
	end
	K.Eyes(v, at(0, 15.4, -3.6), 4, 2.4, rgb(255, 216, 60), "calm", shade(green, -0.2))
	for index = 1, 14 do -- Warzen
		v:Put(0.7, 0.4, 0.7, (noise(index, 31) - 0.5) * 9, 15.1, (noise(index, 32) - 0.3) * 5, shade(green, -0.18))
	end
	crown(v, at(0, 15, 0.6), 2.4, rgb(255, 70, 110))
	group(v, "GuardScepter")
	beam(v, vec(9, 0.4, -4.6), vec(9, 11, -4.6), 0.6, GOLD)
	K.Ball(v, 9, 12, -4.6, 2, 2, 2, rgb(150, 255, 110), true)
	for index = 0, 3 do
		v:Spike(at(9, 11, -4.6) * rot(0, index * 90, 0) * at(0, 0, -0.9) * rot(-16, 0, 0), 2.4, 0.5, GOLD)
	end
	hand(v, at(8.4, 5.4, -3.6), 0.9, green, rgb(255, 190, 70))
end }

------------------------------------------------------------------- 4: Flaschengeist

Guardians.Well = { Stone = rgb(150, 96, 78), Glow = rgb(255, 214, 80), Rings = 1, Build = function(v)
	local blue, glow = rgb(64, 122, 236), rgb(90, 226, 255)
	group(v, "GuardLamp")
	K.Ball(v, 0, 1.9, -1, 7.4, 3, 4.6, GOLD)
	drum(v, at(0, 0.4, -1), 2, 0.8, shade(GOLD, -0.18))
	K.Tube(v, { vec(-3, 1.8, -1), vec(-6.4, 1.6, -1), vec(-7.4, 3.8, -1) }, 6, function(t)
		return 1.6 - t * 0.8
	end, function()
		return shade(GOLD, 0.1)
	end)
	K.Tube(v, { vec(3, 2.6, -1), vec(7.4, 4.4, -1), vec(6.6, -0.6, -1), vec(3, 1, -1) }, 9, function()
		return 0.6
	end, function()
		return shade(GOLD, -0.1)
	end)
	for index = 0, 6 do
		v:Box(Vector3.one * 0.6, at(-2.4 + index * 0.8, 2, -3.4) * rot(0, 0, 45), if index % 2 == 0 then rgb(255, 60, 100) else rgb(70, 220, 255), true)
	end
	group(v, "GuardTail")
	K.Tube(v, { vec(-6.6, 3.6, -0.6), vec(-9, 8, 2), vec(6, 4, 3), vec(1, 7, 1), vec(0, 9.4, 0) }, 18, function(t)
		return 0.8 + t * 4
	end, function(index)
		return if index % 3 == 0 then shade(blue, 0.3) else blue
	end)
	for index = 1, 12 do
		v:Box(Vector3.one * (0.4 + noise(index, 1) * 0.5), at((noise(index, 41) - 0.5) * 13, 3 + noise(index, 42) * 6, (noise(index, 43) - 0.5) * 7), glow, true)
	end
	group(v, "GuardBody")
	K.Ball(v, 0, 11.6, 0, 9.6, 6.4, 5.4, blue)
	K.Ball(v, 0, 9, 0, 6.4, 4, 4.6, blue)
	v:Two(3.2, 1.9, 0.8, 1.8, 12.4, -2.5, shade(blue, 0.14))
	v:Put(6.8, 1.3, 5, 0, 8, 0, rgb(206, 40, 80))
	v:Put(1.9, 1.9, 0.6, 0, 8, -2.6, GOLD, false, 0, 0, 45)
	v:Two(1.2, 5, 5.6, 3.8, 12, 0, rgb(206, 40, 80), false, 0, 0, 8)
	for _, side in { -1, 1 } do -- verschränkte Arme
		K.Ball(v, side * 5.4, 13, 0, 3.8, 3.6, 3.8, shade(blue, 0.08))
		K.Tube(v, { vec(side * 6, 12.4, -0.6), vec(side * 7.2, 9.8, -2.4), vec(side * 1.4, 10.6 + side * 0.5, -4) }, 8, function(t)
			return 2.3 - t * 0.6
		end, function(index)
			return shade(blue, index % 2 * 0.07)
		end)
		drum(v, at(side * 3.4, 10.4 + side * 0.4, -3.7) * rot(0, 0, 90), 1.4, 1.4, GOLD)
	end
	group(v, "GuardHead")
	K.Ball(v, 0, 16.4, -0.4, 5.2, 5, 4.8, shade(blue, 0.08))
	K.Eyes(v, at(0, 16.8, -2.8), 1.15, 1, glow, "angry", rgb(28, 44, 110))
	v:Put(0.9, 1.2, 1, 0, 15.9, -3, shade(blue, 0.2))
	v:Put(2.8, 0.5, 0.4, 0, 14.9, -2.7, SNOW)
	for step = 0, 4 do -- Bart
		v:Put(1.7 - step * 0.32, 0.8, 1, 0, 14 - step * 0.62, -2.5 - step * 0.16, rgb(28, 30, 60))
	end
	v:Two(0.5, 1.5, 1.2, 2.8, 16.4, 0, GOLD)
	K.Ball(v, 0, 19, 0, 6, 2.9, 5.6, SNOW)
	for index = 0, 5 do
		v:Put(6.2, 0.4, 0.6, 0, 18.3 + index * 0.4, -2 - math.sin(index / 5 * math.pi) * 0.6, if index % 2 == 0 then rgb(206, 40, 80) else SNOW, false, 0, 0, 10)
	end
	v:Put(1.4, 1.4, 0.6, 0, 19, -3, rgb(255, 60, 100), true, 0, 0, 45)
	v:Spike(at(0, 19.6, -2.8), 2.4, 1, GOLD, glow, true)
end }

------------------------------------------------------------------- 5: Kapitän Ente

Guardians.Bath = { Stone = rgb(150, 206, 240), Glow = rgb(255, 224, 90), Rings = 0, Build = function(v)
	local yellow, beak = rgb(255, 208, 40), rgb(255, 124, 30)
	group(v, "GuardBody")
	K.Ball(v, 0, 5.4, 1, 13, 9.4, 13.4, yellow)
	group(v, "GuardDown")
	K.Coat(v, 0, 5.4, 1, 13, 9.4, 13.4, 7, 17, 2.7, yellow, rgb(255, 238, 140), 16)
	group(v, "GuardWings")
	for _, side in { -1, 1 } do
		for layer = 0, 2 do
			for index = 0, 4 do
				v:Feather(at(side * (6.5 + layer * 0.35), 7.2 - layer * 1.3, -1.4 + index * 1.1) * rot(118 + index * 7, 0, side * -8), 5 - layer * 0.7, 1.7, shade(rgb(255, 188, 30), layer * 0.1), rgb(255, 240, 160))
			end
		end
	end
	for index = -2, 2 do
		v:Feather(at(index * 1.1, 8, 6.4) * rot(34, 0, index * -12), 4.4, 1.5, yellow, rgb(255, 240, 160))
	end
	group(v, "GuardHead")
	K.Ball(v, 0, 12.8, -2.2, 8.6, 8, 8, shade(yellow, 0.08))
	v:Put(5.4, 1.1, 3.4, 0, 11.9, -7, beak)
	v:Put(4.2, 0.7, 2.4, 0, 12.6, -6.8, shade(beak, 0.16))
	v:Put(4.6, 0.7, 2.6, 0, 10.9, -6.6, shade(beak, -0.16), false, -10, 0, 0)
	v:Two(0.4, 0.3, 0.5, 0.8, 13, -7.6, INK)
	K.Eyes(v, at(0, 14, -5.9), 2.2, 1.9, rgb(90, 190, 255), "round")
	v:Two(1.3, 0.8, 0.4, 3.4, 12.2, -5.4, rgb(255, 150, 120))
	-- Kapitänsmütze
	drum(v, at(0, 16.6, -2), 3.5, 1.4, rgb(34, 44, 88))
	drum(v, at(0, 17.9, -1.8) * rot(4, 0, 0), 4.6, 1.5, SNOW)
	drum(v, at(0, 18.8, -1.7) * rot(4, 0, 0), 3.8, 0.8, shade(SNOW, -0.08))
	v:Put(5.4, 0.4, 2.4, 0, 16.2, -5.6, INK, false, -14, 0, 0)
	v:Put(6.8, 0.5, 0.5, 0, 16.7, -5.1, GOLD)
	for turn = 0, 1 do -- Anker
		v:Put(0.4, 1.9, 0.4, 0, 18, -6.4, GOLD, false, 0, 0, turn * 90)
	end
	v:Two(0.4, 1, 0.4, 0.7, 17.3, -6.4, GOLD, true, 0, 0, 50)
	group(v, "GuardBow") -- Fliege
	v:Two(3.2, 2.2, 1, 2, 9.2, -6, rgb(236, 50, 70), false, 0, 0, 14)
	v:Put(1.4, 1.5, 1.2, 0, 9.2, -6.2, rgb(255, 90, 110))
	for index = 1, 9 do -- Seifenblasen
		local size = 0.8 + noise(index, 51) * 1.3
		K.Ball(v, (if index % 2 == 0 then 1 else -1) * (8 + noise(index, 52) * 2), 8 + noise(index, 53) * 9, (noise(index, 54) - 0.5) * 9, size, size, size, rgb(180, 232, 255), index % 3 == 0)
	end
end }

------------------------------------------------------------------- 6: Pagode mit springenden Koi

Guardians.Koi = { Stone = rgb(92, 98, 112), Glow = rgb(255, 120, 60), Rings = 0, Build = function(v)
	local red, dark, wall = rgb(214, 48, 44), rgb(46, 36, 50), rgb(250, 236, 210)
	group(v, "GuardTower")
	for floor = 0, 3 do
		local wide, y = 9.6 - floor * 1.7, floor * 4
		v:Put(wide, 3, wide * 0.8, 0, y + 1.5, 2.4, wall)
		for _, x in { -1, -0.34, 0.34, 1 } do
			v:Put(0.6, 3, 0.6, x * wide / 2, y + 1.5, 2.4 - wide * 0.4, red)
		end
		for _, x in { -0.67, 0, 0.67 } do -- Fenster
			v:Put(wide * 0.17, 1.6, 0.3, x * wide / 2, y + 1.5, 2.4 - wide * 0.4 - 0.06, rgb(255, 206, 96), true)
			v:Put(0.16, 1.6, 0.36, x * wide / 2, y + 1.5, 2.4 - wide * 0.4 - 0.1, dark)
		end
		v:Put(wide + 0.8, 0.4, wide * 0.8 + 0.8, 0, y + 0.2, 2.4, dark)
	end
	group(v, "GuardRoofs")
	for floor = 0, 3 do
		local wide, y = 9.6 - floor * 1.7, floor * 4 + 3
		for layer = 0, 3 do
			local reach = wide + 4 - layer * 1.25
			v:Put(reach, 0.42, reach * 0.8, 0, y + 0.2 + layer * 0.36, 2.4, if layer % 2 == 0 then red else shade(red, 0.14))
		end
		for _, x in { -1, 1 } do -- geschwungene Ecken
			for _, z in { -1, 1 } do
				local corner = vec(x * (wide + 4) / 2, y + 0.3, 2.4 + z * (wide + 4) * 0.4)
				beam(v, corner - vec(x * 1.6, 0, z * 1.3), corner + vec(x * 0.3, 1.1, z * 0.3), 0.55, GOLD)
				if z < 0 then
					v:Put(0.16, 0.9, 0.16, corner.X, y - 0.2, corner.Z, dark)
					v:Put(0.95, 1.2, 0.95, corner.X, y - 1.1, corner.Z, rgb(255, 130, 50), true)
					v:Put(1.05, 0.24, 1.05, corner.X, y - 0.45, corner.Z, dark)
				end
			end
		end
	end
	v:Spike(at(0, 16.4, 2.4), 4, 1.3, GOLD, rgb(255, 240, 150), true)
	for index = 0, 2 do
		drum(v, at(0, 17 + index, 2.4), 0.95 - index * 0.2, 0.3, GOLD)
	end
	-- zwei Riesen-Koi springen aus dem Podest
	for number, side in { -1, 1 } do
		group(v, "GuardKoi" .. number)
		local body = if side < 0 then rgb(255, 112, 34) else SNOW
		local spots = if side < 0 then SNOW else rgb(240, 60, 44)
		local path = { vec(side * 9.4, 0, 1), vec(side * 11, 8, -1), vec(side * 8.8, 14, -3.4), vec(side * 4.6, 9.6, -6.4) }
		v:Path(path, 15, function(frame, t, index, length)
			local w = 0.8 + math.sin(math.min(1, t * 1.15) * math.pi * 0.72) * 2.4
			local tone = if index % 5 < 2 then spots else body
			v:Box(vec(w * 0.7, length * 1.3, w), frame, tone)
			v:Box(vec(w, length * 1.25, w * 0.66), frame, shade(tone, 0.06))
			if index % 2 == 0 and index > 3 and index < 13 then
				v:Box(vec(0.3, length * 1.2, w * 0.8), frame * at(0, 0, w * 0.6) * rot(-20, 0, 0), shade(body, -0.16))
			end
		end)
		local head = vec(side * 4.8, 9.9, -6.2)
		K.Ball(v, head.X, head.Y, head.Z, 2.5, 2.3, 2.6, body)
		for _, x in { -1.1, 1.1 } do
			v:Box(vec(0.4, 0.9, 0.9), at(head) * at(x, 0.4, -0.5), INK)
			v:Box(vec(0.42, 0.34, 0.34), at(head) * at(x * 1.05, 0.6, -0.7), SNOW)
			beam(v, head + vec(x * 0.6, -0.6, -1), head + vec(x * 1.8, -2, -1.6), 0.22, GOLD)
		end
		for tail = -1, 1 do
			v:Box(vec(0.4, 4.4, 1.7), at(side * 9.2, 0.4, 1) * rot(tail * 34, 0, side * 14) * at(0, -0.2, 0), if tail == 0 then spots else body)
		end
		v:Box(vec(0.35, 2.6, 2.4), at(side * 10.2, 8.8, 0.8) * rot(-34, 0, 0), spots)
	end
	group(v, "GuardSplash")
	for _, side in { -1, 1 } do
		for index = 0, 9 do
			local angle = index * 36
			v:Spike(at(side * 9, 0, 0.6) * rot(0, angle, 0) * at(0, 0, -1.5) * rot(-24, 0, 0), 1.6 + index % 3 * 0.6, 0.7, rgb(90, 206, 226), rgb(214, 246, 255), true)
		end
	end
end }

------------------------------------------------------------------- 7: Sphinx vor der Pyramide

Guardians.Oasis = { Stone = rgb(222, 178, 104), Glow = rgb(70, 240, 226), Rings = 0, Build = function(v)
	local sand, blue = rgb(238, 200, 122), rgb(36, 92, 190)
	group(v, "GuardPyramid")
	for layer = 0, 9 do
		local wide = 19 - layer * 1.9
		for index = 0, 5 do -- einzelne Steinblöcke vorne
			v:Put(wide / 6 - 0.06, 1.68, 1.4, (index - 2.5) * wide / 6, 0.85 + layer * 1.7, 4.4 - wide * 0.24, shade(sand, noise(index, layer) * 0.24 - 0.14))
		end
		v:Put(wide, 1.69, wide * 0.42, 0, 0.85 + layer * 1.7, 4.4, shade(sand, -0.05 + layer % 2 * 0.05))
	end
	v:Spike(at(0, 17, 4.4), 2.6, 2.2, GOLD, rgb(70, 240, 226), true)
	-- Auge auf der Pyramide
	v:Put(3.4, 1.4, 0.4, 0, 13.4, 2.8, INK)
	v:Put(2.8, 0.9, 0.5, 0, 13.4, 2.7, rgb(70, 240, 226), true)
	v:Put(0.8, 1, 0.6, 0, 13.4, 2.66, INK)
	group(v, "GuardBody")
	local fur = rgb(244, 190, 92)
	K.Ball(v, 0, 3.4, 0.6, 7.4, 5.6, 8, fur)
	for _, side in { -1, 1 } do
		v:Put(2.2, 2, 7, side * 3, 1, -3.6, fur)
		v:Put(2.5, 1.5, 2, side * 3, 0.8, -6.6, shade(fur, 0.1))
		for toe = -1, 1 do
			v:Put(0.5, 0.8, 0.6, side * 3 + toe * 0.76, 0.5, -7.6, SNOW)
		end
		for index = 0, 2 do
			v:Put(2.36, 0.5, 0.5, side * 3, 1.86, -2.4 - index * 1.2, if index % 2 == 0 then blue else GOLD)
		end
	end
	v:Put(6, 4.6, 2.4, 0, 4.6, -2.6, shade(fur, 0.08))
	for index = 0, 3 do -- Halskragen
		v:Put(6.8 - index * 0.7, 0.6, 2.9, 0, 6.6 - index * 0.62, -2.7, if index % 2 == 0 then GOLD else blue)
	end
	v:Box(vec(1.3, 1.3, 0.5), at(0, 4.6, -4) * rot(0, 0, 45), rgb(70, 240, 226), true)
	group(v, "GuardHead")
	K.Ball(v, 0, 9.4, -3, 4.8, 5.2, 4.4, rgb(246, 200, 120))
	for index = 0, 8 do -- gestreiftes Kopftuch
		local color = if index % 2 == 0 then GOLD else blue
		local spread = math.min(index, 5) * 0.34
		v:Two(1.5, 0.94, 3.2, 2.5 + spread, 11.6 - index * 0.92, -2.2, color, false, 0, 0, 4)
		if index < 4 then
			v:Put(6.4 - (3 - index) * 0.9, 0.94, 5, 0, 12.6 + (1 - index) * 0.8, -2.3, color)
		end
	end
	K.Eyes(v, at(0, 9.8, -5.1), 1.1, 1.1, rgb(70, 240, 226), "slit")
	v:Put(0.7, 1.3, 0.7, 0, 9, -5.3, shade(fur, -0.08))
	v:Put(1.9, 0.4, 0.3, 0, 7.9, -5.1, rgb(150, 70, 60))
	for step = 0, 3 do
		v:Put(0.9, 0.7, 0.9, 0, 7 - step * 0.66, -5.1, if step % 2 == 0 then blue else GOLD)
	end
	K.Horn(v, { vec(0, 11.6, -4.6), vec(0, 13, -6.6), vec(0, 14.6, -5) }, 6, 0.8, 0.9, GOLD, blue, rgb(255, 80, 60), true)
	group(v, "GuardTorches")
	for _, x in { -9.4, 9.4 } do
		for layer = 0, 5 do
			v:Put(1.9 - layer * 0.14, 1.4, 1.9 - layer * 0.14, x, 0.7 + layer * 1.4, -1, shade(sand, layer % 2 * 0.12 - 0.1))
		end
		v:Put(0.7, 0.9, 0.3, x, 4.6, -1.95, rgb(70, 240, 226), true)
		drum(v, at(x, 8.7, -1), 1.5, 0.6, GOLD)
		K.Flame(v, x, 9.2, -1, 2.4, rgb(255, 110, 30), rgb(255, 236, 110))
	end
end }

------------------------------------------------------------------- 8: Hai mit Sonnenbrille

Guardians.Pool = { Stone = rgb(255, 206, 84), Glow = rgb(90, 220, 255), Rings = 0, Build = function(v)
	local skin, belly, wave = rgb(66, 116, 190), rgb(226, 236, 248), rgb(54, 178, 246)
	for row = 0, 2 do -- Welle rund um den Hai
		group(v, "GuardWave" .. row)
		ring(18, 5.6 + row * 1.5, 0, function(frame, index)
			local tall = 5.2 - row * 1.3 + noise(index, row) * 1.8
			v:Box(vec(2.2 + row * 0.5, tall, 1.6), frame * at(0, tall / 2, 0) * rot(14, 0, 0), shade(wave, row * 0.12 + noise(row, index) * 0.12))
			if row < 2 then
				K.Ball(v, (frame * at(0, tall, -0.7)).X, tall + 0.1, (frame * at(0, tall, -0.7)).Z, 1.9, 1.2, 1.7, SNOW)
			end
		end)
	end
	group(v, "GuardBody")
	K.Tube(v, { vec(0, 0, 3.4), vec(0, 6, 3), vec(0, 12.4, 0.6) }, 9, function(t)
		return 5.4 + t * 2.2
	end, function(index)
		return shade(skin, index % 2 * 0.05)
	end)
	K.Tube(v, { vec(0, 0.4, 1), vec(0, 5.6, 0.6), vec(0, 10, -1.6) }, 8, function(t)
		return 4.4 + t * 1.6
	end, function(index)
		return shade(belly, index % 2 * -0.05)
	end)
	for _, side in { -1, 1 } do -- Flossen winken
		v:Fan(at(side * 3.4, 6.4, 0.6) * rot(0, side * -16, 0), side * 40, side * 104, 12, function(t)
			return 8 - t * 3.6
		end, skin, shade(skin, 0.1), shade(skin, -0.16), belly, 4)
	end
	for index = 0, 4 do
		v:Put(0.9, 5.6 - index * 0.7, 1.3, 0, 9.6 - index * 0.4, 5.4 + index * 1, shade(skin, -0.06 - index * 0.02), false, 22, 0, 0)
	end
	group(v, "GuardHead")
	local face = at(0, 13.4, -1.2) * rot(4, 0, 0)
	K.Ball(v, 0, 14.4, 0.4, 8.2, 6.4, 8, skin)
	K.Jaws(v, face, 8, 6, 6.6, skin, belly, rgb(214, 46, 74), 7, 1.3, 26)
	-- Sonnenbrille
	v:Box(vec(8, 0.6, 0.6), face * at(0, 4.6, -5.5), INK)
	for _, side in { -1, 1 } do
		v:Box(vec(3.3, 2, 0.7), face * at(side * 2.1, 3.7, -5.6) * rot(0, 0, side * -4), INK)
		v:Box(vec(2.6, 1.3, 0.8), face * at(side * 2.1, 3.7, -5.62) * rot(0, 0, side * -4), rgb(255, 80, 180), true)
		v:Box(vec(0.6, 1, 0.9), face * at(side * 2.6, 3.9, -5.64) * rot(0, 0, -24), SNOW, true)
		v:Box(vec(0.5, 0.6, 6), face * at(side * 4.2, 4.3, -2.8), INK)
		for gill = 0, 2 do
			v:Put(0.3, 2.2, 0.4, side * 3.9, 10, 0.6 + gill * 0.8, shade(skin, -0.35))
		end
	end
	-- Schwimmreifen um den Bauch
	group(v, "GuardFloat")
	ring(22, 4.7, 7.2, function(frame, index)
		v:Box(vec(1.55, 1.9, 1.9), at(0, 0, 0.8) * frame, if index % 4 < 2 then rgb(255, 92, 110) else SNOW)
		v:Box(vec(1.5, 1.3, 2.4), at(0, 0, 0.8) * frame, if index % 4 < 2 then rgb(255, 120, 136) else SNOW)
	end)
end }

------------------------------------------------------------------- 9: Krake

Guardians.Wreck = { Stone = rgb(62, 60, 80), Glow = rgb(255, 80, 120), Rings = 0, Build = function(v)
	local skin, dark, cup = rgb(150, 46, 92), rgb(98, 28, 72), rgb(255, 170, 176)
	group(v, "GuardBody")
	K.Ball(v, 0, 11.6, 2, 10, 13, 10, skin)
	K.Ball(v, 0, 15.6, 3, 8.4, 7, 8.4, shade(skin, 0.05))
	K.Ball(v, 0, 5.4, 0.8, 9, 7, 8, shade(skin, -0.06))
	for index = 1, 22 do -- Flecken
		local angle, y = index * 2.4, 9 + noise(index, 61) * 8
		local flat = 4.7 * math.sqrt(math.max(0.2, 1 - ((y - 12) / 8) ^ 2))
		v:Box(vec(1.3, 1.1, 0.5), at(math.sin(angle) * flat, y, 2.2 - math.cos(angle) * flat) * CFrame.Angles(0, -angle, 0), if index % 4 == 0 then rgb(255, 80, 120) else dark, index % 4 == 0)
	end
	group(v, "GuardFace")
	K.Eyes(v, at(0, 9.4, -3.2), 2.4, 2.5, rgb(255, 214, 40), "angry", dark)
	v:Spike(at(0, 6.4, -3.4) * rot(160, 0, 0), 2.6, 2.2, rgb(50, 36, 50), INK)
	v:Spike(at(0, 4.4, -3.8) * rot(20, 0, 0), 1.6, 1.8, rgb(66, 50, 66), INK)
	-- Piratenhut
	drum(v, at(0, 18.4, 2.6) * rot(-6, 0, 6), 5.4, 0.8, rgb(34, 30, 44))
	v:Box(vec(9.4, 3, 0.9), at(0, 19.4, -1) * rot(-10, 0, 6), rgb(44, 38, 56))
	v:Box(vec(6, 1.6, 0.92), at(0, 21, -0.7) * rot(-10, 0, 6), rgb(44, 38, 56))
	v:Box(vec(9.6, 0.4, 1), at(0.1, 18.2, -1.3) * rot(-10, 0, 6), GOLD)
	v:Box(vec(1.8, 1.6, 0.4), at(0, 19.8, -1.5) * rot(-10, 0, 6), SNOW)
	v:Box(vec(1.1, 0.6, 0.4), at(0, 18.8, -1.7) * rot(-10, 0, 6), SNOW)
	v:Two(0.5, 0.5, 0.3, 0.4, 19.8, -1.8, INK)
	-- acht Arme mit Saugnäpfen
	local arms = {
		{ vec(4, 3, -1), vec(12, 1, -5), vec(9, 11, -7), vec(6.6, 14, -5) },
		{ vec(4, 3, 1), vec(13, -1, 2), vec(10, 15, 0), vec(8.6, 18.6, -2) },
		{ vec(3, 2, 3), vec(12, 0, 8), vec(10.6, 9, 6), vec(9, 13, 6) },
		{ vec(2.4, 2, -2.6), vec(6, -1, -9), vec(9, 4, -9), vec(8.8, 6, -6) },
	}
	for number, points in arms do
		for _, side in { -1, 1 } do
			group(v, `GuardArm{number}{if side < 0 then "L" else "R"}`)
			local path = {}
			for index, point in points do
				path[index] = vec(point.X * side, point.Y + (if side < 0 then (index - 1) * 0.5 else 0), point.Z)
			end
			v:Path(path, 15, function(frame, t, index, length)
				local w = 2.3 - t * 1.7
				v:Box(vec(w, length * 1.25, w * 0.72), frame, if index % 2 == 0 then skin else shade(skin, 0.07))
				v:Box(vec(w * 0.72, length * 1.22, w), frame, skin)
				if index > 2 then
					v:Box(vec(w * 0.5, length * 0.6, w * 0.5), frame * at(-side * w * 0.36, 0, -w * 0.3), cup, index % 3 == 0)
				end
			end)
		end
	end
end }

------------------------------------------------------------------- 10: Süssigkeiten-Schloss

Guardians.Choco = { Stone = rgb(226, 160, 92), Glow = rgb(255, 150, 214), Rings = 1, Build = function(v)
	local pink, mint, cream, choco = rgb(255, 130, 186), rgb(130, 236, 204), rgb(255, 240, 214), rgb(116, 62, 36)
	for tier, info in { { 7, 0, 4.4, pink }, { 5.2, 4.4, 4, mint }, { 3.6, 8.4, 3.6, rgb(255, 206, 90) } } :: { { any } } do
		local radius, y, tall, color = info[1], info[2], info[3], info[4]
		group(v, "GuardCake" .. tier)
		drum(v, at(0, y + tall / 2, 2), radius, tall, cream)
		drum(v, at(0, y + tall * 0.35, 2), radius + 0.06, 0.6, choco)
		drum(v, at(0, y + tall, 2), radius + 0.35, 0.8, color)
		ring(math.floor(radius * 3.4), radius + 0.2, y + tall, function(frame, index)
			local long = 1 + noise(index, tier) * 1.6
			v:Box(vec(1.5, long, 0.6), at(0, 0, 2) * frame * at(0, -long / 2, 0), shade(color, index % 2 * 0.12))
			if index % 2 == 0 then
				K.Ball(v, (at(0, 0, 2) * frame).X, y + tall + 0.8, (at(0, 0, 2) * frame).Z, 1.5, 1.2, 1.5, SNOW)
			end
			if index % 4 == 0 then
				v:Box(Vector3.one * 0.8, at(0, 0, 2) * frame * at(0, -tall * 0.5, -0.2) * rot(45, 0, 45), ({ rgb(255, 230, 60), rgb(90, 220, 255), rgb(255, 90, 170) })[index // 4 % 3 + 1], true)
			end
		end)
	end
	group(v, "GuardGate") -- Lebkuchentür
	v:Put(3.6, 4.2, 1, 0, 2, -5, rgb(176, 104, 56))
	v:Put(2.4, 1, 1, 0, 4.5, -5, rgb(176, 104, 56))
	v:Two(0.5, 4.2, 0.5, 1.9, 2.1, -5.4, SNOW)
	v:Put(0.6, 0.6, 0.4, 1, 2, -5.6, GOLD)
	v:Two(0.8, 1.1, 0.4, 0.8, 3.4, -5.5, rgb(255, 220, 110), true)
	-- Türme mit Eistüten-Dächern
	for index, spot in { { -8, -2, 7.4, 1.7 }, { 8, -2, 7.4, 1.7 }, { -6, 5, 11, 1.6 }, { 6, 5, 11, 1.6 }, { 0, 2, 14.6, 1.9 } } do
		local x, z, tall, radius = spot[1], spot[2], spot[3], spot[4]
		group(v, if index <= 3 then "GuardTurrets1" else "GuardTurrets2")
		local from = if index == 5 then 11.6 else 0
		for layer = 0, 5 do
			drum(v, at(x, from + (tall - from) * (layer + 0.5) / 6, z) * rot(0, layer * 14, 0), radius, (tall - from) / 6 * 1.03, if layer % 2 == 0 then SNOW else rgb(240, 60, 90))
		end
		drum(v, at(x, tall + 0.2, z), radius + 0.5, 0.6, cream)
		K.Ball(v, x, tall + 1.6, z, radius * 2.5, radius * 1.9, radius * 2.5, ({ pink, mint, choco, rgb(170, 130, 255), pink })[index])
		cone(v, at(x, tall + 2.4, z), radius, 3.4, 6, function(step)
			return if step % 2 == 0 then rgb(232, 170, 90) else rgb(206, 138, 66)
		end)
		K.Ball(v, x, tall + 6, z, 0.9, 0.9, 0.9, rgb(255, 60, 90), true)
	end
	-- zwei Gummibären halten Wache
	for number, side in { -1, 1 } do
		group(v, "GuardBear" .. number)
		local color = if side < 0 then rgb(255, 80, 90) else rgb(80, 220, 110)
		local x = side * 4.4
		K.Ball(v, x, 1.9, -5.4, 2.7, 3, 2.3, color)
		K.Ball(v, x, 4.2, -5.6, 2.4, 2.2, 2.1, shade(color, 0.1))
		for _, ear in { -0.9, 0.9 } do
			K.Ball(v, x + ear, 5.4, -5.4, 0.9, 0.9, 0.8, color)
			K.Ball(v, x + ear * 1.2, 2.6, -6.4, 0.9, 0.9, 1.4, shade(color, 0.14))
			v:Put(0.3, 0.4, 0.2, x + ear * 0.5, 4.5, -6.7, INK)
		end
		v:Put(0.9, 0.7, 0.5, x, 3.9, -6.7, shade(color, 0.4))
	end
end }

------------------------------------------------------------------- 11: Schwanenkönigin

Guardians.Heart = { Stone = rgb(244, 178, 208), Glow = rgb(255, 90, 160), Rings = 1, Build = function(v)
	local white, blush, hot = rgb(248, 236, 244), rgb(255, 178, 212), rgb(255, 70, 140)
	group(v, "GuardBody")
	K.Ball(v, 0, 4.6, 1.4, 8.4, 7, 9.4, white)
	K.Coat(v, 0, 4.6, 1.4, 8.4, 7, 9.4, 6, 14, 2.4, white, blush, 18)
	for index = -3, 3 do
		v:Feather(at(index * 0.8, 6, 5) * rot(20, 0, index * -13), 6.6 - math.abs(index) * 0.5, 1.5, blush, hot, true)
	end
	group(v, "GuardNeck")
	K.Tube(v, { vec(0, 6.4, -2.2), vec(0, 8, -8), vec(0, 13, 2), vec(0, 16.4, -2.6) }, 13, function(t)
		return 2.7 - t * 0.9
	end, function(index)
		return shade(white, index % 2 * -0.05)
	end)
	K.Ball(v, 0, 15.6, -3, 3.5, 3.2, 3.8, white)
	v:Put(1.6, 0.9, 2, 0, 15, -5.4, rgb(255, 140, 50))
	v:Put(1.2, 0.6, 1.2, 0, 14.8, -6.7, rgb(255, 110, 40))
	v:Put(1.7, 0.9, 0.8, 0, 15.6, -4.7, INK)
	K.SideEyes(v, 1.55, 16, -3.8, 0.9, hot, INK)
	crown(v, at(0, 16.9, -2.6), 1.45, hot)
	v:Box(vec(1.5, 1.5, 0.6), at(0, 7.4, -4.4) * rot(0, 0, 45), hot, true)
	-- Flügel bilden zusammen ein grosses Herz
	K.FeatherWing(v, { vec(2.6, 6, 1.4), vec(6.6, 9, 2.4), vec(6.6, 14, 2.6), vec(2.4, 13, 2.6) }, 150, -34, 6.2, { hot, blush, white }, rgb(255, 214, 236), true, 18)
	group(v, "GuardHeart") -- schwebendes Herz
	for layer = 0, 1 do
		local s, color = 1.7 - layer * 0.5, if layer == 0 then hot else rgb(255, 180, 214)
		local frame = at(0, 20.4, 1 - layer * 0.7)
		v:Box(vec(1.4, 1.4, 1) * s, frame * rot(0, 0, 45), color, true)
		for _, side in { -1, 1 } do
			drum(v, frame * at(side * 0.5 * s, 0.5 * s, 0) * rot(90, 0, 0), 0.72 * s, 0.98 * s, color, true)
		end
	end
	for _, side in { -1, 1 } do -- Rosenranken
		K.Tube(v, { vec(side * 5, 0, -4), vec(side * 11, 2, -5), vec(side * 9.6, 7, -3) }, 7, function()
			return 0.5
		end, function()
			return rgb(70, 160, 84)
		end)
		for index = 0, 3 do
			local p = Sculpt.Bezier({ vec(side * 5, 0, -4), vec(side * 11, 2, -5), vec(side * 9.6, 7, -3) }, 0.2 + index * 0.27)
			for petal = 0, 2 do
				v:Box(vec(1.9 - petal * 0.5, 0.7 + petal * 0.3, 1.9 - petal * 0.5), at(p) * rot(-30, petal * 30, 0), shade(rgb(232, 36, 90), petal * 0.14))
			end
		end
	end
end }

------------------------------------------------------------------- 12: Frostmammut

Guardians.Ice = { Stone = rgb(142, 202, 240), Glow = rgb(140, 236, 255), Rings = 1, Build = function(v)
	local fur, pale, ice = rgb(66, 104, 168), rgb(190, 224, 250), rgb(110, 210, 255)
	group(v, "GuardBody")
	for _, x in { -3.6, 3.6 } do
		for _, z in { -2, 4.4 } do
			drum(v, at(x, 2, z), 2, 4, shade(fur, -0.2))
			K.Ruff(v, at(x, 4.2, z), 2, 2, 10, 2.8, fur, pale, 10)
			v:Put(3.4, 0.5, 3.4, x, 0.3, z, pale)
		end
	end
	K.Ball(v, 0, 8, 2, 11, 9, 11, fur)
	group(v, "GuardFur")
	K.Coat(v, 0, 8, 2, 11, 9, 11, 7, 16, 3, fur, pale, 14)
	group(v, "GuardRidge") -- Eiskristalle auf dem Rücken
	local spots = {}
	for index = -2, 2 do
		table.insert(spots, at(index * 1.8, 11.4 - math.abs(index) * 0.7, 3.4) * rot(12, 0, index * -16))
	end
	table.insert(spots, at(-1, 11, 6) * rot(30, 0, 8))
	table.insert(spots, at(1.4, 11, 6) * rot(30, 0, -8))
	K.Crystals(v, spots, 4.6, ice)
	group(v, "GuardHead")
	K.Ball(v, 0, 11.6, -3.6, 8, 8, 6.6, shade(fur, 0.06))
	K.Ball(v, 0, 15.4, -3, 5.4, 3.4, 5, fur)
	for index = 0, 14 do -- Haarschopf
		v:Spike(at((index % 5 - 2) * 1.1, 16 - index // 5 * 0.5, -3.4 + index // 5 * 1.1) * rot(-70 + index // 5 * 50, 0, (index % 5 - 2) * -16), 2.8, 0.9, if index % 2 == 0 then fur else shade(fur, 0.14), pale)
	end
	for _, side in { -1, 1 } do
		K.Ball(v, side * 5.2, 11.6, -2, 3.4, 4.4, 1.2, shade(fur, -0.12), false, rot(0, side * -30, side * 12))
	end
	K.Eyes(v, at(0, 12.6, -6.9), 2.1, 1.6, ice, "angry", rgb(36, 58, 112))
	K.Tube(v, { vec(0, 10.6, -6.4), vec(0, 5, -9), vec(0, 1.6, -7), vec(0.4, 1.4, -10) }, 12, function(t)
		return 2.8 - t * 1.4
	end, function(index)
		return shade(fur, index % 2 * 0.12)
	end)
	group(v, "GuardTusks")
	for _, side in { -1, 1 } do
		K.Horn(v, { vec(side * 2.4, 9.6, -6), vec(side * 5, 3, -9), vec(side * 11, 5, -11), vec(side * 7.4, 12.6, -10.6) }, 14, 1.5, 0.5, K.Bone, shade(K.Bone, -0.07), ice, true)
	end
	group(v, "GuardIce")
	K.Crystals(v, { at(-9, 0, 1) * rot(0, 0, 14), at(9, 0, 1) * rot(0, 0, -14), at(-8, 0, 6) * rot(-8, 0, 10), at(8, 0, 6) * rot(-8, 0, -10), at(-7.4, 0, -4) * rot(6, 0, 16), at(7.4, 0, -4) * rot(6, 0, -16) }, 4.2, ice)
end }

------------------------------------------------------------------- 13: Krabbenkönig

Guardians.Shell = { Stone = rgb(236, 190, 150), Glow = rgb(90, 244, 236), Rings = 1, Build = function(v)
	local red, deep, pale = rgb(240, 78, 66), rgb(182, 40, 56), rgb(255, 206, 170)
	group(v, "GuardBody")
	K.Ball(v, 0, 6.4, 1.4, 14, 7, 9.6, red)
	K.Dome(v, at(0, 7.4, 1.8), 6.4, 3.8, red)
	K.Ball(v, 0, 4.8, 0, 11, 4, 8.6, pale)
	for index = 0, 10 do -- Stacheln am Panzer
		local angle = math.rad(-100 + index * 20)
		v:Spike(at(math.sin(angle) * 6.8, 7.8, 1.6 + math.cos(angle) * 4.8) * CFrame.Angles(0, angle, 0) * rot(55, 0, 0), 2.4, 1.2, pale, SNOW)
	end
	for index = 1, 9 do
		v:Box(vec(1.2, 0.5, 1.2), at((noise(index, 71) - 0.5) * 8, 10.7 - math.abs(noise(index, 71) - 0.5) * 3, 1.6 + (noise(index, 72) - 0.5) * 4), if index % 3 == 0 then rgb(90, 244, 236) else deep, index % 3 == 0)
	end
	group(v, "GuardLegs")
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			local z = -1 + index * 2.8
			K.Horn(v, { vec(side * 5.6, 5, z), vec(side * 11, 9, z + index * 0.6), vec(side * 9.6, 0, z + index) }, 8, 1.6, 0.6, red, deep, pale)
		end
	end
	group(v, "GuardFace")
	for _, side in { -1, 1 } do
		K.Tube(v, { vec(side * 2, 8, -3), vec(side * 2.2, 11, -3.8) }, 3, function()
			return 0.9
		end, function(index)
			return if index % 2 == 0 then red else deep
		end)
		K.Ball(v, side * 2.2, 12.2, -3.8, 2.7, 2.7, 2.7, SNOW)
	end
	K.Eyes(v, at(0, 12.2, -5.2), 2.2, 1.6, rgb(90, 244, 236), "angry", deep)
	v:Put(5.4, 1.1, 0.6, 0, 6.2, -3.8, INK)
	for index = -2, 2 do
		v:Spike(at(index * 1.1, 6.8, -4) * rot(180, 0, 0), 0.9, 0.7, SNOW)
	end
	crown(v, at(0, 11, 1), 2.6, rgb(90, 244, 236))
	K.Ball(v, 0, 13.4, 1, 2.6, 2.6, 2.6, rgb(255, 240, 250))
	-- riesige Scheren, offen
	for number, side in { -1, 1 } do
		group(v, "GuardClaw" .. number)
		K.Tube(v, { vec(side * 5.6, 6, -2), vec(side * 11, 4, -5), vec(side * 9, 9.4, -5.6) }, 7, function(t)
			return 1.9 + t * 0.6
		end, function(index)
			return if index % 2 == 0 then red else shade(red, 0.1)
		end)
		K.Ball(v, side * 8.6, 11.6, -5.6, 5.4, 5.2, 3.6, red)
		for _, arm in { -1, 1 } do
			K.Horn(v, { vec(side * 8.6 + arm * 1.6, 12.4, -5.6), vec(side * 8.6 + arm * 3.6, 16, -5.6), vec(side * 8.6 + arm * 0.5, 19, -5.6) }, 8, 2.2, 0.7, red, shade(red, 0.12), pale)
			for tooth = 0, 2 do
				v:Spike(at(side * 8.6 + arm * (1.5 - tooth * 0.1), 14.2 + tooth * 1.2, -5.6) * rot(0, 0, arm * 90), 1, 0.7, pale, SNOW)
			end
		end
		v:Put(2.4, 0.5, 0.4, side * 8.6, 11.8, -7.5, rgb(90, 244, 236), true, 0, 0, side * 20)
	end
end }

------------------------------------------------------------------- 14: Totenkopf-Hexer

Guardians.Cauldron = { Stone = rgb(66, 58, 88), Glow = rgb(140, 255, 70), Rings = 1, Build = function(v)
	local bone, cloak, trim, fire = rgb(222, 226, 196), rgb(70, 34, 112), rgb(150, 80, 220), rgb(140, 255, 70)
	group(v, "GuardCloak")
	for layer = 0, 7 do -- weiter Umhang in Lagen
		local radius = 8 - layer * 0.62
		ring(16, radius, layer * 1.25, function(frame, index)
			v:Box(vec(radius * 0.44, 1.9 + noise(index, layer) * 0.6, 0.7), at(0, 0.6, 2) * (at(0, 0, 0) * frame) * rot(16, 0, 0), if layer % 3 == 2 then trim else shade(cloak, noise(index, layer) * 0.22 - 0.08))
		end)
	end
	drum(v, at(0, 5, 2), 4.4, 9.6, INK)
	K.Ruff(v, at(0, 11, 1.6) * rot(180, 0, 0), 5, 4.4, 16, 5, cloak, trim, 26)
	group(v, "GuardSkull")
	K.Ball(v, 0, 14.2, -1, 8.6, 7.4, 8, bone)
	v:Put(6.4, 3, 4.4, 0, 11, -2.4, bone)
	v:Put(5.6, 1.5, 4.4, 0, 8.9, -2.6, shade(bone, -0.1), false, -8, 0, 0)
	v:Two(1.6, 1.1, 2, 3.2, 12, -3.4, shade(bone, 0.1))
	for index = -3, 3 do
		v:Put(0.68, 1.1, 0.5, index * 0.84, 9.95, -4.8, SNOW)
		v:Put(0.68, 0.8, 0.5, index * 0.76, 9.1, -4.9, shade(SNOW, -0.08))
	end
	for _, side in { -1, 1 } do -- Augenhöhlen mit grünem Feuer
		v:Put(2.8, 2.6, 0.8, side * 2, 13.8, -4.8, INK, false, 0, 0, side * 12)
		K.Flame(v, side * 2, 13.2, -5, 1.7, fire, rgb(236, 255, 170))
		v:Put(3.4, 0.9, 1, side * 2.1, 15.5, -4.9, shade(bone, -0.12), false, 0, 0, side * 18)
	end
	v:Put(1.1, 1.3, 0.5, 0, 12, -4.8, INK, false, 0, 0, 45)
	for index, crack in { { -2.4, 17 }, { -1.8, 16.2 }, { -2.6, 15.6 } } do
		v:Put(0.24, 1.2, 0.3, crack[1], crack[2], -4.3, fire, true, 0, 0, index % 2 * 60 - 30)
	end
	group(v, "GuardHorns")
	for _, side in { -1, 1 } do
		K.Horn(v, { vec(side * 3.4, 16, 0), vec(side * 9, 16, 0), vec(side * 9.6, 21, -1.6), vec(side * 5.8, 22, -2.6) }, 13, 2.1, 0.5, rgb(74, 62, 84), rgb(98, 84, 108), fire, true)
	end
	K.Flame(v, 0, 17.4, 0, 4.4, fire, rgb(236, 255, 170))
	K.Flame(v, -2, 17, 1, 3, rgb(60, 210, 90), fire)
	K.Flame(v, 2, 17, 1, 3, rgb(60, 210, 90), fire)
	-- Knochenhände, links mit Zauberkugel, rechts mit Stab
	group(v, "GuardHands")
	for _, side in { -1, 1 } do
		K.Tube(v, { vec(side * 4.6, 9.4, 0), vec(side * 9.4, 9, -1), vec(side * 8.4, 7, -4) }, 7, function(t)
			return 2.6 - t * 0.6
		end, function(index)
			return if index > 5 then trim else shade(cloak, index % 2 * 0.08)
		end)
		hand(v, at(side * 8.4, 6.6, -5), 1, bone, SNOW)
	end
	K.Ball(v, -8.4, 9.8, -5.6, 3.2, 3.2, 3.2, fire, true)
	beam(v, vec(8.6, 0, -6), vec(8.6, 14, -6), 0.7, rgb(92, 64, 60))
	for index = 0, 4 do
		v:Spike(at(8.6, 13.6, -6) * rot(0, index * 72, 0) * at(0, 0, -0.8) * rot(-22, 0, 0), 2.6, 0.6, rgb(74, 62, 84), trim, true)
	end
	K.Ball(v, 8.6, 15.4, -6, 1.8, 1.8, 1.8, fire, true)
end }

------------------------------------------------------------------- 15: Lava-Golem

Guardians.Volcano = { Stone = rgb(62, 50, 58), Glow = rgb(255, 150, 30), Rings = 1, Build = function(v)
	local rock, lava, hot = rgb(66, 54, 64), rgb(255, 96, 20), rgb(255, 214, 70)
	-- Fels mit glühenden Fugen: innen leuchtend, aussen versetzte Platten
	local function chunk(x: number, y: number, z: number, sx: number, sy: number, sz: number, seed: number)
		v:Put(sx * 0.93, sy * 0.93, sz * 0.93, x, y, z, lava, true)
		for index = 0, 7 do
			local ox, oy, oz = (index % 2 - 0.5) * sx * 0.5, (index // 2 % 2 - 0.5) * sy * 0.5, (index // 4 - 0.5) * sz * 0.5
			v:Put(sx * 0.46, sy * 0.46, sz * 0.52, x + ox, y + oy, z + oz, shade(rock, noise(index, seed) * 0.2 - 0.06), false, noise(seed, index) * 10 - 5, noise(index, seed, 2) * 14 - 7, 0)
		end
	end
	group(v, "GuardLegs")
	for _, side in { -1, 1 } do
		chunk(side * 3.4, 2.2, 1.6, 4, 4.4, 4.4, 3 + side)
		chunk(side * 3.4, 0.8, -0.6, 4.4, 1.6, 4, 8 + side)
	end
	group(v, "GuardBody")
	chunk(0, 6, 1.6, 7.4, 4, 5.6, 12)
	chunk(0, 11, 1.2, 11.4, 7, 7, 13)
	K.Ball(v, 0, 10.6, -2.4, 4, 4, 2, hot, true) -- glühender Kern
	for index = 0, 7 do
		v:Spike(at(0, 10.6, -2.8) * rot(0, 0, index * 45) * at(0, 2, 0), 1.5, 0.9, shade(rock, 0.12), hot, true)
	end
	group(v, "GuardHead")
	chunk(0, 16.4, -0.8, 5.4, 4.4, 5, 14)
	K.Jaws(v, at(0, 15.2, -2.8), 4.6, 2.8, 2.4, rock, shade(rock, 0.1), lava, 4, 0.8, 16, true)
	K.Eyes(v, at(0, 17.2, -3.6), 1.35, 1.2, hot, "angry", shade(rock, 0.14))
	for _, side in { -1, 1 } do
		K.Horn(v, { vec(side * 2.4, 17.6, -0.6), vec(side * 6, 18.4, -0.6), vec(side * 5.4, 21.6, -1.6) }, 8, 1.5, 0.5, shade(rock, -0.2), rock, hot, true)
	end
	K.Flame(v, 0, 18.4, 0, 3.6, lava, hot)
	group(v, "GuardArms")
	for _, side in { -1, 1 } do
		chunk(side * 7.6, 13, 0.8, 5, 4.6, 5, 15 + side)
		chunk(side * 8.8, 9, -0.6, 3.6, 4, 3.6, 18 + side)
		for index = 0, 2 do -- Schulterzacken
			v:Spike(at(side * (6.2 + index * 1.5), 15, 1) * rot(0, 0, side * (-10 - index * 16)), 3.6 - index * 0.5, 1.4, rgb(48, 34, 58), lava, true)
		end
	end
	group(v, "GuardFists")
	for _, side in { -1, 1 } do
		chunk(side * 8.6, 5, -3.2, 4.8, 4.6, 5, 21 + side)
		for finger = -1, 1 do
			v:Put(1.4, 1.7, 1.2, side * 8.6 + finger * 1.5, 5.2, -6, shade(rock, 0.14))
			v:Put(1, 0.3, 1.3, side * 8.6 + finger * 1.5, 4.2, -6, hot, true)
		end
	end
	for index = 0, 5 do -- Lava tropft auf das Podest
		local x = (index - 2.5) * 3.4
		v:Put(1.6, 0.3, 2.2, x, 0.16, -4.4 + index % 2 * 1.4, lava, true)
		v:Put(0.8, 0.34, 1.2, x, 0.18, -4.4 + index % 2 * 1.4, hot, true)
	end
end }

------------------------------------------------------------------- 16: Meeresgott

Guardians.Marble = { Stone = rgb(222, 226, 240), Glow = rgb(255, 214, 90), Rings = 2, Build = function(v)
	local marble, vein, gold, sea = rgb(240, 242, 250), rgb(206, 212, 230), rgb(255, 200, 70), rgb(80, 210, 255)
	group(v, "GuardRobe")
	for index = 0, 15 do -- Faltenwurf
		local angle = index / 16 * math.pi * 2
		local tall = 6.6 + noise(index, 81) * 0.6
		v:Box(vec(2.4, tall, 1.6), at(math.sin(angle) * 4.6, tall / 2, 1.6 - math.cos(angle) * 3.6) * CFrame.Angles(0, -angle, 0) * rot(8, 0, 0), if index % 2 == 0 then marble else vein)
	end
	drum(v, at(0, 7, 1.6), 4.4, 1.1, gold)
	group(v, "GuardBody")
	K.Ball(v, 0, 10.4, 1.2, 10.4, 7.4, 6, marble)
	v:Two(4, 2.4, 1, 2.1, 11.6, -1.6, shade(marble, 0.2))
	for row = 0, 1 do
		v:Two(1.7, 1.2, 0.8, 1, 9.2 - row * 1.4, -1.6, vein)
	end
	for index = 0, 7 do -- Schärpe
		v:Box(vec(1.8, 1.6, 0.7), at(4 - index * 1.1, 13.4 - index * 0.9, -2 + math.abs(index - 3.5) * 0.24) * rot(0, 0, 40), if index % 2 == 0 then sea else shade(sea, 0.2))
	end
	drum(v, at(4.4, 13.6, -1.6) * rot(90, 0, 0), 1.2, 0.7, gold)
	group(v, "GuardArms")
	K.Ball(v, -5.8, 12.6, 1, 4, 4, 4, marble)
	K.Ball(v, 5.8, 12.6, 1, 4, 4, 4, marble)
	K.Tube(v, { vec(-6.2, 12.4, 0.6), vec(-9.6, 9, -1), vec(-7.6, 9.6, -4.6) }, 7, function(t)
		return 2.6 - t * 0.6
	end, function(index)
		return if index == 6 then gold else shade(marble, index % 2 * -0.05)
	end)
	K.Tube(v, { vec(6.2, 12.6, 0.6), vec(10, 10, -1), vec(9, 13.4, -3.4) }, 7, function(t)
		return 2.6 - t * 0.6
	end, function(index)
		return if index == 6 then gold else shade(marble, index % 2 * -0.05)
	end)
	K.Ball(v, 9, 13.8, -3.8, 2.2, 2.2, 2.2, marble)
	hand(v, at(-7.6, 10, -5.6) * rot(0, 0, 180), 1, marble, vein)
	for index = 0, 9 do -- Wasserkugel in der Hand
		v:Box(Vector3.one * 2, at(-7.6, 13, -6) * rot(index * 40, index * 70, index * 20), if index % 2 == 0 then sea else shade(sea, 0.5), true)
	end
	group(v, "GuardHead")
	K.Ball(v, 0, 16.8, 0, 5, 5.4, 5, marble)
	K.Eyes(v, at(0, 17.2, -2.5), 1.15, 1, sea, "angry", vein)
	v:Put(0.8, 1.5, 0.9, 0, 16.4, -2.8, vein)
	for index = 0, 20 do -- lockiger Bart
		local row = index // 7
		local x = (index % 7 - 3) * (0.8 - row * 0.12)
		K.Ball(v, x, 15 - row * 1.1 - math.cos(x) * 0.4, -2.2 - row * 0.1, 1.2, 1.5, 1.2, if index % 2 == 0 then vein else marble)
	end
	group(v, "GuardHair")
	for index = 0, 11 do -- Haar
		local angle = math.rad(60 + index * 22)
		K.Ball(v, math.sin(angle) * 2.6, 17 - index % 3 * 1.1, 0.3 - math.cos(angle) * 2.5, 1.7, 2.4, 1.7, if index % 2 == 0 then vein else marble)
	end
	crown(v, at(0, 18.8, 0), 2.4, sea)
	group(v, "GuardTrident")
	beam(v, vec(9.4, 0.2, -4.4), vec(9.4, 17, -4.4), 0.7, gold)
	v:Put(4, 0.8, 0.8, 9.4, 17, -4.4, gold)
	for _, x in { -1.7, 0, 1.7 } do
		v:Spike(at(9.4 + x, 17, -4.4), if x == 0 then 5 else 3.8, 0.9, gold, sea, true)
	end
	group(v, "GuardWaves") -- Wogen zu seinen Füssen
	ring(16, 7.4, 0, function(frame, index)
		local spot = at(0, 0, 0.6) * frame
		v:Box(vec(2.7, 2 + index % 2, 1.4), spot * at(0, 0.9, 0) * rot(-12, 0, 0), shade(rgb(50, 150, 236), index % 2 * 0.14))
		v:Box(vec(1.8, 0.7, 1.5), spot * at(0, 2 + index % 2 * 0.5, 0.3), SNOW)
	end)
end }

------------------------------------------------------------------- 17: Kristallhirsch

Guardians.Geode = { Stone = rgb(88, 78, 112), Glow = rgb(210, 120, 255), Rings = 2, Build = function(v)
	local hide, light, glow, cold = rgb(92, 62, 176), rgb(170, 130, 255), rgb(226, 130, 255), rgb(110, 214, 255)
	group(v, "GuardBody")
	for _, x in { -2, 2 } do
		for _, z in { -1.6, 5 } do
			K.Tube(v, { vec(x, 6.6, z), vec(x * 1.1, 3.4, z + 0.7), vec(x, 0.4, z) }, 5, function(t)
				return 1.9 - t * 0.9
			end, function(index)
				return if index > 4 then cold else shade(hide, index % 2 * 0.1)
			end)
			v:Spike(at(x * 1.2, 3.4, z + 0.6) * rot(60, 0, 0), 1.7, 0.7, light, glow, true)
		end
	end
	K.Ball(v, 0, 7.6, 1.8, 5.8, 5.2, 9.4, hide)
	K.Ball(v, 0, 8.6, -1.6, 5.6, 5.8, 4.8, shade(hide, 0.08))
	group(v, "GuardPlates") -- Kristallplatten im Fell
	for index = 0, 25 do
		local side = if index % 2 == 0 then 1 else -1
		local spot = at(side * (2.1 + noise(index, 91) * 0.7), 6.6 + noise(index, 92) * 3, -2.6 + index * 0.32)
		v:Spike(spot * rot(54, 0, side * -38), 1.7 + noise(index, 93) * 1.2, 0.9, if index % 3 == 0 then cold else light, glow, true)
	end
	for index = 0, 4 do
		v:Spike(at(0, 10, -0.4 + index * 1.5) * rot(26, 0, index % 2 * 16 - 8), 3 - index * 0.3, 1.2, light, glow, true)
	end
	group(v, "GuardHead")
	K.Tube(v, { vec(0, 9, -2.6), vec(0, 11.4, -5), vec(0, 14, -3.6) }, 6, function(t)
		return 3.4 - t * 1
	end, function(index)
		return shade(hide, index % 2 * 0.08)
	end)
	for index = 0, 8 do -- Mähne
		v:Spike(at((index % 3 - 1) * 1.1, 10 + index // 3 * 1, -5 + index // 3 * 0.4) * rot(150, 0, (index % 3 - 1) * 14), 2.4, 1, light, glow, true)
	end
	K.Ball(v, 0, 14.6, -4.2, 3.4, 3.2, 3.8, shade(hide, 0.08))
	v:Put(2, 1.7, 2.8, 0, 14, -6.4, hide)
	v:Put(1.7, 0.7, 0.6, 0, 14.6, -7.8, INK)
	v:Box(vec(1, 1.6, 0.4), at(0, 16, -5.9) * rot(20, 0, 0), cold, true)
	K.SideEyes(v, 1.6, 15, -5, 1.1, cold, INK)
	for _, side in { -1, 1 } do
		v:Spike(at(side * 1.6, 15.6, -3.4) * rot(0, 0, side * -70), 2.4, 1.2, hide, light)
	end
	-- mächtiges Geweih aus Kristall
	for number, side in { -1, 1 } do
		group(v, "GuardAntler" .. number)
		local main = { vec(side * 1, 16, -3.8), vec(side * 6, 16, -1.6), vec(side * 10, 18.6, -2.4), vec(side * 7.4, 23, -3.4) }
		v:Path(main, 13, function(frame, t, index, length)
			local w = 1.3 - t * 0.7
			v:Box(vec(w, length * 1.25, w), frame * rot(0, 45, 0), if index % 3 == 0 then glow else light, index % 3 == 0)
		end)
		for index = 1, 6 do
			local t = index / 6.6
			v:Spike(at(Sculpt.Bezier(main, t)) * rot(-8, 0, side * (26 - index * 13)), 3.8 - math.abs(index - 3) * 0.5, 0.95, if index % 2 == 0 then cold else light, rgb(244, 220, 255), true)
		end
	end
	group(v, "GuardRocks")
	K.Crystals(v, { at(-7.6, 0, -2) * rot(0, 0, 16), at(7.6, 0, -2) * rot(0, 0, -16), at(-7, 0, 4) * rot(0, 0, 10), at(7, 0, 4) * rot(0, 0, -10), at(-4.4, 0, 7) * rot(-10, 0, 6), at(4.4, 0, 7) * rot(-10, 0, -6) }, 4.4, rgb(150, 80, 255))
end }

------------------------------------------------------------------- 18: Drachenschwingen und Perle

Guardians.Dragon = { Stone = rgb(98, 118, 118), Glow = rgb(90, 255, 206), Rings = 2, Build = function(v)
	local jade, deep, fire = rgb(38, 160, 116), rgb(16, 84, 74), rgb(255, 130, 40)
	group(v, "GuardBody")
	-- Rücken bäumt sich hinter dem Kopf auf
	local back = { vec(0, 0, 4), vec(0, 8, 7), vec(0, 12, 1), vec(0, 8.4, -4) }
	v:Path(back, 13, function(frame, t, index, length)
		local w = 6.4 - math.abs(t - 0.35) * 4
		v:Box(vec(w, length * 1.3, w * 0.76), frame, if index % 2 == 0 then jade else shade(jade, 0.1))
		v:Box(vec(w * 0.74, length * 1.28, w), frame, shade(jade, -0.06))
		v:Box(vec(w * 0.66, length * 0.8, 0.5), frame * at(0, 0, -w * 0.5), rgb(255, 224, 150))
	end)
	scales(v, at(0, 1, 4.4), 3.4, 2.9, 6, 12, 1.2, deep)
	K.Ridge(v, { vec(0, 7, 8), vec(0, 13.4, 5), vec(0, 13, -1) }, 7, function(t)
		return 3.4 - t * 1.4
	end, 1.4, GOLD, fire, true, 20)
	K.BatWing(v, vec(2.4, 8, 3), vec(6.6, 16.6, 3.6), 6.6, -26, 176, deep, jade, GOLD, fire, true)
	-- vier Klauen
	group(v, "GuardClaws")
	for _, side in { -1, 1 } do
		K.Tube(v, { vec(side * 3, 6, 1), vec(side * 7.4, 6, -1), vec(side * 6.6, 1.4, -4) }, 7, function(t)
			return 2.6 - t * 0.9
		end, function(index)
			return shade(jade, index % 2 * 0.1)
		end)
		hand(v, at(side * 6.6, 1.2, -4.6), 1.2, jade, GOLD, true)
	end
	-- die leuchtende Perle schwebt über dem Kopf
	group(v, "GuardPearl")
	for index = 0, 5 do
		v:Box(Vector3.one * 2.9, at(0, 18.6, 1) * rot(index * 31, index * 47, index * 17), if index % 2 == 0 then rgb(120, 255, 220) else rgb(220, 255, 244), true)
	end
	for index = 0, 7 do
		local angle = index * 45
		K.Horn(v, { vec(0, 18.6, 1.4) + rot(0, 0, angle):VectorToWorldSpace(vec(0, 2.6, 0)), vec(0, 18.6, 1.4) + rot(0, 0, angle + 16):VectorToWorldSpace(vec(0, 3.8, 0)), vec(0, 18.6, 1.4) + rot(0, 0, angle + 44):VectorToWorldSpace(vec(0, 4.1, 0)) }, 4, 0.8, 0.4, fire, GOLD, rgb(255, 240, 140), true)
	end
	group(v, "GuardClouds")
	for _, side in { -1, 1 } do
		for index = 0, 3 do
			local size = 3 - index * 0.4
			K.Ball(v, side * (5.6 + index * 1.4), 0.9, 3 + index % 2 * 2 - index, size, size * 0.6, size, shade(rgb(214, 240, 232), index * -0.03))
		end
	end
end }

------------------------------------------------------------------- 19: Himmelswal mit Wolkenschloss

Guardians.Sky = { Stone = rgb(206, 222, 250), Glow = rgb(255, 226, 110), Rings = 2, Build = function(v)
	local skin, belly, gold = rgb(74, 130, 232), rgb(224, 238, 255), rgb(255, 204, 80)
	group(v, "GuardClouds")
	ring(12, 7.4, 1.4, function(frame, index)
		local size = 3.6 + noise(index, 101) * 1.6
		K.Ball(v, frame.Position.X, 1.2, frame.Position.Z * 0.8 + 1, size, size * 0.72, size, shade(rgb(214, 230, 252), noise(index, 102) * 0.5))
	end)
	group(v, "GuardBody")
	K.Ball(v, 0, 7, 0.6, 14, 9, 12, skin)
	K.Ball(v, 0, 5.6, -0.4, 12.6, 6.6, 11.6, belly)
	for index = -5, 5 do -- Bauchfurchen
		v:Put(0.3, 3, 0.5, index * 1, 4.4 + math.abs(index) * 0.12, -5.8 + math.abs(index) * 0.24, if index % 2 == 0 then rgb(150, 220, 255) else shade(belly, -0.16), index % 2 == 0)
	end
	v:Put(10.6, 0.36, 0.6, 0, 6.8, -5.7, rgb(36, 60, 130))
	v:Two(0.36, 1.3, 0.6, 5.4, 7.3, -5, rgb(36, 60, 130), false, 0, 0, -30)
	K.Eyes(v, at(0, 8.7, -5.7), 3.4, 2.3, rgb(255, 226, 110), "round")
	v:Two(1.4, 0.7, 0.4, 5.2, 7.2, -4.7, rgb(255, 160, 190))
	for index = 1, 16 do -- Sternbilder auf der Haut
		local x = (noise(index, 103) - 0.5) * 12
		v:Box(Vector3.one * (0.4 + noise(index, 104) * 0.4), at(x, 9.6 + noise(index, 105) * 1.2 - math.abs(x) * 0.12, -4.6 + noise(index, 106) * 3) * rot(0, 0, 45), rgb(214, 244, 255), true)
	end
	group(v, "GuardFins")
	for _, side in { -1, 1 } do
		for index = 0, 4 do
			v:Put(3.4 - index * 0.35, 0.8, 4.4 - index * 0.7, side * (6.6 + index * 1.05), 5.4 - index * 0.5 + index * index * 0.26, 0 + index * 0.6, shade(skin, index % 2 * 0.08), false, 0, side * -14, side * -12)
		end
	end
	K.Tube(v, { vec(0, 7.4, 5), vec(0, 8, 9), vec(0, 15, 8) }, 6, function(t)
		return 4.6 - t * 2.6
	end, function(index)
		return shade(skin, index % 2 * 0.07)
	end)
	for _, side in { -1, 1 } do
		v:Fan(at(0, 14.4, 7.8), side * 30, side * 96, 12, function(t)
			return 7.6 - t * 2.4
		end, skin, shade(skin, 0.24), shade(skin, -0.1), rgb(180, 226, 255), 4, true)
	end
	group(v, "GuardCastle")
	K.Ball(v, 0, 11.4, 0.6, 10, 2.6, 7.4, SNOW)
	for index, spot in { { 0, 1.6, 1.9, 6.4 }, { -3, 0, 1.3, 4 }, { 3, 0, 1.3, 4 }, { -1.6, -1.4, 0.9, 2.6 }, { 1.6, -1.4, 0.9, 2.6 } } do
		local x, z, radius, tall = spot[1], spot[2], spot[3], spot[4]
		drum(v, at(x, 12 + tall / 2, z), radius, tall, if index % 2 == 0 then SNOW else rgb(216, 228, 250))
		drum(v, at(x, 12 + tall, z), radius + 0.3, 0.5, gold)
		cone(v, at(x, 12.2 + tall, z), radius + 0.2, radius * 1.9, 5, function(step)
			return shade(rgb(255, 120, 170), step * 0.06)
		end)
		v:Spike(at(x, 12 + tall + radius * 1.9, z), 1.2, 0.4, gold, rgb(255, 246, 170), true)
		v:Put(radius * 0.5, radius * 0.9, 0.3, x, 12.2 + tall * 0.6, z - radius, rgb(255, 230, 130), true)
	end
	v:Put(1.6, 2, 0.5, 0, 13, -1.4, gold)
	group(v, "GuardRainbow") -- Regenbogen spannt sich hinter dem Wal
	for band, color in { rgb(255, 80, 90), rgb(255, 160, 50), rgb(255, 226, 70), rgb(90, 222, 100), rgb(80, 180, 255), rgb(170, 100, 255) } do
		local radius = 11.4 - band * 0.8
		for index = 0, 21 do
			local from, to = math.pi * index / 22, math.pi * (index + 1) / 22
			beam(v, vec(math.cos(from) * radius, math.sin(from) * radius * 1.9, 9), vec(math.cos(to) * radius, math.sin(to) * radius * 1.9, 9), 0.82, color, band % 2 == 1)
		end
	end
	group(v, "GuardSpout") -- Fontänen
	for index = 1, 6 do
		local color = if index % 2 == 0 then rgb(90, 190, 255) else rgb(170, 226, 255)
		local x = (index - 3.5) / 2.5
		K.Tube(v, { vec(x * 0.3, 11, -3.8), vec(x * 3, 18.6, -5), vec(x * 8.6, 17, -5.4), vec(x * 9.4, 11 + math.abs(x), -5) }, 9, function()
			return 0.6
		end, function(step)
			return shade(color, step % 2 * 0.2)
		end, true)
	end
end }

------------------------------------------------------------------- 20: Astronaut angelt Sterne

Guardians.Galaxy = { Stone = rgb(48, 34, 104), Glow = rgb(90, 244, 255), Rings = 3, Build = function(v)
	local suit, grey, cyan, pink = rgb(234, 238, 250), rgb(140, 148, 184), rgb(90, 244, 255), rgb(255, 90, 214)
	local moon = rgb(196, 188, 226)
	group(v, "GuardMoon")
	K.Ball(v, 0, 5.4, 2.4, 14.4, 12, 11.6, moon)
	for index = 1, 12 do -- Krater
		local angle, y = index * 2.4, 2.6 + noise(index, 111) * 5
		local reach = math.sqrt(math.max(0.1, 1 - ((y - 5.4) / 6) ^ 2))
		local spot = at(math.sin(angle) * 6.7 * reach, y, 2.4 - math.cos(angle) * 5.4 * reach) * CFrame.Angles(0, -angle, 0) * rot(90, 0, 0)
		local size = 0.8 + noise(index, 112) * 0.9
		drum(v, spot, size, 0.9, shade(moon, 0.2))
		drum(v, spot, size * 0.7, 1, if index % 3 == 0 then pink else shade(moon, -0.35), index % 3 == 0)
	end
	-- der Astronaut sitzt auf dem Mond
	group(v, "GuardBody")
	K.Ball(v, 0, 13, 0.6, 6, 5.6, 4.6, suit)
	v:Put(5, 5.4, 2.4, 0, 13.6, 3.6, grey)
	v:Two(1.5, 4.6, 1.5, 1.6, 13.6, 5.2, shade(grey, 0.2))
	v:Two(1, 1.4, 1, 1.6, 10.6, 5.2, cyan, true)
	v:Put(3.4, 2.2, 0.6, 0, 13, -1.8, grey)
	for index = 0, 2 do
		v:Put(0.7, 0.7, 0.4, -1 + index, 13.4, -2.2, ({ rgb(255, 70, 90), rgb(255, 220, 70), rgb(80, 240, 130) })[index + 1], true)
	end
	v:Put(2.6, 0.4, 0.4, 0, 12.5, -2.2, cyan, true)
	for _, side in { -1, 1 } do -- Beine baumeln
		K.Tube(v, { vec(side * 1.7, 11, 0), vec(side * 2.4, 11.4, -5.4), vec(side * 2.2, 6.8, -5) }, 8, function()
			return 2.2
		end, function(index)
			return if index == 5 then cyan else shade(suit, index % 2 * -0.06)
		end)
		v:Put(2.4, 1.5, 3.2, side * 2.2, 6.4, -5.8, grey)
		v:Put(2.5, 0.4, 3.3, side * 2.2, 5.6, -5.8, pink, true)
	end
	K.Tube(v, { vec(-2.8, 14.4, 0), vec(-5.6, 12, -1), vec(-6, 14.6, -3.6) }, 7, function()
		return 1.9
	end, function(index)
		return if index == 4 then pink else shade(suit, index % 2 * -0.06)
	end)
	K.Tube(v, { vec(2.8, 14.4, 0), vec(5.4, 11.6, -2), vec(3.4, 13, -4.2) }, 7, function()
		return 1.9
	end, function(index)
		return if index == 4 then pink else shade(suit, index % 2 * -0.06)
	end)
	K.Ball(v, 3.2, 13.2, -4.6, 2, 2, 2, grey)
	K.Ball(v, -6, 15.2, -4, 2, 2, 2, grey)
	group(v, "GuardHelmet")
	K.Ball(v, 0, 18.2, 0, 6.8, 6.4, 6.2, suit)
	v:Put(5, 3.6, 0.8, 0, 18.2, -2.8, INK)
	v:Put(4.2, 4.2, 0.8, 0, 18.2, -2.8, INK)
	v:Put(4.4, 3, 0.9, 0, 18.2, -2.86, rgb(60, 40, 150))
	v:Put(1.2, 0.5, 1, -1, 19.2, -2.9, rgb(230, 250, 255), true, 0, 0, 24)
	K.Eyes(v, at(0, 18, -3.4), 1, 1.1, cyan, "round")
	drum(v, at(0, 15.6, 0), 2.9, 0.7, cyan, true)
	v:Two(0.9, 2.2, 2.2, 3.4, 18.2, 0, pink)
	v:Put(0.3, 1.8, 0.3, 2.2, 21.8, 0.6, grey)
	v:Put(0.8, 0.8, 0.8, 2.2, 22.8, 0.6, pink, true)
	-- Angel, an der ein Stern hängt
	group(v, "GuardRod")
	K.Horn(v, { vec(2.6, 12.4, -3.6), vec(5, 17, -8), vec(8, 21, -10) }, 10, 0.7, 0.3, rgb(120, 70, 255), cyan, pink, true)
	drum(v, at(3.4, 13.6, -5) * rot(0, 0, 90), 0.9, 0.7, GOLD)
	beam(v, vec(8, 21, -10), vec(8, 14.6, -10), 0.14, rgb(230, 250, 255), true)
	for index = 0, 4 do
		v:Spike(at(8, 12.6, -10) * rot(0, 0, index * 72) * at(0, 0.4, 0), 2.3, 1.3, GOLD, rgb(255, 250, 190), true)
	end
	v:Box(vec(1.4, 1.4, 0.9), at(8, 12.6, -10), rgb(255, 236, 130), true)
end }

------------------------------------------------------------------- Podest, Ringe und Leuchtwürfel

-- Setzt Podest und Figur hinter den Teich `v`
return function(id: string, v: S)
	local entry = Guardians[id]
	local stone, glow = entry.Stone, entry.Glow

	local figure = Sculpt.new()
	entry.Build(figure)
	for _, part in figure.Groups do
		if #part.Pieces > 0 then
			v:Group(part.Name, STAND * part.Pivot, part.Spin)
			for _, piece in part.Pieces do
				piece.At = STAND * piece.At
				table.insert(v.Current.Pieces, piece)
			end
		end
	end

	-- gestuftes Podest aus einzelnen Steinen mit Leuchtkante
	local center = at(0, 0, 17.5)
	group(v, "Pedestal")
	for tier = 0, 2 do
		local radius = 9.1 - tier * 0.75
		drum(v, center * at(0, 0.45 + tier * 0.92, 0) * rot(0, tier * 22.5, 0), radius - 0.3, 0.92, shade(stone, -0.12))
		ring(26, radius, 0.45 + tier * 0.92, function(frame, index)
			v:Box(vec(radius * 0.235, 0.9 - index % 2 * 0.12, 1 + noise(index, tier) * 0.4), center * frame, shade(stone, noise(index, tier + 7) * 0.26 - 0.13))
		end, tier * 7)
	end
	ring(26, 7.9, 2.86, function(frame)
		v:Box(vec(1.15, 0.22, 0.5), center * frame, glow, true)
	end)
	group(v, "Edge") -- Leuchtkante rund um das Becken, vorne offen für Steg und Schild
	ring(20, 10.9, 0.14, function(frame)
		v:Box(vec(1.9, 0.28, 1.1), frame, shade(stone, -0.08))
		v:Box(vec(1.3, 0.16, 0.4), frame * at(0, 0.14, 0), glow, true)
	end, 52, 308)

	-- Leuchtwürfel schweben um Teich und Figur
	for number, info in { { 0, 0.03, 12 }, { 17.5, -0.02, 16 } } do
		v:Group("Motes" .. number, at(0, 0, info[1]), info[2])
		for index = 1, info[3] do
			local size = 0.35 + noise(index, number) * 0.6
			local spot = at(0, 7 + noise(index, number + 3) * (6 + number * 6), info[1]) * rot(0, index * 137.5, 0) * at(0, 0, -7.6 - noise(index, number + 5) * 2.4)
			v:Box(Vector3.one * size, spot * rot(index * 30, 0, index * 50), if index % 3 == 0 then shade(glow, 0.5) else glow, true)
		end
	end
	for index = 1, entry.Rings do -- leuchtende Kreise aus Würfeln
		local spot = at(0, 7 + index * 3.2, 17.5) * rot(({ 12, -16, 24 })[index], 0, ({ 14, -18, -8 })[index])
		v:Group("Ring" .. index, spot, if index % 2 == 0 then -0.05 else 0.05)
		v:Dots(spot, 11.2 - index * 0.35, 44, 0.3, if index % 2 == 0 then shade(glow, 0.4) else glow, true, 11, shade(glow, 0.55))
	end
end
