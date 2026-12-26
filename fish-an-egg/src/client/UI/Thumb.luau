--!strict
-- 3D-Vorschaubilder für Eier, Pets, Angeln, Gehege und Teiche (id = Stufe) und Symbole
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Builders = ReplicatedStorage.Shared.Builders
local Creature = require(Builders.Creature)
local EggBuilder = require(Builders.EggBuilder)
local IconShapes = require(Builders.IconShapes)
local PenBuilder = require(Builders.PenBuilder)
local PetBuilder = require(Builders.PetBuilder)
local PondBuilder = require(Builders.PondBuilder)
local RodBuilder = require(Builders.RodBuilder)
local Sculpt = require(Builders.Sculpt)

local Thumb = {}

local FOV = 36
local FRONTAL = { LuckyEggs = true, PirateEgg = true } -- Werbebilder: von vorn und grösser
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
	elseif kind == "Icon" then
		local figure = Sculpt.new()
		IconShapes[id](figure)
		model = Creature.Assemble("Icon" .. id, figure, function(section)
			local parts: { BasePart } = {}
			for _, piece in section.Pieces do
				table.insert(parts, Creature.Block(piece))
			end
			return parts
		end)
	elseif kind == "Rod" then
		model = RodBuilder.Build(id)
	elseif kind == "Pen" then
		model = PenBuilder.Build(tonumber(id) :: number)
	elseif kind == "Pond" then
		model = PondBuilder.Build(tonumber(id) :: number)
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
	-- alles ist unterschiedlich gross: Abstand aus dem sichtbaren Umfang
	local low, high = Creature.Extents(model)
	local size = high - low
	local target = (low + high) / 2
	local distance = math.max(size.Y * 1.12, size.X * 0.98, size.Z * 0.8) / 2 / math.tan(math.rad(FOV / 2)) + size.Z * 0.35
	if kind == "Icon" then
		distance *= if FRONTAL[id] then 1.06 else 1.32
	elseif kind == "Pen" then
		distance = size.X * 1.75
	elseif kind == "Pond" then
		distance = 51
		target = Vector3.new(0, 9, 6)
	end
	local direction = if kind == "Icon" and FRONTAL[id] then Vector3.new(-0.16, 0.12, -1) elseif kind == "Pen" then Vector3.new(-0.55, 0.62, -1) elseif kind == "Pond" then Vector3.new(-0.32, 0.36, -1) elseif kind == "Icon" then Vector3.new(-0.42, 0.34, -1) elseif kind == "Pet" then Vector3.new(-0.62, 0.38, -1) else Vector3.new(-0.3, 0.25, -1)
	camera.CFrame = CFrame.lookAt(target + direction.Unit * distance, target)
	if kind == "Rod" then
		-- lange Angeln liegen schräg im Bild, halb von der Seite gesehen
		distance = size.Y * 0.84 / 2 / math.tan(math.rad(FOV / 2)) + 1
		distance *= 1 + math.max(0, math.max(size.X, size.Z) - 3.5) * 0.06 -- breite Angeln (Flügel, Harfe) passen sonst nicht
		camera.CFrame = CFrame.lookAt(target + Vector3.new(-0.7, 0.1, -1).Unit * distance, target) * CFrame.Angles(0, 0, math.rad(38))
	end
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

-- Jede Vorschau wird nur einmal gebaut und danach geklont
function Thumb.New(kind: string, id: string, props: { [string]: any }, silhouette: boolean?): ViewportFrame
	-- sobald der Server die feine Fassung liefert, entsteht das Bild neu
	local template = if kind == "Rod" then RodBuilder.TemplateId(id) elseif kind == "Pen" then PenBuilder.TemplateId(tonumber(id) :: number) elseif kind == "Pond" then PondBuilder.TemplateId(tonumber(id) :: number) else id
	local key = kind .. id .. (if Creature.IsFine(template) then "Fine" else "") .. (if silhouette then "Hidden" else "")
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
