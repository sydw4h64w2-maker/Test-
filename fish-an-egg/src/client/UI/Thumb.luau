--!strict
-- 3D-Vorschaubilder für Eier, Pets und Angeln
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Builders = ReplicatedStorage.Shared.Builders
local Creature = require(Builders.Creature)
local EggBuilder = require(Builders.EggBuilder)
local PetBuilder = require(Builders.PetBuilder)
local RodBuilder = require(Builders.RodBuilder)

local Thumb = {}

local FOV = 36
local cache: { [string]: ViewportFrame } = {}

local function build(kind: string, id: string, silhouette: boolean?): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(190, 190, 205)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(0.6, -1, 0.9)
	local model: Model
	if kind == "Egg" then
		model = EggBuilder.Build(id)
	elseif kind == "Rod" then
		model = RodBuilder.Build(id)
		model:PivotTo(CFrame.Angles(0, 0.7, math.rad(-32)))
	else
		model = PetBuilder.Build(id)
	end
	for _, part in model:GetDescendants() do
		-- Partikel und Licht wirken in ViewportFrames nicht
		if part:IsA("ParticleEmitter") or part:IsA("PointLight") then
			part:Destroy()
		elseif part:IsA("BasePart") and part.Transparency > 0.8 then
			part.Transparency = 1
		end
	end
	model.Parent = viewport
	if silhouette then
		viewport.Ambient = Color3.new()
		viewport.LightColor = Color3.new()
		viewport.ImageColor3 = Color3.fromRGB(0, 0, 0)
		viewport.ImageTransparency = 0.35
	end

	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local target, distance = Vector3.new(1.0, 2.1, 0), 9.5
	if kind ~= "Rod" then
		-- Eier und Pets sind unterschiedlich gross: Abstand aus dem sichtbaren Umfang
		local low, high = Creature.Extents(model)
		local size = high - low
		target = (low + high) / 2
		distance = math.max(size.Y * 1.12, size.X * 0.98, size.Z * 0.8) / 2 / math.tan(math.rad(FOV / 2)) + size.Z * 0.35
	end
	local direction = if kind == "Pet" then Vector3.new(-0.62, 0.38, -1) else Vector3.new(-0.3, 0.25, -1)
	camera.CFrame = CFrame.lookAt(target + direction.Unit * distance, target)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

-- Jede Vorschau wird nur einmal gebaut und danach geklont
function Thumb.New(kind: string, id: string, props: { [string]: any }, silhouette: boolean?): ViewportFrame
	-- sobald der Server die feine Fassung liefert, entsteht das Bild neu
	local key = kind .. id .. (if Creature.IsFine(id) then "Fine" else "") .. (if silhouette then "Hidden" else "")
	if not cache[key] then
		cache[key] = build(kind, id, silhouette)
	end
	local viewport = cache[key]:Clone()
	viewport.CurrentCamera = viewport:FindFirstChildOfClass("Camera")
	for name, value in props do
		(viewport :: any)[name] = value
	end
	return viewport
end

return Thumb
