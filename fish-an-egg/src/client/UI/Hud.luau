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

local function iconButton(name: string, icon: string, color: Color3, size: number, onClick: () -> ()): TextButton
	local button = Theme.Button({ Color = color, Size = UDim2.fromOffset(size, size), OnClick = onClick, Radius = 18 })
	button.Name = name
	Theme.Text({ Text = icon, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.06), Outline = false, Parent = button })
	local label = button:FindFirstChild("Label") :: TextLabel
	label.Text = name
	label.Size = UDim2.fromScale(1.1, 0.34)
	label.Position = UDim2.fromScale(-0.05, 0.68)
	local badge = Theme.Box(Theme.Red, {
		Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -14, 0, -8), Visible = false, Parent = button,
	}, 12, 2.5)
	Theme.Text({ Text = "!", Size = UDim2.fromScale(1, 0.9), Position = UDim2.fromScale(0, 0.05), Outline = 1.5, Parent = badge })
	badges[name] = badge
	return button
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
	local toast = Theme.Box(color, { Size = UDim2.fromOffset(460, 44), LayoutOrder = -math.floor(os.clock() * 10) % 1000000 }, 14, 3)
	Theme.Text({ Text = text, Size = UDim2.new(1, -24, 0.68, 0), Position = UDim2.new(0, 12, 0.16, 0), Parent = toast })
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

local function statBar(parent: Instance, icon: string, color: Color3, order: number, onPlus: () -> ()): (TextLabel, TextLabel)
	local bar = Theme.Box(color, { Size = UDim2.fromOffset(268, 54), LayoutOrder = order, Parent = parent }, 18)
	local bubble = Theme.Box(Theme.White, { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(-8, -5), ZIndex = 2, Parent = bar }, 32)
	Theme.Text({ Text = icon, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), Outline = false, ZIndex = 3, Parent = bubble })
	local value = Theme.Text({ Text = "0", Size = UDim2.new(1, -118, 0, 32), Position = UDim2.fromOffset(64, 3), TextXAlignment = Enum.TextXAlignment.Left, Parent = bar })
	local sub = Theme.Text({ Text = "", Size = UDim2.new(1, -118, 0, 17), Position = UDim2.fromOffset(64, 34), TextXAlignment = Enum.TextXAlignment.Left, Outline = 1.5, Parent = bar })
	Theme.Button({ Text = "+", Color = Theme.Green, Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -46, 0, 8), OnClick = onPlus, TextInset = 0, Parent = bar })
	return value, sub
end

function Hud.Start(open: (string) -> ())
	openPanel = open
	gui = Theme.New("ScreenGui", {
		Name = "Hud", ResetOnSpawn = false, DisplayOrder = 1,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})

	-- oben: Schnellreisen
	local top = Theme.New("Frame", {
		Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(560, 48), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Theme.AutoScale(top)
	for index, info in {
		{ "🏠 Base", Theme.Green, "Base" }, { "🎣 See", Theme.Blue, "Lake" },
		{ "🛒 Shop", Theme.Purple, "Shop" }, { "💰 Sell", Theme.Red, "Sell" },
	} :: { { any } } do
		Theme.Button({
			Text = info[1], Color = info[2], Size = UDim2.fromOffset(128, 46), LayoutOrder = index, Parent = top,
			OnClick = function()
				if Hud.Call("Teleport", info[3]) and (info[3] == "Shop" or info[3] == "Sell") then
					openPanel(info[3])
				end
			end,
		})
	end

	-- links: Menü
	local left = Theme.New("Frame", {
		Name = "Menu", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.42, 0),
		Size = UDim2.fromOffset(172, 270), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIGridLayout", {
			CellSize = UDim2.fromOffset(76, 76), CellPadding = UDim2.fromOffset(14, 16), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Theme.AutoScale(left)
	for index, info in {
		{ "Index", "📖", Theme.Blue }, { "Rebirth", "♻️", Theme.Purple }, { "Rewards", "🎁", Theme.Red },
		{ "Daily", "📅", Theme.Orange }, { "Store", "💎", Theme.Yellow },
	} :: { { any } } do
		local button = iconButton(info[1], info[2], info[3], 76, function()
			openPanel(info[1])
		end)
		button.LayoutOrder = index
		button.Parent = left
	end

	-- unten Mitte: häufige Aktionen
	local bottom = Theme.New("Frame", {
		Name = "Actions", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(330, 88), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Theme.AutoScale(bottom)
	for index, info in {
		{ "Rucksack", "🎒", Theme.Orange }, { "Training", "💪", Theme.Red }, { "Gehege", "🏡", Theme.Green },
	} :: { { any } } do
		local button = iconButton(info[1], info[2], info[3], 84, function()
			openPanel(info[1])
		end)
		button.LayoutOrder = index
		button.Parent = bottom
	end

	-- unten links: Geld und Kraft
	local stats = Theme.New("Frame", {
		Name = "Stats", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -20),
		Size = UDim2.fromOffset(270, 128), BackgroundTransparency = 1, Parent = gui,
	}, {
		Theme.New("UIListLayout", { Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Theme.AutoScale(stats)
	local money, income = statBar(stats, "💵", Theme.Green, 1, function()
		openPanel("Store")
	end)
	local strength, reach = statBar(stats, "💪", Theme.Orange, 2, function()
		openPanel("Training")
	end)

	toasts = Theme.New("Frame", {
		Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78),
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
			Hud.Badge("Rucksack", loose and used < Config.Pen[data.PenLevel].Nests)
			task.wait(1)
		end
	end)
end

return Hud
