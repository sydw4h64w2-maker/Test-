-- Startet das komplette Client-UI ohne Roblox und öffnet jedes Fenster:  lune run tests/client [ordner]
-- Mit Ordner-Argument wird der UI-Baum als JSON abgelegt (für Vorschaubilder).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Harness = require("./harness")
local Check = require("./check")
local test = Check.test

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
local gui = roblox.Instance.new("PlayerGui")
gui.Name = "PlayerGui"
gui.Parent = player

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
local lighting = { ClockTime = 14 }
local windmill = roblox.Instance.new("Model")
local hub = roblox.Instance.new("Part")
hub.Parent = windmill
windmill.PrimaryPart = hub
windmill:SetAttribute("Axis", "Z")
windmill:SetAttribute("Speed", 0.5)
windmill.Parent = workspaceFolder
local turned
local inputBegan = Harness.signal()
local petModel
local h = Harness.new({
	Lighting = lighting,
	Workspace = workspaceFolder,
	Players = { LocalPlayer = player, GetPlayerByUserId = function() return player end },
	TweenService = tween,
	RunService = { RenderStepped = frame, PreSimulation = frame },
	SoundService = roblox.Instance.new("Folder"),
	UserInputService = { InputBegan = inputBegan, InputChanged = Harness.signal(), TouchEnabled = true, TouchTapInWorld = Harness.signal() },
	ProximityPromptService = { PromptTriggered = Harness.signal() },
	MarketplaceService = {},
	CollectionService = {
		GetInstanceAddedSignal = function() return Harness.signal() end,
		GetInstanceRemovedSignal = function() return Harness.signal() end,
		GetTagged = function(_, tag) return if tag == "MapSpin" then { windmill } elseif tag == "PenPet" then { petModel } else {} end,
	},
}, { TweenInfo = { new = function() return {} end } })
local serverNet, clientNet = Harness.network(player)
h.Mock(h.Shared.Net, clientNet)

local Config = h.Require(h.Shared.Config)
local plots = roblox.Instance.new("Folder")
plots.Name = "Plots"
plots.Parent = workspaceFolder
local plot = roblox.Instance.new("Folder")
plot.Parent = plots
plot:SetAttribute("OwnerId", 1)
plot:SetAttribute("Index", 3)
petModel = h.Require(h.Shared.Builders.PetBuilder).Build("Fox")
petModel.Parent = plot
for name, value in { PetId = "Fox", Plot = 3, Level = 3, X = 4, Z = 20, Since = 100, Seed = 5 } do
	petModel:SetAttribute(name, value)
