--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local RED, CREAM = rgb(235, 45, 80), rgb(255, 250, 244)
local SPRINKLES = { rgb(255, 90, 130), rgb(90, 220, 255), rgb(255, 225, 80), rgb(130, 240, 130), rgb(190, 120, 255) }

local Pets: { [string]: K.Build } = {}

local function cane(index: number): Color3
	return if index % 2 == 0 then RED else CREAM
end

-- Gummibärchen: rund, mit ausgebreiteten Armen
function Pets.GummyBear(v, c)
	K.Ball(v, 0, 1.9, 0, 2.6, 2.8, 2.1, c.P)
	K.Ball(v, 0, 1.75, -0.5, 1.8, 1.9, 1.4, c.S)
	for index = 0, 3 do -- Lichtkanten wie bei Gelee
		v:Put(0.16, 0.5 - index * 0.08, 0.1, -0.95 + index * 0.08, 2.6 - index * 0.42, -0.86 - index * 0.05, K.White, true)
	end
	v:Two(0.4, 0.4, 0.14, 0.17, 2.0, -1.22, c.A, true, 0, 0, 45) -- Herz
	v:Put(0.4, 0.4, 0.14, 0, 1.82, -1.22, c.A, true, 0, 0, 45)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		v:Group(info[1], at(info[2] * 0.75, 1.0, -0.3))
		K.Ball(v, info[2] * 0.85, 0.6, -0.75, 1.05, 1.15, 1.5, c.P)
		K.Ball(v, info[2] * 0.85, 0.65, -1.45, 0.75, 0.8, 0.3, c.S)
	end
	v:Group("ArmR", at(1.1, 2.6, 0))
	K.Ball(v, 1.6, 2.7, -0.25, 1.4, 0.85, 0.9, c.P, false, rot(0, 0, 28))
	K.Ball(v, 2.15, 3.05, -0.4, 0.75, 0.75, 0.75, c.S)
	v:MirrorGroup("ArmL")
	v:Group("Head", at(0, 3.2, 0))
	K.Ball(v, 0, 4.1, -0.05, 2.3, 2.0, 1.9, c.P)
	K.Ball(v, 0, 3.75, -0.95, 1.1, 0.8, 0.6, c.S)
	v:Put(0.42, 0.28, 0.2, 0, 3.95, -1.28, K.Ink)
	v:Put(0.5, 0.1, 0.12, 0, 3.6, -1.26, K.Ink)
	K.Eyes(v, at(0, 4.35, -0.98), 0.52, 0.4, c.A, "round")
	v:Mirror(function()
		K.Ball(v, 0.95, 5.0, 0, 0.95, 0.95, 0.6, c.P)
		K.Ball(v, 0.95, 5.0, -0.25, 0.55, 0.55, 0.3, c.S)
	end)
	v:Put(0.3, 0.5, 0.14, -0.7, 4.85, -0.85, K.White, true, 0, 0, 30)
	v:Group()
end

