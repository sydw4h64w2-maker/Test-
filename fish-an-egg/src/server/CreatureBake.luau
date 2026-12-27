--!strict
-- Legt für jedes Ei, Pet und jede Angel, jedes Gehege, jeden Teich und jede Bühnenkulisse eine fertige, fein gebaute Vorlage in ReplicatedStorage.Creatures ab.
-- Läuft nach dem Serverstart im Hintergrund, die der ersten Welten zuerst.
-- Quelle sind die Blender-Modelle (ServerStorage: EggModels, PetModels1 bis PetModels3, RodModels, PenModels, PondModels) oder verschmolzene Teile.
local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Creature = require(Shared.Builders.Creature)
local BossBuilder = require(Shared.Builders.BossBuilder)
local EggBuilder = require(Shared.Builders.EggBuilder)
local FusionBuilder = require(Shared.Builders.FusionBuilder)
local HatcheryBuilder = require(Shared.Builders.HatcheryBuilder)
local PetBuilder = require(Shared.Builders.PetBuilder)
local PenBuilder = require(Shared.Builders.PenBuilder)
local PondBuilder = require(Shared.Builders.PondBuilder)
local RodBuilder = require(Shared.Builders.RodBuilder)
local Sculpt = require(Shared.Builders.Sculpt)
local ShowBuilder = require(Shared.Builders.ShowBuilder)

local CreatureBake = {}

local WORKERS = 3 -- so viele Figuren entstehen gleichzeitig
local MAX_FAILURES = 4 -- danach bleibt es bei den groben Fassungen

type Entry = { Id: string, Order: number, Sculpt: () -> Sculpt.Sculpt }
local queue: { Entry } = {}
local requested: { [string]: boolean } = {}
local folder: Folder? = nil
local ready: ((id: string) -> ())? = nil
local running, failures = 0, 0

local meshes: { [string]: { Part: MeshPart, Turn: CFrame } } = {}

local function findBlenderModels()
	for _, folder in ServerStorage:GetChildren() do
		if folder.Name:match("^EggModels") or folder.Name:match("^PetModels") or folder.Name:match("^RodModels") or folder.Name:match("^PenModels") or folder.Name:match("^PondModels") then
			local turn = CFrame.Angles(0, math.rad(folder:GetAttribute("Turn") :: number? or 0), 0)
			for _, item in folder:GetDescendants() do
				if item:IsA("MeshPart") then
					meshes[item.Name] = { Part = item, Turn = turn }
				end
			end
		end
	end
end

local function finish(part: BasePart, section: Creature.Section)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = section.Neon == nil
	part.Material = if section.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = section.Neon or Color3.new(1, 1, 1)
end

local function bakeSection(id: string, section: Creature.Section): BasePart
	local mesh = meshes[`{id}_{section.Name}`]
	if mesh then
		local low, high = Creature.Bounds(section.Pieces)
		local copy = mesh.Part:Clone()
		copy:ClearAllChildren()
		finish(copy, section)
		copy.Size = high - low
		copy.CFrame = CFrame.new((low + high) / 2) * mesh.Turn
		return copy
	end
	local parts: { BasePart } = {}
	for index, piece in section.Pieces do
		parts[index] = Creature.Block(piece)
	end
	local main = table.remove(parts, 1) :: BasePart
	if #parts == 0 then
		return main
	end
	local union = (GeometryService :: any):UnionAsync(main, parts, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Automatic,
		SplitApart = false,
	})[1]
	finish(union, section)
	union.UsePartColor = section.Neon ~= nil
	return union
end

local function bake(entry: Entry)
	local id = entry.Id
	local ok, result = pcall(function(): Model
		local figure = entry.Sculpt()
		-- erst alle Teile verschmelzen, dann zusammensetzen
		return Creature.Assemble(id, figure, function(section)
			return { bakeSection(id, section) }
		end)
	end)
	if ok then
		result:SetAttribute("Items", #result:GetDescendants())
		result.Parent = folder;
		(ready :: any)(id)
	else
		failures += 1
		warn(`[Creatures] {id} bleibt grob: {result}`)
	end
end

local function work()
	while running < WORKERS do
		running += 1
		task.spawn(function()
			while #queue > 0 and failures < MAX_FAILURES do
				bake(table.remove(queue, 1) :: Entry)
				task.wait()
			end
			running -= 1
		end)
		if #queue == 0 then
			break
		end
	end
end

-- onReady wird für jede fertige Vorlage aufgerufen
function CreatureBake.Start(onReady: (id: string) -> ())
	findBlenderModels()
	local target = Instance.new("Folder")
	target.Name = "Creatures"
	target.Parent = ReplicatedStorage
	folder, ready = target, onReady

	table.insert(queue, { Id = FusionBuilder.Id, Order = 0, Sculpt = FusionBuilder.Sculpt })
	for _, boss in Config.Boss.List do
		table.insert(queue, { Id = boss.Id, Order = 6, Sculpt = function()
			return BossBuilder.Sculpt(boss.Id)
		end })
	end
	for id, egg in Config.Eggs do
		table.insert(queue, { Id = id, Order = egg.Order * 3 - 2.5, Sculpt = function()
			return EggBuilder.Sculpt(id)
		end })
	end
	for id, pet in Config.Pets do
		table.insert(queue, { Id = id, Order = pet.Order, Sculpt = function()
			return PetBuilder.Sculpt(id)
		end })
	end
	for index, rod in Config.Rods do
		table.insert(queue, { Id = RodBuilder.TemplateId(rod.Id), Order = index * 3 - 2.2, Sculpt = function()
			return RodBuilder.Sculpt(rod.Id)
		end })
	end
	for index in Config.Pen do
		table.insert(queue, { Id = PenBuilder.TemplateId(index), Order = index * 3 - 2.8, Sculpt = function()
			return PenBuilder.Sculpt(index)
		end })
	end
	for index in Config.Hatchery do
		table.insert(queue, { Id = HatcheryBuilder.TemplateId(index), Order = index * 3 - 2.75, Sculpt = function()
			return HatcheryBuilder.Sculpt(index)
		end })
	end
	for index in Config.Ponds do
		table.insert(queue, { Id = PondBuilder.TemplateId(index), Order = index * 3 - 2.7, Sculpt = function()
			return PondBuilder.Sculpt(index)
		end })
	end
	local zoneOrder: { [string]: number } = {}
	for index, zone in Config.Zones do
		zoneOrder[zone.Id] = index * 3 - 2.6
	end
	ShowBuilder.Each(function(world, kind) -- Kulissen der Schlupf-Bühne
		table.insert(queue, { Id = ShowBuilder.TemplateId(world, kind), Order = zoneOrder[world] or 1, Sculpt = function()
			return ShowBuilder.Sculpt(world, kind)
		end })
	end)
	table.sort(queue, function(a, b)
		return a.Order < b.Order
	end)

	work()
end

-- Goldene und Regenbogen-Pets entstehen erst, wenn sie jemand hat (key: Formulas.PetKey)
function CreatureBake.RequestPet(key: string)
	if requested[key] or not key:find(":") then
		return
	end
	requested[key] = true
	table.insert(queue, 1, { Id = key, Order = -1, Sculpt = function()
		return PetBuilder.Sculpt(key)
	end })
	if folder then
		work()
	end
end

return CreatureBake
