--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise

local Pets: { [string]: K.Build } = {}

-- Erdmännchen: steht Wache mit Tuch und Fernrohr
function Pets.Meerkat(v, c)
	K.Tube(v, { vec(0, 0.7, 0.3), vec(0, 2.2, 0.25), vec(0, 4.0, 0) }, 7, function(t)
		return 1.35 - t * 0.35
	end, function()
		return c.P
	end)
	v:Put(0.8, 2.6, 0.3, 0, 2.0, -0.42, c.S)
	for index = 0, 5 do -- Streifen auf dem Rücken
		v:Put(1.0 - index * 0.05, 0.16, 0.2, 0, 1.4 + index * 0.45, 0.82 - index * 0.09, c.Dark)
	end
	v:Two(0.6, 0.3, 1.3, 0.5, 0.15, -0.3, c.P)
	v:Two(0.5, 0.2, 0.3, 0.5, 0.12, -0.95, c.Dark)
	v:Group("Tail", at(0, 0.6, 0.8))
	K.Horn(v, { vec(0, 0.6, 0.8), vec(0.3, 0.2, 2.2), vec(1.2, 0.3, 3.0) }, 7, 0.38, 0.22, c.P, shade(c.P, -0.1), c.Dark)
	v:Group("ArmR", at(0.5, 3.4, -0.2))
	K.Tube(v, { vec(0.55, 3.4, -0.2), vec(1.0, 3.2, -1.0), vec(0.42, 4.2, -1.45) }, 4, function()
		return 0.36
	end, function(index)
		return if index == 4 then c.Dark else c.P
	end)
	v:MirrorGroup("ArmL")
	v:Group("Head", at(0, 4.0, 0))
	K.Ball(v, 0, 4.7, -0.1, 1.45, 1.25, 1.35, c.P)
	v:Put(0.7, 0.5, 0.6, 0, 4.45, -0.9, c.S)
	v:Put(0.3, 0.24, 0.2, 0, 4.6, -1.25, K.Ink)
	v:Two(0.55, 0.62, 0.12, 0.38, 4.85, -0.74, c.Dark)
	K.Eyes(v, at(0, 4.85, -0.82), 0.38, 0.32, c.A, "round")
	v:Two(0.22, 0.42, 0.36, 0.78, 4.8, 0.05, c.Dark)
	-- Turban mit Stein und Tuch
	v:Put(1.6, 0.4, 1.5, 0, 5.3, -0.05, c.A)
	v:Put(1.35, 0.4, 1.25, 0, 5.6, -0.05, shade(c.A, 0.2))
	v:Put(0.9, 0.3, 0.9, 0, 5.85, -0.05, c.A)
	v:Put(0.34, 0.34, 0.2, 0, 5.45, -0.85, rgb(60, 220, 230), true, 0, 0, 45)
	v:Put(1.7, 0.45, 1.5, 0, 3.95, 0, c.A)
	for index = 0, 4 do
		v:Put(0.55, 0.42, 0.14, 0.45 + index * 0.1, 3.7 - index * 0.36, 0.85 + index * 0.12, shade(c.A, index % 2 * 0.16), false, 20, 0, 12)
	end
	for index = 0, 2 do -- Fernrohr
		v:Put(0.34 + index * 0.12, 0.34 + index * 0.12, 0.6, 0.38, 4.85, -1.2 - index * 0.55, if index == 1 then rgb(120, 75, 45) else K.Gold)
	end
	v:Put(0.44, 0.44, 0.1, 0.38, 4.85, -2.64, rgb(130, 230, 255), true)
	v:Group()
end

