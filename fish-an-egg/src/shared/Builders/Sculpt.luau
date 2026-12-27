--!strict
-- Baukasten für fein gebaute Figuren (Pets, Eier). Eine Figur ist eine Liste von Gruppen (Körper, Kopf,
-- Flügel ...), jede Gruppe eine Liste von Quadern. Creature.luau macht daraus ein Roblox-Modell.
-- Mit Smooth entstehen runde Formen statt Quader (für die Grossaufnahme beim Schlüpfen).
-- Vorne ist -Z, rechts ist +X.
local Sculpt = {}
Sculpt.__index = Sculpt

export type Piece = { Size: Vector3, At: CFrame, Color: Color3, Neon: boolean, Keep: boolean, Round: ("Ball" | "Rod")? }
export type Group = { Name: string, Pivot: CFrame, Spin: number, Pieces: { Piece } }
type Fields = { Groups: { Group }, Current: Group, Keep: boolean, Smooth: boolean, Rough: boolean }
export type Sculpt = typeof(setmetatable({} :: Fields, Sculpt))

local vec = Vector3.new
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.fromRGB(16, 12, 26)

function Sculpt.Shade(color: Color3, amount: number): Color3
	return color:Lerp(if amount > 0 then WHITE else BLACK, math.abs(amount))
end

function Sculpt.Rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Gleichmässig gestreute, aber immer gleiche Zahl von 0 bis 1
function Sculpt.Noise(a: number, b: number, c: number?): number
	local value = math.sin(a * 127.1 + b * 311.7 + (c or 0) * 74.7) * 43758.5453
	return value - math.floor(value)
end

-- Rahmen, dessen Y-Achse entlang `direction` zeigt
function Sculpt.Along(position: Vector3, direction: Vector3): CFrame
	local up = direction.Unit
	local side = if math.abs(up.X) > 0.95 then vec(0, 0, 1) else vec(1, 0, 0)
	local right = (side - up * side:Dot(up)).Unit
	return CFrame.fromMatrix(position, right, up)
end

-- Punkt auf einer Bézier-Kurve mit beliebig vielen Stützpunkten
function Sculpt.Bezier(points: { Vector3 }, t: number): Vector3
	local list = table.clone(points)
	for last = #list - 1, 1, -1 do
		for index = 1, last do
			list[index] = list[index]:Lerp(list[index + 1], t)
		end
	end
	return list[1]
end

-- rough: glatt, aber mit weniger Teilen (Pets in der Ferne)
function Sculpt.new(smooth: boolean?, rough: boolean?): Sculpt
	local body: Group = { Name = "Body", Pivot = CFrame.identity, Spin = 0, Pieces = {} }
	return setmetatable({ Groups = { body }, Current = body, Keep = false, Smooth = smooth == true, Rough = rough == true } :: Fields, Sculpt)
end

-- Beginnt eine bewegliche Gruppe; ohne Drehpunkt geht es an der Gruppe dieses Namens weiter, ohne Namen am Körper.
-- Mit Spin dreht sich die Gruppe um die Y-Achse ihres Drehpunkts (Umdrehungen pro Sekunde).
function Sculpt.Group(self: Sculpt, name: string?, pivot: CFrame?, spin: number?)
	if name and pivot then
		self.Current = { Name = name, Pivot = pivot, Spin = spin or 0, Pieces = {} }
		table.insert(self.Groups, self.Current)
	else
		self.Current = self.Groups[1]
		for _, group in self.Groups do
			if group.Name == name then
				self.Current = group
			end
		end
	end
end

function Sculpt.Box(self: Sculpt, size: Vector3, at: CFrame, color: Color3, neon: boolean?)
	if self.Smooth then -- etwas grösser, weil einer Kugel die Ecken fehlen
		self:Round(size * 1.2, at, color, neon)
		return
	end
	table.insert(self.Current.Pieces, { Size = size, At = at, Color = color, Neon = neon == true, Keep = self.Keep })
end

-- Ellipsoid, nur in glatten Figuren
function Sculpt.Round(self: Sculpt, size: Vector3, at: CFrame, color: Color3, neon: boolean?)
	table.insert(self.Current.Pieces, { Size = size, At = at, Color = color, Neon = neon == true, Keep = self.Keep, Round = "Ball" })
end

-- Runder Stab entlang +Y, nur in glatten Figuren
function Sculpt.Rod(self: Sculpt, width: number, length: number, at: CFrame, color: Color3, neon: boolean?)
	table.insert(self.Current.Pieces, { Size = vec(length, width, width), At = at * Sculpt.Rot(0, 0, 90), Color = color, Neon = neon == true, Keep = self.Keep, Round = "Rod" })
