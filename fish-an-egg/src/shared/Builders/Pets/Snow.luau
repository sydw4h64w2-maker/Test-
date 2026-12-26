--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local ICE = rgb(150, 225, 255)

local Pets: { [string]: K.Build } = {}

-- Pinguin: Schal, Ohrenschützer, watschelnde Füsse
function Pets.Penguin(v, c)
	K.Ball(v, 0, 2.0, 0, 2.5, 3.4, 2.2, c.P)
	K.Ball(v, 0, 1.8, -0.42, 1.9, 2.7, 1.6, c.S)
	K.Coat(v, 0, 2.0, 0, 2.5, 3.4, 2.2, 5, 13, 0.55, c.P, shade(c.P, 0.25), 8, function(_, _, z)
		return z > 0
	end)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		v:Group(info[1], at(info[2] * 0.6, 0.6, 0))
		v:Put(0.8, 0.28, 1.2, info[2] * 0.65, 0.14, -0.5, c.A)
		for toe = -1, 1 do
			v:Put(0.26, 0.24, 0.4, info[2] * 0.65 + toe * 0.28, 0.13, -1.15, shade(c.A, 0.12))
		end
	end
	v:Group("WingR", at(1.15, 2.9, 0))
	K.Tube(v, { vec(1.15, 2.95, 0), vec(1.9, 2.5, 0), vec(2.1, 1.5, -0.1) }, 5, function(t)
		return 0.75 - t * 0.3
	end, function()
		return c.P
	end)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 0.6, 1.0))
	v:Feather(at(0, 0.8, 0.9) * rot(125, 0, 0), 1.0, 0.7, c.P, c.Dark)
	v:Group("Head", at(0, 3.4, 0))
	K.Ball(v, 0, 4.2, -0.05, 2.0, 1.8, 1.8, c.P)
	v:Two(0.85, 0.95, 0.3, 0.42, 4.1, -0.82, c.S)
	v:Put(0.6, 0.3, 0.6, 0, 3.95, -1.15, c.A)
	v:Put(0.4, 0.18, 0.4, 0, 3.76, -1.05, shade(c.A, -0.2))
	K.Eyes(v, at(0, 4.3, -0.98), 0.45, 0.4, rgb(90, 170, 255), "round")
	v:Two(0.34, 0.2, 0.1, 0.72, 3.9, -0.96, rgb(255, 150, 170))
	for index = -2, 2 do
		v:Feather(at(0, 5.0, 0) * rot(20, 0, index * 17), 0.8, 0.24, c.P, c.Dark)
	end
	local wool = rgb(230, 60, 80)
	v:Mirror(function() -- Ohrenschützer
		K.Ball(v, 1.05, 4.25, 0, 0.55, 0.95, 0.95, K.White)
	end)
	K.Horn(v, { vec(-1.05, 4.5, 0), vec(-0.9, 5.5, 0), vec(0.9, 5.5, 0), vec(1.05, 4.5, 0) }, 9, 0.24, 0.24, wool, shade(wool, 0.2), wool)
	v:Group()
	for index = 0, 13 do -- Strickschal
		v:Box(vec(0.55, 0.5, 0.34), at(0, 3.35, 0) * rot(0, index * 25.7, 0) * at(0, 0, -1.0), if index % 2 == 0 then wool else K.White)
	end
	for index = 0, 4 do
		v:Put(0.62, 0.36, 0.28, 0.75 + index * 0.05, 3.05 - index * 0.34, -1.05 - index * 0.06, if index % 2 == 0 then wool else K.White, false, 6, 0, -8)
	end
end

