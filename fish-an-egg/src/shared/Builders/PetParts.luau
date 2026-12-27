--!strict
-- Gemeinsame Bauteile für Pets: runde Körper, Fell, Beine, Augen, Mäuler, Flügel.
-- Der Körperbau selbst steht je Pet in Builders/Pets/<Welt>.luau.
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
export type Look = { P: Color3, S: Color3, A: Color3, Dark: Color3, Light: Color3 }
export type Build = (v: S, look: Look) -> ()

local K = {}

local vec, rgb = Vector3.new, Color3.fromRGB
local shade, rot, noise, along = Sculpt.Shade, Sculpt.Rot, Sculpt.Noise, Sculpt.Along
local WHITE = Color3.new(1, 1, 1)
K.Bone, K.Ink, K.Mouth, K.White, K.Gold = rgb(255, 246, 222), rgb(18, 13, 26), rgb(150, 25, 45), rgb(250, 250, 255), rgb(255, 196, 60)

-- Abgerundeter Körper aus sechs gestaffelten Quadern
local ROUND = { vec(1, 0.56, 0.56), vec(0.56, 1, 0.56), vec(0.56, 0.56, 1), vec(0.85, 0.85, 0.48), vec(0.85, 0.48, 0.85), vec(0.48, 0.85, 0.85), vec(0.74, 0.74, 0.74) }
function K.Ball(v: S, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3, neon: boolean?, turn: CFrame?)
	local frame = CFrame.new(x, y, z) * (turn or CFrame.identity)
	if v.Smooth then
		v:Round(vec(sx, sy, sz) * 1.04, frame, color, neon)
		return
	end
	for index, part in ROUND do
		v:Box(vec(sx, sy, sz) * part, frame, if neon then color else shade(color, (index % 3 - 1) * 0.045), neon)
	end
end

-- Runder Schlauch entlang einer Kurve
function K.Tube(v: S, points: { Vector3 }, count: number, width: (t: number) -> number, color: (index: number, t: number) -> Color3, neon: boolean?)
	if v.Smooth then
		v:Hose(points, count, function(t)
			return width(t) * 1.03
		end, function(index, t)
			return color(index, t), neon
		end)
		return
	end
	v:Path(points, count, function(frame, t, index, length)
		local w, tone = width(t), color(index, t)
		v:Box(vec(w, length * 1.25, w * 0.72), frame, tone, neon)
		v:Box(vec(w * 0.72, length * 1.22, w), frame, if neon then tone else shade(tone, 0.05), neon)
	end)
end

-- Fell oder Federn auf einem runden Körper, Spitzen zeigen nach hinten (+Z)
function K.Coat(v: S, x: number, y: number, z: number, sx: number, sy: number, sz: number, rings: number, around: number, length: number, color: Color3, tip: Color3, lift: number, keep: ((x: number, y: number, z: number) -> boolean)?)
	local r = vec(sx, sy, sz) / 2
	for ring = 1, rings do
		local phi = math.pi * ring / (rings + 1)
		local count = math.max(4, math.round(around * math.sin(phi)))
		for index = 1, count do
			local theta = (index + ring % 2 * 0.5) / count * math.pi * 2
			local unit = vec(math.sin(phi) * math.cos(theta), math.sin(phi) * math.sin(theta), -math.cos(phi))
			if not keep or keep(unit.X, unit.Y, unit.Z) then
				local normal = (unit / r).Unit
				local back = (vec(0, 0, 1) - normal * normal.Z).Unit
				local a = math.rad(lift)
				local up = (back * math.cos(a) + normal * math.sin(a)).Unit
				local frame = CFrame.fromMatrix(vec(x, y, z) + unit * r * 0.94, back:Cross(normal).Unit, up)
				local width = math.min(length * 0.75, 2 * math.pi * math.max(r.X, r.Y) * math.sin(phi) / count * 1.1)
				local long = length * (0.85 + noise(ring, index) * 0.3)
				local tone = shade(color, (noise(index, ring) - 0.5) * 0.22)
				v:Box(vec(width, long * 0.75, 0.13), frame * CFrame.new(0, long * 0.36, 0), tone)
				v:Box(vec(width * 0.55, long * 0.34, 0.11), frame * CFrame.new(0, long * 0.85, 0), tip)
			end
		end
	end
end