-- Kamel: zwei Höcker, geschwungener Hals, Teppich und Gepäck
function Pets.Camel(v, c)
	K.Tube(v, { vec(0, 3.1, -1.3), vec(0, 2.9, 0.2), vec(0, 3.1, 1.6) }, 6, function(t)
		return 1.65 - math.abs(t - 0.45) * 0.4
	end, function()
		return c.P
	end)
	for index, z in { -0.75, 1.1 } do
		for layer = 0, 5 do
			local w = 1.35 * math.sqrt(1 - (layer / 6.3) ^ 2)
			v:Put(w, 0.27, w * 0.95, 0, 3.95 + layer * 0.24, z, shade(c.P, layer * 0.03))
		end
		K.Ruff(v, at(0, 5.3, z), 0.35, 0.35, 8, 0.6, c.Dark, c.P, 26 + index)
	end
	K.FourLegs(v, 0.55, 2.9, -1.15, 1.45, 0.72, 0.36, c.P, shade(c.P, -0.1), "stump", c.Dark)
	v:Two(0.62, 0.34, 0.62, 0.57, 1.45, -1.15, shade(c.P, -0.25))
	-- Teppich, Sattel, Körbe
	v:Put(1.85, 0.2, 1.15, 0, 3.95, 0.18, c.A)
	v:Mirror(function()
		v:Put(0.14, 1.6, 1.2, 0.95, 3.2, 0.18, c.A)
		v:Put(0.16, 0.2, 1.22, 0.97, 3.55, 0.18, K.Gold)
		v:Put(0.16, 0.36, 0.36, 0.98, 3.05, 0.18, rgb(255, 110, 70), true, 45)
		for index = -2, 2 do
			v:Spike(at(0.97, 2.42, 0.18 + index * 0.24) * rot(180, 0, 0), 0.42, 0.17, K.Gold, rgb(255, 110, 70))
		end
		K.Ball(v, 1.35, 3.1, 1.35, 0.85, 1.1, 0.95, rgb(165, 105, 60))
		v:Put(0.9, 0.14, 1.0, 1.35, 3.5, 1.35, rgb(110, 68, 40))
	end)
	v:Put(0.95, 0.5, 0.7, 0, 4.3, 0.18, rgb(200, 60, 70))
	v:Group("Head", at(0, 3.4, -1.5))
	K.Tube(v, { vec(0, 3.3, -1.4), vec(0, 1.9, -3.2), vec(0, 3.8, -3.6), vec(0, 5.6, -3.0) }, 8, function(t)
		return 1.05 - t * 0.35
	end, function()
		return c.P
	end)
	v:Path({ vec(0, 3.3, -1.4), vec(0, 1.9, -3.2), vec(0, 3.8, -3.6) }, 6, function(frame)
		v:Feather(CFrame.new(frame.Position) * rot(172, 0, 0), 1.1, 0.5, c.Dark, c.P)
	end)
	K.Ball(v, 0, 5.75, -3.2, 0.95, 0.95, 1.2, c.P)
	v:Put(0.75, 0.6, 0.8, 0, 5.55, -4.0, shade(c.P, 0.1))
	v:Put(0.82, 0.5, 0.5, 0, 5.4, -4.45, c.S)
	v:Two(0.12, 0.14, 0.1, 0.16, 5.6, -4.72, K.Ink)
	v:Put(0.6, 0.08, 0.3, 0, 5.28, -4.6, K.Ink)
	K.SideEyes(v, 0.5, 5.95, -3.55, 0.32, c.A, c.Dark)
	v:Two(0.24, 0.42, 0.2, 0.5, 6.25, -2.95, c.P, false, 0, 0, -30)
	K.Ruff(v, at(0, 6.3, -3.1), 0.25, 0.25, 7, 0.45, c.Dark, c.P, 40)
	v:Put(0.95, 0.12, 0.12, 0, 5.75, -3.75, c.A)
	v:Two(0.2, 0.42, 0.2, 0.52, 5.4, -3.7, rgb(255, 110, 70), true)
	v:Group("Tail", at(0, 3.4, 1.9))
	K.Horn(v, { vec(0, 3.4, 1.8), vec(0, 2.8, 2.4), vec(0.1, 2.0, 2.3) }, 5, 0.22, 0.18, c.P, c.P, c.Dark)
	v:Group()
end