-- Schnee-Eule: sitzt auf einem Eisblock, halb offene Schwingen
function Pets.SnowOwl(v, c)
	for index = 0, 4 do
		v:Put(2.2 - index % 2 * 0.4, 0.8, 1.6 + index % 2 * 0.5, 0, 0.45, 0.1, if index % 2 == 0 then ICE else shade(ICE, 0.3), false, 0, index * 36)
	end
	K.Crystals(v, { at(1.0, 0.6, -0.4) * rot(-10, 0, -30), at(-1.0, 0.5, 0.3) * rot(10, 0, 34) }, 0.7, ICE)
	K.Ball(v, 0, 2.6, 0.1, 2.3, 3.2, 2.0, c.P)
	for row = 0, 7 do
		local w = 0.8 + math.sin((row + 1) / 9 * math.pi) * 0.36
		K.Ruff(v, at(0, 4.1 - row * 0.36, 0.05), w, w * 0.88, 14, 0.6, if row % 2 == 0 then c.P else shade(c.P, -0.08), if row % 3 == 1 then c.Dark else c.S, 12)
	end
	v:Mirror(function()
		v:Put(0.6, 0.3, 0.75, 0.5, 1.0, -0.6, c.A)
		for toe = -1, 1 do
			v:Spike(at(0.5 + toe * 0.2, 1.0, -0.95) * rot(-125, 0, 0), 0.45, 0.2, K.Ink)
		end
	end)
	v:Group("Head", at(0, 4.2, 0))
	K.Ball(v, 0, 5.0, -0.05, 2.5, 1.9, 1.9, c.P)
	for _, side in { -1, 1 } do
		local eye = at(side * 0.58, 5.05, -0.95)
		for index = 0, 15 do
			v:Box(vec(0.2, 0.45, 0.1), eye * rot(0, 0, index * 22.5) * at(0, 0.56, 0), if index % 2 == 0 then K.White else c.S)
		end
		v.Keep = true
		for _, turn in { 0, 45 } do
			v:Box(vec(0.76, 0.76, 0.13), eye * rot(0, 0, turn), K.Ink)
			v:Box(vec(0.58, 0.58, 0.17), eye * at(0, 0, -0.03) * rot(0, 0, turn), c.A, true)
		end
		v:Box(vec(0.32, 0.38, 0.2), eye * at(0, 0, -0.06), K.Ink)
		v:Box(vec(0.15, 0.15, 0.2), eye * at(0.12, 0.15, -0.09), K.White, true)
		v.Keep = false
		v:Box(vec(1.0, 0.2, 0.4), eye * at(0, 0.52, -0.05) * rot(0, 0, side * 16), c.Dark)
	end
	v:Spike(at(0, 4.85, -1.05) * rot(170, 0, 0), 0.62, 0.38, c.A, K.Ink)
	v:Group("WingR", at(1.0, 3.9, 0))
	for layer = 0, 2 do
		for index = 0, 8 - layer do
			local t = index / 8
			v:Feather(at(1.0 + t * 0.9, 4.0 - t * 0.15, 0.4 - layer * 0.2) * rot(0, 0, -(172 - t * 62)), 2.5 - layer * 0.72 + t * 0.35, 0.42, ({ c.S, c.P, K.White })[layer + 1], if layer == 0 then c.Dark else c.S)
		end
	end
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 1.8, 0.9))
	for index = -2, 2 do
		v:Feather(at(index * 0.24, 1.9, 0.8) * rot(0, 0, index * 9) * rot(152, 0, 0), 1.5, 0.42, c.P, c.Dark)
	end
	v:Group()
end

