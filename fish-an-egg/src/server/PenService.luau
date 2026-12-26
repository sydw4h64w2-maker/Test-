--!strict
-- Gehege: Plot-Zuweisung, Ausbau, Eier in Nestern, Schlüpfen, Pets auf Plätzen.
-- Die Spieldaten sind massgeblich; die 3D-Welt wird daraus abgeleitet (render).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local EggBuilder = require(Shared.Builders.EggBuilder)
local TextFont = require(Shared.TextFont)
local PetBuilder = require(Shared.Builders.PetBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Loot = require(script.Parent.Loot)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Plot = {
	Index: number,
	Folder: Folder,
	Level: number, -- aktuell gebaute Ausbaustufe
	Models: { [string]: Model }, -- [uid] = Ei- oder Pet-Modell
	Keys: { [string]: string }, -- [uid] = Platz, auf dem das Modell steht
}

local PenService = {}

local REVEAL_SECONDS = 4.5 -- so lange läuft die Reveal-Animation beim Besitzer

local plots: { [Profile]: Plot } = {}
local taken: { [number]: boolean } = {}
local hiddenUntil: { [string]: number } = {} -- Pet erst nach dem Reveal im Gehege zeigen
local plotsFolder: Folder

local function part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, neon: boolean?): Part
	local result = Instance.new("Part")
	result.Anchored = true
	result.Size = size
	result.CFrame = cframe
	result.Color = color
	result.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	result.TopSurface = Enum.SurfaceType.Smooth
	result.BottomSurface = Enum.SurfaceType.Smooth
	result.Parent = parent
	return result
end