-- Skorpion: Scheren vorn, Stachelschwanz über dem Kopf
function Pets.Scorpion(v, c)
	for index = 0, 6 do -- Panzerringe
		local t = index / 6
		local w = 1.5 + math.sin((t * 0.85 + 0.1) * math.pi) * 0.9
		v:Put(w, 0.8, 0.62, 0, 1.15, -1.2 + index * 0.48, if index % 2 == 0 then c.P else shade(c.P, -0.14))
		v:Put(w * 0.75, 0.3, 0.6, 0, 1.6, -1.2 + index * 0.48, shade(c.P, 0.12))
		v:Put(w * 0.3, 0.14, 0.3, 0, 1.78, -1.2 + index * 0.48, c.A, true, 0, 45)
		v:Two(0.24, 0.3, 0.5, w * 0.5, 1.2, -1.2 + index * 0.48, c.Dark, false, 0, 0, 30)
	end
	for index = 0, 3 do
		for _, side in { -1, 1 } do
			local z = -0.9 + index * 0.65
			local out = (index - 1.5) * 0.8
			K.BugLeg(v, `Leg{if (index + (if side < 0 then 0 else 1)) % 2 == 0 then "FL" else "FR"}{index}{if side < 0 then "a" else "b"}`, vec(side * 1.0, 1.0, z), vec(side * 2.1, 1.75, z + out * 0.5), vec(side * 2.9, 0, z + out), 0.26, c.Dark, c.P)
		end
	end
	v:Group("Head", at(0, 1.2, -1.4))
	v:Put(1.5, 0.7, 0.7, 0, 1.2, -1.65, c.Dark)
	K.Eyes(v, at(0, 1.4, -2.02), 0.35, 0.28, c.A, "angry", c.P)
	v:Two(0.3, 0.4, 0.3, 0.25, 0.85, -2.05, c.S)
	v:Group("ArmR", at(0.8, 1.2, -1.5))
	K.Tube(v, { vec(0.8, 1.2, -1.5), vec(2.3, 1.5, -1.6), vec(2.2, 1.6, -2.9) }, 5, function()
		return 0.5
	end, function(index)
		return if index % 2 == 0 then c.P else c.Dark
	end)
	K.Ball(v, 2.15, 1.7, -3.5, 1.15, 0.85, 1.5, c.P)
	for jaw = 0, 1 do
		local out = if jaw == 0 then 1 else -1
		K.Horn(v, { vec(2.15 + out * 0.35, 1.7, -4.0), vec(2.15 + out * 0.85, 1.7, -4.8), vec(2.15 + out * 0.15, 1.75, -5.5) }, 6, 0.44, 0.16, c.Dark, c.P, K.Bone)
	end
	v:Put(0.5, 0.12, 0.5, 2.15, 2.14, -3.5, c.A, true, 0, 45)
	v:MirrorGroup("ArmL")
	v:Group("Tail", at(0, 1.3, 1.8))
	local arc = { vec(0, 1.3, 1.7), vec(0, 2.0, 4.6), vec(0, 6.2, 3.6), vec(0, 5.6, 0.2) }
	v:Path(arc, 8, function(frame, t, index, length)
		local w = 0.95 - t * 0.3
		v:Box(vec(w, length * 0.92, w), frame, if index % 2 == 0 then c.P else shade(c.P, 0.1))
		v:Box(vec(w * 1.15, length * 0.3, w * 0.7), frame, c.Dark)
		v:Box(vec(w * 0.4, length * 0.5, 0.12), frame * at(0, 0, w * 0.52), c.A, true)
	end)
	K.Ball(v, 0, 5.3, 0.1, 1.0, 1.0, 1.1, c.Dark)
	K.Horn(v, { vec(0, 5.2, -0.3), vec(0, 5.1, -1.2), vec(0, 4.2, -1.5) }, 5, 0.5, 0.14, c.A, c.A, shade(c.A, 0.6), true)
	v:Put(0.2, 0.3, 0.2, 0, 3.8, -1.5, c.A, true)
	v:Group()
end

