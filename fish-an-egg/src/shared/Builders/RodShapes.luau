--!strict
-- Die Form jeder Angel, eine Funktion je Id. Griffpunkt ist der Ursprung, die Rute zeigt nach +Y,
-- vorn ist -Z (gehalten zeigt das nach unten: dort hängen Rolle, Schnur und Köder).
-- Jede Funktion gibt die Spitze zurück, an der die Schnur beginnt.
local Config = require(script.Parent.Parent.Config)
local K = require(script.Parent.PetParts)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
type Rod = typeof(Config.Rods[1])
export type Shape = (v: S, rod: Rod) -> Vector3

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, bezier = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Bezier
local STRING, STEEL, INK = rgb(250, 250, 255), rgb(150, 160, 178), rgb(28, 26, 36)

local Shapes: { [string]: Shape } = {}

------------------------------------------------------------------- Bausteine

-- Scheibe in der XY-Ebene von frame
local function disc(v: S, frame: CFrame, radius: number, thick: number, color: Color3, neon: boolean?)
	for turn = 0, 3 do
		v:Box(vec(radius * 2, radius * 0.84, thick + turn * 0.004), frame * rot(0, 0, turn * 45), color, neon)
	end
end

-- Reifen in der XY-Ebene von frame
local function hoop(v: S, frame: CFrame, radius: number, count: number, thick: number, depth: number, color: Color3, neon: boolean?, second: Color3?)
	local length = 2 * math.pi * radius / count * 1.12
	for index = 0, count - 1 do
		v:Box(vec(length, thick, depth), frame * rot(0, 0, index * 360 / count) * at(0, radius, 0), if second and index % 2 == 1 then second else color, neon)
	end
end

-- Runder Stab: zwei verdrehte Quader je Stück
local function pole(v: S, points: { Vector3 }, count: number, width: (t: number) -> number, color: (index: number, t: number) -> Color3, neon: boolean?)
	v:Path(points, count, function(frame, t, index, length)
		local w, tone = width(t), color(index, t)
		v:Box(vec(w, length * 1.06, w), frame, tone, neon)
		v:Box(vec(w * 0.94, length * 1.05, w * 0.94), frame * rot(0, 45, 0), if neon then tone else shade(tone, 0.07), neon)
	end)
end

-- Schnur durch mehrere Punkte
local function cord(v: S, points: { Vector3 }, thick: number, color: Color3, neon: boolean?)
	for index = 1, #points - 1 do
		local from, to = points[index], points[index + 1]
		v:Box(vec(thick, (to - from).Magnitude + thick, thick), Sculpt.Along((from + to) / 2, to - from), color, neon)
	end
end

-- Schnur und Köder hängen von der Spitze schräg nach vorn; build bekommt den Rahmen des Köders (+Y zur Spitze)
local function lure(v: S, tip: Vector3, length: number, color: Color3, neon: boolean, build: (CFrame) -> ())
	local down = vec(0, -0.62, -0.78)
	cord(v, { tip, tip + down * length }, 0.05, color, neon)
	build(Sculpt.Along(tip + down * length, -down))
end

local function hook(v: S, frame: CFrame, size: number, color: Color3)
	local points = { vec(0, 0, 0), vec(0, -size * 1.3, 0), vec(size * 0.95, -size * 1.5, 0), vec(size * 0.85, -size * 0.45, 0) }
	v:Path(points, 6, function(piece, _, _, length)
		v:Box(vec(size * 0.17, length * 1.25, size * 0.17), frame * piece, color)
	end)
	v:Spike(frame * at(size * 0.8, -size * 0.65, 0), size * 0.35, size * 0.2, color, STRING)
end

-- Führungsöse vor der Rute
local function eyelet(v: S, spot: Vector3, size: number, color: Color3, neon: boolean?): Vector3
	local center = spot - vec(0, 0, size * 1.1)
	hoop(v, at(center.X, center.Y, center.Z) * rot(90, 0, 0), size * 0.5, 8, size * 0.2, size * 0.24, color, neon)
	v:Box(vec(size * 0.24, size * 0.24, size * 0.7), CFrame.new(spot - vec(0, 0, size * 0.3)), color, neon)
	return center
end

-- Gruppe, die sich um die Achse `axis` von frame dreht ("X" oder "Z")
local function spinner(v: S, name: string, frame: CFrame, axis: string, spin: number): CFrame
	v:Group("Orbit" .. name, frame * (if axis == "X" then rot(0, 0, 90) else rot(90, 0, 0)), spin)
	return if axis == "X" then frame * rot(0, 90, 0) else frame
end

------------------------------------------------------------------- Angeln

-- Selbst geschnitzter Ast: krumm, mit Zweigen, Pilz und Baumscheibe als Rolle
function Shapes.Wood(v, rod)
	local bark, wood, leaf = rod.Handle, rod.Shaft, rgb(105, 185, 70)
	local spine = { vec(0, -1.3, 0), vec(0.05, 1.2, 0.1), vec(0.75, 3.8, 0.1), vec(-0.95, 6.0, 0.2), vec(0.1, 8.1, -0.5) }
	pole(v, spine, 15, function(t)
		return 0.46 - t * 0.25
	end, function(index)
		return if index % 3 == 0 then bark elseif index % 3 == 1 then wood else shade(wood, -0.14)
	end)
	for index = 0, 7 do -- Seil um den Griff
		v:Box(vec(0.56, 0.13, 0.56), at(0, -0.75 + index * 0.17, 0) * rot(0, index * 24, 6), if index % 2 == 0 then rgb(222, 190, 135) else rgb(190, 155, 100))
	end
	v:Put(0.62, 0.34, 0.62, 0, -1.3, 0, bark, false, 0, 20)
	v:Put(0.5, 0.36, 0.5, 0.02, -1.42, 0, shade(wood, 0.2), false, 0, 20)
	for index, t in { 0.4, 0.55, 0.7, 0.84 } do -- Zweige mit Blättern
		local spot = bezier(spine, t)
		local side = if index % 2 == 0 then 1 else -1
		local tip = spot + vec(side * (0.85 - index * 0.08), 0.75, 0.1)
		K.Horn(v, { spot, spot + vec(side * 0.5, 0.2, 0), tip }, 3, 0.17, 0.1, bark, wood, wood)
		for blade = -1, 1 do
			v:Feather(CFrame.new(tip) * rot(blade * 24, 0, side * -30 + blade * 38), 0.62, 0.3, leaf, shade(leaf, 0.3))
		end
	end
	local knot = bezier(spine, 0.5)
	v:Put(0.44, 0.4, 0.42, knot.X, knot.Y, knot.Z, bark, false, 20, 30, 12)
	v:Put(0.16, 0.4, 0.16, 0.34, 1.75, 0.12, K.Bone, false, 0, 0, -30) -- Pilz
	K.Dome(v, at(0.44, 1.9, 0.12) * rot(0, 0, -30), 0.32, 0.26, rgb(225, 60, 60))
	-- Baumscheibe
	local reel = at(0, 0.85, -0.72) * rot(0, 90, 0)
	v:Put(0.2, 0.24, 0.6, 0, 0.85, -0.3, bark)
	disc(v, reel, 0.5, 0.42, bark)
	disc(v, reel, 0.42, 0.5, rgb(225, 180, 120))
	disc(v, reel, 0.29, 0.53, rgb(190, 140, 85))
	disc(v, reel, 0.18, 0.56, rgb(225, 180, 120))
	for index = 0, 2 do
		v:Put(0.16, 0.9 - index * 0.03, 0.9 - index * 0.03, (index - 1) * 0.09, 0.85, -0.72, STRING, false, 45)
	end
	v:Put(0.4, 0.13, 0.13, 0.42, 0.85, -0.72, bark)
	K.Horn(v, { vec(0.6, 0.85, -0.72), vec(0.66, 0.55, -0.9), vec(0.9, 0.42, -0.95) }, 3, 0.15, 0.13, wood, bark, wood)
	-- Astgabel als Spitze, einfacher Schwimmer
	local top = bezier(spine, 1)
	K.Horn(v, { top, top + vec(0.25, 0.3, 0), top + vec(0.35, 0.7, -0.05) }, 3, 0.19, 0.1, wood, bark, bark)
	K.Horn(v, { top, top + vec(-0.2, 0.25, -0.1), top + vec(-0.15, 0.6, -0.3) }, 3, 0.19, 0.1, wood, bark, bark)
	local tip = top + vec(0.02, 0.28, -0.12)
	cord(v, { vec(0, 1.1, -0.9), bezier(spine, 0.45) - vec(0, 0, 0.3), bezier(spine, 0.75) - vec(0, 0, 0.2), tip }, 0.045, STRING)
	lure(v, tip, 1.1, STRING, false, function(frame)
		v:Box(vec(0.42, 0.26, 0.42), frame * at(0, 0.02, 0), rgb(235, 60, 55))
		v:Box(vec(0.5, 0.14, 0.5), frame * at(0, -0.12, 0), STRING)
		v:Box(vec(0.4, 0.22, 0.4), frame * at(0, -0.28, 0), STRING)
		cord(v, { (frame * at(0, -0.35, 0)).Position, (frame * at(0, -0.7, 0)).Position }, 0.045, STRING)
		hook(v, frame * at(0, -0.65, 0), 0.34, STEEL)
	end)
	return tip
