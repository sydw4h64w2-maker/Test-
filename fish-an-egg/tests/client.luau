-- Startet das komplette Client-UI ohne Roblox und öffnet jedes Fenster:  lune run tests/client [ordner]
-- Mit Ordner-Argument wird der UI-Baum als JSON abgelegt (für Vorschaubilder).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Harness = require("./harness")
local Check = require("./check")
local test, equal = Check.test, Check.equal

local workspaceFolder = roblox.Instance.new("Workspace")
local camera = roblox.Instance.new("Camera")
camera.Parent = workspaceFolder
workspaceFolder.CurrentCamera = camera
camera.ViewportSize = roblox.Vector2.new(1280, 720)
local serverNow = 100
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return serverNow end)

local player = roblox.Instance.new("Player")
player.Name = "Tester"
player.UserId = 1
player.DisplayName = "Tester"
local gui = roblox.Instance.new("PlayerGui")
gui.Name = "PlayerGui"
gui.Parent = player
local spawned = Harness.signal()
roblox.implementProperty("Player", "CharacterAdded", function() return spawned end)

local frame = Harness.signal()
local tween = {
	Create = function(_, instance, _, goal)
		return { Play = function()
			for key, value in goal do
				instance[key] = value
			end
		end }
	end,
}
local lightingFolder = roblox.Instance.new("Lighting")
lightingFolder.ClockTime = 14
lightingFolder.Ambient = roblox.Color3.fromRGB(87, 92, 128)
lightingFolder.OutdoorAmbient = roblox.Color3.fromRGB(107, 117, 158)
local windmill = roblox.Instance.new("Model")
local hub = roblox.Instance.new("Part")
hub.Parent = windmill
windmill.PrimaryPart = hub
windmill:SetAttribute("Axis", "Z")
windmill:SetAttribute("Speed", 0.5)
windmill.Parent = workspaceFolder
local turned
local petModel
local everyone = { player }
local invited = 0
local h = Harness.new({
	Lighting = lightingFolder,
	Workspace = workspaceFolder,
	Players = { LocalPlayer = player, GetPlayerByUserId = function() return player end, GetPlayers = function() return everyone end, PlayerRemoving = Harness.signal() },
	TweenService = tween,
	RunService = { RenderStepped = frame, PreSimulation = frame },
	SoundService = roblox.Instance.new("Folder"),
	TextChatService = {}, StarterPlayer = { CharacterWalkSpeed = 26, CharacterJumpHeight = 7.2, CharacterJumpPower = 50 },
	UserInputService = { InputBegan = Harness.signal(), InputChanged = Harness.signal(), TouchTapInWorld = Harness.signal() },
	ProximityPromptService = { PromptTriggered = Harness.signal() },
	MarketplaceService = {},
	SocialService = { CanSendGameInviteAsync = function() return true end, PromptGameInvite = function() invited += 1 end },
	CollectionService = {
		GetInstanceAddedSignal = function() return Harness.signal() end,
		GetInstanceRemovedSignal = function() return Harness.signal() end,
		GetTagged = function(_, tag) return if tag == "MapSpin" then { windmill } elseif tag == "PenPet" then { petModel } else {} end,
	},
}, { TweenInfo = { new = function() return {} end } })
local serverNet, clientNet = Harness.network(player)
h.Mock(h.Shared.Net, clientNet)

local Config = h.Require(h.Shared.Config)
local Formulas = h.Require(h.Shared.Formulas)
local plots = roblox.Instance.new("Folder")
plots.Name = "Plots"
plots.Parent = workspaceFolder
local plot = roblox.Instance.new("Folder")
plot.Parent = plots
plot:SetAttribute("OwnerId", 1)
plot:SetAttribute("Index", 3)
petModel = h.Require(h.Shared.Builders.PetBuilder).Shell("Fox", 1)
petModel.Parent = plot
for name, value in { PetId = "Fox", Plot = 3, Level = 3, X = 4, Z = 20, Since = 100, Seed = 5 } do
	petModel:SetAttribute(name, value)