-- Sphinx: liegt auf einem Sockel, Pharaonentuch, angelegte Schwingen
function Pets.Sphinx(v, c)
	local stone, blue = rgb(222, 196, 140), c.S
	v:Put(2.8, 0.5, 5.4, 0, 0.25, 0, stone)
	v:Put(2.5, 0.16, 5.1, 0, 0.56, 0, shade(stone, 0.2))
	for index = 0, 8 do -- Hieroglyphen
		v:Two(0.08, 0.24, 0.22, 1.42, 0.27, -2.2 + index * 0.55, if index % 2 == 0 then blue else c.A, index % 2 == 1, if index % 3 == 0 then 45 else 0)
	end
	K.Ball(v, 0, 1.6, 0.7, 1.9, 1.9, 3.4, c.P)
	v:Mirror(function()
		K.Ball(v, 0.85, 1.3, 1.6, 0.9, 1.4, 1.5, shade(c.P, -0.06))
		v:Put(0.6, 0.45, 2.5, 0.75, 0.85, -1.4, c.P) -- lange Vorderpranken
		v:Put(0.66, 0.5, 0.5, 0.75, 0.87, -2.55, shade(c.P, 0.12))
		v:Put(0.68, 0.2, 0.3, 0.75, 1.0, -1.9, K.Gold)
		for toe = -1, 1 do
			v:Put(0.16, 0.2, 0.16, 0.75 + toe * 0.2, 0.75, -2.84, K.Bone)
		end
	end)
	K.Tube(v, { vec(0, 1.8, -0.4), vec(0, 3.2, -0.9) }, 4, function(t)
		return 1.7 - t * 0.4
	end, function()
		return c.P
	end)
	for row = 0, 3 do -- breiter Halskragen
		K.Ruff(v, at(0, 3.3 - row * 0.28, -0.85 + row * 0.06), 0.55 + row * 0.17, 0.5 + row * 0.15, 14, 0.42, if row % 2 == 0 then blue else K.Gold, if row == 3 then c.A else shade(K.Gold, 0.3), 24, row == 3)
	end
	v:Group("Head", at(0, 3.4, -0.9))
	K.Ball(v, 0, 4.2, -1.0, 1.3, 1.5, 1.3, rgb(225, 165, 110))
	K.Eyes(v, at(0, 4.3, -1.66), 0.3, 0.3, c.A, "calm", blue)
	v:Two(0.3, 0.08, 0.1, 0.62, 4.28, -1.6, K.Ink)
	v:Put(0.2, 0.4, 0.25, 0, 4.1, -1.7, rgb(205, 145, 95))
	v:Put(0.42, 0.1, 0.1, 0, 3.78, -1.68, rgb(150, 70, 60))
	for index = 0, 3 do
		v:Put(0.3 - index * 0.03, 0.26, 0.3, 0, 3.4 - index * 0.24, -1.7 - index * 0.03, if index % 2 == 0 then blue else K.Gold) -- Kinnbart
	end
	v:Put(1.6, 0.6, 1.5, 0, 4.95, -0.85, K.Gold)
	for row = 0, 9 do -- gestreiftes Tuch
		local out = 0.8 + math.sin(math.min(1, row / 6) * 1.57) * 0.55
		v:Two(0.6, 0.26, 1.0 - row * 0.03, out, 4.95 - row * 0.25, -0.75, if row % 2 == 0 then blue else K.Gold)
	end
	K.Horn(v, { vec(0, 5.1, -1.6), vec(0, 5.6, -2.1), vec(0, 5.9, -1.5), vec(0, 6.2, -1.9) }, 5, 0.32, 0.26, K.Gold, K.Gold, c.A, true) -- Kobra
	v:Group("WingR", at(0.9, 2.4, 0.2)) -- angelegte Schwinge
	for layer = 0, 2 do
		for index = 0, 6 do
			v:Feather(at(1.0 + layer * 0.12, 2.6 + index * 0.17, 0.1 + index * 0.1) * rot(70 - index * 9, 0, -10) * rot(0, 90, 0), 3.4 - layer * 0.95 - index * 0.1, 0.5, ({ blue, c.P, K.Gold })[layer + 1], if layer == 0 then c.A else shade(c.P, 0.3), layer == 0)
		end
	end
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 1.4, 2.4))
	K.Horn(v, { vec(0, 1.4, 2.3), vec(0.2, 0.9, 3.8), vec(1.8, 1.0, 3.6), vec(1.9, 2.4, 3.2) }, 9, 0.32, 0.28, c.P, c.P, blue)
	K.Ball(v, 1.9, 2.6, 3.2, 0.6, 0.9, 0.6, blue)
	v:Group()