end

-- Bambusrohr ohne Rolle: Schnur um zwei Pflöcke, Koi-Fahne und Papierlaterne
function Shapes.Bamboo(v, rod)
	local green, red = rod.Shaft, rgb(225, 55, 65)
	for index = 0, 8 do
		local w = 0.44 - index * 0.032
		local y = -1.3 + index * 1.05
		local z = -math.max(0, index - 4) ^ 2 * 0.035
		pole(v, { vec(0, y, z), vec(0, y + 1.05, -math.max(0, index - 3) ^ 2 * 0.035) }, 1, function()
			return w
		end, function()
			return if index % 2 == 0 then green else shade(green, -0.1)
		end)
		v:Put(w + 0.13, 0.12, w + 0.13, 0, y, z, rod.Accent)
		v:Put(w + 0.12, 0.13, w + 0.12, 0, y, z, rod.Accent, false, 0, 45)
		if index > 2 then -- Blätter an den Knoten
			for blade = 0, 2 do
				v:Feather(at(0, y, z) * rot(0, index * 100 + blade * 40, 0) * at(0, 0, -w / 2) * rot(-62 + blade * 14, 0, 0), 1.15 - index * 0.05, 0.26, rod.Handle, green)
			end
		end
	end
	for index = 0, 6 do -- rotes Tuch als Griff
		v:Box(vec(0.58, 0.2, 0.58), at(0, -0.72 + index * 0.19, 0) * rot(0, index * 45, if index % 2 == 0 then 9 else -9), if index % 2 == 0 then red else shade(red, -0.2))
	end
	for strand = -1, 1, 2 do
		for index = 0, 3 do
			v:Put(0.22, 0.36, 0.08, 0.36 + index * 0.13 + strand * 0.07, -0.85 - index * 0.28, 0.1 + strand * 0.13, shade(red, index % 2 * 0.15), false, 0, 0, 24 + strand * 10)
		end
	end
	-- Pflöcke mit gewickelter Schnur
	for _, y in { 0.95, 1.85 } do
		v:Put(0.18, 0.18, 0.75, 0, y, -0.45, rgb(140, 95, 55))
		v:Put(0.28, 0.28, 0.12, 0, y, -0.82, rgb(110, 70, 40), false, 0, 0, 45)
	end
	for index = 0, 5 do
		v:Two(0.07, 1.0, 0.07, 0.13, 1.4, -0.3 - index * 0.08, if index % 2 == 0 then STRING else rgb(220, 225, 235), false, 0, 0, if index % 2 == 0 then 10 else -10)
	end
	v:Group("OrbitKoi", at(0, 5.7, -0.05), 0) -- Koi-Fahne
	local fish = { vec(0.2, 5.75, -0.05), vec(1.1, 6.0, 0.2), vec(1.7, 5.2, -0.2), vec(2.5, 5.6, 0.1) }
	hoop(v, at(0.3, 5.78, -0.05) * rot(0, 90, 0), 0.36, 8, 0.1, 0.12, K.Gold)
	v:Path(fish, 7, function(frame, t, index, length)
		local w = 0.68 - t * 0.38
		v:Box(vec(w, length * 1.15, w * 0.8), frame, if index % 3 == 1 then STRING else red)
		v:Box(vec(w * 0.75, length * 1.1, w), frame, if index % 3 == 1 then rgb(230, 230, 240) else shade(red, 0.14))
	end)
	for _, z in { -0.36, 0.36 } do
		v:Put(0.24, 0.24, 0.06, 0.62, 5.92, z * 0.98, STRING, false, 0, 0, 45)
		v:Put(0.13, 0.13, 0.08, 0.62, 5.92, z, INK, false, 0, 0, 45)
	end
	v:Feather(at(2.4, 5.55, 0.1) * rot(0, 0, -62), 0.8, 0.34, red, K.Gold)
	v:Feather(at(2.4, 5.55, 0.1) * rot(0, 0, -112), 0.8, 0.34, red, K.Gold)
	v:Group()
	local tip = vec(0, 8.15, -0.98)
	cord(v, { vec(0, 1.95, -0.6), vec(0, 5.0, -0.42), vec(0, 7.0, -0.62), tip }, 0.045, STRING)
	lure(v, tip, 0.75, STRING, false, function(frame) -- Laterne
		v:Box(vec(0.36, 0.1, 0.36), frame, INK)
		for index = 0, 3 do
			local w = if index == 0 or index == 3 then 0.52 else 0.68
			v:Box(vec(w, 0.17, w), frame * at(0, -0.13 - index * 0.17, 0), if index % 2 == 0 then rgb(255, 120, 70) else rgb(255, 205, 100), true)
		end
		v:Box(vec(0.36, 0.1, 0.36), frame * at(0, -0.78, 0), INK)
		v:Box(vec(0.12, 0.4, 0.12), frame * at(0, -1.0, 0), red)
	end)
	return tip
end

-- Maschinenbau: Gitterkran mit laufenden Zahnrädern und Magnet am Haken
function Shapes.Iron(v, rod)
	local steel, blue, yellow = rod.Shaft, rod.Accent, rgb(255, 195, 40)
	local function half(y: number): number
		return 0.34 - (y - 1.3) * 0.031
	end
	for bay = 0, 6 do -- Gitterträger
		local y, high = 1.3 + bay * 0.93, 0.93
		local a, b = half(y), half(y + high)
		for corner = 0, 3 do
			local turn = rot(0, corner * 90, 0)
			local low, up = (turn * at(a, 0, a)).Position, (turn * at(b, 0, b)).Position
			cord(v, { low + vec(0, y, 0), up + vec(0, y + high, 0) }, 0.1, steel)
			local cross = (turn * at(b, 0, -b)).Position
			cord(v, { low + vec(0, y, 0), cross + vec(0, y + high, 0) }, 0.06, if bay % 2 == 0 then blue else shade(steel, -0.3))
		end
		v:Put(a * 2 + 0.16, 0.09, a * 2 + 0.16, 0, y, 0, if bay % 2 == 0 then yellow else rod.Handle)
		v:Two(0.1, 0.13, 0.13, a + 0.09, y, a * 0.6, steel, false, 45)
	end
	-- Griff: Kolben mit Gummiringen, Gegengewicht
	v:Put(0.3, 2.2, 0.3, 0, 0, 0, steel)
	for index = 0, 5 do
		v:Put(0.52, 0.2, 0.52, 0, -0.65 + index * 0.24, 0, rod.Handle)
		v:Put(0.48, 0.2, 0.48, 0, -0.65 + index * 0.24, 0, shade(rod.Handle, 0.12), false, 0, 45)
	end
	for index = 0, 3 do
		v:Put(0.86, 0.17, 0.86, 0, -1.55 + index * 0.17, 0, if index % 2 == 0 then yellow else INK, false, 0, 0)
	end
	v:Put(0.95, 0.42, 0.95, 0, 1.1, 0, rod.Handle)
	v:Two(0.14, 0.2, 0.2, 0.48, 1.1, 0.28, steel, false, 45)
	v:Two(0.14, 0.2, 0.2, 0.48, 1.1, -0.28, steel, false, 45)
	v:Put(0.36, 0.2, 0.12, 0, 1.1, 0.5, blue, true)
	-- Zahnräder
	v:Put(0.24, 0.5, 0.9, 0, 0.85, -0.55, rod.Handle)
	for index, info in { { vec(0.3, 0.75, -0.95), 0.62, 0.35 }, { vec(0.3, 1.75, -0.75), 0.36, -0.6 }, { vec(-0.3, 0.75, -0.95), 0.62, 0.35 } } :: { { any } } do
		local frame = spinner(v, "Gear" .. index, CFrame.new(info[1]), "X", info[3])
		local radius = info[2]
		disc(v, frame, radius * 0.82, 0.16, if index == 2 then blue else steel)
		disc(v, frame, radius * 0.45, 0.22, rod.Handle)
		disc(v, frame, radius * 0.2, 0.28, yellow)
		for tooth = 0, 9 do
			v:Box(vec(radius * 0.3, radius * 0.34, 0.16), frame * rot(0, 0, tooth * 36) * at(0, radius * 0.92, 0), if index == 2 then blue else steel)
		end
	end
	v:Group()
	disc(v, at(0, 0.75, -0.95) * rot(0, 90, 0), 0.42, 0.44, STRING)
	v:Put(0.12, 0.62, 0.15, 0.52, 0.5, -0.95, rod.Handle)
	v:Put(0.3, 0.2, 0.2, 0.66, 0.24, -0.95, yellow)
	-- Ausleger mit Umlenkrolle
	v:Put(0.34, 0.3, 0.9, 0, 7.95, -0.28, rod.Handle)
	v:Put(0.38, 0.12, 0.5, 0, 8.12, -0.2, yellow)
	v:Two(0.08, 0.5, 0.42, 0.16, 7.95, -0.78, steel)
	disc(v, at(0, 7.95, -0.85) * rot(0, 90, 0), 0.3, 0.16, blue)
	v:Put(0.18, 0.18, 0.18, 0, 8.32, 0, rgb(255, 70, 60), true)
	local tip = vec(0, 8.0, -1.15)
	cord(v, { vec(0, 1.1, -1.1), vec(0, 4.5, -0.55), tip }, 0.06, INK)
	lure(v, tip, 0.65, INK, false, function(frame) -- Hufeisenmagnet
		v:Box(vec(0.2, 0.2, 0.2), frame, steel)
		for index = 0, 6 do
			local a = math.rad(index * 30)
			v:Box(vec(0.27, 0.27, 0.3), frame * at(math.cos(a) * 0.4, -0.55 + math.sin(a) * 0.4, 0) * rot(0, 0, index * 30), rgb(225, 45, 50))
		end
		for side = -1, 1, 2 do
			v:Box(vec(0.27, 0.35, 0.3), frame * at(side * 0.4, -0.78, 0), rgb(225, 45, 50))
			v:Box(vec(0.28, 0.24, 0.31), frame * at(side * 0.4, -1.05, 0), STRING)
		end
	end)
	return tip
