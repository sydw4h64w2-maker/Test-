-- Kompletter Server-Ablauf mit nachgebautem DataStore:  lune run tests/server
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Harness = require("./harness")
local Check = require("./check")
local equal, near = Check.equal, Check.near
-- Ohne Angabe läuft alles nacheinander, mit "welt", "extras", "ablauf" oder "admin" nur dieser Teil:
--   for t in welt extras ablauf admin; do lune run tests/server $t & done; wait
local part, active = process.args[1], true
local function section(name: string)
	active = part == nil or part == name
end
local function test(name: string, body: () -> ())
	if active then
		Check.test(name, body)
	end
end

local h = Harness.new({ RunService = {} })
local Config = h.Require(h.Shared.Config)
local Formulas = h.Require(h.Shared.Formulas)

------------------------------------------------------------------- Server aufbauen

local clock = 1_700_000_000 -- simulierte Zeit
local fakeOs = setmetatable({ time = function() return clock end }, { __index = os })

local database = {} -- überlebt Server-Neustarts
local dataStoreFails = false
local dataStoreDelay = 0 -- so lange braucht eine Anfrage
local dataStore = {
	GetAsync = function(_, key) return database[key] end,
	UpdateAsync = function(_, key, transform)
		if dataStoreFails then
			error("DataStore offline")
		elseif dataStoreDelay > 0 then
			task.wait(dataStoreDelay)
		end
		-- wie im echten DataStore: nur JSON-fähige Daten überleben
		local old = database[key] and serde.decode("json", database[key])
		local result = transform(old)
		if result ~= nil then
			database[key] = serde.encode("json", result)
		end
		return result
	end,
}

-- OrderedDataStore: nur ganze Zahlen, absteigend sortiert
local ranks = {}
local function orderedStore(_, name)
	local values = ranks[name] or {}
	ranks[name] = values
	return {
		SetAsync = function(_, key, value)
			assert(value == math.floor(value) and value < 2 ^ 53 and type(key) == "string", "nur ganze Zahlen")
			values[key] = value
		end,
		RemoveAsync = function(_, key) values[key] = nil end,
		GetSortedAsync = function(_, ascending, size)
			assert(not ascending and size <= 100)
			local list = {}
			for key, value in values do table.insert(list, { key = key, value = value }) end
			table.sort(list, function(a, b) return a.value > b.value end)
			return { GetCurrentPage = function() return list end }
		end,
	}
end

local function newPlayer(id: number)
	local player = roblox.Instance.new("Player")
	player.Name = "Tester" .. id
	player.DisplayName = player.Name
	player.UserId = id
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	local character = roblox.Instance.new("Model")
	root.Parent = character
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Health = 100
	humanoid.Parent = character
	character.PrimaryPart = root
	player.Character = character
	player.Parent = roblox.Instance.new("Folder")
	return player, character, root
end

local kicked = {}
roblox.implementMethod("Player", "GetNetworkPing", function() return 0.05 end)
roblox.implementMethod("Player", "Kick", function(player, reason) kicked[player.Name] = reason end)

local befriended = {} -- [UserId] = { [UserId] = true }; "Fehler" = Roblox antwortet erst beim zweiten Mal
roblox.implementMethod("Player", "IsFriendsWithAsync", function(player, id)
	local value = befriended[player.UserId] and befriended[player.UserId][id] or false
	if value == "Fehler" then
		befriended[player.UserId][id] = true
		error("HTTP 429")
	end
	return value
end)

local serverNow = 1000
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return serverNow end)

-- Startet einen kompletten Server mit eigenem Workspace; `database` ist gemeinsam
local restricted = {} -- Spieler aus Ländern, in denen Zufallsware nicht verkauft werden darf
local function boot(player, autosave)
	local added, removing = Harness.signal(), Harness.signal()
	local h = Harness.new({
		Workspace = roblox.Instance.new("Workspace"),
		DataStoreService = { GetDataStore = function() return dataStore end, GetOrderedDataStore = orderedStore },
		HttpService = { GenerateGUID = function() return "guid" .. math.random() end },
		RunService = { IsStudio = function() return false end, IsServer = function() return true end },
		PolicyService = { GetPolicyInfoForPlayerAsync = function(_, who) return { ArePaidRandomItemsRestricted = restricted[who.Name] == true, IsPaidItemTradingAllowed = not restricted[who.Name] } end },
		CollectionService = { AddTag = function() end }, GeometryService = {}, ServerStorage = roblox.Instance.new("Folder"),
		StarterPlayer = { CharacterWalkSpeed = 26, CharacterJumpHeight = 7.2, CharacterJumpPower = 50 }, CreatorId = 1, CreatorType = roblox.Enum.CreatorType.User, GroupService = {},
		TextService = { FilterStringAsync = function(_, text) return { GetNonChatStringForBroadcastAsync = function() return (text:gsub("Mist", "####")) end } end },
		MarketplaceService = { PromptGamePassPurchaseFinished = Harness.signal(), UserOwnsGamePassAsync = function() return false end },
		Players = {
			PlayerAdded = added, PlayerRemoving = removing, GetPlayers = function() return {} end,
			GetPlayerByUserId = function(_, id) return if id == player.UserId then player else nil end,
			GetNameFromUserIdAsync = function(_, id) return "Name" .. id end,
		},
	}, { os = fakeOs })
	local serverNet, clientNet, events = Harness.network(player)
	h.Mock(h.Shared.Net, serverNet)
	local tree = h.Tree("src/server", "Server")
	local data = h.Require(tree.DataService)
	local ranking = h.Require(h.Shared.Config).Ranks
	ranking.ShowAdmins = true -- der Testspieler ist Admin
	ranking.RefreshSeconds, ranking.LocalSeconds = 1, 1 -- sonst dauert der Test eine Minute
	for _, name in { "EconomyService", "PenService", "PondService", "FishingService", "FusionService", "RewardService", "StoreService", "CharacterService", "BossService", "MarketService", "TradeService", "FriendService", "AdminService", "TutorialService", "CodeService", "RankService", "QuestService", "IndexService" } do
		h.Require(tree[name]).Start()
	end
	h.Require(h.Shared.Config).Game.Data.AutosaveSeconds = autosave or 60
	data.Start()
	return {
		Closers = h.Closers,
		PetPath = h.Require(h.Shared.PetPath), Data = data, QuestLog = h.Require(tree.QuestLog), Config = h.Require(h.Shared.Config), Workspace = h.Env.game:GetService("Workspace"), HasRemote = function(name) return rawget(serverNet.Functions, name) ~= nil end, Events = events, Added = added, Removing = removing,
		Market = h.Env.game:GetService("MarketplaceService"),
		Call = function(name, ...) return clientNet.Functions[name]:InvokeServer(...) end,
		CallAs = function(who, name, ...) return serverNet.Functions[name].OnServerInvoke(who, ...) end,
	}
end

------------------------------------------------------------------- Server-Ablauf

print("Server")
local player, _, root = newPlayer(1)
root.Position = roblox.Vector3.new(0, 3, -5)

local ok, first = pcall(boot, player)
if not ok then
	print("Server startet nicht: " .. tostring(first))
	process.exit(1)
end
local game1 = first
game1.Added:Fire(player)
task.wait(0.1)
local profile = game1.Data.Get(player)

-- Baut die Map mit nachgestelltem GeometryService und zählt die Bauteile
local function buildMap(union, storage)
	local folder = roblox.Instance.new("Folder")
	local h = Harness.new({
		Workspace = folder, RunService = {}, CollectionService = { AddTag = function() end },
		GeometryService = { UnionAsync = union },
		ServerStorage = storage or roblox.Instance.new("Folder"),
	})
	h.Env.warn = function() end
	h.Require(h.Tree("src/server", "Server").MapBuilder).Build()
	local count, unions = 0, 0
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
			unions += if part:IsA("UnionOperation") then 1 else 0
		end
	end
	return folder, count, unions
end

section("welt")
test("Map: Vorlagen werden zu einzelnen Teilen verschmolzen", function()
	local _, count, unions = buildMap(function()
		local union = roblox.Instance.new("UnionOperation")
		union.Size = roblox.Vector3.new(4, 8, 4)
		return { union }
	end)
	print("    Bauteile:", count, "davon verschmolzen:", unions)
	assert(unions > 500, "zu wenige Vorlagen")
	assert(count < 13000, "zu viele Bauteile")
end)

test("Map: ohne Verschmelzen entsteht die grobe Fassung", function()
	local _, count, unions = buildMap(function() error("nicht verfügbar") end)
	print("    Bauteile:", count)
	assert(unions == 0 and count > 5000 and count < 28500)
end)

test("Map: Modelle aus Blender ersetzen die Vorlagen", function()
	local storage, models = roblox.Instance.new("Folder"), roblox.Instance.new("Folder")
	models.Name = "MapModels"
	models.Parent = storage
	local mesh = roblox.Instance.new("MeshPart")
	mesh.Name = "Pyramid"
	mesh.Size = roblox.Vector3.new(1, 1, 1)
	mesh.Parent = models
	local folder = buildMap(function() error("nicht verfügbar") end, storage)
	local found = 0
	for _, part in folder:GetDescendants() do
		if part:IsA("MeshPart") then
			found += 1
			assert(part.Size.X > 12 and part.Size.Y > 11, "Import-Massstab nicht ausgeglichen")
			assert(math.abs(part.CFrame.Position.Y - part.Size.Y / 2 - 10) < 0.5, "steht nicht auf der Terrasse")
		end
	end
	assert(found == 2, "eine Pyramide je Seite erwartet")
end)

