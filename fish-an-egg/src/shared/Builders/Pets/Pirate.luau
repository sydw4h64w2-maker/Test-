--!strict
-- Pets aus dem Piraten-Ei, das es nur im Shop gibt (Config/Store.luau).
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local shade, rot, noise = Sculpt.Shade, Sculpt.Rot, Sculpt.Noise
local HAT, RED, WOOD = rgb(44, 36, 66), rgb(224, 46, 58), rgb(150, 88, 46)

local Pets: { [string]: K.Build } = {}

-- Dreispitz mit goldenem Rand und Totenkopf; frame sitzt mitten auf dem Kopf
local function hat(v: any, frame: CFrame, size: number, color: Color3, plume: Color3)
	v.Keep = true
	v:Round(vec(2.7, 0.42, 2.1) * size, frame, color)
	v:Round(vec(1.7, 1.35, 1.5) * size, frame * at(0, 0.34 * size, 0.08 * size), shade(color, 0.1))
	for side = -1, 1, 2 do -- hochgeklappte Krempe
		v:Round(vec(1.55, 1.1, 0.34) * size, frame * at(0.62 * side * size, 0.36 * size, -0.66 * size) * rot(-12, side * 22, side * -12), color)
		v:Round(vec(1.5, 0.17, 0.4) * size, frame * at(0.68 * side * size, 0.88 * size, -0.62 * size) * rot(0, side * 22, side * -16), K.Gold)
	end
	v:Round(vec(0.52, 0.46, 0.22) * size, frame * at(0, 0.5 * size, -0.94 * size), K.White) -- Totenkopf
	v:Round(vec(0.3, 0.22, 0.2) * size, frame * at(0, 0.27 * size, -0.94 * size), K.White)
	for side = -1, 1, 2 do
		v:Round(vec(0.13, 0.15, 0.1) * size, frame * at(0.11 * side * size, 0.5 * size, -1.04 * size), K.Ink)
	end
	v.Keep = false
	for index = 0, 2 do -- Feder
		v:Feather(frame * at((0.95 - index * 0.08) * size, 0.5 * size, 0.2 * size) * rot(24 + index * 12, 0, -28 - index * 14), 1.5 * size, 0.36 * size, plume, shade(plume, 0.4))
	end
end

-- Käpt'n Plapper: dicker Papagei mit Dreispitz, Augenklappe und Holzbein
function Pets.PirateParrot(v, c)
	K.Ball(v, 0, 2.0, 0.1, 2.3, 2.7, 2.2, c.P)
	K.Ball(v, 0, 1.85, -0.34, 1.75, 2.1, 1.6, c.S)
	K.Coat(v, 0, 1.9, -0.36, 1.8, 2.1, 1.6, 3, 10, 0.42, shade(c.S, -0.06), shade(c.S, 0.3), 24, function(x, y, z)
		return z < -0.2 and math.abs(x) < 0.8 and y < 0.5
	end)
	v:Box(vec(2.36, 0.3, 2.1), at(0, 1.2, 0), HAT) -- Gürtel
	v:Box(vec(0.6, 0.5, 0.3), at(0, 1.2, -1.12), K.Gold)
	v:Group("Head", at(0, 3, 0))
	K.Ball(v, 0, 3.4, -0.2, 1.9, 1.75, 1.8, c.P)
	v:Mirror(function() -- weisse Wangen
		K.Ball(v, 0.52, 3.3, -0.78, 0.8, 0.86, 0.55, K.White)
	end)
	v.Keep = true
	K.Tube(v, { vec(0, 3.5, -0.95), vec(0, 3.5, -1.95), vec(0, 2.62, -1.7) }, 6, function(t) -- krummer Schnabel
		return 0.74 - t * 0.5
	end, function(_, t)
		return if t > 0.7 then K.Ink else rgb(255, 158, 40)
	end)
	K.Ball(v, 0, 2.88, -1.08, 0.5, 0.32, 0.55, rgb(214, 110, 30))
	v:Box(vec(0.3, 0.12, 0.42), at(0, 3.0, -1.3), RED)
	-- ein grosses Auge, eine Klappe
	K.Ball(v, -0.52, 3.58, -0.96, 0.6, 0.66, 0.3, K.Ink)
	K.Ball(v, -0.52, 3.46, -1.08, 0.36, 0.24, 0.16, c.A, true)
	K.Ball(v, -0.44, 3.72, -1.08, 0.2, 0.2, 0.14, K.White, true)
	K.Ball(v, 0.52, 3.56, -0.98, 0.68, 0.66, 0.26, K.Ink)
	v:Box(vec(2.02, 0.12, 0.2), at(0, 3.86, -0.92) * rot(0, 0, 14), K.Ink)
	v.Keep = false
	hat(v, at(0, 4.18, -0.05) * rot(-6, 0, 5), 0.95, HAT, c.A)
	v:Group("Tail", at(0, 1.4, 1))
	for index = -2, 2 do -- lange bunte Schwanzfedern
		v:Feather(at(index * 0.2, 1.5, 0.9) * rot(118 - math.abs(index) * 5, index * 12, 0), 2.5 - math.abs(index) * 0.35, 0.42, ({ c.A, rgb(50, 120, 240), c.S, rgb(50, 120, 240), c.A })[index + 3], c.P)
	end
	K.FeatherWing(v, { vec(0.95, 2.5, 0.1), vec(1.9, 3.0, 0.2), vec(2.7, 2.5, 0.3) }, 172, 104, 1.6, { rgb(40, 110, 235), c.S, c.P }, c.A, false, 9)
	v:Group("LegL", at(-0.5, 0.8, 0))
	v:Rod(0.26, 0.7, at(-0.5, 0.5, 0), rgb(255, 158, 40))
	for toe = -1, 1 do
		v:Box(vec(0.22, 0.2, 0.75), at(-0.5, 0.12, -0.1) * rot(0, toe * 28, 0) * at(0, 0, -0.26), rgb(255, 158, 40))
	end
	v:Group("LegR", at(0.5, 0.8, 0)) -- Holzbein
	v:Rod(0.46, 0.3, at(0.5, 0.78, 0), K.Gold)
	v:Rod(0.32, 0.8, at(0.5, 0.42, 0), WOOD)
	v:Group()