end

-- Königszepter: gedrehte Säule, Krone, Rubin und goldenes Ei
function Shapes.Gold(v, rod)
	local gold, light, velvet, ruby = rod.Shaft, rod.Accent, rod.Handle, rgb(255, 40, 80)
	for index = 0, 6 do -- Samtgriff mit Goldkordel
		v:Put(0.46, 0.26, 0.46, 0, -0.75 + index * 0.24, 0, if index % 2 == 0 then velvet else shade(velvet, 0.12), false, 0, index * 30)
		v:Put(0.52, 0.06, 0.52, 0, -0.63 + index * 0.24, 0, gold, false, 0, index * 30, 8)
	end
	v:Put(0.72, 0.2, 0.72, 0, -0.98, 0, gold)
	v:Put(0.7, 0.2, 0.7, 0, -0.98, 0, gold, false, 0, 45)
	for index = 0, 4 do -- Rubin als Knauf
		local w = ({ 0.42, 0.68, 0.62, 0.4, 0.18 })[index + 1]
		v:Put(w, 0.2, w, 0, -1.16 - index * 0.18, 0, shade(ruby, (2 - index) * 0.1), true, 0, 45)
	end
	for index = 0, 47 do -- zwei Stränge
		local t = index / 47
		local r = 0.17 - t * 0.09
		for strand = 0, 1 do
			local a = t * math.pi * 11 + strand * math.pi
			v:Box(Vector3.one * (0.27 - t * 0.11), at(math.cos(a) * r, 1.4 + t * 6.3, math.sin(a) * r) * rot(20, -math.deg(a), 0), if strand == 0 then gold else light)
		end
	end
	-- Krone um die Rute
	hoop(v, at(0, 1.35, 0) * rot(90, 0, 0), 0.62, 12, 0.14, 0.34, gold)
	hoop(v, at(0, 1.18, 0) * rot(90, 0, 0), 0.65, 12, 0.14, 0.1, light)
	v:Put(0.95, 0.24, 0.95, 0, 1.3, 0, velvet, false, 0, 45)
	for index = 0, 7 do
		local frame = at(0, 1.5, 0) * rot(0, index * 45, 0) * at(0, 0, -0.66) * rot(-14, 0, 0)
		v:Spike(frame, if index % 2 == 0 then 0.95 else 0.6, 0.36, gold, light)
		v:Box(Vector3.one * 0.2, frame * at(0, if index % 2 == 0 then 0.98 else 0.62, 0) * rot(45, 0, 45), if index % 2 == 0 then ruby else light, index % 2 == 0)
		v:Box(vec(0.17, 0.17, 0.12), frame * at(0, -0.12, -0.1) * rot(0, 0, 45), if index % 2 == 0 then rgb(70, 200, 255) else ruby, true)
	end
	-- Münze als Rolle
	v:Put(0.2, 0.2, 0.6, 0, 0.7, -0.4, gold)
	local coin = spinner(v, "Coin", at(0, 0.62, -0.95), "X", 0.15)
	disc(v, coin, 0.58, 0.3, STRING)
	for side = -1, 1, 2 do
		disc(v, coin * at(0, 0, side * 0.22), 0.66, 0.12, gold)
		hoop(v, coin * at(0, 0, side * 0.3), 0.55, 14, 0.09, 0.08, light)
		for ray = 0, 4 do
			v:Box(vec(0.17, 0.34, 0.1), coin * at(0, 0, side * 0.29) * rot(0, 0, ray * 72) * at(0, 0.16, 0), light)
		end
	end
	v:Group()
	local guides = { vec(0, 1.0, -1.05) }
	for index, y in { 3.2, 4.8, 6.2 } do -- Zierringe mit Ösen
		v:Put(0.5 - index * 0.04, 0.16, 0.5 - index * 0.04, 0, y, 0, light)
		v:Put(0.48 - index * 0.04, 0.16, 0.48 - index * 0.04, 0, y, 0, gold, false, 0, 45)
		table.insert(guides, eyelet(v, vec(0, y, -0.18), 0.34, gold))
		v:Two(0.14, 0.14, 0.14, 0.27 - index * 0.02, y, 0, ruby, true, 45)
	end
	-- Lilie als Spitze
	v:Put(0.5, 0.16, 0.5, 0, 7.75, 0, gold)
	v:Spike(at(0, 7.8, 0), 1.0, 0.36, gold, light)
	v:Mirror(function()
		K.Horn(v, { vec(0.1, 7.8, 0), vec(0.4, 8.5, 0), vec(0.75, 8.35, 0), vec(0.7, 8.0, 0) }, 6, 0.24, 0.14, gold, light, gold)
	end)
	for index = -1, 1 do -- Quasten
		v:Put(0.05, 0.6, 0.05, index * 0.3, 0.98, 0.56, light)
		v:Spike(at(index * 0.3, 0.7, 0.56) * rot(180, 0, 0), 0.45, 0.2, velvet, gold)
	end
	local tip = vec(0, 7.75, -0.42)
	table.insert(guides, tip)
	cord(v, guides, 0.05, light)
	lure(v, tip, 0.7, light, false, function(frame) -- goldenes Ei
		for index = 0, 5 do
			local w = ({ 0.26, 0.44, 0.56, 0.6, 0.54, 0.34 })[index + 1]
			v:Box(vec(w, 0.16, w), frame * at(0, -index * 0.15, 0), if index == 2 then ruby else gold)
			v:Box(vec(w * 0.96, 0.15, w * 0.96), frame * at(0, -index * 0.15, 0) * rot(0, 45, 0), if index == 2 then ruby else light)
		end
	end)
	return tip
end

