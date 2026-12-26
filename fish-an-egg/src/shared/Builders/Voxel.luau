--!strict
-- Hilfsklasse für Voxel-Modelle: Alle Teile hängen per Weld an einem unsichtbaren Root.
-- Gruppen (Kopf, Flügel, Schwanz ...) haben eigene Gelenke, die der Client animiert.
local Voxel = {}
Voxel.__index = Voxel

export type Options = { Neon: boolean?, Material: Enum.Material?, Rotation: CFrame?, Transparency: number?, Name: string? }
type Fields = { Model: Model, Root: BasePart, Scale: number, _joint: BasePart, _origin: CFrame }
export type Voxel = typeof(setmetatable({} :: Fields, Voxel))

local function weld(base: BasePart, part: BasePart, offset: CFrame, name: string)
	local joint = Instance.new("Weld")
	joint.Name = name
	joint.Part0 = base
	joint.Part1 = part
	joint.C0 = offset
	joint.Parent = part
end

local function rawPart(size: Vector3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

function Voxel.new(name: string, scale: number?): Voxel
	local model = Instance.new("Model")
	model.Name = name
	local root = rawPart(Vector3.new(0.2, 0.2, 0.2))
	root.Name = "Root"
	root.Transparency = 1
	root.Anchored = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local self: Fields = { Model = model, Root = root, Scale = scale or 1, _joint = root, _origin = CFrame.new() }
	return setmetatable(self, Voxel)
end

-- Beginnt eine Gelenk-Gruppe mit Drehpunkt `pivot`. Folgende Box()-Aufrufe sind weiter
-- in Modell-Koordinaten angegeben, hängen aber an diesem Gelenk. Group(nil) = zurück zum Root.
function Voxel.Group(self: Voxel, name: string?, pivot: Vector3?)
	if not name or not pivot then
		self._joint = self.Root
		self._origin = CFrame.new()
		return
	end
	local origin = CFrame.new(pivot * self.Scale)
	local joint = rawPart(Vector3.new(0.1, 0.1, 0.1))
	joint.Name = name
	joint.Transparency = 1
	joint.CFrame = origin
	weld(self.Root, joint, origin, "Joint")
	joint.Parent = self.Model
	self._joint = joint
	self._origin = origin
end

function Voxel.Box(self: Voxel, size: Vector3, position: Vector3, color: Color3, options: Options?): Part
	local opts: Options = options or {}
	local part = rawPart(size * self.Scale)
	part.Name = opts.Name or "Voxel"
	part.Color = color
	part.Material = if opts.Neon then Enum.Material.Neon else (opts.Material or Enum.Material.SmoothPlastic)
	part.Transparency = opts.Transparency or 0
	local target = CFrame.new(position * self.Scale) * (opts.Rotation or CFrame.new())
	part.CFrame = target
	weld(self._joint, part, self._origin:Inverse() * target, "Weld")
	part.Parent = self.Model
	return part
end

-- Quader mit gestuften Kanten: wirkt weicher und detaillierter als eine einzelne Box
function Voxel.Soft(self: Voxel, size: Vector3, position: Vector3, color: Color3, bevel: number?)
	local cut = (bevel or 0.2) * 2
	self:Box(Vector3.new(size.X, size.Y - cut, size.Z - cut), position, color)
	self:Box(Vector3.new(size.X - cut, size.Y, size.Z - cut), position, color:Lerp(Color3.new(1, 1, 1), 0.05))
	self:Box(Vector3.new(size.X - cut, size.Y - cut, size.Z), position, color)
	self:Box(Vector3.new(size.X - cut / 2, size.Y - cut / 2, size.Z - cut / 2), position, color)
end

-- Spiegelt eine Box an der X-Achse (linkes + rechtes Bein, Auge, Ohr ...)
function Voxel.Pair(self: Voxel, size: Vector3, position: Vector3, color: Color3, options: Options?)
	local opts: Options = options or {}
	self:Box(size, position, color, opts)
	local mirrored = table.clone(opts)
	if opts.Rotation then
		local x, y, z = opts.Rotation:ToEulerAnglesXYZ()
		mirrored.Rotation = CFrame.Angles(x, -y, -z)
	end
	self:Box(size, Vector3.new(-position.X, position.Y, position.Z), color, mirrored)
end

function Voxel.Sparkle(self: Voxel, part: BasePart, color: Color3, rate: number, size: number?)
	if rate <= 0 then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, (size or 0.35) * self.Scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = part
end

function Voxel.Glow(_self: Voxel, part: BasePart, color: Color3, range: number, brightness: number?)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness or 1
	light.Shadows = false
	light.Parent = part
end

return Voxel
