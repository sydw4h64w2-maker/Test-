--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local STEEL, NIGHT = rgb(190, 200, 220), rgb(20, 16, 48)

local Pets: { [string]: K.Build } = {}

-- Ausserirdischer in seiner Untertasse
function Pets.Alien(v, c)
	for layer = 0, 5 do -- Untertasse
		local r = ({ 0.9, 1.7, 2.5, 2.7, 2.2, 1.5 })[layer + 1]
		for turn = 0, 3 do
			v:Put(r * 1.85, 0.27 + turn * 0.003, r * 0.77, 0, 1.5 + layer * 0.26, 0, if layer == 3 then c.S elseif layer < 2 then c.Dark else shade(STEEL, layer * 0.04 - 0.1), false, 0, turn * 45)
		end
	end
	for index = 0, 11 do
		v:Box(vec(0.36, 0.3, 0.3), at(0, 2.02, 0) * rot(0, index * 30, 0) * at(0, 0, -2.42), if index % 2 == 0 then c.A else rgb(255, 120, 200), true)
	end
	for index = 0, 5 do -- Fangstrahl
		v:Put(0.9 + index * 0.24, 0.14, 0.9 + index * 0.24, 0, 1.2 - index * 0.22, 0, shade(c.A, index * 0.12), true, 0, index * 15)
	end
	K.Ball(v, 0, 3.4, 0, 1.2, 1.2, 1.0, c.P)
	v:Group("ArmR", at(0.5, 3.5, 0))
	K.Tube(v, { vec(0.5, 3.5, 0), vec(1.3, 3.2, -0.3), vec(1.6, 4.1, -0.5) }, 4, function()
		return 0.26
	end, function()
		return c.P
	end)
	for finger = -1, 1 do
		v:Put(0.13, 0.42, 0.13, 1.62 + finger * 0.17, 4.35, -0.5, c.P, false, 0, 0, finger * -20)
	end
	v:MirrorGroup("ArmL")
	v:Group("Head", at(0, 3.9, 0))
	K.Ball(v, 0, 5.1, -0.05, 2.5, 2.0, 1.9, c.P)
	K.Ball(v, 0, 4.5, -0.15, 1.5, 1.2, 1.4, c.P)
	v.Keep = true
	for _, side in { -1, 1 } do -- schräge Mandelaugen
		local eye = at(side * 0.55, 4.95, -0.98) * rot(0, side * -10, side * 24)
		v:Box(vec(0.85, 0.5, 0.14), eye, K.Ink)
		v:Box(vec(0.65, 0.68, 0.13), eye, K.Ink)
		v:Box(vec(0.24, 0.2, 0.15), eye * at(0.14, 0.14, -0.03), K.White, true)
		v:Box(vec(0.5, 0.12, 0.15), eye * at(0, -0.2, -0.03), c.A, true)
	end
	v.Keep = false
	v:Put(0.34, 0.09, 0.1, 0, 4.25, -0.86, K.Ink)
	v:Mirror(function()
		K.Horn(v, { vec(0.5, 5.9, 0), vec(0.7, 6.7, 0), vec(1.1, 7.0, -0.1) }, 4, 0.14, 0.12, c.P, c.P, c.P)
		K.Ball(v, 1.1, 7.05, -0.1, 0.42, 0.42, 0.42, c.A, true)
	end)
	v:Group()
end