-- Eis: Rute aus verkeilten Kristallen, Schneeflocke als Rolle, Eiszapfen
function Shapes.Glacier(v, rod)
	local ice, pale, deep, glow = rod.Shaft, shade(rod.Shaft, 0.55), rod.Handle, rod.Accent
	v:Put(0.38, 2.1, 0.38, 0, -0.05, 0, deep)
	for index = 0, 5 do
		v:Put(0.5, 0.16, 0.5, 0, -0.75 + index * 0.27, 0, if index % 2 == 0 then ice else shade(deep, 0.25), false, 0, index * 20, 7)
	end
	for index = 0, 11 do -- schief gestapelte Kristalle
		local t = index / 11
		local w = 0.5 - t * 0.3
		local lean = (if index % 2 == 0 then 1 else -1) * (13 - t * 5)
		local frame = at((index % 2 - 0.5) * -0.12, 1.45 + index * 0.55, -t * t * 0.5) * rot(-t * 9, index * 38, lean)
		v:Box(vec(w, 0.92, w), frame, if index % 3 == 0 then glow:Lerp(ice, 0.45) elseif index % 3 == 1 then ice else pale)
		v:Box(vec(w * 0.3, 0.96, w * 1.05), frame, glow, true)
	end
	for index = 0, 6 do -- grosse Splitter wachsen seitlich
		local side = if index % 2 == 0 then 1 else -1
		local size = 1.75 - index * 0.17
		local frame = at(side * 0.12, 1.7 + index * 0.72, -index * 0.03) * rot(index % 3 * 16 - 16, 0, side * -(36 - index * 2))
		v:Box(vec(0.32, size * 0.62, 0.32), frame * at(0, size * 0.31, 0) * rot(0, 45, 0), if index % 3 == 0 then pale else ice)
		v:Spike(frame * at(0, size * 0.58, 0), size * 0.5, 0.34, ice, K.White, true)
		v:Spike(frame * rot(0, 0, side * -26), size * 0.62, 0.22, deep:Lerp(ice, 0.5), pale)
	end
	for index = 0, 7 do -- Zapfen hängen nach vorn
		local y = 2.3 + index * 0.68
		v:Spike(at((index % 2 - 0.5) * 0.14, y, -0.12 - (index / 7) ^ 2 * 0.4) * rot(-105, 0, 0), 0.95 - index % 3 * 0.24, 0.2, ice, K.White)
	end
	v:Put(0.2, 0.2, 0.6, 0, 0.75, -0.35, deep)
	local flake = spinner(v, "Flake", at(0, 0.75, -0.85), "X", 0.12) -- Schneeflocke
	disc(v, flake, 0.32, 0.4, pale)
	for ray = 0, 5 do
		local arm = flake * rot(0, 0, ray * 60)
		v:Box(vec(0.17, 1.05, 0.2), arm * at(0, 0.52, 0), if ray % 2 == 0 then K.White else ice)
		for side = -1, 1, 2 do
			v:Box(vec(0.12, 0.42, 0.17), arm * at(side * 0.16, 0.62, 0) * rot(0, 0, side * -48), glow, true)
			v:Box(vec(0.1, 0.27, 0.16), arm * at(side * 0.12, 0.92, 0) * rot(0, 0, side * -48), pale)
		end
		v:Box(vec(0.22, 0.22, 0.24), arm * at(0, 1.08, 0) * rot(0, 0, 45), K.White, true)
	end
	v:Group()
	-- Knauf: Eisblock, in dem ein Fisch steckt
	v:Put(0.85, 0.7, 0.85, 0, -1.35, 0, ice, false, 0, 18)
	v:Put(0.72, 0.8, 0.72, 0, -1.35, 0, pale, false, 0, 30)
	K.Ball(v, 0.12, -1.35, -0.5, 0.42, 0.42, 0.62, rgb(255, 135, 50))
	K.SideEyes(v, 0.34, -1.28, -0.62, 0.12, K.White)
	v:Feather(at(-0.05, -1.35, 0.4) * rot(70, 0, 0), 0.6, 0.4, rgb(255, 135, 50), rgb(255, 200, 90))
	K.Orbit(v, "Ice", 2.0, 1.15, 5, 0.12, rot(10, 0, 12), function(frame, index)
		v:Spike(frame * rot(index * 20, 0, 20), 0.4, 0.2, ice, K.White, true)
		v:Spike(frame * rot(index * 20 + 180, 0, 20), 0.28, 0.2, ice, K.White, true)
	end)
	v:Spike(at(0, 7.6, -0.5) * rot(-14, 0, 0), 0.9, 0.24, ice, K.White, true)
	local tip = vec(0, 7.9, -0.68)
	cord(v, { vec(0, 1.3, -0.85), vec(0, 5.0, -0.5), tip }, 0.05, pale)
	lure(v, tip, 0.65, pale, false, function(frame) -- Tiefkühlfisch
		v:Box(vec(0.6, 0.85, 0.42), frame * at(0, -0.4, 0), ice)
		v:Box(vec(0.24, 0.5, 0.46), frame * at(0, -0.38, 0) * rot(0, 0, 12), rgb(90, 150, 230))
		v:Box(vec(0.36, 0.14, 0.47), frame * at(0.04, -0.68, 0) * rot(0, 0, 12), rgb(90, 150, 230))
		v:Box(vec(0.1, 0.1, 0.5), frame * at(0.05, -0.24, 0), K.White)
		v:Box(vec(0.12, 0.3, 0.44), frame * at(-0.22, -0.2, 0) * rot(0, 0, -20), K.White, true)
	end)
	return tip
end

-- Vulkan: zwei Obsidianzinken mit Lavastrom dazwischen, Ketten, Krater als Rolle
function Shapes.Magma(v, rod)
	local rock, hot, yellow = rgb(82, 66, 80), rod.Accent, rgb(255, 225, 90)
	v:Put(0.42, 2.0, 0.42, 0, 0, 0, rock)
	for index = 0, 6 do -- Kette um den Griff
		local side = if index % 2 == 0 then 1 else -1
		v:Put(0.58, 0.14, 0.58, 0, -0.75 + index * 0.24, 0, if index % 2 == 0 then rgb(120, 112, 122) else rgb(85, 78, 90), false, 0, index * 22, side * 16)
	end
	v:Put(0.8, 0.34, 0.8, 0, 1.15, 0, shade(rock, 0.1), false, 0, 45)
	v:Put(0.86, 0.12, 0.86, 0, 1.15, 0, hot, true, 0, 45)
	v:Mirror(function() -- Zinke
		local prong = { vec(0.2, 1.1, 0), vec(1.35, 3.2, 0), vec(0.75, 5.8, 0), vec(0.05, 8.0, -0.4) }
		v:Path(prong, 11, function(frame, t, index, length)
			local w = 0.5 - t * 0.28
			v:Box(vec(w, length * 1.3, w * 1.1), frame * rot(0, index * 17, 0), if index % 2 == 0 then rock else shade(rock, 0.12))
			v:Box(vec(0.09, length * 0.8, w * 1.2), frame * at(-w * 0.32, 0, 0), hot, true)
			if index % 2 == 0 and index < 10 then -- Dornen nach aussen
				v:Spike(CFrame.new(frame.Position + vec(w * 0.3, 0, 0)) * rot(0, 0, -(66 - t * 34)), 1.15 - t * 0.5, 0.36, rock, hot, true)
			end
		end)
	end)
	v:Path({ vec(0, 1.1, 0), vec(0.4, 3, 0), vec(-0.4, 5.4, 0), vec(0, 7.8, -0.36) }, 17, function(frame, t, index, length) -- Lavastrom
		local w = 0.36 - t * 0.16 + (index % 3) * 0.05
		v:Box(vec(w, length * 1.25, w), frame * at(math.sin(index * 1.9) * 0.08, 0, 0) * rot(0, index * 30, 0), if index % 3 == 0 then yellow else hot, true)
	end)
	for index = 0, 4 do -- Brocken schweben im Strom
		v:Box(vec(0.3, 0.24, 0.3), at(math.sin(index * 2.2) * 0.32, 2.2 + index * 0.85, (index % 2 - 0.5) * 0.3) * rot(index * 30, index * 50, 20), rock)
	end
	-- Krater
	v:Put(0.24, 0.3, 0.6, 0, 0.7, -0.4, rock)
	local crater = spinner(v, "Crater", at(0, 0.7, -0.9), "X", 0.2)
	disc(v, crater, 0.5, 0.4, hot, true)
	for index = 0, 8 do
		local frame = crater * rot(0, 0, index * 40)
		v:Box(vec(0.44, 0.34, 0.58), frame * at(0, 0.5, 0) * rot(0, 0, 14), if index % 2 == 0 then rock else shade(rock, 0.14))
		if index % 3 == 0 then
			v:Spike(frame * at(0, 0.6, 0), 0.5, 0.26, rock, yellow, true)
		end
	end
	v:Group()
	v:Put(0.36, 0.3, 0.36, 0, -1.15, 0, rock)
	for ray = 0, 5 do -- brennender Morgenstern
		v:Spike(at(0, -1.55, 0) * rot(ray * 60, ray * 25, 90), 0.6, 0.24, rock, hot, true)
	end
	K.Ball(v, 0, -1.55, 0, 0.72, 0.72, 0.72, hot, true)
	v:Spike(at(0, -1.8, 0) * rot(180, 0, 0), 0.6, 0.26, rock, yellow, true)
	K.Orbit(v, "Embers", 3.4, 1.7, 7, 0.16, rot(16, 0, -12), function(frame, index)
		v:Box(Vector3.one * (0.24 + index % 2 * 0.1), frame * rot(index * 40, 30, 0), rock)
		v:Box(vec(0.3, 0.12, 0.3), frame * rot(index * 40, 30, 0), hot, true)
	end)
	v:Spike(at(0, 7.8, -0.36) * rot(-14, 0, 0), 0.95, 0.36, rock, yellow, true)
	local tip = vec(0, 7.95, -0.6)
	cord(v, { vec(0, 1.2, -1.1), vec(0, 4.6, -0.8), tip }, 0.06, hot, true)
	lure(v, tip, 0.6, hot, true, function(frame) -- Meteor
		v:Box(vec(0.6, 0.6, 0.6), frame * at(0, -0.4, 0) * rot(20, 30, 40), rock)
		v:Box(vec(0.5, 0.66, 0.5), frame * at(0, -0.4, 0) * rot(50, 10, 10), shade(rock, 0.14))
		v:Box(vec(0.68, 0.14, 0.5), frame * at(0, -0.4, 0) * rot(20, 30, 40), hot, true)
		for index = 0, 3 do
			v:Box(Vector3.one * (0.34 - index * 0.07), frame * at((index % 2 - 0.5) * 0.24, -0.02 + index * 0.2, 0.2) * rot(30, index * 30, 0), if index < 2 then hot else yellow, true)
		end
	end)
	return tip