-- Zuckerwatte-Schaf: eine einzige Wolke auf Zuckerstangen-Beinen
function Pets.CottonSheep(v, c)
	for index = 0, 25 do
		local a = index * 2.4
		local h = 1 - index / 25 * 2
		local r = math.sqrt(1 - h * h)
		K.Ball(v, math.sin(a) * r * 1.15, 2.6 + h * 0.95, math.cos(a) * r * 1.5 + 0.2, 1.25, 1.1, 1.25, if index % 3 == 0 then c.S elseif index % 3 == 1 then c.P else shade(c.P, 0.35), false, rot(index * 13, index * 29, 0))
	end
	for index = 0, 9 do
		v:Put(0.16, 0.16, 0.42, (noise(index, 1) - 0.5) * 2.4, 3.9 + noise(index, 2) * 0.3, (noise(index, 3) - 0.4) * 2.6, SPRINKLES[index % 5 + 1], true, 20, index * 50)
	end
	for _, info in { { "LegFL", -0.65, -0.8 }, { "LegFR", 0.65, -0.8 }, { "LegBL", -0.65, 1.2 }, { "LegBR", 0.65, 1.2 } } :: { { any } } do
		v:Group(info[1], at(info[2], 1.9, info[3]))
		for index = 0, 5 do
			v:Put(0.42, 0.3, 0.42, info[2], 0.15 + index * 0.28, info[3], cane(index), false, 0, 0, 8)
		end
	end
	v:Group("Head", at(0, 2.8, -1.4))
	K.Ball(v, 0, 2.75, -2.0, 1.25, 1.3, 1.2, c.Light)
	v:Put(0.8, 0.5, 0.4, 0, 2.45, -2.55, K.White)
	v:Put(0.24, 0.16, 0.1, 0, 2.6, -2.78, c.A)
	K.Eyes(v, at(0, 2.95, -2.58), 0.34, 0.3, c.A, "round")
	v:Two(0.75, 0.3, 0.4, 0.85, 2.85, -1.9, c.Light, false, 0, 0, -18)
	for index = 0, 6 do
		K.Ball(v, math.sin(index) * 0.45, 3.5 + index % 2 * 0.25, -1.85 + math.cos(index) * 0.35, 0.7, 0.6, 0.7, if index % 2 == 0 then c.S else c.P)
	end
	v:Mirror(function() -- eingerollte Bonbonhörner
		K.Horn(v, { vec(0.5, 3.3, -1.8), vec(1.5, 3.9, -1.4), vec(1.7, 2.5, -1.5), vec(1.1, 2.5, -2.4) }, 9, 0.4, 0.2, RED, CREAM, K.Gold)
	end)
	v:Group()
end

-- Lolli-Schnecke: das Haus ist eine riesige Spirale
function Pets.LollySnail(v, c)
	K.Tube(v, { vec(0, 0.45, 2.6), vec(0, 0.5, 0.5), vec(0, 0.6, -1.4) }, 9, function(t)
		return 0.4 + math.min(1, t * 2.4) * 1.1
	end, function()
		return c.P
	end)
	for index = 0, 9 do
		v:Two(0.3, 0.22, 0.4, 0.75, 0.14, -1.6 + index * 0.4, shade(c.P, if index % 2 == 0 then 0.2 else -0.1), false, 0, 0, 14)
	end
	for _, side in { -1, 1 } do -- Spirale auf beiden Seiten
		if v.Smooth then
			local face = at(side * 0.5, 3.1, 0.75) * rot(0, side * -90, 0)
			v:Round(vec(4.9, 4.9, 1.1), face, CREAM)
			for arm = 0, 2 do -- drei Spiralarme
				for step = 0, 21 do
					local t = step / 21
					local a = arm * 120 + t * 330
					local r = 0.35 + t * 1.75
					local dot = 0.45 + t * 0.55
					v:Round(vec(dot, dot * 1.5, 0.36), face * rot(0, 0, a) * at(0, r, -0.58 + t * t * 0.36) * rot(-t * 24, 0, 72), if arm == 0 then c.A elseif arm == 1 then c.S else shade(c.A, 0.45))
				end
			end
			v:Round(vec(0.75, 0.75, 0.6), face * at(0, 0, -0.5), K.Gold, true)
			continue
		end
		K.Pixels(v, at(side * 0.55, 3.1, 0.75) * rot(0, side * 90, 0) * at(-2.42, -2.42, 0), 22, 22, 0.22, 0.3, function(x, y)
			local dx, dy = x - 10.5, y - 10.5
			local r = math.sqrt(dx * dx + dy * dy)
			if r > 10.8 then
				return nil
			elseif r > 9.9 then
				return CREAM
			elseif r < 1.3 then
				return K.Gold, true
			end
			local band = math.floor((math.atan2(dy, dx) / (math.pi * 2) * 3 + r * 0.24) % 3)
			return if band == 0 then c.A elseif band == 1 then CREAM else c.S
		end)
	end
	for index = 0, 27 do -- Rand zwischen den Scheiben
		local a = index / 28 * 360
		v:Box(vec(1.1, 0.56, 0.3), at(0, 3.1, 0.75) * rot(a, 0, 0) * at(0, 0, -2.25), if index % 4 < 2 then c.S else c.A)
	end
	v:Group("Head", at(0, 0.8, -1.4))
	K.Tube(v, { vec(0, 0.6, -1.3), vec(0, 0.8, -2.8), vec(0, 2.3, -2.7) }, 5, function()
		return 1.25
	end, function()
		return c.P
	end)
	K.Ball(v, 0, 2.6, -2.75, 1.5, 1.3, 1.4, c.P)
	v:Put(0.7, 0.12, 0.12, 0, 2.3, -3.42, K.Ink)
	v:Two(0.34, 0.2, 0.1, 0.55, 2.45, -3.32, c.A)
	v:Mirror(function() -- Stielaugen
		K.Tube(v, { vec(0.4, 3.0, -2.8), vec(0.5, 3.9, -3.0), vec(0.75, 4.5, -3.2) }, 4, function()
			return 0.26
		end, function(index)
			return cane(index)
		end)
		K.Ball(v, 0.75, 4.8, -3.25, 0.8, 0.8, 0.75, K.White)
	end)
	K.Eyes(v, at(0, 4.8, -3.66), 0.75, 0.42, c.A, "round")
	v:Group()