-- Raumfahrer-Affe: Glashelm, Düsenrucksack, Banane
function Pets.AstroMonkey(v, c)
	local fur, face = c.P, rgb(255, 214, 170)
	local suit = rgb(240, 244, 252)
	K.Ball(v, 0, 2.0, 0, 1.9, 2.1, 1.6, suit)
	v:Put(1.8, 0.26, 1.5, 0, 1.45, 0, c.S)
	v:Put(0.95, 0.65, 0.2, 0, 2.2, -0.82, STEEL)
	v:Put(0.24, 0.24, 0.24, -0.26, 2.32, -0.86, rgb(255, 80, 90), true)
	v:Put(0.24, 0.24, 0.24, 0.04, 2.32, -0.86, c.A, true)
	v:Put(0.6, 0.12, 0.24, -0.08, 2.04, -0.86, rgb(90, 220, 255), true)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		v:Group(info[1], at(info[2] * 0.45, 1.2, 0))
		K.Tube(v, { vec(info[2] * 0.45, 1.2, 0), vec(info[2] * 0.8, 0.8, -0.3), vec(info[2] * 0.7, 0.35, 0) }, 3, function()
			return 0.65
		end, function()
			return suit
		end)
		v:Put(0.8, 0.4, 1.1, info[2] * 0.7, 0.2, -0.2, c.S)
	end
	v:Group()
	v:Two(0.7, 1.7, 0.7, 0.45, 2.2, 1.0, STEEL) -- Düsenrucksack
	v:Two(0.5, 0.3, 0.5, 0.45, 3.15, 1.0, c.S)
	v:Two(0.55, 0.3, 0.55, 0.45, 1.25, 1.0, K.Ink)
	v:Mirror(function()
		for index = 0, 3 do
			v:Put(0.46 - index * 0.09, 0.3, 0.46 - index * 0.09, 0.45, 1.0 - index * 0.24, 1.0, if index < 2 then rgb(120, 210, 255) else K.White, true, 0, index * 30)
		end
	end)
	v:Group("ArmR", at(0.9, 2.7, 0)) -- reckt die Banane
	K.Tube(v, { vec(0.85, 2.7, 0), vec(1.8, 2.7, -0.2), vec(1.9, 4.0, -0.4) }, 4, function()
		return 0.56
	end, function(index)
		return if index == 4 then c.S else suit
	end)
	K.Horn(v, { vec(1.6, 4.4, -0.4), vec(2.4, 4.9, -0.4), vec(2.2, 5.9, -0.4) }, 6, 0.46, 0.22, rgb(255, 220, 60), rgb(255, 230, 100), rgb(120, 85, 40))
	v:Group("ArmL", at(-0.9, 2.7, 0))
	K.Tube(v, { vec(-0.85, 2.7, 0), vec(-1.7, 2.2, -0.2), vec(-1.2, 1.5, -0.8) }, 4, function()
		return 0.56
	end, function(index)
		return if index == 4 then c.S else suit
	end)
	v:Group("Head", at(0, 3.1, 0))
	K.Ball(v, 0, 4.2, -0.05, 1.8, 1.7, 1.6, fur)
	v:Two(0.75, 0.75, 0.3, 0.33, 4.35, -0.75, face)
	K.Ball(v, 0, 3.8, -0.75, 1.3, 0.8, 0.65, face)
	v:Two(0.1, 0.1, 0.1, 0.1, 4.0, -1.06, K.Ink)
	v:Put(0.6, 0.12, 0.1, 0, 3.68, -1.08, rgb(150, 70, 60))
	K.Eyes(v, at(0, 4.4, -0.92), 0.36, 0.38, c.A, "round")
	v:Mirror(function()
		K.Ball(v, 1.05, 4.2, 0, 0.6, 0.85, 0.4, fur)
		K.Ball(v, 1.08, 4.2, -0.14, 0.36, 0.55, 0.26, face)
	end)
	for index = -1, 1 do
		v:Feather(at(0, 4.95, -0.2) * rot(10, 0, index * 22), 0.65, 0.26, fur, shade(fur, 0.2))
	end
	-- Helm: Ring, Bügel und Glanzkanten, damit das Gesicht frei bleibt
	for index = 0, 15 do
		v:Box(vec(0.58, 0.34, 0.3), at(0, 3.1, 0) * rot(0, index * 22.5, 0) * at(0, 0, -1.2), if index % 2 == 0 then c.S else suit)
	end
	for index = 0, 8 do
		local a = -10 + index * 25
		v:Box(vec(0.72, 0.18, 0.24), at(0, 4.2, 0.1) * rot(0, 0, 100 - index * 25) * at(0, 1.5, 0), if index % 2 == 0 then suit else rgb(150, 230, 255), index % 2 == 1)
		v:Box(vec(0.72, 0.18, 0.24), at(0, 4.2, 0.1) * rot(0, 90, 0) * rot(0, 0, math.min(90, a)) * at(0, 1.5, 0), suit)
	end
	v:Put(0.12, 0.6, 0.12, 0.9, 5.6, 0.4, STEEL)
	v:Put(0.3, 0.3, 0.3, 0.9, 5.95, 0.4, rgb(255, 80, 90), true, 45, 45)
	v:Group("Tail", at(0, 1.3, 0.8))
	K.Horn(v, { vec(0, 1.3, 0.8), vec(-0.6, 0.4, 2.6), vec(-2.6, 1.0, 2.2), vec(-2.2, 2.8, 2.0), vec(-1.5, 2.2, 2.0) }, 10, 0.36, 0.26, fur, shade(fur, 0.1), fur)
	v:Group()
