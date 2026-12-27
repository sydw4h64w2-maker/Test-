--!strict
-- Licht und Effekte der Schlupf-Bühne: Funken, Rauch, weiche Lichtstrahlen, Kometenschweif, farbige Lampen
-- und Kinolicht (Lighting). Restore() stellt die Beleuchtung der Insel immer wieder her.
local Lighting = game:GetService("Lighting")

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local WHITE = rgb(255, 255, 255)
local SMOKE, SPARK, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/fire_main.dds"
local EFFECTS = { "RevealGlow", "RevealTint", "RevealFocus" }

local Fx = {}
Fx.__index = Fx

local before: { [string]: any }? = nil -- Beleuchtung der Insel

local function make(class: string, props: { [string]: any }): any
	local item = Instance.new(class) :: any
	for name, value in props do
		if name ~= "Parent" then
			item[name] = value
		end
	end
	item.Parent = props.Parent
	return item
end

-- Verlauf aus Paaren { Zeit, Wert }
local function curve(points: { { number } }): NumberSequence
	local keys = {}
	for _, point in points do
		table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keys)
end

function Fx.new(folder: Instance, origin: CFrame, glow: Color3, low: Color3, colors: { Color3 }): any
	local self = setmetatable({ Origin = origin, Flash = 0, FrameUntil = 0, Dust = {}, Rays = {}, Bursts = {}, Shafts = {} }, Fx) :: any

	-- unsichtbare Teile, an denen Effekte hängen
	local function holder(size: Vector3, at: Vector3): BasePart
		return make("Part", {
			Name = "Fx", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1,
			Size = size, CFrame = origin * cf(at), Parent = folder,
		})
	end
	local base = holder(vec(0.2, 0.2, 0.2), vec(0, 0, 0))
	local core = holder(vec(0.2, 0.2, 0.2), vec(0, 4, 0))
	self.Core = core

	make("ParticleEmitter", { -- Bodennebel
		Name = "Fog", Texture = SMOKE, Rate = 12, Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(0.3, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8),
		Size = curve({ { 0, 9 }, { 1, 17 } }), Transparency = curve({ { 0, 1 }, { 0.3, 0.86 }, { 0.7, 0.88 }, { 1, 1 } }), Color = ColorSequence.new(low:Lerp(WHITE, 0.35), glow), LightEmission = 0.35,
		Parent = holder(vec(66, 0.5, 66), vec(0, 0.6, 0)),
	})
	make("ParticleEmitter", { -- Glitzer in der Luft
		Name = "Glitter", Texture = SPARK, Rate = 26, Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(0.2, 1.4), Rotation = NumberRange.new(0, 360),
		Size = curve({ { 0, 0 }, { 0.5, 0.65 }, { 1, 0 } }), Color = ColorSequence.new(glow:Lerp(WHITE, 0.5), colors[1]), LightEmission = 1,
		Parent = holder(vec(44, 20, 44), vec(0, 10, 6)),
	})
	self.Sparks = make("ParticleEmitter", { -- Funkenregen bei jedem Knall
		Name = "Sparks", Texture = SPARK, Enabled = false, Rate = 0, Lifetime = NumberRange.new(0.6, 1.5), Speed = NumberRange.new(16, 62), Drag = 2.6, SpreadAngle = Vector2.new(180, 180), Acceleration = vec(0, -26, 0),
		Size = curve({ { 0, 1.5 }, { 0.4, 0.8 }, { 1, 0 } }), LightEmission = 1, Parent = core,
	})
	self.Puff = make("ParticleEmitter", { -- weicher Lichtball
		Name = "Puff", Texture = SMOKE, Enabled = false, Rate = 0, Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(0, 0), Rotation = NumberRange.new(0, 360),
		Size = curve({ { 0, 8 }, { 1, 34 } }), Transparency = curve({ { 0, 0.25 }, { 1, 1 } }), LightEmission = 1, LightInfluence = 0, LockedToPart = true, Parent = core,
	})
	self.Pull = make("ParticleEmitter", { -- Energie wird von allen Seiten angesaugt
		Name = "Pull", Texture = SPARK, Rate = 0, Lifetime = NumberRange.new(0.7, 0.85), Speed = NumberRange.new(13, 17), Rotation = NumberRange.new(0, 360),
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Size = curve({ { 0, 0 }, { 0.3, 1.1 }, { 1, 0.3 } }), LightEmission = 1, LightInfluence = 0, Parent = holder(vec(25, 25, 25), vec(0, 5, 0)),
	})
	for index = 0, 11 do -- Staubwelle über den Boden, je ein Strahler nach aussen
		local spot = make("Attachment", { CFrame = turn(0, index * math.pi / 6, 0) * cf(0, 0.4, -4), Parent = base })
		table.insert(self.Dust, make("ParticleEmitter", {
			Name = "Dust", Texture = SMOKE, Enabled = false, Rate = 0, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(16, 34), Drag = 3, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(12, 12),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), Size = curve({ { 0, 2.5 }, { 1, 9 } }), Transparency = curve({ { 0, 0.55 }, { 0.4, 0.75 }, { 1, 1 } }),
			Color = ColorSequence.new(low:Lerp(WHITE, 0.6), low:Lerp(WHITE, 0.2)), LightEmission = 0.25, Parent = spot,
		}))
	end

	-- weiche Lichtstrahlen: hinter dem Pet, aus dem Ei und schräg vom Himmel
	local function beam(width0: number, width1: number, fade: NumberSequence): any
		local from, to = make("Attachment", { Parent = base }), make("Attachment", { Parent = base })
		local layers = {}
		for _, share in { 1, 0.62, 0.28 } do -- drei Lagen übereinander: innen hell, zum Rand hin weich
			table.insert(layers, make("Beam", {
				Attachment0 = from, Attachment1 = to, Width0 = width0 * share, Width1 = width1 * share, FaceCamera = true, Segments = 1, LightEmission = 1, LightInfluence = 0, Transparency = fade, Enabled = false, Parent = base,
			}))
		end
		return { From = from, To = to, Layers = layers }
	end
	for index = 0, 13 do
		table.insert(self.Rays, beam(2.6, if index % 2 == 0 then 13 else 7, curve({ { 0, 1 }, { 0.3, 0.8 }, { 1, 1 } })))
	end
	for _ = 1, 10 do
		table.insert(self.Bursts, beam(0.1, 2.6, curve({ { 0, 0.5 }, { 0.5, 0.72 }, { 1, 1 } })))
	end
	for index = 0, 5 do
		local shaft = beam(2, 12, curve({ { 0, 0.9 }, { 0.6, 0.95 }, { 1, 1 } }))
		for _, layer in shaft.Layers do
			layer.Color = ColorSequence.new(glow:Lerp(WHITE, 0.45))
			layer.Enabled = true
		end
		shaft.Angle = index * math.pi / 3 + 0.4
		table.insert(self.Shafts, shaft)
	end

	-- Komet: Schweif und Funken am Geschoss
	local comet = holder(vec(1.6, 1.6, 1.6), vec(0, 60, 0))
	self.Comet = comet
	self.Tail = make("Trail", {
		Attachment0 = make("Attachment", { Position = vec(0, 1.5, 0), Parent = comet }), Attachment1 = make("Attachment", { Position = vec(0, -1.5, 0), Parent = comet }), FaceCamera = true, Enabled = false,
		Lifetime = 0.4, LightEmission = 1, LightInfluence = 0, Transparency = curve({ { 0, 0.2 }, { 1, 1 } }), WidthScale = curve({ { 0, 1 }, { 1, 0 } }), Parent = comet,
	})
	self.Flame = make("ParticleEmitter", {
		Name = "Flame", Texture = FIRE, Enabled = false, Rate = 90, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(0, 3), SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360),
		Size = curve({ { 0, 3.4 }, { 1, 0.4 } }), Transparency = curve({ { 0, 0.2 }, { 1, 1 } }), LightEmission = 1, LightInfluence = 0, Parent = comet,
	})

	-- Lampen: warmes Hauptlicht von vorn, farbige Kanten von hinten, eine pulsierende in der Mitte
	make("PointLight", { Color = WHITE, Brightness = 2.6, Range = 34, Parent = holder(vec(0.2, 0.2, 0.2), vec(-9, 13, -15)) })
	self.Rims = {
		make("PointLight", { Color = glow:Lerp(WHITE, 0.25), Brightness = 2.2, Range = 30, Parent = holder(vec(0.2, 0.2, 0.2), vec(12, 8, 13)) }),
		make("PointLight", { Color = colors[1]:Lerp(WHITE, 0.25), Brightness = 2.2, Range = 30, Parent = holder(vec(0.2, 0.2, 0.2), vec(-12, 8, 13)) }),
	}
	self.Lamp = make("PointLight", { Color = glow, Brightness = 1, Range = 26, Parent = core })

	-- Kinolicht
	if not before then
		before = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ClockTime = Lighting.ClockTime }
	end
	Lighting.Ambient = low:Lerp(rgb(150, 150, 165), 0.78) -- fast neutral, sonst verlieren Ei und Pet ihre Farben
	Lighting.OutdoorAmbient = low:Lerp(rgb(125, 128, 155), 0.85)
	Lighting.ClockTime = 14.5
	self.Bloom = make("BloomEffect", { Name = "RevealGlow", Intensity = 0.9, Size = 36, Threshold = 1.4, Parent = Lighting })
	self.Tint = make("ColorCorrectionEffect", { Name = "RevealTint", Contrast = 0.12, Saturation = 0.12, TintColor = WHITE:Lerp(glow, 0.06), Parent = Lighting })
	self.Focus = make("DepthOfFieldEffect", { Name = "RevealFocus", FarIntensity = 0.22, NearIntensity = 0, FocusDistance = 16, InFocusRadius = 22, Parent = Lighting })
	return self