end

-- Lebkuchenmann: flach, mit Zuckerguss, Knöpfen und einem Biss am Arm
function Pets.GingerMan(v, c)
	local dough, edge = c.P, shade(c.P, -0.18)
	local function cookie(x: number, y: number, sx: number, sy: number, turn: number)
		v:Put(sx, sy, 0.75, x, y, 0, edge, false, 0, 0, turn)
		v:Put(sx * 0.93, sy * 0.93, 0.85, x, y, 0, dough, false, 0, 0, turn)
	end
	cookie(0, 2.9, 2.0, 2.4, 0)
	cookie(0, 2.7, 2.3, 1.5, 0)
	for index = 0, 2 do -- Gumdrop-Knöpfe
		K.Ball(v, 0, 3.6 - index * 0.65, -0.55, 0.46, 0.42, 0.4, SPRINKLES[index + 1])
	end
	local function icing(points: { Vector3 }, count: number)
		for index = 0, count do -- gezackte Gusslinie
			local spot = Sculpt.Bezier(points, index / count)
			v:Put(0.2, 0.2, 0.12, spot.X, spot.Y + (index % 2 - 0.5) * 0.16, -0.47, CREAM, true, 0, 0, 45)
		end
	end
	icing({ vec(-0.95, 1.95, 0), vec(0, 1.75, 0), vec(0.95, 1.95, 0) }, 9)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		local side = info[2]
		v:Group(info[1], at(side * 0.6, 1.9, 0))
		cookie(side * 0.75, 1.1, 1.0, 1.9, side * 10)
		cookie(side * 0.9, 0.4, 1.15, 0.8, 0)
		icing({ vec(side * 0.9 - 0.4, 0.75, 0), vec(side * 0.9 + 0.4, 0.75, 0) }, 4)
	end
	v:Group("Head", at(0, 4.1, 0))
	cookie(0, 5.1, 2.5, 1.7, 0)
	cookie(0, 5.1, 1.7, 2.4, 0)
	cookie(0, 5.1, 2.15, 2.1, 0)
	K.Eyes(v, at(0, 5.35, -0.46), 0.52, 0.42, c.A, "round")
	for index = 0, 6 do
		local a = (index - 3) * 0.32
		v:Put(0.2, 0.17, 0.12, math.sin(a) * 0.9, 5.35 - math.cos(a) * 0.95, -0.46, CREAM, true)
	end
	v:Two(0.4, 0.26, 0.1, 0.85, 4.95, -0.45, rgb(255, 130, 150))
	for index = 0, 8 do -- Gusshaube
		local x = (index - 4) * 0.25
		v:Put(0.27, 0.7 + noise(index, 1) * 0.5, 0.95, x, 6.1 - math.abs(x) * 0.42, 0, CREAM)
	end
	for index = 0, 5 do
		v:Put(0.12, 0.3, 0.1, (index - 2.5) * 0.32, 6.0, -0.52, SPRINKLES[index % 5 + 1], true, 0, 0, index * 50)
	end
	v:Two(0.6, 0.45, 0.2, 0.35, 4.05, -0.55, c.A, false, 0, 0, 18) -- Fliege
	v:Put(0.3, 0.32, 0.26, 0, 4.05, -0.58, K.Gold, true)
	v:Group("ArmR", at(1.0, 3.6, 0))
	cookie(1.7, 3.7, 1.9, 0.95, 18)
	icing({ vec(2.1, 3.5, 0), vec(2.0, 4.2, 0) }, 4)
	for index = 0, 12 do -- Zuckerstange als Speer
		v:Put(0.34, 0.45, 0.34, 2.5, 1.4 + index * 0.43, -0.6, cane(index), false, 0, 0, 10)
	end
	K.Horn(v, { vec(2.5, 6.9, -0.6), vec(2.5, 8.1, -0.6), vec(3.7, 8.1, -0.6), vec(3.6, 7.0, -0.6) }, 8, 0.36, 0.34, RED, CREAM, RED)
	v:Group("ArmL", at(-1.0, 3.6, 0))
	cookie(-1.55, 3.7, 1.5, 0.95, -18)
	for index = 0, 2 do -- Biss mit Krümeln
		v:Put(0.3, 0.3, 0.5, -2.35 - index * 0.1, 3.75 + index * 0.24, 0, shade(dough, 0.25), false, 0, 0, index * 20)
		v:Put(0.16, 0.16, 0.16, -2.7 - index * 0.2, 3.3 - index * 0.3, -0.2, dough, false, 30, 30)
	end
	v:Group()
