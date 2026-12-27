--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise

local Pets: { [string]: K.Build } = {}

-- Häschen: sitzt aufrecht und hält eine Karotte
function Pets.Bunny(v, c)
	K.Ball(v, 0, 1.5, 0.25, 2.1, 2.5, 2.1, c.P)
	K.Coat(v, 0, 1.5, 0.25, 2.1, 2.5, 2.1, 5, 13, 0.6, c.P, c.S, 14, function(_, _, z)
		return z > -0.35
	end)
	K.Ball(v, 0, 1.4, -0.62, 1.4, 1.8, 0.7, c.S)
	v:Two(0.85, 0.4, 1.7, 0.75, 0.2, -0.6, c.P) -- grosse Hinterpfoten
	v:Two(0.5, 0.1, 0.7, 0.75, 0.42, -1.0, c.A)
	for toe = -1, 1 do
		v:Two(0.22, 0.24, 0.3, 0.75 + toe * 0.26, 0.2, -1.5, c.S)
	end
	v:Group("Tail", at(0, 0.9, 1.3))
	K.Ball(v, 0, 0.95, 1.5, 0.95, 0.95, 0.9, c.S)
	v:Group("Head", at(0, 2.7, -0.1))
	K.Ball(v, 0, 3.45, -0.2, 1.9, 1.65, 1.65, c.P)
	v:Two(0.55, 0.45, 0.4, 0.26, 3.1, -1.0, c.S)
	v:Put(0.28, 0.2, 0.2, 0, 3.32, -1.2, c.A)
	v:Two(0.17, 0.34, 0.12, 0.1, 2.8, -1.1, K.White)
	v:Two(0.36, 0.22, 0.1, 0.72, 3.15, -0.95, c.A)
	K.Eyes(v, at(0, 3.58, -1.0), 0.48, 0.46, rgb(120, 80, 60), "round")
	K.Tube(v, { vec(0.45, 4.1, 0), vec(0.55, 5.2, 0.1), vec(0.7, 6.0, 0.2) }, 5, function(t)
		return 0.35 + math.sin(t * math.pi) * 0.38
	end, function()
		return c.P
	end)
	v:Put(0.34, 1.4, 0.12, 0.56, 5.1, -0.28, c.A, false, 0, 0, -6)
	K.Tube(v, { vec(-0.45, 4.1, 0), vec(-0.6, 5.3, 0.1), vec(-1.0, 5.7, 0), vec(-1.7, 5.0, -0.2) }, 6, function(t) -- Knickohr
		return 0.35 + math.sin(t * math.pi) * 0.38
	end, function()
		return shade(c.P, -0.06)
	end)
	v:Group("ArmR", at(0.7, 2.3, -0.4))
	K.Tube(v, { vec(0.85, 2.3, -0.4), vec(0.9, 1.7, -0.9), vec(0.3, 1.75, -1.3) }, 3, function()
		return 0.46
	end, function()
		return c.P
	end)
	v:MirrorGroup("ArmL")
	v:Group()
	for index = 0, 5 do -- Karotte
		local w = 0.62 - index * 0.09
		v:Put(w, 0.32, w, 0.25 - index * 0.17, 2.1 - index * 0.24, -1.5, if index % 2 == 0 then rgb(255, 130, 40) else rgb(240, 110, 30), false, 0, 0, -35)
	end
	for index = -1, 1 do
		v:Feather(at(0.4, 2.25, -1.5) * rot(0, 0, -40 + index * 26), 0.9, 0.26, rgb(90, 190, 70), rgb(150, 235, 100))
	end
end

