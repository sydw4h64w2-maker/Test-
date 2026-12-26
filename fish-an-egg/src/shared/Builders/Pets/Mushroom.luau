--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local WOOD, BARK = rgb(112, 78, 56), rgb(76, 52, 42)

local Pets: { [string]: K.Build } = {}

-- Kleiner Pilz auf einem Rahmen, wächst nach +Y
local function mushroom(v: Sculpt.Sculpt, frame: CFrame, size: number, cap: Color3, dots: Color3)
	v:Box(vec(size * 0.34, size * 0.8, size * 0.34), frame * at(0, size * 0.4, 0), K.Bone)
	K.Dome(v, frame * at(0, size * 0.75, 0), size * 0.55, size * 0.5, cap)
	v:Box(vec(size * 0.24, size * 0.1, size * 0.24), frame * at(size * 0.1, size * 1.24, 0), dots, true)
	v:Box(vec(size * 0.2, size * 0.2, size * 0.1), frame * at(-size * 0.12, size * 0.95, -size * 0.45), dots, true)
end

-- Pilzling: laufender Fliegenpilz mit Rucksack
function Pets.Shroomling(v, c)
	K.Ball(v, 0, 1.5, 0, 1.9, 2.3, 1.8, c.P)
	K.Ball(v, 0, 1.05, 0, 2.2, 1.4, 2.1, c.P)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		v:Group(info[1], at(info[2] * 0.5, 0.6, 0))
		v:Put(0.75, 0.5, 1.1, info[2] * 0.55, 0.25, -0.2, rgb(130, 80, 50))
		v:Put(0.8, 0.16, 1.15, info[2] * 0.55, 0.5, -0.18, rgb(170, 110, 70))
	end
	v:Group("ArmR", at(0.9, 1.6, 0))
	K.Tube(v, { vec(0.9, 1.6, 0), vec(1.5, 1.3, -0.3), vec(1.6, 1.9, -0.7) }, 3, function()
		return 0.42
	end, function()
		return c.P
	end)
	v:MirrorGroup("ArmL")
	v:Group()
	K.Eyes(v, at(0, 1.9, -0.94), 0.42, 0.42, rgb(150, 90, 60), "round")
	v:Put(0.36, 0.12, 0.1, 0, 1.52, -0.98, K.Ink)
	v:Two(0.32, 0.2, 0.1, 0.72, 1.6, -0.86, c.A)
	K.Ruff(v, at(0, 2.55, 0), 0.85, 0.8, 14, 0.55, c.S, shade(c.S, -0.1), 40)
	v:Put(1.2, 1.1, 0.7, 0, 1.4, 1.2, rgb(150, 100, 60)) -- Rucksack
	v:Put(1.25, 0.3, 0.75, 0, 1.95, 1.22, rgb(110, 70, 45))
	v:Put(0.24, 0.3, 0.1, 0, 1.7, 1.6, K.Gold)
	v:Group("Head", at(0, 2.6, 0))
	K.Dome(v, at(0, 2.65, 0), 2.1, 1.8, c.A, c.S)
	for index = 0, 6 do
		local frame = at(0, 2.65, 0) * rot(0, index * 51 + 12, 0) * at(0, 0.5 + index % 2 * 0.62, -1.93 + index % 2 * 0.36) * rot(-28 - index % 2 * 24, 0, 0)
		v:Box(vec(0.62, 0.46, 0.2), frame, K.White)
		v:Box(vec(0.46, 0.62, 0.2), frame, K.White)
	end
	v:Put(0.8, 0.2, 0.8, 0, 4.44, 0, K.White, false, 0, 45)
	v:Two(0.12, 0.6, 0.12, 0.3, 4.8, 0, c.S, false, 0, 0, -12)
	v:Two(0.3, 0.3, 0.3, 0.37, 5.15, 0, rgb(120, 255, 190), true, 0, 45)
	v:Group()
end

