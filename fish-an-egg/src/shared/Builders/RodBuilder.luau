--!strict
-- Baut Angeln in Spielgrösse: Form aus RodShapes, dazu Schnur-Ansatz und Aura.
-- Gruppen "Orbit..." lässt der Client kreisen.
local Config = require(script.Parent.Parent.Config)
local Formulas = require(script.Parent.Parent.Formulas)
local Creature = require(script.Parent.Creature)
local RodShapes = require(script.Parent.RodShapes)
local Sculpt = require(script.Parent.Sculpt)

type Rod = typeof(Config.Rods[1])

local RodBuilder = {}
RodBuilder.Shapes = RodShapes

local COARSE_PIECES = 170
local tips: { [string]: Vector3 } = {}
local MIST, SPARK, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/fire_main.dds"

type Puff = { Texture: string, Rate: number, Size: number, Clear: number, Speed: number, Life: number, Pull: Vector3?, Spread: number? }

-- Jede Aura bewegt sich anders. Pull = Zug in Weltrichtung
local AURAS: { [string]: { Puff } } = {
	Gold = { { Texture = SPARK, Rate = 6, Size = 0.3, Clear = 0, Speed = 0.6, Life = 1.2 } },
	Glacier = { -- Kältenebel sinkt, Schnee rieselt
		{ Texture = MIST, Rate = 12, Size = 1.5, Clear = 0.78, Speed = 0.4, Life = 1.8, Pull = Vector3.new(0, -1.6, 0) },
		{ Texture = SPARK, Rate = 14, Size = 0.22, Clear = 0, Speed = 0.8, Life = 1.6, Pull = Vector3.new(0.4, -2.4, 0) },
	},
	Magma = { -- Flammen und Rauch steigen
		{ Texture = FIRE, Rate = 26, Size = 1.1, Clear = 0.35, Speed = 0.8, Life = 0.8, Pull = Vector3.new(0, 5, 0) },
		{ Texture = SPARK, Rate = 14, Size = 0.24, Clear = 0, Speed = 2.5, Life = 1.1, Pull = Vector3.new(0, 4, 0) },
	},
	Aurora = { -- breite, langsame Schleier
		{ Texture = MIST, Rate = 16, Size = 2.4, Clear = 0.8, Speed = 0.5, Life = 2.4, Pull = Vector3.new(0, 0.8, 0) },
		{ Texture = SPARK, Rate = 10, Size = 0.26, Clear = 0, Speed = 0.5, Life = 2 },
	},
	Solaris = { -- Strahlen schiessen nach aussen
		{ Texture = SPARK, Rate = 30, Size = 0.4, Clear = 0, Speed = 4.5, Life = 0.6, Spread = 180 },
		{ Texture = MIST, Rate = 14, Size = 1.9, Clear = 0.8, Speed = 0.3, Life = 1.2 },
	},
	Supernova = { -- Explosion in alle Richtungen
		{ Texture = SPARK, Rate = 40, Size = 0.36, Clear = 0, Speed = 6, Life = 0.8, Spread = 180 },
		{ Texture = MIST, Rate = 18, Size = 2.1, Clear = 0.76, Speed = 1.6, Life = 1.2, Spread = 180 },
	},
	Chronos = { -- goldener Sand rieselt, blaue Funken stehen still in der Zeit
		{ Texture = SPARK, Rate = 34, Size = 0.26, Clear = 0, Speed = 0.8, Life = 1.7, Pull = Vector3.new(0, -3.4, 0) },
		{ Texture = MIST, Rate = 14, Size = 2.2, Clear = 0.8, Speed = 0.4, Life = 2, Spread = 180 },
		{ Texture = SPARK, Rate = 7, Size = 0.75, Clear = 0.1, Speed = 0, Life = 1.4 },
	},
	Cosmos = { -- Sternennebel, in dem Funken schweben
		{ Texture = MIST, Rate = 24, Size = 2.8, Clear = 0.76, Speed = 0.6, Life = 2.2, Spread = 180 },
		{ Texture = SPARK, Rate = 44, Size = 0.32, Clear = 0, Speed = 1.8, Life = 1.8, Spread = 180 },
		{ Texture = SPARK, Rate = 5, Size = 0.9, Clear = 0.15, Speed = 0.3, Life = 1.2 },
	},
}

local function find(rodId: string): (Rod, number)
	local rod, index = Formulas.Rod(rodId)
	return assert(rod, "Unbekannte Angel: " .. rodId), index
end

-- Name der Vorlage; Pets und Eier teilen sich den Ordner
function RodBuilder.TemplateId(rodId: string): string
	return "Rod" .. rodId
end

function RodBuilder.Sculpt(rodId: string): Sculpt.Sculpt
	local figure = Sculpt.new()
	tips[rodId] = RodShapes[rodId](figure, (find(rodId)))
	return figure
end

local function attach(model: Model, name: string, size: Vector3, offset: Vector3): Part
	local root = model.PrimaryPart :: BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CFrame = root.CFrame * CFrame.new(offset)
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = CFrame.new(offset)
	weld.Parent = part
	part.Parent = model
	return part
end

local function aura(model: Model, rod: Rod, tier: number, scale: number)
	local colors = rod.Aura or { rod.Accent, rod.Accent, rod.Shaft }
	local body = attach(model, "AuraPart", Vector3.new(1.1, 7, 1.1) * scale, Vector3.new(0, 4.4, 0) * scale)
	for index, puff in AURAS[rod.Id] do
		local particles = Instance.new("ParticleEmitter")
		particles.Name = "Aura" .. index
		particles.Texture = puff.Texture
		particles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, colors[1]),
			ColorSequenceKeypoint.new(0.4, colors[2]),
			ColorSequenceKeypoint.new(1, colors[3]),
		})
		particles.LightEmission = 1
		particles.LightInfluence = 0
		particles.Rate = puff.Rate
		particles.Lifetime = NumberRange.new(puff.Life * 0.6, puff.Life)
		particles.Speed = NumberRange.new(puff.Speed * 0.4 * scale, puff.Speed * scale)
		particles.SpreadAngle = Vector2.new(puff.Spread or 30, puff.Spread or 30)
		particles.Acceleration = (puff.Pull or Vector3.zero) * scale
		particles.Rotation = NumberRange.new(0, 360)
		particles.RotSpeed = NumberRange.new(-70, 70)
		particles.LockedToPart = puff.Pull == nil
		particles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, puff.Size * 0.3 * scale),
			NumberSequenceKeypoint.new(0.35, puff.Size * scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		particles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, puff.Clear),
			NumberSequenceKeypoint.new(1, 1),
		})
		particles.Parent = body
	end
	local light = Instance.new("PointLight")
	light.Color = colors[2]
	light.Range = (4 + tier * 1.4) * scale
	light.Brightness = 0.6 + tier * 0.2
	light.Shadows = false
	light.Parent = body
end

-- Root = Griffpunkt. Die Rute zeigt nach +Y, an der Spitze sitzt das Attachment "Tip".
function RodBuilder.Build(rodId: string, scale: number?): Model
	local rod, tier = find(rodId)
	local size = scale or 1
	local model = Creature.Build(RodBuilder.TemplateId(rodId), function()
		return RodBuilder.Sculpt(rodId)
	end, size, COARSE_PIECES)
	if not tips[rodId] then
		RodBuilder.Sculpt(rodId) -- die Vorlage kam fertig vom Server
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "Tip"
	attachment.Parent = attach(model, "TipPart", Vector3.one * 0.1, tips[rodId] * size)
	if AURAS[rodId] then
		aura(model, rod, tier, size)
	end
	return model
end

return RodBuilder