-- Fuchs: schleicht flach am Boden, riesiger Schweif
function Pets.Fox(v, c)
	K.Tube(v, { vec(0, 1.55, -1.3), vec(0, 1.35, 0.1), vec(0, 1.75, 1.5) }, 6, function(t)
		return 1.35 - math.sin(t * math.pi) * 0.15
	end, function()
		return c.P
	end)
	K.Coat(v, 0, 1.55, 0.1, 1.5, 1.45, 3.4, 7, 9, 0.6, c.P, shade(c.P, 0.3), 12, function(_, y)
		return y > -0.5
	end)
	v:Put(0.8, 0.2, 2.4, 0, 0.9, 0, c.S)
	K.FourLegs(v, 0.55, 1.5, -1.15, 1.35, 0.7, 0.42, c.P, c.A, "paw", K.Ink)
	v:Group("Head", at(0, 1.9, -1.6))
	K.Ruff(v, at(0, 2.2, -1.5) * rot(-60, 0, 0), 0.75, 0.7, 12, 0.9, c.S, K.White, 30)
	v:Put(1.75, 1.0, 0.9, 0, 2.2, -2.0, c.P)
	v:Put(1.4, 1.2, 0.8, 0, 2.2, -2.0, shade(c.P, 0.08))
	for index = 0, 3 do -- spitze Schnauze
		local w = 1.0 - index * 0.2
		v:Put(w, 0.55 - index * 0.08, 0.36, 0, 2.02 - index * 0.04, -2.55 - index * 0.32, if index == 3 then c.A else c.P)
		v:Put(w * 0.9, 0.22, 0.36, 0, 1.76 + index * 0.02, -2.52 - index * 0.32, c.S)
	end
	v:Two(0.7, 0.5, 0.5, 0.72, 1.95, -2.2, c.S, false, 0, 20, 12)
	K.Eyes(v, at(0, 2.36, -2.46), 0.45, 0.34, rgb(255, 200, 60), "slit")
	v:Mirror(function()
		for index = 0, 4 do -- grosse Dreiecksohren
			v:Put(0.8 - index * 0.17, 0.3, 0.3, 0.6 + index * 0.05, 2.85 + index * 0.27, -1.9, if index > 2 then c.A else c.P)
			if index < 3 then
				v:Put(0.45 - index * 0.13, 0.28, 0.1, 0.6 + index * 0.05, 2.82 + index * 0.27, -2.08, c.S)
			end
		end
	end)
	v:Group("Tail", at(0, 1.8, 1.6))
	K.Tube(v, { vec(0, 1.8, 1.6), vec(0.2, 1.7, 3.2), vec(0.9, 3.0, 4.2), vec(0.5, 4.6, 3.6) }, 9, function(t)
		return 0.5 + math.sin(math.min(1, t * 1.1) * math.pi) * 1.15
	end, function(_, t)
		return if t > 0.72 then c.S else c.P
	end)
	v:Path({ vec(0, 1.8, 1.6), vec(0.2, 1.7, 3.2), vec(0.9, 3.0, 4.2), vec(0.5, 4.6, 3.6) }, 8, function(frame, t, index)
		for side = 0, 4 do
			v:Feather(frame * rot(0, side * 72 + index * 36, 0) * at(0, 0, -0.35 - math.sin(t * math.pi) * 0.35) * rot(-24, 0, 0), 1.0, 0.42, if t > 0.66 then c.S else c.P, if t > 0.66 then K.White else shade(c.P, 0.25))
		end
	end)
	v:Group()
end