end
local pets, eggs, index = {}, {}, {}
local n = 0
for id, pet in Config.Pets do
	n += 1
	if pet.Order % 3 == 0 then
		pets["u" .. n] = { Id = id, Slot = if pet.Order <= 15 then pet.Order // 3 else nil }
		index[id] = 1
	end
end
for id, egg in Config.Eggs do
	n += 1
	eggs["u" .. n] = { Id = id, Nest = if egg.Order <= 3 then egg.Order else nil, ReadyAt = if egg.Order <= 3 then os.time() + (egg.Order - 1) * 40 else nil }
end
local data = {
	Money = 2_345_678, Strength = 45_300, TrainLevel = 42, Rods = { Wood = true, Bamboo = true, Iron = true, Gold = true }, EquippedRod = "Gold",
	PenLevel = 3, Eggs = eggs, Pets = pets, Index = index, Rebirths = 1, Daily = { Day = os.time() // 86400 - 1, Streak = 2 },
	Playtime = { Day = os.time() // 86400, Seconds = 640, Claimed = { ["1"] = true } }, Stats = { Casts = 5, Hatched = 3, BestDistance = 120 }, Passes = {},
}
serverNet.Functions.GetState.OnServerInvoke = function() return data end
for _, name in { "StartBar", "StopBar", "Teleport", "Train", "BuyRod", "PlaceEgg" } do
	serverNet.Functions[name].OnServerInvoke = function() return false, "Testmeldung" end
end

-- UI-Baum als JSON
local PROPS = {
	"Size", "Position", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "Visible", "ZIndex", "LayoutOrder", "AutomaticSize",
	"Text", "TextColor3", "TextScaled", "TextSize", "Transparency", "TextXAlignment", "Rotation", "CornerRadius", "Thickness", "Color", "Scale", "Padding", "FillDirection",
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
local target = process.args[1]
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
for _, name in { "Shop", "Training", "Gehege", "Rucksack", "Sell", "Index", "Rebirth", "Rewards", "Daily", "Store" } do
	test("Fenster " .. name, function()
		Panels.Open(name)
		assert(Panels.IsOpen())
		-- jeden Knopf im Fenster einmal drücken darf keinen Fehler werfen
		snapshot(name)
		Panels.Close()
	end)
end
test("Rucksack-Reiter Pets", function()
	Panels.Open("Rucksack")
	for _, button in gui:GetDescendants() do
		if button:IsA("TextButton") and button.Label.Text == "🐾 Pets" then
			Harness.SignalOf(button, "Activated"):Fire()
			break
		end
	end
	task.wait(0.05)
	snapshot("RucksackPets")
	Panels.Close()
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
test("Pet von oben platzieren", function()
	local Placement = h.Require(client.Placement)
	local uid
	for id, pet in data.Pets do uid = if pet.Slot == nil then id else uid end
	local sent
	serverNet.Functions.PlacePet.OnServerInvoke = function(_, ...) sent = { ... } return true, 1 end
	roblox.implementMethod("Camera", "ScreenPointToRay", function(self, x, y)
		return { Origin = self.CFrame.Position, Direction = roblox.Vector3.new((x - 640) / 640, -1, (y - 360) / 640) }
	end)
	Placement.Start(uid)
	assert(Placement.Active and gui.Placement.Enabled and not gui.Hud.Enabled, "Ansicht startet nicht")
	assert(workspaceFolder:FindFirstChild("PlacementGhost"), "Pet fehlt am Zeiger")
	frame:Fire(1 / 20)
	snapshot("Placement")
	local touch = roblox.Enum.UserInputType.Touch
	inputBegan:Fire({ UserInputType = touch, Position = roblox.Vector3.new(640, 5000, 0) }, false)
	Placement.Confirm()
	assert(not sent, "ausserhalb des Geheges platziert")
	inputBegan:Fire({ UserInputType = touch, Position = roblox.Vector3.new(390, 360, 0) }, false)
	assert(not sent, "Antippen setzt schon ab")
	Placement.Confirm()
	assert(sent and sent[1] == uid, "nicht an den Server geschickt")
	assert(h.Require(h.Shared.PetPath).Free(3, sent[2], sent[3], 1.6), "Stelle ist nicht frei")
	assert(not Placement.Active and gui.Hud.Enabled and not workspaceFolder:FindFirstChild("PlacementGhost"), "Ansicht bleibt offen")
	assert(camera.CameraType ~= roblox.Enum.CameraType.Scriptable, "Kamera hängt")
	Placement.Start(uid)
	Placement.Cancel()
	assert(gui.Hud.Enabled and not gui.Placement.Enabled, "Abbrechen geht nicht")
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
test("Reveal spielt vollständig ab und gibt die Kamera frei", function()
	local running = true
	task.spawn(function()
		while running do
			frame:Fire(1 / 60)
			task.wait()
		end
	end)
	task.delay(3, function() snapshot("Reveal") end)
	serverNet.Events.PetHatched:FireClient(player, { Egg = "CosmosEgg", Pet = "VoidColossus", Chance = 1e-8, New = true, Placed = true, Origin = roblox.CFrame.new(20, 1, -50) })
	task.wait(5.2)
	running = false
	assert(not workspaceFolder:FindFirstChild("RevealStage"), "Bühne blieb stehen")
	assert(camera.CameraType ~= roblox.Enum.CameraType.Scriptable, "Kamera hängt")
	assert(gui.Hud.Enabled, "HUD bleibt aus")
end)
test("In den hinteren Welten wird es Nacht, vorn wieder Tag", function()
	camera.CFrame = roblox.CFrame.new(0, 20, 480)
	for _ = 1, 120 do
		frame:Fire(1 / 20)
	end
	assert(lighting.ClockTime > 23, "bleibt hell")
	camera.CFrame = roblox.CFrame.new(0, 20, 0)
	for _ = 1, 120 do
		frame:Fire(1 / 20)
	end
	assert(math.abs(lighting.ClockTime - 14) < 0.1, "bleibt dunkel")
	turned = select(4, hub.CFrame:GetComponents())
	task.wait(0.2)
	frame:Fire(1 / 20)
	assert(select(4, hub.CFrame:GetComponents()) ~= turned, "Windmühle steht still")
end)
Check.finish()