end

-- Einhorn-Pegasus: steigt auf den Hinterbeinen, Mähne aus Zuckerwirbeln
function Pets.CandyUnicorn(v, c)
	K.Tube(v, { vec(0, 2.6, 1.0), vec(0, 3.4, 0.2), vec(0, 4.6, -0.7) }, 6, function(t)
		return 1.5 - math.abs(t - 0.5) * 0.3
	end, function()
		return c.P
	end)
	K.Leg(v, "LegBL", vec(-0.5, 2.6, 1.1), vec(-0.6, 0, 1.2), 0.45, 0.95, 0.42, c.P, c.P, "hoof", c.A)
	K.Leg(v, "LegBR", vec(0.5, 2.6, 1.1), vec(0.6, 0, 1.2), 0.45, 0.95, 0.42, c.P, c.P, "hoof", c.A)
	v:Mirror(function() -- erhobene Vorderläufe
		local lift = 0
		K.Tube(v, { vec(0.45, 4.4, -0.9), vec(0.5, 4.5 + lift, -2.2) }, 3, function(t)
			return 0.7 - t * 0.25
		end, function()
			return c.P
		end)
		K.Tube(v, { vec(0.5, 4.5, -2.2), vec(0.5, 3.4, -2.5) }, 3, function()
			return 0.4
		end, function()
			return c.P
		end)
		v:Put(0.55, 0.4, 0.6, 0.5, 3.2, -2.55, c.A, false, 14)
	end)
	v:Group("Head", at(0, 5.0, -0.9))
	K.Tube(v, { vec(0, 4.8, -0.7), vec(0, 5.8, -1.3), vec(0, 6.9, -1.3) }, 5, function(t)
		return 1.15 - t * 0.3
	end, function()
		return c.P
	end)
	K.Ball(v, 0, 7.2, -1.6, 1.0, 1.05, 1.3, c.P)
	v:Put(0.72, 0.62, 0.8, 0, 6.95, -2.35, c.P)
	v:Put(0.66, 0.5, 0.4, 0, 6.85, -2.8, c.S)
	v:Two(0.12, 0.14, 0.1, 0.17, 6.95, -3.02, K.Ink)
	K.SideEyes(v, 0.5, 7.3, -1.9, 0.38, c.A)
	v:Two(0.3, 0.55, 0.25, 0.35, 7.85, -1.4, c.P, false, 0, 0, -14)
	for index = 0, 9 do -- gedrehtes Horn
		local w = 0.4 - index * 0.034
		v:Box(vec(w, 0.28, w), at(0, 7.7, -1.9) * rot(-32, 0, 0) * at(0, index * 0.25, 0) * rot(0, index * 26, 0), if index % 2 == 0 then K.Gold else c.A, true)
	end
	local tones = { c.S, c.A, rgb(255, 230, 120), rgb(190, 150, 255) }
	for strand = 0, 7 do -- wehende Mähne
		local y = 7.8 - strand * 0.42
		local z = -1.2 + strand * 0.08
		K.Horn(v, { vec(0, y, z), vec(0.25, y + 0.7, z + 1.0), vec(-0.35 + strand % 2 * 0.7, y - 0.4, z + 2.0), vec(0.1, y + 0.3, z + 2.5) }, 6, 0.5, 0.24, tones[strand % 4 + 1], shade(tones[strand % 4 + 1], 0.2), K.White)
	end
	v:Group()
	K.FeatherWing(v, { vec(0.7, 4.3, 0.1), vec(1.4, 5.4, 0.6), vec(2.6, 6.0, 0.8) }, 150, 40, 2.7, { c.A, c.S, c.P }, K.White, true, 11)
	v:Group("Tail", at(0, 2.9, 1.7))
	for strand = 0, 4 do
		local s = (strand - 2) * 0.35
		K.Horn(v, { vec(0, 3.0, 1.6), vec(s, 4.2, 2.8), vec(s * 2, 2.6, 4.0), vec(s * 2.4, 1.0, 3.2), vec(s * 3, 1.2, 4.4) }, 9, 0.5, 0.28, tones[strand % 4 + 1], shade(tones[strand % 4 + 1], 0.2), K.White)
	end
	v:Group()
	K.Orbit(v, "Stars", 3.6, 3.3, 7, 0.09, rot(14, 0, 8), function(frame, index)
		for ray = 0, 4 do
			v:Box(vec(0.18, 0.36, 0.14), frame * rot(0, index * 30, ray * 72) * at(0, 0.2, 0), SPRINKLES[index % 5 + 1], true)
		end
	end)
