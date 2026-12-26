--!strict
-- Dauerhafte Anzeige: Menü links, Pets und Eier rechts, Aktionen unten, Geld & Kraft unten links.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

-- Knopf als Stück Insel: Erdblock mit Graskante, darauf ein 3D-Symbol
local function tile(name: string, text: string, kind: string, id: string, size: number, order: number, parent: Instance)
	local button = Theme.Button({
		Color = Theme.Dirt, Size = UDim2.fromOffset(size, size), LayoutOrder = order, Parent = parent,
		OnClick = function()
			openPanel(name)
		end,
	})
	button.Name = name
	Theme.Specks(button, 6, Theme.Ink, 6)
	Theme.Grass(button, 6, size * 0.2, 0)
	Thumb.New(kind, id, { Size = UDim2.fromScale(1.16, 1.02), Position = UDim2.fromScale(-0.08, -0.22), ZIndex = 3, Parent = button })
	local label = button:FindFirstChild("Label") :: TextLabel
	label.Text = text
	label.Size = UDim2.fromScale(1.02, 0.27)
	label.Position = UDim2.fromScale(-0.01, 0.65)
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

-- Holzschild mit 3D-Symbol, grossem Wert und kleinem Zusatz darunter
local function statRow(parent: Instance, icon: string, color: Color3, order: number, onPlus: () -> ()): (TextLabel, TextLabel)
	local row = Theme.Box(Theme.Wood, { Size = UDim2.fromOffset(300, 58), LayoutOrder = order, Parent = parent }, 5, 4)
	Theme.Specks(row, 7, Theme.Ink, 5)
	Thumb.New("Icon", icon, { Size = UDim2.fromOffset(70, 70), Position = UDim2.fromOffset(-10, -9), ZIndex = 3, Parent = row })
	local function text(size: number, tint: Color3, y: number, outline: number): TextLabel
		return Theme.Text({
			Text = "", Size = UDim2.new(1, -112, 0, size), Position = UDim2.fromOffset(62, y), TextColor3 = tint, Outline = outline,
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = row,
		})
	end
	Theme.Button({ Text = "+", Color = Theme.Green, Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -46, 0, 8), OnClick = onPlus, TextInset = 0, ZIndex = 3, Parent = row })
	return text(31, color, 2, 3), text(17, Theme.White, 33, 2)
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

	-- links: Hauptmenü
	local left = Theme.New("Frame", {
		Name = "Menu", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.4, 0),
		Size = UDim2.fromOffset(80, 456), BackgroundTransparency = 1, Parent = gui,
	}, { layout(Enum.FillDirection.Vertical, 14) })
	Theme.AutoScale(left)
	tile("Shop", "Shop", "Icon", "Shop", 80, 1, left)
	tile("Rebirth", "Rebirth", "Icon", "Rebirth", 80, 2, left)
	tile("Index", "Index", "Icon", "Index", 80, 3, left)
	tile("Rewards", "Stunden", "Icon", "Rewards", 80, 4, left)
	tile("Daily", "Täglich", "Icon", "Daily", 80, 5, left)

	-- rechts: Pets und Eier
	local right = Theme.New("Frame", {
		Name = "Side", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.42, 0),
		Size = UDim2.fromOffset(112, 250), BackgroundTransparency = 1, Parent = gui,
	}, { layout(Enum.FillDirection.Vertical, 26) })
	Theme.AutoScale(right)
	tile("Pets", "Pets", "Pet", "Penguin", 112, 1, right)
	tile("Eier", "Eier", "Icon", "Eggs", 112, 2, right)

	-- unten Mitte: grosser Angel-Knopf mit Ei
	local action = Theme.New("Frame", {
		Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104),
		Size = UDim2.fromOffset(340, 96), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(action)
	actionButton = Theme.Button({ Text = "", Color = Theme.Orange, Size = UDim2.fromScale(1, 1), OnClick = onAction, Visible = false, Parent = action })
	Theme.Specks(actionButton, 9, Theme.White, 8)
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
		openPanel("Training")
	end)
	local money, income = statRow(stats, "Money", Theme.Money, 2, function()
		openPanel("Store")
	end)

	toasts = Theme.New("Frame", {
		Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16),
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