-- Eiswolf: heult den Mond an, Eiszapfen im Fell
function Pets.IceWolf(v, c)
	K.Tube(v, { vec(0, 2.9, -0.9), vec(0, 2.5, 0.4), vec(0, 2.5, 1.6) }, 6, function(t)
		return 1.75 - t * 0.5
	end, function()
		return c.P
	end)
	K.Coat(v, 0, 2.75, 0.2, 1.9, 1.85, 3.4, 8, 11, 0.8, c.P, c.S, 16)
	K.FourLegs(v, 0.62, 2.5, -0.85, 1.5, 0.95, 0.46, c.P, c.S, "paw", K.Ink)
	v:Group("Head", at(0, 3.4, -1.0)) -- Kopf in den Nacken gelegt
	K.Tube(v, { vec(0, 3.0, -0.9), vec(0, 3.9, -1.6), vec(0, 4.6, -1.6) }, 4, function(t)
		return 1.5 - t * 0.35
	end, function()
		return c.P
	end)
	for layer = 0, 2 do
		for index = 0, 12 do
			v:Feather(at(0, 3.6 + layer * 0.4, -1.4) * rot(-10, index * 27.7 + layer * 14, 0) * at(0, 0, -0.55) * rot(150 - layer * 12, 0, 0), 1.6 - layer * 0.2, 0.46, if layer == 1 then c.S else c.P, if layer == 0 then c.A else K.White)
		end
	end
	local face = at(0, 4.95, -1.8) * rot(40, 0, 0)
	v:Box(vec(1.5, 1.2, 1.3), face, c.P)
	v:Box(vec(1.25, 1.35, 1.1), face, shade(c.P, 0.1))
	K.Jaws(v, face * at(0, -0.1, -0.6), 0.85, 0.8, 1.35, c.S, K.White, K.Mouth, 4, 0.2, 30)
	v:Box(vec(0.36, 0.26, 0.2), face * at(0, 0.2, -1.98), K.Ink)
	K.Eyes(v, face * at(0, 0.28, -0.68), 0.42, 0.32, c.A, "slit")
	v:Mirror(function()
		for index = 0, 3 do
			v:Box(vec(0.52 - index * 0.12, 0.3, 0.26), face * at(0.5, 0.7 + index * 0.27, 0.2 + index * 0.1), if index == 3 then c.A else c.P)
		end
		v:Feather(face * at(0.7, -0.1, 0.1) * rot(0, 0, -125), 1.0, 0.4, c.S, K.White)
	end)
	v:Box(vec(0.16, 0.5, 0.1), face * at(0, 0.56, -0.68), c.A, true)
	v:Group()
	K.Crystals(v, { at(0.3, 3.5, -0.4) * rot(24, 0, -18), at(-0.35, 3.45, 0.3) * rot(30, 0, 20), at(0.25, 3.2, 1.0) * rot(38, 0, -16) }, 1.05, c.A)
	v:Group("Tail", at(0, 2.7, 1.8))
	local curve = { vec(0, 2.7, 1.7), vec(0, 2.9, 3.0), vec(0, 1.8, 3.7), vec(0, 1.1, 4.4) }
	v:Path(curve, 7, function(frame, t, index)
		for side = 0, 5 do
			v:Feather(frame * rot(0, side * 60 + index * 30, 0) * at(0, 0, -0.18 - math.sin(t * math.pi) * 0.25) * rot(-16, 0, 0), 1.1, 0.42, if t > 0.7 then K.White else c.P, if t > 0.6 then c.A else c.S)
		end
	end)
	v:Group("Floaters", at(0, 6, -3)) -- zählt nicht zur Grösse
	for index = 0, 5 do -- Eisatem
		v:Put(0.3 - index * 0.03, 0.3 - index * 0.03, 0.3 - index * 0.03, (index % 2 - 0.5) * 0.4, 6.6 + index * 0.24, -3.7 - index * 0.2, ICE, true, 30, index * 40)
	end
	v:Group()
end