-- Leuchtfrosch: sprungbereit, Kugelaugen, Kehlsack leuchtet
function Pets.GlowFrog(v, c)
	K.Ball(v, 0, 1.7, 0.3, 2.7, 1.9, 2.9, c.P, false, rot(14, 0, 0))
	v:Put(1.9, 0.9, 1.9, 0, 1.2, -0.2, c.S)
	K.Ball(v, 0, 1.35, -1.35, 1.7, 1.2, 0.95, c.A, true) -- Kehlsack
	for index = 0, 8 do
		v:Put(0.38, 0.14, 0.38, (noise(index, 1) - 0.5) * 1.8, 2.62 - index * 0.07, -0.2 + index * 0.2, c.A, true, -14, 45)
	end
	for _, side in { -1, 1 } do
		v:Group(if side > 0 then "LegBR" else "LegBL", at(side * 1.1, 1.3, 1.0)) -- gefaltete Sprungbeine
		K.Tube(v, { vec(side * 1.0, 1.3, 1.3), vec(side * 2.1, 2.2, 0.2) }, 4, function()
			return 0.95
		end, function()
			return c.P
		end)
		K.Tube(v, { vec(side * 2.1, 2.1, 0.2), vec(side * 2.0, 0.4, 1.3) }, 4, function()
			return 0.55
		end, function(index)
			return if index % 2 == 0 then c.S else c.P
		end)
		v:Group(if side > 0 then "LegFR" else "LegFL", at(side * 1.0, 1.4, -0.9))
		K.Tube(v, { vec(side * 1.0, 1.4, -0.9), vec(side * 1.5, 0.9, -1.0), vec(side * 1.3, 0.25, -1.5) }, 4, function()
			return 0.48
		end, function()
			return c.P
		end)
		for _, foot in { vec(side * 1.3, 0.1, -1.5), vec(side * 2.0, 0.1, 0.9) } do
			v:Group(if foot.Z < 0 then (if side > 0 then "LegFR" else "LegFL") else (if side > 0 then "LegBR" else "LegBL"))
			for toe = -1, 1 do -- Haftzehen
				v:Box(vec(0.18, 0.16, 0.9), CFrame.new(foot) * rot(0, toe * -32, 0) * at(0, 0, -0.4), c.P)
				v:Box(vec(0.42, 0.22, 0.42), CFrame.new(foot) * rot(0, toe * -32, 0) * at(0, 0.02, -0.9), c.A, true)
			end
		end
	end
	v:Group("Head", at(0, 2.2, -0.7))
	K.Ball(v, 0, 2.45, -1.1, 2.7, 1.3, 1.8, c.P)
	v:Put(2.1, 0.13, 0.3, 0, 2.15, -1.88, K.Ink)
	v:Two(0.4, 0.12, 0.3, 1.15, 2.25, -1.7, K.Ink, false, 0, -20, 24)
	v:Two(0.1, 0.12, 0.1, 0.2, 2.5, -1.99, K.Ink)
	v:Mirror(function()
		K.Ball(v, 0.85, 3.25, -1.05, 1.15, 1.15, 1.1, c.P)
	end)
	K.Eyes(v, at(0, 3.3, -1.63), 0.85, 0.7, rgb(255, 230, 90), "slit")
	mushroom(v, at(0, 3.05, -0.3), 0.9, c.S, c.A)
	v:Group()
end