end

-- Sternenroboter: Bildschirmgesicht, Teleskoparme, Rad statt Beinen
function Pets.StarRobot(v, c)
	v:Group("Wheel", at(0, 0.95, 0))
	for index = 0, 11 do -- dickes Rad
		v:Box(vec(1.1, 0.56, 0.34), at(0, 0.95, 0) * rot(index * 30, 0, 0) * at(0, 0, -0.8), if index % 2 == 0 then K.Ink else rgb(60, 62, 84))
	end
	v:Put(1.2, 0.8, 0.8, 0, 0.95, 0, STEEL, false, 45)
	v:Put(1.3, 0.4, 0.4, 0, 0.95, 0, c.A, true, 45)
	v:Group()
	v:Two(0.24, 1.5, 0.5, 0.78, 1.5, 0, c.S)
	v:Put(1.8, 0.34, 1.0, 0, 2.2, 0, c.S)
	K.Ball(v, 0, 3.3, 0, 2.5, 2.1, 2.1, c.P)
	v:Put(2.55, 0.24, 2.15, 0, 3.3, 0, c.S)
	for ray = 0, 4 do -- Sternreaktor
		v:Spike(at(0, 3.35, -1.1) * rot(0, 0, ray * 72), 0.75, 0.42, c.A, K.White, true)
	end
	v:Two(0.12, 0.6, 0.6, 1.26, 3.4, 0, STEEL, false, 45)
	for index = 0, 3 do
		v:Put(0.9, 0.1, 0.12, 0, 2.7 + index * 0.18, 1.02, c.A, index % 2 == 0)
	end
	for _, side in { -1, 1 } do
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.3, 3.7, 0))
		K.Ball(v, side * 1.45, 3.8, 0, 0.85, 0.85, 0.85, c.S)
		local points = if side > 0 then { vec(1.6, 3.8, 0), vec(2.7, 3.6, 0), vec(2.6, 5.2, -0.3) } else { vec(-1.6, 3.8, 0), vec(-2.6, 3.6, 0), vec(-2.4, 2.3, -0.7) }
		v:Path(points, 7, function(frame, _, index, length) -- Teleskopringe
			local w = if index % 2 == 0 then 0.42 else 0.3
			v:Box(vec(w, length * 1.1, w), frame, if index % 2 == 0 then STEEL else rgb(110, 118, 145))
		end)
		local hand = CFrame.new(points[3]) * (if side > 0 then CFrame.identity else rot(180, 0, 0))
		v:Box(vec(0.8, 0.35, 0.6), hand * at(0, 0.1, 0), c.S)
		for claw = -1, 1, 2 do
			v:Box(vec(0.24, 0.6, 0.45), hand * at(claw * 0.36, 0.5, 0) * rot(0, 0, claw * 14), STEEL)
			v:Box(vec(0.24, 0.4, 0.45), hand * at(claw * 0.3, 0.9, 0) * rot(0, 0, claw * -26), c.S)
		end
	end
	v:Group("Head", at(0, 4.3, 0))
	v:Put(0.7, 0.5, 0.7, 0, 4.45, 0, rgb(110, 118, 145))
	v:Put(2.6, 1.7, 1.5, 0, 5.55, 0, c.P)
	v:Put(2.3, 1.95, 1.3, 0, 5.55, 0, c.P)
	v:Put(2.2, 1.35, 0.2, 0, 5.55, -0.72, NIGHT)
	v.Keep = true
	v:Two(0.44, 0.5, 0.14, 0.52, 5.7, -0.8, c.A, true)
	v:Two(0.16, 0.16, 0.16, 0.6, 5.82, -0.83, K.White, true)
	for index = -2, 2 do -- Pixellächeln
		v:Put(0.2, 0.18, 0.14, index * 0.2, 5.12 + math.abs(index) * 0.09, -0.8, c.A, true)
	end
	v.Keep = false
	v:Two(0.36, 0.9, 0.9, 1.42, 5.55, 0, c.S)
	v:Two(0.2, 0.5, 0.5, 1.62, 5.55, 0, c.A, true, 45)
	v:Put(0.14, 0.9, 0.14, 0, 6.9, 0, STEEL)
	for ray = 0, 4 do
		v:Spike(at(0, 7.6, 0) * rot(0, 0, ray * 72), 0.5, 0.3, c.A, K.White, true)
	end
	v:Group()
