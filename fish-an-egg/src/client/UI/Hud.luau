--!strict
-- Dauerhafte Anzeige: Menü links, Pets und Eier rechts, Aktionen unten, Geld & Kraft unten links.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local Hud = {}

local gui: ScreenGui
local toastGui: ScreenGui
local toasts: Frame
local events: Frame -- laufende Events unter den Knöpfen rechts
local badges: { [string]: Frame } = {}
local openPanel: (string) -> ()

local function addBadge(button: GuiObject, name: string)
	local badge = Theme.Box(Theme.Red, {
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -18, 0, -10), Visible = false, ZIndex = 6, Parent = button,
	}, 14, 3)
	Theme.Text({ Text = "!", Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.06), Outline = false, ZIndex = 7, Parent = badge })
	badges[name] = badge
end

-- Bunter Menü-Knopf: 3D-Symbol auf glänzender Fläche, Name unten darüber
local function tile(name: string, text: string, kind: string, id: string, color: Color3, size: Vector2, position: UDim2, parent: Instance)
	local button = Theme.Button({
		Color = color, Size = UDim2.fromOffset(size.X, size.Y), Position = position, Radius = 20, Parent = parent,
		OnClick = function()
			openPanel(name)
		end,
	})
	button.Name = name
	Theme.Dots(button, 7, Theme.White, 0.7)
	local picture = size.Y * 1.02
	Thumb.New(kind, id, {
		AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(picture, picture), Position = UDim2.new(0.5, 0, 0, -size.Y * 0.18), ZIndex = 3, Parent = button,
	})
	local label = button:FindFirstChild("Label") :: TextLabel
	label.Text = text
	label.Size = UDim2.new(1, -8, 0, size.Y * 0.28)
	label.Position = UDim2.new(0, 4, 1, -size.Y * 0.33)
	;(label:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = 3.5
	addBadge(button, name)
end

function Hud.Badge(name: string, visible: boolean)
	if badges[name] then
		badges[name].Visible = visible
	end
end

local shown, covered = true, false

function Hud.SetVisible(visible: boolean)
	shown = visible
	gui.Enabled = shown and not covered
	toastGui.Enabled = visible
end

-- Während ein Fenster offen ist, macht die Anzeige Platz (Meldungen bleiben)
function Hud.Cover(cover: boolean)
	covered = cover
	gui.Enabled = shown and not covered
end

-- Meldungen rücken nach unten, solange oben der Boss-Balken steht
function Hud.Lower(lower: boolean)
	toasts.Position = UDim2.new(0.5, 0, 0, if lower then 106 else 16)
end

local banner: Frame? = nil

-- Grosse Meldung für alle: Titel mit Zusatz, verschwindet von selbst
function Hud.Banner(title: string, text: string, color: Color3)
	if banner then
		banner:Destroy()
	end
	local frame = Theme.Box(color, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(620, 118), ZIndex = 2, Parent = toastGui }, 26, 5)
	banner = frame
	Theme.AutoScale(frame)
	Theme.Dots(frame, 22, Theme.White, 0.6)
	Theme.Text({ Text = title, Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(20, 12), Outline = 5, ZIndex = 3, Parent = frame })
	Theme.Text({ Text = text, Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(20, 80), Outline = 3, ZIndex = 3, Parent = frame })
	local scale = frame:FindFirstChild("ScreenScale") :: UIScale
	local goal = scale.Scale
	scale.Scale = goal * 0.3
	Theme.Tween(scale, 0.45, { Scale = goal }, Enum.EasingStyle.Back)
	Sfx.Play("Reveal", 1.1)
	task.delay(6, function()
		if banner == frame then
			banner = nil
			Theme.Tween(scale, 0.25, { Scale = 0 })
			task.wait(0.25)
			frame:Destroy()
		end
	end)
end