-- Yeti: riesige Arme bis zum Boden, Zottelfell, Hörner, blaues Gesicht
function Pets.Yeti(v, c)
	K.Ball(v, 0, 3.6, 0.2, 3.6, 3.6, 2.6, c.P)
	for row = 0, 6 do -- lange Zotteln
		local w = 1.05 + math.sin((row + 1.6) / 8 * math.pi) * 0.8
		K.Ruff(v, at(0, 5.0 - row * 0.52, 0.2), w, w * 0.74, 16, 1.05, if row % 2 == 0 then c.P else shade(c.P, -0.1), c.S, 14)
	end
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		v:Group(info[1], at(info[2] * 0.8, 1.6, 0.2))
		K.Ball(v, info[2] * 0.85, 1.1, 0.2, 1.3, 1.8, 1.4, c.P)
		K.Ruff(v, at(info[2] * 0.85, 1.2, 0.2), 0.62, 0.66, 9, 0.9, c.P, c.S, 10)
		v:Put(1.35, 0.4, 1.8, info[2] * 0.9, 0.2, -0.2, c.A)
		for toe = -1, 1 do
			v:Put(0.38, 0.34, 0.4, info[2] * 0.9 + toe * 0.44, 0.18, -1.2, shade(c.A, 0.2))
		end
	end
	v:Group("ArmR", at(1.7, 4.8, 0))
	K.Ball(v, 2.0, 4.7, 0, 1.6, 1.5, 1.6, c.P)
	K.Tube(v, { vec(2.0, 4.6, 0), vec(3.1, 3.4, -0.1), vec(2.8, 1.3, -0.9) }, 6, function(t)
		return 1.15 + t * 0.3
	end, function()
		return c.P
	end)
	v:Path({ vec(2.0, 4.6, 0), vec(3.1, 3.4, -0.1), vec(2.8, 1.6, -0.9) }, 5, function(frame)
		K.Ruff(v, CFrame.new(frame.Position + vec(0, 0.3, 0)), 0.62, 0.62, 9, 0.95, c.P, c.S, 16)
	end)
	K.Ball(v, 2.8, 0.75, -1.1, 1.5, 1.2, 1.4, c.A)
	for finger = -1, 1 do
		v:Put(0.38, 0.75, 0.42, 2.8 + finger * 0.46, 0.4, -1.75, shade(c.A, 0.12))
		v:Spike(at(2.8 + finger * 0.46, 0.2, -1.95) * rot(-120, 0, 0), 0.4, 0.24, K.Bone)
	end
	v:MirrorGroup("ArmL")
	v:Group("Head", at(0, 5.0, -0.7))
	K.Ball(v, 0, 5.5, -0.9, 2.2, 2.0, 1.7, c.P)
	for index = 0, 14 do
		v:Feather(at(0, 5.5, -0.9) * rot(0, 0, index * 24) * at(0, 0.75, 0) * rot(-6, 0, 0), 0.95, 0.42, if index % 2 == 0 then c.P else shade(c.P, -0.1), c.S)
	end
	v:Put(1.6, 1.3, 0.4, 0, 5.45, -1.65, c.A)
	v:Put(1.75, 0.34, 0.5, 0, 6.0, -1.72, shade(c.A, -0.25))
	v:Put(0.5, 0.3, 0.3, 0, 5.4, -1.9, shade(c.A, -0.25))
	K.Eyes(v, at(0, 5.72, -1.88), 0.42, 0.34, rgb(255, 240, 120), "angry", c.P)
	v.Keep = true
	v:Put(1.2, 0.42, 0.2, 0, 4.98, -1.84, K.Mouth)
	v:Two(0.22, 0.2, 0.2, 0.14, 5.1, -1.9, K.Bone)
	v:Mirror(function()
		v:Spike(at(0.46, 4.85, -1.92), 0.62, 0.26, K.Bone) -- Hauer von unten
	end)
	v.Keep = false
	v:Mirror(function()
		K.Horn(v, { vec(0.8, 6.1, -0.9), vec(1.9, 6.1, -0.8), vec(1.9, 7.2, -1.2) }, 7, 0.52, 0.18, rgb(90, 105, 140), rgb(120, 140, 175), ICE, true)
	end)
	v:Group()
	for index = 0, 4 do -- Eiszapfen auf den Schultern
		v:Two(0.26, 0.3, 0.26, 1.6 + index * 0.22, 5.5 - index * 0.16, 0.3, K.White, false, 20, index * 30)
	end
end

