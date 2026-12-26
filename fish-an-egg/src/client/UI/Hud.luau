--!strict
-- Dauerhafte Anzeige: Schnellzugriffe oben, Menü links, Aktionen unten, Geld & Kraft unten links.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)

local Hud = {}

local gui: ScreenGui
local toasts: Frame
local badges: { [string]: Frame } = {}
local openPanel: (string) -> ()

local function addBadge(button: GuiObject, name: string)
	local badge = Theme.Box(Theme.Red, {
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -18, 0, -10), Visible = false, ZIndex = 6, Parent = button,
	}, 5, 3)
	Theme.Text({ Text = "!", Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.06), Outline = false, ZIndex = 7, Parent = badge })
	badges[name] = badge
end

-- Quadratischer Baustein-Knopf mit grossem Icon und Beschriftung an der Unterkante
local function tile(name: string, icon: string, color: Color3, size: number, onClick: () -> ()): TextButton
	local button = Theme.Button({ Color = color, Size = UDim2.fromOffset(size, size), OnClick = onClick })
	button.Name = name
	Theme.Studs(button, 3, 3)
	Theme.Text({ Text = icon, Size = UDim2.fromScale(0.7, 0.62), Position = UDim2.fromScale(0.15, 0.05), Outline = false, ZIndex = 3, Parent = button })
	local label = button:FindFirstChild("Label") :: TextLabel
	label.Text = name
	label.Size = UDim2.fromScale(1.04, 0.29)
	label.Position = UDim2.fromScale(-0.02, 0.67)
	addBadge(button, name)
	return button
end

-- Runder Knopf mit Beschriftung darunter
local function round(name: string, text: string, icon: string, color: Color3, size: number, parent: Instance, order: number, onClick: () -> ())
	local holder = Theme.New("Frame", { Size = UDim2.fromOffset(size + 20, size + 28), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	local button = Theme.Button({ Color = color, Size = UDim2.fromOffset(size, size), Position = UDim2.fromOffset(10, 0), OnClick = onClick, Radius = size / 2, Parent = holder })
	button.Name = name
	Theme.Text({ Text = icon, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.17), Outline = false, ZIndex = 3, Parent = button })
	Theme.Text({ Text = text, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 0, size + 4), Outline = 3, Parent = holder })
	addBadge(button, name)
end

function Hud.Badge(name: string, visible: boolean)
	if badges[name] then
		badges[name].Visible = visible
	end
end

function Hud.SetVisible(visible: boolean)
	gui.Enabled = visible
end

local TOAST_COLORS = { Info = Theme.Blue, Success = Theme.Green, Error = Theme.Red }

function Hud.Toast(text: string, kind: string?)
	local color = (TOAST_COLORS :: any)[kind or "Info"] or Theme.Blue
	local toast = Theme.Box(color, { Size = UDim2.fromOffset(400, 40), LayoutOrder = -math.floor(os.clock() * 10) % 1000000 }, 6, 3)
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