end

-- Schnappkiste: lebende Schatztruhe mit Zähnen, Schlabberzunge und Goldschatz
function Pets.ChestMimic(v, c)
	-- Kasten aus dicken Bohlen
	for row = 0, 2 do
		for _, z in { -1.05, 1.05 } do
			v:Rod(0.62, 3.5, at(0, 0.75 + row * 0.5, z) * rot(0, 0, 90), if row % 2 == 0 then c.P else shade(c.P, 0.12))
		end
		v:Mirror(function()
			v:Rod(0.62, 2.0, at(1.5, 0.75 + row * 0.5, 0) * rot(90, 0, 0), if row % 2 == 0 then shade(c.P, -0.08) else c.P)
		end)
	end
	K.Ball(v, 0, 1.0, 0, 3.4, 1.2, 2.4, shade(c.P, -0.3))
	v:Mirror(function() -- Beschläge
		for _, z in { -1.16, 1.16 } do
			v:Rod(0.44, 1.7, at(1.42, 1.2, z), K.Gold)
			K.Ball(v, 1.42, 1.9, z, 0.56, 0.56, 0.56, shade(K.Gold, 0.2))
		end
	end)
	-- Schatz und Zunge
	for index = 0, 21 do
		local a, r = index * 2.4, 0.3 + (index % 5) * 0.24
		v:Rod(0.52, 0.13, at(math.cos(a) * r * 1.05, 2.05 + noise(index, 2) * 0.3, 0.25 + math.sin(a) * r * 0.6) * rot(noise(index, 1) * 60 - 30, 0, noise(index, 3) * 60 - 30), if index % 3 == 0 then rgb(255, 232, 120) else K.Gold)
	end
	K.Ball(v, -0.8, 2.3, 0.25, 0.55, 0.6, 0.55, c.A, true)
	K.Ball(v, 0.85, 2.28, 0.35, 0.5, 0.55, 0.5, RED, true)
	K.Tube(v, { vec(0.2, 2.0, -0.4), vec(0.25, 2.35, -1.7), vec(0.5, 1.7, -2.2), vec(0.6, 0.85, -2.0) }, 9, function(t)
		return 0.95 - t * 0.3
	end, function(index)
		return if index % 2 == 0 then rgb(255, 92, 140) else rgb(246, 78, 128)
	end)
	v.Keep = true
	for index = -3, 3 do
		v:Spike(at(index * 0.46, 1.95, -1.22), if index % 2 == 0 then 0.62 else 0.42, 0.34, K.Bone, K.White)
	end
	v:Mirror(function()
		for index = 0, 2 do
			v:Spike(at(1.55, 1.95, -0.7 + index * 0.6), 0.42, 0.3, K.Bone, K.White)
		end
	end)
	K.Ball(v, 0, 1.1, -1.42, 0.8, 0.85, 0.3, K.Gold) -- Schloss
	K.Ball(v, 0, 1.2, -1.56, 0.26, 0.26, 0.14, K.Ink)
	v:Box(vec(0.13, 0.36, 0.14), at(0, 1.0, -1.56), K.Ink)
	v.Keep = false
	-- aufgeklappter Deckel mit den Augen
	v:Group("Head", at(0, 2, 1.1))
	local lid = at(0, 2.15, 1.05) * rot(38, 0, 0)
	for index = 0, 6 do
		local a = index / 6 * math.pi
		v:Rod(0.68, 3.5, lid * at(0, math.sin(a) * 0.98 + 0.15, -1.05 - math.cos(a) * 1.05) * rot(0, 0, 90), if index % 2 == 0 then c.P else shade(c.P, 0.12))
	end
	K.Ball(v, 0, (lid * at(0, 0.35, -1.05)).Y, (lid * at(0, 0.35, -1.05)).Z, 3.3, 1.2, 2.0, rgb(110, 18, 44), false, rot(38, 0, 0))
	v:Mirror(function()
		K.Tube(v, { (lid * at(1.42, 0.1, -2.2)).Position, (lid * at(1.42, 1.95, -2.1)).Position, (lid * at(1.42, 1.95, 0)).Position, (lid * at(1.42, 0.1, 0.1)).Position }, 9, function()
			return 0.44
		end, function(index)
			return if index % 3 == 0 then shade(K.Gold, 0.2) else K.Gold
		end)
	end)
	v.Keep = true
	for index = -3, 3 do
		v:Spike(lid * at(index * 0.46, 0.1, -2.15) * rot(180, 0, 0), if index % 2 == 0 then 0.66 else 0.44, 0.34, K.Bone, K.White)
	end
	v.Keep = false
	K.Eyes(v, lid * at(0, 0.98, -2.0) * rot(-22, 0, 0), 0.68, 0.72, c.A, "angry", shade(c.P, -0.4))
	v:Group()
	for _, side in { -1, 1 } do -- Pfoten
		for _, z in { -0.85, 0.85 } do
			v:Group((if z < 0 then "LegF" else "LegB") .. (if side < 0 then "L" else "R"), at(1.15 * side, 0.6, z))
			K.Ball(v, 1.15 * side, 0.34, z - 0.1, 0.85, 0.7, 0.95, shade(c.P, -0.2))
			for toe = -1, 1 do
				K.Ball(v, 1.15 * side + toe * 0.24, 0.18, z - 0.56, 0.24, 0.24, 0.26, K.Bone)
			end
		end
	end
	v:Group()