local function count(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

------------------------------------------------------------------- Bauen

local WOOD, WOOD_DARK, PARCHMENT = Color3.fromRGB(176, 112, 52), Color3.fromRGB(134, 82, 40), Color3.fromRGB(248, 226, 176)

local function text(parent: Instance, name: string, content: string, color: Color3, size: UDim2, position: UDim2)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.FontFace = TextFont
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = content
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if parent:IsA("BillboardGui") then 2 else 5
	stroke.Color = Color3.fromRGB(12, 12, 18)
	stroke.Parent = label
	label.Parent = parent
end

local function surface(board: BasePart, face: Enum.NormalId): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	return gui
end

-- Holztor mit Pergament-Schild: Name und Einkommen
local function buildGate(parent: Instance, cframe: CFrame, title: string, accent: Color3)
	for _, x in { -7, 7 } do
		part(parent, Vector3.new(1.8, 13.4, 1.8), cframe * CFrame.new(x, 6.7, 0), WOOD)
		-- Kerben und Kappe
		for index = 0, 3 do
			part(parent, Vector3.new(2.1, 0.7, 2.1), cframe * CFrame.new(x, 2 + index * 3, 0), WOOD_DARK)
		end
		part(parent, Vector3.new(2.4, 0.8, 2.4), cframe * CFrame.new(x, 13.6, 0), accent)
	end
	part(parent, Vector3.new(15.4, 1.1, 1.3), cframe * CFrame.new(0, 12.4, 0), WOOD)
	part(parent, Vector3.new(15.4, 0.8, 1.1), cframe * CFrame.new(0, 7.6, 0), WOOD_DARK)
	local board = part(parent, Vector3.new(12, 4.1, 0.7), cframe * CFrame.new(0, 9.9, 0), PARCHMENT)
	board.Name = "Board"
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = surface(board, face)
		text(gui, "Title", title, Color3.new(1, 1, 1), UDim2.fromScale(0.92, 0.42), UDim2.fromScale(0.04, 0.08))
		text(gui, "Income", "$0/s", Color3.fromRGB(74, 232, 58), UDim2.fromScale(0.8, 0.38), UDim2.fromScale(0.1, 0.52))
	end
end

-- Tafel neben dem Tor: nächste Ausbaustufe
local function buildUpgradeBoard(parent: Instance, cframe: CFrame, levelIndex: number)
	local level, nextLevel = Config.Pen[levelIndex], Config.Pen[levelIndex + 1]
	for _, x in { -2.8, 2.8 } do
		part(parent, Vector3.new(0.8, 5.6, 0.8), cframe * CFrame.new(x, 2.8, 0.3), WOOD_DARK)
	end
	local board = part(parent, Vector3.new(7.4, 4, 0.7), cframe * CFrame.new(0, 4.2, 0), WOOD)
	local gui = surface(board, Enum.NormalId.Front)
	text(gui, "Slots", if nextLevel then `🐾 {level.Slots} > {nextLevel.Slots}` else `🐾 {level.Slots}`, Color3.new(1, 1, 1), UDim2.fromScale(0.9, 0.42), UDim2.fromScale(0.05, 0.07))
	local price = Instance.new("Frame")
	price.Size = UDim2.fromScale(0.8, 0.38)
	price.Position = UDim2.fromScale(0.1, 0.54)
	price.BackgroundColor3 = if nextLevel then Color3.fromRGB(92, 214, 40) else Color3.fromRGB(112, 118, 142)
	price.BorderSizePixel = 0
	price.Parent = gui
	text(price, "Price", if nextLevel then Format.Money(nextLevel.Price) else "MAX", Color3.new(1, 1, 1), UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ausbauen"
	prompt.ObjectText = "Gehege"
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Panel", "Gehege")
	prompt.Parent = board
end

-- Baut Boden, Zaun, Nester und Plätze einer Ausbaustufe
local function buildStructure(plot: Plot, title: string, levelIndex: number)
	local old = plot.Folder:FindFirstChild("Structure")
	if old then
		old:Destroy()
	end
	plot.Level = levelIndex
	local level = Config.Pen[levelIndex]
	local origin = Config.Map.PlotCFrame(plot.Index)
	local structure = Instance.new("Folder")
	structure.Name = "Structure"

	local size = Config.Map.PlotSize
	local half = size / 2
	-- Schachbrett-Boden
	local tiles, tile = 4, size / 4
	for x = 0, tiles - 1 do
		for z = 0, tiles - 1 do
			local color = if (x + z) % 2 == 0 then level.Floor else level.Floor:Lerp(Color3.new(1, 1, 1), 0.16)
			local offset = CFrame.new(-half + tile * (x + 0.5), 0.2, -half + tile * (z + 0.5))
			part(structure, Vector3.new(tile, 0.8, tile), origin * offset, color)
			for index = 0, 3 do
				local stud = part(structure, Vector3.new(tile * 0.27, 0.14, tile * 0.27), origin * offset * CFrame.new((index % 2 - 0.5) * tile / 2, 0.44, (index // 2 - 0.5) * tile / 2), color:Lerp(Color3.new(1, 1, 1), 0.07))
				stud.CanCollide = false
				stud.CastShadow = false
			end
		end
	end
	-- Zaun mit Eingang vorn
	local function fence(from: Vector3, to: Vector3)
		local length = (to - from).Magnitude
		local center = (from + to) / 2
		local along = origin * CFrame.lookAt(center, to)
		part(structure, Vector3.new(0.6, 0.9, length), along * CFrame.new(0, 3.2, 0), level.Fence)
		part(structure, Vector3.new(0.6, 0.9, length), along * CFrame.new(0, 1.7, 0), level.Fence)
		local posts = math.max(1, math.floor(length / 5.5 + 0.5))
		for index = 0, posts do
			local spot = along * CFrame.new(0, 2.3, -length / 2 + length * index / posts)
			part(structure, Vector3.new(1.3, 4, 1.3), spot, level.Fence:Lerp(Color3.new(0, 0, 0), 0.2))
			part(structure, Vector3.new(0.9, 0.4, 0.9), spot * CFrame.new(0, 2.2, 0), level.Fence:Lerp(Color3.new(1, 1, 1), 0.4), levelIndex >= 5)
		end
	end
	local edge = half - 0.6
	fence(Vector3.new(-edge, 0, edge), Vector3.new(edge, 0, edge))
	fence(Vector3.new(-edge, 0, -edge), Vector3.new(-edge, 0, edge))
	fence(Vector3.new(edge, 0, -edge), Vector3.new(edge, 0, edge))
	fence(Vector3.new(-edge, 0, -edge), Vector3.new(-6.5, 0, -edge))
	fence(Vector3.new(6.5, 0, -edge), Vector3.new(edge, 0, -edge))
	buildGate(structure, origin * CFrame.new(0, 0, -edge), title, level.Fence)
	buildUpgradeBoard(structure, origin * CFrame.new(13.5, 0, -edge - 1.6), levelIndex)

	for nest = 1, level.Nests do
		local spot = origin * Config.Map.NestOffset(nest)
		part(structure, Vector3.new(3.8, 0.5, 3.8), spot * CFrame.new(0, 0.1, 0), Color3.fromRGB(150, 105, 60))
		part(structure, Vector3.new(3.3, 0.8, 3.3), spot * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.pi / 4, 0), Color3.fromRGB(200, 155, 85))
		part(structure, Vector3.new(2.2, 0.9, 2.2), spot * CFrame.new(0, 0.2, 0), Color3.fromRGB(235, 200, 120))
	end
	for slot = 1, level.Slots do
		local spot = origin * Config.Map.SlotOffset(slot)
		part(structure, Vector3.new(4.6, 0.25, 4.6), spot * CFrame.new(0, 0.05, 0), level.Fence:Lerp(Color3.new(1, 1, 1), 0.55))
	end
	structure.Parent = plot.Folder
end

local function petBillboard(petId: string, income: number): BillboardGui
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Size = UDim2.fromScale(7.5, 2.7)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.9 * rarity.Scale + 1.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	for index, row in { { rarity.Name, rarity.Color }, { pet.Name, Color3.new(1, 1, 1) }, { Format.Money(income) .. "/s", Color3.fromRGB(110, 255, 120) } } :: { { any } } do
		text(gui, "Row" .. index, row[1], row[2], UDim2.fromScale(1, 0.31), UDim2.fromScale(0, (index - 1) * 0.33))
	end
	return gui
end

-- Gleicht die 3D-Modelle mit den Spieldaten ab
local function render(profile: Profile)
	local plot = plots[profile]
	if not plot then
		return
	end
	local data = profile.Data
	local origin = Config.Map.PlotCFrame(plot.Index)
	if plot.Level ~= data.PenLevel then
		buildStructure(plot, profile.Player.DisplayName .. "s Gehege", data.PenLevel)
	end

	-- Einkommen auf dem Tor-Schild
	local income = Format.Money(EconomyService.Income(profile)) .. "/s"
	for _, item in plot.Folder:GetDescendants() do
		if item.Name == "Income" and item:IsA("TextLabel") then
			item.Text = income
		end
	end

	local wanted: { [string]: string } = {}
	for uid, egg in data.Eggs do
		if egg.Nest then
			wanted[uid] = "Nest" .. egg.Nest
		end
	end
	local now = os.clock()
	for uid, pet in data.Pets do
		if pet.Slot and now >= (hiddenUntil[profile.Session .. uid] or 0) then
			wanted[uid] = "Slot" .. pet.Slot
		end
	end

	for uid, model in plot.Models do
		if wanted[uid] ~= plot.Keys[uid] then
			model:Destroy()
			plot.Models[uid] = nil
			plot.Keys[uid] = nil
		end
	end

	for uid, key in wanted do
		if plot.Models[uid] then
			continue
		end
		local model: Model
		if data.Eggs[uid] then
			local egg = data.Eggs[uid]
			model = EggBuilder.Build(egg.Id, 1.05)
			model:PivotTo(origin * Config.Map.NestOffset(egg.Nest) * CFrame.new(0, 0.5, 0))
			model:SetAttribute("ReadyAt", egg.ReadyAt)
			model:SetAttribute("EggId", egg.Id)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "HatchPrompt"
			prompt.ActionText = "Schlüpfen!"
			prompt.ObjectText = Config.Eggs[egg.Id].Name
			prompt.HoldDuration = 0.25
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Enabled = false -- der Client des Besitzers schaltet ihn frei, wenn das Ei fertig ist
			prompt.Parent = model.PrimaryPart
			prompt.Triggered:Connect(function(player)
				if player == profile.Player then
					PenService.Hatch(profile, uid)
				end
			end)
			CollectionService:AddTag(model, "NestEgg")
		else
			local pet = data.Pets[uid]
			model = PetBuilder.Build(pet.Id)
			model:PivotTo(origin * Config.Map.SlotOffset(pet.Slot) * CFrame.new(0, 0.2, 0))
			petBillboard(pet.Id, Config.Pets[pet.Id].Income).Parent = model.PrimaryPart
			CollectionService:AddTag(model, "PenPet")
		end
		model:SetAttribute("OwnerId", profile.Player.UserId)
		model.Parent = plot.Folder
		plot.Models[uid] = model
		plot.Keys[uid] = key
	end
end

-- Tauscht die grobe Fassung gegen die feine, sobald deren Vorlage fertig ist
function PenService.Refresh(id: string)
	for profile, plot in plots do
		local changed = false
		for uid, model in plot.Models do
			if model.Name == id then
				model:Destroy()
				plot.Models[uid] = nil
				changed = true
			end
		end
		if changed then
			render(profile)
		end
	end
end

------------------------------------------------------------------- Aktionen

local function freeIndex(items: any, field: string, max: number): number?
	local used = {}
	for _, item in items do
		if item[field] then
			used[item[field]] = true
		end
	end
	for index = 1, max do
		if not used[index] then
			return index
		end
	end
	return nil
end

local function upgrade(profile: Profile): (boolean, any?)
	local nextLevel = Config.Pen[profile.Data.PenLevel + 1]
	if not nextLevel then
		return false, "Dein Gehege ist schon auf Maximalstufe"
	end
	if not EconomyService.Spend(profile, nextLevel.Price) then
		return false, "Nicht genug Geld"
	end
	profile.Data.PenLevel += 1
	DataService.Mark(profile, "PenLevel")
	render(profile)
	return true, profile.Data.PenLevel
end

local function placeEgg(profile: Profile, uid: any): (boolean, any?)
	local egg = type(uid) == "string" and profile.Data.Eggs[uid]
	if not egg or egg.Nest then
		return false, "Dieses Ei kann nicht platziert werden"
	end
	local nest = freeIndex(profile.Data.Eggs, "Nest", Config.Pen[profile.Data.PenLevel].Nests)
	if not nest then
		return false, "Alle Nester sind belegt"
	end
	egg.Nest = nest
	egg.ReadyAt = os.time() + Config.Eggs[egg.Id].HatchTime
	DataService.Mark(profile, "Eggs")
	render(profile)
	return true, nest
end

function PenService.Hatch(profile: Profile, uid: any): (boolean, any?)
	local data = profile.Data
	local egg = type(uid) == "string" and data.Eggs[uid]
	if profile.Released or not egg or not egg.Nest then
		return false, "Dieses Ei liegt in keinem Nest"
	end
	if os.time() < egg.ReadyAt then
		return false, "Das Ei braucht noch Zeit"
	end
	if count(data.Pets) >= Config.Game.Limits.MaxPets then
		return false, "Zu viele Pets! Verkaufe zuerst welche."
	end

	local petId, chance = Loot.Roll(Config.Eggs[egg.Id].Pets, Formulas.PetLuck(data.Rebirths))
	local info = Config.Pets[petId]
	local newUid = DataService.NewUid(profile)
	local slot = if Config.Game.AutoPlacePets then freeIndex(data.Pets, "Slot", Config.Pen[data.PenLevel].Slots) else nil
	data.Eggs[uid] = nil
	data.Pets[newUid] = { Id = petId, Slot = slot }
	local isNew = not data.Index[petId]
	data.Index[petId] = (data.Index[petId] or 0) + 1
	data.Stats.Hatched += 1
	DataService.Mark(profile, "Eggs", "Pets", "Index", "Stats")

	local plot = plots[profile]
	Net.Events.PetHatched:FireClient(profile.Player, {
		Egg = egg.Id,
		Pet = petId,
		Chance = chance,
		New = isNew,
		Placed = slot ~= nil,
		Origin = if plot then Config.Map.PlotCFrame(plot.Index) * Config.Map.NestOffset(egg.Nest) * CFrame.new(0, 0.5, 0) else nil,
	})

	local hideKey = profile.Session .. newUid
	hiddenUntil[hideKey] = os.clock() + REVEAL_SECONDS
	render(profile)
	task.delay(REVEAL_SECONDS + 0.05, function()
		hiddenUntil[hideKey] = nil
		render(profile)
		if Config.Rarities[info.Rarity].Order >= Config.Rarities[Config.Game.AnnounceFromRarity].Order then
			Net.Events.Announce:FireAllClients(profile.Player.DisplayName, petId, chance)
		end
	end)
	return true, petId
end

local function placePet(profile: Profile, uid: any): (boolean, any?)
	local pet = type(uid) == "string" and profile.Data.Pets[uid]
	if not pet or pet.Slot then
		return false, "Dieses Pet kann nicht platziert werden"
	end
	local slot = freeIndex(profile.Data.Pets, "Slot", Config.Pen[profile.Data.PenLevel].Slots)
	if not slot then
		return false, "Dein Gehege ist voll"
	end
	pet.Slot = slot
	DataService.Mark(profile, "Pets")
	render(profile)
	return true, slot
end

local function storePet(profile: Profile, uid: any): (boolean, any?)
	local pet = type(uid) == "string" and profile.Data.Pets[uid]
	if not pet or not pet.Slot then
		return false, "Dieses Pet ist nicht im Gehege"
	end
	pet.Slot = nil
	DataService.Mark(profile, "Pets")
	render(profile)
	return true
end

local function placeBest(profile: Profile): (boolean, any?)
	local list = {}
	for _, pet in profile.Data.Pets do
		table.insert(list, pet)
	end
	table.sort(list, function(a, b)
		local x, y = Config.Pets[a.Id].Income, Config.Pets[b.Id].Income
		if x ~= y then
			return x > y
		end
		-- bereits Platzierte bevorzugen, damit nicht unnötig getauscht wird
		return (a.Slot or math.huge) < (b.Slot or math.huge)
	end)
	local slots = Config.Pen[profile.Data.PenLevel].Slots
	for index, pet in list do
		if index > slots then
			pet.Slot = nil
		end
	end
	for index = 1, math.min(slots, #list) do
		if not list[index].Slot then
			list[index].Slot = freeIndex(profile.Data.Pets, "Slot", slots)
		end
	end
	DataService.Mark(profile, "Pets")
	render(profile)
	return true
end

function PenService.HomeCFrame(profile: Profile): CFrame?
	local plot = plots[profile]
	if not plot then
		return nil
	end
	-- direkt hinter dem Eingang, Blick ins Gehege
	return Config.Map.PlotCFrame(plot.Index) * CFrame.new(0, 4, -18) * CFrame.Angles(0, math.pi, 0)
end

local function claimPlot(profile: Profile)
	for index = 1, Config.Map.PlotCount do
		if not taken[index] then
			taken[index] = true
			local folder = Instance.new("Folder")
			folder.Name = "Plot" .. index
			folder:SetAttribute("OwnerId", profile.Player.UserId)
			folder.Parent = plotsFolder
			plots[profile] = { Index = index, Folder = folder, Level = 0, Models = {}, Keys = {} }
			render(profile)
			return
		end
	end
	Remotes.Notify(profile.Player, "Auf diesem Server ist kein Gehege-Platz mehr frei.", "Error")
end

function PenService.Start()
	plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = Workspace

	DataService.OnLoaded(function(profile)
		claimPlot(profile)
		table.insert(profile.OnRelease, function()
			local plot = plots[profile]
			if plot then
				plots[profile] = nil
				taken[plot.Index] = nil
				plot.Folder:Destroy()
			end
		end)
	end)

	Remotes.Handle("UpgradePen", 0.3, upgrade)
	Remotes.Handle("PlaceEgg", 0.1, placeEgg)
	Remotes.Handle("HatchEgg", 0.3, PenService.Hatch)
	Remotes.Handle("PlacePet", 0.1, placePet)
	Remotes.Handle("StorePet", 0.1, storePet)
	Remotes.Handle("PlaceBestPets", 0.5, placeBest)
end

return PenService