-- Auge(n) auf der Vorderseite. mood: "angry", "round" (grosse Knopfaugen), "calm" (halb geschlossen), "slit"
function K.Eyes(v: S, frame: CFrame, x: number, size: number, color: Color3, mood: string, lid: Color3?)
	v.Keep = true
	for _, side in { -1, 1 } do
		local eye = frame * CFrame.new(x * side, 0, 0)
		if mood == "round" then
			v:Box(vec(size, size * 1.15, 0.12), eye, K.Ink)
			v:Box(vec(size * 1.15, size, 0.11), eye, K.Ink)
			v:Box(vec(size * 0.72, size * 0.4, 0.13), eye * CFrame.new(0, -size * 0.28, -0.02), color, true)
			v:Box(vec(size * 0.36, size * 0.36, 0.13), eye * CFrame.new(size * 0.18, size * 0.26, -0.04), WHITE, true)
			v:Box(vec(size * 0.18, size * 0.18, 0.13), eye * CFrame.new(-size * 0.24, size * 0.02, -0.04), WHITE, true)
		elseif mood == "calm" then
			v:Box(vec(size * 1.1, size * 0.8, 0.12), eye, K.Ink)
			v:Box(vec(size * 0.8, size * 0.42, 0.13), eye * CFrame.new(0, -size * 0.12, -0.03), color, true)
			v:Box(vec(size * 1.25, size * 0.4, 0.2), eye * CFrame.new(0, size * 0.32, -0.02), lid or K.Ink)
		else
			v:Box(vec(size * 1.3, size * 1.1, 0.12), eye, K.Ink)
			v:Box(vec(size, size * 0.78, 0.14), eye * CFrame.new(0, -size * 0.04, -0.03), color, true)
			v:Box(vec(size * (if mood == "slit" then 0.2 else 0.32), size * 0.78, 0.14), eye * CFrame.new(-side * size * 0.1, -size * 0.04, -0.06), K.Ink)
			if mood == "angry" then
				v:Box(vec(size * 1.65, size * 0.42, 0.32), eye * CFrame.new(0, size * 0.6, -0.05) * rot(0, 0, side * 17), lid or K.Ink)
			end
		end
	end
	v.Keep = false
end

-- Augen seitlich am Kopf (Tiere mit schmaler Schnauze)
function K.SideEyes(v: S, x: number, y: number, z: number, size: number, color: Color3, brow: Color3?)
	v.Keep = true
	v:Two(0.12, size * 1.15, size * 1.2, x, y, z, K.Ink)
	v:Two(0.15, size * 0.8, size * 0.85, x + 0.02, y, z, color, true)
	v:Two(0.17, size * 0.5, size * 0.4, x + 0.03, y, z - size * 0.08, K.Ink)
	v:Two(0.19, size * 0.25, size * 0.25, x + 0.03, y + size * 0.2, z - size * 0.2, WHITE, true)
	v.Keep = false
	if brow then
		v:Two(0.3, size * 0.4, size * 1.7, x, y + size * 0.72, z, brow, false, -14)
	end
end

-- Maul mit Zähnen; frame sitzt am Gesicht, das Maul ragt nach -Z
function K.Jaws(v: S, frame: CFrame, width: number, height: number, length: number, upper: Color3, lower: Color3, inside: Color3, teeth: number, tooth: number, open: number, glow: boolean?)
	v:Box(vec(width, height * 0.55, length * 0.62), frame * CFrame.new(0, height * 0.2, -length * 0.31), upper)
	v:Box(vec(width * 0.84, height * 0.46, length * 0.5), frame * CFrame.new(0, height * 0.16, -length * 0.75), upper)
	v:Box(vec(width * 0.5, height * 0.2, length * 0.8), frame * CFrame.new(0, height * 0.5, -length * 0.42) * rot(-5, 0, 0), shade(upper, 0.14))
	local jaw = frame * CFrame.new(0, -height * 0.12, 0) * rot(-open, 0, 0)
	v:Box(vec(width * 0.8, height * 0.14, length * 0.85), frame * CFrame.new(0, -height * 0.1, -length * 0.42), inside, glow)
	v:Box(vec(width * 0.88, height * 0.26, length * 0.92), jaw * CFrame.new(0, -height * 0.16, -length * 0.44), lower)
	v:Box(vec(width * 0.62, height * 0.1, length * 0.7), jaw * CFrame.new(0, 0, -length * 0.4), inside, glow)
	v.Keep = true
	for _, side in { -1, 1 } do
		for index = 0, teeth - 1 do
			local z = -length * (0.95 - index / teeth * 0.72)
			v:Spike(frame * CFrame.new(side * width * (if z < -length * 0.6 then 0.38 else 0.46), -height * 0.04, z) * rot(180, 0, 0), if index == 0 then tooth * 1.5 else tooth, tooth * 0.55, K.Bone)
			if index < teeth - 1 then
				v:Spike(jaw * CFrame.new(side * width * 0.38, -height * 0.05, z * 0.92), tooth * (if index == 0 then 1.1 else 0.7), tooth * 0.45, K.Bone)
			end
		end
	end
	v.Keep = false
