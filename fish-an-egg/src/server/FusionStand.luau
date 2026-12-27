--!strict
-- Stellt den Fusions-Reaktor auf: Modell, Glas, Schild, Funken, unsichtbare Wände und der Knopf zum Öffnen.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local FusionBuilder = require(ReplicatedStorage.Shared.Builders.FusionBuilder)
local RodStand = require(script.Parent.RodStand)
local Scenery = require(script.Parent.Scenery)

local FusionStand = {}

local vec, cf, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- Zylinder liegen in Roblox auf der Seite
local machine: Model?
local parent: Instance?

local function structure()
	if machine then
		machine:Destroy()
	end
	local model = FusionBuilder.Build()
	model:PivotTo(Config.Map.Stands.Fusion)
	model.Parent = parent
	CollectionService:AddTag(model, "FusionMachine")
	machine = model
end

local function sparks(part: BasePart, colors: { Color3 }, rate: number, size: number, speed: number)
	local points = {}
	for index, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(points)
	emitter.LightEmission = 1
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1, 2.2)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	emitter.Parent = part
end

function FusionStand.Build(map: Instance)
	parent = map
	local origin = Config.Map.Stands.Fusion
	local model = Instance.new("Model")
	model.Name = "Fusion"
	local function put(size: Vector3, at: CFrame, color: Color3, options: any?): Part
		return Scenery.Box(model, size, origin * at, color, options)
	end
	-- feste, unsichtbare Körper; das sichtbare Modell selbst hat keine
	local function solid(radius: number, height: number, at: CFrame)
		put(vec(height, radius * 2, radius * 2), at * cf(0, height / 2, 0) * UPRIGHT, rgb(255, 255, 255), { Transparency = 1, Shadow = false, Shape = Enum.PartType.Cylinder })
	end
	solid(10, 0.7, cf())
	solid(8.8, 1.28, cf())
	solid(3.6, 14, cf())
	for index, pod in FusionBuilder.Pods do
		solid(2.3, pod.Position.Y + 6, cf(pod.Position.X, 0, pod.Position.Z))
		local color = FusionBuilder.Colors[index]
		put(vec(FusionBuilder.PodSize.Y, FusionBuilder.PodSize.X, FusionBuilder.PodSize.Z), pod * cf(0, FusionBuilder.PodSize.Y / 2, 0) * UPRIGHT, color, { Transparency = 0.72, Ghost = true, Shadow = false, Shape = Enum.PartType.Cylinder })
		sparks(put(vec(2.4, 0.4, 2.4), pod * cf(0, 0.4, 0), color, { Transparency = 1, Ghost = true, Shadow = false }), { color, rgb(255, 255, 255) }, 5, 0.28, 1.4)
	end
	for _, side in { -1, 1 } do
		put(vec(2.6, 9, 2.6), cf(side * 9.8, 4.5, 1.8), rgb(255, 255, 255), { Transparency = 1, Shadow = false })
	end

	-- Name auf dem Schild, vorne und hinten ein Hinweis
	local board = put(vec(12, 3.4, 0.2), FusionBuilder.Board * cf(0, 0, -0.4), rgb(30, 24, 58), { Ghost = true, Shadow = false })
	RodStand.Text(board, Enum.NormalId.Front, "PET-FUSION", 0.66, 0.02, rgb(255, 236, 90))
	RodStand.Text(board, Enum.NormalId.Front, `{Config.Fusion.Need} gleiche Pets = 1 krasses Pet`, 0.26, 0.7, rgb(120, 240, 255))

	local core = put(vec(1, 1, 1), cf(FusionBuilder.Core), rgb(255, 255, 255), { Transparency = 1, Ghost = true, Shadow = false })
	sparks(core, FusionBuilder.Colors, 22, 0.45, 5)
	local light = Instance.new("PointLight")
	light.Color = rgb(196, 120, 255)
	light.Range = 34
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = core

	local counter = put(vec(1, 1, 1), cf(0, 4, -8.4), rgb(255, 255, 255), { Transparency = 1, Ghost = true, Shadow = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Verschmelzen"
	prompt.ObjectText = "Fusions-Reaktor"
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Panel", "Fusion")
	prompt.Parent = counter
	model.Parent = map
	structure()
end

-- Tauscht das grobe Modell gegen das feine, sobald dessen Vorlage fertig ist
function FusionStand.Refresh(id: string)
	if id == FusionBuilder.Id and machine then
		structure()
	end
end

return FusionStand