end

-- Knall: Lichtball, Funken und Staubwelle. power etwa 0.3 bis 1.5; frame: kurzer Schwarz-Weiss-Moment
function Fx.Blast(self: any, power: number, color: Color3, height: number, frame: boolean?)
	self.Core.CFrame = self.Origin * cf(0, height, 0)
	self.Sparks.Color = ColorSequence.new(WHITE, color)
	self.Sparks:Emit(math.floor(110 * power))
	self.Puff.Color = ColorSequence.new(color:Lerp(WHITE, 0.5), color)
	self.Puff:Emit(if frame then math.ceil(3 * power) else 1) -- nur die grossen Momente dürfen blenden
	for _, dust in self.Dust do
		dust:Emit(math.ceil(5 * power))
	end
	self.Flash = math.max(self.Flash, power)
	self.FlashAt = os.clock()
	if frame then
		self.FrameUntil = os.clock() + 0.09
	end
end

-- Energie ansaugen, rate 0: aus
function Fx.Charge(self: any, rate: number, color: Color3)
	self.Pull.Rate = rate
	self.Pull.Color = ColorSequence.new(color:Lerp(WHITE, 0.6), color)
	self.Loading = rate
end

-- Schweif am Geschoss; at in Bühnenkoordinaten, nil: aus
function Fx.Fly(self: any, at: Vector3?, color: Color3)
	if at then
		self.Comet.CFrame = self.Origin * cf(at)
		self.Tail.Color = ColorSequence.new(WHITE, color)
		self.Flame.Color = ColorSequence.new(color:Lerp(WHITE, 0.5), color)
	end
	self.Tail.Enabled = at ~= nil
	self.Flame.Enabled = at ~= nil