-- Hirschkäfer: glänzender Panzer, gewaltige Zangen, sechs Beine
function Pets.StagBeetle(v, c)
	v:Mirror(function() -- zwei Flügeldecken
		K.Ball(v, 0.72, 1.55, 1.0, 1.7, 1.7, 3.2, c.P, false, rot(-6, 5, 0))
		for index = 0, 4 do
			v:Put(0.12, 0.1, 0.42, 0.75 + (index % 2) * 0.2, 2.42 - math.abs(index - 1.5) * 0.09, 0.05 + index * 0.48, c.A, true, 0, 30)
		end
		v:Put(0.1, 0.12, 2.6, 0.08, 2.32, 1.0, c.A, true, -4)
	end)
	K.Ball(v, 0, 1.5, -0.95, 2.7, 1.5, 1.4, c.Dark)
	v:Put(1.9, 0.14, 0.9, 0, 2.23, -0.95, shade(c.P, 0.2))
	v:Two(0.5, 0.2, 0.5, 0.75, 2.1, -0.95, c.S, false, 0, 45)
	v:Group("Head", at(0, 1.4, -1.6))
	K.Ball(v, 0, 1.4, -1.95, 1.7, 1.0, 1.1, c.Dark)
	K.SideEyes(v, 0.86, 1.5, -2.05, 0.36, c.A)
	v:Mirror(function() -- Zangen wie ein Geweih
		K.Horn(v, { vec(0.5, 1.5, -2.3), vec(2.3, 1.7, -3.0), vec(2.1, 3.4, -4.6), vec(0.3, 4.4, -4.3) }, 11, 0.58, 0.24, c.P, c.Dark, c.A, true)
		v:Spike(at(1.5, 2.2, -3.4) * rot(-50, 50, 0), 0.8, 0.34, c.Dark, c.A, true)
		v:Spike(at(1.55, 2.9, -3.9) * rot(-40, 70, 0), 0.6, 0.28, c.Dark, c.A, true)
		K.Horn(v, { vec(0.3, 1.8, -2.3), vec(0.9, 2.8, -2.5), vec(1.3, 2.9, -3.0) }, 5, 0.12, 0.12, c.Dark, c.Dark, c.S)
	end)
	v:Group()
	for index, z in { -1.0, 0.1, 1.2 } do
		for _, side in { -1, 1 } do
			K.BugLeg(v, (if side < 0 then { "LegFL", "LegBL", "LegFL3" } else { "LegFR", "LegBR", "LegFR3" })[index], vec(side * 1.0, 1.1, z), vec(side * 2.1, 1.8, z + (index - 2) * 0.6), vec(side * 2.7, 0, z + (index - 2) * 1.1), 0.32, c.Dark, c.A)
		end
	end
end

-- Mooshirsch: hoch und schlank, Geweih wie blühende Äste, Moosdecke
function Pets.MossDeer(v, c)
	K.Tube(v, { vec(0, 3.3, -0.9), vec(0, 3.1, 0.3), vec(0, 3.3, 1.4) }, 6, function(t)
		return 1.35 - math.sin(t * math.pi) * 0.12
	end, function()
		return c.P
	end)
	K.Coat(v, 0, 3.4, 0.25, 1.5, 1.4, 2.9, 7, 9, 0.5, c.S, c.A, 20, function(_, y) -- Moos auf dem Rücken
		return y > 0.15
	end)
	for index = 0, 6 do
		local x, z = (noise(index, 2) - 0.5) * 1.0, -0.8 + index * 0.34
		v:Put(0.1, 0.4, 0.1, x, 4.25, z, c.S)
		v:Put(0.36, 0.12, 0.36, x, 4.48, z, if index % 2 == 0 then K.White else rgb(255, 215, 90), index % 2 == 1, 0, 45)
	end
	v:Two(0.1, 0.2, 0.2, 0.7, 3.0, 0.9, c.Light)
	v:Two(0.1, 0.2, 0.2, 0.7, 3.3, 1.2, c.Light)
	K.FourLegs(v, 0.45, 3.1, -0.8, 1.3, 0.62, 0.3, c.P, c.Dark, "hoof", K.Ink)
	K.Tube(v, { vec(0, 3.4, -1.0), vec(0, 4.3, -1.7), vec(0, 5.4, -1.8) }, 4, function(t)
		return 1.0 - t * 0.25
	end, function()
		return c.P
	end)
	K.Ruff(v, at(0, 4.3, -1.5) * rot(-20, 0, 0), 0.5, 0.52, 9, 0.9, c.S, c.A, 14)
	v:Group("Head", at(0, 5.3, -1.8))
	v:Put(0.95, 0.85, 1.0, 0, 5.7, -1.95, c.P)
	v:Put(0.7, 0.6, 0.6, 0, 5.55, -2.65, c.P)
	v:Put(0.55, 0.45, 0.5, 0, 5.45, -3.1, c.Light)
	v:Put(0.34, 0.22, 0.14, 0, 5.6, -3.38, K.Ink)
	K.SideEyes(v, 0.49, 5.8, -2.1, 0.34, c.A)
	v:Mirror(function()
		v:Feather(at(0.45, 5.9, -1.7) * rot(0, 20, -82), 0.95, 0.4, c.P, c.Light)
		local beam = { vec(0.3, 6.1, -1.8), vec(1.0, 6.7, -1.2), vec(1.9, 7.6, -1.1), vec(1.3, 9.2, -1.5) }
		K.Horn(v, beam, 11, 0.34, 0.16, rgb(125, 85, 50), rgb(105, 70, 42), rgb(160, 115, 70))
		for index = 1, 5 do
			local spot = Sculpt.Bezier(beam, index * 0.19)
			K.Horn(v, { spot, spot + vec(0.5, 0.3, -0.5), spot + vec(0.6, 1.0, -0.7) }, 4, 0.2, 0.12, rgb(125, 85, 50), rgb(105, 70, 42), rgb(160, 115, 70))
			for leaf = 0, 2 do
				v:Feather(CFrame.new(spot + vec(0.6, 0.95, -0.7)) * rot(leaf * 40 - 40, leaf * 90, 25), 0.55, 0.3, c.S, c.A, true)
			end
		end
		v:Put(0.34, 0.34, 0.34, 1.3, 9.3, -1.5, c.A, true, 30, 45)
	end)
	v:Group("Tail", at(0, 3.5, 1.7))
	v:Feather(at(0, 3.6, 1.7) * rot(125, 0, 0), 1.0, 0.5, c.P, K.White)
	v:Group()