-- Pilzspinne: acht lange Beine, Hinterleib ist ein Leuchtpilz
function Pets.CapSpider(v, c)
	K.Ball(v, 0, 2.2, -0.4, 1.7, 1.3, 1.7, c.P)
	K.Ball(v, 0, 2.6, 1.7, 2.4, 1.5, 2.4, K.Bone)
	K.Dome(v, at(0, 2.8, 1.8) * rot(10, 0, 0), 2.0, 1.75, c.S, c.A, true)
	for index = 0, 7 do
		local frame = at(0, 2.8, 1.8) * rot(10, 0, 0) * rot(0, index * 45, 0) * at(0, 0.55 + index % 2 * 0.65, -1.82 + index % 2 * 0.42) * rot(-30 - index % 2 * 22, 0, 0)
		v:Box(vec(0.46, 0.46, 0.2), frame, c.A, true)
	end
	for index = 0, 3 do
		for _, side in { -1, 1 } do
			local z = -1.0 + index * 0.4
			local out = (index - 1.4) * 1.25
			K.BugLeg(v, `Leg{if (index % 2 == 0) == (side < 0) then "FL" else "FR"}{index}{side}`, vec(side * 0.7, 2.2, z), vec(side * 2.2, 4.2 - math.abs(index - 1.5) * 0.3, z + out * 0.6), vec(side * 3.3, 0, z + out), 0.32, c.P, c.A, true)
		end
	end
	v:Group("Head", at(0, 2.2, -1.1))
	K.Ball(v, 0, 2.25, -1.65, 1.5, 1.25, 1.2, shade(c.P, 0.08))
	K.Eyes(v, at(0, 2.35, -2.24), 0.33, 0.44, c.A, "round")
	v.Keep = true
	v:Two(0.26, 0.26, 0.14, 0.66, 2.75, -2.06, c.A, true)
	v:Two(0.2, 0.2, 0.14, 0.24, 2.85, -2.16, c.A, true)
	v.Keep = false
	v:Mirror(function()
		K.Horn(v, { vec(0.25, 1.85, -2.2), vec(0.55, 1.5, -2.6), vec(0.2, 1.1, -2.6) }, 4, 0.32, 0.12, c.P, c.P, K.Bone)
		K.Horn(v, { vec(0.5, 1.9, -2.0), vec(1.1, 2.2, -2.8), vec(0.7, 1.5, -3.2) }, 4, 0.26, 0.2, c.P, shade(c.P, 0.2), c.A, true)
	end)
	K.Coat(v, 0, 2.3, -0.5, 1.8, 1.4, 1.8, 4, 9, 0.4, c.P, c.S, 30, function(_, y)
		return y > 0.2
	end)
	v:Group()
end