end

-- Bein mit Knie. foot: "paw", "hoof", "bird", "stump"
function K.Leg(v: S, name: string, hip: Vector3, foot: Vector3, knee: number, thick: number, thin: number, color: Color3, low: Color3, kind: string, nail: Color3)
	v:Group(name, CFrame.new(hip))
	local bend = (hip + foot) / 2 + vec(0, 0, knee)
	K.Tube(v, { hip, bend }, 2, function(t)
		return thick - (thick - thin) * t * 0.6
	end, function()
		return color
	end)
	K.Tube(v, { bend, foot + vec(0, 0.25, 0) }, 2, function(t)
		return thin * (1.12 - t * 0.12)
	end, function()
		return low
	end)
	local x, z = foot.X, foot.Z
	if kind == "hoof" then
		v:Put(thin * 1.35, 0.34, thin * 1.5, x, 0.17, z - 0.06, nail)
		v:Put(0.08, 0.36, 0.2, x, 0.17, z - thin * 0.78, K.Ink)
	elseif kind == "stump" then
		v:Put(thin * 1.25, 0.4, thin * 1.3, x, 0.2, z, low)
		for toe = -1, 1 do
			v:Put(thin * 0.32, 0.26, 0.18, x + toe * thin * 0.4, 0.14, z - thin * 0.66, nail)
		end
	elseif kind == "bird" then
		for toe = -1, 1 do
			v:Box(vec(thin * 0.55, 0.18, thin * 2.2), CFrame.new(x, 0.1, z) * rot(0, toe * -28, 0) * CFrame.new(0, 0, -thin * 0.9), low)
			v:Spike(CFrame.new(x, 0.12, z) * rot(0, toe * -28, 0) * CFrame.new(0, 0, -thin * 1.9) * rot(-105, 0, 0), thin, thin * 0.5, nail)
		end
		v:Spike(CFrame.new(x, 0.12, z + 0.1) * rot(105, 0, 0), thin * 1.4, thin * 0.5, nail)
	else
		v:Put(thin * 1.35, 0.36, thin * 1.75, x, 0.19, z - thin * 0.25, low)
		for toe = -1, 1 do
			v:Put(thin * 0.38, 0.26, 0.26, x + toe * thin * 0.42, 0.16, z - thin * 1.15, shade(low, 0.12))
			v:Spike(CFrame.new(x + toe * thin * 0.42, 0.12, z - thin * 1.24) * rot(-110, 0, 0), thin * 0.45, thin * 0.26, nail)
		end
	end
	v:Group()
end

-- Vier gleiche Beine
function K.FourLegs(v: S, x: number, top: number, front: number, back: number, thick: number, thin: number, color: Color3, low: Color3, kind: string, nail: Color3)
	for _, side in { -1, 1 } do
		K.Leg(v, if side < 0 then "LegFL" else "LegFR", vec(x * side, top, front), vec(x * side * 1.05, 0, front - 0.05), -0.08, thick, thin, color, low, kind, nail)
		K.Leg(v, if side < 0 then "LegBL" else "LegBR", vec(x * side, top, back), vec(x * side * 1.05, 0, back + 0.1), 0.22, thick * 1.1, thin, color, low, kind, nail)
	end
end

-- Insekten- oder Spinnenbein: spitz, Knie oben
function K.BugLeg(v: S, name: string, hip: Vector3, knee: Vector3, tip: Vector3, width: number, color: Color3, nail: Color3, neon: boolean?)
	v:Group(name, CFrame.new(hip))
	K.Tube(v, { hip, knee }, 2, function()
		return width
	end, function(index)
		return shade(color, index * 0.06)
	end)
	v:Box(Vector3.one * width * 1.35, CFrame.new(knee) * rot(0, 0, 45), nail, neon)
	K.Tube(v, { knee, knee:Lerp(tip, 0.55) + (knee - hip) * 0.12, tip }, 4, function(t)
		return width * (0.95 - t * 0.6)
	end, function(_, t)
		return if t > 0.7 then nail else color
	end)
	v:Group()
end

