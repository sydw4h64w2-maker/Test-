--!strict
-- Werkzeugkasten für die Schlüpf-Filme: Formen, Landschaft aus Dreiecken, Tunnel, Himmel, Nebel, Funken, Kamera.
-- Alle Stellen sind relativ zum Ursprung des Films. Ei, Umrisse und Pet gelten nur für das Bild, in dem sie gesetzt werden.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShowBuilder = require(ReplicatedStorage.Shared.Builders.ShowBuilder)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local WHITE = rgb(255, 255, 255)
local DOME = 300

export type Look = { Neon: boolean?, Fade: number?, Mat: Enum.Material?, Shine: number?, Shadow: boolean? }
export type Shot = {
	Weight: number, -- Anteil an der Filmlänge
	From: number?, -- erst ab dieser Stufe (1 bis 7) zu sehen
	Guess: boolean?, -- "1 ZU ???" einblenden
	Say: boolean?, -- Spruch der Welt einblenden
	Start: (() -> ())?,
	Step: (p: number, t: number) -> (), -- p: 0 bis 1, t: Sekunden seit Filmbeginn
}
export type Film = {
	Glow: Color3,
	Say: string,
	Stand: CFrame, -- hier steht das Pet am Ende
	Shots: { Shot }, -- in der letzten Einstellung ist das Pet schon da
	View: (t: number) -> (number, number), -- Schlussbild: Kamera seitlich und in der Höhe (Winkel)
	Light: number?, -- 0 bis 1: wie hell der Schatten ist, für Filme am Tag
	Rays: boolean?, -- Lichtstrahlen hinter dem Pet
	Pose: ((t: number) -> CFrame)?, -- wie sich das Pet am Ende bewegt
	Idle: ((t: number, color: Color3) -> ())?, -- was am Ende in der Welt weiterläuft
}

local Kit = {}
Kit.__index = Kit
Kit.White = WHITE

export type Kit = typeof(setmetatable({} :: {
	Folder: Folder, Into: Instance, Origin: CFrame, Time: number,
	Eye: CFrame, Fov: number, Shake: number,
	EggAt: CFrame?, PetAt: CFrame?, Ghosts: { { Who: number, At: CFrame, Scale: number } },
	Dome: Model?, Bands: { { Part: BasePart, Share: number } }, Stars: { BasePart }, DomeKey: string,
	Boom: any, Random: Random,
	Subject: string, -- nur im Boss-Film: Id des Bosses
}, Kit))

---------------------------------------------------------------- Rechnen

function Kit.Smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Teilstück eines Fortschritts: 0 vor `from`, 1 nach `to`
function Kit.Part01(p: number, from: number, to: number): number
	return math.clamp((p - from) / (to - from), 0, 1)
end

function Kit.Mix(a: number, b: number, x: number): number
	return a + (b - a) * x
end