end

-- Donnerbüchse: Bulldogge aus einer Schiffskanone auf Holzrädern, im Rohr glüht die Kugel
function Pets.CannonBeast(v, c)
	-- Lafette
	v:Mirror(function()
		K.Tube(v, { vec(0.72, 1.1, -1.4), vec(0.78, 1.3, 0.2), vec(0.6, 0.6, 2.4) }, 6, function()
			return 0.52
		end, function(index)
			return if index % 2 == 0 then WOOD else shade(WOOD, 0.12)
		end)
	end)
	v:Rod(0.3, 3.4, at(0, 0.95, -0.2) * rot(0, 0, 90), HAT)
	-- Rohr, wird nach vorn weiter
	local axis = at(0, 2.35, 0) * rot(98, 0, 0) -- +Y zeigt nach hinten
	for index = 0, 6 do
		local t = index / 6
		v:Rod(2.05 + math.abs(t - 0.6) * 0.5, 0.66, axis * at(0, -1.7 + index * 0.55, 0), if index % 2 == 0 then c.P else shade(c.P, 0.1))
	end
	for _, y in { -1.95, -0.6, 1.2 } do
		v:Rod(2.62, 0.32, axis * at(0, y, 0), K.Gold)
	end
	K.Ball(v, 0, 2.02, 2.0, 2.2, 2.1, 1.5, c.P)
	K.Ball(v, 0, 1.98, 2.9, 0.75, 0.75, 0.75, K.Gold)
	v:Group("Head", at(0, 2.4, -1.6))
	v:Rod(2.9, 0.75, axis * at(0, -2.4, 0), c.P)
	v:Rod(2.4, 0.2, axis * at(0, -2.78, 0), K.Ink)
	K.Ball(v, 0, 2.52, -2.62, 1.6, 1.6, 0.9, c.A, true) -- glühende Kugel im Maul
	K.Ball(v, 0, 2.62, -2.96, 0.9, 0.8, 0.4, rgb(255, 240, 160), true)
	v.Keep = true
	for index = -2, 2 do -- Zähne rund um die Mündung
		local a = index * 0.4
		v:Spike(at(math.sin(a) * 1.22, 2.72 + math.cos(a) * 1.18, -2.86) * rot(180, 0, math.deg(a)), if math.abs(index) == 2 then 0.85 else 0.5, 0.36, K.Bone, K.White)
		v:Spike(at(math.sin(a) * 1.22, 2.72 - math.cos(a) * 1.18, -2.78) * rot(0, 0, math.deg(a)), if math.abs(index) == 1 then 0.75 else 0.45, 0.36, K.Bone, K.White)
	end
	v.Keep = false
	K.Eyes(v, at(0, 4.15, -2.0) * rot(18, 0, 0), 0.7, 0.82, c.A, "angry", shade(c.P, -0.4))
	v:Mirror(function() -- Schlappohren aus Eisen
		K.Tube(v, { vec(0.9, 3.9, -1.2), vec(1.9, 4.5, -1.1), vec(2.0, 3.0, -1.4) }, 6, function(t)
			return 0.5 + math.sin(t * math.pi) * 0.4
		end, function()
			return shade(c.P, -0.18)
		end)
		K.Ball(v, 1.36, 2.1, -2.4, 0.5, 0.4, 0.3, c.S)
	end)
	hat(v, at(0, 4.72, -1.05) * rot(-10, 0, -8), 0.85, RED, K.White)
	v:Group("Tail", at(0, 3, 2)) -- Lunte als Schwanz
	K.Tube(v, { vec(0, 2.9, 2.0), vec(0, 4.4, 2.2), vec(0.4, 4.2, 3.2), vec(0.5, 4.9, 3.3) }, 8, function()
		return 0.27
	end, function(index)
		return if index % 2 == 0 then rgb(236, 214, 170) else rgb(180, 144, 100)
	end)
	K.Flame(v, 0.5, 4.8, 3.3, 0.75, rgb(255, 96, 30), rgb(255, 244, 150))
	for _, side in { -1, 1 } do -- Räder mit Speichen
		for _, z in { -0.95, 1.35 } do
			local radius = if z < 0 then 0.95 else 0.72
			local hub = at(1.42 * side, radius, z)
			v:Group((if z < 0 then "LegF" else "LegB") .. (if side < 0 then "L" else "R"), hub)
			for index = 0, 11 do
				local a = index / 12 * math.pi * 2
				v:Rod(0.34, radius * 0.58, hub * at(0, math.sin(a) * radius * 0.86, math.cos(a) * radius * 0.86) * CFrame.Angles(-a, 0, 0), if index % 2 == 0 then WOOD else shade(WOOD, 0.15))
			end
			for spoke = 0, 2 do
				v:Rod(0.2, radius * 1.6, hub * CFrame.Angles(spoke * math.pi / 3, 0, 0), shade(WOOD, -0.2))
			end
			K.Ball(v, hub.X + side * 0.08, hub.Y, hub.Z, 0.5, 0.52, 0.52, K.Gold)
		end
	end
	v:Group()