-- Sporenhexe: fliegt auf dem Besen, Hut ist eine Pilzkappe, Kessel hängt am Stiel
function Pets.SporeWitch(v, c)
	local skin = rgb(225, 240, 205)
	v:Group("Tail", at(0, 2.6, 0.6)) -- Besen
	K.Horn(v, { vec(0, 2.9, -3.6), vec(0, 2.3, -0.5), vec(0, 2.7, 2.2) }, 11, 0.26, 0.26, WOOD, BARK, WOOD)
	for index = 0, 15 do
		local a = index * 2.4
		local r = 0.12 + index % 4 * 0.09
		v:Box(vec(0.26, 2.2 + noise(index, 1) * 0.5, 0.2), at(math.cos(a) * r, 2.75 + math.sin(a) * r, 2.9) * rot(90 - math.sin(a) * 14, 0, -math.cos(a) * 14), if index % 3 == 0 then rgb(210, 165, 80) else rgb(175, 130, 60))
	end
	v:Put(0.62, 0.62, 0.3, 0, 2.74, 2.0, c.A, true)
	v:Group()
	for row = 0, 3 do -- Kleid
		K.Ruff(v, at(0, 3.9 - row * 0.3, 0), 0.55 + row * 0.2, 0.5 + row * 0.17, 13, 0.7, if row % 2 == 0 then c.P else shade(c.P, -0.2), if row == 3 then c.A else c.S, 24, row == 3)
	end
	v:Put(1.1, 1.3, 0.9, 0, 4.1, 0, c.P)
	v:Put(1.2, 0.26, 1.0, 0, 3.85, 0, K.Gold)
	v:Mirror(function() -- Beine seitlich am Besen, Ringelstrümpfe
		for index = 0, 5 do
			local spot = Sculpt.Bezier({ vec(0.4, 2.9, -0.3), vec(0.8, 2.4, -1.0), vec(0.75, 1.4, -0.6) }, index / 5)
			v:Put(0.4, 0.38, 0.4, spot.X, spot.Y, spot.Z, if index % 2 == 0 then c.S else c.P)
		end
		v:Put(0.45, 0.35, 0.85, 0.75, 1.1, -0.8, BARK)
		v:Spike(at(0.75, 1.05, -1.2) * rot(-60, 0, 0), 0.5, 0.3, BARK, c.A, true)
	end)
	v:Group("ArmR", at(0.6, 4.5, 0))
	K.Tube(v, { vec(0.6, 4.5, 0), vec(1.5, 4.0, -0.4), vec(0.3, 2.8, -1.6) }, 5, function(t)
		return 0.42 + t * 0.1
	end, function(index)
		return if index == 5 then skin else c.P
	end)
	v:Group("ArmL", at(-0.6, 4.5, 0)) -- erhobene Hand mit Sporenzauber
	K.Tube(v, { vec(-0.6, 4.5, 0), vec(-1.6, 4.4, -0.2), vec(-2.0, 5.5, -0.6) }, 5, function(t)
		return 0.42 + t * 0.12
	end, function(index)
		return if index == 5 then skin else c.P
	end)
	K.Ball(v, -2.05, 6.3, -0.7, 0.95, 0.95, 0.95, c.A, true)
	for ray = 0, 5 do
		v:Box(vec(0.16, 0.16, 0.5), at(-2.05, 6.3, -0.7) * rot(ray * 60, 40, 0) * at(0, 0, -0.75), c.S, true)
	end
	v:Group("Head", at(0, 4.8, 0))
	K.Ball(v, 0, 5.5, -0.1, 1.7, 1.45, 1.5, skin)
	for index = 0, 12 do -- Haar
		v:Feather(at(0, 5.8, 0) * rot(0, 90 + (index - 6) * 17 + 90, 0) * at(0, 0, -0.75) * rot(172, 0, 0), 2.0 + noise(index, 3) * 0.6, 0.44, c.S, c.A)
	end
	K.Eyes(v, at(0, 5.5, -0.88), 0.38, 0.42, c.A, "round")
	v:Two(0.26, 0.16, 0.1, 0.68, 5.15, -0.78, rgb(255, 140, 160))
	v:Put(0.34, 0.1, 0.1, 0, 5.08, -0.86, rgb(170, 60, 90))
	K.Dome(v, at(0, 6.0, 0) * rot(8, 0, -6), 1.9, 0.9, c.P, c.S)
	K.Horn(v, { vec(0, 6.7, 0), vec(0, 8.4, 0), vec(0.4, 9.0, 0.5), vec(1.5, 8.6, 0.8) }, 8, 1.35, 0.3, c.P, shade(c.P, 0.1), c.A, true)
	for index = 0, 6 do
		v:Box(vec(0.42, 0.42, 0.18), at(0, 6.0, 0) * rot(8, index * 51, -6) * at(0, 0.35, -1.66) * rot(-26, 0, 0), c.A, true)
	end
	v:Put(1.35, 0.3, 1.35, 0, 6.95, 0.02, K.Gold, false, 4, 0, -4)
	v:Group("Body2", at(0, 2.5, -3.2)) -- Kessel
	v:Put(0.1, 0.8, 0.1, 0, 2.4, -3.2, K.Ink)
	K.Ball(v, 0, 1.5, -3.2, 1.2, 1.0, 1.2, rgb(60, 55, 72))
	v:Put(1.0, 0.16, 1.0, 0, 2.0, -3.2, c.A, true)
	v:Put(0.3, 0.3, 0.3, 0.2, 2.25, -3.3, c.A, true, 45, 45)
	v:Group()
end

