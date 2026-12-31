--!strict
-- Gehege und Brutplatz: Plot-Zuweisung, Ausbau, Eier in Nestern, Schlüpfen, Pets auf Plätzen.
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
local HatcheryBuilder = require(Shared.Builders.HatcheryBuilder)
local PenBuilder = require(Shared.Builders.PenBuilder)
local PetBuilder = require(Shared.Builders.PetBuilder)
local PetPath = require(Shared.PetPath)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Loot = require(script.Parent.Loot)
local PlotParts = require(script.Parent.PlotParts)
local QuestLog = require(script.Parent.QuestLog)
local Remotes = require(script.Parent.Remotes)
local buildUpgradeSign = require(script.Parent.UpgradeSign)

type Profile = DataService.Profile
type PenLevel = typeof(Config.Pen[1])
type Plot = {
	Index: number,
	Folder: Folder,
	Level: number, -- aktuell gebaute Ausbaustufe
	HatchLevel: number, -- gebaute Stufe des Brutplatzes
	Models: { [string]: Model }, -- [uid] = Ei- oder Pet-Modell
	Keys: { [string]: string }, -- [uid] = Platz, auf dem das Modell steht
	Since: { [string]: number }, -- [uid] = Serverzeit, seit der das Pet von seiner Stelle aus läuft
}

local PenService = {}

local plots: { [Profile]: Plot } = {}
local taken: { [number]: boolean } = {}
local hiddenUntil: { [string]: number } = {} -- Pet erst nach dem Reveal im Gehege zeigen
local plotsFolder: Folder