end

-- Galaxiewal: trägt eine Sternenspirale auf dem Rücken
function Pets.GalaxyWhale(v, c)
	local spine = { vec(0, 3.0, -2.4), vec(0, 3.6, -0.4), vec(0, 3.3, 2.0), vec(0, 5.0, 3.8) }
	K.Tube(v, spine, 12, function(t)
		return 1.9 + math.sin(math.min(1, t * 1.5 + 0.1) * math.pi) * 1.0 - t * 1.35
	end, function()
		return c.P
	end)
	K.Ball(v, 0, 3.05, -1.7, 2.8, 2.5, 2.8, c.P)
	K.Ball(v, 0, 2.35, -2.0, 2.7, 1.7, 3.2, c.S) -- heller Unterkiefer mit Kehlfurchen
	for index = -3, 3 do
		v:Put(0.1, 0.62, 0.1, index * 0.3, 2.2, -3.58 + math.abs(index) * 0.08, shade(c.S, -0.4))
		v:Put(0.1, 0.1, 2.0, index * 0.3, 1.52 + math.abs(index) * 0.05, -2.0, shade(c.S, -0.4))
	end
	for index = 0, 33 do -- Sterne auf der Haut
		local a = (noise(index, 1) - 0.5) * math.pi * 1.25
		local t = noise(index, 2) * 0.85
		local spot = Sculpt.Bezier(spine, t)
		local w = (1.9 + math.sin(math.min(1, t * 1.5 + 0.1) * math.pi) * 1.0 - t * 1.35) * 0.51
		local size = 0.1 + noise(index, 3) * 0.14
		v:Box(Vector3.one * size, CFrame.new(spot + vec(math.sin(a) * w, math.cos(a) * w, 0)) * rot(45, 0, 45), if index % 4 == 0 then c.S else c.A, true)
	end
	v:Group("Head", at(0, 3.0, -2.0))
	v:Put(2.0, 0.7, 0.5, 0, 3.35, -3.0, shade(c.P, 0.1))
	v:Two(0.14, 0.12, 1.5, 1.4, 2.95, -2.3, K.Ink, false, -10)
	K.SideEyes(v, 1.42, 3.4, -1.9, 0.42, c.A)
	v:Group("WingR", at(1.2, 2.6, -0.8))
	for index = 0, 7 do
		local t = index / 7
		local spot = Sculpt.Bezier({ vec(1.1, 2.6, -0.8), vec(2.6, 2.4, -0.6), vec(3.7, 1.2, 0.8) }, t)
		v:Put(0.62, 0.3 - t * 0.1, 1.35 - t * 0.7, spot.X, spot.Y, spot.Z, if index == 7 then c.A else c.P:Lerp(c.S, t * 0.6), index == 7, 0, -t * 40, -16 - t * 30)
	end
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 4.4, 3.0))
	v:Mirror(function() -- Fluke
		for index = 0, 6 do
			local t = index / 6
			v:Put(0.42, 0.24 - t * 0.08, 1.25 - t * 0.75, 0.2 + index * 0.34, 5.0 + t * 0.7, 4.0 + t * 0.55, if index == 6 then c.A else c.P:Lerp(c.S, t * 0.6), index == 6, -30, -t * 34, 18)
		end
	end)
	local sky = at(0, 6.1, -0.6) * rot(-26, 0, 0)
	v:Group("Floaters", sky, 0.05) -- Spiralgalaxie statt Blas
	for arm = 0, 1 do
		for index = 0, 21 do
			local t = index / 21
			local a = arm * math.pi + t * math.pi * 1.9
			local r = 0.35 + t * 2.1
			v:Box(Vector3.one * (0.34 - t * 0.18), sky * at(math.cos(a) * r, noise(index, arm) * 0.14, math.sin(a) * r) * rot(index * 20, index * 30, 0), if index % 3 == 0 then K.White elseif index % 3 == 1 then c.S else c.A, true)
		end
	end
	K.Ball(v, 0, 6.1, -0.6, 0.8, 0.5, 0.8, rgb(255, 245, 200), true, rot(-26, 0, 0))
	v:Group()
	for index = 0, 6 do -- Sternenstaub trägt ihn
		local size = 0.2 + noise(index, 6) * 0.25
		v:Put(size, size, size, (noise(index, 4) - 0.5) * 3, 0.2 + index * 0.2, (noise(index, 5) - 0.5) * 4, if index % 2 == 0 then c.A else c.S, true, 45, 45)
	end