end

-- Geisterkapitän: schwebendes Skelett im zerrissenen Mantel, unten nur Nebel, mit Haken, Säbel und Laterne
function Pets.GhostCaptain(v, c)
	K.Tube(v, { vec(0, 2.6, 0), vec(0, 1.5, 0.3), vec(0.5, 0.7, 0.2), vec(-0.35, 0.15, 0.7) }, 9, function(t) -- Geisterschweif
		return 1.75 - t * 1.45
	end, function(_, t)
		return shade(c.A, 0.1):Lerp(c.P, 0.55 - t * 0.55)
	end, true)
	K.Ball(v, 0, 2.7, 0.05, 2.0, 1.7, 1.45, c.P)
	v.Keep = true
	for rib = 0, 2 do -- Rippen
		K.Tube(v, { vec(-0.62, 2.95 - rib * 0.32, -0.55), vec(-0.4, 2.85 - rib * 0.32, -1.05), vec(0.4, 2.85 - rib * 0.32, -1.05), vec(0.62, 2.95 - rib * 0.32, -0.55) }, 5, function()
			return 0.2
		end, function()
			return K.Bone
		end)
	end
	K.Ball(v, 0, 2.6, -0.62, 0.62, 0.62, 0.4, c.A, true) -- Herz aus Geisterlicht
	v.Keep = false
	v:Mirror(function() -- offener Mantel
		K.Tube(v, { vec(0.72, 3.4, -0.62), vec(0.98, 2.4, -0.86), vec(1.25, 1.2, -0.75) }, 6, function(t)
			return 0.52 + t * 0.12
		end, function()
			return c.S
		end)
		for index = 0, 3 do
			K.Ball(v, 0.72 + index * 0.13, 3.1 - index * 0.5, -0.94 - math.sin(index) * 0.05, 0.2, 0.2, 0.16, K.Gold)
		end
		K.Ball(v, 1.12, 3.32, 0, 0.95, 0.42, 1.05, K.Gold) -- Schulterstücke
		for index = -2, 2 do
			v:Box(vec(0.17, 0.42, 0.17), at(1.42, 3.05, index * 0.2) * rot(0, 0, 14), shade(K.Gold, 0.2))
		end
	end)
	for index = -3, 3 do -- zerfetzter Saum
		local a = index / 3 * 1.35
		v:Box(vec(0.6, 1.7 + noise(index, 4) * 0.8, 0.22), at(math.sin(a) * 1.1, 1.85, math.cos(a) * 0.92) * rot(0, math.deg(a), 0) * rot(-14, 0, 0), if index % 2 == 0 then c.S else shade(c.S, -0.2))
	end
	v:Group("Head", at(0, 3.6, 0))
	K.Ball(v, 0, 4.12, -0.1, 1.7, 1.5, 1.6, K.Bone)
	K.Ball(v, 0, 3.56, -0.5, 1.05, 0.72, 0.95, K.Bone)
	v.Keep = true
	v:Mirror(function() -- Augenhöhlen
		K.Ball(v, 0.4, 4.1, -0.78, 0.56, 0.62, 0.34, K.Ink)
		K.Ball(v, 0.4, 4.08, -0.92, 0.3, 0.32, 0.2, c.A, true)
	end)
	K.Ball(v, 0, 3.8, -0.94, 0.2, 0.26, 0.14, K.Ink)
	for index = -2, 2 do
		v:Box(vec(0.17, 0.3, 0.14), at(index * 0.18, 3.46, -0.95 + math.abs(index) * 0.05), K.White)
	end
	v:Box(vec(0.95, 0.09, 0.12), at(0, 3.46, -0.99), K.Ink)
	v.Keep = false
	for index = -2, 2 do -- Bart aus Geisterflammen
		v:Spike(at(index * 0.23, 3.3, -0.62 + math.abs(index) * 0.1) * rot(168, 0, index * 7), 1.15 - math.abs(index) * 0.22, 0.36, c.A, K.White, true)
	end
	hat(v, at(0, 4.78, 0) * rot(-6, 0, 6), 1.12, HAT, c.A)
	v:Group("ArmR", at(1.2, 3.1, 0)) -- Säbel
	K.Tube(v, { vec(1.15, 3.1, 0), vec(2.0, 2.7, -0.2), vec(2.0, 2.5, -1.1) }, 5, function()
		return 0.5
	end, function()
		return c.S
	end)
	K.Ball(v, 2.0, 2.52, -1.3, 0.42, 0.42, 0.42, K.Bone)
	K.Ball(v, 2.0, 2.78, -1.32, 0.8, 0.2, 0.62, K.Gold)
	v.Keep = true
	K.Tube(v, { vec(2.0, 2.8, -1.32), vec(2.0, 4.2, -1.5), vec(2.35, 5.3, -2.3) }, 8, function(t)
		return 0.42 - t * 0.28
	end, function(index)
		return if index % 2 == 0 then rgb(214, 244, 240) else c.A
	end, true)
	v.Keep = false
	v:Group("ArmL", at(-1.2, 3.1, 0)) -- Haken mit Laterne
	K.Tube(v, { vec(-1.15, 3.1, 0), vec(-2.0, 2.9, -0.2), vec(-2.0, 3.1, -1.0) }, 5, function()
		return 0.5
	end, function()
		return c.S
	end)
	v:Rod(0.52, 0.3, at(-2.0, 3.12, -1.12) * rot(90, 0, 0), K.Gold)
	K.Tube(v, { vec(-2.0, 3.14, -1.2), vec(-2.0, 3.2, -1.95), vec(-2.0, 2.5, -1.95), vec(-2.0, 2.55, -1.45) }, 6, function()
		return 0.17
	end, function()
		return rgb(210, 216, 230)
	end)
	v:Rod(0.72, 0.18, at(-2.0, 2.28, -1.75), K.Gold)
	K.Ball(v, -2.0, 1.88, -1.75, 0.62, 0.78, 0.62, c.A, true)
	v:Rod(0.72, 0.18, at(-2.0, 1.48, -1.75), K.Gold)
	v:Group()
	K.Orbit(v, "Souls", 2.2, 2.5, 4, 0.35, rot(10, 0, -8), function(frame, index)
		K.Ball(v, frame.X, frame.Y + index % 2 * 0.6, frame.Z, 0.5, 0.56, 0.5, c.A, true)
		v:Spike(at(frame.X, frame.Y + index % 2 * 0.6 + 0.12, frame.Z) * rot(30, 0, 0), 0.7, 0.36, c.A, K.White, true)
	end)