end

-- Tortenkönig: lebendige dreistöckige Torte mit Kerzenkrone
function Pets.CakeKing(v, c)
	local sponge = rgb(235, 180, 110)
	v:Put(5.6, 0.2, 3.2, 0, 0.1, 0, K.White) -- Tortenplatte
	v:Put(3.2, 0.2, 5.6, 0, 0.1, 0, K.White)
	v:Put(4.8, 0.22, 4.8, 0, 0.1, 0, K.White, false, 0, 45)
	for tier = 0, 2 do
		local r, y = 2.2 - tier * 0.55, 0.2 + tier * 1.75
		local frosting = ({ c.P, CREAM, c.S })[tier + 1]
		for turn = 0, 3 do
			v:Put(r * 1.85, 1.35, r * 0.77, 0, y + 0.68, 0, sponge, false, 0, turn * 45)
			v:Put(r * 1.88, 0.18, r * 0.79, 0, y + 0.62 + turn * 0.003, 0, c.A, false, 0, turn * 45)
			v:Put(r * 1.96, 0.42, r * 0.82, 0, y + 1.45 + turn * 0.004, 0, frosting, false, 0, turn * 45)
		end
		for index = 0, 19 do -- Guss tropft, Sahnetupfen oben und unten
			local frame = at(0, y, 0) * rot(0, index * 18, 0) * at(0, 0, -r * 0.96)
			local long = 0.35 + noise(index, tier) * 0.65
			v:Box(vec(r * 0.3, long, 0.22), frame * at(0, 1.45 - long / 2, 0), frosting)
			if index % 2 == 0 then
				v:Spike(frame * at(0, 1.6, 0.16), 0.42, 0.42, CREAM, K.White)
				v:Box(vec(0.38, 0.34, 0.34), frame * at(0, 0.12, -0.05), frosting)
			else
				v:Box(vec(0.12, 0.28, 0.12), frame * at(0, 0.95, -0.04) * rot(0, 0, index * 40), SPRINKLES[index % 5 + 1], true)
			end
		end
	end
	-- Gesicht auf der mittleren Etage
	K.Eyes(v, at(0, 3.1, -1.72), 0.62, 0.52, c.A, "angry", c.P)
	v.Keep = true
	v:Put(1.5, 0.5, 0.2, 0, 2.3, -1.72, K.Mouth)
	for index = -2, 2 do
		v:Put(0.24, 0.24, 0.24, index * 0.29, 2.46, -1.76, K.White)
	end
	v.Keep = false
	v:Two(0.4, 0.26, 0.14, 1.05, 2.65, -1.6, rgb(255, 120, 150))
	v:Group("ArmR", at(1.7, 2.8, 0)) -- Arme aus Zuckerstangen, eine Hand hält ein Eis-Zepter
	K.Horn(v, { vec(1.5, 2.8, 0), vec(3.0, 3.2, 0), vec(3.1, 2.6, -1.2) }, 8, 0.42, 0.38, RED, CREAM, RED)
	K.Ball(v, 3.1, 2.6, -1.35, 0.85, 0.85, 0.85, K.White)
	v:MirrorGroup("ArmL")
	v:Group("ArmR")
	for index = 0, 6 do
		v:Put(0.5 + index * 0.13, 0.42, 0.5 + index * 0.13, 3.1, 2.2 + index * 0.4, -1.35, if index % 2 == 0 then rgb(225, 165, 90) else rgb(200, 135, 65), false, 0, 45)
	end
	for index, tone in { c.P, c.S, CREAM } do
		K.Ball(v, 3.1, 4.9 + index * 0.62, -1.35, 1.7 - index * 0.35, 1.0, 1.7 - index * 0.35, tone)
	end
	v:Group("Head", at(0, 5.4, 0)) -- Krone aus Kerzen, Kirsche in der Mitte
	K.Ball(v, 0, 6.0, 0, 1.3, 1.2, 1.3, rgb(225, 25, 60))
	v:Put(0.3, 0.3, 0.14, -0.3, 6.3, -0.55, K.White, true)
	K.Horn(v, { vec(0, 6.5, 0), vec(0.1, 7.2, 0), vec(0.6, 7.5, 0) }, 4, 0.14, 0.12, rgb(80, 150, 60), rgb(80, 150, 60), rgb(80, 150, 60))
	for index = 0, 6 do
		local frame = at(0, 5.5, 0) * rot(0, index / 7 * 360, 0) * at(0, 0, -0.95)
		for ring = 0, 3 do
			v:Box(vec(0.28, 0.26, 0.28), frame * at(0, ring * 0.25 + 0.1, 0), if ring % 2 == 0 then SPRINKLES[index % 5 + 1] else CREAM)
		end
		K.Flame(v, frame.Position.X, 6.6, frame.Position.Z, 0.42, rgb(255, 140, 40), rgb(255, 245, 170))
	end
	v:Group()
	K.Orbit(v, "Macarons", 3.4, 4.0, 6, 0.07, rot(10, 0, -8), function(frame, index)
		local tone = SPRINKLES[index % 5 + 1]
		v:Box(vec(0.8, 0.28, 0.8), frame * rot(20, 0, 20) * at(0, 0.24, 0), tone)
		v:Box(vec(0.86, 0.16, 0.86), frame * rot(20, 0, 20), CREAM, true)
		v:Box(vec(0.8, 0.28, 0.8), frame * rot(20, 0, 20) * at(0, -0.24, 0), tone)
	end)
end

return Pets