-- Mammut: Rüssel, gewaltige Stosszähne, bodenlanges Fell, Schneehaube
function Pets.Mammoth(v, c)
	K.Ball(v, 0, 3.8, 0.7, 3.2, 3.6, 4.4, c.P)
	K.Ball(v, 0, 5.0, -0.4, 2.4, 2.0, 2.2, c.P)
	for row = 0, 4 do -- Fellvorhang
		for index = 0, 9 do
			local z = -1.1 + index * 0.4
			v:Mirror(function()
				v:Feather(at(1.35 + math.sin(index / 9 * math.pi) * 0.25, 4.9 - row * 0.62, z) * rot(180, 0, 8) * rot(0, 90, 0), 1.35 + noise(index, row) * 0.4, 0.5, shade(c.P, (row % 2) * -0.14 + noise(row, index) * 0.12), c.S)
			end)
		end
	end
	K.Coat(v, 0, 3.9, 0.7, 3.2, 3.6, 4.4, 6, 12, 0.9, c.P, c.S, 18, function(_, y)
		return y > 0.35
	end)
	K.FourLegs(v, 0.95, 2.8, -0.7, 2.1, 1.3, 1.0, c.P, shade(c.P, -0.15), "stump", K.Bone)
	v:Group("Head", at(0, 4.9, -1.2))
	K.Ball(v, 0, 5.2, -1.9, 2.4, 2.5, 1.9, c.P)
	K.Ball(v, 0, 6.4, -1.7, 1.7, 1.2, 1.5, shade(c.P, -0.1))
	for index = -3, 3 do -- Stirnschopf
		v:Feather(at(index * 0.24, 6.8, -2.3) * rot(196, 0, index * 7), 1.5 - math.abs(index) * 0.14, 0.4, shade(c.P, -0.2), c.S)
	end
	K.SideEyes(v, 1.05, 5.3, -2.4, 0.42, c.A, shade(c.P, -0.3))
	v:Mirror(function()
		K.Ball(v, 1.55, 5.4, -1.3, 1.1, 1.5, 0.4, shade(c.P, -0.06), false, rot(0, -28, -12))
		K.Horn(v, { vec(0.75, 4.3, -2.6), vec(1.2, 1.9, -3.6), vec(1.9, 1.2, -6.0), vec(0.6, 3.6, -6.6) }, 15, 0.56, 0.18, K.Bone, shade(K.Bone, -0.08), K.White)
		v:Put(0.68, 0.3, 0.68, 0.85, 3.75, -2.85, K.Gold, false, 24)
		v:Put(0.72, 0.1, 0.72, 0.85, 3.75, -2.85, c.A, true, 24)
	end)
	v:Path({ vec(0, 4.8, -2.7), vec(0, 3.0, -3.6), vec(0, 1.0, -2.9), vec(0, 0.9, -4.2), vec(0, 2.0, -4.6) }, 13, function(frame, t, index, length) -- Rüssel
		local w = 0.95 - t * 0.5
		v:Box(vec(w, length * 1.2, w), frame, if index % 2 == 0 then shade(c.P, 0.1) else shade(c.P, -0.05))
	end)
	v:Group("Tail", at(0, 4.2, 2.8))
	K.Horn(v, { vec(0, 4.2, 2.7), vec(0, 3.6, 3.4), vec(0, 2.6, 3.3) }, 5, 0.3, 0.24, c.P, c.P, c.Dark)
	v:Group()
	for index = 0, 9 do -- Schnee und Eis auf dem Rücken
		local a = index * 2.4
		K.Ball(v, math.sin(a) * index * 0.09, 5.75 - index * 0.03, 0.8 + math.cos(a) * index * 0.16, 1.2, 0.5, 1.2, if index % 2 == 0 then K.White else shade(ICE, 0.6))
	end
	K.Crystals(v, { at(0.4, 5.9, 0.2) * rot(8, 0, -14), at(-0.45, 5.9, 0.9) * rot(12, 0, 18), at(0.2, 5.7, 1.7) * rot(26, 0, -6) }, 1.3, ICE)
	K.Orbit(v, "Snowflakes", 4.4, 4.4, 8, 0.05, rot(8, 0, 6), function(frame, index)
		for ray = 0, 2 do
			v:Box(vec(0.12, 0.8, 0.12), frame * rot(0, index * 20, ray * 60), if index % 2 == 0 then ICE else K.White, true)
		end
	end)
end

