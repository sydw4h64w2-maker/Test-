--!strict
-- Macht aus einer Sculpt-Figur ein bewegliches Modell. Drei Quellen, die beste gewinnt:
--   1. Blender-Modelle (EggModels, PetModels, RodModels)  } fertige Vorlagen legt der Server
--   2. auf dem Server verschmolzene Teile                  } in ReplicatedStorage.Creatures ab
--   3. grobe Fassung aus den grössten Teilen, bis die Vorlage da ist
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sculpt = require(script.Parent.Sculpt)

export type Section = { Name: string, Group: Sculpt.Group, Pieces: { Sculpt.Piece }, Neon: Color3? }

local Creature = {}

local COARSE_PIECES = 130 -- so viele Teile hat die grobe Fassung ungefähr
local coarse: { [string]: Model } = {}

local function prepare(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

function Creature.Block(piece: Sculpt.Piece): Part
	local part = Instance.new("Part")
	prepare(part)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = if piece.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = piece.Color
	part.Size = piece.Size
	part.CFrame = piece.At
	if piece.Round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = if piece.Round == "Ball" then Enum.MeshType.Sphere else Enum.MeshType.Cylinder
		mesh.Parent = part
	end
	return part
end

function Creature.Bounds(pieces: { Sculpt.Piece }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, piece in pieces do
		local half = piece.Size / 2
		local right, up, look = piece.At.RightVector, piece.At.UpVector, piece.At.LookVector
		local reach = Vector3.new(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		)
		low, high = low:Min(piece.At.Position - reach), high:Max(piece.At.Position + reach)
	end
	return low, high
end

-- Teilt jede Gruppe in einen festen Abschnitt und je einen pro Leuchtfarbe; daraus wird je ein Bauteil
function Creature.Sections(figure: Sculpt.Sculpt): { Section }
	local sections: { Section } = {}
	for _, group in figure.Groups do
		local byKey: { [string]: Section } = {}
		for _, piece in group.Pieces do
			local key = if piece.Neon then piece.Color:ToHex() else "solid"
			if not byKey[key] then
				local section: Section = { Name = `{group.Name}-{key}`, Group = group, Pieces = {}, Neon = if piece.Neon then piece.Color else nil }
				byKey[key] = section
				table.insert(sections, section)
			end
			table.insert(byKey[key].Pieces, piece)
		end
	end
	return sections
end

local function weld(base: BasePart, part: BasePart, offset: CFrame, name: string)
	local joint = Instance.new("Weld")
	joint.Name = name
	joint.Part0 = base
	joint.Part1 = part
	joint.C0 = offset
	joint.Parent = part
end

-- Baut das Modell zusammen; `parts` liefert zu jedem Abschnitt die sichtbaren Bauteile (in Modell-Koordinaten)
function Creature.Assemble(id: string, figure: Sculpt.Sculpt, parts: (Section) -> { BasePart }): Model
	local model = Instance.new("Model")
	model.Name = id
	local function anchor(name: string, at: CFrame): Part
		local part = Instance.new("Part")
		prepare(part)
		part.Name = name
		part.Size = Vector3.new(0.2, 0.2, 0.2)
		part.Transparency = 1
		part.CFrame = at
		part.Parent = model
		return part
	end
	local root = anchor("Root", CFrame.identity)
	root.Anchored = true
	model.PrimaryPart = root
	local joints: { [any]: BasePart } = { [figure.Groups[1]] = root }
	for _, section in Creature.Sections(figure) do
		local group = section.Group
		local joint: BasePart = joints[group] or anchor(group.Name, group.Pivot)
		if not joints[group] then
			weld(root, joint, group.Pivot, "Joint")
			if group.Spin ~= 0 then
				joint:SetAttribute("Spin", group.Spin)
			end
			joints[group] = joint
		end
		for _, part in parts(section) do
			part.Name = section.Name
			weld(joint, part, group.Pivot:Inverse() * part.CFrame, "Weld")
			part.Parent = model
		end
	end
	return model
end

local function buildCoarse(id: string, figure: Sculpt.Sculpt, pieces: number): Model
	local volumes = {}
	for _, group in figure.Groups do
		for _, piece in group.Pieces do
			table.insert(volumes, if piece.Keep then math.huge else piece.Size.X * piece.Size.Y * piece.Size.Z)
		end
	end
	table.sort(volumes, function(a, b)
		return a > b
	end)
	local limit = if pieces >= #volumes then 0 else volumes[pieces]
	return Creature.Assemble(id, figure, function(section)
		local parts: { BasePart } = {}
		for index, piece in section.Pieces do
			local volume = piece.Size.X * piece.Size.Y * piece.Size.Z
			-- sind viele Teile gleich klein (Sprenkel auf Eiern), kommt nur etwa jedes dritte dazu
			if piece.Keep or volume > limit * 1.01 or (volume > limit * 0.99 and Sculpt.Noise(index, 5) < 0.35) then
				table.insert(parts, Creature.Block(piece))
			end
		end
		return parts
	end)
end

-- Feine Vorlage vom Server, sobald sie vollständig angekommen ist
local function fineTemplate(id: string): Model?
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	local model = folder and folder:FindFirstChild(id) :: Model?
	if model and model.PrimaryPart and #model:GetDescendants() >= (model:GetAttribute("Items") :: number? or math.huge) then
		return model
	end
	return nil
end

function Creature.IsFine(id: string): boolean
	return fineTemplate(id) ~= nil
end

function Creature.Build(id: string, sculpt: () -> Sculpt.Sculpt, scale: number, coarsePieces: number?): Model
	local template = fineTemplate(id)
	if not template then
		if not coarse[id] then
			coarse[id] = buildCoarse(id, sculpt(), coarsePieces or COARSE_PIECES)
		end
		template = coarse[id]
	end
	local model = (template :: Model):Clone()
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Size *= scale
			item.CFrame = CFrame.new(item.CFrame.Position * scale) * item.CFrame.Rotation
		elseif item:IsA("Weld") then
			item.C0 = CFrame.new(item.C0.Position * scale) * item.C0.Rotation
		end
	end
	return model
end

-- Sichtbarer Umfang ohne kreisende Teile, relativ zum Ursprung des Modells
function Creature.Extents(model: Model): (Vector3, Vector3)
	local pieces: { Sculpt.Piece } = {}
	local origin = (model.PrimaryPart :: BasePart).CFrame:Inverse()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and not part.Name:match("^Orbit") and not part.Name:match("^Floaters") then
			table.insert(pieces, { Size = part.Size, At = origin * part.CFrame, Color = part.Color, Neon = false, Keep = false })
		end
	end
	return Creature.Bounds(pieces)
end

-- Funken und Licht rund um die Figur
function Creature.Aura(model: Model, center: Vector3, size: number, color: Color3, rate: number, range: number, brightness: number): ParticleEmitter
	local root = model.PrimaryPart :: BasePart
	local part = Instance.new("Part")
	prepare(part)
	part.Name = "AuraPart"
	part.Transparency = 1
	part.Size = Vector3.one * size
	part.CFrame = root.CFrame * CFrame.new(center)
	weld(root, part, CFrame.new(center), "Weld")
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	emitter.Parent = part
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
	part.Parent = model
	return emitter
end

return Creature