-- Horn, Geweihstange, Stosszahn oder Tentakel, wird zur Spitze dünner und kann dort leuchten
function K.Horn(v: S, points: { Vector3 }, count: number, thick: number, thin: number, color: Color3, second: Color3, tip: Color3, neon: boolean?)
	if v.Smooth then
		v:Hose(points, count, function(t)
			return (thick + (thin - thick) * t) * 1.08
		end, function(index, t)
			local last = t > 0.78
			return if last then tip elseif index % 2 == 0 then color else second, neon and last
		end)
		return
	end
	v:Path(points, count, function(frame, t, index, length)
		local width = thick + (thin - thick) * t
		local last = t > 0.78
		v:Box(vec(width, length * 1.25, width), frame, if last then tip elseif index % 2 == 0 then color else second, neon and last)
	end)
end

-- Stachelreihe entlang einer Kurve; Neigung nach hinten in Grad
function K.Ridge(v: S, points: { Vector3 }, count: number, length: (t: number) -> number, width: number, color: Color3, tip: Color3, neon: boolean?, lean: number?)
	for index = 0, count - 1 do
		local t = if count == 1 then 0.5 else index / (count - 1)
		v:Spike(CFrame.new(Sculpt.Bezier(points, t)) * rot(lean or 30, 0, 0), length(t), width, color, tip, neon)
	end
end

-- Kristallgruppen, Wuchsrichtung ist +Y jedes Rahmens
function K.Crystals(v: S, spots: { CFrame }, size: number, color: Color3)
	for index, spot in spots do
		local tall = size * (0.8 + noise(index, 5) * 0.5)
		v:Box(vec(size * 0.34, tall, size * 0.34), spot * CFrame.new(0, tall / 2, 0) * rot(0, 45, 0), shade(color, 0.12))
		v:Spike(spot * CFrame.new(0, tall, 0), size * 0.5, size * 0.34, shade(color, 0.35), shade(color, 0.6), true)
		v:Spike(spot * rot(24, index * 70, 18), tall * 0.75, size * 0.22, color, shade(color, 0.5), true)
	end
end

-- Hut oder Kuppel aus flacher werdenden Schichten
function K.Dome(v: S, frame: CFrame, radius: number, height: number, color: Color3, under: Color3?, glow: boolean?)
	local layers = math.max(4, math.round(height / 0.24))
	if v.Smooth then
		v:Round(vec(radius * 2.05, height * 1.5, radius * 2.05), frame * CFrame.new(0, height * 0.28, 0), color)
		v:Round(vec(radius * 1.5, height * 1.2, radius * 1.5), frame * CFrame.new(0, height * 0.47, 0), shade(color, 0.12))
	end
	for layer = 0, if v.Smooth then -1 else layers - 1 do
		local r = radius * math.sqrt(1 - (layer / layers) ^ 2)
		for turn = 0, 2 do
			v:Box(vec(r * 1.76, height / layers * 1.1 + turn * 0.004, r * 1.02), frame * CFrame.new(0, (layer + 0.5) * height / layers, 0) * rot(0, turn * 60, 0), shade(color, layer / layers * 0.2 - 0.08))
		end
	end
	if under then
		for index = 0, 17 do
			v:Box(vec(0.11, 0.12, radius * 0.6), frame * CFrame.new(0, -0.05, 0) * rot(0, index * 20, 0) * CFrame.new(0, 0, -radius * 0.6), under, glow and index % 2 == 0)
		end
	end
end

-- Schwinge aus drei Federlagen. from/to: Winkel der Federn am Körper und an der Spitze (0 = oben, 90 = aussen)
function K.FeatherWing(v: S, arm: { Vector3 }, from: number, to: number, long: number, colors: { Color3 }, tip: Color3, neon: boolean?, count: number?)
	v:Group("WingR", CFrame.new(arm[1]))
	local feathers = count or 14
	for layer = 0, 2 do
		local number = feathers - layer * 2
		for index = 0, number - 1 do
			local t = index / (number - 1)
			local spot = Sculpt.Bezier(arm, 0.08 + t * 0.92)
			local size = long * (if layer == 0 then 0.6 + t * 0.4 elseif layer == 1 then 0.42 + t * 0.2 else 0.27 + t * 0.06) + noise(index, layer) * 0.14
			local color = colors[layer + 1]
			v:Feather(CFrame.new(spot + vec(0, 0, 0.2 - layer * 0.18)) * rot(0, 0, -(from + (to - from) * t)) * rot(0, 14, 0), size, long * 0.135, if index % 2 == 0 then color else shade(color, 0.12), if layer == 0 then tip else shade(color, 0.35), neon and layer == 0)
		end
	end
	v:Path(arm, 7, function(frame, t, index, length)
		local width = long * (0.18 - t * 0.08)
		v:Box(vec(width, length * 1.25, width), frame * CFrame.new(0, 0, -0.16), if index % 2 == 0 then colors[3] else shade(colors[3], -0.12))
	end)
	v:MirrorGroup("WingL")
	v:Group()