end

-- Urwald-Treant: wandelnder Baum mit Gesicht im Stamm
function Pets.Treant(v, c)
	local bark, deep = rgb(118, 80, 48), rgb(78, 52, 34)
	for index = 0, 13 do -- Rinde aus Längsstreifen
		local a = index / 14 * 360
		local y = 3.2 + noise(index, 1) * 0.4
		v:Box(vec(0.62, 3.6 + noise(index, 2) * 0.6, 0.5), at(0, y, 0) * rot(0, a, 0) * at(0, 0, -1.05) * rot(3, 0, 0), if index % 3 == 0 then deep elseif index % 3 == 1 then bark else shade(bark, 0.12))
	end
	K.Ball(v, 0, 3.0, 0, 2.2, 4.2, 2.2, deep)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do -- Wurzelfüsse
		local side = info[2]
		v:Group(info[1], at(side * 0.7, 1.5, 0))
		K.Tube(v, { vec(side * 0.7, 1.6, 0), vec(side * 0.95, 0.4, 0) }, 3, function(t)
			return 1.0 + t * 0.2
		end, function(index)
			return if index % 2 == 0 then deep else bark
		end)
		for toe = -1, 2 do
			K.Horn(v, { vec(side * 0.95, 0.5, 0), vec(side * (1.1 + toe * 0.3), 0.3, -0.8), vec(side * (1.2 + toe * 0.45), 0.1, -1.5 + math.abs(toe) * 0.3) }, 4, 0.5, 0.2, bark, deep, shade(bark, 0.15))
		end
	end
	v:Group()
	-- Gesicht: leuchtende Astlöcher, Moosbart
	v.Keep = true
	v:Two(0.62, 0.72, 0.2, 0.52, 3.6, -1.28, K.Ink)
	v:Two(0.34, 0.42, 0.22, 0.52, 3.55, -1.34, c.A, true)
	v:Put(1.3, 0.5, 0.2, 0, 2.6, -1.28, K.Ink)
	for index = -2, 2 do
		v:Put(0.16, 0.26, 0.24, index * 0.26, 2.72 - index % 2 * 0.2, -1.32, K.Bone)
	end
	v.Keep = false
	v:Two(0.95, 0.32, 0.5, 0.55, 4.1, -1.3, bark, false, 0, 0, 16)
	v:Put(0.42, 0.9, 0.55, 0, 3.2, -1.45, bark)
	for index = -3, 3 do
		v:Feather(at(index * 0.25, 2.35, -1.35) * rot(178, 0, index * 5), 1.5 - math.abs(index) * 0.22, 0.34, c.P, c.S)
	end
	v:Group("ArmR", at(1.3, 4.0, 0)) -- Äste als Arme
	K.Horn(v, { vec(1.0, 4.2, 0), vec(2.6, 4.6, 0), vec(3.0, 3.2, -0.4), vec(2.9, 2.0, -1.0) }, 9, 0.8, 0.5, bark, deep, bark)
	for finger = -1, 1 do
		K.Horn(v, { vec(2.9, 2.1, -1.0), vec(2.9 + finger * 0.4, 1.5, -1.4), vec(2.8 + finger * 0.5, 1.0, -1.2) }, 3, 0.3, 0.16, bark, deep, deep)
	end
	K.Horn(v, { vec(2.3, 4.4, 0), vec(3.0, 5.2, 0.2), vec(3.6, 5.3, 0) }, 4, 0.34, 0.2, bark, deep, bark)
	K.Ball(v, 3.6, 5.6, 0, 1.4, 1.1, 1.3, c.P)
	v:MirrorGroup("ArmL")
	v:Group("Head", at(0, 5.0, 0)) -- Laubkrone
	for index = 0, 21 do
		local a = index * 2.4
		local r = 0.3 + index % 5 * 0.5
		local x, y, z = math.sin(a) * r, 7.1 - r * 0.5 + noise(index, 4) * 0.5, math.cos(a) * r
		K.Ball(v, x, y, z, 1.7, 1.25, 1.7, shade(c.P, (noise(index, 6) - 0.4) * 0.4), false, rot(0, index * 25, 0))
		if index % 3 == 0 then
			v:Box(vec(0.42, 0.42, 0.42), at(x * 1.45, y - 0.3, z * 1.45) * rot(20, 30, 0), rgb(255, 70, 70), true) -- Äpfel
		end
	end
	for _, side in { -1, 1 } do
		K.Horn(v, { vec(side * 0.5, 5.2, -0.4), vec(side * 1.6, 5.9, -0.9), vec(side * 1.5, 7.2, -1.6) }, 5, 0.36, 0.18, bark, deep, bark)
	end
	-- Vogelnest mit Ei
	v:Put(1.1, 0.4, 1.1, 0.7, 7.85, -0.6, rgb(170, 125, 70), false, 0, 30)
	v:Put(0.5, 0.6, 0.5, 0.7, 8.25, -0.6, rgb(140, 225, 255), true, 0, 45)
	v:Group()