-- Frostgreif: Adler vorn, Schneeleopard hinten, Schwingen nach hinten gelegt
function Pets.FrostGriffin(v, c)
	local beak = rgb(255, 205, 80)
	K.Tube(v, { vec(0, 3.7, -0.9), vec(0, 3.1, 0.5), vec(0, 3.3, 2.0) }, 7, function(t)
		return 1.85 - t * 0.45
	end, function(_, t)
		return if t > 0.45 then c.S else c.P
	end)
	K.Coat(v, 0, 3.6, -0.6, 2.0, 2.1, 1.9, 5, 12, 0.75, c.P, K.White, 18)
	for index = 0, 13 do -- Leopardenflecken
		v:Two(0.1, 0.3, 0.3, 0.76, 3.0 + noise(index, 1) * 0.9, 0.7 + noise(index, 2) * 1.5, c.A, index % 3 == 0, 45)
	end
	K.Leg(v, "LegFL", vec(-0.65, 3.0, -0.9), vec(-0.75, 0, -1.2), -0.15, 0.95, 0.4, c.P, beak, "bird", K.Ink)
	K.Leg(v, "LegFR", vec(0.65, 3.0, -0.9), vec(0.75, 0, -1.2), -0.15, 0.95, 0.4, c.P, beak, "bird", K.Ink)
	K.Leg(v, "LegBL", vec(-0.6, 3.0, 1.8), vec(-0.65, 0, 2.0), 0.5, 1.15, 0.5, c.S, c.S, "paw", K.Ink)
	K.Leg(v, "LegBR", vec(0.6, 3.0, 1.8), vec(0.65, 0, 2.0), 0.5, 1.15, 0.5, c.S, c.S, "paw", K.Ink)
	v:Group("Head", at(0, 4.4, -1.3))
	K.Tube(v, { vec(0, 4.0, -1.0), vec(0, 5.0, -1.9), vec(0, 5.9, -1.8) }, 4, function(t)
		return 1.4 - t * 0.3
	end, function()
		return c.P
	end)
	for row = 0, 2 do
		K.Ruff(v, at(0, 5.7 - row * 0.5, -1.8 + row * 0.12), 0.6 + row * 0.12, 0.6 + row * 0.1, 12, 0.9, if row % 2 == 0 then K.White else c.P, c.A, 22, row == 2)
	end
	K.Ball(v, 0, 6.2, -2.0, 1.3, 1.25, 1.5, K.White)
	K.Horn(v, { vec(0, 6.15, -2.6), vec(0, 6.3, -3.5), vec(0, 5.4, -3.7) }, 6, 0.62, 0.22, beak, shade(beak, -0.1), K.Ink) -- Hakenschnabel
	v:Put(0.4, 0.18, 0.7, 0, 5.78, -2.95, shade(beak, -0.2))
	K.SideEyes(v, 0.63, 6.35, -2.35, 0.36, c.A, c.Dark)
	v:Mirror(function()
		for index = 0, 2 do
			v:Feather(at(0.4, 6.6 - index * 0.1, -1.7) * rot(28 + index * 16, 0, -(16 + index * 20)), 1.5 - index * 0.25, 0.36, if index == 1 then c.A else c.P, K.White, true)
		end
	end)
	v:Group("WingR", at(0.9, 4.2, -0.4)) -- Schwingen aus Eisfedern, schräg nach hinten oben
	local arm = { vec(0.8, 4.2, -0.4), vec(2.2, 6.6, 0.1), vec(4.0, 6.3, 0.9) }
	for layer = 0, 2 do
		for index = 0, 11 - layer do
			local t = index / 11
			local spot = Sculpt.Bezier(arm, t)
			v:Feather(CFrame.new(spot + vec(0.05 * layer, 0, 0)) * rot(0, 0, -(164 - t * 128)) * rot(24, 0, 0) * rot(0, 16, 0), (3.5 - layer * 1.05) * (0.7 + t * 0.4), 0.52, ({ c.A, c.P, K.White })[layer + 1], if layer == 0 then K.White else shade(c.P, 0.4), layer == 0)
		end
	end
	K.Tube(v, arm, 6, function(t)
		return 0.7 - t * 0.3
	end, function()
		return c.P
	end)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 3.5, 2.3))
	K.Horn(v, { vec(0, 3.5, 2.2), vec(0.2, 2.6, 4.0), vec(0.9, 4.2, 5.0), vec(0.4, 5.4, 4.4) }, 10, 0.42, 0.34, c.S, shade(c.S, -0.12), c.A, true)
	for index = 0, 5 do
		v:Spike(at(0.4, 5.3, 4.4) * rot(20, index * 60, 0) * rot(-34, 0, 0), 1.1, 0.3, c.A, K.White, true)
	end
	v:Group()
	K.Orbit(v, "Ice", 2.4, 3.6, 7, 0.08, rot(-10, 0, 8), function(frame, index)
		v:Spike(frame * rot(index * 20, 0, 24), 0.8, 0.34, ICE, K.White, true)
		v:Spike(frame * rot(index * 20 + 180, 0, 24), 0.5, 0.34, ICE, K.White, true)
	end)
end

return Pets