end

-- Drachen- oder Dämonenflügel mit Flughaut
function K.BatWing(v: S, shoulder: Vector3, wrist: Vector3, reach: number, from: number, to: number, skin: Color3, edge: Color3, bone: Color3, tip: Color3, neon: boolean?)
	v:Group("WingR", CFrame.new(shoulder))
	v:Path({ shoulder, shoulder:Lerp(wrist, 0.45) + vec(0, reach * 0.2, 0), wrist }, 5, function(frame, t, index, length)
		local width = reach * (0.15 - t * 0.04)
		v:Box(vec(width, length * 1.2, width), frame, if index % 2 == 0 then bone else shade(bone, 0.12))
	end)
	v:Spike(CFrame.new(wrist) * rot(-10, 0, 8), reach * 0.35, reach * 0.11, bone, tip, neon)
	v:Fan(CFrame.new(wrist) * rot(0, 12, 0), from, to, 24, function(t)
		return reach * (1 - 0.17 * t + math.sin(t * math.pi) * 0.07)
	end, skin, edge, bone, tip, 4, neon)
	for index = 0, 5 do
		local t = index / 5
		local top = shoulder:Lerp(wrist, t) + vec(0, 0.2, 0.1)
		local long = reach * (0.4 + t * 0.42)
		v:Box(vec(reach * 0.13, long, 0.09), CFrame.new(top - vec(0, long / 2, -0.05)), shade(skin, -0.1 - index % 2 * 0.08))
	end
	v:MirrorGroup("WingL")
	v:Group()
end

-- Bild aus Pixeln in der XY-Ebene von `frame`; paint liefert je Zelle Farbe und Leuchten oder nil
function K.Pixels(v: S, frame: CFrame, columns: number, rows: number, cell: number, thick: number, paint: (x: number, y: number) -> (Color3?, boolean?))
	for x = 0, columns - 1 do
		local start, tone, glow = 0, nil :: Color3?, false
		for y = 0, rows do
			local color, neon = nil :: Color3?, nil :: boolean?
			if y < rows then
				color, neon = paint(x, y)
			end
			if color ~= tone or (neon == true) ~= glow then
				if tone then
					v:Box(vec(cell * 1.01, (y - start) * cell, thick), frame * CFrame.new((x + 0.5) * cell, (start + y) / 2 * cell, 0), tone, glow)
				end
				start, tone, glow = y, color, neon == true
			end
		end
	end
end

-- Flamme aus Würfeln, die nach oben kleiner und heller werden
function K.Flame(v: S, x: number, y: number, z: number, size: number, low: Color3, high: Color3)
	for index = 0, 6 do
		local t = index / 6
		v:Box(Vector3.one * size * (0.62 - t * 0.44), CFrame.new(x + (noise(index, x) - 0.5) * size * 0.35, y + t * size * 1.25, z + (noise(index, z) - 0.5) * size * 0.35) * rot(index * 20, index * 40, 0), low:Lerp(high, t), true)
	end
end

-- Gruppe von Dingen, die um das Pet kreisen; build bekommt für jedes den Rahmen
function K.Orbit(v: S, name: string, y: number, radius: number, count: number, spin: number, tilt: CFrame, build: (frame: CFrame, index: number) -> ())
	local center = CFrame.new(0, y, 0) * tilt
	v:Group("Orbit" .. name, center, spin)
	for index = 1, count do
		build(center * CFrame.Angles(0, index / count * math.pi * 2, 0) * CFrame.new(0, 0, -radius), index)
	end
	v:Group()
end

-- Kragen aus Plättchen rund um die Y-Achse von frame, hängt nach unten
function K.Ruff(v: S, frame: CFrame, rx: number, rz: number, count: number, length: number, color: Color3, tip: Color3, flare: number, neon: boolean?)
	for index = 0, count - 1 do
		local angle = index / count * math.pi * 2
		local spot = frame * CFrame.new(math.sin(angle) * rx, 0, -math.cos(angle) * rz) * CFrame.Angles(0, -angle, 0) * rot(180 - flare, 0, 0)
		local long = length * (0.85 + noise(index, count) * 0.3)
		local width = math.max(rx, rz) * 6.6 / count
		v:Box(vec(width, long * 0.65, 0.16), spot * CFrame.new(0, long * 0.32, 0), if index % 2 == 0 then color else shade(color, -0.12))
		v:Box(vec(width * 0.62, long * 0.42, 0.14), spot * CFrame.new(0, long * 0.78, 0), tip, neon and index % 2 == 0)
	end
end

K.Along = along
return K