end

-- Glatter Flügel des Gaia-Falters: dunkler Rand, darauf farbige Felder, Adern und leuchtende Augenflecken
local function smoothWing(v: Sculpt.Sculpt, c: K.Look)
	local function half(upper: boolean, frame: CFrame, from: number, to: number, long: number, count: number)
		for index = 0, count - 1 do
			local t = index / (count - 1)
			local reach = long * (if upper then 1 - t * 0.2 else 0.82 + math.sin(t * math.pi) * 0.22)
			local ray = frame * rot(0, 0, -(from + (to - from) * t))
			local wide = reach * 0.42
			local tone = if upper then c.P:Lerp(c.S, t * 0.7) else c.S:Lerp(c.P, t * 0.6)
			v:Round(vec(wide * 1.25, reach * 1.05, 0.12), ray * at(0, reach * 0.52, 0), c.Dark)
			v:Round(vec(wide * 0.98, reach * 0.86, 0.17), ray * at(0, reach * 0.48, 0), tone)
			v:Round(vec(wide * 0.6, reach * 0.42, 0.2), ray * at(0, reach * 0.3, 0), shade(tone, 0.28))
			v:Round(vec(0.09, reach * 0.95, 0.24), ray * at(wide * 0.45, reach * 0.48, 0), c.Dark)
			v:Round(vec(0.2, 0.2, 0.26), ray * at(0, reach * 0.96, 0), c.A, true) -- Perlen am Rand
		end
		local eye = frame * rot(0, 0, -(from + to) / 2) * at(0, long * 0.62, 0)
		local size = long / 5
		v:Round(vec(1.5 * size, 1.5 * size, 0.28), eye, c.Dark)
		v:Round(vec(1.15 * size, 1.15 * size, 0.34), eye, c.A, true)
		v:Round(vec(0.62 * size, 0.62 * size, 0.4), eye, K.White, true)
	end
	half(true, at(0.35, 4.3, 0.15) * rot(0, 14, 0), 24, 84, 5, 6)
	half(false, at(0.35, 3.5, 0.25) * rot(0, 14, 0), 98, 158, 3.5, 5)
	v:Round(vec(0.34, 1.7, 0.16), at(1.5, 0.1, 0.4) * rot(0, 14, 14), c.Dark) -- Schwänzchen
	v:Round(vec(0.4, 0.5, 0.22), at(1.7, -0.7, 0.4) * rot(0, 14, 14), c.A, true)