end

-- Novalöwe: Mähne aus Sternstrahlen, sitzt aufrecht, Pranke auf einem Planeten
function Pets.NovaLion(v, c)
	K.Tube(v, { vec(0, 1.2, 1.3), vec(0, 2.6, 0.9), vec(0, 4.4, -0.4) }, 7, function(t)
		return 2.3 - t * 0.45
	end, function()
		return c.P
	end)
	v:Mirror(function()
		K.Ball(v, 1.05, 1.1, 1.2, 1.2, 2.0, 2.4, c.P)
		v:Put(0.85, 0.45, 1.5, 1.2, 0.22, 0.0, c.P)
		for toe = -1, 1 do
			v:Put(0.22, 0.28, 0.24, 1.2 + toe * 0.27, 0.18, -0.82, shade(c.P, 0.2))
		end
	end)
	for index = 0, 15 do -- Sternbilder auf dem Fell
		v:Two(0.14, 0.2, 0.2, 1.68, 0.6 + noise(index, 1) * 1.1, 0.4 + noise(index, 2) * 1.6, if index % 3 == 0 then c.S else c.A, true, 45)
	end
	v:Group("ArmL", at(-0.75, 3.4, -0.6))
	K.Tube(v, { vec(-0.75, 3.6, -0.6), vec(-0.85, 1.8, -0.9), vec(-0.85, 0.4, -1.2) }, 5, function(t)
		return 1.05 - t * 0.3
	end, function()
		return c.P
	end)
	v:Put(0.95, 0.45, 1.2, -0.85, 0.23, -1.4, c.P)
	for toe = -1, 1 do
		v:Spike(at(-0.85 + toe * 0.28, 0.2, -1.95) * rot(-105, 0, 0), 0.34, 0.2, K.Bone)
	end
	v:Group("ArmR", at(0.75, 3.4, -0.6)) -- Pranke auf dem Ringplaneten
	K.Tube(v, { vec(0.75, 3.6, -0.6), vec(1.3, 2.9, -1.2), vec(1.4, 2.1, -2.0) }, 4, function(t)
		return 1.05 - t * 0.28
	end, function()
		return c.P
	end)
	v:Put(1.0, 0.45, 1.15, 1.4, 2.0, -2.3, c.P, false, 10)
	for toe = -1, 1 do
		v:Spike(at(1.4 + toe * 0.28, 1.9, -2.8) * rot(-125, 0, 0), 0.4, 0.2, K.Bone)
	end
	v:Group()
	K.Ball(v, 1.45, 0.95, -2.3, 1.9, 1.85, 1.9, c.S)
	v:Put(1.75, 0.24, 1.75, 1.45, 1.15, -2.3, shade(c.S, 0.3))
	v:Put(1.6, 0.2, 1.6, 1.45, 0.6, -2.3, shade(c.S, -0.25))
	v:Dots(at(1.45, 1.0, -2.3) * rot(14, 0, 18), 1.4, 26, 0.2, c.A, true)
	v:Group("Head", at(0, 4.6, -0.7))
	for layer = 0, 2 do -- Strahlenmähne
		for index = 0, 15 do
			local turn = at(0, 5.5, -0.7 + layer * 0.38) * rot(0, 0, index * 22.5 + layer * 11)
			local long = (if index % 2 == 0 then 2.0 else 1.35) + layer * 0.25
			v:Spike(turn * at(0, 0.75, 0) * rot(layer * 11, 0, 0), long, 0.6, ({ c.A, c.S, shade(c.P, 0.15) })[layer + 1], if layer == 2 then c.S else K.White, layer < 2)
		end
	end
	K.Ball(v, 0, 5.4, -1.1, 1.9, 1.8, 1.6, c.P)
	v:Put(1.1, 0.75, 0.6, 0, 5.05, -2.0, shade(c.P, 0.3))
	v:Put(0.55, 0.3, 0.2, 0, 5.38, -2.3, c.A, true)
	v:Put(0.12, 0.3, 0.1, 0, 5.1, -2.32, K.Ink)
	v:Two(0.34, 0.1, 0.1, 0.18, 4.93, -2.32, K.Ink, false, 0, 0, 18)
	v:Put(0.5, 0.7, 0.4, 0, 4.55, -1.8, c.S)
	K.Eyes(v, at(0, 5.75, -1.9), 0.5, 0.4, c.A, "angry", c.Dark)
	v:Two(0.5, 0.5, 0.3, 0.85, 6.25, -1.05, c.P, false, 0, 0, 45)
	v:Two(0.26, 0.26, 0.34, 0.85, 6.25, -1.08, c.S, false, 0, 0, 45)
	v:Group("Tail", at(0, 0.9, 2.2))
	K.Horn(v, { vec(0, 0.9, 2.2), vec(-0.8, 0.4, 4.0), vec(-2.6, 1.6, 3.8), vec(-2.4, 3.6, 3.2) }, 10, 0.42, 0.34, c.P, shade(c.P, 0.12), c.P)
	for ray = 0, 7 do -- Stern als Quaste
		v:Spike(at(-2.4, 3.7, 3.2) * rot(0, 0, ray * 45), if ray % 2 == 0 then 1.1 else 0.65, 0.4, c.A, K.White, true)
	end
	v:Group()
	K.Orbit(v, "Planets", 2.4, 4.2, 5, 0.06, rot(14, 0, -12), function(frame, index)
		local tone = ({ c.S, c.A, rgb(90, 200, 255), rgb(255, 120, 90), rgb(140, 240, 160) })[index]
		local size = 0.5 + index % 3 * 0.18
		v:Box(vec(size, size * 0.6, size * 0.6), frame, tone)
		v:Box(vec(size * 0.6, size, size * 0.6), frame, shade(tone, 0.12))
		v:Box(vec(size * 0.6, size * 0.6, size), frame, shade(tone, -0.12))
		if index % 2 == 1 then
			v:Dots(frame * rot(20, 0, 20), size * 0.85, 12, 0.11, K.White, true)
		end
	end)