end

-- Nordlicht: Harfe. Die Rute ist ein Bogen, dazwischen leuchtende Saiten, dahinter wehende Schleier
function Shapes.Aurora(v, rod)
	local silver, night = rgb(225, 235, 250), rod.Handle
	local colors = rod.Aura :: { Color3 }
	local function tone(t: number): Color3
		t = math.round(t * 6) / 6 -- wenige Farbstufen, sonst wird jede ein eigenes Bauteil
		return if t < 0.5 then colors[1]:Lerp(colors[2], t * 2) else colors[2]:Lerp(colors[3], t * 2 - 1)
	end
	v:Put(0.4, 2.1, 0.4, 0, -0.05, 0, night)
	for index = 0, 5 do
		v:Put(0.48, 0.12, 0.48, 0, -0.75 + index * 0.28, 0, silver, false, 0, 45)
		v:Put(0.2, 0.2, 0.5, 0, -0.62 + index * 0.28, 0, tone(index / 5), true, 0, 0, 45)
	end
	local arc = { vec(0, 1.0, 0), vec(0, 2.2, 3.4), vec(0, 7.2, 3.6), vec(0, 8.6, -1.1) }
	pole(v, arc, 17, function(t)
		return 0.42 - t * 0.2
	end, function(index)
		return if index % 4 == 0 then silver else shade(night, 0.12 + index % 2 * 0.1)
	end)
	local low, high = vec(0, 1.1, -0.3), vec(0, 8.0, -0.75) -- vordere Säule
	pole(v, { low, vec(0, 4.4, -0.75), high }, 9, function()
		return 0.24
	end, function(index)
		return if index % 2 == 0 then silver else rod.Shaft
	end)
	for index = 1, 9 do -- Saiten
		local t = index / 10
		local front, back = low:Lerp(high, t), bezier(arc, 0.12 + t * 0.76)
		cord(v, { front, back }, 0.07, tone(t), true)
		v:Box(Vector3.one * 0.2, CFrame.new(back) * rot(45, 0, 45), K.White, true)
	end
	for veil = 0, 4 do -- Schleier
		local t = 0.2 + veil * 0.15
		local root = bezier(arc, t)
		local side = if veil % 2 == 0 then 1 else -1
		v:Path({ root, root + vec(side * 0.9, 0.3, 0.7), root + vec(side * -0.7, -0.4, 1.3), root + vec(side * 0.8, -0.9, 1.9) }, 8, function(frame, step, _, length)
			v:Box(vec(0.12, length * 1.2, 0.72 - step * 0.45), frame, tone((t + step * 0.6) % 1), true)
		end)
	end
	K.Horn(v, { vec(0, 8.0, -0.4), vec(0, 8.7, -0.7), vec(0, 8.9, -1.5), vec(0, 8.4, -1.7) }, 6, 0.26, 0.14, silver, silver, colors[1], true)
	-- Mondsichel als Rolle
	v:Put(0.18, 0.18, 0.5, 0, 0.65, -0.4, silver)
	local moon = spinner(v, "Moon", at(0, 0.65, -0.95), "X", 0.1)
	for index = 0, 12 do
		local t = index / 12
		local w = 0.12 + math.sin(t * math.pi) * 0.34
		v:Box(vec(0.27, w, 0.36), moon * rot(0, 0, -130 + t * 260) * at(0, 0.62 - w * 0.4, 0), if index % 2 == 0 then rgb(255, 245, 190) else rgb(255, 230, 150))
	end
	for ray = 0, 4 do
		v:Box(vec(0.14, 0.34, 0.3), moon * at(0, -0.1, 0) * rot(0, 0, ray * 72) * at(0, 0.17, 0), colors[1], true)
	end
	v:Group()
	for index = 0, 3 do -- Kristalltropfen als Knauf
		local w = ({ 0.36, 0.56, 0.44, 0.2 })[index + 1]
		v:Put(w, 0.27, w, 0, -1.2 - index * 0.25, 0, tone(index / 3), true, 0, 45)
	end
	K.Orbit(v, "Notes", 4.4, 2.3, 6, 0.08, at(0, 0, 0.9) * rot(8, 0, 10), function(frame, index) -- Noten
		v:Box(vec(0.3, 0.22, 0.12), frame, tone(index / 6), true)
		v:Box(vec(0.08, 0.6, 0.12), frame * at(0.12, 0.3, 0), tone(index / 6), true)
		v:Box(vec(0.26, 0.12, 0.12), frame * at(0.22, 0.56, 0) * rot(0, 0, -24), tone(index / 6), true)
	end)
	local tip = vec(0, 8.4, -1.7)
	lure(v, tip, 0.8, colors[2], true, function(frame) -- Stern
		for ray = 0, 4 do
			v:Spike(frame * at(0, -0.45, 0) * rot(0, 0, ray * 72), 0.5, 0.3, colors[1], K.White, true)
		end
	end)
	return tip
end