-- Riesenchamäleon: Ringelschwanz, Drehaugen, Zunge, Zehen greifen um einen Ast
function Pets.MyceliumChameleon(v, c)
	K.Horn(v, { vec(0, 0.6, -3.4), vec(0, 0.3, -1), vec(0.2, 1.0, 1.4), vec(0, 0.7, 3.6) }, 12, 0.85, 0.7, WOOD, BARK, WOOD) -- Ast
	K.Horn(v, { vec(0, 0.6, 1.4), vec(1.0, 1.0, 2.0), vec(1.8, 1.6, 2.2) }, 4, 0.45, 0.25, WOOD, BARK, WOOD)
	mushroom(v, at(1.8, 1.6, 2.2), 1.0, c.S, c.A)
	mushroom(v, at(-0.35, 0.95, -2.8) * rot(0, 0, 20), 0.8, c.S, c.A)
	K.Ball(v, 0, 2.7, 0.1, 1.5, 2.4, 3.4, c.P)
	K.Ball(v, 0, 3.3, 0.1, 1.1, 1.9, 2.8, shade(c.P, 0.08))
	local bands = { c.A, c.S, rgb(255, 190, 80) }
	for index = 0, 6 do -- Farbwechsel in Streifen
		local z = -1.2 + index * 0.42
		local tall = 1.9 - math.abs(index - 3) * 0.28
		v:Two(0.14, tall, 0.2, 0.74 - math.abs(index - 3) * 0.05, 2.8, z, bands[index % 3 + 1], index % 3 == 0, 14)
	end
	K.Ridge(v, { vec(0, 3.7, -1.2), vec(0, 4.6, 0.1), vec(0, 3.6, 1.6) }, 11, function(t)
		return 0.45 + math.sin(t * math.pi) * 0.4
	end, 0.3, c.S, c.A, true, 22)
	for _, info in { { "LegFL", -1, -0.9 }, { "LegFR", 1, -0.9 }, { "LegBL", -1, 1.2 }, { "LegBR", 1, 1.2 } } :: { { any } } do
		local side, z = info[2], info[3]
		v:Group(info[1], at(side * 0.6, 2.2, z))
		K.Tube(v, { vec(side * 0.6, 2.2, z), vec(side * 1.5, 1.8, z - 0.1), vec(side * 0.65, 1.0, z - 0.3) }, 5, function(t)
			return 0.52 - t * 0.12
		end, function(index)
			return if index % 2 == 0 then c.S else c.P
		end)
		v:Put(0.5, 0.75, 0.3, side * 0.52, 0.75, z - 0.5, c.S, false, 0, 0, side * 14)
		v:Put(0.5, 0.75, 0.3, side * 0.52, 0.75, z - 0.12, c.S, false, 0, 0, side * 14)
	end
	v:Group("Head", at(0, 3.0, -1.5))
	K.Ball(v, 0, 3.2, -2.1, 1.5, 1.5, 1.7, c.P)
	v:Put(1.0, 0.8, 0.8, 0, 2.95, -2.95, c.P)
	v:Put(1.05, 0.12, 1.3, 0, 2.78, -2.75, K.Ink)
	for index = 0, 4 do -- Helmkamm
		v:Put(0.6 - index * 0.06, 0.4, 1.3 - index * 0.2, 0, 3.95 + index * 0.27, -1.75 + index * 0.24, if index % 2 == 0 then c.P else c.S)
	end
	v:Two(0.14, 0.2, 1.7, 0.42, 4.0, -2.0, c.A, true, 30)
	for _, side in { -1, 1 } do -- Kegelaugen, die in verschiedene Richtungen schauen
		local eye = at(side * 0.7, 3.4, -2.3) * rot(if side > 0 then -14 else 12, side * -62, 0)
		for index = 0, 2 do
			v:Box(vec(0.95 - index * 0.2, 0.95 - index * 0.2, 0.3), eye * at(0, 0, -index * 0.24), if index % 2 == 0 then c.S else c.P)
			v:Box(vec(0.95 - index * 0.2, 0.95 - index * 0.2, 0.29), eye * at(0, 0, -index * 0.24) * rot(0, 0, 45), if index % 2 == 0 then c.S else c.P)
		end
		v.Keep = true
		v:Box(vec(0.42, 0.42, 0.2), eye * at(0, 0, -0.62), rgb(255, 225, 90), true)
		v:Box(vec(0.2, 0.2, 0.2), eye * at(0, 0, -0.68), K.Ink)
		v.Keep = false
	end
	K.Horn(v, { vec(0, 2.75, -3.3), vec(0, 2.6, -4.4), vec(0, 3.6, -4.9), vec(0.3, 4.4, -4.6) }, 8, 0.24, 0.2, rgb(235, 90, 130), rgb(245, 120, 150), rgb(235, 90, 130)) -- Zunge
	K.Ball(v, 0.3, 4.5, -4.6, 0.55, 0.5, 0.55, rgb(235, 90, 130))
	v:Group("Tail", at(0, 2.7, 1.6))
	local curl: { Vector3 } = {}
	for index = 0, 30 do -- Schneckenschwanz
		local t = index / 30
		if t < 0.25 then
			curl[index + 1] = vec(0, 2.6 - math.sin(t * 6) * 0.2, 1.5 + t * 6)
		else
			local a = (t - 0.25) / 0.75 * math.pi * 3.6
			local r = 1.5 - (t - 0.25) * 1.55
			curl[index + 1] = vec(0, 2.45 + 1.5 - math.cos(a) * r, 3.0 + math.sin(a) * r)
		end
	end
	for index = 1, 30 do
		local from, to = curl[index], curl[index + 1]
		local w = 0.95 - index * 0.022
		v:Box(vec(w, (to - from).Magnitude * 1.3, w), K.Along((from + to) / 2, to - from), if index % 4 == 0 then c.A elseif index % 4 == 2 then c.S else c.P, index % 4 == 0)
	end
	v:Group()
	K.Orbit(v, "Spores", 3.0, 3.2, 10, 0.05, rot(12, 0, 12), function(frame, index)
		v:Box(Vector3.one * (0.18 + index % 3 * 0.1), frame * rot(45, index * 20, 45), if index % 2 == 0 then c.A else c.S, true)
	end)