end

-- Fluchschiff: lebendes Geisterschiff, der Bug ist das Maul, hinter den Segeln glüht der Fluch
function Pets.CursedShip(v, c)
	-- Rumpf aus gebogenen Planken
	for row = 0, 5 do
		local t = row / 5
		local wide, low = 0.55 + math.sin(t * 1.5) * 0.92, 0.75 + t * 1.55
		v:Mirror(function()
			K.Tube(v, { vec(wide * 0.4, low + 0.2 + t * 0.3, -2.3 - t * 0.35), vec(wide * 1.5, low - 0.1, -0.9), vec(wide * 1.35, low - 0.1, 1.2), vec(wide * 0.8, low + 0.25 + t * 0.5, 2.4) }, 9, function()
				return 0.46
			end, function()
				return if row % 2 == 0 then c.P else shade(c.P, 0.14)
			end)
		end)
	end
	K.Ball(v, 0, 1.6, 0.1, 2.2, 1.9, 4.4, shade(c.P, -0.35))
	K.Ball(v, 0, 2.3, 0.2, 2.6, 0.5, 4.0, shade(WOOD, -0.1)) -- Deck
	v:Mirror(function() -- Goldreling und Kanonen
		K.Tube(v, { vec(0.55, 2.95, -2.5), vec(2.15, 2.4, -0.9), vec(2.0, 2.45, 1.2), vec(1.15, 3.25, 2.4) }, 9, function()
			return 0.24
		end, function()
			return K.Gold
		end)
		for index = 0, 2 do
			v:Rod(0.46, 0.7, at(1.75 - math.abs(index - 1) * 0.12, 1.75, -0.7 + index * 0.95) * rot(0, 0, 90), HAT)
			K.Ball(v, 2.08 - math.abs(index - 1) * 0.12, 1.75, -0.7 + index * 0.95, 0.22, 0.34, 0.34, c.A, true)
		end
	end)
	-- Heck mit leuchtenden Fenstern
	K.Ball(v, 0, 3.0, 2.0, 2.3, 1.5, 1.3, c.P)
	v:Box(vec(2.2, 0.26, 1.5), at(0, 3.7, 2.0), K.Gold)
	for index = -1, 1 do
		K.Ball(v, index * 0.6, 3.05, 2.62, 0.42, 0.55, 0.2, c.A, true)
	end
	-- Bug als Totenkopf mit aufgerissenem Maul
	v:Group("Head", at(0, 2, -2))
	K.Ball(v, 0, 2.72, -2.45, 2.0, 1.5, 1.6, K.Bone)
	K.Ball(v, 0, 1.55, -2.35, 1.35, 0.9, 1.1, c.A, true) -- grünes Feuer im Rachen
	v.Keep = true
	K.Tube(v, { vec(-0.95, 1.95, -2.0), vec(-0.95, 0.75, -3.0), vec(0.95, 0.75, -3.0), vec(0.95, 1.95, -2.0) }, 9, function()
		return 0.5
	end, function()
		return K.Bone
	end)
	v.Keep = true
	for index = -2, 2 do
		v:Spike(at(index * 0.34, 2.15, -3.0 + math.abs(index) * 0.12) * rot(180, 0, 0), if index % 2 == 0 then 0.62 else 0.42, 0.28, K.Bone, K.White)
		v:Spike(at(index * 0.34, 1.12, -2.86 + math.abs(index) * 0.12), 0.45, 0.26, K.Bone, K.White)
	end
	v:Mirror(function()
		K.Ball(v, 0.5, 2.85, -3.05, 0.68, 0.66, 0.45, K.Ink)
		K.Ball(v, 0.48, 2.82, -3.24, 0.36, 0.34, 0.2, c.A, true)
		v:Box(vec(0.8, 0.24, 0.3), at(0.5, 3.25, -3.05) * rot(0, 0, 18), shade(K.Bone, -0.12))
	end)
	v.Keep = false
	v.Keep = false
	K.Horn(v, { vec(0, 3.35, -2.4), vec(0, 3.7, -3.3), vec(0, 4.4, -4.0) }, 6, 0.36, 0.14, WOOD, shade(WOOD, 0.14), K.Gold)
	v:Group()
	-- Masten und zerrissene Segel
	for mast = 0, 1 do
		local z, tall = -0.7 + mast * 1.7, if mast == 0 then 5.9 else 5.2
		v:Rod(0.27, tall - 2.2, at(0, (tall + 2.2) / 2, z), WOOD)
		v:Rod(0.17, 3.3 - mast * 0.4, at(0, tall - 0.5, z - 0.15) * rot(0, 0, 90), WOOD)
		v.Keep = true
		for strip = -3, 3 do
			local long = (tall - 3.3) * (0.78 + noise(strip, mast) * 0.3)
			local bulge = -0.62 + math.abs(strip) * 0.1
			K.Tube(v, { vec(strip * 0.42, tall - 0.55, z - 0.2), vec(strip * 0.46, tall - 0.55 - long * 0.5, z + bulge * 1.5), vec(strip * 0.42, tall - 0.55 - long, z - 0.25) }, 5, function(t)
				return 0.46 - (if strip % 2 == 0 then t * 0.12 else t * 0.26)
			end, function(_, t)
				return if t > 0.8 then c.A else c.S:Lerp(c.A, t * 0.3)
			end)
		end
		v.Keep = false
		K.Ball(v, 0, tall + 0.1, z, 0.36, 0.36, 0.36, K.Gold)
	end
	v.Keep = true
	K.Ball(v, 0, 4.75, -1.62, 0.85, 0.78, 0.2, K.Ink) -- Totenkopf im Segel
	K.Ball(v, 0, 4.32, -1.62, 0.5, 0.38, 0.2, K.Ink)
	v:Mirror(function()
		K.Ball(v, 0.2, 4.75, -1.74, 0.22, 0.24, 0.12, c.A, true)
	end)
	v.Keep = false
	v:Group("Tail", at(0, 6, -0.7)) -- Flagge
	K.Tube(v, { vec(0, 5.75, 1.05), vec(0.1, 6.0, 1.7), vec(-0.2, 5.6, 2.2), vec(0.1, 5.9, 2.9) }, 6, function(t)
		return 0.6 - t * 0.25
	end, function()
		return HAT
	end)
	v:Group()
	for index = 0, 11 do -- Geisternebel als Welle
		local a = index / 12 * math.pi * 2
		K.Ball(v, math.cos(a) * 2.0, 0.42 + noise(index, 7) * 0.2, math.sin(a) * 2.7, 1.15, 0.65, 1.15, if index % 2 == 0 then c.A else shade(c.A, 0.4), true)
	end
	K.Orbit(v, "Lights", 3.2, 3.1, 5, 0.25, rot(8, 0, 10), function(frame, index)
		K.Ball(v, frame.X, frame.Y + index % 2 * 0.8, frame.Z, 0.42, 0.48, 0.42, c.A, true)
	end)
end

return Pets