-- Sonne: Priesterstab mit Strahlenscheibe und goldenen Schwingen
function Shapes.Solaris(v, rod)
	local gold, sun, white, orange = rgb(240, 175, 50), rod.Accent, rgb(255, 252, 235), rgb(255, 130, 30)
	for index = 0, 6 do
		v:Put(0.46, 0.25, 0.46, 0, -0.78 + index * 0.25, 0, if index % 2 == 0 then white else gold, false, 0, index * 45)
	end
	for index = 0, 9 do -- kannelierter Schaft mit Ringen
		local w = 0.38 - index * 0.018
		v:Put(w, 0.66, w, 0, 1.35 + index * 0.64, 0, if index % 2 == 0 then white else shade(white, -0.08))
		v:Put(w * 0.92, 0.66, w * 0.92, 0, 1.35 + index * 0.64, 0, gold, false, 0, 45)
		v:Put(w + 0.16, 0.13, w + 0.16, 0, 1.05 + index * 0.64, 0, gold)
	end
	-- Sonnenscheibe
	local center = at(0, 3.0, 0.42)
	local wheel = spinner(v, "Sun", center, "Z", 0.07)
	disc(v, wheel, 0.95, 0.16, orange, true)
	disc(v, wheel, 0.72, 0.24, sun, true)
	hoop(v, wheel, 1.05, 18, 0.18, 0.26, gold)
	for ray = 0, 15 do
		local long = ray % 2 == 0
		v:Spike(wheel * rot(0, 0, ray * 22.5) * at(0, 1.12, 0), if long then 1.15 else 0.65, if long then 0.36 else 0.28, if long then sun else orange, white, true)
	end
	v:Group()
	for index = 0, 3 do -- Auge der Sonne
		v:Put(0.75 - index * 0.14, 0.24 + index * 0.09, 0.14, 0, 3.0, -0.26 - index * 0.02, if index % 2 == 0 then gold else white)
	end
	v:Put(0.24, 0.24, 0.2, 0, 3.0, -0.38, orange, true, 0, 0, 45)
	v:Mirror(function() -- Schwingen: Federn hängen in drei Lagen an einem Flügelarm
		local arm = { vec(0.15, 4.5, 0.05), vec(0.9, 5.0, 0.05), vec(1.5, 6.3, 0.1), vec(2.7, 6.5, 0.2) }
		for layer = 0, 2 do
			for index = 0, 7 do
				local t = 0.06 + index / 7 * 0.94
				local spot = bezier(arm, t) + vec(0, 0, 0.18 - layer * 0.13)
				v:Feather(CFrame.new(spot) * rot(0, 0, -(172 - t * 52)), (0.95 + t * 1.15) * (1 - layer * 0.3), 0.42, ({ gold, white, sun })[layer + 1], if layer == 0 then orange else gold, layer == 0)
			end
		end
		K.Tube(v, arm, 8, function(t)
			return 0.36 - t * 0.14
		end, function(t)
			return if t > 0.8 then sun else gold
		end)
		v:Spike(CFrame.new(arm[4]) * rot(0, 0, -70), 0.6, 0.3, gold, orange, true)
	end)
	-- Speerspitze
	v:Put(0.62, 0.2, 0.62, 0, 7.5, 0, gold)
	for turn = 0, 1 do
		for index = 0, 3 do
			local w = ({ 0.4, 0.62, 0.42, 0.18 })[index + 1]
			v:Put(w, 0.34, 0.14, 0, 7.72 + index * 0.32, 0, if index == 1 then sun else white, index == 1, 0, turn * 90)
		end
	end
	hoop(v, at(0, 8.05, 0), 0.62, 14, 0.1, 0.12, sun, true)
	v:Put(0.2, 0.2, 0.5, 0, 0.7, -0.38, gold)
	local dial = spinner(v, "Dial", at(0, 0.7, -0.9), "X", 0.18) -- Sonnenuhr als Rolle
	disc(v, dial, 0.42, 0.42, white)
	hoop(v, dial, 0.56, 12, 0.14, 0.34, gold, false, sun)
	for ray = 0, 7 do
		v:Box(vec(0.12, 0.3, 0.2), dial * rot(0, 0, ray * 45) * at(0, 0.74, 0), gold)
	end
	v:Group()
	v:Put(0.66, 0.2, 0.66, 0, -1.02, 0, gold)
	K.Ball(v, 0, -1.42, 0, 0.66, 0.66, 0.66, orange, true)
	for ray = 0, 5 do
		v:Spike(at(0, -1.42, 0) * rot(0, ray * 60, 0) * rot(118, 0, 0) * at(0, 0.26, 0), 0.42, 0.2, gold, white)
	end
	K.Orbit(v, "Halo", 6.9, 1.15, 8, 0.14, rot(12, 0, 10), function(frame, index)
		v:Box(vec(0.44, 0.12, 0.12), frame, if index % 2 == 0 then sun else white, true)
		v:Box(vec(0.17, 0.3, 0.17), frame * rot(0, 0, 45), orange, true)
	end)
	local tip = vec(0, 7.55, -0.42)
	cord(v, { vec(0, 1.2, -1.0), vec(0, 4.6, -0.55), tip }, 0.05, sun, true)
	lure(v, tip, 0.75, sun, true, function(frame) -- kleine Sonne
		local face = frame * at(0, -0.35, 0)
		disc(v, face, 0.34, 0.34, sun, true)
		for ray = 0, 7 do
			v:Box(vec(0.13, 0.26, 0.13), face * rot(0, 0, ray * 45) * at(0, 0.52, 0), orange, true)
		end
	end)
	return tip
end

-- Supernova: die Rute ist in schwebende Stücke zerbrochen, ein Energiestrahl hält sie zusammen
function Shapes.Supernova(v, rod)
	local dark, violet, pink, white = rod.Handle, rod.Shaft, rod.Accent, rgb(255, 240, 255)
	v:Put(0.4, 1.9, 0.4, 0, -0.1, 0, dark)
	for index = 0, 4 do
		v:Put(0.54, 0.2, 0.54, 0, -0.75 + index * 0.33, 0, shade(dark, 0.14), false, 0, 45)
		v:Put(0.3, 0.07, 0.56, 0, -0.59 + index * 0.33, 0, pink, true)
	end
	v:Path({ vec(0, 0.9, 0), vec(0, 5, 0), vec(0, 8.2, -0.7) }, 12, function(frame, t, index, length) -- Strahl
		v:Box(vec(0.15 - t * 0.05, length * 1.05, 0.15 - t * 0.05), frame, if index % 2 == 0 then white else pink, true)
	end)
	for index = 0, 6 do -- gebrochene Hülle, driftet nach aussen
		local t = index / 6
		local y, z = 2.95 + index * 0.72, -(t ^ 2) * 0.42
		for shard = 0, 2 do
			local frame = at(0, y, z) * rot(0, shard * 120 + index * 37, 0) * at(0, 0, -0.27 - (index % 3) * 0.1) * rot(shard * 12 - 12, 0, (index % 2 - 0.5) * 26)
			local w = 0.4 - t * 0.17
			v:Box(vec(w, 0.56, 0.17), frame, if shard == 0 then violet else shade(dark, 0.1 + shard * 0.08))
			v:Box(vec(w * 0.34, 0.6, 0.2), frame, pink, true)
			v:Spike(frame * at(0, 0.24, 0), 0.4, w * 0.8, violet, white, true)
		end
	end
	-- Sternkern mit zwei gekippten Ringen
	local core = at(0, 1.95, 0)
	K.Ball(v, 0, 1.95, 0, 0.95, 0.95, 0.95, white, true)
	for ray = 0, 11 do
		v:Spike(core * rot(ray * 30, ray * 77, ray * 45) * at(0, 0.4, 0), 0.75 + ray % 3 * 0.25, 0.26, pink, white, true)
	end
	for ring = 1, 2 do
		local frame = core * (if ring == 1 then rot(24, 0, 28) else rot(-30, 0, -38))
		v:Group("OrbitRing" .. ring, frame, if ring == 1 then 0.3 else -0.22)
		hoop(v, frame * rot(90, 0, 0), 1.1 + ring * 0.24, 22, 0.1, 0.18, if ring == 1 then pink else violet, true, if ring == 1 then violet else white)
		for index = 0, 2 do
			v:Box(Vector3.one * 0.3, frame * rot(0, index * 120, 0) * at(0, 0, -1.1 - ring * 0.24) * rot(45, 0, 45), white, true)
		end
	end
	v:Group()
	-- Rolle: zerbrochener Ring
	v:Put(0.18, 0.18, 0.5, 0, 0.55, -0.36, shade(dark, 0.2))
	local reel = spinner(v, "Reel", at(0, 0.5, -0.88), "X", 0.4)
	disc(v, reel, 0.24, 0.44, white, true)
	for index = 0, 4 do
		v:Box(vec(0.42, 0.22, 0.36), reel * rot(0, 0, index * 72) * at(0, 0.52, 0) * rot(0, 0, 10), if index % 2 == 0 then violet else shade(dark, 0.2))
		v:Box(vec(0.3, 0.08, 0.4), reel * rot(0, 0, index * 72) * at(0, 0.52, 0) * rot(0, 0, 10), pink, true)
	end
	v:Group()
	for index = 0, 3 do -- Knauf: Klinge aus Splittern
		v:Box(vec(0.44 - index * 0.09, 0.36, 0.26), at((index % 2 - 0.5) * 0.12, -1.2 - index * 0.36, 0) * rot(0, 0, (index % 2 - 0.5) * 30), if index % 2 == 0 then violet else pink, index % 2 == 1)
	end
	-- Explosion an der Spitze
	local burst = vec(0, 8.2, -0.7)
	for ray = 0, 15 do
		local h = 1 - (ray + 0.5) / 16 * 2
		local a = ray * 2.4
		local r = math.sqrt(1 - h * h)
		v:Spike(Sculpt.Along(burst, vec(math.cos(a) * r, h, math.sin(a) * r)), 0.7 + ray % 3 * 0.32, 0.26, if ray % 2 == 0 then pink else violet, white, true)
	end
	v:Box(Vector3.one * 0.42, CFrame.new(burst) * rot(45, 0, 45), white, true)
	K.Orbit(v, "Debris", 5.4, 1.35, 9, 0.12, rot(-14, 0, 16), function(frame, index)
		v:Box(vec(0.2, 0.42 + index % 3 * 0.12, 0.2), frame * rot(index * 40, 0, index * 25), if index % 3 == 0 then white else violet, index % 3 == 0)
	end)
	local tip = burst - vec(0, 0.2, 0.3)
	lure(v, tip, 0.8, pink, true, function(frame) -- Komet
		v:Box(vec(0.44, 0.44, 0.44), frame * at(0, -0.35, 0) * rot(45, 0, 45), white, true)
		for index = 0, 4 do
			v:Box(Vector3.one * (0.34 - index * 0.055), frame * at(0.16 + index * 0.2, -0.2 + index * 0.17, 0) * rot(index * 25, 0, 30), if index % 2 == 0 then pink else violet, true)
		end
	end)
	return tip