end

-- Waldgeist: schwebende Holzmaske, Astkrone, Umhang aus Wurzeln und Pilzen
function Pets.ForestSpirit(v, c)
	for row = 0, 5 do -- Umhang, unten offen
		local r = 0.7 + row * 0.2
		K.Ruff(v, at(0, 5.6 - row * 0.62, 0.1), r, r * 0.8, 15, 1.25, if row % 2 == 0 then c.P else shade(c.P, -0.22), if row > 3 then c.A else c.S, 13, row > 3)
	end
	for index = 0, 8 do -- Wurzelfransen, die den Boden suchen
		local a = index / 9 * math.pi * 2
		local out = vec(math.sin(a), 0, math.cos(a))
		K.Horn(v, { out * 1.4 + vec(0, 2.2, 0), out * 1.9 + vec(0, 1.3, 0), out * 0.9 + vec(0, 0.8, 0), out * 1.5 + vec(0, noise(index, 2) * 0.4, 0) }, 6, 0.32, 0.14, WOOD, BARK, c.A, true)
	end
	v:Put(1.0, 1.2, 1.0, 0, 3.6, 0, c.A, true, 0, 45) -- Herzlicht im Inneren
	for index = 0, 7 do -- Moosschultern mit Pilzen
		local side = if index % 2 == 0 then 1 else -1
		K.Ball(v, side * (0.9 + index * 0.07), 5.5 - index * 0.07, 0.2 + (index // 2 - 1.5) * 0.28, 1.0, 0.7, 0.9, shade(c.P, 0.15 + noise(index, 1) * 0.15))
	end
	mushroom(v, at(1.4, 5.6, 0) * rot(0, 0, -18), 1.1, c.S, c.A)
	mushroom(v, at(-1.3, 5.6, 0.4) * rot(0, 0, 16), 0.85, c.S, c.A)
	mushroom(v, at(-1.6, 5.4, -0.3) * rot(-10, 0, 30), 0.65, c.S, c.A)
	v:Group("Head", at(0, 5.8, 0))
	K.Ball(v, 0, 6.6, 0.1, 1.7, 1.9, 1.4, BARK)
	for row = 0, 8 do -- lange, spitze Holzmaske
		local w = ({ 1.2, 1.6, 1.85, 1.95, 1.8, 1.5, 1.15, 0.8, 0.45 })[row + 1]
		v:Put(w, 0.38, 0.34, 0, 7.8 - row * 0.36, -0.85 - math.sin(row / 8 * math.pi) * 0.12, if row % 2 == 0 then K.Bone else shade(K.Bone, -0.08))
	end
	v.Keep = true
	v:Two(0.5, 0.62, 0.2, 0.44, 6.95, -1.12, K.Ink, false, 0, 0, -14)
	v:Two(0.24, 0.32, 0.22, 0.42, 6.92, -1.17, c.A, true, 0, 0, -14)
	v.Keep = false
	v:Put(0.16, 1.5, 0.14, 0, 6.9, -1.16, c.S, true)
	v:Two(0.5, 0.14, 0.14, 0.42, 7.5, -1.1, c.S, true, 0, 0, 22)
	v:Two(0.14, 0.62, 0.14, 0.52, 6.2, -1.06, c.S, true, 0, 0, -18)
	for index = 0, 2 do
		v:Put(0.3, 0.1, 0.14, 0, 5.75 - index * 0.2, -1.12, WOOD)
	end
	v:Mirror(function() -- ausladende Astkrone
		local beam = { vec(0.5, 7.7, 0), vec(2.2, 7.8, 0.2), vec(2.6, 9.4, 0), vec(3.8, 10.4, -0.4) }
		K.Horn(v, beam, 12, 0.5, 0.18, WOOD, BARK, c.A, true)
		for index = 1, 5 do
			local spot = Sculpt.Bezier(beam, index * 0.18)
			local lift = if index % 2 == 0 then 1 else 0.6
			K.Horn(v, { spot, spot + vec(0.1, 0.7 * lift, -0.3), spot + vec(-0.2, 1.7 * lift, -0.4) }, 5, 0.28, 0.13, WOOD, BARK, c.A, true)
			K.Horn(v, { spot, spot + vec(0.05, -0.5, 0), spot + vec(0, -0.9 - index % 2 * 0.4, 0) }, 3, 0.09, 0.08, c.P, c.P, c.P) -- hängende Laternen
			v:Put(0.34, 0.42, 0.34, spot.X, spot.Y - 1.1 - index % 2 * 0.4, spot.Z, c.A, true, 0, 45)
		end
	end)
	v:Group("ArmR", at(1.3, 5.2, 0)) -- lange Asthände
	K.Horn(v, { vec(1.3, 5.2, 0), vec(2.9, 4.9, -0.2), vec(3.0, 3.6, -1.6) }, 8, 0.5, 0.32, WOOD, BARK, WOOD)
	for finger = -1, 2 do
		K.Horn(v, { vec(3.0, 3.6, -1.6), vec(3.0 + finger * 0.4, 3.9, -2.3), vec(2.8 + finger * 0.45, 3.2, -2.9) }, 4, 0.22, 0.1, WOOD, BARK, c.A, true)
	end
	v:MirrorGroup("ArmL")
	v:Group()
	K.Orbit(v, "Wisps", 3.4, 3.8, 5, 0.09, rot(-10, 0, 10), function(frame, index)
		K.Flame(v, frame.Position.X, frame.Position.Y, frame.Position.Z, 0.75, if index % 2 == 0 then c.A else c.S, K.White)
	end)
end

return Pets