end

-- Leerenkoloss: schwebender Titan mit vier Armen, schwarzem Loch in der Brust und zerbrochenem Unterleib
function Pets.VoidColossus(v, c)
	local plate = shade(c.P, 0.12)
	K.Tube(v, { vec(0, 3.8, 0), vec(0, 4.8, 0), vec(0, 6.6, 0) }, 5, function(t)
		return 1.7 + t * 1.7
	end, function()
		return c.P
	end)
	v:Mirror(function() -- geteilte Brustplatten rund um das Loch
		for row = 0, 4 do
			v:Put(0.95 - math.abs(row - 2) * 0.05, 0.5, 0.5, 1.15 + row * 0.12, 4.6 + row * 0.5, -1.25 - row * 0.1, if row % 2 == 0 then plate else c.S, false, 0, -14)
		end
		for index = 0, 3 do
			v:Put(0.16, 0.8, 0.16, 1.0 + index * 0.34, 5.0 + index * 0.4, -1.62, c.A, true, 0, 0, -34)
		end
	end)
	v.Keep = true -- schwarzes Loch
	for _, turn in { 0, 30, 60 } do
		v:Put(1.3, 1.3, 0.5, 0, 5.6, -1.4, K.Ink, false, 0, 0, turn)
	end
	for ring = 0, 1 do
		for index = 0, 15 do
			v:Box(vec(0.4 - ring * 0.08, 0.17, 0.2), at(0, 5.6, -1.62) * rot(0, 0, index * 22.5) * at(0, 0.8 + ring * 0.24, 0) * rot(0, 0, 14), if ring == 0 then K.White elseif index % 2 == 0 then c.A else c.S, true)
		end
	end
	v.Keep = false
	for index = 0, 12 do -- Unterleib zerfällt in schwebende Splitter
		local t = index / 12
		local a = index * 2.4
		local r = (1 - t) * 0.95 + 0.1
		local size = 1.05 - t * 0.75
		v:Box(vec(size, size * 0.8, size), at(math.sin(a) * r, 3.6 - t * 3.3, math.cos(a) * r) * rot(index * 25, index * 40, index * 15), if index % 3 == 0 then c.S else c.P)
		v:Box(vec(size * 0.4, size * 0.86, size * 0.4), at(math.sin(a) * r, 3.6 - t * 3.3, math.cos(a) * r) * rot(index * 25, index * 40, index * 15), c.A, true)
	end
	v:Group("Head", at(0, 7.0, -0.2))
	v:Put(1.4, 1.2, 1.4, 0, 7.7, -0.4, c.P)
	v:Put(1.1, 1.7, 1.2, 0, 7.8, -0.4, plate)
	v:Put(0.8, 0.5, 0.5, 0, 7.05, -0.85, c.S)
	v.Keep = true
	v:Put(0.3, 1.0, 0.2, 0, 7.6, -1.05, c.A, true) -- T-förmiges Visier
	v:Two(0.55, 0.24, 0.2, 0.36, 7.95, -1.05, c.A, true, 0, 0, 14)
	v.Keep = false
	for index = -3, 3 do -- schwebende Krone aus Monolithen
		local tall = 1.7 - math.abs(index) * 0.26
		v:Put(0.34, tall, 0.34, index * 0.5, 9.3 - math.abs(index) * 0.26, -0.1 + math.abs(index) * 0.12, if index % 2 == 0 then c.P else plate, false, 0, 0, -index * 7)
		v:Put(0.16, tall * 0.7, 0.38, index * 0.5, 9.3 - math.abs(index) * 0.26, -0.1 + math.abs(index) * 0.12, c.A, true, 0, 0, -index * 7)
	end
	for pair = 0, 1 do -- vier Arme: oben erhoben, unten offen
		for _, side in { -1, 1 } do
			local root = vec(side * (1.9 - pair * 0.35), 6.6 - pair * 1.35, 0.1)
			local elbow = if pair == 0 then vec(side * 3.6, 6.4, 0.2) else vec(side * 3.0, 4.2, 0)
			local hand = if pair == 0 then vec(side * 3.7, 8.2, -0.7) else vec(side * 2.7, 3.4, -1.9)
			v:Group((if side > 0 then "ArmR" else "ArmL") .. (if pair == 0 then "" else "2"), CFrame.new(root))
			K.Ball(v, root.X + side * 0.2, root.Y + 0.1, 0.1, 1.5 - pair * 0.4, 1.4 - pair * 0.4, 1.5 - pair * 0.4, plate)
			if pair == 0 then
				for index = 0, 2 do
					v:Spike(at(side * (2.1 + index * 0.3), 7.1 - index * 0.2, 0.2) * rot(0, 0, side * -(18 + index * 22)), 1.4 - index * 0.25, 0.42, c.S, c.A, true)
				end
			end
			-- Unterarme schweben frei, verbunden durch Licht
			K.Tube(v, { root, root:Lerp(elbow, 0.8) }, 3, function()
				return 0.85 - pair * 0.15
			end, function()
				return c.P
			end)
			v:Box(Vector3.one * 0.6, CFrame.new(elbow) * rot(45, 0, 45), c.A, true)
			K.Tube(v, { elbow:Lerp(hand, 0.28), hand }, 3, function(t)
				return 0.75 + t * 0.35 - pair * 0.12
			end, function(index)
				return if index == 2 then c.S else plate
			end)
			for finger = -1, 1 do
				local lift = if pair == 0 then vec(finger * 0.36, 0.75, -0.1) else vec(finger * 0.34, 0.1, -0.75)
				v:Box(vec(0.3, 0.3, 0.3) + vec(math.abs(lift.X), math.abs(lift.Y), math.abs(lift.Z)) * 0.5, CFrame.new(hand + lift), c.P)
			end
			if pair == 0 then -- links Sonne, rechts Mond
				local tone = if side > 0 then rgb(255, 205, 90) else rgb(150, 190, 255)
				K.Ball(v, hand.X, hand.Y + 1.7, hand.Z, 1.15, 1.15, 1.15, tone, true)
				for ray = 0, 7 do
					if side > 0 then
						v:Spike(CFrame.new(hand + vec(0, 1.7, 0)) * rot(0, 0, ray * 45) * at(0, 0.6, 0), 0.5, 0.26, tone, K.White, true)
					elseif ray < 5 then
						v:Box(vec(0.3, 0.3, 0.2), CFrame.new(hand + vec(0, 1.7, -0.1)) * rot(0, 0, ray * 45 + 90) * at(0, 0.72, 0), K.White)
					end
				end
			end
		end
	end
	v:Group("OrbitDisk", at(0, 5.2, 0) * rot(-16, 0, 10), 0.05) -- Akkretionsscheibe hinter dem Körper
	v:Dots(at(0, 5.2, 0) * rot(-16, 0, 10), 4.2, 60, 0.2, c.A, true, 6, c.S)
	v:Dots(at(0, 5.2, 0) * rot(-16, 0, 10), 3.7, 40, 0.14, K.White, true)
	v:Group("OrbitRocks", at(0, 1.4, 0), -0.08)
	for index = 0, 7 do
		local frame = at(0, 1.4 + index % 3 * 0.4, 0) * rot(0, index * 45, 0) * at(0, 0, -2.5 - index % 2 * 0.5)
		local size = 0.4 + index % 3 * 0.18
		v:Box(vec(size, size * 1.3, size), frame * rot(index * 30, 20, 25), c.P)
		v:Box(vec(size * 1.08, size * 0.3, size * 1.08), frame * rot(index * 30, 20, 25), c.A, true)
	end
	v:Group()
end

return Pets