-- Zahl ohne Kasten: Icon, grosser farbiger Wert, daneben kleiner Zusatz
local function statRow(parent: Instance, icon: string, color: Color3, order: number, onPlus: () -> ()): (TextLabel, TextLabel)
	local row = Theme.New("Frame", { Size = UDim2.fromOffset(430, 44), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	Theme.Text({ Text = icon, Size = UDim2.fromOffset(44, 40), Position = UDim2.fromOffset(0, 2), Outline = false, Parent = row })
	Theme.Button({ Text = "+", Color = Theme.Blue, Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(50, 8), OnClick = onPlus, TextInset = 0, Radius = 6, Parent = row })
	local function text(size: number, tint: Color3, slot: number): TextLabel
		return Theme.Text({
			Size = UDim2.fromOffset(0, size), AutomaticSize = Enum.AutomaticSize.X, TextScaled = false, TextWrapped = false, TextSize = size,
			TextColor3 = tint, Outline = if size > 25 then 3.5 else 2.5, LayoutOrder = slot, Parent = nil,
		})
	end
	local line = Theme.New("Frame", { Size = UDim2.new(1, -90, 1, 0), Position = UDim2.fromOffset(90, 0), BackgroundTransparency = 1, Parent = row }, {
		Theme.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10),
			VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local value, sub = text(34, color, 1), text(18, Theme.Yellow, 2)
	value.Parent = line
	sub.Parent = line
	return value, sub
end

local actionButton: TextButton
local actionText = ""

-- Grosser Knopf unten: "ANGELN!" abseits des Ufers, "WERFEN!" an der Power-Bar, nil = ausgeblendet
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

	local function layout(direction: Enum.FillDirection, gap: number): any
		return Theme.New("UIListLayout", {
			FillDirection = direction, Padding = UDim.new(0, gap),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		})
	end

	-- oben: Schnellreisen
	local top = Theme.New("Frame", {
		Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(420, 42), BackgroundTransparency = 1, Parent = gui,
	}, { layout(Enum.FillDirection.Horizontal, 12) })
	Theme.AutoScale(top)
	for index, info in { { "🏠 Base", Theme.Green, "Base" }, { "🎣 Shop", Theme.Blue, "Shop" }, { "💰 Sell", Theme.Red, "Sell" } } :: { { any } } do
		Theme.Button({
			Text = info[1], Color = info[2], Size = UDim2.fromOffset(122, 42), TextInset = 0.2, LayoutOrder = index, Parent = top,
			OnClick = function()
				if Hud.Call("Teleport", info[3]) and info[3] ~= "Base" then
					openPanel(info[3])
				end
			end,
		})
	end

	-- links: Hauptmenü
	local left = Theme.New("Frame", {
		Name = "Menu", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.42, 0),
		Size = UDim2.fromOffset(94, 306), BackgroundTransparency = 1, Parent = gui,
	}, { layout(Enum.FillDirection.Vertical, 12) })
	Theme.AutoScale(left)
	for index, info in { { "Store", "💎", Theme.Purple }, { "Index", "📖", Theme.Blue }, { "Rebirth", "♻️", Theme.Orange } } :: { { any } } do
		local button = tile(info[1], info[2], info[3], 94, function()
			openPanel(info[1])
		end)
		button.LayoutOrder = index
		button.Parent = left
	end

	-- rechts: Eier, Rucksack und Gehege
	local right = Theme.New("Frame", {
		Name = "Side", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.48, 0),
		Size = UDim2.fromOffset(130, 366), BackgroundTransparency = 1, Parent = gui,
	}, { layout(Enum.FillDirection.Vertical, 14) })
	Theme.AutoScale(right)
	round("Eier", "Eier", "🥚", Theme.Orange, 84, right, 1, function()
		openPanel("Eier")
	end)
	round("Rucksack", "Rucksack", "🎒", Theme.Teal, 84, right, 2, function()
		openPanel("Rucksack")
	end)
	round("Gehege", "Gehege", "🏡", Theme.Green, 84, right, 3, function()
		openPanel("Gehege")
	end)

	-- oben rechts: Geschenke
	local gifts = Theme.New("Frame", {
		Name = "Gifts", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(170, 84), BackgroundTransparency = 1, Parent = gui,
	}, { layout(Enum.FillDirection.Horizontal, 2) })
	Theme.AutoScale(gifts)
	round("Rewards", "Rewards", "🎁", Theme.Red, 54, gifts, 1, function()
		openPanel("Rewards")
	end)
	round("Daily", "Daily", "📅", Theme.Orange, 54, gifts, 2, function()
		openPanel("Daily")
	end)

	-- unten Mitte: grosser Angel-Knopf mit Ei
	local action = Theme.New("Frame", {
		Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -84),
		Size = UDim2.fromOffset(340, 96), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(action)
	actionButton = Theme.Button({ Text = "", Color = Color3.fromRGB(245, 168, 62), Size = UDim2.fromScale(1, 1), OnClick = onAction, Visible = false, Parent = action })
	Theme.Studs(actionButton, 10, 3)
	local label = actionButton:FindFirstChild("Label") :: TextLabel
	label.Size = UDim2.new(1, -112, 0.62, 0)
	label.Position = UDim2.new(0, 98, 0.12, 0)
	;(label:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = 5
	-- glattes Ei, das über den Knopf hinausragt
	Theme.New("Frame", { Size = UDim2.fromOffset(92, 118), Position = UDim2.fromOffset(-14, -26), BackgroundColor3 = Theme.White, Rotation = -10, ZIndex = 5, Parent = actionButton }, {
		Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Theme.Stroke(5),
		Theme.New("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 196, 150), Color3.fromRGB(242, 132, 84)), Rotation = 90 }),
		Theme.New("Frame", { Size = UDim2.fromOffset(16, 30), Position = UDim2.fromOffset(20, 20), BackgroundColor3 = Theme.White, BackgroundTransparency = 0.35, Rotation = 24, ZIndex = 6 }, { Theme.Corner(8) }),
	})

	-- unten links: Kraft und Geld
	local stats = Theme.New("Frame", {
		Name = "Stats", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -18),
		Size = UDim2.fromOffset(430, 94), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Theme.AutoScale(stats)
	local strength, reach = statRow(stats, "💪", Theme.Orange, 1, function()
		openPanel("Training")
	end)
	local money, income = statRow(stats, "💵", Theme.Money, 2, function()
		openPanel("Store")
	end)

	toasts = Theme.New("Frame", {
		Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 66),
		Size = UDim2.fromOffset(480, 300), BackgroundTransparency = 1, Parent = gui,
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
			Hud.Badge("Daily", data.Daily.Day < Formulas.Day(now))
			local reward = false
			for index, entry in Config.Rewards.Playtime do
				if data.Playtime.Seconds >= entry.Minutes * 60 and not data.Playtime.Claimed[tostring(index)] then
					reward = true
				end
			end
			Hud.Badge("Rewards", reward)
			local used, loose = 0, false
			for _, egg in data.Eggs do
				if egg.Nest then
					used += 1
				else
					loose = true
				end
			end
			Hud.Badge("Eier", loose and used < Config.Pen[data.PenLevel].Nests)
			task.wait(1)
		end
	end)
end

return Hud