end

-- Glatter Schlauch: kurze Stäbe, an beiden Enden abgerundet; `look` liefert Farbe und Leuchten
function Sculpt.Hose(self: Sculpt, points: { Vector3 }, count: number, width: (t: number) -> number, look: (index: number, t: number) -> (Color3, boolean?))
	local fine = if self.Rough then 1 else 3
	self:Path(points, count * fine, function(at, t, index, length)
		local wide = width(t)
		local color, neon = look(math.ceil(index / fine), t)
		self:Rod(wide, length + wide * (if self.Rough then 0.3 else 0.12), at, color, neon)
		if index == 1 or index == count * fine then
			self:Round(vec(wide, wide * 0.8, wide), at * CFrame.new(0, if index == 1 then -length / 2 else length / 2, 0), color, neon)
		end
	end)
end

-- Kurzform: Grösse, Mitte, Farbe, leuchtend?, Drehung in Grad
function Sculpt.Put(self: Sculpt, sx: number, sy: number, sz: number, x: number, y: number, z: number, color: Color3, neon: boolean?, rx: number?, ry: number?, rz: number?)
	self:Box(vec(sx, sy, sz), CFrame.new(x, y, z) * Sculpt.Rot(rx or 0, ry or 0, rz or 0), color, neon)
end

-- Wie Put, aber links und rechts
function Sculpt.Two(self: Sculpt, sx: number, sy: number, sz: number, x: number, y: number, z: number, color: Color3, neon: boolean?, rx: number?, ry: number?, rz: number?)
	self:Both(vec(sx, sy, sz), CFrame.new(x, y, z) * Sculpt.Rot(rx or 0, ry or 0, rz or 0), color, neon)
end