end
local pets, eggs, index = {}, {}, {}
local n = 0
for id, pet in Config.Pets do
	n += 1
	if pet.Order % 3 == 0 then
		pets["u" .. n] = { Id = id, Slot = if pet.Order <= 15 then pet.Order // 3 else nil, Size = ({ [18] = "Mega", [24] = "Huge", [30] = "Titan", [36] = "Big", [57] = "Giga" })[pet.Order] }
		index[id] = 1
	end
end
for index = 1, 12 do -- genug zum Verschmelzen
	pets["fox" .. index] = { Id = "Fox" }
	if index <= 6 then
		pets["gold" .. index] = { Id = "Kitsune", Grade = "Gold" }
	end
end
pets.rainbow = { Id = "Fox", Grade = "Rainbow" }
for id, egg in Config.Eggs do
	n += 1
	eggs["u" .. n] = { Id = id, Nest = if egg.Order <= 3 then egg.Order else nil, ReadyAt = if egg.Order <= 3 then os.time() + (egg.Order - 1) * 40 else nil }
end
local data = {
	BossWins = 3,
	Quests = { Day = 1, Egg = "CandyRareEgg", Bonus = false, List = {
		{ Id = "Catch", Goal = 10, Have = 10 }, { Id = "Distance", Goal = 140, Have = 96 }, { Id = "Hatch", Goal = 5, Have = 5, Claimed = true }, { Id = "Train", Goal = 30, Have = 0 },
	} },
	Market = { m1 = { Id = "SnowEgg", Price = 125_000 }, m2 = { Id = "MeadowRareEgg", Price = 48_000 } }, MarketShop = { Slot = 0, Bought = {} }, IndexRewards = {}, Tutorial = 2, Money = 2_345_678, Strength = 45_300, PondLevel = 13, Rods = { Wood = true, Bamboo = true, Iron = true, Gold = true }, EquippedRod = "Gold",
	PenLevel = 3, HatchLevel = 3, Eggs = eggs, Pets = pets, Index = index, Rebirths = 1, Daily = { Day = os.time() // 86400 - 1, Streak = 2 },
	Playtime = { Day = os.time() // 86400, Seconds = 640, Claimed = { ["1"] = true } }, Stats = { Casts = 5, Hatched = 3, BestDistance = 120 }, Passes = {},
}
serverNet.Functions.GetState.OnServerInvoke = function() return data end
for _, name in { "StartBar", "StopBar", "Teleport", "BuyRod", "PlaceEgg" } do
	serverNet.Functions[name].OnServerInvoke = function() return false, "Testmeldung" end
end

-- UI-Baum als JSON
local PROPS = {
	"Size", "Position", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "Visible", "ZIndex", "LayoutOrder", "AutomaticSize",
	"Text", "TextColor3", "TextScaled", "TextSize", "Transparency", "TextXAlignment", "Rotation", "CornerRadius", "Thickness", "CanvasPosition", "Color", "Scale", "Padding", "FillDirection",
	"HorizontalAlignment", "CellSize", "CellPadding", "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight", "Enabled", "DisplayOrder",
}
local function plain(value)
	local kind = typeof(value)
	if kind == "UDim2" then return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then return { value.Scale, value.Offset }
	elseif kind == "Vector2" then return { value.X, value.Y }
	elseif kind == "Color3" then return { value.R, value.G, value.B }
	elseif kind == "EnumItem" then return value.Name
	elseif kind == "ColorSequence" then
		local list = {}
		for _, point in value.Keypoints do table.insert(list, { point.Value.R, point.Value.G, point.Value.B, point.Time }) end
		return list
	elseif kind == "NumberSequence" then return { value.Keypoints[1].Value, value.Keypoints[#value.Keypoints].Value }
	elseif kind == "userdata" or kind == "table" then return nil end
	return value
end
local function dump(instance)
	local node = { Class = instance.ClassName, Name = instance.Name, Children = {} }
	for _, name in PROPS do
		local ok, value = pcall(function() return instance[name] end)
		if ok and value ~= nil and not (name == "Color" and instance.ClassName == "Part") then
			node[name] = plain(value)
		end
	end
	if instance.ClassName == "ViewportFrame" then
		local parts = {}
		for _, part in instance:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				table.insert(parts, { c = { part.CFrame:GetComponents() }, s = { part.Size.X, part.Size.Y, part.Size.Z }, col = { part.Color.R, part.Color.G, part.Color.B }, n = part.Material == roblox.Enum.Material.Neon, t = part.Transparency })
			end
		end
		node.Parts = parts
		local cam = instance:FindFirstChildOfClass("Camera")
		node.Camera = { cam.CFrame:GetComponents() }
		node.Dark = instance.ImageColor3.R < 0.5
		return node
	end
	for _, child in instance:GetChildren() do
		table.insert(node.Children, dump(child))
	end
	return node
end
local half = if process.args[1] == "reveal" or process.args[1] == "rest" then process.args[1] else nil
local target = if half then nil else process.args[1]
local runTest = test
test = function(name, body) -- in zwei Hälften gleichzeitig, der Start läuft in beiden
	local reveal = name:find("^Reveal") ~= nil
	if not half or name == "Client startet" or reveal == (half == "reveal") then
		runTest(name, body)
	end
end
local function snapshot(name: string)
	if target then
		fs.writeFile(`{target}/ui-{name}.json`, serde.encode("json", dump(gui)))
	end
end

local client = h.Tree("src/client", "Client")
test("Client startet", function()
	h.Run(client.Main)
end)
local Panels = h.Require(client.UI.Panels)
task.wait(0.1)
h.Require(client.UI.Hud).SetAction("ANGELN!")
snapshot("Hud")
for _, name in { "Shop", "Angeln", "Eier", "Pets", "Fusion", "Sell", "Index", "Rebirth", "Rewards", "Daily", "Codes", "Quests", "Market", "Trade", "Friends" } do
	test("Fenster " .. name, function()
		Panels.Open(name)
		assert(Panels.IsOpen())
		-- jeden Knopf im Fenster einmal drücken darf keinen Fehler werfen
		snapshot(name)
		Panels.Close()
	end)
end
test("Einführung: Karte, Pfeile zum Ziel und Hotbar, Überspringen räumt auf", function()
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = roblox.CFrame.new(0, 3, -48)
	root.Parent = character
	player.Character = character
	local card = gui.Hud.Tutorial.Card
	frame:Fire(1 / 30)
	assert(card.Visible and gui.Hud:FindFirstChild("Pointer", true), "Karte oder Hotbar-Pfeil fehlt")
	snapshot("Tutorial")
	local function big()
		local best
		for _, part in workspaceFolder.Tutorial:GetChildren() do
			if part.Size.Y > 2.9 then best = part.CFrame.Position end
		end
		return best
	end
	for index, step in Config.Tutorial.Steps do
		serverNet.Events.StateChanged:FireClient(player, { Tutorial = index })
		task.wait(0.02)
		frame:Fire(1 / 30)
		local shown = 0
		for _, part in workspaceFolder.Tutorial:GetChildren() do
			shown += if part.Transparency < 1 then 1 else 0
		end
		assert(shown > 7, step.Id .. ": keine Pfeile")
		assert(card:FindFirstChildWhichIsA("TextLabel").Text ~= "", step.Id)
	end
	local at, stand = big(), Config.Map.Stands.Fusion.Position
	if target then
		local parts = {}
		for _, part in workspaceFolder.Tutorial:GetChildren() do
			table.insert(parts, { c = { part.CFrame:GetComponents() }, s = { part.Size.X, part.Size.Y, part.Size.Z }, col = { part.Color.R, part.Color.G, part.Color.B }, n = true, t = part.Transparency })
		end
		fs.writeFile(target .. "/pfeile.json", serde.encode("json", parts))
	end
	assert((roblox.Vector3.new(at.X, 0, at.Z) - stand).Magnitude < Config.Tutorial.Near, "Pfeil zeigt nicht zum Reaktor")
	local sent
	serverNet.Functions.Tutorial.OnServerInvoke = function(_, action) sent = action return true end
	for _, item in card:GetDescendants() do
		if item:IsA("TextButton") then Harness.SignalOf(item, "Activated"):Fire() end
	end
	task.wait(0.05)
	equal(sent, "Skip")
	serverNet.Events.StateChanged:FireClient(player, { Tutorial = -1 })
	task.wait(0.05)
	frame:Fire(1 / 30)
	assert(not card.Visible and not workspaceFolder:FindFirstChild("Tutorial"), "Einführung bleibt stehen")
	character:Destroy()
end)
test("Pet läuft im Gehege herum", function()
	local origin = Config.Map.PlotCFrame(3)
	local far, last = 0, nil
	camera.CFrame = origin * roblox.CFrame.new(0, 20, 20)
	for _ = 1, 900 do
		serverNow += 1 / 20
		frame:Fire(1 / 20)
		local at = petModel.PrimaryPart.CFrame.Position
		assert(not last or (at - last).Magnitude < 1.5, "Pet springt")
		far = math.max(far, (at - (origin * roblox.CFrame.new(4, 0.8, 20)).Position).Magnitude)
		last = at
	end
	assert(far > 5, `Pet bleibt stehen ({far})`)
end)
test("Pets im Gehege: nah voll ausgebaut, weit weg einfach, ganz weit weg unsichtbar", function()
	local origin = Config.Map.PlotCFrame(3)
	local function parts(distance)
		camera.CFrame = origin * roblox.CFrame.new(0, 5, -distance)
		task.wait(0.5)
		serverNow += 1 / 30
		for _ = 1, 3 do frame:Fire(1 / 30) end
		local skin = petModel:FindFirstChildWhichIsA("Model")
		if not skin then return 0 end
		assert((skin.PrimaryPart.CFrame.Position - petModel.PrimaryPart.CFrame.Position).Magnitude < 0.01, "Figur läuft nicht mit")
		assert(skin:FindFirstChild("Joint", true), "Figur hat keine Gelenke")
		return #skin:GetDescendants()
	end
	local near, far = parts(5), parts(100)
	assert(near > far * 1.5 and far > 50, `nah {near}, fern {far}`)
	equal(parts(400), 0)
	assert(parts(5) == near, "kommt nicht zurück")
end)
test("Hotbar: auswählen, ins Gehege klicken, fertig", function()
	local Hotbar, PetPath = h.Require(client.Hotbar), h.Require(h.Shared.PetPath)
	local touch = h.Env.game:GetService("UserInputService").TouchTapInWorld
	local sent, sentEgg
	serverNet.Functions.PlacePet.OnServerInvoke = function(_, ...) sent = { ... } return true, 1 end
	serverNet.Functions.PlaceEgg.OnServerInvoke = function(_, ...) sentEgg = { ... } return true, 1 end
	local function ray(self, x, y)
		return { Origin = self.CFrame.Position, Direction = roblox.Vector3.new((x - 640) / 640, -1, (y - 360) / 640) }
	end
	roblox.implementMethod("Camera", "ScreenPointToRay", ray)
	roblox.implementMethod("Camera", "ViewportPointToRay", ray)
	camera.CFrame = Config.Map.PlotCFrame(3) * roblox.CFrame.new(0, 40, 20)
	local bar = gui.Hud.Hotbar
	local slots = 0
	for _, item in bar:GetDescendants() do slots += if item:IsA("TextButton") then 1 else 0 end
	equal(slots, 7, "Plätze in der Hotbar")

	touch:Fire(roblox.Vector2.new(640, 360), false)
	assert(not sent, "ohne Auswahl platziert")
	Harness.SignalOf(bar:FindFirstChild("Slot1", true), "Activated"):Fire()
	assert(Hotbar.IsHolding(), "nichts ausgewählt")
	frame:Fire(1 / 60)
	snapshot("Hotbar")
	touch:Fire(roblox.Vector2.new(640, 90000), false)
	touch:Fire(roblox.Vector2.new(640, 360), true)
	assert(not sent, "daneben oder auf einen Knopf getippt und trotzdem platziert")
	touch:Fire(roblox.Vector2.new(640, 360), false)
	assert(sent and data.Pets[sent[1]] and not data.Pets[sent[1]].Slot, "nicht an den Server geschickt")
	assert(math.abs(sent[2]) < 0.01 and math.abs(sent[3] - 20) < 0.01, `falsche Stelle {sent[2]}, {sent[3]}`)

	-- Maus: Vorschau an der Stelle, nochmal anklicken legt weg
	h.Env.game:GetService("UserInputService").InputChanged:Fire({ UserInputType = roblox.Enum.UserInputType.MouseMovement, Position = roblox.Vector3.new(640, 360, 0) })
	frame:Fire(1 / 60)
	assert(workspaceFolder:FindFirstChild("HotbarGhost"), "Vorschau fehlt")
	Harness.SignalOf(bar:FindFirstChild("Slot1", true), "Activated"):Fire()
	frame:Fire(1 / 60)
	assert(not Hotbar.IsHolding() and not workspaceFolder:FindFirstChild("HotbarGhost"), "Auswahl bleibt hängen")

	-- Ei aus dem Eier-Fenster
	Panels.Open("Eier")
	for _, button in gui.Panels:GetDescendants() do
		if button:IsA("TextButton") and button.Label.Text == "Auswählen" then
			Harness.SignalOf(button, "Activated"):Fire()
			break
		end
	end
	assert(not Panels.IsOpen() and Hotbar.IsHolding(), "Ei nicht ausgewählt")
	for _, egg in data.Eggs do if egg.Nest == 2 then egg.Nest = nil end end
	touch:Fire(roblox.Vector2.new(640, 360), false)
	assert(not sentEgg, "Ei landet im Gehege statt auf dem Brutplatz")
	camera.CFrame = Config.Map.HatcheryCFrame(3) * roblox.CFrame.new(0, 40, 8)
	touch:Fire(roblox.Vector2.new(640, 360), false)
	assert(sentEgg and data.Eggs[sentEgg[1]] and sentEgg[2] == 2, "Ei nicht ins freie Nest gelegt")
	-- gewähltes Ei wieder weglegen
	for _, item in bar:GetDescendants() do
		if item:IsA("TextButton") and item.UIStroke.Color == h.Require(client.UI.Theme).White then
			Harness.SignalOf(item, "Activated"):Fire()
			break
		end
	end
	assert(not Hotbar.IsHolding(), "Ei bleibt in der Hand")
end)
test("HUD: oben leer, links das Menü, rechts Pets und Eier", function()
	local function names(folder)
		local list = {}
		for _, item in folder:GetChildren() do
			if item:IsA("TextButton") then table.insert(list, item.Name) end
		end
		return table.concat(list, " ")
	end
	equal(names(gui.Hud.Menu), "Shop Rebirth Index Rewards Daily Quests Codes Trade Market")
	equal(names(gui.Hud.Side), "Pets Eier Friends")
	assert(not gui.Hud:FindFirstChild("Top") and not gui.Hud:FindFirstChild("Gifts"), "oben steht noch etwas")
	for _, name in { "Shop", "Rebirth", "Index", "Rewards", "Daily", "Codes", "Quests", "Trade", "Market", "Friends", "Pets", "Eier" } do
		Harness.SignalOf(gui.Hud:FindFirstChild(name, true), "Activated"):Fire()
		assert(Panels.IsOpen(), name .. " öffnet kein Fenster")
		Panels.Close()
	end
	local best
	serverNet.Functions.PlaceBestPets.OnServerInvoke = function() best = true return true end
	Panels.Open("Pets")
	for _, button in gui.Panels:GetDescendants() do
		if button:IsA("TextButton") and button.Label.Text == "Best Pets" then
			Harness.SignalOf(button, "Activated"):Fire()
			break
		end
	end
	assert(best, "Best Pets tut nichts")
	Panels.Close()
end)
test("Admin-Panel: nur für Admins, alle Reiter und Knöpfe", function()
	local Theme = h.Require(client.UI.Theme)
	local AdminTools, Hud = h.Require(client.AdminTools), h.Require(client.UI.Hud)
	assert(not gui.Hud.Side:FindFirstChild("Admin"), "Knopf ohne Admin-Rechte")
	local sent = {}
	serverNet.Functions.Admin.OnServerInvoke = function(_, ...) local name = ...
		if name == "Info" then return true, { { "Geld", "$2,34M" }, { "Verdienst", "$2,19M/s" }, { "Kraft", "45,3K" }, { "Rebirths", "1" }, { "Angel", "Goldangel" }, { "Bestes Pet", "HUGE Fuchs" }, { "Pets", "20" }, { "Eier", "14" }, { "Gehege", "Stufe 3 von 10" }, { "Brutplatz", "Stufe 3 von 10" }, { "Teich", "Stufe 13 von 20" }, { "Titel", "VIP" }, { "Würfe", "1.204" }, { "Geschlüpft", "310" } } end
		if name == "Log" then return true, { "18:42  Tester > Alle: Titel: OG", "18:40  Tester: 10x Geld läuft" } end
		if name == "Codes" then return true, {
			{ Name = "FISCH100", Gift = "$5M", Kind = "Money", Made = 3, Ends = os.time() + 500000, Max = 0, Used = 1204 },
			{ Name = "EIERTAG", Gift = "3x Gold-Wiesen-Ei", Kind = "Egg", Id = "MeadowRareEgg", Made = 2, Ends = 0, Max = 100, Used = 57 },
			{ Name = "ALT", Gift = "GIGA Fuchs", Kind = "Pet", Id = "Fox", Made = 1, Ends = 5, Max = 0, Used = 9 } } end
		table.insert(sent, { ... })
		return true, "ok"
	end
	local events = { Money = { Factor = 10, Ends = os.time() + 754 }, Luck = { Factor = 100, Ends = os.time() + 3500 } }
	clientNet.Events.StateChanged.OnClientEvent:Fire({ Passes = { Admin = true, Events = events } })
	task.wait()
	snapshot("HudAdmin")
	local function buttons()
		local list = {}
		for _, item in gui.Panels:GetDescendants() do
			if item:IsA("TextButton") and item.Parent then table.insert(list, item) end
		end
		return list
	end
	local function press(text)
		for _, item in buttons() do
			if item.Label.Text == text then
				Harness.SignalOf(item, "Activated"):Fire()
				task.wait(0.2)
				return
			end
		end
		error("Knopf fehlt: " .. text)
	end
	Harness.SignalOf(gui.Hud.Side.Admin, "Activated"):Fire()
	assert(Panels.IsOpen(), "öffnet nicht")
	snapshot("AdminSpieler")
	press("Geld")
	equal(table.concat({ sent[1][1], sent[1][2], sent[1][3], sent[1][4], sent[1][5] }, " "), "Value 1 Money 1000000 Add")
	-- Gefährliches erst beim zweiten Klick
	press("Spielstand auf null")
	equal(#sent, 1, "ohne Nachfrage")
	press("Wirklich?")
	equal(sent[2][1], "Reset")
	press("Alle Spieler")
	press("ALLES MAX")
	equal(sent[3][2], "All")
	for _, name in { "Eier", "Pets", "Events", "Spass", "Welt", "Ich" } do
		press(name)
		snapshot("Admin" .. name)
	end
	-- linke Leiste
	player:SetAttribute("Title", "VIP")
	press("Zufall")
	press("Titel")
	snapshot("AdminTitel")
	press("STREAMER")
	press("Boni ändern")
	press("👑 VIP")
	snapshot("AdminBoni")
	for _, item in gui.Panels:FindFirstChild("Money", true):GetChildren() do
		if item:IsA("TextButton") and item.Label.Text == "5x" then Harness.SignalOf(item, "Activated"):Fire() end
	end
	task.wait(0.1)
	equal(table.concat(sent[#sent], " "), "Perk 1 VIP Money 5")
	press("Titel vergeben")
	press("STREAMER")
	equal(table.concat(sent[#sent], " "), "Title 1 STREAMER")
	press("Infos")
	local found = false
	for _, item in gui.Panels:GetDescendants() do found = found or item:IsA("TextLabel") and item.Text == "HUGE Fuchs" end
	assert(found, "Infos sind leer")
	snapshot("AdminInfos")
	press("Protokoll")
	snapshot("AdminProtokoll")
	press("Alle anderen")
	press("Spieler")
	press("Überraschung")
	equal(table.concat(sent[#sent], " "), "Surprise Others")
	press("Zuschauen")
	assert(not AdminTools.Watch, "ohne Auswahl")
	local Prefix = h.Require(client.ChatTitles).Prefix
	assert(Prefix(player):find("VIP"), "Titel fehlt im Chat")
	player:SetAttribute("Title", "<b>&")
	assert(Prefix(player):find("&lt;b&gt;&amp;", 1, true), "Formatierung im Chat angreifbar")
	player:SetAttribute("Rank", "Money:1")
	assert(Prefix(player):find("#1 GELD.*&lt;b"), "Tag fehlt im Chat")
	player:SetAttribute("Title", nil)
	assert(Prefix(player):find("#1 GELD"))
	for _, bad in { "Money:9", "Quatsch:1", "<b>" } do
		player:SetAttribute("Rank", bad)
		equal(Prefix(player), nil)
	end
	player:SetAttribute("Rank", nil)
	equal(Prefix(player), nil)
	press("Codes")
	snapshot("AdminCodes")
	press("Ei")
	press(Config.Eggs.MeadowRareEgg.Name .. " (ändern)")
	press(Config.Eggs.MeadowEgg.Name)
	press("5")
	press("1.000x")
	press("Zufall")
	press("Code erstellen!")
	local made = sent[#sent]
	assert(#made[3] == 8 and made[1] == "MakeCode", "Zufallscode")
	equal(table.concat({ made[4].Kind, made[4].Id, made[4].Amount, made[5], made[6] }, " "), "Egg MeadowEgg 5 168 1000")
	press("Pet")
	snapshot("AdminCodesPet")
	press("Löschen")
	equal(sent[#sent][1], "MakeCode", "ohne Nachfrage gelöscht")
	press("Wirklich?")
	equal(sent[#sent][1], "DropCode")
	press("Ich")
	press("Fliegen: AUS")
	assert(AdminTools.Fly, "fliegt nicht")
	press("Fliegen: AN")
	press("Goldener Wurf: AUS")
	equal(sent[#sent][1], "Perfect")
	assert(AdminTools.Perfect)
	press("4x")
	equal(AdminTools.Speed, 4)
	press("Pets")
	press("TITAN")
	press("Mit Schlupf-Animation: AN") -- am Anfang an, lässt sich aus- und wieder einschalten
	press("Mit Schlupf-Animation: AUS")
	press(Config.Pets.Fox.Name)
	equal(table.concat({ sent[#sent][1], sent[#sent][3], sent[#sent][4] }, " "), "GivePet Fox Titan")
	equal(sent[#sent][6], true)
	Panels.Close()
	Hud.Banner("10x Geld!", "15 Minuten lang für alle", Theme.Green)
	snapshot("Banner")
	-- Figur: Tempo wirkt und geht wieder zurück
	local body = roblox.Instance.new("Model")
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.WalkSpeed = 26
	humanoid.Parent = body
	local part = roblox.Instance.new("Part")
	part.Name = "HumanoidRootPart"
	part.Parent = body
	local old = player.Character
	player.Character = body
	AdminTools.Ghost = true
	frame:Fire(1 / 60)
	equal(humanoid.WalkSpeed, 104)
	equal(part.CanCollide, false)
	AdminTools.Speed, AdminTools.Ghost = 1, false
	frame:Fire(1 / 60)
	equal(humanoid.WalkSpeed, 26)
	equal(part.CanCollide, true)
	if old then player.Character = old end
	clientNet.Events.StateChanged.OnClientEvent:Fire({ Passes = {} })
	task.wait()
	gui.Hud.Side.Admin:Destroy()
	-- Wetter, Disco und Shows
	local events = clientNet.Events
	workspaceFolder:SetAttribute("Weather", "Snow")
	workspaceFolder:SetAttribute("Disco", true)
	frame:Fire(1 / 60)
	assert(workspaceFolder:FindFirstChild("Weather") and lightingFolder:FindFirstChild("Disco"), "Wetter oder Disco fehlt")
	workspaceFolder:SetAttribute("Weather", nil)
	workspaceFolder:SetAttribute("Disco", nil)
	frame:Fire(1 / 60)
	assert(not workspaceFolder:FindFirstChild("Weather") and not lightingFolder:FindFirstChild("Disco"), "hört nicht auf")
	local parts = #workspaceFolder:GetChildren()
	events.Show.OnClientEvent:Fire("Fireworks")
	events.Show.OnClientEvent:Fire("Meteors")
	events.Body.OnClientEvent:Fire("Dance")
	task.wait(1.6)
	assert(#workspaceFolder:GetChildren() > parts, "keine Rakete")
	-- Eier-Regen: fällt aus der Höhe und bleibt über dem Boden
	local EventFx = h.Require(client.EventFx)
	equal(EventFx.Height(0), Config.Admin.Rain.Height)
	assert(EventFx.Height(Config.Admin.Rain.Fall) < 1 and EventFx.Height(Config.Admin.Rain.Fall + 9) >= 0)
end)
test("Aufgaben: nur Geschafftes lässt sich abholen", function()
	local got = {}
	serverNet.Functions.ClaimQuest.OnServerInvoke = function(_, which) table.insert(got, which) return true, "$5" end
	Panels.Open("Quests")
	for _, name in { "Quest1", "Quest2", "Quest3", "Quest4", "Bonus" } do
		local row = gui.Panels:FindFirstChild(name, true)
		Harness.SignalOf(row:FindFirstChildWhichIsA("TextButton"), "Activated"):Fire()
	end
	task.wait(0.05)
	equal(table.concat(got, ","), "1")
	serverNet.Events.StateChanged:FireClient(player, { Quests = { Day = 1, Egg = "CandyRareEgg", Bonus = false, List = { { Id = "Fuse", Goal = 1, Have = 1, Claimed = true } } } })
	task.wait(0.05)
	Harness.SignalOf(gui.Panels:FindFirstChild("Bonus", true):FindFirstChildWhichIsA("TextButton"), "Activated"):Fire()
	task.wait(0.05)
	equal(got[2], "Bonus")
	Panels.Close()
end)
test("Index: Belohnungen einer Welt abholen", function()
	local got = {}
	serverNet.Functions.ClaimIndex.OnServerInvoke = function(_, zone, need) table.insert(got, zone .. need) return true, "+5 % Geld" end
	local full = { Bunny = 1, Fox = 2, StagBeetle = 1, MossDeer = 1 }
	serverNet.Events.StateChanged:FireClient(player, { Index = full, IndexRewards = { Meadow3 = true } })
	Panels.Open("Index")
	gui.Toasts.Enabled = false
	snapshot("IndexRewards")
	gui.Toasts.Enabled = true
	local rewards = gui.Panels:FindFirstChild("Rewards", true)
	for _, need in { 3, 4, 5, 6 } do Harness.SignalOf(rewards["Step" .. need], "Activated"):Fire() end
	task.wait(0.05)
	equal(table.concat(got, ","), "Meadow4")
	-- eigener Reiter für die Boss-Pets
	for _, item in gui.Panels:GetDescendants() do
		if item:IsA("TextButton") and item.Label.Text == "Boss" then Harness.SignalOf(item, "Activated"):Fire() break end
	end
	task.wait(0.1)
	local box = gui.Panels:FindFirstChild("BossInfo", true)
	assert(box, "Boss-Reiter leer")
	local names = 0
	for _, item in box.Parent:GetDescendants() do
		if item:IsA("TextLabel") then
			for _, boss in Config.Boss.List do names += if item.Text == boss.Name then 1 else 0 end
		end
	end
	equal(names, 3, "Karten der Boss-Pets")
	snapshot("IndexBoss")
	for _, item in gui.Panels:GetDescendants() do
		if item:IsA("TextButton") and item.Label.Text == Config.Zones[1].Name then Harness.SignalOf(item, "Activated"):Fire() break end
	end
	task.wait(0.1)
	Panels.Close()
	serverNet.Events.StateChanged:FireClient(player, { Index = index, IndexRewards = {} })
	task.wait(0.05)
end)
test("Codes: eingeben, einlösen, Geschenk erscheint", function()
	local sent
	serverNet.Functions.RedeemCode.OnServerInvoke = function(_, text)
		sent = text
		if text ~= "fisch" then return false, "Diesen Code gibt es nicht" end
		return true, { Kind = "Egg", Id = "MeadowRareEgg", Label = "3x Gold-Wiesen-Ei" }
	end
	Panels.Open("Codes")
	local function redeem(text)
		gui.Panels:FindFirstChild("Code", true).Text = text
		task.wait(0.05)
		for _, item in gui.Panels:GetDescendants() do
			if item:IsA("TextButton") and item.Label.Text == "Einlösen" then Harness.SignalOf(item, "Activated"):Fire() break end
		end
		task.wait(0.1)
	end
	local function shows(text)
		for _, item in gui.Panels:FindFirstChild("Gift", true):GetDescendants() do
			if item:IsA("TextLabel") and item.Text == text then return true end
		end
		return false
	end
	redeem("quatsch")
	equal(sent, "quatsch")
	assert(shows("Hast du einen Code?"))
	redeem("fisch")
	assert(shows("3x Gold-Wiesen-Ei"), "Geschenk fehlt")
	equal(gui.Panels:FindFirstChild("Code", true).Text, "")
	snapshot("CodesGift")
	Panels.Close()
end)
test("Angeln gibt es am Stand, nicht im Shop", function()
	local function has(text)
		for _, item in gui.Panels:GetDescendants() do
			if item:IsA("TextLabel") and item.Text == text then return true end
		end
		return false
	end
	Panels.Open("Shop")
	for _, rod in Config.Rods do
		assert(not has(rod.Name), rod.Name .. " steht im Shop")
	end
	for _, name in { "Eier", "Pässe", "Geld" } do
		for _, item in gui.Panels:GetDescendants() do
			if item:IsA("TextButton") and item.Label.Text == name then
				Harness.SignalOf(item, "Activated"):Fire()
				break
			end
		end
		task.wait()
		snapshot("Shop" .. name)
		assert(name ~= "Pässe" or has(Config.Store.ShopRod.Name), "besondere Angel fehlt")
	end
	Panels.Close()
	Panels.Open("Angeln", "Magma")
	for _, rod in Config.Rods do
		assert(has(rod.Name), rod.Name .. " fehlt am Stand")
	end
	local list = gui.Panels:FindFirstChild("Magma", true).Parent
	assert(list.CanvasPosition.X > 1000, "scrollt nicht zur Angel am Podest")
	Panels.Close()
end)
test("Klick auf ein Schild baut nur das eigene Gehege oder den eigenen Teich aus", function()
	local Signs = h.Require(client.UpgradeSigns)
	local Vector3, CFrame = roblox.Vector3.new, roblox.CFrame.new
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Parent = character
	player.Character = character
	local calls, penCalls = 0, 0
	serverNet.Functions.UpgradePen.OnServerInvoke = function()
		penCalls += 1
		return true, 2
	end
	serverNet.Functions.UpgradePond.OnServerInvoke = function()
		calls += 1
		return true, 14
	end
	local function hits(plotIndex, offset, target, kind)
		local sign = Config.Map.SignCFrame(kind or "Pond", plotIndex)
		root.CFrame = sign * CFrame(-9, -2, -2)
		local from = (sign * CFrame(offset)).Position
		return (kind or "Pond") == Signs.Hits(roblox.Ray.new(from, ((sign * CFrame(target)).Position - from).Unit))
	end
	assert(hits(3, Vector3(-8, 4, -16), Vector3(0, 0, 0)), "Mitte der Tafel nicht getroffen")
	assert(hits(3, Vector3(-8, 4, -16), Vector3(1.6, -1.1, 0)), "Knopf nicht getroffen")
	assert(not hits(3, Vector3(-8, 4, -16), Vector3(-9, 0, 0)), "Klick aufs Wasser zählt als Tafel")
	assert(not hits(3, Vector3(0, 0, 16), Vector3(0, 0, 0)), "von hinten")
	assert(not hits(5, Vector3(-8, 4, -16), Vector3(0, 0, 0)), "fremde Tafel")
	assert(hits(3, Vector3(-8, 4, -16), Vector3(0, 0, 0), "Pen"), "Schild am Gehege nicht getroffen")
	assert(not hits(3, Vector3(0, 0, 16), Vector3(0, 0, 0), "Pen"), "Gehege-Schild von hinten")
	assert(hits(3, Vector3(-8, 4, -16), Vector3(0, 0, 0), "Hatchery"), "Schild am Brutplatz nicht getroffen")
	Signs.Upgrade("Pond")
	Signs.Upgrade("Pen")
	equal(calls, 1)
	equal(penCalls, 1)
	root:Destroy() -- die Figur ist wieder weg
end)
test("Am Teich angelt die Figur von selbst", function()
	local character = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = Config.Map.PondCFrame(3) * roblox.CFrame.new(0, 3, -13)
	root.Parent = character
	character.PrimaryPart = root
	character.Parent = workspaceFolder
	player.Character = character
	camera.CFrame = root.CFrame
	player:SetAttribute("Training", 13)
	local jumps, inside = 0, false
	local started = os.clock()
	while os.clock() - started < 5.6 do
		frame:Fire(1 / 30)
		local show = workspaceFolder:FindFirstChild("Training")
		assert(show, "Köder fehlt")
		local fish = show:FindFirstChildOfClass("Model")
		if fish and not inside then jumps += 1 end
		inside = fish ~= nil
		task.wait(0.03)
	end
	equal(jumps, 1, "Fische in 5,6 s")
	serverNet.Events.Trained:FireClient(player, 20)
	task.wait()
	assert(root:FindFirstChild("Gain"), "+20 fehlt")
	player:SetAttribute("Training", nil)
	frame:Fire(1 / 30)
	assert(not workspaceFolder:FindFirstChild("Training"), "angelt nach dem Weggehen weiter")
	character:Destroy()
end)
test("Power-Bar und Wurf-Anzeige", function()
	local PowerBar = h.Require(client.UI.PowerBar)
	PowerBar.Show(0.7)
	PowerBar.SetPointer(0.62)
	PowerBar.ShowResult("Great", 74)
	h.Require(client.UI.Hud).SetAction("WERFEN!")
	h.Require(client.UI.Hud).Toast("🥚 Frost-Ei geangelt!", "Success")
	task.wait(0.05)
	snapshot("PowerBar")
	PowerBar.Hide()
end)
test("Reveal: Zahl klettert, Figur steht fest, danach ist alles wieder frei", function()
	local seen, held
	local fogEnd, air = lightingFolder.FogEnd, roblox.Instance.new("Atmosphere")
	air.Parent = lightingFolder
	local running = true
	task.spawn(function()
		while running do
			frame:Fire(1 / 60)
			task.wait()
		end
	end)
	local acts = {}
	for step = 1, 12 do -- die Kamera reist: jede Sekunde ein anderer Ort
		task.delay(step, function()
			table.insert(acts, camera.CFrame.Position)
		end)
	end
	task.delay(5.6, function() equal(gui.Reveal:FindFirstChild("Odds", true):GetAttribute("Text"), "1 ZU ???") snapshot("RevealUmriss") end)
	task.delay(8.4, function() assert(gui.Reveal.Awaken.Visible and gui.Reveal.Awaken.Text == "ETWAS SIEHT DICH ...") snapshot("RevealErwacht") end)
	task.delay(14.5, function()
		seen = gui.Reveal:FindFirstChild("Odds", true):GetAttribute("Text")
		held = h.Require(client.Freeze).IsOn()
		snapshot("RevealZahl")
	end)
	task.delay(18, function() snapshot("Reveal") end)
	serverNet.Events.PetHatched:FireClient(player, { Egg = "CosmosEgg", Pet = "VoidColossus", Size = "Huge", Lucky = 999999991, Chance = 1e-9, New = true, Placed = true, Origin = roblox.CFrame.new(20, 1, -50) })
	local _, _, total = Formulas.RevealTimes(1e-9, 3, 7)
	task.wait(total + 0.6)
	local way = 0
	for index = 2, #acts do way += (acts[index] - acts[index - 1]).Magnitude end
	assert(#acts == 12 and way > 400, "Kamera reist nicht: " .. way)
	running = false
	assert(seen:match("^1 ZU ") and #seen > 6 and seen ~= "1 ZU 1.000.000.000", "Zahl klettert nicht: " .. tostring(seen))
	assert(held and not h.Require(client.Freeze).IsOn(), "Figur nicht festgehalten oder hängt fest")
	assert(not workspaceFolder:FindFirstChild("RevealStage"), "Film blieb stehen")
	assert(camera.CameraType ~= roblox.Enum.CameraType.Scriptable, "Kamera hängt")
	assert(gui.Hud.Enabled, "HUD bleibt aus")
	for _, name in { "RevealGlow", "RevealTint", "RevealFocus" } do assert(not lightingFolder:FindFirstChild(name), name .. " blieb an") end
	assert(lightingFolder.ClockTime == 14 and lightingFolder.Ambient == roblox.Color3.fromRGB(87, 92, 128), "Licht der Insel nicht wiederhergestellt")
	equal(lightingFolder.FogEnd, fogEnd)
	assert(air.Parent == lightingFolder, "Atmosphäre fehlt danach")
	air:Destroy()
end)
test("Zahl beim Schlüpfen: Ziffern wachsen von rechts, färben sich und räumen auf", function()
	local Counter = h.Require(client.UI.OddsCounter)
	local counter = Counter.new(roblox.Instance.new("Frame"))
	counter:Reset()
	counter:Set("1 ZU", "990")
	local seen = {}
	for power = 0, 6 do seen[Counter.ColorAt(10 ^ power):ToHex()] = true end
	local kinds = 0
	for _ in seen do kinds += 1 end
	equal(kinds, 7) -- jede Zehnerstelle hat ihre eigene Farbe
	equal(Counter.ColorAt(1e9):ToHex(), Counter.ColorAt(1e6):ToHex())
	assert(Counter.ColorAt(300):ToHex() ~= Counter.ColorAt(400):ToHex(), "Farbe wandert nicht fliessend")
	counter:Pop()
	counter:Step()
	assert(counter.Sparks[1].Visible and counter.Landed == 0, "keine Funken unterwegs")
	local ones = counter.Glyphs[1]
	counter:Set("1 ZU", "1.000.000.000")
	equal(#counter.Glyphs, 13)
	assert(counter.Glyphs[1] == ones, "Einer bleiben nicht Einer")
	counter:Paint(roblox.Color3.new(1, 0.7, 0), true)
	counter:Land()
	for _ = 1, 20 do counter:Step() task.wait(0.01) end
	local left, right = counter.Glyphs[13], counter.Glyphs[1]
	assert(left.X < right.X and math.abs(left.Goal) < 420 and math.abs(right.Goal) < 420, "Zahl passt nicht ins Bild")
	assert(counter.Flare.Visible, "kein Lichtblitz")
	counter:Set("1 ZU", "???")
	equal(#counter.Row:GetChildren(), 18)
	equal(counter.Frame:GetAttribute("Text"), "1 ZU ???")
end)
test("Reveal: jedes Pet hat eine runde Fassung ohne Würfel", function()
	local PetBuilder, Creature = h.Require(h.Shared.Builders.PetBuilder), h.Require(h.Shared.Builders.Creature)
	for id in Config.Pets do
		local round, blocky = {}, {}
		for index, list in { round, blocky } do
			for _, group in PetBuilder.Sculpt(id, index == 1).Groups do
				if not group.Name:find("^Orbit") and not group.Name:find("^Floaters") then table.move(group.Pieces, 1, #group.Pieces, #list + 1, list) end
			end
		end
		for _, piece in round do assert(piece.Round, id .. ": noch ein Würfel") end
		assert(#round > 30 and #round < 1200, id .. ": " .. #round .. " Teile")
		local low, high = Creature.Bounds(round)
		local a, b = Creature.Bounds(blocky)
		assert(math.abs(low.Y) < 0.01 and (high - low).Magnitude / (b - a).Magnitude > 0.7, id .. ": falsche Grösse")
	end
	local function count(model)
		local parts, spheres = 0, 0
		for _, item in model:GetDescendants() do
			parts += if item:IsA("BasePart") then 1 else 0
			spheres += if item:IsA("SpecialMesh") then 1 else 0
		end
		return parts, spheres
	end
	local visible = h.Require(h.Shared.Builders.PetVisible)
	for id in Config.Pets do -- veraltet? `lune run tests/petparts` erzeugt die Liste neu
		for name, rough in { Near = false, Far = true } do
			local total = 0
			for _, group in PetBuilder.Sculpt(id, true, rough).Groups do total += #group.Pieces end
			equal(#visible[id][name], math.ceil(total / 4), `{id} {name}`)
		end
	end
	for id in Config.Pets do
		local near, round = count(PetBuilder.Build(id, 1))
		local far = count(PetBuilder.Build(id, 1, true))
		assert(round > 20 and near < 1100, `{id}: {near} Teile`)
		assert(far <= math.min(near, 170), `{id}: ferne Fassung hat {far} Teile`)
	end
end)
test("Reveal: jede Welt hat ihren eigenen Film, am Ende verdeckt nichts das Pet", function()
	local Films = h.Require(client.Films)
	local cf, vec = roblox.CFrame.new, roblox.Vector3.new
	local names, says, blocked = { "Golden", "Boss", "Pirate", "Lucky" }, {}, {}
	for _, zone in Config.Zones do table.insert(names, zone.Id) end
	equal(#names, 14)
	for _, name in names do
		assert(Films.List[name], name .. " hat keinen Film")
		local kit = Films.Kit.new(cf(), "FilmTest")
		local film = Films.Play(name, kit)
		assert(not says[film.Say], name .. ": Spruch doppelt")
		says[film.Say] = true
		local guess, time, common, ghosts = false, 0, 0, 0
		for index, shot in film.Shots do
			guess = guess or shot.Guess == true
			if (shot.From or 1) <= 1 then common += 1 end
			if shot.Start then shot.Start() end
			for step = 0, 12 do
				time += 0.15
				kit.EggAt, kit.PetAt = nil, nil
				table.clear(kit.Ghosts)
				shot.Step(step / 12, time)
				local eye = kit.Eye.Position
				assert(eye == eye and eye.Magnitude < 5000 and kit.Fov > 20 and kit.Fov < 111, `{name} {index}: Kamera ungültig`)
				if #kit.Ghosts > 0 then ghosts += 1 end
			end
			if index == #film.Shots then
				assert(kit.PetAt and (kit.PetAt.Position - film.Stand.Position).Magnitude < 1.6, name .. ": Pet landet nicht an seinem Platz")
			end
		end
		assert(guess and ghosts >= 6 and common >= 3 and #film.Shots >= 4, name .. ": Einstellungen fehlen")
		local parts = 0
		for _, item in kit.Folder:GetDescendants() do if item:IsA("BasePart") then parts += 1 end end
		local figure = kit.Folder:FindFirstChild("BossAbyss") -- im Spiel vom Server zu wenigen Teilen verschmolzen
		for _, item in if figure then figure:GetDescendants() else {} do if item:IsA("BasePart") then parts -= 1 end end
		assert(parts > 500 and parts < 4200, `{name}: {parts} Teile`)
		-- Schlussbild: freie Sicht von der Kamera auf das Pet
		for look = 0, 17 do
			local t, big = look // 2, if look % 2 == 0 then 1 else 2.9 -- normal und TITAN
			if film.Idle then film.Idle(t, film.Glow) end
			local around, lift = film.View(t)
			local center = film.Stand.Position + vec(0, 3 * big, 0)
			local way = (roblox.CFrame.Angles(0, around, 0) * roblox.CFrame.Angles(lift, 0, 0)):VectorToWorldSpace(vec(0, 0, -1))
			for _, item in kit.Folder:GetDescendants() do
				if item:IsA("BasePart") and item.Transparency < 0.5 and item.Size.Magnitude > 2.4 then
					for far = 4, 13 do
						local spot = item.CFrame:PointToObjectSpace(center + way * far * big)
						local half = item.Size / 2
						local inside = if item:FindFirstChildOfClass("SpecialMesh") then (spot / half).Magnitude < 1 else math.abs(spot.X) < half.X and math.abs(spot.Y) < half.Y and math.abs(spot.Z) < half.Z
						if inside then blocked[`{name} x{big}: {item.Size} bei {item.CFrame.Position - film.Stand.Position}`] = t end
					end
				end
			end
		end
		kit.Folder:Destroy()
	end
	local list = {}
	for what in blocked do table.insert(list, what) end
	assert(#list == 0, "Etwas steht vor dem Pet: " .. table.concat(list, "\n"))
	lightingFolder.FogColor, lightingFolder.FogStart, lightingFolder.FogEnd = roblox.Color3.new(), 0, 100000
end)
test("Reveal: Überspringen zeigt sofort das Ergebnis, häufige Pets ohne grosse Show", function()
	local running, most = true, 0
	task.spawn(function()
		while running do
			frame:Fire(1 / 60)
			local stage = workspaceFolder:FindFirstChild("RevealStage")
			most = math.max(most, if stage then #stage:GetDescendants() else 0)
			task.wait()
		end
	end)
	local info = gui.Reveal:FindFirstChild("Skip", true)
	local function hatch(pet, chance) serverNet.Events.PetHatched:FireClient(player, { Egg = "MeadowEgg", Pet = pet, Size = "Normal", Lucky = 5, Chance = chance, New = false, Placed = false }) end
	local Reveal = h.Require(client.UI.Reveal)
	hatch(Config.Eggs.MeadowEgg.Pets[6].Id, 1e-6)
	task.wait(0.4)
	Harness.SignalOf(info, "Activated"):Fire()
	task.wait(0.4)
	assert(info.Label.Text == "Weiter" and gui.Reveal:FindFirstChild("Odds", true):GetAttribute("Text") == "1 ZU 1.000.000", "nicht übersprungen")
	Harness.SignalOf(info, "Activated"):Fire() -- zu früh: Doppelklick
	task.wait(0.1)
	assert(Reveal.Active, "Doppelklick klickt das Ergebnis weg")
	task.wait(0.4)
	Harness.SignalOf(info, "Activated"):Fire()
	task.wait(0.15)
	assert(not Reveal.Active, "Weiter beendet das Ergebnis nicht")
	-- drei Eier auf einmal: alle Filme fallen weg
	local all = gui.Reveal:FindFirstChild("SkipAll", true)
	for _ = 1, 3 do task.spawn(hatch, Config.Eggs.MeadowEgg.Pets[6].Id, 1e-6) end
	task.wait(0.4)
	assert(all.Visible and info.Label.Text == "Überspringen", "Knopf für alle fehlt")
	Harness.SignalOf(all, "Activated"):Fire()
	task.wait(2.4)
	assert(not Reveal.Active and gui.Hud.Enabled, "hängt nach dem Überspringen")
	most = 0
	local begin = os.clock()
	hatch(Config.Eggs.MeadowEgg.Pets[1].Id, 0.9)
	while Reveal.Active do task.wait() end
	assert(os.clock() - begin < 6.6, "häufiges Pet dauert zu lange")
	-- Boss-Pet: ohne Ei, mit dem Boss-Film
	serverNet.Events.PetHatched:FireClient(player, { Pet = "SpikeBomb", Size = "Normal", Chance = 1 / 12, New = true, Placed = false })
	task.wait(0.5)
	assert(workspaceFolder:FindFirstChild("BossPuffer", true), "der eigene Boss fehlt im Film")
	Harness.SignalOf(info, "Activated"):Fire()
	task.wait(0.4)
	equal(gui.Reveal:FindFirstChild("Odds", true):GetAttribute("Text"), "1 ZU 12")
	while Reveal.Active do task.wait() end
	running = false
	assert(not workspaceFolder:FindFirstChild("RevealStage"))
end)
test("Eiermarkt: Angebote kaufen, eigenen Preis einstellen", function()
	local calls = {}
	serverNet.Functions.Market.OnServerInvoke = function(_, ...) table.insert(calls, { ... }) return true end
	serverNet.Events.MarketChanged:FireAllClients({
		{ Seller = 1, Name = "Tester", Uid = "m1", Id = "SnowEgg", Price = 125_000 }, { Seller = 5, Name = "MaxFischer", Uid = "u4", Id = "CosmosRareEgg", Price = 5e9 },
		{ Seller = 6, Name = "EierQueen", Uid = "u9", Id = "ReefEgg", Price = 1_250_000 }, { Seller = 7, Name = "Luca", Uid = "u2", Id = "MeadowEgg", Price = 90 },
	})
	local function press(name, text)
		for _, item in gui.Panels:GetDescendants() do
			if item:IsA("TextButton") and item.Name == name and (not text or item.Label.Text == text) then Harness.SignalOf(item, "Activated"):Fire() task.wait(0.05) return item end
		end
		error("Knopf fehlt: " .. name .. " " .. tostring(text))
	end
	gui.Toasts.Enabled = false
	Panels.Open("Market")
	press("TextButton", "Spieler")
	snapshot("MarketSpieler")
	equal(#gui.Panels:FindFirstChild("Offers", true):GetChildren(), 3 + 2, "eigenes Angebot steht dabei")
	press("TextButton", "$1,25M")
	equal(`{calls[#calls][1]} {calls[#calls][2]} {calls[#calls][3]} {calls[#calls][4]}`, "Buy 6 u9 1250000")
	press("TextButton", "Anbieten")
	press("Pick")
	press("Step4")
	press("Step1")
	press("Step5")
	press("Step3")
	snapshot("MarketAnbieten")
	press("Offer")
	local sold = calls[#calls]
	assert(sold[1] == "Sell" and data.Eggs[sold[2]] and sold[3] > 1 and sold[3] == math.floor(sold[3]), "falscher Preis")
	press("Back")
	equal(calls[#calls][1], "Back")
	Panels.Close()
	gui.Toasts.Enabled = true
end)

test("Tauschen: Anfrage, Fenster öffnet sich, Zusage nennt die Fassung, Schliessen bricht ab", function()
	local calls = {}
	serverNet.Functions.Trade.OnServerInvoke = function(_, ...) table.insert(calls, { ... }) return true end
	local function said() local list = {} for _, value in calls[#calls] do table.insert(list, tostring(value)) end return table.concat(list, " ") end
	serverNet.Events.TradeAsked:FireClient(player, 5, "MaxFischer", serverNow + 20)
	snapshot("TradeAsk")
	Harness.SignalOf(gui.Trading.Ask.Yes, "Activated"):Fire()
	task.wait(0.05)
	equal(said(), "Answer 5 true")
	assert(not gui.Trading:FindFirstChild("Ask"))
	local session = {
		Partner = "MaxFischer", PartnerId = 5, Ready = false, TheirReady = true, Confirm = false, Unlock = serverNow - 1, Version = 7,
		Mine = { { Kind = "Pet", Uid = "fox1", Item = { Id = "Fox" } }, { Kind = "Pet", Uid = "gold1", Item = { Id = "Kitsune", Grade = "Gold" } } },
		Theirs = { { Kind = "Pet", Uid = "q", Item = { Id = "BlossomDragon", Size = "Huge" } }, { Kind = "Egg", Uid = "w", Item = { Id = "CandyRareEgg" } } },
	}
	serverNet.Events.TradeChanged:FireClient(player, session)
	task.wait(0.05)
	assert(Panels.IsOpen(), "Fenster geht nicht auf")
	gui.Toasts.Enabled = false
	snapshot("TradeSession")
	gui.Toasts.Enabled = true
	Harness.SignalOf(gui.Panels:FindFirstChild("Ready", true), "Activated"):Fire()
	task.wait(0.05)
	equal(said(), "Ready 7")
	Harness.SignalOf(gui.Panels:FindFirstChild("Item1", true), "Activated"):Fire()
	task.wait(0.05)
	equal(said(), "Put Pet fox1 false")
	Harness.SignalOf(gui.Panels:FindFirstChild("Own1", true), "Activated"):Fire()
	task.wait(0.05)
	assert(said():match("^Put Pet %w+ true$"), said())
	Panels.Close()
	task.wait(0.05)
	equal(said(), "Cancel")
	local before = #calls
	serverNet.Events.TradeChanged:FireClient(player, nil)
	for id, name in { [5] = "MaxFischer", [6] = "EierQueen" } do
		local other = roblox.Instance.new("Player")
		other.UserId, other.DisplayName = id, name
		other:SetAttribute("NoTrade", if id == 6 then true else nil)
		table.insert(everyone, other)
	end
	Panels.Open("Trade")
	gui.Toasts.Enabled = false
	snapshot("Trade")
	gui.Toasts.Enabled = true
	Harness.SignalOf(gui.Panels:FindFirstChild("Player5", true).Ask, "Activated"):Fire()
	task.wait(0.05)
	equal(said(), "Ask 5")
	everyone[2], everyone[3] = nil, nil
	Panels.Close()
	task.wait(0.05)
	equal(#calls, before + 1, "ohne Tausch abgebrochen")
end)
test("Freunde: Knopf zeigt den Bonus, Fenster zeigt Freunde und lädt ein", function()
	local label = gui.Hud:FindFirstChild("Friends", true).Bonus
	equal(label.Text, "Einladen")
	clientNet.Events.StateChanged.OnClientEvent:Fire({ Passes = { Admin = true, Friends = { Money = 1.2, Luck = 1.1, List = { { Id = 5, Name = "MaxFischer" }, { Id = 6, Name = "EierQueen" } } } } })
	task.wait(0.05)
	equal(label.Text, "+20 %")
	snapshot("HudFreunde")
	Panels.Open("Friends")
	gui.Toasts.Enabled = false
	snapshot("Friends")
	gui.Toasts.Enabled = true
	for _, item in gui.Panels:GetDescendants() do
		if item:IsA("TextButton") and item.Label.Text == "Freunde einladen" then Harness.SignalOf(item, "Activated"):Fire() end
	end
	task.wait(0.05)
	equal(invited, 1)
	Panels.Close()
	clientNet.Events.StateChanged.OnClientEvent:Fire({ Passes = {} })
end)
test("Boss: taucht auf, Klicks werden gesammelt gemeldet, danach ist alles weg", function()
	local Boss = h.Require(client.Boss)
	local sent = 0
	serverNet.Functions.BossPull.OnServerInvoke = function(_, clicks) sent += clicks return true, sent end
	local function phase(name, ends)
		workspaceFolder:SetAttribute("BossSince", serverNow)
		workspaceFolder:SetAttribute("BossEnds", serverNow + ends)
		workspaceFolder:SetAttribute("BossPhase", name)
		frame:Fire(1 / 60)
	end
	for _, info in Config.Boss.List do
		workspaceFolder:SetAttribute("BossId", info.Id)
		workspaceFolder:SetAttribute("BossHealth", 1)
		phase("Warn", 12)
		Boss.Pull()
		assert(workspaceFolder:FindFirstChild("Boss"), "Boss fehlt")
		assert(not gui.Boss.Bar.Visible)
		phase("Fight", 90)
		serverNow += 3
		workspaceFolder:SetAttribute("BossHealth", 0.42)
		workspaceFolder:SetAttribute("BossPullers", 4)
		player:SetAttribute("BossPull", serverNow)
		sent = 0
		for _ = 1, 7 do Boss.Pull() end
		frame:Fire(1 / 60)
		equal(sent, 0)
		assert(gui.Boss.Bar.Visible and gui.Boss.Meter.Visible, "Balken fehlt")
		if info.Id == "BossAbyss" then snapshot("Boss") end
		task.wait(0.6)
		equal(sent, 7)
		Panels.Open("Quests")
		frame:Fire(1 / 60)
		assert(not gui.Boss.Bar.Visible, "Balken über dem Fenster")
		Panels.Close()
		phase("Won", 7)
		serverNow += 2
		frame:Fire(1 / 60)
		phase(nil, 0)
		assert(not workspaceFolder:FindFirstChild("Boss"), "Boss blieb stehen")
	end
	equal(Boss.InFight(), false)
end)
test("Fusion: Fenster schickt den Wunsch, die Show läuft ab und räumt auf", function()
	local sent
	serverNet.Functions.Fuse.OnServerInvoke = function(_, ...) sent = { ... } return true, 1 end
	Panels.Open("Fusion")
	task.wait(0.05)
	local function find(text)
		for _, item in gui.Panels:GetDescendants() do
			if item:IsA("TextButton") and item:FindFirstChild("Label") and item.Label.Text == text then return item end
		end
	end
	Harness.SignalOf(assert(find("Alle x2"), "Alle-Knopf fehlt"), "Activated"):Fire()
	task.wait(0.05)
	equal(sent[1] .. " " .. sent[2], "Fox/Normal 2")
	assert(not Panels.IsOpen(), "Fenster bleibt offen")
	local running, seen, held = true, nil, false
	task.spawn(function()
		while running do frame:Fire(1 / 60) task.wait() end
	end)
	task.delay(3.4, function()
		local folder = workspaceFolder:FindFirstChild("FusionShow")
		seen = folder and #folder:GetChildren()
		held = h.Require(client.Freeze).IsOn()
	end)
	local text
	task.delay(5.6, function() text = gui.Fusion:FindFirstChildOfClass("TextLabel").Text snapshot("Fusion2") end)
	serverNet.Events.Fused:FireClient(player, 1, { Id = "Fox" }, "Gold", 2)
	task.wait(8)
	running = false
	assert(seen and seen >= 5 and held, "Show läuft nicht")
	equal(text, "GOLD Fuchs x2")
	assert(not workspaceFolder:FindFirstChild("FusionShow"), "Show blieb stehen")
	assert(not h.Require(client.Freeze).IsOn() and gui.Hud.Enabled, "Spieler hängt fest")
	assert(camera.CameraType ~= roblox.Enum.CameraType.Scriptable, "Kamera hängt")
end)
test("In den hinteren Welten wird es Nacht, vorn wieder Tag", function()
	camera.CFrame = roblox.CFrame.new(0, 20, 480)
	for _ = 1, 120 do
		frame:Fire(1 / 20)
	end
	assert(lightingFolder.ClockTime > 23, "bleibt hell")
	camera.CFrame = roblox.CFrame.new(0, 20, 0)
	for _ = 1, 120 do
		frame:Fire(1 / 20)
	end
	assert(math.abs(lightingFolder.ClockTime - 14) < 0.1, "bleibt dunkel")
	turned = select(4, hub.CFrame:GetComponents())
	task.wait(0.2)
	frame:Fire(1 / 20)
	assert(select(4, hub.CFrame:GetComponents()) ~= turned, "Windmühle steht still")
end)
Check.finish()