end

local function aim(item: any, from: Vector3, to: Vector3, color: Color3, shown: boolean)
	item.From.Position = from
	item.To.Position = to
	for _, layer in item.Layers do
		layer.Color = ColorSequence.new(color:Lerp(WHITE, 0.6), color)
		layer.Enabled = shown
	end
end

-- Strahlen, die aus dem wackelnden Ei brechen
function Fx.Burst(self: any, progress: number, height: number, time: number, color: Color3)
	for index, item in self.Bursts do
		local share = math.clamp(progress * 13 - 2 - index, 0, 1)
		local center = vec(0, height, 0)
		local way = (turn(0, index * 2.4 + time * 0.8, 0) * turn(0, 0, 0.5 + index * 0.71 % 1.9)):VectorToWorldSpace(vec(0, 1, 0))
		aim(item, center, center + way * (0.1 + share * (9 + index % 3 * 5)), color, share > 0)
	end
end

-- jedes Bild: Strahlen hinter dem Pet (power 0: keine), Lampen, Kinolicht
function Fx.Update(self: any, color: Color3, time: number, power: number, focus: number)
	for index, item in self.Rays do
		local angle = index * math.pi / 7 + time * (0.25 + power)
		local reach = (30 + index % 3 * 7) * (0.5 + power * 0.7)
		-- innen bleibt ein Loch, damit das Pet davor nicht im Licht untergeht
		aim(item, vec(math.cos(angle) * 9, 4 + math.sin(angle) * 9, 26), vec(math.cos(angle) * reach, 4 + math.sin(angle) * reach, 26), color, power > 0)
	end
	for index, item in self.Shafts do
		local spot = turn(0, item.Angle + time * 0.05, 0):VectorToWorldSpace(vec(0, 0, -(17 + index % 2 * 8)))
		item.From.Position = vec(spot.X * 0.6, 60, spot.Z * 0.6)
		item.To.Position = vec(spot.X, -1, spot.Z)
	end
	-- der Knall klingt schnell ab
	local flash = self.Flash * math.max(0, 1 - (os.clock() - (self.FlashAt or 0)) / 0.5) ^ 2
	self.Lamp.Color = color:Lerp(WHITE, 0.55)
	self.Lamp.Brightness = 1.2 + flash * 6 + power * 2 + (self.Loading or 0) / 30 * (1 + math.sin(time * 24) * 0.4)
	for _, rim in self.Rims do
		rim.Brightness = 2.2 + flash * 6
	end
	self.Bloom.Intensity = 0.9 + flash * 0.9
	self.Focus.FocusDistance = focus
	local frozen = os.clock() < self.FrameUntil
	self.Tint.Saturation = if frozen then -1 else 0.12
	self.Tint.Contrast = if frozen then 0.8 else 0.12
	self.Tint.Brightness = if frozen then 0.1 else flash * 0.08
end

function Fx.Restore()
	for _, name in EFFECTS do
		local effect = Lighting:FindFirstChild(name)
		if effect then
			effect:Destroy()
		end
	end
	if before then
		for name, value in before do
			(Lighting :: any)[name] = value
		end
		before = nil
	end
end

return Fx