end

-- Gaia-Falter: Schmetterling mit Fensterflügeln
function Pets.GaiaButterfly(v, c)
	K.Tube(v, { vec(0, 2.2, 0.2), vec(0, 3.2, 0), vec(0, 4.6, -0.2) }, 7, function(t)
		return 0.45 + math.sin(t * math.pi) * 0.35
	end, function(index)
		return if index % 2 == 0 then c.Dark else c.A
	end)
	K.Ruff(v, at(0, 4.7, -0.2), 0.42, 0.4, 11, 0.7, c.S, K.White, 32)
	v:Group("Head", at(0, 4.7, -0.2))
	K.Ball(v, 0, 5.25, -0.35, 1.15, 1.0, 1.0, c.Dark)
	K.Eyes(v, at(0, 5.3, -0.86), 0.32, 0.4, c.A, "round")
	v:Mirror(function()
		K.Horn(v, { vec(0.2, 5.6, -0.4), vec(0.6, 6.8, -0.8), vec(1.5, 7.0, -0.9), vec(1.4, 6.4, -0.8) }, 8, 0.13, 0.13, c.Dark, c.Dark, c.A)
		v:Put(0.36, 0.36, 0.36, 1.4, 6.4, -0.8, c.S, true, 30, 45)
	end)
	K.BugLeg(v, "LegFR", vec(0.3, 3.4, -0.3), vec(0.7, 3.1, -0.9), vec(0.5, 2.4, -1.0), 0.13, c.Dark, c.A)
	K.BugLeg(v, "LegFL", vec(-0.3, 3.4, -0.3), vec(-0.7, 3.1, -0.9), vec(-0.5, 2.4, -1.0), 0.13, c.Dark, c.A)
	v:Group("WingR", at(0.3, 3.9, 0.1))
	local cell = 0.27
	if v.Smooth then
		smoothWing(v, c)
	else
		K.Pixels(v, at(0.35, 3.4, 0.15) * rot(0, 14, 0), 16, 17, cell, 0.13, function(x, y) -- oberer Flügel
			local dx, dy = x / 16, y / 17
			local edge = 0.32 + math.sin(dx * 1.9) * 0.66
			local low = 0.2 * (1 - dx) - 0.05 + math.max(0, dx - 0.7) * 0.8
			if dy > edge or dy < low then
				return nil
			end
			local spot = math.sqrt((dx - 0.62) ^ 2 + (dy - 0.6) ^ 2)
			if dy > edge - 0.1 or dy < low + 0.06 or x == 15 then
				return c.Dark
			elseif spot < 0.08 then
				return K.White, true
			elseif spot < 0.15 then
				return c.A, true
			elseif spot < 0.2 then
				return c.Dark
			elseif math.abs((dy + 0.1) / (dx + 0.12) * 4 % 1 - 0.5) < 0.09 then
				return c.Dark -- Adern
			end
			return if dy > 0.55 then c.P else c.P:Lerp(c.S, 1 - dy * 1.6)
		end)
		K.Pixels(v, at(0.35, 0.7, 0.25) * rot(0, 14, 0), 12, 12, cell, 0.13, function(x, y) -- unterer Flügel mit Schwänzchen
			local dx, dy = (x - 5) / 6, (y - 7) / 5.5
			local r = dx * dx + dy * dy
			if x >= 7 and x <= 8 and y < 4 then
				return if y < 1 then c.A else c.Dark, y < 1
			elseif r > 1 or (x < 2 and y < 6) then
				return nil
			elseif r > 0.72 then
				return c.Dark
			elseif r < 0.12 then
				return c.A, true
			end
			return if r < 0.3 then c.Dark else c.S:Lerp(c.P, r)
		end)
	end
	v:MirrorGroup("WingL")
	v:Group()
	K.Orbit(v, "Petals", 2.6, 3.4, 10, 0.08, rot(8, 0, -6), function(frame, index)
		v:Feather(frame * rot(60, index * 40, 20), 0.75, 0.42, if index % 2 == 0 then c.S else c.P, c.A, true)
	end)
end

return Pets