end

-- Urknall: Krallen aus Leerengestein halten ein schwarzes Loch, Planeten hängen in der Rute
function Shapes.Cosmos(v, rod)
	local void, violet, cyan = rgb(44, 32, 92), rod.Shaft, rod.Accent
	local colors = rod.Aura :: { Color3 }
	v:Put(0.44, 2.0, 0.44, 0, -0.05, 0, void)
	for index = 0, 5 do -- Sternbild auf dem Griff
		v:Put(0.54, 0.16, 0.54, 0, -0.78 + index * 0.29, 0, if index % 2 == 0 then violet else shade(void, 0.15), false, 0, 45)
		v:Box(vec(0.15, 0.15, 0.5), at((index % 2 - 0.5) * 0.2, -0.64 + index * 0.29, 0) * rot(0, 0, 45), cyan, true)
	end
	local function claw(points: { Vector3 }, count: number, thick: number, thin: number)
		v:Path(points, count, function(frame, t, index, length)
			local w = thick + (thin - thick) * t
			v:Box(vec(w, length * 1.24, w), frame, if index % 3 == 0 then violet else shade(void, 0.08 + index % 2 * 0.08))
			v:Box(vec(w * 1.08, length * 0.5, w * 0.24), frame, cyan, true)
			if index % 2 == 0 and t > 0.12 and t < 0.85 then
				v:Spike(frame * at(0, 0, w * 0.4) * rot(58, 0, 0), w * 1.7, w * 0.62, violet, cyan, true)
			end
		end)
	end
	-- Rute teilt sich zweimal, darin schweben Planeten
	claw({ vec(0, 0.9, 0), vec(0, 1.9, 0.9), vec(0, 3.4, 0.9), vec(0, 4.1, 0) }, 7, 0.44, 0.34)
	claw({ vec(0, 0.9, 0), vec(0, 1.9, -0.9), vec(0, 3.4, -0.9), vec(0, 4.1, 0) }, 7, 0.4, 0.3)
	K.Ball(v, 0, 2.5, 0, 0.78, 0.78, 0.78, rgb(255, 130, 80))
	v:Put(0.72, 0.13, 0.72, 0, 2.6, 0, rgb(255, 205, 120), false, 0, 20)
	v:Group("OrbitSaturn", at(0, 2.5, 0) * rot(18, 0, 14), 0.2)
	v:Dots(at(0, 2.5, 0) * rot(18, 0, 14), 0.72, 18, 0.12, colors[1], true, 6, cyan)
	v:Group()
	-- grosse Krallen um das schwarze Loch
	local hole = vec(0, 6.1, -0.1)
	claw({ vec(0, 4.0, 0), vec(0, 4.6, 2.3), vec(0, 7.6, 2.5), vec(0, 8.5, 0.2), vec(0, 8.0, -0.8) }, 12, 0.46, 0.14)
	claw({ vec(0, 4.0, 0), vec(0, 4.4, -1.7), vec(0, 6.0, -2.1), vec(0, 6.9, -1.7) }, 7, 0.42, 0.12)
	v:Mirror(function()
		claw({ vec(0.1, 4.1, 0), vec(1.4, 4.4, 0), vec(1.6, 5.8, 0), vec(1.0, 6.9, 0) }, 6, 0.34, 0.12)
	end)
	K.Ball(v, hole.X, hole.Y, hole.Z, 1.15, 1.15, 1.15, INK)
	for ring = 1, 3 do -- Akkretionsscheibe
		local frame = CFrame.new(hole) * rot(18, 0, -16)
		v:Group("OrbitDisc" .. ring, frame, 0.55 - ring * 0.12)
		hoop(v, frame * rot(90, 0, 0), 0.62 + ring * 0.17, 20, 0.13, 0.07, colors[ring], true, shade(colors[ring], 0.35))
	end
	v:Group()
	-- Auge der Leere als Rolle
	v:Put(0.2, 0.2, 0.5, 0, 0.55, -0.4, violet)
	local eye = spinner(v, "Eye", at(0, 0.5, -0.95), "X", 0.15)
	disc(v, eye, 0.6, 0.3, shade(void, 0.1))
	disc(v, eye, 0.42, 0.38, colors[3], true)
	disc(v, eye, 0.27, 0.43, cyan, true)
	v:Box(vec(0.13, 0.46, 0.5), eye, INK)
	for index = 0, 7 do
		v:Spike(eye * rot(0, 0, index * 45) * at(0, 0.52, 0), 0.34, 0.22, violet, cyan, true)
	end
	v:Group()
	-- Spiralgalaxie als Knauf
	v:Group("OrbitGalaxy", at(0, -1.45, 0), 0.25)
	for arm = 0, 1 do
		for index = 0, 9 do
			local a, r = arm * math.pi + index * 0.42, 0.18 + index * 0.075
			v:Put(0.24 - index * 0.013, 0.14, 0.24 - index * 0.013, math.cos(a) * r, -1.45, math.sin(a) * r, if index % 3 == 0 then K.White else colors[index % 3 + 1], true, 0, index * 24)
		end
	end
	v:Put(0.34, 0.3, 0.34, 0, -1.45, 0, K.White, true, 0, 45)
	v:Group()
	v:Put(0.62, 0.18, 0.62, 0, -1.05, 0, violet, false, 0, 45)
	v:Put(0.24, 0.4, 0.24, 0, -1.2, 0, void)
	v:Spike(at(0, -1.5, 0) * rot(180, 0, 0), 0.65, 0.3, void, cyan, true)
	K.Orbit(v, "Planets", 5.0, 2.2, 4, 0.07, rot(12, 0, 14), function(frame, index)
		local tone = ({ rgb(90, 170, 255), rgb(255, 205, 100), rgb(255, 105, 140), rgb(130, 235, 150) })[index]
		local size = 0.4 + index % 2 * 0.12
		v:Box(vec(size, size * 0.62, size * 0.62), frame, tone)
		v:Box(vec(size * 0.62, size, size * 0.62), frame, shade(tone, 0.15))
		v:Box(vec(size * 0.62, size * 0.62, size), frame, shade(tone, -0.15))
	end)
	K.Orbit(v, "Stones", 7.0, 1.9, 6, -0.1, rot(-10, 0, 8), function(frame, index)
		v:Box(vec(0.2, 0.6, 0.2), frame * rot(0, 0, 14), shade(void, 0.12))
		v:Box(vec(0.09, 0.44, 0.24), frame * rot(0, 0, 14), if index % 2 == 0 then cyan else colors[3], true)
	end)
	local tip = vec(0, 8.0, -0.85)
	lure(v, tip, 0.85, cyan, true, function(frame) -- Weltenei
		for index = 0, 4 do
			local w = ({ 0.28, 0.48, 0.58, 0.54, 0.32 })[index + 1]
			v:Box(vec(w, 0.17, w), frame * at(0, -index * 0.16, 0) * rot(0, 45, 0), if index % 2 == 0 then void else violet)
			v:Box(vec(w * 0.4, 0.12, w * 1.02), frame * at(0, -index * 0.16, 0) * rot(0, 45 + index * 40, 0), cyan, true)
		end
	end)
	return tip