-- 0 -> 1 mit kleinem Überschwung
function Kit.Back(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 + 2.4 * (x - 1) ^ 3 + 1.4 * (x - 1) ^ 2
end

-- Weicher Weg durch alle Punkte
function Kit.Curve(points: { Vector3 }, p: number): Vector3
	local at = math.clamp(p, 0, 1) * (#points - 1)
	local index = math.min(math.floor(at), #points - 2) + 1
	local x = at - (index - 1)
	local b, c = points[index], points[index + 1]
	local a, d = points[index - 1] or b * 2 - c, points[index + 2] or c * 2 - b
	return (b * 2 + (c - a) * x + (a * 2 - b * 5 + c * 4 - d) * x * x + (b * 3 - a - c * 3 + d) * x * x * x) * 0.5
end

-- Ruhiges Rauschen, 0 bis 1
function Kit.Noise(x: number, y: number): number
	return math.clamp(0.5 + math.sin(x * 1.7 + math.sin(y * 1.3) * 1.9) * 0.27 + math.sin(y * 2.3 - x * 0.8 + 1.7) * 0.23, 0, 1)
end

function Kit.Shade(color: Color3, amount: number): Color3
	return if amount < 0 then color:Lerp(WHITE, -amount) else color:Lerp(Color3.new(), amount)
end

---------------------------------------------------------------- Aufbau

function Kit.new(origin: CFrame, name: string): Kit
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return setmetatable({
		Folder = folder, Into = folder :: Instance, Origin = origin, Time = 0, Eye = cf(), Fov = 60, Shake = 0, EggAt = nil :: CFrame?, PetAt = nil :: CFrame?, Ghosts = {},
		Dome = nil :: Model?, Bands = {}, Stars = {}, DomeKey = "", Boom = nil :: any, Random = Random.new(5), Subject = "",
	}, Kit) :: any
end

local function finish(self: Kit, part: BasePart, at: CFrame, color: Color3, look: Look?): any
	local info: Look = look or {}
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = if info.Shadow ~= nil then info.Shadow else not info.Neon and (info.Fade or 0) < 0.3
	part.CFrame = self.Origin * at
	part.Color = color
	part.Material = if info.Neon then Enum.Material.Neon else info.Mat or Enum.Material.SmoothPlastic
	part.Transparency = info.Fade or 0
	part.Reflectance = info.Shine or 0
	part.Parent = self.Into
	return part
end

function Kit.Box(self: Kit, size: Vector3, at: CFrame, color: Color3, look: Look?): any
	local part = Instance.new("Part")
	part.Size = size
	return finish(self, part, at, color, look)
end

-- Kugel oder Ellipsoid
function Kit.Ball(self: Kit, size: Vector3, at: CFrame, color: Color3, look: Look?): any
	local part = Instance.new("Part")
	part.Size = size
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return finish(self, part, at, color, look)
end

-- Runder Stab entlang Y
function Kit.Rod(self: Kit, width: number, length: number, at: CFrame, color: Color3, look: Look?): any
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = vec(length, width, width)
	return finish(self, part, at * turn(0, 0, PI / 2), color, look)
end

-- Stab zwischen zwei Punkten
function Kit.Bar(self: Kit, a: Vector3, b: Vector3, width: number, color: Color3, look: Look?): any
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = vec((b - a).Magnitude, width, width)
	local up = if math.abs((b - a).Unit.Y) > 0.98 then vec(0, 0, 1) else vec(0, 1, 0)
	return finish(self, part, CFrame.lookAt((a + b) / 2, b, up) * turn(0, PI / 2, 0), color, look)
end

-- Dreieck aus zwei Keilen
function Kit.Tri(self: Kit, a: Vector3, b: Vector3, c: Vector3, color: Color3, look: Look?)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 0.01 then
		return
	end
	local right = cross.Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local height = math.abs(ab:Dot(up))
	for side = 0, 1 do
		local edge = if side == 0 then ab else ac
		local width = math.abs(edge:Dot(back))
		if width > 0.02 then
			local wedge = Instance.new("WedgePart")
			wedge.Size = vec(0.3, height, width)
			local spot = (a + (if side == 0 then b else c)) / 2
			finish(self, wedge, if side == 0 then CFrame.fromMatrix(spot, right, up, back) else CFrame.fromMatrix(spot, -right, up, -back), color, look)
		end
	end
end

-- Gelände oder Röhre: Netz aus nx mal ny Feldern. tone bekommt Feld und Mitte
function Kit.Sheet(self: Kit, nx: number, ny: number, point: (i: number, j: number) -> Vector3, tone: (i: number, j: number, center: Vector3) -> Color3, look: Look?)
	local old: { Vector3 } = {}
	for i = 0, nx do
		local row: { Vector3 } = {}
		for j = 0, ny do
			row[j] = point(i, j)
		end
		if i > 0 then
			for j = 1, ny do
				local a, b, c, d = old[j - 1], old[j], row[j], row[j - 1]
				self:Tri(a, b, c, tone(i, j, (a + b + c) / 3), look)
				self:Tri(a, c, d, tone(i, j + 0.5, (a + c + d) / 3), look)
			end
		end
		old = row
	end
end

-- Röhre entlang eines Wegs, man sieht sie von innen
function Kit.Tube(self: Kit, path: { Vector3 }, rings: number, sides: number, radius: (share: number, side: number) -> number, tone: (i: number, j: number, center: Vector3) -> Color3, look: Look?)
	self:Sheet(rings, sides, function(i, j)
		local share = i / rings
		local spot = Kit.Curve(path, share)
		local ahead = Kit.Curve(path, share + 0.01) - Kit.Curve(path, share - 0.01)
		local frame = CFrame.lookAt(spot, spot + ahead, if math.abs(ahead.Unit.Y) > 0.95 then vec(0, 0, 1) else vec(0, 1, 0))
		return (frame * turn(0, 0, j % sides / sides * 2 * PI) * cf(0, radius(share, j % sides), 0)).Position
	end, tone, look)
end

-- Ring um die Achse nach vorn; tone bekommt das Stück 0 bis n - 1
function Kit.Ring(self: Kit, at: CFrame, radius: number, thick: number, n: number, tone: (index: number) -> Color3, look: Look?)
	local step = 2 * PI / n
	for index = 0, n - 1 do
		self:Rod(thick, 2 * radius * math.tan(step / 2) + thick * 0.35, at * turn(0, 0, index * step) * cf(0, radius, 0) * turn(0, 0, PI / 2), tone(index), look)
	end
end

-- Bauschige Wolke aus mehreren Kugeln, unten flacher und dunkler
function Kit.Cloud(self: Kit, at: Vector3, size: number, light: Color3, dark: Color3)
	for index = 0, 6 do
		local a = index * 2.4
		local r = if index == 0 then 0 else 0.42
		local ball = size * (if index == 0 then 1 else self.Random:NextNumber(0.5, 0.78))
		local lift = if index == 0 then 0.12 else self.Random:NextNumber(-0.12, 0.1)
		self:Ball(vec(ball, ball * 0.8, ball), cf(at + vec(math.cos(a) * r, lift, math.sin(a) * r) * size), dark:Lerp(light, math.clamp(0.55 + lift * 3.4, 0, 1)), { Neon = true, Shadow = false })
	end
end

-- Baut alles aus `build` als ein Stück, das sich mit Put bewegen lässt
function Kit.Model(self: Kit, build: () -> ()): any
	local model = Instance.new("Model")
	local before = self.Into
	self.Into = model
	local root = self:Box(vec(0.2, 0.2, 0.2), cf(), WHITE, { Fade = 1, Shadow = false })
	model.PrimaryPart = root
	build()
	self.Into = before
	model.Parent = before
	return model
end

-- Fein gebaute Kulisse aus ShowBuilder, scale 1 ist etwa 10 hoch
function Kit.Prop(self: Kit, world: string, kind: string, scale: number, at: CFrame): any
	local model = ShowBuilder.Build(world, kind, scale)
	model:PivotTo(self.Origin * at)
	model.Parent = self.Into
	return model
end

function Kit.Put(self: Kit, item: any, at: CFrame)
	if item:IsA("BasePart") then
		item.CFrame = self.Origin * at
	else
		item:PivotTo(self.Origin * at)
	end
end

function Kit.Set(self: Kit, part: any, at: CFrame, size: Vector3?, fade: number?)
	part.CFrame = self.Origin * at
	if size then
		part.Size = vec(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	end
	if fade then
		part.Transparency = fade
	end
end

---------------------------------------------------------------- Luft und Licht

-- Verlauf aus Paaren { Zeit, Wert }
local function curve(points: { { number } }): NumberSequence
	local keys = {}
	for _, point in points do
		table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keys)
end

local TEXTURES = { Smoke = "rbxasset://textures/particles/smoke_main.dds", Spark = "rbxasset://textures/particles/sparkles_main.dds", Fire = "rbxasset://textures/particles/fire_main.dds" }

-- Teilchen; sie fliegen nach vorn (LookVector von At)
function Kit.Emit(self: Kit, info: {
	Kind: string, At: CFrame, Area: Vector3?, Rate: number, Life: { number }, Speed: { number }, Spread: number?, Size: { { number } }, Fade: { { number } }?, Colors: { Color3 },
	Glow: number?, Pull: Vector3?, Drag: number?, On: boolean?,
}): any
	local part = Instance.new("Part")
	part.Size = info.Area or vec(0.2, 0.2, 0.2)
	finish(self, part, info.At, WHITE, { Fade = 1, Shadow = false })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Film"
	emitter.Texture = TEXTURES[info.Kind]
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rate = info.Rate
	emitter.Lifetime = NumberRange.new(info.Life[1], info.Life[2])
	emitter.Speed = NumberRange.new(info.Speed[1], info.Speed[2])
	emitter.SpreadAngle = Vector2.new(info.Spread or 20, info.Spread or 20)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Size = curve(info.Size)
	emitter.Transparency = curve(info.Fade or { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } })
	emitter.Color = ColorSequence.new(info.Colors[1], info.Colors[2] or info.Colors[1])
	emitter.LightEmission = info.Glow or 1
	emitter.LightInfluence = if (info.Glow or 1) > 0.5 then 0 else 1
	emitter.Acceleration = info.Pull or Vector3.zero
	emitter.Drag = info.Drag or 0
	emitter.Enabled = info.On ~= false
	emitter.Parent = part
	return emitter
end

function Kit.Lamp(self: Kit, at: Vector3, color: Color3, brightness: number, range: number): any
	local part = Instance.new("Part")
	part.Size = vec(0.2, 0.2, 0.2)
	finish(self, part, cf(at), WHITE, { Fade = 1, Shadow = false })
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = color, brightness, range
	light.Parent = part
	return light
end

-- Weicher Lichtstrahl von a nach b
function Kit.Ray(self: Kit, a: Vector3, b: Vector3, width0: number, width1: number, color: Color3, strength: number): any
	local part = Instance.new("Part")
	part.Size = vec(0.2, 0.2, 0.2)
	finish(self, part, cf(), WHITE, { Fade = 1, Shadow = false })
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Position, to.Position = a, b
	from.Parent, to.Parent = part, part
	local beams = {}
	for _, share in { 1, 0.6, 0.28 } do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = from, to
		beam.Width0, beam.Width1 = width0 * share, width1 * share
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(color)
		beam.Transparency = curve({ { 0, 1 - strength }, { 0.55, 1 - strength * 0.5 }, { 1, 1 } })
		beam.Parent = part
		table.insert(beams, beam)
	end
	return { From = from, To = to, Beams = beams }
end

function Kit.Aim(_self: Kit, ray: any, a: Vector3, b: Vector3, shown: boolean?)
	ray.From.Position, ray.To.Position = a, b
	for _, beam in ray.Beams do
		beam.Enabled = shown ~= false
	end
end

-- Himmelskuppel, die der Kamera folgt: unten `low`, oben `high`, am Horizont glüht `glow`
function Kit.Sky(self: Kit, low: Color3, high: Color3, glow: Color3)
	if not self.Dome then
		self.Dome = self:Model(function()
			table.insert(self.Bands, { Part = self:Rod(DOME * 1.9, 2, cf(0, -DOME * 0.43, 0), high, { Shadow = false }), Share = 0 })
			table.insert(self.Bands, { Part = self:Rod(DOME * 0.44, 2, cf(0, DOME * 0.985, 0), high, { Shadow = false }), Share = 1 }) -- Deckel
			for side = 0, 15 do
				for band = 0, 23 do
					local lift = -0.42 + band * 0.081
					local at = turn(0, side * PI / 8, 0) * turn(lift, 0, 0) * cf(0, 0, -DOME)
					local wide = DOME * 2 * math.tan(PI / 16) * math.max(0.12, math.cos(math.abs(lift) - 0.08)) + 3
					table.insert(self.Bands, { Part = self:Box(vec(wide, DOME * 0.086, 2), at, high, { Shadow = false }), Share = math.clamp((lift + 0.05) / 1.3, 0, 1) })
				end
			end
		end)
	end
	local key = low:ToHex() .. high:ToHex() .. glow:ToHex()
	if key ~= self.DomeKey then
		self.DomeKey = key
		for _, band in self.Bands do
			band.Part.Color = low:Lerp(glow, 0.7 * (1 - band.Share) ^ 5):Lerp(high, math.min(1, band.Share * 1.5) ^ 0.7)
		end
	end
end

function Kit.StarField(self: Kit, count: number, color: Color3)
	local dome = self.Dome :: Model
	local before = self.Into
	self.Into = dome
	-- die Kuppel steht noch im Ursprung
	for index = 1, count do
		local size = 0.7 + index % 5 * 0.45 + (if index % 17 == 0 then 1.6 else 0)
		local lift = -0.25 + self.Random:NextNumber(0, 1) ^ 0.8 * 1.6
		table.insert(self.Stars, self:Ball(vec(size, size, size), turn(0, self.Random:NextNumber(0, 6.28), 0) * turn(lift, 0, 0) * cf(0, 0, -DOME + 6), color:Lerp(WHITE, index % 3 * 0.4), { Neon = true }))
	end
	self.Into = before
end

function Kit.StarFade(self: Kit, fade: number)
	for _, star in self.Stars do
		star.Transparency = fade
	end
end

function Kit.Fog(_self: Kit, color: Color3, start: number, stop: number)
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = color, start, stop
end

---------------------------------------------------------------- Regie

function Kit.Cam(self: Kit, eye: Vector3, look: Vector3, fov: number?, roll: number?)
	self.Eye = CFrame.lookAt(eye, look, if math.abs((look - eye).Unit.Y) > 0.985 then vec(0, 0, 1) else vec(0, 1, 0)) * turn(0, 0, roll or 0)
	self.Fov = fov or 60
end

function Kit.Egg(self: Kit, at: CFrame)
	self.EggAt = at
end

-- Schwarzer Umriss. who 0: das echte Pet, sonst andere aus demselben Ei
function Kit.Ghost(self: Kit, who: number, at: CFrame, scale: number?)
	table.insert(self.Ghosts, { Who = who, At = at, Scale = scale or 1 })
end

function Kit.Pet(self: Kit, at: CFrame)
	self.PetAt = at
end

-- Knall an einer Stelle; big: ganz kurz schwarz-weiss
function Kit.Bang(self: Kit, power: number, color: Color3, at: Vector3, big: boolean?)
	if self.Boom then
		self.Boom(power, color, at, big)
	end
end

return Kit