end

-- Schakalkrieger: Totengott mit Lendenschurz, Goldkragen und Sichelstab
function Pets.JackalGuardian(v, c)
	local skin, blue = c.P, rgb(40, 95, 190)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		K.Leg(v, info[1], vec(info[2] * 0.55, 2.7, 0), vec(info[2] * 0.7, 0, 0.1), 0.35, 0.85, 0.5, skin, skin, "paw", c.S)
		v:Group(info[1] .. "b", at(info[2] * 0.6, 2.7, 0))
		v:Put(0.72, 0.42, 0.72, info[2] * 0.7, 0.75, 0.18, c.S)
		v:Put(0.75, 0.12, 0.75, info[2] * 0.7, 0.75, 0.18, c.A, true)
	end
	v:Group()
	v:Put(1.8, 0.45, 1.2, 0, 2.95, 0, c.S) -- Gürtel und Schurz
	for index = -3, 3 do
		v:Put(0.34, 1.35 - math.abs(index) * 0.06, 0.16, index * 0.3, 2.1, -0.62 + math.abs(index) * 0.05, if index % 2 == 0 then K.White else c.S, false, 7)
		v:Put(0.34, 1.2, 0.16, index * 0.3, 2.2, 0.62, if index % 2 == 0 then K.White else c.S, false, -7)
	end
	v:Put(0.5, 1.7, 0.18, 0, 1.95, -0.78, blue, false, 7)
	v:Put(0.3, 0.3, 0.2, 0, 1.4, -0.9, c.A, true, 7, 0, 45)
	K.Tube(v, { vec(0, 3.1, 0), vec(0, 3.9, 0), vec(0, 5.0, 0) }, 4, function(t)
		return 1.25 + t * 0.75
	end, function()
		return skin
	end)
	v:Two(0.75, 0.6, 0.3, 0.42, 4.65, -0.72, shade(skin, 0.1))
	for index = 0, 2 do
		v:Two(0.3, 0.2, 0.2, 0.2, 3.5 + index * 0.27, -0.6, shade(skin, 0.1))
	end
	for row = 0, 2 do
		K.Ruff(v, at(0, 5.55 - row * 0.22, 0), 0.6 + row * 0.24, 0.55 + row * 0.18, 16, 0.4, if row == 1 then blue else c.S, if row == 2 then c.A else shade(c.S, 0.3), 30, row == 2)
	end
	v:Group("Head", at(0, 5.5, -0.1))
	K.Ball(v, 0, 6.35, -0.2, 1.15, 1.25, 1.25, skin)
	for index = 0, 4 do -- lange schmale Schnauze
		v:Put(0.66 - index * 0.08, 0.5 - index * 0.04, 0.38, 0, 6.2 - index * 0.05, -0.95 - index * 0.32, if index == 4 then K.Ink else shade(skin, index * 0.03))
	end
	v:Put(0.44, 0.12, 1.3, 0, 5.88, -1.3, c.S)
	K.Eyes(v, at(0, 6.55, -0.84), 0.36, 0.28, c.A, "angry", c.S)
	v:Mirror(function()
		for index = 0, 6 do -- hohe Ohren
			v:Put(0.46 - index * 0.055, 0.36, 0.3, 0.42 + index * 0.05, 7.0 + index * 0.33, 0, if index == 6 then c.S else skin)
			if index < 5 then
				v:Put(0.24 - index * 0.03, 0.34, 0.1, 0.42 + index * 0.05, 7.0 + index * 0.33, -0.17, c.S)
			end
		end
		for index = 0, 5 do -- Kopfschmuck fällt auf die Schultern
			v:Put(0.42, 0.34, 0.8, 0.68 + index * 0.035, 6.5 - index * 0.32, 0.12, if index % 2 == 0 then blue else c.S)
		end
	end)
	v:Put(1.2, 0.3, 1.1, 0, 6.95, -0.1, c.S)
	v:Group("ArmR", at(1.1, 5.1, 0))
	K.Ball(v, 1.35, 5.05, 0, 1.0, 1.0, 1.0, c.S)
	K.Tube(v, { vec(1.35, 4.9, 0), vec(1.9, 4.0, 0), vec(1.75, 3.4, -1.0) }, 5, function(t)
		return 0.65 - t * 0.12
	end, function(index)
		return if index == 4 then c.S else skin
	end)
	K.Ball(v, 1.75, 3.4, -1.15, 0.6, 0.6, 0.6, skin)
	K.Horn(v, { vec(1.75, 0, -1.15), vec(1.75, 4.5, -1.15), vec(1.75, 8.0, -1.15) }, 14, 0.24, 0.24, c.S, blue, c.S) -- Stab
	K.Horn(v, { vec(1.75, 7.6, -1.15), vec(3.4, 9.4, -1.15), vec(4.2, 7.2, -1.15), vec(3.0, 6.4, -1.15) }, 10, 0.5, 0.16, c.S, shade(c.S, 0.2), c.A, true) -- Sichelklinge
	v:Put(0.6, 0.6, 0.6, 1.75, 7.8, -1.15, c.A, true, 45, 0, 45)
	v:Group("ArmL", at(-1.1, 5.1, 0))
	K.Ball(v, -1.35, 5.05, 0, 1.0, 1.0, 1.0, c.S)
	K.Tube(v, { vec(-1.35, 4.9, 0), vec(-2.0, 3.8, 0), vec(-1.9, 3.0, -0.7) }, 5, function(t)
		return 0.65 - t * 0.12
	end, function(index)
		return if index == 4 then c.S else skin
	end)
	for index = 0, 7 do -- Ankh in der Hand
		local a = index / 8 * math.pi * 2
		v:Put(0.24, 0.24, 0.2, -1.9 + math.sin(a) * 0.38, 2.7 + math.cos(a) * 0.42, -1.0, c.A, true)
	end
	v:Put(0.24, 1.0, 0.2, -1.9, 1.8, -1.0, c.A, true)
	v:Put(0.9, 0.22, 0.2, -1.9, 2.15, -1.0, c.A, true)
	v:Group("Tail", at(0, 3.0, 0.6))
	K.Horn(v, { vec(0, 3.0, 0.6), vec(0, 2.6, 2.0), vec(0.6, 1.2, 2.2) }, 6, 0.4, 0.3, skin, skin, c.S)
	v:Group()
	K.Orbit(v, "Scarabs", 0.5, 3.0, 6, 0.08, CFrame.identity, function(frame)
		v:Box(vec(0.5, 0.2, 0.66), frame, blue)
		v:Box(vec(0.34, 0.26, 0.4), frame, c.A, true)
	end)