local function mirrored(at: CFrame): CFrame
	local x, y, z, a, b, c, d, e, f, g, h, i = at:GetComponents()
	return CFrame.new(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
end

-- Quader auf beiden Seiten
function Sculpt.Both(self: Sculpt, size: Vector3, at: CFrame, color: Color3, neon: boolean?)
	self:Box(size, at, color, neon)
	self:Box(size, mirrored(at), color, neon)
end

-- Führt `build` aus und spiegelt alles, was dabei entsteht, auf die andere Seite
function Sculpt.Mirror(self: Sculpt, build: () -> ())
	local pieces = self.Current.Pieces
	local first = #pieces + 1
	build()
	for index = first, #pieces do
		local copy = table.clone(pieces[index])
		copy.At = mirrored(copy.At)
		table.insert(pieces, copy)
	end
end

-- Spiegelt die aktuelle Gruppe als neue Gruppe (rechter Flügel -> linker Flügel)
function Sculpt.MirrorGroup(self: Sculpt, name: string)
	local source = self.Current
	self:Group(name, mirrored(source.Pivot))
	for _, piece in source.Pieces do
		local copy = table.clone(piece)
		copy.At = mirrored(piece.At)
		table.insert(self.Current.Pieces, copy)
	end
end

-- Stachel/Zahn/Kralle: wird entlang +Y stufig dünner
function Sculpt.Spike(self: Sculpt, at: CFrame, length: number, width: number, color: Color3, tip: Color3?, neon: boolean?)
	if self.Smooth then
		self:Round(vec(width * 1.25, length * 1.3, width * 1.25), at * CFrame.new(0, length * 0.33, 0), color, neon and tip == nil)
		if tip then
			self:Round(vec(width * 0.72, length * 0.8, width * 0.72), at * CFrame.new(0, length * 0.66, 0), tip, neon)
		end
		return
	end
	local steps = if length < 0.45 then 2 elseif length < 1.1 then 3 else 4
	local part = length / steps
	for index = 0, steps - 1 do
		local size = width * (1 - index / steps * 0.85)
		local last = index == steps - 1
		self:Box(vec(size, part * 1.12, size), at * CFrame.new(0, (index + 0.5) * part, 0) * CFrame.Angles(0, math.pi / 4, 0), if last then tip or color else color, neon and (last or tip == nil))
	end
end

-- Feder entlang +Y, flach in der XY-Ebene, mit dunklem Kiel und farbiger Spitze
function Sculpt.Feather(self: Sculpt, at: CFrame, length: number, width: number, color: Color3, tip: Color3, neon: boolean?)
	if self.Smooth then
		self:Round(vec(width * 1.25, length * 1.05, 0.16), at * CFrame.new(0, length * 0.46, 0), color)
		self:Round(vec(width * 0.9, length * 0.5, 0.15), at * CFrame.new(0, length * 0.76, 0), tip, neon)
		self:Round(vec(width * 0.2, length * 0.8, 0.24), at * CFrame.new(0, length * 0.42, 0), Sculpt.Shade(color, 0.3))
		return
	end
	self:Box(vec(width * 0.7, length * 0.3, 0.1), at * CFrame.new(0, length * 0.14, 0), Sculpt.Shade(color, -0.18))
	self:Box(vec(width, length * 0.5, 0.13), at * CFrame.new(0, length * 0.45, 0), color)
	self:Box(vec(width * 0.22, length * 0.72, 0.2), at * CFrame.new(0, length * 0.42, 0), Sculpt.Shade(color, 0.3))
	self:Box(vec(width * 0.72, length * 0.22, 0.12), at * CFrame.new(0, length * 0.78, 0), color:Lerp(tip, 0.55))
	self:Box(vec(width * 0.4, length * 0.16, 0.11), at * CFrame.new(0, length * 0.93, 0), tip, neon)
end

-- Folge von Quadern entlang einer Kurve; `each` bekommt Rahmen, Fortschritt 0-1, Nummer und Länge
function Sculpt.Path(_self: Sculpt, points: { Vector3 }, count: number, each: (at: CFrame, t: number, index: number, length: number) -> ())
	for index = 1, count do
		local from, to = Sculpt.Bezier(points, (index - 1) / count), Sculpt.Bezier(points, index / count)
		each(Sculpt.Along((from + to) / 2, to - from), (index - 0.5) / count, index, (to - from).Magnitude)
	end
end

-- Fächer dünner Strahlen (Flughaut, Flosse, Kragen) aus der Mitte von `at`, Winkel gegen +Y im Uhrzeigersinn
function Sculpt.Fan(self: Sculpt, at: CFrame, from: number, to: number, count: number, length: (t: number) -> number, inner: Color3, outer: Color3, bone: Color3, tip: Color3, every: number, neon: boolean?)
	local step = math.rad(math.abs(to - from)) / count
	for index = 0, count do
		local t = index / count
		local isBone = index % every == 0
		local reach = length(t) * (if isBone then 1.08 else 0.9 - 0.07 * math.abs((index % every) - every / 2))
		local ray = at * Sculpt.Rot(0, 0, -(from + (to - from) * t))
		if self.Smooth then
			self:Round(vec(reach * step * 2.6, reach * 1.1, 0.13), ray * CFrame.new(0, reach * 0.5, 0), inner:Lerp(outer, 0.35))
			self:Round(vec(reach * step * 2.4, reach * 0.5, 0.15), ray * CFrame.new(0, reach * 0.78, 0), outer)
		end
		for ring = 0, if self.Smooth then -1 else 3 do
			local a, b = reach * ring / 4, reach * (ring + 1) / 4
			local color = inner:Lerp(outer, ring / 3)
			self:Box(vec(b * step * 1.12, b - a + 0.02, 0.09), ray * CFrame.new(0, (a + b) / 2, 0), color, false)
		end
		if isBone then
			self:Box(vec(0.17, reach, 0.2), ray * CFrame.new(0, reach / 2, 0), bone)
			self:Spike(ray * CFrame.new(0, reach * 0.97, 0), reach * 0.16 + 0.12, 0.17, tip, tip, neon)
		else
			self:Box(vec(reach * step * 0.8, reach * 0.09, 0.11), ray * CFrame.new(0, reach * 1.02, 0), tip, neon)
		end
	end
end

-- Ring aus kleinen Würfeln in der XZ-Ebene von `at`
function Sculpt.Dots(self: Sculpt, at: CFrame, radius: number, count: number, size: number, color: Color3, neon: boolean, big: number?, bigColor: Color3?)
	for index = 0, count - 1 do
		local spot = at * CFrame.Angles(0, index / count * math.pi * 2, 0) * CFrame.new(0, 0, -radius)
		local isBig = big ~= nil and index % big == 0
		self:Box(Vector3.one * (if isBig then size * 2.3 else size), spot, if isBig then bigColor or color else color, neon)
	end
end

-- Verschiebt die ganze Figur um `offset` und vergrössert sie dann um den Ursprung
function Sculpt.Scale(self: Sculpt, factor: number, offset: Vector3): Sculpt
	for _, group in self.Groups do
		group.Pivot = CFrame.new((group.Pivot.Position + offset) * factor) * group.Pivot.Rotation
		for _, piece in group.Pieces do
			piece.Size *= factor
			piece.At = CFrame.new((piece.At.Position + offset) * factor) * piece.At.Rotation
		end
	end
	return self
end

return Sculpt