local function showEvents()
	events:ClearAllChildren()
	Theme.New("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = events })
	for order, info in Config.Admin.Events do
		local event = State.Data.Passes.Events and State.Data.Passes.Events[info.Id]
		local left = if event then event.Ends - os.time() else 0
		if left > 0 then
			Theme.Pill(`{event.Factor}x {info.Name} {Format.Time(left)}`, info.Color, { Size = UDim2.fromOffset(148, 30), LayoutOrder = order, Parent = events })
		end
	end
	local phase, nextBoss = Workspace:GetAttribute("BossPhase"), Workspace:GetAttribute("BossNext") :: number?
	if phase or nextBoss then
		local text = if phase then "BOSS IST DA!" else `Boss in {Format.Time((nextBoss :: number) - Workspace:GetServerTimeNow())}`
		Theme.Pill(text, if phase then Theme.Red else Theme.Purple, { Name = "Boss", Size = UDim2.fromOffset(148, 30), LayoutOrder = 0, Parent = events })
	end
end

local TOAST_COLORS = { Info = Theme.Blue, Success = Theme.Green, Error = Theme.Red }

function Hud.Toast(text: string, kind: string?)
	local color = (TOAST_COLORS :: any)[kind or "Info"] or Theme.Blue
	local toast = Theme.Box(color, { Size = UDim2.fromOffset(400, 40), LayoutOrder = -math.floor(os.clock() * 10) % 1000000 }, 20, 3)
	Theme.Text({ Text = text, Size = UDim2.new(1, -24, 0.56, 0), Position = UDim2.new(0, 12, 0.16, 0), Parent = toast })
	local pop = Theme.New("UIScale", { Scale = 0.4, Parent = toast })
	toast.Parent = toasts
	Theme.Tween(pop, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	if kind == "Error" then
		Sfx.Play("Error")
	end
	task.delay(3, function()
		Theme.Tween(pop, 0.2, { Scale = 0 })
		task.wait(0.2)
		toast:Destroy()
	end)
end

-- Ruft eine Server-Aktion auf und zeigt Fehlermeldungen an
function Hud.Call(name: string, ...: any): (boolean, any?)
	local ok, result = Net.Functions[name]:InvokeServer(...)
	if not ok then
		Hud.Toast(tostring(result), "Error")
	end
	return ok, result
end

-- Dunkle Leiste mit 3D-Symbol, grossem Wert, kleinem Zusatz und grünem Plus
local function statRow(parent: Instance, icon: string, color: Color3, order: number, onPlus: () -> ()): (TextLabel, TextLabel)
	local row = Theme.Box(Theme.Deep, { Size = UDim2.fromOffset(292, 58), LayoutOrder = order, Parent = parent }, 29, 3)
	Thumb.New("Icon", icon, { Size = UDim2.fromOffset(74, 74), Position = UDim2.fromOffset(-10, -10), ZIndex = 3, Parent = row })
	local function text(size: number, tint: Color3, y: number, outline: number): TextLabel
		return Theme.Text({
			Text = "", Size = UDim2.new(1, -120, 0, size), Position = UDim2.fromOffset(64, y), TextColor3 = tint, Outline = outline,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = row,
		})
	end
	Theme.Button({ Text = "+", Color = Theme.Green, Radius = 21, Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -50, 0, 8), OnClick = onPlus, TextInset = 0, ZIndex = 3, Parent = row })
	return text(31, color, 4, 3), text(17, Theme.White, 35, 2)
end

local actionButton: TextButton
local actionText = ""

-- Grosser Knopf unten: "ANGELN!" abseits des Ufers, "WERFEN!" an der Power-Bar, "TRAINIEREN!" / "AUFHÖREN" am Teich, nil = ausgeblendet
function Hud.SetAction(text: string?)
	if (text or "") ~= actionText then
		actionText = text or ""
		actionButton.Visible = text ~= nil
		if text then
			Theme.SetText(actionButton, text)
		end
	end
end

function Hud.Start(open: (string) -> (), onAction: () -> ())
	openPanel = open
	gui = Theme.New("ScreenGui", {
		Name = "Hud", ResetOnSpawn = false, DisplayOrder = 1,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})

	-- links: Hauptmenü, der Shop doppelt so breit; oben fest, damit Kraft und Geld darunter frei bleiben
	local left = Theme.New("Frame", {
		Name = "Menu", Position = UDim2.fromOffset(20, 10),
		Size = UDim2.fromOffset(188, 462), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(left)
	local small = Vector2.new(88, 82)
	tile("Shop", "Shop", "Icon", "Shop", Theme.Pink, Vector2.new(188, 82), UDim2.new(), left)
	tile("Rebirth", "Rebirth", "Icon", "Rebirth", Theme.Yellow, small, UDim2.fromOffset(0, 95), left)
	tile("Index", "Index", "Icon", "Index", Theme.Orange, small, UDim2.fromOffset(100, 95), left)
	tile("Rewards", "Belohnung", "Icon", "Rewards", Theme.Teal, small, UDim2.fromOffset(0, 190), left)
	tile("Daily", "Täglich", "Icon", "Daily", Theme.Cyan, small, UDim2.fromOffset(100, 190), left)
	tile("Quests", "Aufgaben", "Icon", "Quests", Theme.Red, small, UDim2.fromOffset(0, 285), left)
	tile("Codes", "Codes", "Icon", "Ticket", Theme.Green, small, UDim2.fromOffset(100, 285), left)
	tile("Trade", "Tauschen", "Icon", "Trade", Theme.Blue, small, UDim2.fromOffset(0, 380), left)
	tile("Market", "Markt", "Icon", "Market", Theme.Purple, small, UDim2.fromOffset(100, 380), left)

	-- rechts: Pets und Eier
	local right = Theme.New("Frame", {
		Name = "Side", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 24),
		Size = UDim2.fromOffset(116, 256), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(right)
	tile("Pets", "Pets", "Pet", "Penguin", Theme.Orange, Vector2.new(116, 116), UDim2.new(), right)
	tile("Eier", "Eier", "Icon", "Eggs", Theme.Purple, Vector2.new(116, 116), UDim2.fromOffset(0, 138), right)

	local friends = Theme.Button({
		Name = "Friends", Color = Theme.Teal, Radius = 18, Size = UDim2.fromOffset(148, 48), Position = UDim2.fromOffset(-32, 272), Parent = right,
		OnClick = function()
			openPanel("Friends")
		end,
	})
	Thumb.New("Icon", "Friends", { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(-10, -11), ZIndex = 3, Parent = friends })
	Theme.Text({ Text = "Freunde", Size = UDim2.fromOffset(88, 18), Position = UDim2.fromOffset(52, 5), Outline = 2.5, ZIndex = 3, Parent = friends })
	local friendBonus = Theme.Text({ Name = "Bonus", Text = "", Size = UDim2.fromOffset(88, 20), Position = UDim2.fromOffset(52, 22), Outline = 2.5, ZIndex = 3, Parent = friends })

	events = Theme.New("Frame", { Name = "Events", Position = UDim2.fromOffset(-32, 332), Size = UDim2.fromOffset(148, 150), BackgroundTransparency = 1, Parent = right })
	local function addAdmin()
		if State.Data.Passes.Admin and not right:FindFirstChild("Admin") then
			tile("Admin", "Admin", "Icon", "Crown", Theme.Red, Vector2.new(116, 80), UDim2.fromOffset(0, 336), right)
			events.Position = UDim2.fromOffset(-32, 428)
		end
	end

	-- unten Mitte: grosser Angel-Knopf mit Ei
	local action = Theme.New("Frame", {
		Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104),
		Size = UDim2.fromOffset(340, 96), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(action)
	actionButton = Theme.Button({ Text = "", Color = Theme.Orange, Size = UDim2.fromScale(1, 1), Radius = 28, OnClick = onAction, Visible = false, Parent = action })
	Theme.Dots(actionButton, 14, Theme.White, 0.6)
	local label = actionButton:FindFirstChild("Label") :: TextLabel
	label.Size = UDim2.new(1, -112, 0.62, 0)
	label.Position = UDim2.new(0, 98, 0.12, 0)
	;(label:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = 5
	-- echtes Ei aus dem Spiel, das über den Knopf hinausragt
	Thumb.New("Egg", "MeadowEgg", { Size = UDim2.fromOffset(136, 136), Position = UDim2.fromOffset(-30, -38), Rotation = -10, ZIndex = 5, Parent = actionButton })

	-- unten links: Kraft und Geld
	local stats = Theme.New("Frame", {
		Name = "Stats", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -14),
		Size = UDim2.fromOffset(300, 130), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Theme.AutoScale(stats)
	local strength, reach = statRow(stats, "Strength", Theme.Yellow, 1, function()
		Hud.Call("Teleport", "Pond") -- dort gibt es Kraft
	end)
	local money, income = statRow(stats, "Money", Theme.Money, 2, function()
		openPanel("Shop")
	end)

	-- eigene Ebene über den Fenstern, damit Meldungen immer sichtbar sind
	toastGui = Theme.New("ScreenGui", {
		Name = "Toasts", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = gui.Parent,
	})
	toasts = Theme.New("Frame", {
		Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(480, 300), BackgroundTransparency = 1, Parent = toastGui,
	}, {
		Theme.New("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Theme.AutoScale(toasts)

	State.Observe(function(changes)
		local data = State.Data
		if changes.Money then
			money.Text = Format.Money(data.Money)
		end
		if changes.Pets or changes.PenLevel or changes.Rebirths or changes.Passes then
			income.Text = "+" .. Format.Money(State.Income()) .. "/s"
		end
		if changes.Passes then
			addAdmin()
			local boost = Formulas.Percent(data.Passes.Friends and data.Passes.Friends.Money or 1)
			friendBonus.Text = if boost > 0 then `+{boost} %` else "Einladen"
			friendBonus.TextColor3 = if boost > 0 then Theme.Yellow else Theme.White
			showEvents()
		end
		if changes.Strength then
			strength.Text = Format.Short(data.Strength)
			local best = Formulas.ThrowDistance(data.Strength, Config.Game.Throw.PerfectFactor)
			reach.Text = `bis {math.floor(best)} m · {Formulas.ZoneAt(best).Name}`
			Hud.Badge("Rebirth", data.Strength >= Formulas.RebirthRequirement(data.Rebirths))
		end
	end)

	-- Hinweis-Punkte für abholbare Belohnungen und fertige Eier
	task.spawn(function()
		while true do
			local data = State.Data
			local now = os.time()
			showEvents() -- Restzeiten
			Hud.Badge("Daily", data.Daily.Day < Formulas.Day(now))
			local reward = false
			for index, entry in Config.Rewards.Playtime do
				if data.Playtime.Seconds >= entry.Minutes * 60 and not data.Playtime.Claimed[tostring(index)] then
					reward = true
				end
			end
			Hud.Badge("Rewards", reward)
			local index = false
			for _, zone in Config.Zones do
				index = index or Formulas.IndexReady(data, zone.Id)
			end
			Hud.Badge("Index", index)
			local quest, all = false, #data.Quests.List > 0
			for _, entry in data.Quests.List do
				local done = entry.Have >= entry.Goal
				quest = quest or done and not entry.Claimed
				all = all and done
			end
			Hud.Badge("Quests", quest or all and not data.Quests.Bonus)
			local used, loose = 0, false
			for _, egg in data.Eggs do
				if egg.Nest then
					used += 1
				else
					loose = true
				end
			end
			Hud.Badge("Eier", loose and used < Config.Hatchery[data.HatchLevel].Nests)
			task.wait(1)
		end
	end)
end

return Hud