local function count(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

------------------------------------------------------------------- Bauen

local part, text, surface, solid = PlotParts.Part, PlotParts.Text, PlotParts.Surface, PlotParts.Solid

-- Schild über dem Tor: Name und Einkommen
local function buildSign(parent: Instance, cframe: CFrame, title: string, level: PenLevel)
	part(parent, Vector3.new(8.8, 3.4, 0.54), cframe, level.Wood)
	local board = part(parent, Vector3.new(8.2, 2.8, 1), cframe, level.Board)
	board.Name = "Board"
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = surface(board, face)
		text(gui, "Title", title, Color3.new(1, 1, 1), UDim2.fromScale(0.92, 0.42), UDim2.fromScale(0.04, 0.08))
		text(gui, "Income", "$0/s", Color3.fromRGB(74, 232, 58), UDim2.fromScale(0.8, 0.38), UDim2.fromScale(0.1, 0.52))
	end
end

-- Stellt das Gehege einer Ausbaustufe auf: sichtbares Modell, Hindernisse und Schilder
local function buildStructure(plot: Plot, title: string, levelIndex: number)
	local old = plot.Folder:FindFirstChild("Structure")
	if old then
		old:Destroy()
	end
	local level = Config.Pen[levelIndex]
	if plot.Level > 0 and levelIndex > plot.Level then
		PlotParts.Celebrate(plot.Folder, Config.Map.PlotCFrame(plot.Index) * CFrame.new(0, 2, level.Size / 2), level.Size, { level.Wood, level.Board })
	end
	plot.Level = levelIndex
	local origin = Config.Map.PlotCFrame(plot.Index)
	local structure = Instance.new("Folder")
	structure.Name = "Structure"

	local model = PenBuilder.Build(levelIndex)
	model:PivotTo(origin)
	model.Parent = structure
	CollectionService:AddTag(model, "PenModel")

	local size, half = level.Size, level.Size / 2
	solid(structure, Vector3.new(size, 0.6, size), origin * CFrame.new(0, 0.3, half))
	solid(structure, Vector3.new(size, 8, 1.4), origin * CFrame.new(0, 4, size - 0.7))
	for side = -1, 1, 2 do
		solid(structure, Vector3.new(1.4, 8, size), origin * CFrame.new(side * (half - 0.7), 4, half))
		solid(structure, Vector3.new(half - 6, 8, 1.4), origin * CFrame.new(side * (half + 6) / 2, 4, 0.7))
	end
	local info = PenBuilder.Info(levelIndex)
	for _, block in info.Solids do
		solid(structure, block.Size, origin * block.At)
	end
	buildSign(structure, origin * CFrame.new(0, info.SignY, 0.5), title, level)
	local nextLevel = Config.Pen[levelIndex + 1]
	buildUpgradeSign(structure, Config.Map.SignCFrame("Pen", plot.Index), {
		Kind = "Pen",
		Title = if nextLevel then "GEHEGE UPGRADE" else "MAX GEHEGE",
		Name = if nextLevel then `{nextLevel.Icon} {nextLevel.Name}` else `{level.Icon} {level.Name}`,
		Stats = if nextLevel
			then { `🐾 {level.Slots} > {nextLevel.Slots}`, `💰 x{Format.Short(level.Boost)} > x{Format.Short(nextLevel.Boost)}` }
			else { `🐾 {level.Slots}`, `💰 x{Format.Short(level.Boost)}` },
		Price = if nextLevel then nextLevel.Price else nil,
		Wood = level.Wood, Board = level.Board,
	})
	structure.Parent = plot.Folder
end

-- Stellt den Brutplatz einer Stufe auf: Modell, Riesen-Ei, Zaun und Schild
local function buildHatchery(plot: Plot, levelIndex: number)
	local old = plot.Folder:FindFirstChild("Hatchery")
	if old then
		old:Destroy()
	end
	local level, nextLevel = Config.Hatchery[levelIndex], Config.Hatchery[levelIndex + 1]
	local origin, size = Config.Map.HatcheryCFrame(plot.Index), Config.Map.Hatchery
	if plot.HatchLevel > 0 and levelIndex > plot.HatchLevel then
		PlotParts.Celebrate(plot.Folder, origin * CFrame.new(0, 2, size.Depth / 2), size.Width, { level.Wood, level.Board })
	end
	plot.HatchLevel = levelIndex
	local structure = Instance.new("Folder")
	structure.Name = "Hatchery"
	local model = HatcheryBuilder.Build(levelIndex)
	model:PivotTo(origin)
	model.Parent = structure
	local egg = EggBuilder.Build(level.Zone .. "Egg", HatcheryBuilder.EggScale)
	egg:PivotTo(origin * HatcheryBuilder.EggAt)
	egg.Parent = structure
	for _, item in { model, egg } do
		CollectionService:AddTag(item, "PenModel")
	end

	local width, depth = size.Width, size.Depth
	solid(structure, Vector3.new(width, 0.6, depth), origin * CFrame.new(0, 0.3, depth / 2))
	solid(structure, Vector3.new(width, 8, 1), origin * CFrame.new(0, 4, depth - 0.5))
	solid(structure, Vector3.new(6, 10, 5), origin * CFrame.new(0, 5, HatcheryBuilder.EggAt.Position.Z))
	for side = -1, 1, 2 do
		solid(structure, Vector3.new(1, 8, depth), origin * CFrame.new(side * (width / 2 - 0.5), 4, depth / 2))
		solid(structure, Vector3.new(width / 2 - 4.6, 8, 1), origin * CFrame.new(side * (width / 2 + 4.6) / 2, 4, 0.5))
	end
	buildUpgradeSign(structure, Config.Map.SignCFrame("Hatchery", plot.Index), {
		Kind = "Hatchery",
		Title = if nextLevel then "BRUTPLATZ" else "MAX BRUTPLATZ",
		Name = if nextLevel then `{nextLevel.Icon} {nextLevel.Name}` else `{level.Icon} {level.Name}`,
		Stats = if nextLevel
			then { `🥚 {level.Nests} > {nextLevel.Nests}`, `⏱ x{Format.Short(level.Speed)} > x{Format.Short(nextLevel.Speed)}` }
			else { `🥚 {level.Nests}`, `⏱ x{Format.Short(level.Speed)}` },
		Price = if nextLevel then nextLevel.Price else nil,
		Wood = level.Wood, Board = level.Board,
	})
	structure.Parent = plot.Folder
end

local function petBillboard(item: any): BillboardGui
	local pet, size = Config.Pets[item.Id], Formulas.Size(item)
	local rarity = Config.Rarities[pet.Rarity]
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Size = UDim2.fromScale(7.5, 2.7)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.9 * rarity.Scale * size.Scale + 1.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	for index, row in { { rarity.Name, rarity.Color }, { Formulas.PetName(item), if item.Grade then Formulas.Grade(item).Color else size.Color }, { Format.Money(Formulas.PetIncome(item)) .. "/s", Color3.fromRGB(110, 255, 120) } } :: { { any } } do
		text(gui, "Row" .. index, row[1], row[2], UDim2.fromScale(1, 0.31), UDim2.fromScale(0, (index - 1) * 0.33))
	end
	return gui
end

-- Stelle, an der ein Pet losläuft: selbst gewählt oder der Platz seiner Nummer
local function petSpot(level: number, pet: any): Vector3
	local spot = pet.Spot
	local at = if type(spot) == "table" and type(spot[1]) == "number" and type(spot[2]) == "number"
		then Vector3.new(spot[1], 0, spot[2])
		else Config.Map.SlotOffset(pet.Slot, Config.Pen[level].Columns).Position
	return PetPath.Nearest(level, at.X, at.Z, PetPath.Radius(pet))
end

-- Startwert für die Wege eines Pets
local function seedOf(text: string): number
	local seed = 7
	for index = 1, #text do
		seed = (seed * 31 + string.byte(text, index)) % 1000003
	end
	return seed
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
	if plot.HatchLevel ~= data.HatchLevel then
		buildHatchery(plot, data.HatchLevel)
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
			-- nach dem Umsetzen und nach einem Ausbau läuft das Pet neu los
			local spot = pet.Spot
			wanted[uid] = `Pet{data.PenLevel}/{if type(spot) == "table" then `{spot[1]};{spot[2]}` else pet.Slot}`
		end
	end

	for uid, model in plot.Models do
		if wanted[uid] ~= plot.Keys[uid] then
			model:Destroy()
			plot.Models[uid] = nil
			plot.Keys[uid] = nil
			plot.Since[uid] = nil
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
			model:PivotTo(Config.Map.HatcheryCFrame(plot.Index) * Config.Map.NestOffset(egg.Nest) * CFrame.new(0, 0.5, 0))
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
			model = PetBuilder.Shell(Formulas.PetKey(pet), Formulas.Size(pet).Scale)
			local spot = petSpot(data.PenLevel, pet)
			plot.Since[uid] = plot.Since[uid] or Workspace:GetServerTimeNow()
			model:PivotTo(origin * CFrame.new(spot.X, PetPath.Floor, spot.Z))
			-- daraus berechnet jeder Client den Weg selbst (PetPath)
			for name, value in { PetId = pet.Id, Size = pet.Size or "Normal", Plot = plot.Index, Level = data.PenLevel, X = spot.X, Z = spot.Z, Since = plot.Since[uid], Seed = seedOf(profile.Player.UserId .. uid) } :: { [string]: any } do
				model:SetAttribute(name, value)
			end
			petBillboard(pet).Parent = model.PrimaryPart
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
		if plot.Level > 0 and PenBuilder.TemplateId(plot.Level) == id then
			plot.Level = 0
			changed = true
		end
		if plot.HatchLevel > 0 and (HatcheryBuilder.TemplateId(plot.HatchLevel) == id or Config.Hatchery[plot.HatchLevel].Zone .. "Egg" == id) then
			plot.HatchLevel = 0
			changed = true
		end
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

local function upgradeHatchery(profile: Profile): (boolean, any?)
	local nextLevel = Config.Hatchery[profile.Data.HatchLevel + 1]
	if not nextLevel then
		return false, "Dein Brutplatz ist schon auf Maximalstufe"
	end
	if not EconomyService.Spend(profile, nextLevel.Price) then
		return false, "Nicht genug Geld"
	end
	profile.Data.HatchLevel += 1
	DataService.Mark(profile, "HatchLevel")
	render(profile)
	return true, profile.Data.HatchLevel
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1000
end

-- wish: Nest, das dem Klick am nächsten liegt; ist es belegt, zählt das erste freie
local function placeEgg(profile: Profile, uid: any, wish: any): (boolean, any?)
	local egg = type(uid) == "string" and profile.Data.Eggs[uid]
	if not egg or egg.Nest then
		return false, "Dieses Ei kann nicht platziert werden"
	end
	local nests = Config.Hatchery[profile.Data.HatchLevel].Nests
	local nest = freeIndex(profile.Data.Eggs, "Nest", nests)
	if not nest then
		return false, "Alle Nester sind belegt"
	end
	if finite(wish) and wish % 1 == 0 and wish >= 1 and wish <= nests then
		local used = false
		for _, other in profile.Data.Eggs do
			used = used or other.Nest == wish
		end
		nest = if used then nest else wish
	end
	egg.Nest = nest
	egg.ReadyAt = os.time() + Formulas.HatchTime(egg.Id, profile.Data.HatchLevel, profile.Passes)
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

	local luck = Formulas.PetLuck(data.Rebirths, profile.Passes)
	local petId, petChance, roll = Loot.Roll(Config.Eggs[egg.Id].Pets, luck)
	local sizeId, sizeChance = Loot.Roll(Config.Sizes.List, luck)
	local chance = petChance * sizeChance -- genau dieses Pet in genau dieser Grösse
	local size = Config.Sizes.ById[sizeId]
	local luckyMax = Config.Game.Reveal.LuckyMax
	local info = Config.Pets[petId]
	local _, _, revealSeconds = Formulas.RevealTimes(chance, size.Order, Config.Rarities[info.Rarity].Order)
	local newUid = DataService.NewUid(profile)
	local slot = if Config.Game.AutoPlacePets then freeIndex(data.Pets, "Slot", Config.Pen[data.PenLevel].Slots) else nil
	data.Eggs[uid] = nil
	data.Pets[newUid] = { Id = petId, Size = if size.Order > 1 then sizeId else nil, Slot = slot }
	local isNew = not data.Index[petId]
	data.Index[petId] = (data.Index[petId] or 0) + 1
	data.Stats.Hatched += 1
	DataService.Mark(profile, "Eggs", "Pets", "Index", "Stats")
	QuestLog.Add(profile, "Hatch", 1)

	local plot = plots[profile]
	Net.Events.PetHatched:FireClient(profile.Player, {
		Egg = egg.Id,
		Pet = petId,
		Size = sizeId,
		Lucky = luckyMax - math.floor(roll * luckyMax), -- der gewürfelte Wert: je höher, desto seltener
		Chance = chance,
		New = isNew,
		Placed = slot ~= nil,
		Origin = if plot then Config.Map.HatcheryCFrame(plot.Index) * Config.Map.NestOffset(egg.Nest) * CFrame.new(0, 0.5, 0) else nil,
	})

	local hideKey = profile.Session .. newUid
	hiddenUntil[hideKey] = os.clock() + revealSeconds
	render(profile)
	task.delay(revealSeconds + 0.05, function()
		hiddenUntil[hideKey] = nil
		render(profile)
		if Config.Rarities[info.Rarity].Order >= Config.Rarities[Config.Game.AnnounceFromRarity].Order or size.Order >= Config.Sizes.ById[Config.Game.AnnounceFromSize].Order then
			Net.Events.Announce:FireAllClients(profile.Player.DisplayName, petId, chance, sizeId)
		end
	end)
	return true, petId
end

-- x und z: angeklickte Stelle, vom Eingang aus gemessen. Steht dort etwas im Weg, zählt die nächste freie.
local function placePet(profile: Profile, uid: any, x: any, z: any): (boolean, any?)
	local pet = type(uid) == "string" and profile.Data.Pets[uid]
	if not pet or pet.Slot then
		return false, "Dieses Pet kann nicht platziert werden"
	end
	local slot = freeIndex(profile.Data.Pets, "Slot", Config.Pen[profile.Data.PenLevel].Slots)
	if not slot then
		return false, "Gehege voll! Packe zuerst ein Pet ein."
	end
	pet.Slot = slot
	hiddenUntil[profile.Session .. uid] = nil -- Film übersprungen: sofort zeigen
	if finite(x) and finite(z) then
		local spot = PetPath.Nearest(profile.Data.PenLevel, x, z, PetPath.Radius(pet))
		pet.Spot = { math.round(spot.X * 100) / 100, math.round(spot.Z * 100) / 100 }
	end
	DataService.Mark(profile, "Pets")
	render(profile)
	return true, slot
end

local function storePet(profile: Profile, uid: any): (boolean, any?)
	local pet = type(uid) == "string" and profile.Data.Pets[uid]
	if not pet or not pet.Slot then
		return false, "Dieses Pet ist nicht im Gehege"
	end
	pet.Slot, pet.Spot = nil, nil
	DataService.Mark(profile, "Pets")
	render(profile)
	return true
end

local function placeBest(profile: Profile): (boolean, any?)
	local list = {}
	for _, pet in profile.Data.Pets do
		table.insert(list, pet)
	end
	local slots = Config.Pen[profile.Data.PenLevel].Slots
	table.sort(list, function(a, b)
		return Formulas.PetIncome(a) > Formulas.PetIncome(b)
	end)
	-- das beste Exemplar jedes Boss-Pets zählt mindestens so viel wie sein Bonus auf das ganze Gehege
	local sum, bonus = 0, {}
	for index = 1, math.min(slots, #list) do
		sum += Formulas.PetIncome(list[index])
	end
	for _, pet in list do
		if Config.Boss.ByPet[pet.Id] and not bonus[pet.Id] then
			bonus[pet.Id] = pet
		end
	end
	local function worth(pet: any): number
		return Formulas.PetIncome(pet) + (if bonus[pet.Id] == pet then sum * Config.Boss.PetBonus else 0)
	end
	table.sort(list, function(a, b)
		local x, y = worth(a), worth(b)
		if x ~= y then
			return x > y
		end
		-- bereits Platzierte bevorzugen, damit nicht unnötig getauscht wird
		return (a.Slot or math.huge) < (b.Slot or math.huge)
	end)
	for index, pet in list do
		if index > slots then
			pet.Slot, pet.Spot = nil, nil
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

-- Bringt Gehege und Brutplatz auf den Stand des Spielstands
PenService.Render = render

-- Überträgt geänderte Brutzeiten auf die Eier in den Nestern
function PenService.RefreshEggs(profile: Profile)
	local plot = plots[profile]
	for uid, egg in profile.Data.Eggs do
		if plot and egg.Nest and plot.Models[uid] then
			plot.Models[uid]:SetAttribute("ReadyAt", egg.ReadyAt)
		end
	end
end

-- Platz eines Spielers: Nummer und Ordner seiner Modelle
function PenService.PlotOf(profile: Profile): (number?, Folder?)
	local plot = plots[profile]
	if plot then
		return plot.Index, plot.Folder
	end
	return nil, nil
end

function PenService.HomeCFrame(profile: Profile): CFrame?
	local plot = plots[profile]
	if not plot then
		return nil
	end
	-- direkt hinter dem Eingang, Blick ins Gehege
	return Config.Map.PlotCFrame(plot.Index) * CFrame.new(0, 4, 4) * CFrame.Angles(0, math.pi, 0)
end

-- Vor dem Brutplatz, Blick auf die Eier
function PenService.HatcheryCFrame(profile: Profile): CFrame?
	local plot = plots[profile]
	return if plot then Config.Map.HatcheryCFrame(plot.Index) * CFrame.new(0, 4, -4) * CFrame.Angles(0, math.pi, 0) else nil
end

local function claimPlot(profile: Profile)
	for index = 1, Config.Map.PlotCount do
		if not taken[index] then
			taken[index] = true
			local folder = Instance.new("Folder")
			folder.Name = "Plot" .. index
			folder:SetAttribute("OwnerId", profile.Player.UserId)
			folder:SetAttribute("Index", index)
			folder.Parent = plotsFolder
			plots[profile] = { Index = index, Folder = folder, Level = 0, HatchLevel = 0, Models = {}, Keys = {}, Since = {} }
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
	Remotes.Handle("UpgradeHatchery", 0.3, upgradeHatchery)
	Remotes.Handle("PlaceEgg", 0.1, placeEgg)
	Remotes.Handle("HatchEgg", 0.3, PenService.Hatch)
	Remotes.Handle("PlacePet", 0.1, placePet)
	Remotes.Handle("StorePet", 0.1, storePet)
	Remotes.Handle("PlaceBestPets", 0.5, placeBest)
end

return PenService