end

-- Shop-Angel: Uhrwerk. Eine Sanduhr im Schaft, Zahnräder ringsum, oben ein grosses Zifferblatt, am Haken schwingt ein Pendel
function Shapes.Chronos(v, rod)
	local night, ivory, blue = rod.Handle, rod.Shaft, rod.Accent
	local gold, deep, sand = rgb(255, 196, 70), rgb(190, 122, 40), rgb(255, 224, 120)
	-- Zahnrad in der XY-Ebene von frame
	local function gear(frame: CFrame, radius: number, thick: number, color: Color3, teeth: number)
		hoop(v, frame, radius, teeth, radius * 0.24, thick, color, false, shade(color, 0.12))
		for index = 0, teeth - 1 do
			v:Box(vec(radius * 0.26, radius * 0.3, thick * 0.94), frame * rot(0, 0, (index + 0.5) * 360 / teeth) * at(0, radius * 1.2, 0), color)
		end
		for spoke = 0, 2 do
			v:Box(vec(radius * 2, radius * 0.2, thick * 0.6), frame * rot(0, 0, spoke * 60), shade(color, -0.12))
		end
		disc(v, frame, radius * 0.3, thick * 1.25, ivory)
	end
	-- Griff mit gewickeltem Goldband
	v:Put(0.44, 2.1, 0.44, 0, 0, 0, night)
	v:Put(0.44, 2.08, 0.44, 0, 0, 0, shade(night, 0.12), false, 0, 45)
	for index = 0, 5 do
		v:Put(0.56, 0.1, 0.56, 0, -0.85 + index * 0.32, 0, gold, false, 0, index * 20, 14)
	end
	v:Put(0.86, 0.26, 0.86, 0, 1.1, 0, gold)
	v:Put(0.86, 0.24, 0.86, 0, 1.1, 0, shade(gold, 0.2), false, 0, 45)
	-- Sanduhr mitten im Schaft
	v:Mirror(function()
		v:Path({ vec(0.62, 1.2, 0), vec(0.8, 2.2, 0), vec(0.62, 3.5, 0) }, 5, function(frame, _, _, length)
			v:Box(vec(0.15, length * 1.1, 0.2), frame, gold)
		end)
	end)
	for index = 0, 6 do -- Glas: oben und unten weit, in der Mitte eng
		local y, w = 1.45 + index * 0.31, 0.34 + math.abs(index - 3) * 0.17
		v:Put(w, 0.32, w, 0, y, 0, if index < 3 then sand elseif index < 5 then gold else rgb(206, 232, 255), true, 0, 45)
		v:Put(w * 0.96, 0.31, w * 0.96, 0, y, 0, if index < 3 then gold elseif index < 5 then sand else blue, true)
	end
	v:Put(1.5, 0.22, 0.86, 0, 3.6, 0, gold)
	v:Put(0.86, 0.2, 1.1, 0, 3.6, 0, shade(gold, 0.2))
	-- Rute: Elfenbein mit goldener Doppelspirale
	local line = { vec(0, 3.6, 0), vec(0, 5.6, 0.1), vec(0, 8.0, -0.45) }
	pole(v, line, 9, function(t)
		return 0.4 - t * 0.2
	end, function(index)
		return if index % 3 == 2 then night else ivory
	end)
	for strand = 0, 1 do
		local last = nil :: Vector3?
		for index = 0, 16 do
			local t = index / 16
			local a, r = t * math.pi * 5 + strand * math.pi, 0.4 - t * 0.18
			local spot = bezier(line, t) + vec(math.cos(a) * r, 0, math.sin(a) * r)
			if last then
				cord(v, { last, spot }, 0.09, if strand == 0 then gold else blue, strand == 1)
			end
			last = spot
		end
	end
	-- grosses Zifferblatt hinter der Rute
	local face = at(0, 6.3, 0.5)
	disc(v, face, 1.35, 0.14, night)
	disc(v, face, 1.16, 0.2, rgb(255, 236, 196), true)
	disc(v, face, 0.3, 0.44, gold)
	hoop(v, face, 1.42, 20, 0.2, 0.34, gold, false, shade(gold, 0.22))
	for hour = 0, 11 do
		local long = if hour % 3 == 0 then 0.34 else 0.18
		v:Box(vec(0.1, long, 0.3), face * rot(0, 0, hour * 30) * at(0, 1.02 - long / 2, 0), if hour % 3 == 0 then blue else night, hour % 3 == 0)
	end
	for hand = 1, 2 do -- Zeiger laufen verschieden schnell
		local long = 1.1 - hand * 0.25
		local frame = spinner(v, "Hand" .. hand, face, "Z", if hand == 1 then 0.35 else 0.06)
		for _, z in { -0.2, 0.2 } do
			v:Box(vec(0.13, long, 0.08), frame * rot(0, 0, hand * 125) * at(0, long / 2, z), blue, true)
			v:Box(vec(0.26, 0.2, 0.08), frame * rot(0, 0, hand * 125) * at(0, long * 0.8, z), blue, true)
		end
	end
	v:Group()
	v:Mirror(function() -- Flügel aus Uhrzeigern
		for index = 0, 3 do
			local frame = at(1.3, 6.5 - index * 0.3, 0.45) * rot(0, -14, -(38 + index * 24))
			v:Box(vec(0.22, 1.7 - index * 0.26, 0.12), frame * at(0, 0.8 - index * 0.13, 0), if index % 2 == 0 then gold else ivory)
			v:Spike(frame * at(0, 1.62 - index * 0.26, 0), 0.6, 0.34, if index % 2 == 0 then shade(gold, 0.2) else ivory, blue, true)
		end
	end)
	-- Zahnräder am Schaft, zwei greifen ineinander
	gear(spinner(v, "GearA", at(0.62, 4.75, -0.1), "Z", 0.12), 0.5, 0.2, gold, 9)
	gear(spinner(v, "GearB", at(-0.52, 4.3, -0.12), "Z", -0.16), 0.36, 0.22, deep, 7)
	v:Group()
	-- Rolle: Taschenuhr
	v:Put(0.22, 0.24, 0.6, 0, 0.62, -0.42, gold)
	local reel = spinner(v, "Reel", at(0, 0.6, -1.0), "X", 0.16)
	gear(reel, 0.58, 0.3, gold, 10)
	disc(v, reel, 0.42, 0.4, ivory)
	for mark = 0, 3 do
		v:Box(vec(0.09, 0.16, 0.46), reel * rot(0, 0, mark * 90) * at(0, 0.32, 0), blue, true)
	end
	v:Box(vec(0.08, 0.3, 0.5), reel * at(0, 0.13, 0), night)
	v:Group()
	-- Knauf: kleine Krone wie an einer Taschenuhr
	v:Put(0.62, 0.2, 0.62, 0, -1.12, 0, gold, false, 0, 45)
	K.Ball(v, 0, -1.48, 0, 0.62, 0.62, 0.62, blue, true)
	hoop(v, at(0, -1.5, 0), 0.52, 12, 0.13, 0.15, gold)
	v:Spike(at(0, -1.9, 0) * rot(180, 0, 0), 0.6, 0.26, deep, sand, true)
	-- schwebende Ziffern-Splitter
	K.Orbit(v, "Hours", 6.3, 2.35, 12, -0.08, rot(78, 0, 12), function(frame, index)
		v:Box(vec(0.14, if index % 3 == 0 then 0.5 else 0.3, 0.14), frame, if index % 3 == 0 then blue else sand, true)
	end)
	local tip = vec(0, 8.0, -0.6)
	v:Spike(at(0, 7.95, -0.42) * rot(-12, 0, 0), 0.9, 0.26, gold, ivory, true)
	cord(v, { vec(0, 1.2, -1.1), vec(0, 4.6, -0.75), tip }, 0.05, sand, true)
	lure(v, tip, 0.75, gold, false, function(frame) -- Pendel
		v:Box(vec(0.1, 0.5, 0.1), frame * at(0, -0.2, 0), gold)
		disc(v, frame * at(0, -0.6, 0), 0.36, 0.16, gold)
		disc(v, frame * at(0, -0.6, 0), 0.22, 0.24, blue, true)
		hook(v, frame * at(0, -0.92, 0), 0.3, ivory)
	end)
	return tip
end

return Shapes