end

-- Sonnen-Phönix: Schwingen waagrecht ausgebreitet, ganz aus Flammenfedern, Schweif als Feuerspirale
function Pets.SunPhoenix(v, c)
	local hot, white = c.A, rgb(255, 250, 215)
	K.Ball(v, 0, 3.6, 0, 1.7, 2.3, 1.8, c.P)
	K.Coat(v, 0, 3.6, 0, 1.7, 2.3, 1.8, 5, 11, 0.6, c.P, c.S, 18)
	for row = 0, 4 do -- glühende Brust
		for column = 0, 2 - row % 2 do
			v:Feather(at((column - (2 - row % 2) / 2) * 0.46, 4.4 - row * 0.36, -0.86) * rot(168, 0, 0), 0.7, 0.42, c.S, white, row > 2)
		end
	end
	v:Mirror(function()
		K.Tube(v, { vec(0.42, 2.7, 0.1), vec(0.45, 1.9, 0.4) }, 2, function()
			return 0.55
		end, function()
			return c.P
		end)
	end)
	K.Leg(v, "LegFL", vec(-0.45, 2.1, 0.35), vec(-0.45, 0, 0), 0.25, 0.3, 0.24, hot, hot, "bird", K.Ink)
	K.Leg(v, "LegFR", vec(0.45, 2.1, 0.35), vec(0.45, 0, 0), 0.25, 0.3, 0.24, hot, hot, "bird", K.Ink)
	v:Group("Head", at(0, 4.6, -0.3))
	K.Tube(v, { vec(0, 4.5, -0.2), vec(0, 5.3, -0.7), vec(0, 6.0, -0.5) }, 4, function(t)
		return 1.0 - t * 0.2
	end, function()
		return c.P
	end)
	K.Ball(v, 0, 6.3, -0.65, 1.15, 1.05, 1.25, c.P)
	K.Horn(v, { vec(0, 6.25, -1.2), vec(0, 6.3, -1.9), vec(0, 5.8, -2.1) }, 4, 0.5, 0.2, hot, hot, K.Ink)
	K.SideEyes(v, 0.56, 6.45, -1.0, 0.34, white, hot)
	for index = -3, 3 do -- Sonnenkrone
		v:Feather(at(0, 6.6, -0.5) * rot(26, 0, index * 24), 2.2 - math.abs(index) * 0.25, 0.4, if index % 2 == 0 then hot else c.S, white, true)
	end
	v:Group("WingR", at(0.8, 4.4, 0))
	local arm = { vec(0.7, 4.5, 0), vec(2.2, 5.6, 0.2), vec(4.4, 4.9, 0.1), vec(5.6, 5.8, -0.2) }
	for index = 0, 15 do -- hängende Flammenfedern
		local t = index / 15
		local spot = Sculpt.Bezier(arm, t)
		local long = 1.6 + math.sin(t * math.pi * 0.8 + 0.3) * 1.9
		v:Feather(CFrame.new(spot + vec(0, 0, 0.2)) * rot(0, 0, -(178 - t * 72)), long, 0.55, if index % 2 == 0 then hot else shade(hot, -0.16), c.S, true)
		v:Feather(CFrame.new(spot) * rot(0, 0, -(176 - t * 70)), long * 0.62, 0.5, if index % 2 == 0 then c.P else shade(c.P, 0.18), c.S)
		v:Feather(CFrame.new(spot + vec(0, 0, -0.16)) * rot(0, 0, -(174 - t * 66)), long * 0.34, 0.44, c.S, white)
	end
	K.Tube(v, arm, 9, function(t)
		return 0.62 - t * 0.28
	end, function()
		return c.P
	end)
	for index = 1, 4 do
		local spot = Sculpt.Bezier(arm, index * 0.22)
		K.Flame(v, spot.X, spot.Y + 0.2, spot.Z, 0.75, hot, white)
	end
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 2.9, 0.8))
	for strand = 0, 2 do -- drei Feuerbänder, die sich eindrehen
		local s = strand - 1
		local ribbon = { vec(0, 3.0, 0.7), vec(s * 0.8, 2.4, 3.0), vec(s * 3.4, 0.9, 4.2), vec(s * 3.6 + 0.3, 3.6, 5.6), vec(s * 1.6, 3.0, 4.4) }
		v:Path(ribbon, 12, function(frame, t, index, length)
			v:Box(vec(0.6 - t * 0.2, length * 1.2, 0.18), frame, c.P:Lerp(hot, t), t > 0.5)
			if index % 2 == 0 then
				v:Feather(frame * rot(0, 0, 42), 0.8, 0.3, hot, c.S, true)
				v:Feather(frame * rot(0, 0, -42), 0.8, 0.3, hot, c.S, true)
			end
		end)
	end
	v:Group()
	K.Orbit(v, "Suns", 4.2, 3.8, 3, 0.09, rot(-16, 0, 12), function(frame)
		for _, turn in { 0, 45 } do
			v:Box(vec(0.6, 0.6, 0.6), frame * rot(turn, turn, 0), white, true)
		end
		for ray = 0, 5 do
			v:Box(vec(0.14, 0.4, 0.14), frame * rot(0, 0, ray * 60) * at(0, 0.66, 0), hot, true)
		end
	end)
	for index = 0, 5 do
		v:Put(0.3, 0.3, 0.3, (noise(index, 1) - 0.5) * 7, 1.5 + noise(index, 2) * 5, 1 + noise(index, 3), c.S, true, 45, 45)
	end
end

return Pets