test("Figuren: je Gelenk ein festes Bauteil, Leuchtfarben getrennt, alle Teile hängen am Modell", function()
	local h = Harness.new({})
	local builders = h.Shared.Builders
	local Creature, PetBuilder, EggBuilder = h.Require(builders.Creature), h.Require(builders.PetBuilder), h.Require(builders.EggBuilder)
	local most = 0
	local function check(id, figure, limit)
		local names, sections = {}, Creature.Sections(figure)
		for _, section in sections do
			assert(not names[section.Name], id .. ": doppelter Abschnitt " .. section.Name)
			names[section.Name] = true
			for _, piece in section.Pieces do
				assert(piece.At.Position == piece.At.Position and piece.Size == piece.Size and math.min(piece.Size.X, piece.Size.Y, piece.Size.Z) > 0, id .. ": ungültiges Teil in " .. section.Name)
			end
		end
		most = math.max(most, #sections)
		local all = {}
		for _, group in figure.Groups do
			table.move(group.Pieces, 1, #group.Pieces, #all + 1, all)
		end
		local low, high = Creature.Bounds(all)
		assert(low.Y > -1.2 and high.Y < limit and high.X - low.X < limit * 1.5, `{id}: Grösse {high - low}, unten {low.Y}`)
	end
	for id, pet in Config.Pets do
		check(id, PetBuilder.Sculpt(id), 4.7 * Config.Rarities[pet.Rarity].Scale + 1.5)
	end
	for id in Config.Eggs do
		check(id, EggBuilder.Sculpt(id), 8)
	end
	print("    höchstens Bauteile je Figur:", most)
	assert(most < 60)
end)

test("Figuren: jedes Pet hat eine eigene Bauform", function()
	local h = Harness.new({})
	local builders, seen = h.Require(h.Shared.Builders.PetBuilder).Builders, {}
	for id in Config.Pets do
		local build = builders[id]
		assert(build and not seen[build], id .. ": keine eigene Bauform")
		seen[build] = id
	end
	for id in builders do
		assert(Config.Pets[id], id .. ": Bauform ohne Eintrag in Config.Pets")
	end
end)

test("Figuren: jede Angel hat eine eigene Bauform, Griff am Ursprung und eine Spitze", function()
	local h = Harness.new({})
	local RodBuilder, Creature = h.Require(h.Shared.Builders.RodBuilder), h.Require(h.Shared.Builders.Creature)
	local seen, count = {}, 0
	for index = 0, #Config.Rods do
		local rod = if index == 0 then Config.ShopRod else Config.Rods[index]
		local shape = RodBuilder.Shapes[rod.Id]
		assert(shape and not seen[shape], rod.Id .. ": keine eigene Bauform")
		seen[shape] = true
		assert(#Creature.Sections(RodBuilder.Sculpt(rod.Id)) <= 24, rod.Id .. ": zu viele Bauteile")
		local model = RodBuilder.Build(rod.Id, 2)
		local tip = model:FindFirstChild("Tip", true)
		assert(tip and tip:IsA("Attachment"), rod.Id .. ": keine Spitze")
		local at = tip.Parent.CFrame.Position
		assert(at.Y > 14 and at.Y < 19 and at.Z < 0, `{rod.Id}: Spitze falsch bei {at}`)
		local low, high = Creature.Extents(model)
		assert(low.Y < -2 and high.Y - low.Y > 18, rod.Id .. ": Griff oder Rute fehlt")
		local parts = 0
		for _, part in model:GetDescendants() do
			parts += if part:IsA("BasePart") then 1 else 0
		end
		assert(parts < 340, `{rod.Id}: {parts} Teile`)
	end
	for _ in RodBuilder.Shapes do
		count += 1
	end
	equal(count, #Config.Rods + 1)
end)

test("Gehege: jede Stufe sieht anders aus, wächst und bietet genug freien Platz", function()
	local h = Harness.new({})
	local PenBuilder, Creature = h.Require(h.Shared.Builders.PenBuilder), h.Require(h.Shared.Builders.Creature)
	local Map, seen, last = Config.Map, {}, nil
	equal(#Config.Pen, 10)
	for index, level in Config.Pen do
		local shape = PenBuilder.Shapes[level.Id]
		assert(shape and not seen[shape], level.Id .. ": keine eigene Bauform")
		seen[shape] = true
		if last then
			assert(level.Size > last.Size and level.Slots > last.Slots, level.Id .. ": wächst nicht")
			assert(level.Price > last.Price and level.Boost > last.Boost, level.Id .. ": Preis oder Bonus steigt nicht")
		end
		last = level
		local figure = PenBuilder.Sculpt(index)
		for _, section in Creature.Sections(figure) do
			assert(#section.Pieces < 900, `{level.Id} {section.Name}: {#section.Pieces} Teile sind zu viel für eine Verschmelzung`)
		end
		-- Plätze: innerhalb des Zauns, ohne Überschneidung, nichts Festes darauf oder im Eingang
		local spots = {}
		for slot = 1, level.Slots do table.insert(spots, { At = Map.SlotOffset(slot, level.Columns).Position, R = 2.7 }) end
		for i, a in spots do
			assert(math.abs(a.At.X) + a.R <= level.Size / 2 - 1.4 and a.At.Z + a.R <= level.Size - 1.4, `{level.Id}: Platz {i} ragt in den Zaun`)
			for j = i + 1, #spots do
				assert((a.At - spots[j].At).Magnitude >= a.R + spots[j].R - 0.01, `{level.Id}: Plätze {i} und {j} überlappen`)
			end
		end
		table.insert(spots, { At = roblox.Vector3.new(0, 0, 4), R = 3 })
		local function blocks(low, high)
			for i, a in spots do
				local x, z = math.clamp(a.At.X, low.X, high.X), math.clamp(a.At.Z, low.Z, high.Z)
				if (roblox.Vector3.new(x - a.At.X, 0, z - a.At.Z)).Magnitude < a.R - 0.3 then return i end
			end
			return nil
		end
		for _, block in PenBuilder.Info(index).Solids do
			local low, high = Creature.Bounds({ block })
			local hit = blocks(low, high)
			assert(not hit, `{level.Id}: Hindernis bei {block.At.Position} steht auf Platz {hit}`)
		end
		for _, group in figure.Groups do
			for _, piece in group.Pieces do
				local low, high = Creature.Bounds({ piece })
				if group.Name ~= "Slots" and low.Y < 6 and high.Y > 1.3 and not group.Name:match("^Orbit") then
					local hit = blocks(low, high)
					assert(not hit, `{level.Id} {group.Name}: Teil bei {piece.At.Position} steht auf Platz {hit}`)
				end
			end
		end
	end
	-- Nachbarn berühren sich nie
	local one, two = Map.PlotCFrame(1).Position, Map.PlotCFrame(3).Position
	assert((one - two).Magnitude >= last.Size + 1, "Nachbar-Gehege überlappen")
	assert(math.abs(one.X) + last.Size < Map.HubHalfWidth, "Gehege steckt in der Wand")
	assert(math.abs(Map.PlotCFrame(Map.PlotCount).Position.Z) + last.Size / 2 < Map.HubDepth, "letztes Gehege steckt in der Wand")
	-- jeder Teich liegt neben seinem Gehege, ohne ein anderes zu berühren
	for plot = 1, Map.PlotCount do
		local pond = Map.PondCFrame(plot)
		assert(-pond.Z + 11 < Map.HubDepth and math.abs(pond.X) - 11 >= 8, "Teich steckt in Wand oder Weg")
		for other = 1, Map.PlotCount do
			local spot = Map.PlotCFrame(other):PointToObjectSpace(pond.Position)
			assert(math.abs(spot.X) >= last.Size / 2 + 11 or spot.Z < 0, "Teich steht in einem Gehege")
			local eggs = Map.HatcheryCFrame(plot) * roblox.CFrame.new(0, 0, Map.Hatchery.Depth / 2)
			assert(math.abs(Map.PlotCFrame(other):PointToObjectSpace(eggs.Position).X) >= last.Size / 2 + Map.Hatchery.Width / 2, "Brutplatz steht in einem Gehege")
			assert((Map.PondCFrame(other).Position - eggs.Position).Magnitude > 22.5, "Brutplatz steht in einem Teich")
			equal(Map.InPond(other, (pond * roblox.CFrame.new(0, 3, -13)).Position), other == plot, "Trainingszone")
		end
	end
end)

test("Brutplatz: 10 eigene Stufen, Nester frei, Schild im Weg von niemandem", function()
	local h = Harness.new({})
	local Builder, Creature, Map = h.Require(h.Shared.Builders.HatcheryBuilder), h.Require(h.Shared.Builders.Creature), Config.Map
	equal(#Config.Hatchery, 10)
	for level, info in Config.Hatchery do
		assert(Builder.Deco[info.Id], info.Id .. ": keine eigene Deko")
		local figure = Builder.Sculpt(level)
		for _, section in Creature.Sections(figure) do
			assert(#section.Pieces < 400, `{info.Id} {section.Name}: {#section.Pieces} Teile`)
		end
		for nest = 1, info.Nests do
			local at = Map.NestOffset(nest).Position
			assert(math.abs(at.X) + 2.2 < Map.Hatchery.Width / 2 and at.Z - 2.2 > 1 and at.Z + 1.8 < 16, info.Id .. ": Nest im Zaun")
			for _, group in figure.Groups do
				for _, piece in group.Pieces do
					local low, high = Creature.Bounds({ piece })
					local x, z = math.clamp(at.X, low.X, high.X) - at.X, math.clamp(at.Z, low.Z, high.Z) - at.Z
					assert(group.Name == "Places" or high.Y < 1.3 or x * x + z * z > 1.7, `{info.Id} {group.Name}: Teil steht auf Nest {nest}`)
				end
			end
		end
	end
end)

test("Schlucht: eine unsichtbare Wand sperrt das Ufer in voller Breite ab", function()
	local folder = buildMap(function() error("nicht verfügbar") end)
	local wall = folder:FindFirstChild("Barrier", true)
	assert(wall and wall.CanCollide and wall.Anchored and wall.Transparency == 1, "Wand fehlt")
	assert(wall.Size.X >= Config.Map.HubHalfWidth * 2 and wall.CFrame.Y + wall.Size.Y / 2 > 60 and wall.CFrame.Y - wall.Size.Y / 2 < 0, "Lücke")
	assert(wall.CFrame.Z - wall.Size.Z / 2 >= Config.Map.Shore.ZMax, "Wand steht im Angelbereich")
end)

test("Teiche: 20 eigene Formen, keine ragt heraus oder versperrt den Wurf", function()
	local h = Harness.new({})
	local PondBuilder = h.Require(h.Shared.Builders.PondBuilder)
	for level, pond in Config.Ponds do
		local figure, info = PondBuilder.Sculpt(level), PondBuilder.Info(level)
		local names, count = {}, 0
		for _, group in figure.Groups do
			assert(not names[group.Name], `{pond.Id}: Gruppe {group.Name} doppelt`)
			names[group.Name] = true
			assert(#group.Pieces <= 260, `{pond.Id} {group.Name}: {#group.Pieces} Teile`)
			for _, piece in group.Pieces do
				count += 1
				local at = piece.At.Position
				assert(math.abs(at.X) <= 11.6 and at.Z <= 29 and at.Z >= -12.8 or at.Y > 12 and math.abs(at.X) <= 14.5 and at.Z > 10, `{pond.Id} {group.Name}: {at} liegt ausserhalb`)
				assert(not (at.X > 5.6 and at.Z < -9.4), `{pond.Id} {group.Name}: {at} verdeckt das Schild`)
				local blocks = group.Spin == 0 and math.abs(at.X) < 2 and at.Z < 1 and at.Z > -12 and at.Y > info.Y + 2.5 and at.Y < 7
				assert(not blocks or group.Name == "Jet", `{pond.Id} {group.Name}: {at} versperrt den Wurf`)
			end
		end
		assert(count > 150 and count < 1600, `{pond.Id}: {count} Teile`)
		assert(info.Y < 4 and info.Radius <= 10.4, pond.Id)
		for _, golden in { true, false } do
			assert(PondBuilder.Catch(level, golden).PrimaryPart, "Fang fehlt")
		end
	end
end)

test("Bewegung: Pets laufen in jedem Gehege überall hin, nie durch Hindernisse und ohne Sprünge", function()
	local h = Harness.new({})
	local PetPath = h.Require(h.Shared.PetPath)
	for id in Config.Pets do
		assert(Config.Movement.Gaits[Config.Movement.Pets[id]], id .. ": keine Gangart")
	end
	for level, pen in Config.Pen do
		for _, item in { { Id = "Bunny" }, { Id = "VoidColossus" }, { Id = "VoidColossus", Size = "Titan" } } do
			local id = item.Id
			local gait = Config.Movement.Gaits[Config.Movement.Pets[id]]
			local spot = Config.Map.SlotOffset(pen.Slots, pen.Columns).Position
			local walk = { Level = level, Radius = PetPath.Radius(item), Seed = level * 77, X = spot.X, Z = spot.Z, Since = 1000, Speed = gait.Speed }
			local low, high, last, moved, rested = roblox.Vector3.one * 999, roblox.Vector3.one * -999, nil, 0, 0
			local leg
			for tick = 0, 6000 do -- zehn Minuten
				local now = 1000 + tick * 0.1
				local index = PetPath.LegIndex(walk, now)
				if not leg or leg.Index ~= index then leg = PetPath.Leg(walk, index) end
				local state = PetPath.At(walk, leg, now)
				local at = state.Position
				assert(PetPath.Free(level, at.X, at.Z, walk.Radius - 0.5), `{pen.Id} {id}: läuft bei {at} durch ein Hindernis`)
				assert(not last or (at - last).Magnitude < 1.7, `{pen.Id} {id}: springt bei {now}`)
				if state.Pace > 0 then moved += 1 else rested += 1 end
				last = at
				low = roblox.Vector3.new(math.min(low.X, at.X), 0, math.min(low.Z, at.Z))
				high = roblox.Vector3.new(math.max(high.X, at.X), 0, math.max(high.Z, at.Z))
			end
			assert(high.X - low.X > pen.Size * 0.5 and high.Z - low.Z > pen.Size * 0.4, `{pen.Id} {id}: bleibt in einer Ecke`)
			assert(moved > 1200 and rested > 1200, `{pen.Id} {id}: läuft {moved}, ruht {rested}`)
			local a, b = PetPath.Leg(walk, 40), PetPath.Leg(walk, 40)
			equal(a.Points[#a.Points], b.Points[#b.Points], "Weg ist nicht bei allen gleich")
		end
	end
end)

test("Figuren: grobe Fassung bleibt klein und skaliert mit", function()
	local h = Harness.new({})
	local builders = h.Shared.Builders
	local Creature, PetBuilder = h.Require(builders.Creature), h.Require(builders.PetBuilder)
	for id in Config.Pets do
		local model = PetBuilder.Build(id, 1, true)
		local count = 0
		for _, part in model:GetDescendants() do
			count += if part:IsA("BasePart") then 1 else 0
		end
		assert(count < 260, `{id}: {count} Teile`)
	end
	local lowA, highA = Creature.Extents(PetBuilder.Build("Fox"))
	local lowB, highB = Creature.Extents(PetBuilder.Build("Fox", 2))
	near((highB - lowB).Y, (highA - lowA).Y * 2, 0.01)
end)

test("Figuren: Server verschmilzt alle Eier, Angeln, Gehege und Teiche, Blender-Teile haben Vorrang", function()
	local store = roblox.Instance.new("Folder")
	local shared = { }
	local h = Harness.new({
		ReplicatedStorage = nil,
		GeometryService = { UnionAsync = function(_, main)
			local union = roblox.Instance.new("UnionOperation")
			union.Size = main.Size
			union.CFrame = main.CFrame
			return { union }
		end },
		ServerStorage = store,
	})
	local pack, mesh = roblox.Instance.new("Folder"), roblox.Instance.new("MeshPart")
	pack.Name, mesh.Name = "EggModels", "MeadowEgg_Body-solid"
	mesh.Parent = pack
	pack.Parent = store
	local models = {}
	h.Env.Instance = setmetatable({ new = function(class)
		local item = roblox.Instance.new(class)
		if class == "Folder" then
			shared.folder = item
			return setmetatable({}, { __newindex = function() end, __index = item })
		end
		return item
	end }, { __index = roblox.Instance })
	local Creature = h.Require(h.Shared.Builders.Creature)
	local assemble = Creature.Assemble
	Creature.Assemble = function(id, ...)
		local model = assemble(id, ...)
		models[id] = model
		-- der Ordner ist nur nachgebaut, deshalb hier abfangen
		return setmetatable({}, { __newindex = function() end, __index = function(_, key)
			return if key == "SetAttribute" or key == "GetDescendants" then function(_, ...) return (model :: any)[key](model, ...) end else nil
		end })
	end
	local ready = 0
	h.Require(h.Tree("src/server", "Server").CreatureBake).Start(function() ready += 1 end)
	local start = os.clock()
	while ready < 91 and os.clock() - start < 40 do
		task.wait()
	end
	equal(ready, 91)
	assert(models.RodWood and models.PondPuddle and models.FusionMachine and models.BossAbyss, "Angeln, Teiche, Reaktor oder Boss fehlen")
	local body = models.MeadowEgg:FindFirstChild("Body-solid")
	assert(body:IsA("MeshPart") and body.Size.Y > 1, "Blender-Ei fehlt")
	assert(models.DesertEgg:FindFirstChild("Body-solid"):IsA("UnionOperation"))
	assert(not models.Fox, "Pets baut jeder Client selbst")
	assert(models.MeadowEgg:GetAttribute("Items") == #models.MeadowEgg:GetDescendants())
end)

section("extras")
test("Neuer Spieler startet mit Standardwerten", function()
	assert(profile, "kein Spielstand")
	equal(profile.Data.Money, Config.Game.Start.Money)
	equal(profile.Data.EquippedRod, "Wood")
end)
local friend = newPlayer(77)
if active then
	game1.Added:Fire(friend)
	task.wait(0.1)
end
local function has(items, id) local n = 0 for _, item in items do n += if item.Id == id then 1 else 0 end return n end

test("Tauschen: beide müssen zweimal zustimmen, jede Änderung setzt zurück", function()
	local mine, theirs = profile.Data, game1.Data.Get(friend).Data
	local function me(...) task.wait(0.06) return game1.Call("Trade", ...) end
	local function you(...) task.wait(0.06) return game1.CallAs(friend, "Trade", ...) end
	local function last() for index = #game1.Events, 1, -1 do if game1.Events[index][1] == "TradeChanged" then return game1.Events[index][2] end end end
	mine.Pets = { a = { Id = "Fox", Size = "Huge", Grade = "Gold" }, b = { Id = "Bunny", Slot = 1 } }
	mine.Eggs = { e = { Id = "MeadowEgg" }, n = { Id = "MeadowEgg", Nest = 1, ReadyAt = 0 } }
	theirs.Pets, theirs.Eggs = { a = { Id = "Koi" } }, { x = { Id = "CandyEgg" } }
	equal((me("Ask", 1)), false, "mit sich selbst")
	equal((me("Ask", 999)), false)
	equal((me("Put", "Pet", "a", true)), false, "ohne Tausch")
	-- Anfrage ablehnen, ablaufen lassen, ausschalten
	assert(me("Ask", 77))
	equal((me("Ask", 77)), false, "doppelt gefragt")
	assert(you("Answer", 1, false))
	equal((you("Answer", 1, true)), false, "schon abgelehnt")
	serverNow += 5
	assert(me("Ask", 77))
	serverNow += Config.Market.Trade.AskSeconds + 1
	equal((you("Answer", 1, true)), false, "abgelaufen")
	assert(you("Allow", false))
	equal((me("Ask", 77)), false, "Anfragen sind aus")
	assert(you("Allow", true))
	assert(me("Ask", 77))
	assert(you("Answer", 1, true))
	equal((me("Ask", 77)), false, "tauscht schon")
	-- nur was frei liegt
	for _, bad in { { "Pet", "b" }, { "Egg", "n" }, { "Pet", "zzz" }, { "Quatsch", "a" }, { "Pet", 5 } } do equal((me("Put", bad[1], bad[2], true)), false) end
	equal((me("Ready", last().Version)), false, "leer")
	-- Shop-Ware nur, wenn sie bei beiden erlaubt ist
	local own = game1.Data.Get(player)
	own.Data.Eggs.paid = { Id = "PirateEgg" }
	own.Passes.NoPaidTrade = true
	local ok, text = me("Put", "Egg", "paid", true)
	assert(not ok and tostring(text):find("Shop"), "gekauftes Ei liegt im Tausch")
	own.Passes.NoPaidTrade = nil
	assert(me("Put", "Egg", "paid", true) and me("Put", "Egg", "paid", false))
	own.Data.Eggs.paid = nil
	task.wait(0.1)
	assert(me("Put", "Pet", "a", true))
	assert(me("Put", "Egg", "e", true))
	assert(you("Put", "Pet", "a", true))
	equal((me("Ready", last().Version)), false, "Sperre nach Änderung")
	serverNow += 4
	local seen = last().Version
	assert(me("Ready", seen))
	-- Betrugsversuch: kurz vor dem Zusagen etwas herausnehmen
	assert(you("Put", "Pet", "a", false))
	serverNow += 4
	equal((me("Ready", seen)), false, "alte Fassung bestätigt")
	equal(last().TheirReady or last().Ready, false, "Zusage blieb stehen")
	assert(you("Put", "Pet", "a", true))
	serverNow += 4
	assert(me("Ready", last().Version))
	assert(you("Ready", last().Version))
	assert(last().Confirm and mine.Pets.a, "zu früh getauscht")
	equal((you("Ready", last().Version)), false, "Bestätigung ohne Wartezeit")
	serverNow += 4
	assert(me("Ready", last().Version))
	assert(mine.Pets.a, "einer allein reicht nicht")
	assert(you("Ready", last().Version))
	equal(last(), nil)
	equal(`{has(mine.Pets, "Fox")} {has(mine.Pets, "Koi")} {has(mine.Eggs, "MeadowEgg")}`, "0 1 1")
	equal(`{has(theirs.Pets, "Fox")} {has(theirs.Pets, "Koi")} {has(theirs.Eggs, "MeadowEgg")}`, "1 0 1")
	for _, pet in theirs.Pets do equal(`{pet.Size} {pet.Grade}`, "Huge Gold") end
	-- verkauft, während es im Tausch liegt: nichts wandert
	serverNow += 5
	assert(you("Ask", 1))
	assert(me("Answer", 77, true))
	assert(you("Put", "Egg", "x", true))
	theirs.Eggs.x = nil
	for _ = 1, 2 do
		serverNow += 4
		local version = last().Version
		assert(me("Ready", version))
		assert(you("Ready", version))
	end
	equal(last(), nil)
	equal(has(mine.Eggs, "CandyEgg"), 0, "Ei verdoppelt")
	-- abbrechen
	serverNow += 5
	assert(you("Ask", 1))
	assert(me("Answer", 77, true))
	assert(me("Cancel"))
	equal((you("Put", "Pet", "a", true)), false)
end)

test("Eiermarkt: anbieten, kaufen, zurückholen, Händler mit begrenzter Ware", function()
	local mine, theirs = profile.Data, game1.Data.Get(friend).Data
	local function me(...) task.wait(0.11) return game1.Call("Market", ...) end
	local function you(...) task.wait(0.11) return game1.CallAs(friend, "Market", ...) end
	mine.Eggs = { e = { Id = "CandyEgg" }, f = { Id = "SnowEgg" }, n = { Id = "MeadowEgg", Nest = 1, ReadyAt = 0 } }
	theirs.Eggs, theirs.Money, mine.Money = {}, 5000, 0
	for _, bad in { { "n", 5 }, { "zzz", 5 }, { "e", 0 }, { "e", -5 }, { "e", 0 / 0 }, { "e", math.huge }, { "e", "5" }, { {}, 5 } } do
		equal((me("Sell", bad[1], bad[2])), false)
	end
	assert(me("Sell", "e", 3000.7))
	assert(me("Sell", "f", 9000))
	equal(mine.Eggs.e, nil)
	local _, offers = you("List")
	equal(#offers, 2)
	equal((me("Buy", 1, "e", 3000)), false, "eigenes Ei")
	equal((you("Buy", 1, "e", 1)), false, "falscher Preis")
	equal((you("Buy", 1, "f", 9000)), false, "zu teuer")
	assert(you("Buy", 1, "e", 3000))
	equal((you("Buy", 1, "e", 3000)), false, "zweimal gekauft")
	equal(has(theirs.Eggs, "CandyEgg"), 1)
	assert(theirs.Money < 2100 and mine.Money >= 3000, "Geld stimmt nicht")
	equal((you("Back", "f")), false, "fremdes Angebot")
	assert(me("Back", "f"))
	equal(`{has(mine.Eggs, "SnowEgg")} {next(mine.Market)}`, "1 nil")
	-- Händler
	local slot = Formulas.MarketSlot(clock)
	local stock = Formulas.MarketStock(slot, mine)
	local item = stock[1]
	mine.Money = 0
	equal((me("Stock", slot, item.Index, item.Egg)), false, "ohne Geld")
	mine.Money = 1e12
	equal((me("Stock", slot - 1, item.Index, item.Egg)), false, "alte Ware")
	equal((me("Stock", slot, 99, item.Egg)), false)
	equal((me("Stock", slot, item.Index, "CosmosRareEgg")), false)
	local before = has(mine.Eggs, item.Egg)
	for _ = 1, item.Count do assert(me("Stock", slot, item.Index, item.Egg)) end
	equal((me("Stock", slot, item.Index, item.Egg)), false, "ausverkauft")
	equal(has(mine.Eggs, item.Egg), before + item.Count)
end)
test("Freunde-Bonus: beide bekommen ihn, höchstens fünf zählen, beim Gehen ist er weg", function()
	local function boost(kind) return Formulas.Boost(profile.Passes, kind) end
	local base = boost("Money")
	equal(#profile.Passes.Friends.List, 0, "Fremde zählen nicht")
	local buddies = {}
	for id = 81, 86 do
		befriended[id] = { [1] = if id == 82 then "Fehler" else true }
		local buddy = newPlayer(id)
		table.insert(buddies, buddy)
		game1.Added:Fire(buddy)
		if id == 81 then
			task.wait(0.1)
			equal(string.format("%.2f %.2f", boost("Money") / base, profile.Passes.Friends.Luck), "1.10 1.05")
			equal(game1.Data.Get(buddy).Passes.Friends.List[1].Id, 1, "nur eine Seite hat den Bonus")
		end
	end
	task.wait(2.3)
	equal(#profile.Passes.Friends.List, 6, "Abfrage nicht wiederholt")
	equal(string.format("%.2f %.2f", profile.Passes.Friends.Money, profile.Passes.Friends.Luck), "1.50 1.25")
	for _, buddy in buddies do game1.Removing:Fire(buddy) end
	task.wait(0.3)
	equal(#profile.Passes.Friends.List, 0)
	equal(boost("Money"), base)
end)
test("Boss: kommt, zählt faire Züge, belohnt nur wer mitzieht", function()
	local data, boss, world = profile.Data, game1.Config.Boss, game1.Workspace
	local home = root.Position
	local function phase() return world:GetAttribute("BossPhase") end
	local function pull(n) serverNow += 1 task.wait(0.11) return game1.Call("BossPull", n) end
	local function eggs() local n = 0 for _ in data.Eggs do n += 1 end return n end
	local function step(seconds) serverNow += seconds task.wait(0.35) end
	if phase() then step(boss.WarnSeconds) step(boss.FightSeconds) step(boss.EndSeconds) end
	equal(phase(), nil)
	equal((pull(5)), false, "ohne Boss")
	step(boss.EverySeconds + 1)
	equal(phase(), "Warn")
	local first = world:GetAttribute("BossId")
	equal((pull(5)), false, "zu früh")
	step(boss.WarnSeconds)
	equal(phase(), "Fight")
	for _, bad in { "5", 0, -3, 0 / 0, {} } do equal((pull(bad)), false) end
	root.Position = roblox.Vector3.new(0, 3, -200)
	equal((pull(5)), false, "zu weit weg")
	root.Position = home
	local ok, count = pull(1e9)
	assert(ok, count)
	equal(count, boss.Burst, "Autoklicker")
	near(world:GetAttribute("BossHealth"), 1 - boss.Burst / boss.Pulls, 1e-6)
	local _, second = pull(math.huge)
	equal(second, boss.Burst * 2)
	near(world:GetAttribute("BossHealth"), 1 - (boss.Burst * 2 + boss.MegaPower - 1) / boss.Pulls, 1e-6, "Mega-Zug")
	local money, before = data.Money, eggs()
	data.BossWins = boss.PetSure - 1
	for _ = 1, 40 do
		if phase() ~= "Fight" then break end
		pull(6)
	end
	equal(phase(), "Won")
	-- Boss-Pet: beim 25. Sieg ohne eins ist es sicher, und zwar das dieses Bosses
	local prize
	for _, entry in boss.List do prize = if entry.Id == first then entry.Pet else prize end
	local won
	for uid, pet in data.Pets do won = if pet.Id == prize then uid else won end
	assert(won and data.Index[prize] and data.BossWins == 0, "kein Boss-Pet")
	local item = data.Pets[won]
	equal(Formulas.BossBonus(data), 1, "Bonus nur im Gehege")
	item.Slot = 999
	near(Formulas.BossBonus(data), 1 + boss.PetBonus, 1e-9)
	data.Pets.zwilling = { Id = prize, Slot = 998 }
	near(Formulas.BossBonus(data), 1 + boss.PetBonus, 1e-9, "gleiche zählen einmal")
	data.Pets.zwilling, data.Pets[won] = nil, nil
	-- reine Weltklasse im Gehege: das Boss-Pet gehört wegen des Bonus trotzdem zu den besten
	local mine, level = data.Pets, data.PenLevel
	data.Pets, data.PenLevel = { boss = { Id = prize } }, #game1.Config.Pen
	for index = 1, game1.Config.Pen[#game1.Config.Pen].Slots do data.Pets["w" .. index] = { Id = "NovaLion" } end
	task.wait(0.52)
	assert(game1.Call("PlaceBestPets"))
	assert(data.Pets.boss.Slot, "Best Pets vergisst den Bonus")
	data.Pets, data.PenLevel = mine, level
	equal(eggs(), before + 2, "bester Angler bekommt zwei Eier")
	assert(data.Money >= money + boss.Reward.Min, "kein Geld")
	equal((pull(5)), false, "schon besiegt")
	step(boss.EndSeconds)
	equal(phase(), nil)
	-- der nächste entkommt: wer kaum mitgezogen hat, bekommt nichts
	step(boss.EverySeconds + 1)
	assert(world:GetAttribute("BossId") ~= first, "derselbe Boss zweimal")
	step(boss.WarnSeconds)
	assert(pull(1))
	before = eggs()
	step(boss.FightSeconds)
	equal(phase(), "Gone")
	equal(eggs(), before)
	step(boss.EndSeconds)
	equal(phase(), nil)
end)
test("Index-Belohnungen: dauerhaft, nur einmal, nur mit genug Pets der Welt", function()
	local data, passes = profile.Data, profile.Passes
	local index = data.Index
	local function claim(...) task.wait(0.22) return game1.Call("ClaimIndex", ...) end
	local money, strength, luck = Formulas.MoneyMultiplier(data, passes), Formulas.StrengthMultiplier(data, passes), Formulas.PetLuck(0, passes)
	data.Index = { Bunny = 9, Fox = 1, LuckyCat = 1, Koi = 1 }
	equal((claim("Meadow", 3)), false, "zu früh")
	data.Index.StagBeetle = 1
	for _, bad in { { "Quatsch", 3 }, { "Meadow", 2 }, { "Meadow", "3" }, { {}, 0 / 0 }, { "Meadow", 4 }, { "Sakura", 3 } } do
		equal((claim(bad[1], bad[2])), false)
	end
	local ok, text = claim("Meadow", 3)
	assert(ok, text)
	near(Formulas.MoneyMultiplier(data, passes), money * 1.05, 1e-9)
	equal((claim("Meadow", 3)), false, "zweimal")
	for _, id in { "MossDeer", "Treant", "GaiaButterfly" } do data.Index[id] = 1 end
	for _, need in { 4, 5, 6 } do assert(claim("Meadow", need)) end
	near(Formulas.MoneyMultiplier(data, passes), money * 1.25, 1e-9)
	near(Formulas.StrengthMultiplier(data, passes), strength * 1.25, 1e-9)
	near(Formulas.PetLuck(0, passes), luck * 1.05, 1e-9)
	near(Formulas.Boost(passes, "Hatch"), 1, 1e-9)
	data.Index, data.IndexRewards, passes.Index = index, {}, nil
end)
test("Aufgaben: vier verschiedene am Tag, zählen mit, jede Belohnung nur einmal", function()
	local data, log = profile.Data, game1.QuestLog
	local start = { Money = data.Money, Strength = data.Strength, Eggs = data.Eggs, Hatched = data.Stats.Hatched }
	local quests = data.Quests
	equal(#quests.List, 4)
	equal(quests.Egg, "MeadowRareEgg")
	for day = 1, 40 do -- jeder Tag: verschiedene, schaffbare Aufgaben
		data.Quests.Day = 0
		log.Refresh(profile)
		local seen = {}
		for _, entry in data.Quests.List do
			assert(not seen[entry.Id] and entry.Goal > 0 and entry.Id ~= "Fuse", entry.Id)
			seen[entry.Id] = true
			if entry.Id == "Distance" then assert(entry.Goal <= Formulas.ThrowDistance(data.Strength, Config.Game.Throw.PerfectFactor), "unerreichbar") end
		end
	end
	data.Quests.List = { { Id = "Catch", Goal = 3, Have = 0 }, { Id = "Distance", Goal = 40, Have = 0 }, { Id = "Sell", Goal = 2, Have = 0 }, { Id = "Train", Goal = 1, Have = 0 } }
	data.Eggs = { a = { Id = "MeadowEgg" }, b = { Id = "MeadowEgg" }, c = { Id = "MeadowEgg", Nest = 1, ReadyAt = clock + 999 } }
	local function claim(which) task.wait(0.32) return game1.Call("ClaimQuest", which) end
	for _, bad in { 1, 0, 9, "Bonus", "1", 0 / 0 } do equal((claim(bad)), false, tostring(bad)) end
	assert(game1.Call("SellAll", "Egg", "Common"))
	equal(data.Quests.List[3].Have, 2, "Verkauf")
	log.Add(profile, "Catch", 2)
	log.Add(profile, "Catch", 5)
	equal(data.Quests.List[1].Have, 3, "über das Ziel hinaus")
	log.Add(profile, "Distance", 25.7, true)
	log.Add(profile, "Distance", 20, true)
	equal(data.Quests.List[2].Have, 25, "bester Wurf zählt")
	log.Add(profile, "Distance", 41, true)
	local money = data.Money
	local ok, label = claim(1)
	assert(ok, label)
	assert(data.Money >= money + 300)
	equal((claim(1)), false, "zweimal abgeholt")
	equal((claim("Bonus")), false, "Bonus zu früh")
	log.Add(profile, "Train", 1)
	assert(claim("Bonus"))
	local gold = 0
	for _, egg in data.Eggs do gold += if egg.Id == "MeadowRareEgg" then 1 else 0 end
	equal(gold, 1)
	equal((claim("Bonus")), false, "Bonus zweimal")
	clock += 86400
	equal((claim(2)), false, "Aufgabe von gestern")
	assert(#data.Quests.List == 4 and not data.Quests.Bonus and data.Quests.List[1].Have == 0, "kein neuer Tag")
	clock -= 86400
	-- nach einem Rebirth bleibt der Weitwurf schaffbar
	data.Quests.List = { { Id = "Distance", Goal = 400, Have = 60 } }
	log.Ease(profile)
	assert(data.Quests.List[1].Goal < 60 and data.Quests.List[1].Have <= data.Quests.List[1].Goal)
	data.Money, data.Strength, data.Eggs, data.Stats.Hatched = start.Money, start.Strength, start.Eggs, start.Hatched
	data.Quests = quests
end)
test("Bestenlisten: Tags für die ersten drei, über alle Server", function()
	local data = profile.Data
	local money, strength, best = data.Money, data.Strength, data.Stats.BestDistance
	local stores = {}
	for name, values in ranks do stores[name:match("_(%a+)$")] = values end
	local function code(value) return math.floor(math.log10(1 + value) * 1e12) end
	local head = roblox.Instance.new("Part")
	head.Name = "Head"
	head.Parent = player.Character
	local function tags()
		task.wait(3.3)
		local list, gui = {}, head:FindFirstChild("RankTags")
		for _, label in if gui then gui:GetChildren() else {} do table.insert(list, label.Text) end
		table.sort(list)
		return table.concat(list, ","), gui
	end
	assert(game1.Call("Admin", "Title", 1, "")) -- zeichnet wie beim Erscheinen neu
	-- sofort sichtbar, noch bevor der gemeinsame Stand da ist
	data.Money, data.Strength, data.Stats.BestDistance = 1e300, 5000, 0
	equal((tags()), "💪 #1 KRAFT,💰 #1 GELD")
	equal(player:GetAttribute("Rank"), "Money:1")
	-- Spieler anderer Server
	for id, value in { 9e4, 8e4, 7e4 } do stores.Strength[tostring(100 + id)] = code(value) end
	stores.Money["101"] = code(5e200)
	stores.Distance["101"] = code(157)
	data.Stats.BestDistance = 120
	local list, before = tags()
	equal(list, "🎣 #2 WURF,💰 #1 GELD", "Kraft ist jetzt Platz 4")
	local low = before.StudsOffsetWorldSpace.Y
	assert(game1.Call("Admin", "Title", 1, "VIP"))
	assert(head.RankTags.StudsOffsetWorldSpace.Y > low + 1, "Tag verdeckt den Titel")
	near(10 ^ (stores.Strength["1"] / 1e12) - 1, 5000, 0.001, "nicht für andere Server gespeichert")
	-- wer nichts mehr hat, verschwindet aus der Liste
	data.Stats.BestDistance = 0
	equal((tags()), "💰 #1 GELD")
	equal(stores.Distance["1"], nil)
	-- Admins stehen nicht in der Liste, auch alte Einträge verschwinden
	assert(stores.Money["1"])
	game1.Config.Ranks.ShowAdmins = false
	equal((tags()), "", "Admin hat noch einen Tag")
	equal(player:GetAttribute("Rank"), nil)
	for id, values in stores do equal(values["1"], nil, id) end
	assert(stores.Money["101"], "andere Spieler gelöscht")
	assert(game1.Call("Admin", "Title", 1, ""))
	for _, values in stores do table.clear(values) end
	data.Money, data.Strength, data.Stats.BestDistance = money, strength, best
	head:Destroy()
	player:SetAttribute("Rank", nil)
end)
test("Codes: anlegen, einmal einlösen, Grenzen, löschen", function()
	local data = profile.Data
	local money, eggs, pets, index = data.Money, data.Eggs, data.Pets, data.Index
	data.Eggs, data.Pets, data.Index = {}, {}, {}
	local function admin(...) task.wait(0.11) return game1.Call("Admin", ...) end
	local function make(name, gift, hours, max) return admin("MakeCode", 1, name, gift, hours or 0, max or 0) end
	local function redeem(text) task.wait(1.02) return game1.Call("RedeemCode", text) end
	local function size(items) local n = 0 for _ in items do n += 1 end return n end
	equal((redeem("fisch 100")), false, "gibt es noch nicht")
	assert(make("Fisch100", { Kind = "Money", Amount = 5000 }))
	equal((make("FISCH100", { Kind = "Money", Amount = 1 })), false, "doppelt")
	for _, bad in { { "ab", { Kind = "Money", Amount = 5 } }, { "MÜLL", { Kind = "Money", Amount = 5 } }, { "OK1", { Kind = "Money", Amount = 0 / 0 } }, { "OK1", { Kind = "Money", Amount = -5 } },
		{ "OK1", { Kind = "Egg", Id = "Quatsch", Amount = 1 } }, { "OK1", { Kind = "Egg", Id = "MeadowEgg", Amount = 1e6 } }, { "OK1", { Kind = "Pet", Id = "Fox", Size = "Quatsch" } }, { "OK1", "Quatsch" }, { "OK1", { Kind = "Money", Amount = 5 }, 7 } } do
		equal((make(table.unpack(bad))), false, bad[1])
	end
	local ok, gift = redeem(" fisch 100 ")
	assert(ok, gift)
	equal(gift.Label, "$5K")
	equal(data.Money, money + 5000)
	equal((redeem("FISCH100")), false, "zweimal eingelöst")
	equal(data.Money, money + 5000)
	-- begrenzt und mit Ablaufzeit
	assert(make("EIER", { Kind = "Egg", Id = "MeadowEgg", Amount = 3 }, 1, 100))
	assert(database.Shared_Codes:find("EIER"), "nicht gespeichert")
	assert(redeem("eier"))
	equal(size(data.Eggs), 3)
	local stored = serde.decode("json", database.Shared_Codes)
	equal(stored.EIER.Used, 1)
	-- auf einem anderen Server inzwischen aufgebraucht
	data.Codes.EIER, stored.EIER.Used = nil, 100
	database.Shared_Codes = serde.encode("json", stored)
	equal((redeem("eier")), false, "zu oft")
	equal(size(data.Eggs), 3)
	assert(make("FUCHS", { Kind = "Pet", Id = "Fox", Size = "Titan" }, 1))
	clock += 3601
	equal((redeem("fuchs")), false, "abgelaufen")
	clock -= 3601
	dataStoreFails = true
	equal((make("NEU", { Kind = "Money", Amount = 5 })), false, "ohne Speicher")
	dataStoreFails = false
	equal((redeem("neu")), false, "nie gespeichert")
	assert(redeem("fuchs"))
	local _, pet = next(data.Pets)
	equal(pet.Id .. pet.Size .. data.Index.Fox, "FoxTitan1")
	-- voller Rucksack: Code bleibt gültig
	assert(make("VOLL", { Kind = "Egg", Id = "MeadowEgg", Amount = 10 }))
	for n = 1, Config.Game.Limits.MaxEggs do data.Eggs["voll" .. n] = { Id = "MeadowEgg" } end
	equal((redeem("voll")), false)
	equal(data.Codes.VOLL, nil)
	-- gelöscht und neu angelegt: wieder einlösbar
	assert(admin("DropCode", 1, "FISCH100"))
	equal((redeem("FISCH100")), false, "gelöscht")
	clock += 1
	assert(make("FISCH100", { Kind = "Strength", Amount = 10 }))
	assert(redeem("FISCH100"))
	local _, list = admin("Codes", 1)
	equal(#list, 4)
	equal(list[1].Name, "FISCH100")
	equal(list[1].Used, 1)
	for _, row in list do assert(admin("DropCode", 1, row.Name)) end
	clock -= 1
	data.Money, data.Strength, data.Eggs, data.Pets, data.Index, data.Codes = Config.Game.Start.Money, Config.Game.Start.Strength, eggs, pets, index, {}
end)
test("Einführung: beginnt beim ersten Schritt, wer schon gespielt hat, überspringt sie", function()
	local data = profile.Data
	equal(data.Tutorial, 1)
	data.Tutorial, data.Stats.Hatched = 0, 3
	task.wait(0.5)
	equal(data.Tutorial, -1, "alter Spielstand")
	data.Tutorial, data.Stats.Hatched = 0, 0
	task.wait(0.5)
	equal(data.Tutorial, 1)
end)
test("Einführung: jeder Schritt zählt erst, wenn er geschafft ist, am Ende gibt es Geld", function()
	local data = profile.Data
	local old, spot = { Eggs = data.Eggs, Pets = data.Pets }, root.Position
	local function tick(expected, text)
		task.wait(0.5)
		equal(data.Tutorial, expected, text)
	end
	data.Eggs, data.Pets = { t = { Id = "MeadowEgg" } }, {}
	tick(1, "ohne Wurf")
	data.Stats.Casts += 1
	tick(2, "Wurf")
	tick(2, "ohne Nest")
	data.Eggs.t.Nest, data.Eggs.t.ReadyAt = 1, clock + 99
	tick(3, "Nest")
	tick(3, "ohne Schlüpfen")
	data.Stats.Hatched += 1
	tick(4, "geschlüpft")
	data.Pets = { p = { Id = "Fox" } }
	tick(4, "Pet im Rucksack")
	data.Pets.p.Slot = 1
	tick(5, "Gehege")
	player:SetAttribute("Training", 1)
	tick(6, "Training")
	player:SetAttribute("Training", nil)
	root.Position = Config.Map.Stands.Rods.Position + roblox.Vector3.new(9, 3, 0)
	tick(7, "Angelstand")
	local money = data.Money
	root.Position = Config.Map.Stands.Fusion.Position + roblox.Vector3.new(-12, 3, 0)
	tick(-1, "Reaktor")
	assert(data.Money >= money + Config.Tutorial.Reward, "Belohnung fehlt")
	-- noch einmal ansehen (Admin) und überspringen
	assert(game1.Call("Tutorial", "Restart"))
	equal(data.Tutorial, 1)
	task.wait(0.35)
	equal((game1.Call("Tutorial", "Quatsch")), false)
	task.wait(0.35)
	assert(game1.Call("Tutorial", "Skip"))
	equal(data.Tutorial, -1)
	data.Eggs, data.Pets, root.Position = old.Eggs, old.Pets, spot
	data.Money, data.Stats.Casts, data.Stats.Hatched = Config.Game.Start.Money, 0, 0
end)
section("ablauf")
profile.Data.Quests = { Day = clock // 86400, List = { { Id = "Catch", Goal = 99, Have = 0 }, { Id = "Hatch", Goal = 99, Have = 0 }, { Id = "Train", Goal = 99, Have = 0 }, { Id = "Fuse", Goal = 99, Have = 0 } }, Egg = "MeadowRareEgg", Bonus = false }
test("Wurf: Server berechnet Weite selbst, Ei kommt erst nach dem Einholen", function()
	local good, round = game1.Call("StartBar")
	assert(good, round)
	-- Zeitpunkt, an dem der Zeiger genau die Mitte trifft
	local t = math.acos(1 - 2 * round.Center) / (2 * math.pi) * round.Period
	serverNow += t
	local hit, result = game1.Call("StopBar", round.Id, serverNow)
	assert(hit, result)
	equal(result.Rating, "Perfect")
	near(result.Distance, Formulas.ThrowDistance(Config.Game.Start.Strength, 1.15), 1e-6)
	equal(next(profile.Data.Eggs), nil, "Ei zu früh")
	local again = game1.Call("StopBar", round.Id, serverNow)
	equal(again, false, "Runde doppelt gewertet")
	task.wait(0.25)
	equal((game1.Call("StartBar")), false, "neuer Wurf während des Einholens")
	task.wait(4)
	assert(next(profile.Data.Eggs), "Ei fehlt")
	serverNow += 10
end)
test("Gefälschte Klickzeit wird auf das Latenzfenster begrenzt", function()
	local good, round = game1.Call("StartBar")
	assert(good, round)
	serverNow += 5
	local perfect = round.Start + math.acos(1 - 2 * round.Center) / (2 * math.pi) * round.Period
	local hit, result = game1.Call("StopBar", round.Id, perfect)
	assert(hit, result)
	local earliest = Formulas.BarPosition(5 - 0.25, round.Period)
	near(result.Pointer, earliest, 1e-6)
	serverNow += 10
	task.wait(0.25)
	local good2, round2 = game1.Call("StartBar")
	assert(good2, round2)
	equal((game1.Call("StopBar", round2.Id, 0 / 0)), false, "NaN akzeptiert")
end)
test("Kein Wurf abseits des Ufers", function()
	root.Position = roblox.Vector3.new(0, 3, -120)
	task.wait(0.25)
	equal((game1.Call("StartBar")), false)
	root.Position = roblox.Vector3.new(0, 3, -5)
end)
test("Käufe: ohne Geld nein, mit Geld ja, Reihenfolge erzwungen", function()
	equal((game1.Call("BuyRod", "Bamboo")), false)
	profile.Data.Money = 1e6
	task.wait(0.25)
	equal((game1.Call("BuyRod", "Iron")), false, "Angel übersprungen")
	task.wait(0.25)
	equal((game1.Call("BuyRod", "Bamboo")), true)
	near(profile.Data.Money, 1e6 - Config.Rods[2].Price, 5)
	equal(profile.Data.EquippedRod, "Bamboo")
end)
test("Ungültige Eingaben werden abgewiesen", function()
	for _, case in {
		{ "BuyRod", {} }, { "PlaceEgg", 7 }, { "HatchEgg", "nope" },
		{ "SellItem", "Egg", "nope" }, { "SellItem", "Money", "u1" }, { "SellAll", "Egg", "Quatsch" }, { "ClaimPlaytime", 99 }, { "ClaimPlaytime", "1" },
	} do
		equal((game1.Call(table.unpack(case))), false, case[1])
	end
end)
test("Training: auf Knopfdruck alle 5 Sekunden Kraft am eigenen Teich, das Schild baut ihn gegen Geld aus", function()
	local data = profile.Data
	local cf = game1.Config.Map.PondCFrame(1)
	task.wait(3) -- das Ei aus dem letzten Wurf am See kommt noch an
	local before, back = data.Strength, root.Position
	local eggs = 0
	for _ in data.Eggs do eggs += 1 end
	local plots = game1.Workspace.Plots
	local puddle = plots:FindFirstChild("PondPuddle", true)
	assert(puddle and (puddle.PrimaryPart.CFrame.Position - cf.Position).Magnitude < 0.01, "Teich fehlt")
	local user = profile.Player
	local perCatch = Formulas.TrainStrength(1, Formulas.StrengthMultiplier(data, {}))
	equal(perCatch, 20 * Formulas.Rod(data.EquippedRod).Multiplier, "20 mal Angel")
	-- fremder Teich zählt nicht
	root.Position = (game1.Config.Map.PondCFrame(2) * roblox.CFrame.new(0, 3, -13)).Position
	equal((game1.Call("SetTraining", true)), false, "fremder Teich")
	equal(user:GetAttribute("Training"), nil)
	root.Position = (cf * roblox.CFrame.new(0, 3, -13)).Position
	local money = data.Money
	equal((game1.Call("StartBar")), false, "am Teich gibt es keine Power-Bar")
	task.wait(0.5)
	equal(user:GetAttribute("Training"), nil, "trainiert ohne Knopfdruck")
	assert(plots:FindFirstChild("TrainPrompt", true), "Knopf am Teich fehlt")
	assert(game1.Call("SetTraining", true))
	task.wait(4.5)
	equal(data.Strength, before, "Kraft zu früh")
	task.wait(1.2)
	near(data.Strength, before + perCatch, 1e-6, "genau ein Gewinn nach 5 Sekunden")
	equal(user:GetAttribute("Training"), 1)
	equal(data.PondLevel, 1, "Training allein baut den Teich nicht aus")
	local event
	for _, entry in game1.Events do
		event = if entry[1] == "Trained" then entry else event
	end
	equal(event[2], perCatch)
	root.Position = back
	task.wait(0.4)
	local after = data.Strength
	task.wait(0.6)
	equal(data.Strength, after, "Kraft ohne Teich")
	equal(user:GetAttribute("Training"), nil, "Anzeige läuft weiter")
	-- wieder anfangen und mit dem Knopf aufhören
	root.Position = (cf * roblox.CFrame.new(0, 3, -13)).Position
	assert(game1.Call("SetTraining", true))
	equal(user:GetAttribute("Training"), 1)
	task.wait(0.15)
	assert(game1.Call("SetTraining", false))
	equal(user:GetAttribute("Training"), nil, "hört nicht auf")
	root.Position = back
	-- Ausbau am Schild
	local price = game1.Config.Ponds[2].Price
	local sign = plots:FindFirstChild("PondSign", true)
	assert(sign and sign:FindFirstChildOfClass("ClickDetector") and sign:FindFirstChildOfClass("ProximityPrompt"), "Schild fehlt")
	local spot = cf:PointToObjectSpace(sign.CFrame.Position)
	assert(math.abs(spot.X) + game1.Config.Map.Sign.Width / 2 < 12.6 and spot.Z < -10, "Schild steht falsch")
	equal(sign.Parent.Button:GetAttribute("Price"), price)
	local pen = plots:FindFirstChild("PenSign", true)
	assert(pen and pen:FindFirstChildOfClass("ClickDetector"), "Schild am Gehege fehlt")
	equal(pen:FindFirstChildOfClass("ProximityPrompt"):GetAttribute("Upgrade"), "Pen")
	equal(pen.Parent.Button:GetAttribute("Price"), game1.Config.Pen[data.PenLevel + 1].Price)
	for _, item in plots:GetDescendants() do
		equal(item:GetAttribute("Panel"), nil, "am Grundstück geht noch ein Fenster auf")
	end
	money = data.Money
	data.Money = price - 1
	equal((game1.Call("UpgradePond")), false, "ohne Geld")
	equal(data.PondLevel, 1)
	data.Money = money + price
	task.wait(0.35)
	local bought, level = game1.Call("UpgradePond")
	assert(bought, level)
	equal(data.PondLevel, 2)
	assert(data.Money >= money and data.Money < money + price, "Preis nicht abgezogen")
	assert(plots:FindFirstChild("PondTub", true) and not plots:FindFirstChild("PondPuddle", true), "Teich nicht gewechselt")
	local now = 0
	for _ in data.Eggs do now += 1 end
	equal(now, eggs, "Training darf keine Eier geben")
	assert(data.Money >= money, "Training kostet Geld")
	assert(not game1.HasRemote("Train"), "Kraft ist noch käuflich")
	root.Position = back
	serverNow += 100
end)
local eggUid
test("Ei platzieren, warten, schlüpfen -> Pet verdient Geld", function()
	eggUid = next(profile.Data.Eggs)
	assert(game1.Call("PlaceEgg", eggUid, 2))
	equal(profile.Data.Eggs[eggUid].Nest, 2, "gewünschtes Nest")
	equal((game1.Call("HatchEgg", eggUid)), false, "zu früh geschlüpft")
	clock += 600
	task.wait(0.35)
	local good, petId = game1.Call("HatchEgg", eggUid)
	assert(good, petId)
	equal(profile.Data.Eggs[eggUid], nil)
	local _, pet = next(profile.Data.Pets)
	equal(pet.Id, petId)
	equal(pet.Slot, nil, "Pet soll in der Hotbar landen")
	assert(game1.Call("PlacePet", (next(profile.Data.Pets))))
	equal(pet.Slot, 1)
	task.wait(0.35)
	equal((game1.Call("HatchEgg", eggUid)), false, "doppelt geschlüpft")
	local money = profile.Data.Money
	task.wait(1.2)
	assert(profile.Data.Money > money, "kein Einkommen")
end)
test("Platziertes Pet ist unverkäuflich, eingepacktes nicht", function()
	local uid = next(profile.Data.Pets)
	equal((game1.Call("SellItem", "Pet", uid)), false)
	assert(game1.Call("StorePet", uid))
	task.wait(0.1)
	assert(game1.Call("PlacePet", uid))
end)
test("Pet steht dort, wo man hinklickt", function()
	local uid, pet = next(profile.Data.Pets)
	local PetPath = game1.PetPath
	local function place(x, z)
		task.wait(0.12)
		assert(game1.Call("StorePet", uid))
		equal(pet.Spot, nil)
		assert(game1.Call("PlacePet", uid, x, z))
		equal((game1.Call("PlacePet", uid, x, z)), false, "doppelt platziert")
		equal(pet.Slot, 1)
		return pet.Spot
	end
	local spot = place(5.254, 15)
	near(spot[1], 5.25, 0.001)
	equal(spot[2], 15)
	-- Klick auf Zaun, Eingang oder Gebäude: nächste freie Stelle
	for _, at in { { 0, 0 }, { 17.5, 15 }, { 0, 34 }, { 900, -900 } } do
		local moved = place(at[1], at[2])
		assert(PetPath.Free(1, moved[1], moved[2], PetPath.Radius(pet) - 0.1), "Pet steckt fest")
	end
	-- unsinnige Werte: normaler Platz
	for _, bad in { { 0 / 0, 15 }, { 5, math.huge }, { "5", 15 }, { 5 }, { {}, {} } } do
		equal(place(bad[1], bad[2]), nil)
	end
end)
test("Brutplatz: eigenes Schild, mehr Nester, Eier schlüpfen schneller", function()
	local data, folder = profile.Data, game1.Workspace.Plots
	assert(folder:FindFirstChild("HatcheryStraw", true), "Brutplatz fehlt")
	local sign = folder:FindFirstChild("HatcherySign", true)
	equal(sign:FindFirstChildOfClass("ProximityPrompt"):GetAttribute("Upgrade"), "Hatchery")
	local money = data.Money
	data.Money = 0
	equal((game1.Call("UpgradeHatchery")), false, "ohne Geld")
	data.Money = money + Config.Hatchery[2].Price
	task.wait(0.35)
	assert(game1.Call("UpgradeHatchery"))
	equal(data.HatchLevel, 2)
	assert(folder:FindFirstChild("HatcheryBlossom", true) and not folder:FindFirstChild("HatcheryStraw", true), "nicht umgebaut")
	data.Eggs.x1, data.Eggs.x2 = { Id = "CosmosEgg" }, { Id = "CosmosEgg" }
	assert(game1.Call("PlaceEgg", "x1", 3), "drittes Nest")
	equal(data.Eggs.x1.Nest, 3)
	near(data.Eggs.x1.ReadyAt - clock, 300 / 1.1, 2)
	task.wait(0.12)
	assert(game1.Call("PlaceEgg", "x2", 4))
	assert(data.Eggs.x2.Nest <= 3, "Nest gibt es noch nicht")
	data.Eggs.x1, data.Eggs.x2 = nil, nil
end)
test("Fusion: nur am Gerät, nur gleiche Pets aus dem Rucksack, fünf werden eins", function()
	local data = profile.Data
	local before = data.Pets
	data.Pets = { p = { Id = "Fox", Slot = 1 }, big = { Id = "Fox", Size = "Huge" }, other = { Id = "Kitsune" } }
	for index = 1, 11 do data.Pets["f" .. index] = { Id = "Fox" } end
	local function fuse(...)
		task.wait(0.52)
		return game1.Call("Fuse", ...)
	end
	local old = root.Position
	root.Position = roblox.Vector3.new(0, 3, -5)
	equal((fuse("Fox/Normal", 1)), false, "aus der Ferne")
	root.Position = Config.Map.Stands.Fusion.Position + roblox.Vector3.new(-9, 3, 0)
	for _, bad in { { 5, 1 }, { "Fox/Normal", 0 }, { "Fox/Normal", 0 / 0 }, { "Fox/Huge", 1 }, { "Quatsch", 1 }, { "Fox/Normal" } } do
		equal((fuse(table.unpack(bad))), false)
	end
	local ok, count = fuse("Fox/Normal", 1e9)
	assert(ok, count)
	equal(count, 2)
	local gold, normal = 0, 0
	for _, pet in data.Pets do
		gold += if pet.Id == "Fox" and pet.Grade == "Gold" and not pet.Slot then 1 else 0
		normal += if pet.Id == "Fox" and not pet.Grade and not pet.Size then 1 else 0
	end
	equal(gold, 2)
	equal(normal, 2, "Gehege-Pet oder Rest verloren")
	assert(data.Pets.p and data.Pets.big and data.Pets.other, "falsches Pet verbraucht")
	for index = 1, 3 do data.Pets["g" .. index] = { Id = "Fox", Grade = "Gold" } end
	assert(fuse("Fox:Gold/Normal", 1))
	for index = 1, 5 do data.Pets["r" .. index] = { Id = "Fox", Grade = "Rainbow" } end
	equal((fuse("Fox:Rainbow/Normal", 1)), false, "höher als Regenbogen")
	near(Formulas.PetIncome({ Id = "Fox", Grade = "Rainbow", Size = "Huge" }), Config.Pets.Fox.Income * 40 * 6, 1e-6)
	equal(Formulas.PetName({ Id = "Fox", Grade = "Gold", Size = "Huge" }), "GOLD HUGE Fuchs")
	data.Pets = before
	root.Position = old
end)
test("Riesige Pets verdienen mehr und stehen gross im Gehege", function()
	local data = profile.Data
	local before = Formulas.Income(data, {})
	data.Pets.big = { Id = "Fox", Size = "Titan" }
	assert(game1.Call("PlacePet", "big"))
	near(Formulas.Income(data, {}) - before, Config.Pets.Fox.Income * 1500 * Formulas.MoneyMultiplier(data, {}), 1e-3)
	local model
	for _, item in game1.Workspace.Plots:GetDescendants() do
		if item:GetAttribute("Size") == "Titan" then model = item end
	end
	assert(model and model:FindFirstChild("Info", true).Row2.Text == "TITAN Fuchs", "Titan fehlt")
	task.wait(0.12)
	assert(game1.Call("StorePet", "big"))
	data.Pets.big = nil
end)
test("Gehege-Ausbau", function()
	profile.Data.Money += Config.Pen[2].Price
	assert(game1.Call("UpgradePen"))
	equal(profile.Data.PenLevel, 2)
end)
test("Aufgaben: Angeln, Schlüpfen, Teich und Reaktor haben mitgezählt", function()
	for _, entry in profile.Data.Quests.List do
		assert(entry.Have > 0, entry.Id .. " zählt nicht mit")
	end
end)
test("Tägliche Belohnung nur einmal, Serie zählt weiter", function()
	assert(game1.Call("ClaimDaily"))
	task.wait(0.55)
	equal((game1.Call("ClaimDaily")), false)
	clock += 86400
	task.wait(0.55)
	assert(game1.Call("ClaimDaily"))
	equal(profile.Data.Daily.Streak, 2)
	clock += 3 * 86400
	task.wait(0.55)
	assert(game1.Call("ClaimDaily"))
	equal(profile.Data.Daily.Streak, 1, "Serie reisst")
end)
test("Robux-Kauf wird genau einmal gutgeschrieben und erst nach dem Speichern bestätigt", function()
	local product = game1.Config.Store.Products[1]
	product.Id = 555
	local receipt = { PlayerId = 1, PurchaseId = "p1", ProductId = 555 }
	local decision = roblox.Enum.ProductPurchaseDecision
	profile.Data.Money = 0
	dataStoreFails = true
	equal(game1.Market.ProcessReceipt(receipt), decision.NotProcessedYet)
	dataStoreFails = false
	equal(game1.Market.ProcessReceipt(receipt), decision.PurchaseGranted)
	equal(game1.Market.ProcessReceipt(receipt), decision.PurchaseGranted)
	local expected = math.max(product.Min, Formulas.Income(profile.Data, profile.Passes) * product.Seconds)
	near(profile.Data.Money, expected, expected * 0.01, "Gutschrift")
end)
test("Piraten-Eier und Shop-Angel kommen nach dem Kauf an, bleiben geschützt und beim Rebirth erhalten", function()
	local store, data = game1.Config.Store, profile.Data
	local pack = store.EggPacks[2]
	pack.Id, store.ShopRod.Id = 777, 888
	local function pirates()
		local list = {}
		for uid, egg in data.Eggs do if egg.Id == "PirateEgg" then table.insert(list, uid) end end
		return list
	end
	local receipt = { PlayerId = 1, PurchaseId = "p2", ProductId = 777 }
	for _ = 1, 2 do equal(game1.Market.ProcessReceipt(receipt), roblox.Enum.ProductPurchaseDecision.PurchaseGranted) end
	equal(#pirates(), 3, "genau einmal drei Eier")
	task.wait(1.05)
	game1.Call("SellAll", "Egg", "Secret")
	equal(#pirates(), 3, "Alles verkaufen lässt gekaufte Eier liegen")
	task.wait(1.05)
	local ok, text = game1.Call("Market", "Sell", pirates()[1], 100)
	assert(not ok and tostring(text):find("Shop"), "am Markt verkauft: " .. tostring(text))
	-- Angel
	equal((game1.Call("BuyRod", "Chronos")), false, "nicht für Spielgeld")
	local before = Formulas.StrengthMultiplier(data, profile.Passes)
	game1.Market.PromptGamePassPurchaseFinished:Fire(player, 888, false)
	assert(not data.Rods.Chronos, "ohne Kauf erhalten")
	game1.Market.PromptGamePassPurchaseFinished:Fire(player, 888, true)
	equal(data.EquippedRod, "Chronos")
	local best = 1
	for _, rod in Config.Rods do if data.Rods[rod.Id] then best = math.max(best, rod.Multiplier) end end
	equal(Formulas.RodPower(data), best * 1.5)
	assert(Formulas.StrengthMultiplier(data, profile.Passes) > before)
	pack.Id, store.ShopRod.Id = 0, 0
end)
test("Rebirth setzt zurück, behält Pets", function()
	equal((game1.Call("Rebirth")), false)
	profile.Data.Strength = 2_000_000
	task.wait(1.05)
	assert(game1.Call("Rebirth"))
	equal(profile.Data.Strength, Config.Game.Start.Strength)
	equal(profile.Data.EquippedRod, "Chronos", "gekaufte Angel bleibt")
	assert(not profile.Data.Rods.Bamboo and profile.Data.Rods.Wood)
	assert(next(profile.Data.Pets))
	equal(profile.Data.PenLevel, 2)
end)
section("admin")
if part == "admin" then -- Stand, den sonst der Ablauf hinterlässt
	profile.Data.Pets.u1, profile.Data.Rebirths, profile.Data.PenLevel = { Id = "Fox", Slot = 1 }, 1, 2
end
test("Admin: Fremde werden abgewiesen, der Besitzer darf alles", function()
	local data = profile.Data
	local function admin(...)
		task.wait(0.12)
		return game1.Call("Admin", ...)
	end
	local function count(map) local n = 0 for _ in map do n += 1 end return n end
	equal(profile.Passes.Admin, true, "Besitzer ist Admin")
	profile.Passes.Admin = nil
	local money = data.Money
	for _, call in { { "Value", 1, "Money", 1e9, "Add" }, { "GivePet", 1, "Fox", "Titan", 1 }, { "Event", 1, "Money", 100, 5 }, { "Kick", 1 }, { "Reset", 1 }, { "Rain", 1 } } do
		equal((admin(table.unpack(call))), false, call[1] .. " ohne Rechte")
	end
	assert(data.Money - money < 1e9 and count(data.Pets) > 0)
	profile.Passes.Admin = true

	-- Zahlen
	assert(admin("Value", 1, "Money", 5e6, "Set"))
	assert(data.Money >= 5e6 and data.Money < 1e9)
	for _, bad in { 0 / 0, -5, "9", {} } do
		equal((admin("Value", 1, "Money", bad, "Set")), false)
	end
	equal((admin("Value", 1, "Receipts", 1, "Set")), false, "fremdes Feld")
	equal((admin("Value", 99, "Money", 1, "Set")), false, "Spieler weg")
	equal((admin("Quatsch", 1)), false)
	equal((admin("Value", 1, "Rebirths", 1e6, "Add")), false, "zu viele Rebirths")
	equal((admin("Reset", "All")), false, "nie alle auf einmal")
	equal((admin("Kick", 1)), false, "sich selbst")

	-- Geschenke halten die Grenzen ein
	local eggs = count(data.Eggs)
	assert(admin("GiveEgg", 1, "CosmosEgg", 5))
	equal(count(data.Eggs), eggs + 5)
	assert(admin("GiveEgg", "All", "CosmosEgg", 1e9))
	assert(admin("GiveEgg", 1, "CosmosEgg", 50))
	assert(count(data.Eggs) <= Config.Game.Limits.MaxEggs, "Rucksack überfüllt")
	equal((admin("GiveEgg", 1, "Quatsch", 1)), false)
	local pets = count(data.Pets)
	assert(admin("GivePet", 1, "VoidColossus", "Titan", 10, true))
	equal(count(data.Pets), pets + 1, "mit Animation genau eins")
	task.wait()
	local shown
	for _, entry in game1.Events do if entry[1] == "PetHatched" then shown = entry[2] end end
	equal(shown.Pet .. shown.Size, "VoidColossusTitan")
	assert(Config.Eggs[shown.Egg] and shown.Chance > 0 and shown.Chance < 1e-6 and shown.Lucky >= 0 and shown.Lucky <= 1e9)

	-- Events wirken und hören auf
	local before = Formulas.MoneyMultiplier(data, profile.Passes)
	assert(admin("Event", 1, "Money", 10, 5))
	near(Formulas.MoneyMultiplier(data, profile.Passes), before * 10, 1e-6)
	assert(admin("Event", 1, "Luck", 5, 5))
	near(Formulas.PetLuck(data.Rebirths, profile.Passes), Formulas.PetLuck(data.Rebirths) * 5, 1e-9)
	equal((admin("Event", 1, "Money", 1e9, 5)), false, "erfundener Faktor")
	assert(admin("Event", 1, "Luck", 0))
	near(Formulas.PetLuck(data.Rebirths, profile.Passes), Formulas.PetLuck(data.Rebirths), 1e-9)
	clock += 301
	task.wait(0.3)
	near(Formulas.MoneyMultiplier(data, profile.Passes), before, 1e-6, "Event endet nicht")

	-- Nachricht wird gefiltert
	assert(admin("Say", 1, "So ein Mist"))
	local said
	for _, entry in game1.Events do if entry[1] == "Banner" then said = entry[2] end end
	equal(said, "So ein ####")
	equal((admin("Say", 1, "  ")), false)

	-- Eier-Regen: einsammeln
	data.Eggs = {}
	local shower = game1.Config.Admin.Rain
	shower.Seconds = 8
	assert(admin("Rain", 1))
	equal((admin("Rain", 1, "Money")), false, "regnet doppelt")
	local drop
	for _, item in game1.Workspace:GetChildren() do if item:GetAttribute("Falls") then drop = item end end
	root.Position = drop.PrimaryPart.CFrame.Position - roblox.Vector3.new(0, Config.Admin.Rain.Height, 0)
	task.wait(0.4)
	equal(count(data.Eggs), 0, "schon in der Luft gefangen")
	task.wait(7.2)
	assert(count(data.Eggs) >= 1 and not drop.Parent, "nicht eingesammelt")

	-- Ausbau, fertig brüten, Welt
	assert(admin("Max", 1, "All"))
	equal(`{data.PenLevel} {data.HatchLevel} {data.PondLevel}`, `{#Config.Pen} {#Config.Hatchery} {#Config.Ponds}`)
	data.Eggs = { late = { Id = "CosmosEgg", Nest = 1, ReadyAt = clock + 999 } }
	assert(admin("FinishEggs", 1))
	equal(data.Eggs.late.ReadyAt, clock)
	assert(admin("Time", 1, 0) and admin("Moon", 1, true))
	equal(game1.Workspace:GetAttribute("DayTime"), 0)
	equal(game1.Workspace.Gravity, Config.Admin.MoonGravity)
	assert(admin("Time", 1, -1) and admin("Moon", 1, false))
	equal(game1.Workspace:GetAttribute("DayTime"), nil)

	-- Spass mit Figuren
	local character = player.Character
	local head = roblox.Instance.new("Part")
	head.Name = "Head"
	head.Parent = character
	assert(admin("Scale", 1, 4))
	equal(character:GetAttribute("TestScale"), 4)
	equal((admin("Scale", 1, 1e6)), false, "erfundene Grösse")
	assert(admin("Title", 1, "VIP"))
	assert(head.AdminTitle.TextLabel.Text:find("VIP"))
	equal(data.Title, "VIP", "nicht gespeichert")
	for _, name in { "OG", "STREAMER", "LEGENDE", "MILLIONÄR", "GLÜCKSPILZ" } do
		assert(admin("Title", 1, name), name)
	end
	equal((admin("Title", 1, "Quatsch")), false)
	assert(admin("OwnTitle", 1, "Eierkönig"))
	equal(player:GetAttribute("Title"), "Eierkönig")
	equal((admin("OwnTitle", 1, "Mist")), false, "ungefiltert")
	equal((admin("OwnTitle", 1, "viel zu langer Titel")), false)
	equal((admin("Title", "Others", "OG")), false, "Admin selbst getroffen")
	equal(data.Title, "Eierkönig")
	-- Boni der Titel
	local body = character:FindFirstChildOfClass("Humanoid")
	local plain = Formulas.MoneyMultiplier(data, {})
	assert(admin("Title", 1, "VIP"))
	near(Formulas.MoneyMultiplier(data, profile.Passes), plain * 2, 1e-6, "VIP ohne Bonus")
	assert(admin("Perk", 1, "VIP", "Money", 5) and admin("Perk", 1, "VIP", "Speed", 1.5) and admin("Perk", 1, "VIP", "Effect", "Fire"))
	near(Formulas.MoneyMultiplier(data, profile.Passes), plain * 5, 1e-6)
	equal(body.WalkSpeed, 39)
	assert(root:FindFirstChildOfClass("Fire"), "Effekt fehlt")
	for _, bad in { { "VIP", "Money", 1e9 }, { "VIP", "Quatsch", 2 }, { "Quatsch", "Money", 2 }, { "VIP", "Effect", "Quatsch" } } do
		equal((admin("Perk", 1, table.unpack(bad))), false)
	end
	assert(admin("Perk", 1, "Eigene", "Strength", 3) and admin("OwnTitle", 1, "Eierkönig"))
	near(Formulas.StrengthMultiplier(data, profile.Passes), Formulas.StrengthMultiplier(data, {}) * 3, 1e-6)
	task.wait(5.2)
	assert(database.Shared_TitlePerks:find("VIP"), "Boni nicht gespeichert")
	assert(admin("Title", 1, ""))
	equal(body.WalkSpeed, 26)
	assert(not root:FindFirstChildOfClass("Fire"), "Effekt bleibt")
	near(Formulas.MoneyMultiplier(data, profile.Passes), plain, 1e-6)
	assert(admin("Speed", 1, 2))
	equal(character:FindFirstChildOfClass("Humanoid").WalkSpeed, 52)
	assert(admin("Speed", 1, 1))
	for _ = 1, 6 do assert(admin("Surprise", 1)) end
	local _, info = admin("Info", 1)
	equal(info[1][1], "Geld")
	local _, log = admin("Log", 1)
	assert(log[1]:find("Überraschung") and #log <= 30, "Protokoll fehlt")
	equal(head:FindFirstChild("AdminTitle"), nil)
	for _, effect in { "Fire", "Sparkles", "Rainbow", "Light" } do
		assert(admin("Effect", "All", effect))
	end
	assert(root:FindFirstChildOfClass("Fire") and character:FindFirstChildOfClass("Highlight"))
	assert(admin("Effect", 1, "Fire"))
	assert(not root:FindFirstChildOfClass("Fire"), "Feuer geht nicht aus")
	assert(admin("Effect", 1, "None"))
	assert(not character:FindFirstChildOfClass("Highlight"), "Effekt bleibt")
	assert(admin("Body", 1, "Fling") and admin("Blast", 1))
	equal((admin("Body", 1, "Quatsch")), false)
	equal((admin("Freeze", 1, true)), false, "sich selbst eingefroren")
	for _, place in { "Base", "Eggs", "Pond", "Lake", "Rods", "Sell", "Cosmos" } do
		assert(admin("Place", 1, place), place)
	end
	local at = root.CFrame.Position -- in Lune folgt Position dem CFrame nicht
	assert(at.Z > 465 and at.Z < 540, "nicht im Kosmos")
	equal((admin("Place", 1, "Quatsch")), false)
	assert(admin("Perfect", 1, true) and profile.Passes.Perfect)
	assert(admin("Perfect", 1, false) and not profile.Passes.Perfect)
	assert(admin("Weather", 1, "Snow") and admin("Disco", 1, true) and admin("Show", 1, "Meteors"))
	equal(game1.Workspace:GetAttribute("Weather"), "Snow")
	equal((admin("Weather", 1, "Quatsch")), false)
	assert(admin("Weather", 1, "") and admin("Disco", 1, false))
	equal(game1.Workspace:GetAttribute("Weather"), nil)

	-- Geld-Regen, sobald der erste Regen vorbei ist
	local function falling()
		for _, item in game1.Workspace:GetChildren() do if item:GetAttribute("Falls") then return item end end
		return nil
	end
	for _ = 1, 60 do if falling() then task.wait(0.2) end end
	assert(not falling(), "Regen hört nicht auf")
	shower.Eggs = 1
	assert(admin("Rain", 1, "Money"))
	root.Position = falling().PrimaryPart.CFrame.Position - roblox.Vector3.new(0, shower.Height, 0)
	local wallet = data.Money
	for _ = 1, 45 do if falling() then task.wait(0.2) end end
	assert(not falling() and data.Money - wallet >= game1.Config.Admin.MoneyDrop.Min, "kein Geld eingesammelt")

	-- Zurücksetzen lässt Kaufbelege stehen; danach alter Stand für die nächsten Prüfungen
	local copy = table.clone(data)
	data.Receipts.beleg = clock
	assert(admin("Reset", 1))
	equal(`{data.PenLevel} {data.Rebirths} {count(data.Pets)}`, "1 0 0")
	equal(data.Receipts.beleg, clock, "Kaufbeleg weg")
	for key, value in copy do data[key] = value end
end)
test("Speichern beim Verlassen, Laden auf neuem Server", function()
	profile.Data.Money = 4321
	game1.Removing:Fire(player)
	task.wait(0.05)
	equal(game1.Data.Get(player), nil)
	local game2 = boot(player)
	game2.Added:Fire(player)
	task.wait(0.05)
	local loaded = game2.Data.Get(player)
	assert(loaded, "nicht geladen")
	assert(loaded.Data.Money >= 4321)
	equal(loaded.Data.Rebirths, 1)
	assert(loaded.Data.Pets[next(profile.Data.Pets)], "Pet fehlt")

	task.wait(0.2)
	equal(loaded.Passes.TitlePerks.VIP.Money, 5, "neuer Server kennt die Boni nicht")

	-- dritter Server darf den gesperrten Stand nicht öffnen
	local game3 = boot(player)
	game3.Added:Fire(player)
	task.wait(0.05)
	equal(game3.Data.Get(player), nil, "Session-Lock greift nicht")
	-- nach Ablauf des Locks (Server 2 abgestürzt) übernimmt er
	clock += Config.Game.Data.LockTimeoutSeconds + 1
	task.wait(Config.Game.Data.LoadRetrySeconds + 0.2)
	assert(game3.Data.Get(player), "Lock läuft nicht ab")
	-- der alte Server darf jetzt nicht mehr überschreiben
	loaded.Data.Money = 1
	equal(game2.Data.SaveNow(loaded), false)
end)
test("Server schliesst erst, wenn der letzte Spieler gespeichert ist", function()
	local other = newPlayer(77)
	local game4 = boot(other)
	game4.Added:Fire(other)
	task.wait(0.05)
	game4.Data.Get(other).Data.Money = 777
	-- ein Service, der beim Aufräumen scheitert, darf das Speichern nicht verhindern
	table.insert(game4.Data.Get(other).OnRelease, function() error("Absicht im Test") end)
	dataStoreDelay = 0.3
	task.spawn(function() game4.Removing:Fire(other) end)
	local begin = os.clock()
	for _, close in game4.Closers do close() end
	dataStoreDelay = 0
	assert(os.clock() - begin >= 0.25, "Server wartet nicht auf das Speichern")
	equal(serde.decode("json", database.Player_77).Data.Money, 777)
end)
test("Spielstand auf anderem Server geöffnet: der Gehege-Platz wird frei", function()
	local other = newPlayer(78)
	local game5 = boot(other, 0.4)
	game5.Added:Fire(other)
	task.wait(0.05)
	local plots = game5.Workspace.Plots
	equal(#plots:GetChildren(), 1)
	local stored = serde.decode("json", database.Player_78)
	stored.Lock.Session = "fremd"
	database.Player_78 = serde.encode("json", stored)
	task.wait(0.8)
	equal(game5.Data.Get(other), nil)
	assert(kicked.Tester78 and #plots:GetChildren() == 0, "Platz bleibt belegt")
end)

Check.finish()
